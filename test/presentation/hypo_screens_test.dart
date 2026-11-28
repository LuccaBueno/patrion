import 'package:decimal/decimal.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/hypothetical/hypo_portfolio_service.dart';
import 'package:patrion/application/portfolio/registry_service.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/data/repositories/hypo_repositories.dart';
import 'package:patrion/data/repositories/market_repository.dart';
import 'package:patrion/data/repositories/portfolio_repositories.dart';
import 'package:patrion/domain/hypothetical/hypo_portfolio.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';

import '../helpers/app_harness.dart';
import '../helpers/test_database.dart';

Decimal d(String v) => Decimal.parse(v);

void main() {
  late TestDb t;
  late HypoPortfolioService hypo;
  late String x;
  late String y;
  late String portfolioId;

  setUp(() async {
    t = await TestDb.open();
    final registry = RegistryService(PortfolioRepositories(t.db, t.sync));
    Future<String> asset(String symbol) => registry.createAsset(
      Asset(
        id: '',
        symbol: symbol,
        market: Market.b3,
        assetClass: AssetClass.stockBr,
        name: 'Empresa $symbol',
        currency: 'BRL',
        country: 'BR',
        priceSource: PriceSource.market,
      ),
    );
    x = await asset('XXXX3');
    y = await asset('YYYY3');
    final market = MarketRepository(t.db);
    // Dois anos de pregões (dias úteis), X subindo e Y parado.
    final bars = <PriceBar>[];
    var day = LocalDate(2024, 1, 2);
    var i = 0;
    while (day.isBefore(LocalDate(2025, 12, 31))) {
      if (day.weekday <= 5) {
        for (final (symbol, price) in [
          ('XXXX3', d('10') + Decimal.fromInt(i) * d('0.01')),
          ('YYYY3', d('20')),
        ]) {
          bars.add(
            PriceBar(
              symbol: symbol,
              market: 'B3',
              refDate: day,
              close: price,
              currency: 'BRL',
              source: 'b3_cotahist',
              dataType: MarketDataType.close,
              collectedAt: '2026-11-01T12:00:00.000Z',
            ),
          );
        }
        i++;
      }
      day = day.addDays(1);
    }
    await market.savePrices(bars);
    hypo = HypoPortfolioService(HypoRepositories(t.db, t.sync));
    portfolioId = await hypo.create(
      HypoPortfolio(
        name: 'Crescimento 60/40',
        objective: 'Teste de backtest',
        startDate: LocalDate(2024, 1, 2),
        initialCapital: d('10000'),
        holdings: [
          HypoHolding(assetId: x, weightPct: d('60')),
          HypoHolding(assetId: y, weightPct: d('40')),
        ],
        rebalance: const RebalanceRule.periodic(RebalancePeriod.annual),
      ),
    );
  });

  tearDown(() => t.close());

  testWidgets('lista, backtest com resultado e execução refeita', (
    tester,
  ) async {
    final app = AppHarness(tester, t);
    await app.run(
      () async {
        expect(find.byKey(const Key('hypo-banner')), findsOneWidget);
        expect(find.text('Crescimento 60/40'), findsOneWidget);
        await app.press(find.text('Crescimento 60/40'));
        await app.settle();

        // Composição: 60% de 10.000 a R$ 10,00 = 600 ações; 40% a R$ 20,00 =
        // 200 ações.
        await app.pumpUntil(find.byKey(const Key('composition-preview')));
        expect(find.text('600'), findsOneWidget);
        expect(find.text('200'), findsOneWidget);

        await app.press(find.byKey(const Key('tab-backtest')));
        await app.settle();
        await app.press(find.byKey(const Key('bt-run')));
        await app.pumpUntil(find.byKey(const Key('backtest-result')));
        expect(find.byKey(const Key('bt-wealth-chart')), findsOneWidget);
        expect(find.byKey(const Key('bt-decomposition')), findsOneWidget);
        expect(find.textContaining('HIPOTÉTICO'), findsWidgets);
        // CDI e Ibovespa sem dados guardados: indisponíveis com motivo.
        expect(find.text('indisponível'), findsWidgets);

        await app.press(find.byKey(const Key('tab-runs')));
        await app.settle();
        final replay = find.textContaining('Refazer e conferir');
        expect(replay, findsOneWidget);
        await app.press(replay);
        await app.pumpUntil(find.byKey(const Key('bt-replay-note')));
        expect(find.textContaining('idêntico ao guardado'), findsOneWidget);

        // A cópia abre sem o resultado da original (regressão).
        await app.press(find.byKey(Key('hypo-menu-$portfolioId')));
        await app.settle();
        await app.press(find.text('Duplicar'));
        await app.settle();
        expect(find.text('Crescimento 60/40 (cópia)'), findsOneWidget);
        expect(find.byKey(const Key('backtest-result')), findsNothing);
        expect(find.byKey(const Key('bt-replay-note')), findsNothing);
      },
      location: '/simulacoes',
      size: const Size(1280, 800),
    );
  });

  testWidgets('editar: soma diferente de 100% é recusada; renomear grava', (
    tester,
  ) async {
    final app = AppHarness(tester, t);
    await app.run(
      () async {
        await app.pumpUntil(find.byKey(const Key('hypo-name')));
        await tester.enterText(find.byKey(const Key('hypo-value-0')), '70');
        await tester.pump();
        expect(find.text('Soma: 110%'), findsOneWidget);
        await app.press(find.byKey(const Key('hypo-save')));
        await app.settle();
        expect(find.textContaining('devem somar 100%'), findsOneWidget);

        await tester.enterText(find.byKey(const Key('hypo-value-0')), '60');
        await tester.enterText(
          find.byKey(const Key('hypo-name')),
          'Crescimento revisto',
        );
        await app.press(find.byKey(const Key('hypo-save')));
        await app.settle();
        final saved = await tester.runAsync(() => hypo.load(portfolioId));
        expect(saved!.name, 'Crescimento revisto');
        expect(saved.holdings, hasLength(2));
      },
      location: '/simulacoes/carteira/$portfolioId/editar',
      size: const Size(1280, 800),
    );
  });

  testWidgets('a roda do mouse rola o editor sobre qualquer campo', (
    tester,
  ) async {
    final app = AppHarness(tester, t);
    await app.run(
      () async {
        await app.pumpUntil(find.byKey(const Key('hypo-name')));
        final scrollable = find.descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        );
        ScrollPosition position() =>
            tester.state<ScrollableState>(scrollable.first).position;
        for (final target in [
          find.byKey(const Key('hypo-name')),
          find.byKey(const Key('hypo-asset-0')),
          find.byKey(const Key('hypo-value-0')),
          find.byKey(const Key('hypo-mode')),
          find.text('Real (BRL)'),
        ]) {
          position().jumpTo(0);
          await tester.pump();
          final mouse = TestPointer(1, PointerDeviceKind.mouse);
          await tester.sendEventToBinding(
            mouse.hover(tester.getCenter(target)),
          );
          await tester.sendEventToBinding(mouse.scroll(const Offset(0, 100)));
          await tester.pump();
          expect(position().pixels, 100, reason: '$target');
        }
      },
      location: '/simulacoes/carteira/$portfolioId/editar',
      size: const Size(1280, 800),
    );
  });

  testWidgets('nova carteira escolhendo o ativo na lista', (tester) async {
    final app = AppHarness(tester, t);
    await app.run(
      () async {
        await tester.enterText(find.byKey(const Key('hypo-name')), 'Só X');
        await tester.enterText(
          find.descendant(
            of: find.byKey(const Key('hypo-asset-0')),
            matching: find.byType(TextField),
          ),
          'XXXX3',
        );
        await app.settle();
        await tester.tap(find.text('XXXX3 — Empresa XXXX3').last);
        await app.settle();
        await tester.enterText(find.byKey(const Key('hypo-value-0')), '100');
        await app.press(find.byKey(const Key('hypo-save')));
        await app.settle();
        final all = await tester.runAsync(hypo.all);
        final created = all!.singleWhere((p) => p.name == 'Só X');
        expect(created.holdings.single.assetId, x);
        expect(created.holdings.single.weightPct, d('100'));
      },
      location: '/simulacoes/nova',
      size: const Size(1280, 800),
    );
  });
}
