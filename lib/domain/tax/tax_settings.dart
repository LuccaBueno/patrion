import 'package:decimal/decimal.dart';

/// Configurações do IR do usuário (D-77), em `shared_settings` (vão no
/// save).
class TaxSettings {
  const TaxSettings({this.dayTradeInLimit = true, this.priorLosses = const {}});

  /// As vendas de day trade de ações contam no limite mensal de isenção
  /// (critério conservador, ligado por padrão).
  final bool dayTradeInLimit;

  /// Prejuízos a compensar de antes das operações lançadas no app, por
  /// categoria de apuração (`TaxBucket.code` → valor positivo em reais).
  final Map<String, Decimal> priorLosses;

  Decimal priorLoss(String bucketCode) =>
      priorLosses[bucketCode] ?? Decimal.zero;

  TaxSettings copyWith({
    bool? dayTradeInLimit,
    Map<String, Decimal>? priorLosses,
  }) => TaxSettings(
    dayTradeInLimit: dayTradeInLimit ?? this.dayTradeInLimit,
    priorLosses: priorLosses ?? this.priorLosses,
  );

  Map<String, Object?> toJson() => {
    'day_trade_in_limit': dayTradeInLimit,
    'prior_losses': {
      for (final MapEntry(:key, :value) in priorLosses.entries)
        if (value > Decimal.zero) key: value.toString(),
    },
  };

  static TaxSettings fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const TaxSettings();
    final losses = json['prior_losses'];
    return TaxSettings(
      dayTradeInLimit: json['day_trade_in_limit'] is bool
          ? json['day_trade_in_limit']! as bool
          : true,
      priorLosses: {
        if (losses is Map<String, Object?>)
          for (final MapEntry(:key, :value) in losses.entries)
            if (value is String)
              if (Decimal.tryParse(value) case final v? when v > Decimal.zero)
                key: v,
      },
    );
  }
}
