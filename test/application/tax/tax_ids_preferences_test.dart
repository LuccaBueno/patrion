import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/tax/tax_ids_preferences.dart';
import 'package:patrion/data/repositories/shared_settings_repository.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/tax/irpf_report.dart';

import '../../helpers/test_database.dart';

/// CNPJs e tipo de ETF nas preferências compartilhadas (D-74, D-76).
/// Dados fictícios.
const etf = Asset(
  id: 'x',
  symbol: 'ETFR11',
  market: Market.b3,
  assetClass: AssetClass.etfBr,
  name: 'ETF de renda fixa',
  currency: 'BRL',
  country: 'BR',
);

void main() {
  late TestDb t;
  late TaxIdsPreferences prefs;

  setUp(() async {
    t = await TestDb.open();
    prefs = TaxIdsPreferences(SharedSettingsRepository(t.db, t.sync));
  });
  tearDown(() => t.close());

  test('tipo de ETF e CNPJ ficam guardados de forma independente', () async {
    await prefs.setEtfKind(etf, EtfKind.fixedIncome);
    await prefs.setForAsset(etf, '11.222.333/0001-81');
    var ids = await prefs.read();
    expect(ids.etfKindOf(etf), EtfKind.fixedIncome);
    expect(ids.ofAsset(etf), '11222333000181');
    await prefs.setEtfKind(etf, null);
    ids = await prefs.read();
    expect(ids.etfKindOf(etf), isNull);
    expect(ids.ofAsset(etf), '11222333000181');
    expect(
      () => prefs.setForAsset(etf, '11.222.333/0001-82'),
      throwsFormatException,
    );
  });
}
