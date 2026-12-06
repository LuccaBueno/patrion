import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';

import '../helpers/app_harness.dart';
import '../helpers/portfolio_fixture.dart';

/// Painel → Realizado: por CPF e por corretora (REVISAO I-3). Dados
/// fictícios; relógio falso do banco de teste (17/10/2026).
void main() {
  late PortfolioFixture f;

  setUp(() async => f = await PortfolioFixture.open());
  tearDown(() => f.t.close());

  testWidgets('soma por CPF com preço médio único e alterna para a visão '
      'por corretora', (tester) async {
    await tester.runAsync(() async {
      // 100 a 10 na conta principal e 100 a 20 na secundária; venda de 100
      // a 25 na secundária.
      await f.add(
        f.draft(OperationType.buy, '2026-02-02', qty: '100', price: '10'),
      );
      await f.add(
        f.draft(
          OperationType.buy,
          '2026-02-03',
          account: f.account2,
          qty: '100',
          price: '20',
        ),
      );
      await f.add(
        f.draft(
          OperationType.sell,
          '2026-03-10',
          account: f.account2,
          qty: '100',
          price: '25',
        ),
      );
    });
    final app = AppHarness(tester, f.t);
    await app.run(
      location: '/painel/realizado',
      size: const Size(1280, 2000),
      () async {
        await app.pumpUntil(find.byKey(const Key('realized-tab')));
        String text(String key) {
          final rich = find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(Text),
          );
          return tester.widget<Text>(rich.first).data!;
        }

        // Por CPF: custo pelo preço médio de 15.
        expect(text('realized-total-BRL'), contains('1.000,00'));
        expect(find.textContaining('R\$ 15,00'), findsWidgets);

        await app.tap(find.byKey(const Key('realized-view-account')));
        // Por corretora: custo de 20 na secundária.
        expect(text('realized-total-BRL'), contains('500,00'));
        expect(find.byKey(const Key('realized-accounts')), findsOneWidget);
        expect(find.text('Corretora Exemplo · Secundária'), findsOneWidget);
      },
    );
  });
}
