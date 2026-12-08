import 'package:decimal/decimal.dart';

/// Configurações do IR do usuário (D-77), em `shared_settings` (vão no
/// save).
class TaxSettings {
  const TaxSettings({
    this.dayTradeInLimit = true,
    this.priorLosses = const {},
    this.creditCountries = defaultCreditCountries,
  });

  /// Países marcados por padrão: os EUA, com reciprocidade reconhecida pela
  /// Receita (Ato Declaratório SRF nº 28/2000).
  static const defaultCreditCountries = {'US'};

  /// As vendas de day trade de ações contam no limite mensal de isenção
  /// (critério conservador, ligado por padrão).
  final bool dayTradeInLimit;

  /// Prejuízos a compensar de antes das operações lançadas no app, por
  /// categoria de apuração (`TaxBucket.code` → valor positivo em reais).
  final Map<String, Decimal> priorLosses;

  /// Países (ISO 3166 alfa-2) com acordo para evitar a dupla tributação
  /// ou reciprocidade: só o imposto pago neles é deduzido no ajuste anual
  /// do exterior (Lei 14.754/2023, art. 4º; D-82).
  final Set<String> creditCountries;

  bool allowsCredit(String country) =>
      creditCountries.contains(country.trim().toUpperCase());

  Decimal priorLoss(String bucketCode) =>
      priorLosses[bucketCode] ?? Decimal.zero;

  TaxSettings copyWith({
    bool? dayTradeInLimit,
    Map<String, Decimal>? priorLosses,
    Set<String>? creditCountries,
  }) => TaxSettings(
    dayTradeInLimit: dayTradeInLimit ?? this.dayTradeInLimit,
    priorLosses: priorLosses ?? this.priorLosses,
    creditCountries: creditCountries ?? this.creditCountries,
  );

  Map<String, Object?> toJson() => {
    'day_trade_in_limit': dayTradeInLimit,
    'prior_losses': {
      for (final MapEntry(:key, :value) in priorLosses.entries)
        if (value > Decimal.zero) key: value.toString(),
    },
    'credit_countries': (creditCountries.toList()..sort()),
  };

  static TaxSettings fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const TaxSettings();
    final losses = json['prior_losses'];
    final countries = json['credit_countries'];
    return TaxSettings(
      // Sem o campo (configuração de antes da 1.9.1): os EUA marcados.
      creditCountries: countries is List
          ? {
              for (final c in countries)
                if (c is String && c.trim().length == 2) c.trim().toUpperCase(),
            }
          : defaultCreditCountries,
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
