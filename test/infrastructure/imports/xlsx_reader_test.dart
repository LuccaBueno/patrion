import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/errors/app_error.dart';
import 'package:patrion/infrastructure/imports/xlsx_reader.dart';

import '../../helpers/xlsx_builder.dart';

void main() {
  test('lê texto compartilhado, números e células vazias no meio', () {
    final bytes = buildXlsx({
      'Movimentação': [
        ['A', 'B', 'C'],
        ['texto', null, 12.5],
        [null, 'só B'],
      ],
    });
    final sheets = XlsxReader.read(bytes);
    expect(sheets.single.name, 'Movimentação');
    expect(sheets.single.rows, [
      ['A', 'B', 'C'],
      ['texto', null, '12.5'],
      [null, 'só B'],
    ]);
  });

  test('lê texto inline e várias abas', () {
    final bytes = buildXlsx({
      'Acoes': [
        ['Código de Negociação'],
        ['BBAS3'],
      ],
      'ETF': [
        ['Código de Negociação'],
        ['BOVA11'],
      ],
    }, inlineStrings: true);
    final sheets = XlsxReader.read(bytes);
    expect(sheets.map((s) => s.name), ['Acoes', 'ETF']);
    expect(sheets[1].rows[1], ['BOVA11']);
  });

  test('arquivo que não é xlsx é recusado com mensagem', () {
    expect(
      () => XlsxReader.read(Uint8List.fromList([1, 2, 3, 4])),
      throwsA(isA<DataError>()),
    );
  });
}
