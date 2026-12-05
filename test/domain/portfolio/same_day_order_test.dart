import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/portfolio/portfolio_calculator.dart';

/// Operações do mesmo dia e day trade (REVISAO I-2; FORMULAS §1.1 e §1.5).
/// Dados fictícios, datas fixas.
Decimal d(String s) => Decimal.parse(s);

const acc = 'conta-a';
const acc2 = 'conta-b';
const asset = 'ativo-1';

/// [seq] faz o papel do UUID v7: ids maiores foram criados depois.
Operation op(
  int seq,
  OperationType type,
  String date, {
  String account = acc,
  String? qty,
  String? price,
  String fees = '0',
  String? from,
  String? to,
  String? group,
}) => Operation(
  id: 'op-${seq.toString().padLeft(4, '0')}',
  accountId: account,
  assetId: asset,
  type: type,
  tradeDate: LocalDate.parse(date),
  currency: 'BRL',
  quantity: qty == null ? null : d(qty),
  unitPrice: price == null ? null : d(price),
  fees: d(fees),
  ratioFrom: from == null ? null : d(from),
  ratioTo: to == null ? null : d(to),
  transferGroupId: group,
);

Position _pos(PortfolioState s, [String account = acc]) =>
    s.position(account, asset)!;

/// Todas as permutações de [list].
Iterable<List<T>> _permutations<T>(List<T> list) sync* {
  if (list.length <= 1) {
    yield list;
    return;
  }
  for (var i = 0; i < list.length; i++) {
    final rest = [...list]..removeAt(i);
    for (final p in _permutations(rest)) {
      yield [list[i], ...p];
    }
  }
}

