import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/hypothetical/backtest_service.dart';
import 'package:patrion/application/hypothetical/hypo_portfolio_service.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/data/repositories/hypo_repositories.dart';
import 'package:patrion/data/repositories/market_repository.dart';
import 'package:patrion/data/sync/sync_tables_gateway.dart';
import 'package:patrion/domain/finance/benchmark_comparison.dart';
import 'package:patrion/domain/hypothetical/hypo_portfolio.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';

import '../../helpers/portfolio_fixture.dart';

void main() {
  late PortfolioFixture f;
  late HypoPortfolioService hypo;
  late BacktestService backtest;
  late MarketRepository market;
  late String x;
  late String y;

  Future<String> marketAsset(String symbol) => f.registry.createAsset(
    Asset(
      id: '',
      symbol: symbol,
      market: Market.b3,
      assetClass: AssetClass.stockBr,
      name: symbol,
      currency: 'BRL',
      country: 'BR',
      priceSource: PriceSource.market,
    ),
  );

  Future<void> closes(String symbol, Map<String, String> values) =>
      market.savePrices([
        for (final e in values.entries)
          PriceBar(
            symbol: symbol,
            market: 'B3',
            refDate: LocalDate.parse(e.key),
            close: Decimal.parse(e.value),
            currency: 'BRL',
            source: 'b3_cotahist',
            dataType: MarketDataType.close,
            collectedAt: '2026-11-01T12:00:00.000Z',
          ),
      ]);

  HypoPortfolio portfolio() => HypoPortfolio(
    name: '50/50',
    startDate: LocalDate(2024, 1, 31),
    initialCapital: dec('1000'),
    holdings: [
      HypoHolding(assetId: x, weightPct: dec('50')),
      HypoHolding(assetId: y, weightPct: dec('50')),
    ],
    rebalance: const RebalanceRule.periodic(RebalancePeriod.monthly),
    assumptions: HypoAssumptions(allowFractions: true),
    benchmarks: const [BenchmarkIndex.cdi, BenchmarkIndex.ima],
  );

  setUp(() async {
    f = await PortfolioFixture.open();
    final repos = HypoRepositories(f.t.db, f.t.sync);
    hypo = HypoPortfolioService(repos, wallClock: f.t.wall.clock);
    market = MarketRepository(f.t.db);
    backtest = BacktestService(
      repos,
      f.repos.assets,
      market,
      appVersion: '1.6.0',
      useIsolate: false,
    );
    x = await marketAsset('XXXX3');
    y = await marketAsset('YYYY3');
    await closes('XXXX3', {
      '2024-01-31': '10',
      '2024-02-01': '20',
      '2024-02-02': '10',
    });
    await closes('YYYY3', {
      '2024-01-31': '10',
      '2024-02-01': '10',
      '2024-02-02': '10',
    });
  });

  tearDown(() => f.t.close());

  test('criar, editar, duplicar, renomear, arquivar e excluir', () async {
    final id = await hypo.create(portfolio());
    var p = (await hypo.load(id))!;
    expect(p.holdings, hasLength(2));
    expect(p.rebalance, const RebalanceRule.periodic(RebalancePeriod.monthly));

    await hypo.update(
      p.copyWith(
        holdings: [
          p.holdings.first.withId(p.holdings.first.id),
          HypoHolding(id: p.holdings.last.id, assetId: y, weightPct: dec('50')),
        ],
        cashflows: [
          CashflowRule(
            kind: CashflowKind.contribution,
            frequency: CashflowFrequency.monthly,
            startDate: LocalDate(2024, 2, 1),
            amount: dec('100'),
          ),
        ],
      ),
    );
    p = (await hypo.load(id))!;
    expect(p.cashflows.single.amount, dec('100'));

    final copy = await hypo.duplicate(id);
    final c = (await hypo.load(copy))!;
    expect(c.name, '50/50 (cópia)');
    expect(c.duplicatedFromId, id);
    expect(c.holdings, hasLength(2));
    expect(c.holdings.first.id, isNot(p.holdings.first.id));

    await hypo.rename(copy, 'Outra');
    await hypo.setArchived(copy, true);
    expect((await hypo.load(copy))!.archived, isTrue);
    await hypo.setArchived(copy, false);
    expect((await hypo.load(copy))!.archived, isFalse);
    expect((await hypo.load(copy))!.name, 'Outra');

    await hypo.delete(copy);
    expect(await hypo.load(copy), isNull);
    expect((await hypo.all()).map((p) => p.id), [id]);
  });

  test('percentuais que não somam 100% são recusados', () async {
    final p = portfolio();
    expect(
      () => hypo.create(
        p.copyWith(
          holdings: [HypoHolding(assetId: x, weightPct: dec('60'))],
        ),
      ),
      throwsA(isA<Object>()),
    );
  });

  test(
    'executar grava a execução, refazer reproduz e a carteira real não muda',
    () async {
      // Carteira real com uma operação.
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
      final out = await backtest.run(
        p,
        from: LocalDate(2024, 1, 31),
        to: LocalDate(2024, 2, 2),
      );
      expect(out.result.summary.finalValue, dec('1125'));
      expect(out.runId, isNotNull);
      expect(out.fingerprint.prices['XXXX3']!.count, 3);
      expect(out.fingerprint.prices['XXXX3']!.sources, ['b3_cotahist']);
      // IMA sem fonte, CDI sem dados guardados: indisponíveis com motivo.
      expect(out.benchmarks.every((b) => b.unavailable != null), isTrue);

      // Carteira real intocada (regra 4; BANCO.md §8).
      expect(await real(), before);

      final runs = await backtest.runs(id);
      expect(runs, hasLength(1));
      expect(runs.single.engineVersion, 'backtest-1');
      expect(runs.single.params.holdings.map((h) => h.symbol), [
        'XXXX3',
        'YYYY3',
      ]);

      final again = await backtest.replay(runs.single);
      expect(again.reproduced, isTrue);
      expect(again.sameData, isTrue);
      expect(again.result.summary.finalValue, dec('1125'));

      // Um fechamento corrigido na fonte: refazer não reproduz mais o
      // resultado guardado (e a tela avisa).
      await closes('XXXX3', {'2024-02-02': '12'});
      final changed = await backtest.replay(runs.single);
      expect(changed.reproduced, isFalse);
      expect(changed.result.summary.finalValue, isNot(dec('1125')));
    },
  );

  test('prévia da composição: quantidades, sobra e distribuição', () async {
    final p = portfolio().copyWith(
      holdings: [
        HypoHolding(assetId: x, weightPct: dec('70')),
        HypoHolding(assetId: y, weightPct: dec('30')),
      ],
    );
    final noFractions = HypoPortfolio(
      name: p.name,
      startDate: p.startDate,
      initialCapital: dec('1005'),
      holdings: p.holdings,
    );
    final preview = await backtest.preview(noFractions, LocalDate(2024, 2, 3));
    expect(preview.date, LocalDate(2024, 2, 2));
    final rows = {for (final r in preview.rows) r.assetId: r};
    // 70% de 1.005 = 703,50 → 70 ações a 10; 30% = 301,50 → 30 ações.
    expect(rows[x]!.quantity, dec('70'));
    expect(rows[y]!.quantity, dec('30'));
    expect(preview.cash, dec('5'));
    expect(preview.byClass['stock_br']! + preview.byClass['cash']!, dec('1'));
    expect(preview.concentration!.count, 2);
  });

  test('ativo com preço informado não entra no backtest', () async {
    final p = HypoPortfolio(
      name: 'Manual',
      startDate: LocalDate(2024, 1, 31),
      initialCapital: dec('1000'),
      holdings: [HypoHolding(assetId: f.petr, weightPct: dec('100'))],
    );
    final id = await hypo.create(p);
    expect(
      () async => backtest.run(
        (await hypo.load(id))!,
        from: LocalDate(2024, 1, 31),
        to: LocalDate(2024, 2, 2),
      ),
      throwsA(isA<Object>()),
    );
    expect(await hypo.usesAsset(f.petr), isTrue);
  });
}
