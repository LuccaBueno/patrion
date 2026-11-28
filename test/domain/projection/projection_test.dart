import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/errors/app_error.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/hypothetical/hypo_portfolio.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/projection/projection.dart';

Decimal d(String v) => Decimal.parse(v);

/// Igual a [expected] com 2 casas.
Matcher money(String expected) => predicate<Decimal>(
  (v) => v.round(scale: 2) == d(expected),
  'R\$ $expected',
);

ProjectionSleeve sleeve(
  String id,
  String weight, {
  AssetClass cls = AssetClass.stockBr,
  bool foreign = false,
}) => ProjectionSleeve(
  assetId: id,
  symbol: id,
  assetClass: cls,
  foreign: foreign,
  weight: d(weight),
);

ProjectionScenario scenario({
  Map<AssetClass, String> classes = const {AssetClass.stockBr: '0'},
  Map<String, String> assets = const {},
  String inflation = '0',
  String cash = '0',
  String fx = '0',
  String fee = '0',
  String cost = '0',
  String tax = '0',
  String yieldPct = '0',
}) => ProjectionScenario(
  name: 'Teste',
  kind: ScenarioKind.base,
  assumptions: ProjectionAssumptions(
    classReturnPct: {for (final e in classes.entries) e.key: d(e.value)},
    assetReturnPct: {for (final e in assets.entries) e.key: d(e.value)},
    inflationPct: d(inflation),
    cashReturnPct: d(cash),
    fxChangePct: d(fx),
    adminFeePct: d(fee),
    tradeCostPct: d(cost),
    taxPct: d(tax),
    incomeYieldPct: d(yieldPct),
  ),
);

ProjectionParams params({
  int months = 12,
  String capital = '10000',
  List<ProjectionSleeve>? sleeves,
  String cash = '0',
  List<ProjectionFlow> flows = const [],
  RebalanceRule rebalance = const RebalanceRule.none(),
  DividendPolicy dividends = DividendPolicy.reinvest,
}) => ProjectionParams(
  start: LocalDate(2026, 11, 28),
  months: months,
  capital: d(capital),
  baseCurrency: 'BRL',
  sleeves: sleeves ?? [sleeve('A', '1')],
  cashWeight: d(cash),
  flows: flows,
  rebalance: rebalance,
  dividends: dividends,
);

