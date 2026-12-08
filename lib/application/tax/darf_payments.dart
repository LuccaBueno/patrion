import 'dart:convert';

import 'package:decimal/decimal.dart';

import '../../core/time/local_date.dart';
import '../../data/repositories/shared_settings_repository.dart';
import '../../domain/settings/shared_setting.dart';

/// Pagamento de um DARF marcado pelo usuário (D-79).
class DarfPayment {
  const DarfPayment({required this.paidOn, required this.amount});

  final LocalDate paidOn;

  /// Valor pago (com multa e juros, se houver).
  final Decimal amount;
}

/// Histórico "pago/não pago" dos DARFs, em `shared_settings` com uma chave
/// por DARF (`tax.darf.6015-2025-03`): marcações feitas nos dois PCs em
/// DARFs diferentes não se sobrescrevem na sincronização.
class DarfPayments {
  const DarfPayments(this._settings);

  static const prefix = 'tax.darf.';

  final SharedSettingsRepository _settings;

  /// Chave do DARF (`Darf.key`) → pagamento.
  Stream<Map<String, DarfPayment>> watch() =>
      _settings.watchAll().map(_parseAll);

  Future<void> markPaid(String darfKey, DarfPayment payment) => _settings.put(
    '$prefix$darfKey',
    jsonEncode({
      'paid_on': payment.paidOn.toString(),
      'amount': payment.amount.toString(),
    }),
  );

  Future<void> markUnpaid(String darfKey) =>
      _settings.remove('$prefix$darfKey');

  static Map<String, DarfPayment> _parseAll(List<SharedSetting> all) => {
    for (final s in all)
      if (s.key.startsWith(prefix))
        s.key.substring(prefix.length): ?_parse(s.valueJson),
  };

  static DarfPayment? _parse(String json) {
    try {
      final v = jsonDecode(json);
      if (v is! Map<String, Object?>) return null;
      final date = v['paid_on'];
      final amount = v['amount'];
      if (date is! String || amount is! String) return null;
      final value = Decimal.tryParse(amount);
      if (value == null) return null;
      return DarfPayment(paidOn: LocalDate.parse(date), amount: value);
    } on FormatException {
      return null;
    }
  }
}
