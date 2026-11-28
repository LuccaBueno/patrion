import 'package:decimal/decimal.dart';

import '../../core/errors/app_error.dart';
import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import '../portfolio/codes.dart';

/// Comparador de investimentos (SPEC §14; `docs/FORMULAS.md` §18.4):
/// retorno, risco, liquidez, custos e tributação estimada, com as premissas
/// do usuário. Hipotético; o IR é uma estimativa simplificada.

/// Como a rentabilidade é informada.
enum ReturnMode implements Coded {
  /// Taxa fixa ao ano.
  prefixed('prefixed'),

  /// Percentual do CDI (100 = 100% do CDI).
  cdiPct('cdi_pct'),

  /// IPCA mais uma taxa ao ano.
  ipcaPlus('ipca_plus');

  const ReturnMode(this.code);

  @override
  final String code;

  String get label => switch (this) {
    ReturnMode.prefixed => 'Taxa fixa (% a.a.)',
    ReturnMode.cdiPct => '% do CDI',
    ReturnMode.ipcaPlus => 'IPCA + % a.a.',
  };
}

/// Regra de IR (pessoa física) sobre o ganho no resgate.
enum TaxRule implements Coded {
  /// Tabela regressiva da renda fixa: 22,5% até 180 dias, 20% até 360,
  /// 17,5% até 720 e 15% acima.
  regressive('regressive'),

  /// Isento (LCI, LCA, CRI, CRA, debêntures incentivadas).
  exempt('exempt'),

  /// 15% sobre o ganho (ações, ETFs e fundos de ações).
  flat15('flat_15'),

  /// 20% sobre o ganho de capital (cotas de FII).
  flat20('flat_20'),

  /// Alíquota informada.
  custom('custom');

  const TaxRule(this.code);

  @override
  final String code;

  String get label => switch (this) {
    TaxRule.regressive => 'Regressivo (renda fixa)',
    TaxRule.exempt => 'Isento',
    TaxRule.flat15 => '15% sobre o ganho',
    TaxRule.flat20 => '20% sobre o ganho',
    TaxRule.custom => 'Outra alíquota',
  };

  /// Alíquota em % para um prazo de [days] dias corridos.
  Decimal ratePct(int days, Decimal? customPct) => switch (this) {
    TaxRule.regressive =>
      days <= 180
          ? Decimal.parse('22.5')
          : days <= 360
          ? Decimal.fromInt(20)
          : days <= 720
          ? Decimal.parse('17.5')
          : Decimal.fromInt(15),
    TaxRule.exempt => Decimal.zero,
    TaxRule.flat15 => Decimal.fromInt(15),
    TaxRule.flat20 => Decimal.fromInt(20),
    TaxRule.custom => customPct ?? Decimal.zero,
  };
}

enum Liquidity implements Coded {
  daily('daily'),
  short('short'),
  month('month'),
  maturity('maturity');

  const Liquidity(this.code);

  @override
  final String code;

  String get label => switch (this) {
    Liquidity.daily => 'Diária',
    Liquidity.short => 'D+1 a D+2',
    Liquidity.month => 'Até 30 dias',
    Liquidity.maturity => 'Só no vencimento',
  };
}

enum RiskLevel implements Coded {
  low('low'),
  medium('medium'),
  high('high');

  const RiskLevel(this.code);

  @override
  final String code;

  String get label => switch (this) {
    RiskLevel.low => 'Baixo',
    RiskLevel.medium => 'Médio',
    RiskLevel.high => 'Alto',
  };
}

/// Um investimento comparado.
class ComparatorOption {
  const ComparatorOption({
    required this.name,
    required this.mode,
    required this.ratePct,
    required this.taxRule,
    this.customTaxPct,
    required this.adminFeePct,
    required this.entryCostPct,
    required this.liquidity,
    required this.risk,
    this.volatilityPct,
  });

  final String name;
  final ReturnMode mode;

  /// Taxa ao ano, % do CDI ou taxa acima do IPCA, conforme [mode].
  final Decimal ratePct;
  final TaxRule taxRule;
  final Decimal? customTaxPct;

  /// Custo anual sobre o saldo (administração, custódia).
  final Decimal adminFeePct;

  /// Custo na entrada, sobre o valor aplicado.
  final Decimal entryCostPct;
  final Liquidity liquidity;
  final RiskLevel risk;

  /// Volatilidade anual estimada pelo usuário (opcional).
  final Decimal? volatilityPct;

  Map<String, Object?> toJson() => {
    'name': name,
    'mode': mode.code,
    'rate_pct': ratePct.toString(),
    'tax_rule': taxRule.code,
    'custom_tax_pct': customTaxPct?.toString(),
    'admin_fee_pct': adminFeePct.toString(),
    'entry_cost_pct': entryCostPct.toString(),
    'liquidity': liquidity.code,
    'risk': risk.code,
    'volatility_pct': volatilityPct?.toString(),
  };

  static ComparatorOption fromJson(Map<String, Object?> j) {
    Decimal? dec(String k) =>
        j[k] == null ? null : Decimal.parse(j[k]! as String);
    return ComparatorOption(
      name: j['name']! as String,
      mode: byCode(ReturnMode.values, j['mode']! as String),
      ratePct: dec('rate_pct')!,
      taxRule: byCode(TaxRule.values, j['tax_rule']! as String),
      customTaxPct: dec('custom_tax_pct'),
      adminFeePct: dec('admin_fee_pct') ?? Decimal.zero,
      entryCostPct: dec('entry_cost_pct') ?? Decimal.zero,
      liquidity: byCode(Liquidity.values, j['liquidity']! as String),
      risk: byCode(RiskLevel.values, j['risk']! as String),
      volatilityPct: dec('volatility_pct'),
    );
  }
}

