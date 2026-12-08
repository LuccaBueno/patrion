import 'dart:convert';

import '../../data/repositories/shared_settings_repository.dart';
import '../../domain/tax/tax_settings.dart';

/// Configurações do IR (D-77), em `shared_settings` com a chave
/// `tax.settings`.
class TaxSettingsPreferences {
  const TaxSettingsPreferences(this._settings);

  static const key = 'tax.settings';

  final SharedSettingsRepository _settings;

  Stream<TaxSettings> watch() => _settings.watchAll().map(
    (all) => _parse(all.where((s) => s.key == key).firstOrNull?.valueJson),
  );

  Future<TaxSettings> read() async =>
      _parse((await _settings.get(key))?.valueJson);

  Future<void> save(TaxSettings settings) =>
      _settings.put(key, jsonEncode(settings.toJson()));

  static TaxSettings _parse(String? json) {
    if (json == null) return const TaxSettings();
    try {
      return TaxSettings.fromJson(jsonDecode(json));
    } on FormatException {
      return const TaxSettings();
    }
  }
}
