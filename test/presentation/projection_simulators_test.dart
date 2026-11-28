import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/hypothetical/hypo_portfolio_service.dart';
import 'package:patrion/application/portfolio/registry_service.dart';
import 'package:patrion/application/simulators/simulator_presets.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/data/repositories/hypo_repositories.dart';
import 'package:patrion/data/repositories/portfolio_repositories.dart';
import 'package:patrion/domain/hypothetical/hypo_portfolio.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';

import '../helpers/app_harness.dart';
import '../helpers/test_database.dart';

Decimal d(String v) => Decimal.parse(v);

/// Janela alta: a ListView só monta o que está visível, e aqui o teste lê
/// o resultado inteiro. A largura é a de 1280 px.
void main() {
  late TestDb t;
  late HypoRepositories repos;
  late String portfolioId;

  setUp(() async {
    t = await TestDb.open();
    final registry = RegistryService(PortfolioRepositories(t.db, t.sync));
    final x = await registry.createAsset(
      Asset(
        id: '',
        symbol: 'XXXX3',
        market: Market.b3,
        assetClass: AssetClass.stockBr,
        name: 'Empresa X',
        currency: 'BRL',
        country: 'BR',
        priceSource: PriceSource.market,
      ),
    );
    repos = HypoRepositories(t.db, t.sync);
    portfolioId = await HypoPortfolioService(repos).create(
      HypoPortfolio(
        name: 'Só ações',
        startDate: LocalDate(2024, 1, 2),
        initialCapital: d('10000'),
        holdings: [HypoHolding(assetId: x, weightPct: d('100'))],
      ),
    );
  });

  tearDown(() => t.close());

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.byKey(Key(key)), text);
    await tester.pump();
  }

  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  testWidgets('projeção: cenários de exemplo, edição e premissas guardadas', (
    tester,
  ) async {
    final app = AppHarness(tester, t);
    await app.run(
      () async {
        await app.press(find.byKey(const Key('tab-projection')));
        await app.pumpUntil(find.byKey(const Key('projection-result')));
        expect(find.byKey(const Key('proj-examples-note')), findsOneWidget);
        expect(find.byKey(const Key('proj-chart')), findsOneWidget);
        expect(find.textContaining('HIPOTÉTICO'), findsWidgets);

        // Base: Ações BR a 0%, sem inflação nem custos, IR de 15% → 10.000.
        await type(tester, 'proj-1-class:stock_br', '0');
        await type(tester, 'proj-1-inflation', '0');
        await type(tester, 'proj-1-cost', '0');
        await app.press(find.text('1 ano'));
        await tester.pump();
        expect(textOf(tester, 'proj-Patrimônio final-1'), 'R\$ 10.000,00');
        expect(textOf(tester, 'proj-IR estimado-1'), 'R\$ 0,00');
        // 12% em 1 ano: 11.200, IR de 15% sobre 1.200 = 180.
        await type(tester, 'proj-1-class:stock_br', '12');
        expect(textOf(tester, 'proj-Patrimônio final-1'), 'R\$ 11.200,00');
        expect(textOf(tester, 'proj-IR estimado-1'), 'R\$ 180,00');

        // Campo vazio: o resultado pede a premissa.
        await type(tester, 'proj-0-inflation', '');
        expect(find.byKey(const Key('sim-invalid')), findsOneWidget);
        await type(tester, 'proj-0-inflation', '5');

        await app.press(find.byKey(const Key('proj-save')));
        await app.settle();
        final stored = await tester.runAsync(
          () => repos.scenarios.forPortfolio(portfolioId),
        );
        expect(stored, hasLength(3));
        expect(find.byKey(const Key('proj-examples-note')), findsNothing);
      },
      location: '/simulacoes/carteira/$portfolioId',
      size: const Size(1280, 2400),
    );
  });

  testWidgets('simuladores: aba, juros compostos e premissas guardadas', (
    tester,
  ) async {
    final app = AppHarness(tester, t);
    await app.run(
      () async {
        await app.press(find.byKey(const Key('tab-simulators')));
        await app.settle();
        expect(find.byKey(const Key('sim-goal')), findsOneWidget);
        await app.press(find.byKey(const Key('sim-compound_interest')));
        await app.settle();
        expect(find.byKey(const Key('ci-result')), findsOneWidget);

        // Sem juros: 10.000 + 120 × 1.000.
        await type(tester, 'ci-rate', '0');
        expect(find.text('R\$ 130.000,00'), findsWidgets);
        await type(tester, 'ci-rate', '');
        expect(find.byKey(const Key('sim-invalid')), findsOneWidget);
        await type(tester, 'ci-rate', '0');

        await app.press(find.byKey(const Key('sim-presets')));
        await app.settle();
        await tester.tap(find.byKey(const Key('preset-save')));
        await app.settle();
        await tester.enterText(find.byKey(const Key('ask-name')), 'Sem juros');
        await tester.tap(find.byKey(const Key('ask-name-ok')));
        await app.settle();
        final saved = await tester.runAsync(
          () => SimulatorPresetService(repos).all(SimulatorKind.compound),
        );
        expect(saved!.single.values['rate'], '0');
        expect(find.text('Premissas guardadas (1)'), findsOneWidget);

        await app.press(find.byKey(const Key('sim-back')));
        await app.settle();
        expect(find.byKey(const Key('sim-retirement')), findsOneWidget);
      },
      location: '/simulacoes',
      size: const Size(1280, 2400),
    );
  });

  testWidgets('aposentadoria com retorno real zero', (tester) async {
    final app = AppHarness(tester, t);
    await app.run(
      () async {
        await type(tester, 'ret-age', '30');
        await type(tester, 'ret-retire', '60');
        await type(tester, 'ret-end', '90');
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Patrimônio atual'),
          '1800000',
        );
        await type(tester, 'ret-monthly', '0');
        await type(tester, 'ret-income', '12000');
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Outras rendas por mês'),
          '2000',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Retorno real até aposentar *'),
          '0',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Retorno real aposentado *'),
          '0',
        );
        await tester.pump();
        expect(find.text('R\$ 3.600.000,00'), findsWidgets);
        expect(find.text('R\$ 5.000,00'), findsOneWidget);
        expect(find.text('até os 75 anos'), findsOneWidget);
      },
      location: '/simulacoes/simuladores/retirement',
      size: const Size(1280, 2400),
    );
  });

  testWidgets('metas: aporte necessário e prazo com o aporte pretendido', (
    tester,
  ) async {
    final app = AppHarness(tester, t);
    await app.run(
      () async {
        await type(tester, 'goal-target', '120000');
        await type(tester, 'goal-current', '0');
        await app.press(find.text('meses'));
        await type(tester, 'goal-period', '12');
        await type(tester, 'goal-rate', '0');
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Inflação'),
          '0',
        );
        await type(tester, 'goal-planned', '5000');
        await tester.pump();
        expect(find.text('R\$ 10.000,00'), findsWidgets);
        expect(find.text('chega em 2 anos'), findsOneWidget);
      },
      location: '/simulacoes/simuladores/goal',
      size: const Size(1280, 2400),
    );
  });

  testWidgets('comparador: CDB, LCI e IPCA+ com o IR estimado', (tester) async {
    final app = AppHarness(tester, t);
    await app.run(
      () async {
        expect(find.byKey(const Key('cmp-result')), findsOneWidget);
        // 10.000 a 100% do CDI de 10% por 2 anos: 12.100 − 15% de 2.100.
        expect(textOf(tester, 'cmp-net-0'), 'R\$ 11.785,00');
        await app.press(find.byKey(const Key('cmp-add')));
        await app.settle();
        await tester.tap(find.byKey(const Key('cmp-add-stocks')));
        await app.settle();
        expect(find.byKey(const Key('cmp-net-3')), findsOneWidget);
        await type(tester, 'cmp-rate-3', '');
        expect(find.byKey(const Key('sim-invalid')), findsOneWidget);
      },
      location: '/simulacoes/simuladores/comparator',
      size: const Size(1280, 2400),
    );
  });
}
