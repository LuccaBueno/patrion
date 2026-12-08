import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/tax/tax_ids_preferences.dart';
import 'package:patrion/data/repositories/shared_settings_repository.dart';
import 'package:patrion/domain/tax/irpf_report.dart';

import '../helpers/app_harness.dart';
import '../helpers/portfolio_fixture.dart';

/// Cadastro do ativo: "Tipo de ETF" para o IR (D-76). Dados fictícios.
void main() {
  late PortfolioFixture f;

  setUp(() async => f = await PortfolioFixture.open());
  tearDown(() => f.t.close());

  testWidgets('o campo aparece só para ETF e o tipo fica guardado', (
    tester,
  ) async {
    final app = AppHarness(tester, f.t);
    await app.run(
      location: '/carteira',
      size: const Size(1280, 1400),
      () async {
        await app.tap(find.byKey(const Key('portfolio-add-asset')));
        await app.tap(find.byKey(const Key('add-full-form')));
        expect(find.byKey(const Key('asset-etf-kind')), findsNothing);
        await app.choose(find.byKey(const Key('asset-class')), 'ETFs BR');
        expect(find.byKey(const Key('asset-etf-kind')), findsOneWidget);
        await app.choose(find.byKey(const Key('asset-etf-kind')), 'Renda fixa');
        await app.type(find.byKey(const Key('asset-symbol')), 'ETFR11');
        await app.type(
          find.byKey(const Key('asset-name')),
          'ETF de renda fixa',
        );
        await app.tap(find.text('Salvar'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await app.settle();
        final etf = (await tester.runAsync(f.repos.assets.all))!
            .firstWhere((a) => a.symbol == 'ETFR11');
        final ids = (await tester.runAsync(
          TaxIdsPreferences(SharedSettingsRepository(f.t.db, f.t.sync)).read,
        ))!;
        expect(ids.etfKindOf(etf), EtfKind.fixedIncome);
      },
    );
  });
}
