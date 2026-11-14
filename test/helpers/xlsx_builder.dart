import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Monta planilhas `.xlsx` mínimas para os testes, com dados fictícios no
/// formato dos extratos da B3. Texto vai para `sharedStrings.xml` (como no
/// Excel) ou inline ([inlineStrings]); números (`num`) vão como valor
/// numérico.
Uint8List buildXlsx(
  Map<String, List<List<Object?>>> sheets, {
  bool inlineStrings = false,
}) {
  final shared = <String>[];
  int sharedIndex(String s) {
    final i = shared.indexOf(s);
    if (i >= 0) return i;
    shared.add(s);
    return shared.length - 1;
  }

  String esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  String col(int i) {
    var n = i + 1;
    var s = '';
    while (n > 0) {
      final r = (n - 1) % 26;
      s = String.fromCharCode(65 + r) + s;
      n = (n - 1) ~/ 26;
    }
    return s;
  }

  final archive = Archive();
  void add(String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile.bytes(path, bytes));
  }

  final names = sheets.keys.toList();
  final sheetXml = <String>[];
  for (final name in names) {
    final rows = sheets[name]!;
    final b = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>',
    );
    for (var r = 0; r < rows.length; r++) {
      b.write('<row r="${r + 1}">');
      for (var c = 0; c < rows[r].length; c++) {
        final v = rows[r][c];
        if (v == null) continue; // célula vazia: some do XML, como no Excel
        final ref = '${col(c)}${r + 1}';
        if (v is num) {
          b.write('<c r="$ref"><v>$v</v></c>');
        } else if (inlineStrings) {
          b.write('<c r="$ref" t="inlineStr"><is><t>${esc('$v')}</t></is></c>');
        } else {
          b.write('<c r="$ref" t="s"><v>${sharedIndex('$v')}</v></c>');
        }
      }
      b.write('</row>');
    }
    b.write('</sheetData></worksheet>');
    sheetXml.add(b.toString());
  }

  add(
    '[Content_Types].xml',
    '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"/>',
  );
  add(
    'xl/workbook.xml',
    '<?xml version="1.0" encoding="UTF-8"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>'
        '${[for (var i = 0; i < names.length; i++) '<sheet name="${esc(names[i])}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
        '</sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<?xml version="1.0" encoding="UTF-8"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '${[for (var i = 0; i < names.length; i++) '<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i + 1}.xml"/>'].join()}'
        '</Relationships>',
  );
  for (var i = 0; i < sheetXml.length; i++) {
    add('xl/worksheets/sheet${i + 1}.xml', sheetXml[i]);
  }
  if (!inlineStrings) {
    add(
      'xl/sharedStrings.xml',
      '<?xml version="1.0" encoding="UTF-8"?>'
          '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
          '${shared.map((s) => '<si><t>${esc(s)}</t></si>').join()}</sst>',
    );
  }
  return ZipEncoder().encodeBytes(archive);
}

/// Cabeçalhos dos extratos da Área do Investidor da B3.
const negociacaoHeader = [
  'Data do Negócio',
  'Tipo de Movimentação',
  'Mercado',
  'Prazo/Vencimento',
  'Instituição',
  'Código de Negociação',
  'Quantidade',
  'Preço',
  'Valor',
];

const movimentacaoHeader = [
  'Entrada/Saída',
  'Data',
  'Movimentação',
  'Produto',
  'Instituição',
  'Quantidade',
  'Preço unitário',
  'Valor da Operação',
];

const posicaoHeader = [
  'Produto',
  'Instituição',
  'Conta',
  'Código de Negociação',
  'CNPJ da Empresa',
  'Código ISIN / Distribuição',
  'Tipo',
  'Escriturador',
  'Quantidade',
  'Quantidade Disponível',
  'Quantidade Indisponível',
  'Motivo',
  'Preço de Fechamento',
  'Valor Atualizado',
];
