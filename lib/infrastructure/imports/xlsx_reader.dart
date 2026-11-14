import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../../core/errors/app_error.dart';
import '../../domain/imports/b3_statements.dart';

/// Leitor mínimo de planilhas `.xlsx` (DECISIONS D-65): devolve o texto de
/// cada célula, sem fórmulas nem formatação.
///
/// O `.xlsx` é um ZIP com XML (Office Open XML). As células de texto ficam
/// em `xl/sharedStrings.xml` ou inline; as numéricas, como o texto do número
/// gravado no arquivo (sem ponto flutuante). Datas chegam como o número
/// de série do Excel; quem interpreta é o parser do extrato.
abstract final class XlsxReader {
  static List<SheetRows> read(Uint8List bytes) {
    final Archive zip;
    try {
      zip = ZipDecoder().decodeBytes(bytes);
    } on Object {
      throw const DataError('O arquivo não é uma planilha .xlsx válida.');
    }
    XmlDocument? doc(String path) {
      final file = zip.findFile(path);
      if (file == null) return null;
      try {
        return XmlDocument.parse(_utf8(file.readBytes() ?? Uint8List(0)));
      } on XmlException {
        throw const DataError('A planilha .xlsx está corrompida.');
      }
    }

    final workbook = doc('xl/workbook.xml');
    if (workbook == null) {
      throw const DataError('O arquivo não é uma planilha .xlsx válida.');
    }
    final shared = <String>[
      for (final si
          in doc('xl/sharedStrings.xml')?.findAllElements('si') ??
              const <XmlElement>[])
        _text(si),
    ];
    final targets = <String, String>{};
    final rels = doc('xl/_rels/workbook.xml.rels');
    for (final r
        in rels?.findAllElements('Relationship') ?? const <XmlElement>[]) {
      final id = r.getAttribute('Id');
      final target = r.getAttribute('Target');
      if (id != null && target != null) targets[id] = target;
    }

    final sheets = <SheetRows>[];
    var index = 0;
    for (final s in workbook.findAllElements('sheet')) {
      index++;
      final name = s.getAttribute('name') ?? 'Planilha $index';
      final relId = s.attributes
          .where((a) => a.name.local == 'id')
          .map((a) => a.value)
          .firstOrNull;
      final target = relId == null ? null : targets[relId];
      final path = target == null
          ? 'xl/worksheets/sheet$index.xml'
          : target.startsWith('/')
          ? target.substring(1)
          : 'xl/$target';
      final sheet = doc(path);
      if (sheet == null) continue;
      sheets.add(SheetRows(name, _rows(sheet, shared)));
    }
    return sheets;
  }

  static List<List<String?>> _rows(XmlDocument sheet, List<String> shared) {
    final rows = <List<String?>>[];
    for (final row in sheet.findAllElements('row')) {
      final cells = <String?>[];
      var next = 0;
      for (final c in row.findElements('c')) {
        final ref = c.getAttribute('r');
        final col = ref == null ? next : _column(ref);
        while (cells.length < col) {
          cells.add(null);
        }
        cells.add(_value(c, shared));
        next = col + 1;
      }
      rows.add(cells);
    }
    return rows;
  }

  static String? _value(XmlElement c, List<String> shared) {
    final type = c.getAttribute('t');
    if (type == 'inlineStr') {
      final is_ = c.getElement('is');
      return is_ == null ? null : _text(is_);
    }
    final v = c.getElement('v')?.innerText;
    if (v == null) return null;
    if (type == 's') {
      final i = int.tryParse(v);
      return i == null || i < 0 || i >= shared.length ? null : shared[i];
    }
    return v;
  }

  /// Texto de um `<si>` ou `<is>`: junta os `<t>`, inclusive os de trechos
  /// com formatação (`<r><t>`), e ignora a fonética (`<rPh>`).
  static String _text(XmlElement e) => e.descendantElements
      .where(
        (t) =>
            t.name.local == 't' &&
            !t.ancestors.whereType<XmlElement>().any(
              (a) => a.name.local == 'rPh',
            ),
      )
      .map((t) => t.innerText)
      .join();

  /// "C12" → 2.
  static int _column(String ref) {
    var col = 0;
    for (final unit in ref.codeUnits) {
      if (unit < 65 || unit > 90) break;
      col = col * 26 + (unit - 64);
    }
    return col - 1;
  }

  static String _utf8(Uint8List bytes) {
    // O XML do Office é sempre UTF-8 (com ou sem BOM).
    final start =
        bytes.length >= 3 &&
            bytes[0] == 0xEF &&
            bytes[1] == 0xBB &&
            bytes[2] == 0xBF
        ? 3
        : 0;
    return utf8.decode(bytes.sublist(start));
  }
}
