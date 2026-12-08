import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';

import '../helpers/app_harness.dart';
import '../helpers/portfolio_fixture.dart';

/// Imposto → Apuração mensal e DARF, Exterior (IR parte B). Dados
/// fictícios; relógio falso de 17/10/2026, ano sugerido 2025.
void main() {
  late PortfolioFixture f;

  setUp(() async => f = await PortfolioFixture.open());
  tearDown(() => f.t.close());

  testWidgets('DARF do mês, marcar como pago, copiar e prejuízo anterior', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await f.add(
        f.draft(OperationType.buy, '2024-03-01', qty: '3000', price: '10'),
      );
      // Fev/2025: 2.500 a 12 = 30.000 de vendas, lucro de 5.000 → 750,
      // menos 1,50 de IRRF calculado (0,005%) = 748,50.
      await f.add(
        f.draft(OperationType.sell, '2025-02-10', qty: '2500', price: '12'),
      );
    });
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final app = AppHarness(tester, f.t);
    await app.run(
      location: '/imposto-de-renda',
      size: const Size(1600, 2200),
      () async {
        await app.pumpUntil(find.byKey(const Key('tax-assets')));
        await app.tap(find.byKey(const Key('tax-tab-monthly')));
        await app.pumpUntil(find.byKey(const Key('tax-darfs')));
        const key = '6015-2025-02';
        expect(find.text('R\$ 748,50'), findsWidgets);
        expect(find.text('31/03/2025'), findsOneWidget);
        // Vencido em relação ao relógio de 2026.
        expect(
          tester
              .widget<Text>(find.byKey(const Key('tax-darf-status-$key')))
              .data,
          startsWith('Vencido'),
        );
        await app.tap(find.byTooltip('Copiar').first);
        expect(copied, contains('Código da receita: 6015'));
        expect(copied, contains('Período de apuração: 28/02/2025'));
        expect(copied, contains('Valor do principal: 748,50'));

        await app.tap(find.byKey(const Key('tax-darf-pay-$key')));
        await tester.enterText(
          find.byKey(const Key('tax-pay-date')),
          '28/03/2025',
        );
        await tester.tap(find.text('Salvar'));
        await app.pumpUntil(find.text('Pago em 28/03/2025'));
        await app.tap(find.byKey(const Key('tax-darf-unpay-$key')));
        await app.pumpUntil(find.byKey(const Key('tax-darf-pay-$key')));

        // Prejuízo de antes do app: 5.000 nas operações comuns zera o DARF.
        await app.tap(find.byKey(const Key('tax-settings')));
        await tester.enterText(
          find.byKey(const Key('tax-prior-loss-common')),
          '5000',
        );
        await tester.tap(find.byKey(const Key('tax-settings-save')));
        await app.pumpUntil(find.textContaining('Nenhum DARF no ano'));

        await app.tap(find.byKey(const Key('tax-tab-foreign')));
        expect(find.byKey(const Key('tax-foreign-empty')), findsOneWidget);
      },
    );
  });

  testWidgets('cabe numa janela de 1280 × 900 em todas as abas', (
    tester,
  ) async {
    final app = AppHarness(tester, f.t);
    await app.run(location: '/imposto-de-renda', () async {
      await app.pumpUntil(find.byKey(const Key('tax-disclaimer')));
      for (final tab in [
        'tax-tab-assets',
        'tax-tab-income',
        'tax-tab-variable',
        'tax-tab-monthly',
        'tax-tab-foreign',
      ]) {
        await app.tap(find.byKey(Key(tab)));
      }
      expect(tester.takeException(), isNull);
      // O título não fica espremido pelas ações do cabeçalho.
      expect(
        tester.getSize(find.text('Imposto de Renda')).width,
        greaterThan(150),
      );
    });
  });

  testWidgets('declaração anual: saldo de IRRF não compensado, com copiar; '
      'países com acordo nas configurações (EUA marcado)', (tester) async {
    await tester.runAsync(() async {
      await f.add(
        f.draft(OperationType.buy, '2024-03-01', qty: '3000', price: '10'),
      );
      // Dez/2025: venda com prejuízo e R$ 50 de IRRF lançado.
      await f.add(
        f.draft(OperationType.sell, '2025-12-01', qty: '2500', price: '9'),
      );
      await f.add(
        f.draft(OperationType.withholding, '2025-12-01', gross: '50'),
      );
    });
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final app = AppHarness(tester, f.t);
    await app.run(
      location: '/imposto-de-renda',
      size: const Size(1600, 2200),
      () async {
        await app.pumpUntil(find.byKey(const Key('tax-assets')));
        await app.tap(find.byKey(const Key('tax-tab-variable')));
        await app.pumpUntil(find.byKey(const Key('tax-irrf-annual')));
        expect(
          tester
              .widget<Text>(find.byKey(const Key('tax-irrf-annual-leftover')))
              .data,
          'R\$ 50,00',
        );
        await app.tap(find.byKey(const Key('tax-copy-irrf')));
        expect(copied, contains('Não compensado até dezembro: R\$ 50,00'));
        expect(copied, contains('12/2025: R\$ 50,00'));

        await app.tap(find.byKey(const Key('tax-settings')));
        final us = tester.widget<FilterChip>(
          find.byKey(const Key('tax-credit-country-US')),
        );
        expect(us.selected, isTrue);
        final ie = tester.widget<FilterChip>(
          find.byKey(const Key('tax-credit-country-IE')),
        );
        expect(ie.selected, isFalse);
      },
    );
  });
}
