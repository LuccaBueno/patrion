import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../application/tax/irpf_export.dart';

/// PDF do relatório do IR (parte A), com o pacote `pdf` (DECISIONS D-02 e
/// D-74). Usa a fonte Helvetica embutida no padrão PDF, que cobre o
/// Latin-1 (os acentos do português); os poucos símbolos fora dele são
/// trocados por equivalentes.
abstract final class IrpfPdf {
  static Future<Uint8List> build(
    IrpfExport export, {
    required String generatedAt,
  }) {
    final doc = pw.Document(
      title: 'Imposto de Renda ${export.report.year}',
      creator: 'Patrion',
    );
    final rules = export.report.rules;
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              _latin1(
                'Imposto de Renda: ano-calendário ${rules.calendarYear} '
                '(declaração de ${rules.exercise})',
              ),
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              _latin1(irpfDisclaimer),
              style: const pw.TextStyle(fontSize: 8),
            ),
            if (!rules.confirmed)
              pw.Text(
                _latin1(rules.notes.first),
                style: const pw.TextStyle(fontSize: 8),
              ),
            pw.SizedBox(height: 6),
          ],
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              _latin1('Gerado pelo Patrion em $generatedAt'),
              style: const pw.TextStyle(fontSize: 7),
            ),
            pw.Text(
              'Página ${context.pageNumber} de ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 7),
            ),
          ],
        ),
        build: (context) => [
          for (final t in export.tables()) ...[
            pw.SizedBox(height: 8),
            pw.Text(
              _latin1(t.title),
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            if (t.rows.isEmpty)
              pw.Text('Nada no ano.', style: const pw.TextStyle(fontSize: 8))
            else
              pw.TableHelper.fromTextArray(
                headers: t.headers.map(_latin1).toList(),
                data: [for (final row in t.rows) row.map(_latin1).toList()],
                headerStyle: pw.TextStyle(
                  fontSize: 7,
                  fontWeight: pw.FontWeight.bold,
                ),
                cellStyle: const pw.TextStyle(fontSize: 7),
                cellAlignment: pw.Alignment.topLeft,
                headerDecoration: const pw.BoxDecoration(
                  color: PdfColors.grey200,
                ),
                columnWidths: t.headers.length > 10
                    ? {7: const pw.FlexColumnWidth(4)}
                    : null,
              ),
          ],
          pw.SizedBox(height: 8),
          pw.Text(
            _latin1('Fontes das regras: ${rules.sources.join(' ')}'),
            style: const pw.TextStyle(fontSize: 6),
          ),
        ],
      ),
    );
    return doc.save();
  }

  /// Troca o que a Helvetica padrão (Latin-1) não tem.
  static String _latin1(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      buffer.write(switch (rune) {
        0x2014 || 0x2013 => '-',
        0x2026 => '...',
        0x2022 => '*',
        0x201C || 0x201D => '"',
        0x2018 || 0x2019 => "'",
        0x20AC => 'EUR',
        0x00A0 => ' ',
        < 0x100 => String.fromCharCode(rune),
        _ => '?',
      });
    }
    return buffer.toString();
  }
}
