import 'dart:convert';

import '../../data/repositories/shared_settings_repository.dart';
import '../../domain/portfolio/entities.dart';
import '../../domain/settings/shared_setting.dart';
import '../../domain/tax/cnpj.dart';
import '../../domain/tax/irpf_report.dart';

/// CNPJs de emissoras, fundos e custodiantes para o Imposto de Renda
/// (DECISIONS D-74). Ficam em `shared_settings` (vão no save, sem mudança
/// de schema), pela chave natural do ativo e da instituição:
/// `{"assets": {"PETR4|B3": "33000167000101"}, "institutions":
/// {"corretora x": "..."}}`.
class TaxIdsPreferences {
  const TaxIdsPreferences(this._settings);

  static const key = 'tax.cnpjs';

  /// Tipo de cada ETF da B3 (D-76): `{"BOVA11|B3": "equity"}`.
  static const etfKey = 'tax.etf_kinds';

  final SharedSettingsRepository _settings;

  Stream<TaxIds> watch() => _settings.watchAll().map(_from);

  Future<TaxIds> read() async => _parse(
    (await _settings.get(key))?.valueJson,
    (await _settings.get(etfKey))?.valueJson,
  );

  /// Grava o tipo do ETF; nulo apaga.
  Future<void> setEtfKind(Asset asset, EtfKind? kind) async {
    final current = Map.of((await read()).etfKinds);
    if (kind == null) {
      current.remove(asset.naturalKey);
    } else {
      current[asset.naturalKey] = kind;
    }
    if (current.isEmpty) {
      await _settings.remove(etfKey);
    } else {
      await _settings.put(
        etfKey,
        jsonEncode({
          for (final MapEntry(:key, :value) in current.entries) key: value.code,
        }),
      );
    }
  }

  /// Grava o CNPJ do ativo; vazio apaga. Lança [FormatException] se o CNPJ
  /// for inválido.
  Future<void> setForAsset(Asset asset, String? cnpj) => _update(
    (ids) => (_put(ids.assets, asset.naturalKey, cnpj), ids.institutions),
  );

  /// Grava o CNPJ da instituição; vazio apaga.
  Future<void> setForInstitution(Institution institution, String? cnpj) =>
      _update(
        (ids) =>
            (ids.assets, _put(ids.institutions, institution.nameKey, cnpj)),
      );

  Future<void> _update(
    (Map<String, String>, Map<String, String>) Function(TaxIds) change,
  ) async {
    final (assets, institutions) = change(await read());
    if (assets.isEmpty && institutions.isEmpty) {
      await _settings.remove(key);
      return;
    }
    await _settings.put(
      key,
      jsonEncode({'assets': assets, 'institutions': institutions}),
    );
  }

  static Map<String, String> _put(
    Map<String, String> current,
    String naturalKey,
    String? cnpj,
  ) {
    final out = Map.of(current);
    final clean = cnpj == null ? '' : Cnpj.clean(cnpj);
    if (clean.isEmpty) {
      out.remove(naturalKey);
    } else if (!Cnpj.isValid(clean)) {
      throw const FormatException('CNPJ inválido');
    } else {
      out[naturalKey] = clean;
    }
    return out;
  }

  static TaxIds _from(List<SharedSetting> all) => _parse(
    all.where((s) => s.key == key).firstOrNull?.valueJson,
    all.where((s) => s.key == etfKey).firstOrNull?.valueJson,
  );

  static Object? _decode(String? json) {
    if (json == null) return null;
    try {
      return jsonDecode(json);
    } on FormatException {
      return null;
    }
  }

  static TaxIds _parse(String? json, String? etfJson) {
    final etf = _decode(etfJson);
    final etfKinds = {
      if (etf is Map<String, Object?>)
        for (final MapEntry(:key, :value) in etf.entries)
          key: ?EtfKind.byCode(value is String ? value : null),
    };
    final value = _decode(json);
    if (value is! Map<String, Object?>) return TaxIds(etfKinds: etfKinds);
    Map<String, String> map(Object? m) => {
      if (m is Map<String, Object?>)
        for (final MapEntry(:key, :value) in m.entries)
          if (value is String && Cnpj.isValid(value)) key: value,
    };
    return TaxIds(
      assets: map(value['assets']),
      institutions: map(value['institutions']),
      etfKinds: etfKinds,
    );
  }
}
