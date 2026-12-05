import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/market/market_price.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/dashboard_metrics.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/holdings.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/portfolio/portfolio_calculator.dart';
import 'package:patrion/domain/portfolio/portfolio_valuation.dart';

/// "Hoje" com compras e vendas no próprio dia (REVISAO I-1; FORMULAS §2.4).
/// Dados fictícios; a data da cotação é fixa (10/03/2026, uma terça) e o
/// fechamento anterior é o de 09/03/2026.
Decimal d(String v) => Decimal.parse(v);

final today = LocalDate(2026, 3, 10);
final yesterday = LocalDate(2026, 3, 9);
const asset = 'ativo-1';
const accA = 'conta-a';
const accB = 'conta-b';

final _asset = Asset(
  id: asset,
  symbol: 'ATIVO1',
  market: Market.b3,
  assetClass: AssetClass.stockBr,
  name: 'Ativo fictício',
  currency: 'BRL',
  country: 'BR',
  priceSource: PriceSource.market,
);

var _seq = 0;

Operation _op(
  OperationType type,
  LocalDate date,
  String qty,
  String price, {
  String account = accA,
  String fees = '0',
}) {
  _seq++;
  return Operation(
    id: 'op-${_seq.toString().padLeft(4, '0')}',
    accountId: account,
    assetId: asset,
    type: type,
    tradeDate: date,
    currency: 'BRL',
    quantity: d(qty),
    unitPrice: d(price),
    fees: d(fees),
  );
}

MarketPrice _quote(String price, String previousClose, {LocalDate? at}) =>
    MarketPrice(
      assetId: asset,
      price: d(price),
      currency: 'BRL',
      refDate: at ?? today,
      source: 'teste',
      dataType: MarketDataType.intraday,
      collectedAt: '2026-03-10T15:00:00.000Z',
    ).withReferences(
      previousClose: PriceReference(
        price: d(previousClose),
        refDate: (at ?? today).addDays(-1),
        source: 'teste',
      ),
    );

List<Holding> _holdings(List<Operation> ops, MarketPrice quote) {
  final state = PortfolioCalculator.compute(
    operations: ops,
    assets: {asset: _asset},
  );
  final valued = PortfolioValuator.value(
    state: state,
    valuations: const [],
    assets: {asset: _asset},
    asOf: today,
    marketPrices: {asset: quote},
  );
  return Holdings.build(valued);
}

PortfolioDayChange _day(List<Operation> ops, MarketPrice quote) =>
    DashboardMetrics.dayChange(_holdings(ops, quote), 'BRL')!;

void main() {
  final old = LocalDate(2026, 3, 2);

  test('sem negociação no dia: quantidade × (cotação − fechamento)', () {
    final day = _day([
      _op(OperationType.buy, old, '100', '25'),
    ], _quote('30', '28'));
    expect(day.amount, d('200'));
    expect(day.base, d('2800'));
  });

  test('compra feita hoje não conta como ganho: parte do preço pago', () {
    // Exemplo da revisão: fechamento de ontem 28, compra hoje de 100 a 30,
    // cotação 30. Antes da correção, o "Hoje" mostrava +200.
    final day = _day([
      _op(OperationType.buy, today, '100', '30', fees: '5'),
    ], _quote('30', '28'));
    expect(day.amount, d('0'));
    expect(day.base, d('3000'));
    expect(day.fraction, d('0'));
  });

  test('posição da véspera mais compra no dia', () {
    final day = _day([
      _op(OperationType.buy, old, '100', '25'),
      _op(OperationType.buy, today, '100', '29'),
    ], _quote('30', '28'));
    // 100 × (30 − 28) + 100 × (30 − 29)
    expect(day.amount, d('300'));
    // 100 × 28 + 100 × 29
    expect(day.base, d('5700'));
  });

  test('venda parcial no dia termina no preço de venda', () {
    final holdings = _holdings([
      _op(OperationType.buy, old, '100', '25'),
      _op(OperationType.sell, today, '40', '31'),
    ], _quote('30', '28'));
    final day = DashboardMetrics.dayChange(holdings, 'BRL')!;
    // 60 × (30 − 28) + 40 × (31 − 28)
    expect(day.amount, d('240'));
    expect(day.base, d('2800'));
    expect(holdings.single.dayChangeAmount, d('240'));
  });

  test('venda de tudo no dia ainda entra no "Hoje"', () {
    final day = _day([
      _op(OperationType.buy, old, '100', '25'),
      _op(OperationType.sell, today, '100', '31'),
    ], _quote('30', '28'));
    expect(day.amount, d('300'));
    expect(day.base, d('2800'));
    expect(day.covered, 1);
    expect(day.missing, 0);
  });

  test('compra e venda no mesmo dia: resultado do day trade', () {
    final day = _day([
      _op(OperationType.buy, today, '100', '29'),
      _op(OperationType.sell, today, '100', '31'),
    ], _quote('30', '28'));
    expect(day.amount, d('200'));
    expect(day.base, d('2900'));
  });

  test('várias contas: cada uma com a sua movimentação', () {
    final day = _day([
      _op(OperationType.buy, old, '100', '25'),
      _op(OperationType.buy, today, '50', '30', account: accB),
    ], _quote('30', '28'));
    // Conta A: 100 × 2; conta B: 50 × (30 − 30).
    expect(day.amount, d('200'));
    expect(day.base, d('4300'));
  });

  test('compra depois da data da cotação ainda não conta', () {
    // A cotação é de ontem (09/03) e a compra é de hoje (10/03): a
    // variação de ontem vale só para a quantidade de antes da compra.
    final quote = _quote('29', '28', at: yesterday);
    final day = _day([
      _op(OperationType.buy, old, '100', '25'),
      _op(OperationType.buy, today, '50', '30'),
    ], quote);
    expect(day.amount, d('100'));
    expect(day.base, d('2800'));
  });

  test('as negociações de dias anteriores não entram na conta', () {
    final day = _day([
      _op(OperationType.buy, old, '100', '25'),
      _op(OperationType.buy, yesterday, '100', '27'),
    ], _quote('30', '28'));
    expect(day.amount, d('400'));
    expect(day.base, d('5600'));
  });

  test('DayActivity soma só as compras e vendas do último dia', () {
    final state = PortfolioCalculator.compute(
      operations: [
        _op(OperationType.buy, old, '100', '25'),
        _op(OperationType.buy, today, '10', '30'),
        _op(OperationType.buy, today, '20', '31'),
        _op(OperationType.sell, today, '5', '32'),
      ],
    );
    final a = state.positions.single.dayActivity!;
    expect(a.date, today);
    expect(a.boughtQuantity, d('30'));
    expect(a.boughtAmount, d('920'));
    expect(a.soldQuantity, d('5'));
    expect(a.soldAmount, d('160'));
  });
}