void main() {
  test('taxa mensal equivalente: 12,682503% a.a. ≈ 1% a.m.', () {
    expect(
      Projection.monthlyRate(d('12.682503013197')).round(scale: 10),
      d('0.0100000000'),
    );
    expect(() => Projection.monthlyRate(d('-100')), throwsA(isA<DataError>()));
  });

  test('12% a.a. por 12 meses, com IR de 15% sobre o ganho', () {
    final r = Projection.run(
      params(),
      scenario(classes: {AssetClass.stockBr: '12'}, tax: '15'),
    );
    expect(r.points, hasLength(13));
    expect(r.points.first.value, money('10000.00'));
    expect(r.finalValue, money('11200.00'));
    expect(r.gain, money('1200.00'));
    expect(r.tax, d('180.00'));
    expect(r.net, money('11020.00'));
    expect(r.points.last.date, LocalDate(2027, 11, 28));
  });

  test('aportes mensais sem rendimento somam ao aplicado', () {
    final r = Projection.run(
      params(
        flows: const [
          ProjectionFlow(
            kind: CashflowKind.contribution,
            frequency: CashflowFrequency.monthly,
            amount: null,
            pct: null,
          ),
        ],
      ),
      scenario(),
    );
    expect(r.finalValue, money('10000.00'));
    final withFlow = Projection.run(
      params(
        flows: [
          ProjectionFlow(
            kind: CashflowKind.contribution,
            frequency: CashflowFrequency.monthly,
            amount: d('1000'),
          ),
          ProjectionFlow(
            kind: CashflowKind.contribution,
            frequency: CashflowFrequency.yearly,
            amount: d('500'),
          ),
        ],
      ),
      scenario(),
    );
    expect(withFlow.finalValue, money('22500.00'));
    expect(withFlow.contributions, d('12500'));
    expect(withFlow.last.invested, d('22500'));
    expect(withFlow.tax, Decimal.zero);
  });

  test('aporte reajustado pela inflação do cenário', () {
    final r = Projection.run(
      params(
        months: 12,
        flows: [
          ProjectionFlow(
            kind: CashflowKind.contribution,
            frequency: CashflowFrequency.yearly,
            amount: d('1000'),
            inflationAdjusted: true,
          ),
        ],
      ),
      scenario(inflation: '10'),
    );
    // No mês 12, R$ 1.000 de hoje valem R$ 1.100.
    expect(r.contributions, money('1100.00'));
    expect(r.finalValue, money('11100.00'));
    expect(r.finalReal, money('10090.91'));
  });

  test('custo por operação na compra inicial', () {
    final r = Projection.run(params(months: 1), scenario(cost: '1'));
    expect(r.points.first.value, money('9900.99'));
    expect(r.costs, money('99.01'));
  });

  test('taxa de administração de 1% a.a. sem rendimento', () {
    final r = Projection.run(params(), scenario(fee: '1'));
    expect(r.finalValue, money('9900.00'));
    expect(r.costs, money('100.00'));
  });

  test('ativo em outra moeda sofre a variação cambial', () {
    final r = Projection.run(
      params(
        sleeves: [sleeve('US', '1', cls: AssetClass.stockIntl, foreign: true)],
      ),
      scenario(classes: {AssetClass.stockIntl: '0'}, fx: '10'),
    );
    expect(r.finalValue, money('11000.00'));
  });

  test('retorno por ativo substitui o da classe', () {
    final r = Projection.run(
      params(sleeves: [sleeve('A', '0.5'), sleeve('B', '0.5')]),
      scenario(classes: {AssetClass.stockBr: '0'}, assets: {'B': '20'}),
    );
    expect(r.finalValue, money('11000.00'));
  });

  test('caixa rende a taxa do caixa', () {
    final r = Projection.run(
      params(sleeves: [sleeve('A', '0.5')], cash: '0.5'),
      scenario(cash: '10'),
    );
    expect(r.finalValue, money('10500.00'));
  });

  test('rebalanceamento anual volta aos pesos (50/50, 0% e 21% a.a.)', () {
    final p = params(
      months: 24,
      sleeves: [sleeve('A', '0.5'), sleeve('B', '0.5')],
    );
    final s = scenario(assets: {'A': '0', 'B': '21'});
    // Sem rebalancear: 5.000 + 5.000 × 1,21² = 12.320,50.
    expect(Projection.run(p, s).finalValue, money('12320.50'));
    // Rebalanceando no mês 12 (11.050 → 5.525 + 5.525): 5.525 + 6.685,25.
    final annual = ProjectionParams(
      start: p.start,
      months: 24,
      capital: p.capital,
      baseCurrency: 'BRL',
      sleeves: p.sleeves,
      cashWeight: Decimal.zero,
      rebalance: const RebalanceRule.periodic(RebalancePeriod.annual),
    );
    expect(Projection.run(annual, s).finalValue, money('12210.25'));
  });

  test('rebalanceamento por banda só quando o desvio passa da banda', () {
    final s = scenario(assets: {'A': '0', 'B': '21'});
    ProjectionParams band(String pp) => ProjectionParams(
      start: LocalDate(2026, 11, 28),
      months: 12,
      capital: d('10000'),
      baseCurrency: 'BRL',
      sleeves: [sleeve('A', '0.5'), sleeve('B', '0.5')],
      cashWeight: Decimal.zero,
      rebalance: RebalanceRule.band(d(pp)),
    );
    // Em 12 meses, B vai a 54,75%: a banda de 10 p.p. não dispara.
    expect(Projection.run(band('10'), s).finalValue, money('11050.00'));
    // A de 1 p.p. dispara várias vezes, e o resultado muda.
    expect(Projection.run(band('1'), s).finalValue, isNot(money('11050.00')));
  });

  test('proventos retirados saem da carteira e contam no ganho', () {
    final r = Projection.run(
      params(dividends: DividendPolicy.withdraw),
      scenario(classes: {AssetClass.stockBr: '6'}, yieldPct: '6'),
    );
    expect(r.finalValue, money('10000.00'));
    // 12 × 10.000 × ((1,06)^(1/12) − 1) = 584,11.
    expect(r.incomeWithdrawn, money('584.11'));
    expect(r.gain, money('584.11'));
  });

  test('saque maior que o patrimônio é limitado', () {
    final r = Projection.run(
      params(
        flows: [
          ProjectionFlow(
            kind: CashflowKind.withdrawal,
            frequency: CashflowFrequency.monthly,
            amount: d('3000'),
          ),
        ],
      ),
      scenario(),
    );
    expect(r.capitalLimited, isTrue);
    expect(r.finalValue, money('0.00'));
    expect(r.withdrawals, money('10000.00'));
  });

  test('saque em % do patrimônio reduz o custo de aquisição na proporção', () {
    final r = Projection.run(
      params(
        months: 1,
        flows: [
          ProjectionFlow(
            kind: CashflowKind.withdrawal,
            frequency: CashflowFrequency.monthly,
            pct: d('10'),
          ),
        ],
      ),
      scenario(),
    );
    expect(r.finalValue, money('9000.00'));
    expect(r.costBasis, money('9000.00'));
  });

  test('falta de retorno de um ativo é um erro claro', () {
    expect(
      () => Projection.run(
        params(sleeves: [sleeve('X', '1', cls: AssetClass.crypto)]),
        scenario(),
      ),
      throwsA(
        isA<DataError>().having((e) => e.message, 'message', contains('X')),
      ),
    );
  });

  test('pesos que não somam 100% são recusados', () {
    expect(
      () => Projection.run(params(sleeves: [sleeve('A', '0.7')]), scenario()),
      throwsA(isA<DataError>()),
    );
  });

  test('mesmas premissas, mesmo resultado (reprodutível)', () {
    final p = params(
      months: 360,
      sleeves: [sleeve('A', '0.6'), sleeve('B', '0.4')],
    );
    final s = scenario(
      classes: {AssetClass.stockBr: '9.5'},
      inflation: '4',
      fee: '0.5',
      cost: '0.1',
    );
    final a = Projection.run(p, s);
    final b = Projection.run(p, s);
    expect(a.finalValue, b.finalValue);
    expect(a.finalReal, b.finalReal);
  });

  test('premissas em JSON vão e voltam', () {
    final a = ProjectionAssumptions.example(ScenarioKind.optimistic);
    final back = ProjectionAssumptions.fromJson(a.toJson());
    expect(back.toJson(), a.toJson());
    expect(back.classReturnPct[AssetClass.crypto], d('30'));
  });
}
