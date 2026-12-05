import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/data/repositories/market_repository.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';

import '../helpers/app_harness.dart';
import '../helpers/portfolio_fixture.dart';

/// Eventos em ações pendentes no Painel e na página do ativo (REVISAO I-4).
/// Dados fictícios; o relógio das telas é o falso do banco de teste
/// (17/10/2026).
void main() {
  late PortfolioFixture f;

  setUp(() async => f = await PortfolioFixture.open());
  tearDown(() => f.t.close());

  CorporateEvent split(String com, String factor) => CorporateEvent(
    symbol: 'PETR4',
    market: 'B3',
    kind: CorporateEventKind.split,
    comDate: LocalDate.parse(com),
    exDate: LocalDate.parse(com).addDays(1),
    factor: Decimal.parse(factor),
    source: 'b3_events',
    seq: 0,
    status: CorporateEventStatus.paid,
    collectedAt: '2026-10-01T12:00:00.000Z',
  );

  testWidgets('Painel: evento pendente com "Lançar"; nada é gravado até '
      'confirmar no editor', (tester) async {
    await tester.runAsync(() async {
      await f.add(
        f.draft(OperationType.buy, '2026-03-02', qty: '100', price: '30'),
      );
      await MarketRepository(
        f.t.db,
      ).replaceEvents('PETR4', 'B3', 'b3_events', [split('2026-03-09', '2')]);
    });
    final app = AppHarness(tester, f.t);
    await app.run(size: const Size(1280, 2400), () async {
      await app.pumpUntil(find.byKey(const Key('pending-events')));
      expect(find.text('Desdobramento 1:2 de PETR4'), findsOneWidget);
      expect(
        find.textContaining('Data ex 10/03/2026 · Corretora Exemplo'),
        findsOneWidget,
      );
      expect(find.textContaining('100 → 200'), findsOneWidget);

      // Mostrar não grava nada.
      final before = (await tester.runAsync(f.repos.operations.all))!;
      expect(before.map((o) => o.type), [OperationType.buy]);

      // "Lançar" abre o editor preenchido; Cancelar não grava.
      await app.tap(
        find.byKey(Key('pending-event-launch-${f.petr}-${f.account}')),
      );
      expect(find.text('Lançar desdobramento'), findsOneWidget);
      String field(String key) =>
          tester.widget<TextFormField>(find.byKey(Key(key))).controller!.text;
      expect(field('op-ratio-from'), '1');
      expect(field('op-ratio-to'), '2');
      expect(field('op-date'), '10/03/2026');
      await app.tap(find.text('Cancelar'));
      expect((await tester.runAsync(f.repos.operations.all))!.length, 1);

      // Confirmar grava a operação e o aviso some.
      await app.tap(
        find.byKey(Key('pending-event-launch-${f.petr}-${f.account}')),
      );
      await app.tap(find.text('Salvar'));
      for (var i = 0; i < 100; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
        if (find.byKey(const Key('pending-events')).evaluate().isEmpty) break;
      }
      expect(find.byKey(const Key('pending-events')), findsNothing);
    });
    final ops = (await tester.runAsync(f.repos.operations.all))!;
    final saved = ops.singleWhere((o) => o.type == OperationType.split);
    expect(saved.tradeDate, LocalDate(2026, 3, 10));
    expect((saved.ratioFrom, saved.ratioTo), (dec('1'), dec('2')));
    expect(saved.notes, 'Lançado dos eventos da B3 (data-com 09/03/2026)');
  });

  testWidgets('página do ativo mostra o evento pendente', (tester) async {
    await tester.runAsync(() async {
      await f.add(
        f.draft(OperationType.buy, '2026-03-02', qty: '100', price: '30'),
      );
      await MarketRepository(
        f.t.db,
      ).replaceEvents('PETR4', 'B3', 'b3_events', [split('2026-03-09', '2')]);
    });
    final app = AppHarness(tester, f.t);
    await app.run(
      location: '/carteira/ativo/${f.petr}',
      size: const Size(1280, 2400),
      () async {
        await app.pumpUntil(find.byKey(const Key('pending-events')));
        expect(find.text('Desdobramento 1:2 de PETR4'), findsOneWidget);
        expect(
          find.byKey(Key('pending-event-launch-${f.petr}-${f.account}')),
          findsOneWidget,
        );
      },
    );
  });
}
