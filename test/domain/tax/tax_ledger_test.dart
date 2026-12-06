import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/portfolio/portfolio_calculator.dart';
import 'package:patrion/domain/tax/realized_report.dart';

/// Apuração por CPF (REVISAO I-3; FORMULAS §1.6). Dados fictícios, datas
/// fixas.
Decimal d(String s) => Decimal.parse(s);

const accA = 'conta-a';
const accB = 'conta-b';

Asset _asset(String id, AssetClass c) => Asset(
  id: id,
  symbol: id.toUpperCase(),
  market: c == AssetClass.fixedIncome ? Market.manual : Market.b3,
  assetClass: c,
  name: id,
  currency: 'BRL',
  country: 'BR',
);

final assets = {
  'acao1': _asset('acao1', AssetClass.stockBr),
  'fii1': _asset('fii1', AssetClass.fii),
  'cdb1': _asset('cdb1', AssetClass.fixedIncome),
};

var _seq = 0;
Operation op(
  OperationType type,
  String date, {
  String account = accA,
  String asset = 'acao1',
  String? qty,
  String? price,
  String? gross,
  String fees = '0',
  String? group,
}) => Operation(
  id: 'op-${(++_seq).toString().padLeft(4, '0')}',
  accountId: account,
  assetId: asset,
  type: type,
  tradeDate: LocalDate.parse(date),
  currency: 'BRL',
  quantity: qty == null ? null : d(qty),
  unitPrice: price == null ? null : d(price),
  grossAmount: gross == null ? null : d(gross),
  fees: d(fees),
  transferGroupId: group,
);

