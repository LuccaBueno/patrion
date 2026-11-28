import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/hypothetical/backtest_service.dart';
import 'package:patrion/application/hypothetical/hypo_portfolio_service.dart';
import 'package:patrion/application/projection/projection_service.dart';
import 'package:patrion/application/simulators/reference_rates.dart';
import 'package:patrion/application/simulators/simulator_presets.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/data/repositories/hypo_repositories.dart';
import 'package:patrion/data/repositories/market_repository.dart';
import 'package:patrion/data/sync/sync_tables_gateway.dart';
import 'package:patrion/domain/hypothetical/hypo_portfolio.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/projection/projection.dart';

import '../../helpers/portfolio_fixture.dart';

void main() {
  late PortfolioFixture f;
  late HypoRepositories repos;
  late HypoPortfolioService hypo;
  late ProjectionService projection;
  late MarketRepository market;
  late String x;
  late String y;

  Future<String> marketAsset(String symbol, {String currency = 'BRL'}) =>
      f.registry.createAsset(
        Asset(
          id: '',
          symbol: symbol,
          market: currency == 'BRL' ? Market.b3 : Market.nyse,
          assetClass: currency == 'BRL'
              ? AssetClass.stockBr
              : AssetClass.stockIntl,
          name: symbol,
          currency: currency,
          country: currency == 'BRL' ? 'BR' : 'US',
          priceSource: PriceSource.market,
        ),
      );

  setUp(() async {
    f = await PortfolioFixture.open();
    repos = HypoRepositories(f.t.db, f.t.sync);
    hypo = HypoPortfolioService(repos, wallClock: f.t.wall.clock);
    market = MarketRepository(f.t.db);
    final backtest = BacktestService(
      repos,
      f.repos.assets,
      market,
      appVersion: '1.7.0',
      useIsolate: false,
    );
    projection = ProjectionService(repos, f.repos.assets, backtest);
    x = await marketAsset('XXXX3');
    y = await marketAsset('YYYY', currency: 'USD');
  });

  tearDown(() => f.t.close());

  HypoPortfolio portfolio() => HypoPortfolio(
    name: 'Projeção',
    startDate: LocalDate(2024, 1, 31),
    initialCapital: dec('10000'),
    holdings: [
      HypoHolding(assetId: x, weightPct: dec('60')),
      HypoHolding(assetId: y, weightPct: dec('30')),
    ],
    assumptions: HypoAssumptions(cashPct: dec('10'), costPct: dec('0.5')),
    cashflows: [
      CashflowRule(
        kind: CashflowKind.contribution,
        frequency: CashflowFrequency.monthly,
        amount: dec('500'),
        adjustment: CashflowAdjustment.ipca,
        startDate: LocalDate(2024, 2, 1),
      ),
    ],
  );

  test(
    'cenários: exemplo, gravar, reler, trocar e excluir com a carteira',
    () async {
      final id = await hypo.create(portfolio());
      final p = (await hypo.load(id))!;
      final first = await projection.scenarios(p);
      expect(first.map((s) => s.kind), [
        ScenarioKind.pessimistic,
        ScenarioKind.base,
        ScenarioKind.optimistic,
      ]);
      expect(first.every((s) => s.id == null), isTrue);
      // O custo por operação vem das premissas da carteira.
      expect(first[1].assumptions.tradeCostPct, dec('0.5'));

      final custom = ProjectionScenario(
        portfolioId: id,
        name: 'Juros altos',
        kind: ScenarioKind.custom,
        assumptions: first[1].assumptions.copyWith(cashReturnPct: dec('14')),
      );
      await projection.saveScenarios(id, [...first, custom]);
      final saved = await projection.scenarios(p);
      expect(saved, hasLength(4));
      expect(saved.every((s) => s.id != null), isTrue);
      expect(saved.last.name, 'Juros altos');
      expect(saved.last.assumptions.cashReturnPct, dec('14'));

      // Tira o personalizado e muda o otimista.
      await projection.saveScenarios(id, [
        saved[0],
        saved[1],
        saved[2].copyWith(
          assumptions: saved[2].assumptions.copyWith(inflationPct: dec('2')),
        ),
      ]);
      final again = await projection.scenarios(p);
      expect(again, hasLength(3));
      expect(again[2].assumptions.inflationPct, dec('2'));
      expect(again[2].id, saved[2].id);

      // A cópia leva os cenários; excluir a carteira leva os dela.
      final copy = await hypo.duplicate(id);
      expect(await repos.scenarios.forPortfolio(copy), hasLength(3));
      await hypo.delete(id);
      expect(await repos.scenarios.forPortfolio(id), isEmpty);
      expect(await repos.scenarios.forPortfolio(copy), hasLength(3));
    },
  );

  test('parâmetros: pesos, moeda estrangeira, aportes e a carteira real '
      'intocada', () async {
    await f.add(
      f.draft(OperationType.buy, '2024-01-31', qty: '10', price: '30'),
    );
    final gateway = SyncTablesGateway(f.t.db, f.t.sync);
    final schemas = await gateway.schemas();
    Future<Map<String, String>> real() async {
      final all = await gateway.readAll(schemas);
      return {
        for (final MapEntry(:key, :value) in all.entries)
          if (!key.startsWith('hypo_')) key: jsonEncode(value),
      };
    }

    final before = await real();
    final id = await hypo.create(portfolio());
    final p = (await hypo.load(id))!;
    final params = await projection.params(
      p,
      start: LocalDate(2026, 11, 28),
      months: 120,
    );
    expect(params.sleeves.map((s) => s.weight), [dec('0.6'), dec('0.3')]);
    expect(params.sleeves.map((s) => s.foreign), [false, true]);
    expect(params.cashWeight, dec('0.1'));
    expect(params.flows.single.inflationAdjusted, isTrue);
    final scenarios = await projection.scenarios(p);
    await projection.saveScenarios(id, scenarios);
    final results = projection.run(params, scenarios);
    expect(results, hasLength(3));
    expect(results.first.points, hasLength(121));
    // Pessimista abaixo do base, base abaixo do otimista.
    expect(results[0].finalValue < results[1].finalValue, isTrue);
    expect(results[1].finalValue < results[2].finalValue, isTrue);
    expect(results[1].contributions > Decimal.zero, isTrue);

    // Regra 4: nada fora das tabelas hypo_ mudou.
    expect(await real(), before);
  });

  test(
    'premissas dos simuladores: gravar, substituir pelo nome e excluir',
    () async {
      final presets = SimulatorPresetService(repos);
      final id = await presets.save(
        const SimulatorPreset(
          name: 'Meta casa',
          kind: SimulatorKind.goal,
          values: {'target': '300.000,00', 'months': '60'},
        ),
      );
      await presets.save(
        const SimulatorPreset(
          name: 'Juros',
          kind: SimulatorKind.compound,
          values: {'rate': '10'},
        ),
      );
      final same = await presets.save(
        const SimulatorPreset(
          name: 'Meta casa',
          kind: SimulatorKind.goal,
          values: {'target': '300.000,00', 'months': '60'},
        ),
      );
      expect(same, id);
      final goals = await presets.all(SimulatorKind.goal);
      expect(goals.single.values['target'], '300.000,00');
      expect(await presets.all(SimulatorKind.compound), hasLength(1));
      // Não aparecem como cenários de nenhuma carteira.
      await presets.delete(id);
      expect(await presets.all(SimulatorKind.goal), isEmpty);
    },
  );

  test(
    'taxas de referência: último CDI anualizado e IPCA de 12 meses',
    () async {
      final rates = ReferenceRatesService(market);
      expect((await rates.load()).cdi, isNull);
      IndicatorPoint point(IndicatorSeries s, String date, String v) =>
          IndicatorPoint(
            series: s,
            refDate: LocalDate.parse(date),
            value: Decimal.parse(v),
            source: 'bcb_sgs',
            collectedAt: '2026-11-27T12:00:00.000Z',
          );
      await market.saveIndicators([
        point(IndicatorSeries.cdi, '2026-11-25', '0.040168'),
        point(IndicatorSeries.cdi, '2026-11-26', '0.055131'),
        for (var m = 0; m < 11; m++)
          point(
            IndicatorSeries.ipca,
            LocalDate(2025, 11, 1).addMonths(m).toString(),
            '0.5',
          ),
      ]);
      var r = await rates.load();
      // (1 + 0,055131%)^252 − 1 = 14,90%.
      expect(r.cdi!.annualPct.round(scale: 2), dec('14.90'));
      expect(r.cdi!.refDate, LocalDate(2026, 11, 26));
      // Só 11 meses: sem o acumulado.
      expect(r.ipca12m, isNull);
      await market.saveIndicators([
        point(IndicatorSeries.ipca, '2026-10-01', '0.5'),
      ]);
      r = await rates.load();
      // 1,005^12 − 1 = 6,17%.
      expect(r.ipca12m!.annualPct.round(scale: 2), dec('6.17'));
      expect(r.ipca12m!.refDate, LocalDate(2026, 10, 1));
    },
  );
}
