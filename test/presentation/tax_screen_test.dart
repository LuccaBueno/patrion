import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/presentation/providers.dart';
import 'package:patrion/presentation/services/file_dialogs.dart';

import '../helpers/app_harness.dart';
import '../helpers/portfolio_fixture.dart';

/// Tela Imposto de Renda (IR parte A). Dados fictícios; relógio falso do
/// banco de teste (17/10/2026), então o ano sugerido é 2025.
class _Dialogs implements FileDialogs {
  final saved = <String, Uint8List>{};

  @override
  Future<String?> saveBytes({
    required String dialogTitle,
    required String suggestedName,
    required String extension,
    required Uint8List bytes,
  }) async {
    saved[suggestedName] = bytes;
    return 'C:\\teste\\$suggestedName';
  }

  @override
  Future<String?> pickFile({
    required String dialogTitle,
    required List<String> extensions,
  }) async => null;

  @override
  Future<List<String>> pickFiles({
    required String dialogTitle,
    required List<String> extensions,
  }) async => const [];

  @override
  Future<String?> pickDirectory({required String dialogTitle}) async => null;
}

void main() {
  late PortfolioFixture f;

  setUp(() async => f = await PortfolioFixture.open());
  tearDown(() => f.t.close());

  testWidgets('bens, CNPJ, copiar, rendimentos, lucro isento e exportação', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await f.add(
        f.draft(OperationType.buy, '2024-03-01', qty: '1000', price: '10'),
      );
      await f.add(
        f.draft(
          OperationType.buy,
          '2025-02-03',
          account: f.account2,
          qty: '1000',
          price: '20',
        ),
      );
      // Venda de 500 a 30 = 15.000 no mês: lucro de 7.500 isento.
      await f.add(
        f.draft(OperationType.sell, '2025-05-10', qty: '500', price: '30'),
      );
      await f.add(f.draft(OperationType.dividend, '2025-06-15', gross: '120'));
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
    final dialogs = _Dialogs();
    final app = AppHarness(tester, f.t);
    await app.run(
      location: '/imposto-de-renda',
      size: const Size(1400, 2200),
      overrides: [fileDialogsProvider.overrideWithValue(dialogs)],
      () async {
        await app.pumpUntil(find.byKey(const Key('tax-assets')));
        expect(find.byKey(const Key('tax-disclaimer')), findsOneWidget);
        expect(
          find.textContaining(
            'Confira com o informe da corretora e com a '
            'Receita',
          ),
          findsOneWidget,
        );
        expect(find.text('Ano 2025'), findsOne);
        // 2025 está confirmado: sem o aviso de regras provisórias.
        expect(find.byKey(const Key('tax-notes')), findsNothing);

        // PETR4: 2.000 por (10.000 + 20.000) ÷ 2.000 = 15; vendem-se 500.
        final card = find.byKey(Key('tax-asset-${f.petr}'));
        expect(card, findsOneWidget);
        expect(
          find.descendant(of: card, matching: find.text('03.01')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: find.text('R\$ 10.000,00')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: card, matching: find.text('R\$ 22.500,00')),
          findsOneWidget,
        );

        // CNPJ inválido é recusado; o válido aparece formatado.
        await app.tap(find.byKey(Key('tax-cnpj-${f.petr}')));
        await tester.enterText(
          find.byKey(const Key('tax-cnpj-field')),
          '11.222.333/0001-82',
        );
        await app.tap(find.text('Salvar'));
        expect(find.text('CNPJ inválido: confira os dígitos.'), findsOne);
        await tester.enterText(
          find.byKey(const Key('tax-cnpj-field')),
          '11222333000181',
        );
        await tester.tap(find.text('Salvar'));
        await app.pumpUntil(find.text('11.222.333/0001-81'));
        expect(find.byKey(const Key('tax-cnpj-field')), findsNothing);

        await app.tap(find.byKey(Key('tax-copy-${f.petr}')));
        expect(copied, contains('Grupo: 03 - Participações Societárias'));
        expect(copied, contains('CNPJ da emissora: 11.222.333/0001-81'));
        expect(copied, contains('Situação em 31/12/2024: 10.000,00'));
        expect(copied, contains('Situação em 31/12/2025: 22.500,00'));

        await app.tap(find.byKey(const Key('tax-tab-income')));
        expect(find.byKey(const Key('tax-income-dividends')), findsOneWidget);
        await app.tap(find.byKey(Key('tax-copy-income-${f.petr}')));
        expect(copied, contains('Linha: 09 - Lucros e dividendos recebidos'));
        expect(copied, contains('Valor bruto: 120,00'));

        await app.tap(find.byKey(const Key('tax-tab-variable')));
        expect(
          tester.widget<Text>(find.byKey(const Key('tax-exempt-total'))).data,
          'R\$ 7.500,00',
        );

        // Configurações do IR: o day trade no limite vem ligado.
        expect(find.textContaining('inclusive as de day trade'), findsOne);
        await app.tap(find.byKey(const Key('tax-settings')));
        final toggle = find.byKey(const Key('tax-daytrade-in-limit'));
        expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
        await app.tap(toggle);
        await tester.tap(find.byKey(const Key('tax-settings-save')));
        await app.pumpUntil(find.textContaining('contam só as vendas'));

        await app.tap(find.byKey(const Key('tax-export')));
        await app.tap(find.byKey(const Key('tax-export-csv')));
        final csv = utf8.decode(
          dialogs.saved['patrion-imposto-de-renda-2025.csv']!.sublist(3),
        );
        expect(csv, contains('Bens e Direitos em 31/12/2025'));
        expect(csv, contains('03;01;PETR4'));
        expect(csv, contains('Total (linha 20);;;;7.500,00'));

        await tester.runAsync(() async {
          await tester.tap(find.byKey(const Key('tax-export')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('tax-export-pdf')));
          for (
            var i = 0;
            i < 100 &&
                !dialogs.saved.containsKey('patrion-imposto-de-renda-2025.pdf');
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump();
          }
        });
        final pdf = dialogs.saved['patrion-imposto-de-renda-2025.pdf']!;
        expect(ascii.decode(pdf.sublist(0, 5)), '%PDF-');

        // 2026: regras provisórias com aviso.
        await app.settle();
        await app.choose(
          find.byKey(const Key('tax-year')),
          'Ano-calendário 2026 (declaração 2027)',
        );
        await app.pumpUntil(find.byKey(const Key('tax-notes')));
      },
    );
  });
}