void main() {
  setUp(() => _seq = 0);

  test('preço médio único por CPF: o exemplo da revisão', () {
    // 100 a 10 na corretora A, 100 a 20 na B; venda de 100 a 25 na B.
    final ops = [
      op(OperationType.buy, '2026-02-02', qty: '100', price: '10'),
      op(
        OperationType.buy,
        '2026-02-03',
        account: accB,
        qty: '100',
        price: '20',
      ),
      op(
        OperationType.sell,
        '2026-03-10',
        account: accB,
        qty: '100',
        price: '25',
      ),
    ];
    final byAccount = PortfolioCalculator.compute(
      operations: ops,
      assets: assets,
    );
    // Por corretora: custo de 2.000 na B.
    expect(byAccount.position(accB, 'acao1')!.realizedPnl, d('500'));
    expect(byAccount.position(accA, 'acao1')!.averagePrice, d('10'));

    final ledger = TaxLedger.compute(operations: ops, assets: assets);
    // Por CPF: preço médio de 15, custo de 1.500.
    expect(ledger.realizations, hasLength(1));
    expect(ledger.realizations.single.cost, d('1500'));
    expect(ledger.realizations.single.result, d('1000'));
    expect(ledger.realizations.single.accountId, accB);
    expect(ledger.quantity('acao1'), d('100'));
    expect(ledger.averagePrice('acao1'), d('15'));
    final pooled = ledger.state.position(PositionScope.pooledAccount, 'acao1')!;
    expect(pooled.realizedPnl, d('1000'));
  });

  test('custos de compra e de venda entram no preço médio e no líquido', () {
    final ops = [
      op(OperationType.buy, '2026-02-02', qty: '10', price: '10', fees: '1'),
      op(
        OperationType.buy,
        '2026-02-02',
        account: accB,
        qty: '10',
        price: '12',
        fees: '1',
      ),
      op(OperationType.sell, '2026-04-01', qty: '5', price: '15', fees: '0.5'),
    ];
    final ledger = TaxLedger.compute(operations: ops, assets: assets);
    // Custo 101 + 121 = 222 por 20 cotas: 11,10. Baixa de 5 = 55,50.
    expect(ledger.averagePrice('acao1'), d('11.1'));
    final r = ledger.realizations.single;
    expect(r.cost, d('55.5'));
    expect(r.proceeds, d('74.5'));
    expect(r.result, d('19'));
  });

  test('day trade casado só dentro da mesma corretora', () {
    // Estoque de 100 a 10 na A. No dia 10/03: compra de 100 a 12 na B e
    // venda de 100 a 13 na A. Não é day trade (corretoras diferentes): a
    // venda sai do estoque do CPF.
    final ops = [
      op(OperationType.buy, '2026-03-02', qty: '100', price: '10'),
      op(
        OperationType.buy,
        '2026-03-10',
        account: accB,
        qty: '100',
        price: '12',
      ),
      op(OperationType.sell, '2026-03-10', qty: '100', price: '13'),
    ];
    final ledger = TaxLedger.compute(operations: ops, assets: assets);
    expect(ledger.state.dayTrades, isEmpty);
    final r = ledger.realizations.single;
    expect(r.dayTrade, isFalse);
    // Preço médio do CPF no dia: (1.000 + 1.200) ÷ 200 = 11.
    expect(r.cost, d('1100'));
    expect(ledger.averagePrice('acao1'), d('11'));
  });

  test('day trade em duas corretoras: somado no CPF, fora do preço médio', () {
    final ops = [
      op(OperationType.buy, '2026-03-02', qty: '100', price: '10'),
      op(
        OperationType.buy,
        '2026-03-02',
        account: accB,
        qty: '100',
        price: '20',
      ),
      // Day trade na A: +50. Day trade na B: −20.
      op(OperationType.buy, '2026-03-10', qty: '50', price: '30'),
      op(OperationType.sell, '2026-03-10', qty: '50', price: '31'),
      op(
        OperationType.buy,
        '2026-03-10',
        account: accB,
        qty: '20',
        price: '30',
      ),
      op(
        OperationType.sell,
        '2026-03-10',
        account: accB,
        qty: '20',
        price: '29',
      ),
    ];
    final ledger = TaxLedger.compute(operations: ops, assets: assets);
    final totals = RealizedReport.byCurrency(ledger.realizations)['BRL']!;
    expect(totals.dayTrade, d('30'));
    expect(totals.swing, d('0'));
    // O estoque do CPF continua com o preço médio de antes (15).
    expect(ledger.averagePrice('acao1'), d('15'));
    expect(ledger.quantity('acao1'), d('200'));
    // Por corretora, o mesmo total de day trade.
    final byAccount = PortfolioCalculator.compute(
      operations: ops,
      assets: assets,
    );
    final perAccount = RealizedReport.byAccount(byAccount.realizations);
    expect(perAccount.map((r) => r.totals.dayTrade), [d('50'), d('-20')]);
  });

  test('transferência entre corretoras não muda o preço médio do CPF', () {
    final ops = [
      op(OperationType.buy, '2026-02-02', qty: '100', price: '10'),
      op(
        OperationType.buy,
        '2026-02-03',
        account: accB,
        qty: '100',
        price: '20',
      ),
      op(OperationType.transferOut, '2026-02-10', qty: '50', group: 't1'),
      op(
        OperationType.transferIn,
        '2026-02-10',
        account: accB,
        qty: '50',
        group: 't1',
      ),
      op(
        OperationType.sell,
        '2026-03-10',
        account: accB,
        qty: '150',
        price: '20',
      ),
    ];
    final ledger = TaxLedger.compute(operations: ops, assets: assets);
    expect(ledger.state.issues, isEmpty);
    expect(ledger.averagePrice('acao1'), d('15'));
    expect(ledger.realizations.single.cost, d('2250'));
    expect(ledger.realizations.single.result, d('750'));
  });

  test('renda fixa continua por conta no livro do CPF', () {
    final ops = [
      op(OperationType.buy, '2026-01-05', asset: 'cdb1', gross: '1000'),
      op(
        OperationType.buy,
        '2026-01-05',
        account: accB,
        asset: 'cdb1',
        gross: '2000',
      ),
    ];
    final ledger = TaxLedger.compute(operations: ops, assets: assets);
    expect(ledger.state.position(accA, 'cdb1')!.totalCost, d('1000'));
    expect(ledger.state.position(accB, 'cdb1')!.totalCost, d('2000'));
    expect(ledger.state.position(PositionScope.pooledAccount, 'cdb1'), isNull);
  });

  test('relatório por mês e por ativo separa swing e day trade', () {
    final ops = [
      op(OperationType.buy, '2026-01-05', qty: '100', price: '10'),
      op(
        OperationType.buy,
        '2026-01-05',
        asset: 'fii1',
        qty: '10',
        price: '100',
      ),
      op(OperationType.sell, '2026-01-20', qty: '50', price: '12'),
      op(OperationType.buy, '2026-02-10', qty: '10', price: '11'),
      op(OperationType.sell, '2026-02-10', qty: '10', price: '10'),
      op(
        OperationType.sell,
        '2026-02-15',
        asset: 'fii1',
        qty: '10',
        price: '90',
      ),
    ];
    final ledger = TaxLedger.compute(operations: ops, assets: assets);
    final months = RealizedReport.byMonth(ledger.realizations);
    expect(months.map((m) => m.key), ['2026-01', '2026-02']);
    expect(months[0].totals.swing, d('100'));
    expect(months[1].totals.dayTrade, d('-10'));
    expect(months[1].totals.swing, d('-100'));
    expect(months[1].totals.total, d('-110'));
    final byAsset = RealizedReport.byAsset(ledger.realizations);
    expect(byAsset.map((r) => (r.key, r.totals.total)), [
      ('acao1', d('90')),
      ('fii1', d('-100')),
    ]);
    final feb = RealizedReport.within(
      ledger.realizations,
      from: LocalDate.parse('2026-02-01'),
      to: LocalDate.parse('2026-02-28'),
    );
    expect(feb, hasLength(2));
  });

  test('visão por corretora soma o mesmo realizado que o motor', () {
    final ops = [
      op(OperationType.buy, '2026-02-02', qty: '100', price: '10'),
      op(
        OperationType.buy,
        '2026-02-03',
        account: accB,
        qty: '100',
        price: '20',
      ),
      op(
        OperationType.sell,
        '2026-03-10',
        account: accB,
        qty: '40',
        price: '25',
      ),
      op(OperationType.sell, '2026-03-11', qty: '30', price: '9'),
    ];
    final s = PortfolioCalculator.compute(operations: ops, assets: assets);
    final fromReport = RealizedReport.byCurrency(s.realizations)['BRL']!.total;
    final fromPositions = s.positions.fold(
      Decimal.zero,
      (a, p) => a + p.realizedPnl,
    );
    expect(fromReport, fromPositions);
  });
}
