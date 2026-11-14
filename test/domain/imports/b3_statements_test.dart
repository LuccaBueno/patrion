import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/imports/b3_statements.dart';

import '../../helpers/xlsx_builder.dart';

Decimal d(String s) => Decimal.parse(s);

/// Leitura dos extratos da B3 (dados fictícios no formato da Área do
/// Investidor).
void main() {
  group('números e datas', () {
    test('números do Excel e no formato brasileiro', () {
      expect(B3StatementParser.parseDecimal('1.234,56'), d('1234.56'));
      expect(B3StatementParser.parseDecimal('R\$ 10,00'), d('10'));
      expect(B3StatementParser.parseDecimal('12.5'), d('12.5'));
      expect(B3StatementParser.parseDecimal('1E-3'), d('0.001'));
      expect(B3StatementParser.parseDecimal('-'), isNull);
      expect(B3StatementParser.parseDecimal(null), isNull);
      expect(
        () => B3StatementParser.parseDecimal('abc'),
        throwsFormatException,
      );
    });

    test('resíduo de ponto flutuante do Excel é arredondado em 10 casas', () {
      expect(B3StatementParser.parseDecimal('25.629999999999999'), d('25.63'));
      expect(B3StatementParser.parseDecimal('0.4567891'), d('0.4567891'));
    });

    test('datas em texto, ISO e número de série do Excel', () {
      expect(
        B3StatementParser.parseDate('13/11/2026'),
        LocalDate(2026, 11, 13),
      );
      expect(
        B3StatementParser.parseDate('2026-11-13'),
        LocalDate(2026, 11, 13),
      );
      expect(B3StatementParser.parseDate('45658'), LocalDate(2025, 1, 1));
      expect(B3StatementParser.parseDate('31/02/2026'), isNull);
      expect(B3StatementParser.parseDate('ontem'), isNull);
    });

    test('data no nome do arquivo da Posição', () {
      expect(
        B3StatementParser.dateInFileName('posicao-2026-11-13-10-20-30.xlsx'),
        LocalDate(2026, 11, 13),
      );
      expect(B3StatementParser.dateInFileName('posicao.xlsx'), isNull);
    });
  });

  group('códigos', () {
    test('tira o F do fracionário e recusa opções e Tesouro', () {
      expect(B3StatementParser.ticker('BBAS3F'), 'BBAS3');
      expect(B3StatementParser.ticker('TAEE11'), 'TAEE11');
      expect(B3StatementParser.ticker('PETRA123'), isNull);
      expect(
        B3StatementParser.tickerOfProduct('KNRI11 - FUNDO EXEMPLO'),
        'KNRI11',
      );
      expect(B3StatementParser.tickerOfProduct('Tesouro Selic 2029'), isNull);
      expect(
        B3StatementParser.nameOfProduct('BBAS3 - EMPRESA EXEMPLO S.A.'),
        'EMPRESA EXEMPLO S.A.',
      );
    });
  });

  group('tipo do extrato pelo cabeçalho', () {
    test('Negociação', () {
      final s = B3StatementParser.parse('negociacao.xlsx', 0, [
        SheetRows('Negociação', [
          negociacaoHeader,
          [
            '05/03/2025',
            'Compra',
            'Mercado à Vista',
            '-',
            'CORRETORA EXEMPLO CCTVM S/A',
            'BBAS3',
            '100',
            '25.5',
            '2550',
          ],
          [null, null, null, null, null, null, null, null, '2550'],
        ]),
      ])!;
      expect(s.kind, B3StatementKind.trades);
      expect(s.trades, hasLength(1));
      final t = s.trades.single;
      expect(t.isBuy, isTrue);
      expect(t.date, LocalDate(2025, 3, 5));
      expect(t.quantity, d('100'));
      expect(t.price, d('25.5'));
      expect(t.source.row, 2);
    });

    test('Movimentação com linha inválida registrada como erro', () {
      final s = B3StatementParser.parse('movimentacao.xlsx', 0, [
        SheetRows('Movimentação', [
          movimentacaoHeader,
          [
            'Credito',
            '10/04/2025',
            'Dividendo',
            'BBAS3 - EMPRESA EXEMPLO S.A.',
            'CORRETORA EXEMPLO CCTVM S/A',
            '100',
            '0,5',
            '50,00',
          ],
          [
            'Credito',
            'xx/04/2025',
            'Dividendo',
            'BBAS3 - X',
            'Y',
            '1',
            '1',
            '1',
          ],
        ]),
      ])!;
      expect(s.kind, B3StatementKind.movements);
      expect(s.movements.single.value, d('50'));
      expect(s.movements.single.isCredit, isTrue);
      expect(s.rowErrors.single.source.row, 3);
    });

    test('Posição: várias abas, sem linhas de total', () {
      final s = B3StatementParser.parse('posicao-2026-11-13.xlsx', 0, [
        SheetRows('Acoes', [
          posicaoHeader,
          [
            'BBAS3 - EMPRESA EXEMPLO',
            'CORRETORA EXEMPLO CCTVM S/A',
            '1',
            'BBAS3',
            null,
            null,
            'ON',
            null,
            '150',
          ],
          [
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            null,
            '999',
          ],
        ]),
        SheetRows('Fundo de Investimento', [
          posicaoHeader,
          [
            'KNRI11 - FUNDO',
            'CORRETORA EXEMPLO CCTVM S/A',
            '1',
            'KNRI11',
            null,
            null,
            'Cotas',
            null,
            '10',
          ],
        ]),
      ])!;
      expect(s.kind, B3StatementKind.position);
      expect(s.referenceDate, LocalDate(2026, 11, 13));
      expect(s.positions.map((p) => p.code), ['BBAS3', 'KNRI11']);
      expect(s.positions.last.sheet, 'Fundo de Investimento');
    });

    test('planilha desconhecida', () {
      expect(
        B3StatementParser.parse('outra.xlsx', 0, [
          const SheetRows('Plan1', [
            ['Nome', 'Idade'],
          ]),
        ]),
        isNull,
      );
    });
  });
}