void main() {
  group('ordem no mesmo dia', () {
    test('venda lançada antes da compra do mesmo dia: a compra vem antes', () {
      // Estoque de 100 a 10. No dia 10/03/2026, a venda de 150 foi
      // digitada antes da compra de 100 a 12 (id menor).
      final ops = [
        op(1, OperationType.buy, '2026-03-02', qty: '100', price: '10'),
        op(2, OperationType.sell, '2026-03-10', qty: '150', price: '13'),
        op(3, OperationType.buy, '2026-03-10', qty: '100', price: '12'),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      expect(s.issues, isEmpty, reason: 'sem falso "venda maior"');
      final p = _pos(s);
      expect(p.quantity, d('50'));
      // 100 do dia são day trade: 100 × (13 − 12) = 100. As outras 50 saem
      // do estoque pelo preço médio de 10: 50 × (13 − 10) = 150.
      expect(p.realizedPnl, d('250'));
      expect(p.dayTradePnl, d('100'));
      expect(p.averagePrice, d('10'));
    });

    test('preço médio e lucro não dependem da ordem de digitação', () {
      final base = [
        op(1, OperationType.buy, '2026-03-02', qty: '200', price: '10'),
        op(2, OperationType.buy, '2026-03-10', qty: '50', price: '11'),
        op(3, OperationType.sell, '2026-03-10', qty: '80', price: '12'),
        op(4, OperationType.buy, '2026-03-10', qty: '30', price: '9'),
        op(5, OperationType.sell, '2026-03-10', qty: '40', price: '12.5'),
      ];
      final sameDay = base.sublist(1);
      Position? first;
      // Todas as ordens de criação das 4 operações do dia (24 ordens).
      for (final perm in _permutations(sameDay)) {
        final renumbered = [
          base.first,
          for (var i = 0; i < perm.length; i++)
            Operation(
              id: 'op-${(10 + i).toString().padLeft(4, '0')}',
              accountId: perm[i].accountId,
              assetId: perm[i].assetId,
              type: perm[i].type,
              tradeDate: perm[i].tradeDate,
              currency: perm[i].currency,
              quantity: perm[i].quantity,
              unitPrice: perm[i].unitPrice,
            ),
        ];
        final s = PortfolioCalculator.compute(operations: renumbered);
        expect(s.issues, isEmpty);
        final p = _pos(s);
        first ??= p;
        expect(p.quantity, first.quantity);
        expect(p.totalCost, first.totalCost);
        expect(p.realizedPnl, first.realizedPnl);
        expect(p.dayTradePnl, first.dayTradePnl);
      }
      // Compras do dia: 80 cotas por 820 (PM do dia 10,25). Vendas: 120
      // cotas por 1460. Day trade: 80 cotas; o resto (40) sai do estoque a
      // 10. Lucro total: 1460 − 820 − 400 = 240.
      expect(first!.quantity, d('160'));
      expect(first.totalCost, d('1600'));
      expect(first.averagePrice, d('10'));
      expect(first.realizedPnl, d('240'));
      // 80 × 1460 ÷ 120 − 820
      expect(
        first.dayTradePnl.round(scale: 10),
        (d('973.3333333333') - d('820')),
      );
    });

    test('dentro do mesmo grupo, vale a ordem de criação', () {
      final a = op(2, OperationType.buy, '2026-03-10', qty: '1', price: '1');
      final b = op(1, OperationType.buy, '2026-03-10', qty: '1', price: '1');
      final sell = op(0, OperationType.sell, '2026-03-10', qty: '1');
      final list = [a, sell, b]..sort(Operation.chronological);
      expect(list.map((o) => o.id), ['op-0001', 'op-0002', 'op-0000']);
    });

    test('grupos do dia: eventos, entradas, transferências, proventos, '
        'vendas e vencimento', () {
      final ranks = [
        OperationType.split,
        OperationType.buy,
        OperationType.transferOut,
        OperationType.transferIn,
        OperationType.dividend,
        OperationType.sell,
        OperationType.maturity,
      ].map((t) => t.sameDayRank).toList();
      expect(ranks, [...ranks]..sort());
      expect(ranks.toSet().length, ranks.length);
      for (final t in OperationType.values) {
        expect(t.sameDayRank, inInclusiveRange(0, 6));
      }
    });

    test('transferência: a saída antes da entrada, depois das compras', () {
      final ops = [
        op(
          1,
          OperationType.transferIn,
          '2026-03-10',
          account: acc2,
          qty: '50',
          group: 'g',
        ),
        op(2, OperationType.transferOut, '2026-03-10', qty: '50', group: 'g'),
        op(3, OperationType.buy, '2026-03-10', qty: '50', price: '10'),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      expect(s.issues, isEmpty);
      expect(_pos(s, acc2).quantity, d('50'));
      expect(_pos(s, acc2).totalCost, d('500'));
    });
  });

  group('day trade', () {
    test('compra e venda iguais no dia: tudo day trade, estoque intacto', () {
      final ops = [
        op(1, OperationType.buy, '2026-03-02', qty: '100', price: '10'),
        op(
          2,
          OperationType.buy,
          '2026-03-10',
          qty: '100',
          price: '20',
          fees: '2',
        ),
        op(
          3,
          OperationType.sell,
          '2026-03-10',
          qty: '100',
          price: '21',
          fees: '3',
        ),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      final p = _pos(s);
      expect(p.quantity, d('100'));
      expect(p.totalCost, d('1000'));
      expect(p.averagePrice, d('10'), reason: 'PM do estoque não muda');
      // (2100 − 3) − (2000 + 2)
      expect(p.dayTradePnl, d('95'));
      expect(p.realizedPnl, d('95'));
      final dt = s.dayTrades.single;
      expect(dt.date, LocalDate(2026, 3, 10));
      expect(dt.quantity, d('100'));
      expect(dt.cost, d('2002'));
      expect(dt.proceeds, d('2097'));
      expect(dt.result, d('95'));
    });

    test('compra maior que a venda: a sobra entra no estoque pelo preço '
        'médio das compras do dia', () {
      final ops = [
        op(1, OperationType.buy, '2026-03-02', qty: '100', price: '10'),
        op(2, OperationType.buy, '2026-03-10', qty: '100', price: '20'),
        op(3, OperationType.sell, '2026-03-10', qty: '40', price: '25'),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      final p = _pos(s);
      expect(p.quantity, d('160'));
      // 1000 + 60 × 20
      expect(p.totalCost, d('2200'));
      expect(p.dayTradePnl, d('200'));
      expect(p.realizedPnl, d('200'));
    });

    test('day trade em outro dia não casa com a compra antiga', () {
      final ops = [
        op(1, OperationType.buy, '2026-03-09', qty: '100', price: '10'),
        op(2, OperationType.sell, '2026-03-10', qty: '100', price: '12'),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      expect(s.dayTrades, isEmpty);
      expect(_pos(s).dayTradePnl, Decimal.zero);
      expect(_pos(s).realizedPnl, d('200'));
    });

    test('contas diferentes não formam day trade entre si', () {
      final ops = [
        op(1, OperationType.buy, '2026-03-02', qty: '100', price: '10'),
        op(
          2,
          OperationType.buy,
          '2026-03-10',
          account: acc2,
          qty: '100',
          price: '20',
        ),
        op(3, OperationType.sell, '2026-03-10', qty: '100', price: '21'),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      expect(s.dayTrades, isEmpty);
      expect(_pos(s).realizedPnl, d('1100'));
    });

    test('duas vendas no dia: apuradas juntas, pelos preços médios', () {
      final ops = [
        op(1, OperationType.buy, '2026-03-02', qty: '100', price: '10'),
        op(2, OperationType.buy, '2026-03-10', qty: '50', price: '20'),
        op(3, OperationType.sell, '2026-03-10', qty: '30', price: '22'),
        op(4, OperationType.sell, '2026-03-10', qty: '40', price: '22'),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      expect(s.dayTrades.single.quantity, d('50'));
      final p = _pos(s);
      expect(p.dayTradePnl, d('100'));
      // 20 cotas do estoque a 10, vendidas a 22.
      expect(p.realizedPnl, d('340'));
      expect(p.quantity, d('80'));
      expect(p.averagePrice, d('10'));
    });

    test('desdobramento na data ex vem antes do day trade do dia', () {
      final ops = [
        op(1, OperationType.buy, '2026-03-10', qty: '100', price: '20'),
        op(2, OperationType.split, '2026-03-10', from: '1', to: '2'),
        op(3, OperationType.sell, '2026-03-10', qty: '50', price: '21'),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      // Sem posição antes do dia: o desdobramento não multiplica a compra.
      expect(s.dayTrades.single.quantity, d('50'));
      expect(_pos(s).quantity, d('50'));
      expect(_pos(s).dayTradePnl, d('50'));
    });
  });

  group('eventos em ações e a data ex', () {
    test('evento na data ex: compra do dia não tem direito, venda do dia '
        'já é em ações novas', () {
      // 100 cotas antes. Data ex 10/03/2026: compra de 50 e venda de 30
      // (ações novas), e o desdobramento 1:2 lançado depois, na mesma data.
      final ops = [
        op(1, OperationType.buy, '2026-03-02', qty: '100', price: '20'),
        op(2, OperationType.buy, '2026-03-10', qty: '50', price: '11'),
        op(3, OperationType.sell, '2026-03-10', qty: '30', price: '12'),
        op(4, OperationType.split, '2026-03-10', from: '1', to: '2'),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      expect(s.issues, isEmpty);
      // 100 × 2 + 50 − 30 (antes, a compra do dia era desdobrada: 270).
      expect(_pos(s).quantity, d('220'));
    });

    test('compra na data com tem direito ao evento da data ex', () {
      final ops = [
        op(1, OperationType.buy, '2026-03-09', qty: '100', price: '20'),
        op(2, OperationType.split, '2026-03-10', from: '1', to: '2'),
      ];
      final s = PortfolioCalculator.compute(operations: ops);
      expect(_pos(s).quantity, d('200'));
      expect(_pos(s).averagePrice, d('10'));
    });

    test('grupamento e bonificação na data ex também vêm antes das '
        'compras do dia', () {
      final reverse = PortfolioCalculator.compute(
        operations: [
          op(1, OperationType.buy, '2026-03-02', qty: '1000', price: '1'),
          op(2, OperationType.buy, '2026-03-10', qty: '5', price: '10'),
          op(3, OperationType.reverseSplit, '2026-03-10', from: '10', to: '1'),
        ],
      );
      expect(_pos(reverse).quantity, d('105'));
      final bonus = PortfolioCalculator.compute(
        operations: [
          op(1, OperationType.buy, '2026-03-02', qty: '100', price: '10'),
          op(2, OperationType.sell, '2026-03-10', qty: '110', price: '10'),
          op(3, OperationType.bonusShares, '2026-03-10', qty: '10'),
        ],
      );
      // A bonificação entra antes da venda: sem falso "venda maior".
      expect(bonus.issues, isEmpty);
      expect(_pos(bonus).quantity, Decimal.zero);
    });
  });
}
