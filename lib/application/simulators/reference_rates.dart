import 'package:decimal/decimal.dart';

import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import '../../data/repositories/market_repository.dart';
import '../../domain/market/market_data.dart';

/// Um indicador guardado, mostrado como referência para uma premissa
/// (regra 2: com a fonte e as datas). Nunca entra na conta sozinho: o
/// usuário escolhe usá-lo.
class ReferenceRate {
  const ReferenceRate({
    required this.annualPct,
    required this.refDate,
    required this.source,
    required this.collectedAt,
    required this.description,
    this.monthly = false,
  });

  /// Série mensal: a data de referência é o mês.
  final bool monthly;

  /// Taxa ao ano em %.
  final Decimal annualPct;

  /// Data de referência do último valor usado.
  final LocalDate refDate;
  final String source;
  final String collectedAt;

  /// Como foi calculado ("CDI do dia, anualizado").
  final String description;
}

class ReferenceRates {
  const ReferenceRates({this.cdi, this.ipca12m});

  /// Último CDI diário guardado, anualizado na base 252.
  final ReferenceRate? cdi;

  /// IPCA acumulado nos 12 últimos meses guardados (consecutivos).
  final ReferenceRate? ipca12m;
}

/// Lê os indicadores já guardados (`docs/FORMULAS.md` §18.5). Não baixa
/// nada.
class ReferenceRatesService {
  ReferenceRatesService(this._market);

  final MarketRepository _market;

  static final _hundred = Decimal.fromInt(100);

  Future<ReferenceRates> load() async =>
      ReferenceRates(cdi: await _cdi(), ipca12m: await _ipca());

  Future<ReferenceRate?> _cdi() async {
    final p = await _market.latestIndicator(IndicatorSeries.cdi);
    if (p == null) return null;
    final annual =
        DecimalMath.pow(
          Decimal.one + DecimalMath.divide(p.value, _hundred),
          Decimal.fromInt(252),
        ) -
        Decimal.one;
    return ReferenceRate(
      annualPct: DecimalMath.rescale(annual * _hundred),
      refDate: p.refDate,
      source: p.source,
      collectedAt: p.collectedAt,
      description: 'CDI do dia, anualizado (252 dias úteis)',
    );
  }

  Future<ReferenceRate?> _ipca() async {
    final last = await _market.latestIndicator(IndicatorSeries.ipca);
    if (last == null) return null;
    final from = LocalDate(
      last.refDate.year,
      last.refDate.month,
      1,
    ).addMonths(-11);
    final points = await _market.indicator(IndicatorSeries.ipca, from: from);
    // Um valor por mês, os 12 meses seguidos.
    final byMonth = {
      for (final p in points) p.refDate.year * 12 + p.refDate.month: p,
    };
    final end = last.refDate.year * 12 + last.refDate.month;
    var factor = Decimal.one;
    for (var m = end - 11; m <= end; m++) {
      final p = byMonth[m];
      if (p == null) return null;
      factor = DecimalMath.rescale(
        factor * (Decimal.one + DecimalMath.divide(p.value, _hundred)),
      );
    }
    return ReferenceRate(
      annualPct: DecimalMath.rescale((factor - Decimal.one) * _hundred),
      refDate: last.refDate,
      source: last.source,
      collectedAt: last.collectedAt,
      description: 'IPCA acumulado em 12 meses',
      monthly: true,
    );
  }
}