class ComparatorInput {
  const ComparatorInput({
    required this.start,
    required this.amount,
    required this.months,
    required this.cdiPct,
    required this.ipcaPct,
    required this.options,
  });

  /// Data da aplicação (hoje), para contar os dias do IR.
  final LocalDate start;
  final Decimal amount;
  final int months;

  /// Premissa do CDI ao ano no período.
  final Decimal cdiPct;

  /// Premissa do IPCA ao ano no período (também desconta a inflação).
  final Decimal ipcaPct;
  final List<ComparatorOption> options;

  void validate() {
    if (months < 1 || months > 100 * 12) {
      throw const DataError('O prazo vai de 1 mês a 100 anos.');
    }
    if (amount <= Decimal.zero) {
      throw const DataError('Informe o valor aplicado.');
    }
    if (options.isEmpty) {
      throw const DataError('Inclua pelo menos um investimento.');
    }
  }
}

class ComparatorRow {
  const ComparatorRow({
    required this.option,
    required this.grossAnnualPct,
    required this.grossFinal,
    required this.costs,
    required this.taxRatePct,
    required this.tax,
    required this.netFinal,
    required this.netAnnualPct,
    required this.realAnnualPct,
  });

  final ComparatorOption option;

  /// Rentabilidade bruta equivalente ao ano.
  final Decimal grossAnnualPct;

  /// Valor final sem custos nem IR.
  final Decimal grossFinal;

  /// Custos de entrada e de administração no período.
  final Decimal costs;
  final Decimal taxRatePct;
  final Decimal tax;

  /// Valor final depois dos custos e do IR estimado.
  final Decimal netFinal;
  final Decimal netAnnualPct;

  /// Acima da inflação (IPCA da premissa).
  final Decimal realAnnualPct;
}

abstract final class Comparator {
  static final _hundred = Decimal.fromInt(100);

  /// Taxa bruta ao ano em %, conforme o modo.
  static Decimal grossAnnualPct(ComparatorOption o, ComparatorInput input) {
    Decimal frac(Decimal v) => DecimalMath.divide(v, _hundred);
    switch (o.mode) {
      case ReturnMode.prefixed:
        return o.ratePct;
      case ReturnMode.cdiPct:
        // O percentual incide sobre a taxa diária (base 252).
        final daily =
            DecimalMath.pow(
              Decimal.one + frac(input.cdiPct),
              DecimalMath.divide(Decimal.one, Decimal.fromInt(252)),
            ) -
            Decimal.one;
        final annual =
            DecimalMath.pow(
              Decimal.one + daily * frac(o.ratePct),
              Decimal.fromInt(252),
            ) -
            Decimal.one;
        return DecimalMath.rescale(annual * _hundred);
      case ReturnMode.ipcaPlus:
        final annual =
            (Decimal.one + frac(input.ipcaPct)) *
                (Decimal.one + frac(o.ratePct)) -
            Decimal.one;
        return annual * _hundred;
    }
  }

  static List<ComparatorRow> run(ComparatorInput input) {
    input.validate();
    Decimal frac(Decimal v) => DecimalMath.divide(v, _hundred);
    final years = DecimalMath.divide(
      Decimal.fromInt(input.months),
      Decimal.fromInt(12),
    );
    final days = input.start.addMonths(input.months).daysSince(input.start);
    final rows = <ComparatorRow>[];
    for (final o in input.options) {
      final g = frac(grossAnnualPct(o, input));
      final fee = frac(o.adminFeePct);
      final entry = frac(o.entryCostPct);
      if (g <= -Decimal.one || fee >= Decimal.one || entry >= Decimal.one) {
        throw DataError('Premissas inválidas em ${o.name}.');
      }
      final grossFinal = DecimalMath.rescale(
        input.amount * DecimalMath.pow(Decimal.one + g, years),
      );
      final preTax = DecimalMath.rescale(
        input.amount *
            (Decimal.one - entry) *
            DecimalMath.pow((Decimal.one + g) * (Decimal.one - fee), years),
      );
      final gain = preTax - input.amount;
      final rate = o.taxRule.ratePct(days, o.customTaxPct);
      final tax = gain > Decimal.zero
          ? DecimalMath.roundHalfUp(gain * frac(rate))
          : Decimal.zero;
      final net = preTax - tax;
      final netAnnual = net <= Decimal.zero
          ? -Decimal.one
          : DecimalMath.pow(
                  DecimalMath.divide(net, input.amount),
                  DecimalMath.divide(
                    Decimal.fromInt(12),
                    Decimal.fromInt(input.months),
                  ),
                ) -
                Decimal.one;
      final real =
          DecimalMath.divide(
            Decimal.one + netAnnual,
            Decimal.one + frac(input.ipcaPct),
          ) -
          Decimal.one;
      rows.add(
        ComparatorRow(
          option: o,
          grossAnnualPct: DecimalMath.rescale(g * _hundred),
          grossFinal: grossFinal,
          costs: grossFinal - preTax,
          taxRatePct: rate,
          tax: tax,
          netFinal: net,
          netAnnualPct: DecimalMath.rescale(netAnnual * _hundred),
          realAnnualPct: DecimalMath.rescale(real * _hundred),
        ),
      );
    }
    return rows;
  }
}
