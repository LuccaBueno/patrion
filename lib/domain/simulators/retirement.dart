import 'package:decimal/decimal.dart';

import '../../core/errors/app_error.dart';
import '../../core/money/decimal_math.dart';
import '../projection/projection.dart';
import 'annuity.dart';

/// Simulador de aposentadoria e independência financeira (SPEC §14;
/// `docs/FORMULAS.md` §18.2). Tudo em dinheiro de hoje, com retornos
/// **reais** (acima da inflação), para não depender de uma inflação
/// projetada. Hipotético.
class RetirementInput {
  const RetirementInput({
    required this.currentAge,
    required this.retireAge,
    this.endAge,
    required this.currentWealth,
    required this.monthlyContribution,
    required this.desiredIncome,
    this.otherIncome,
    required this.realReturnBeforePct,
    required this.realReturnAfterPct,
  });

  final int currentAge;
  final int retireAge;

  /// Até quando a renda é necessária; nulo = para sempre (vive de renda,
  /// sem consumir o patrimônio).
  final int? endAge;
  final Decimal currentWealth;
  final Decimal monthlyContribution;

  /// Renda mensal desejada, em dinheiro de hoje.
  final Decimal desiredIncome;

  /// Outras rendas na aposentadoria (INSS, aluguel), em dinheiro de hoje.
  final Decimal? otherIncome;

  /// Retorno real ao ano até a aposentadoria e depois dela.
  final Decimal realReturnBeforePct;
  final Decimal realReturnAfterPct;

  static const maxAge = 120;

  void validate() {
    if (currentAge < 0 || currentAge >= maxAge) {
      throw const DataError('Idade atual inválida.');
    }
    if (retireAge <= currentAge || retireAge > maxAge) {
      throw const DataError(
        'A idade de aposentadoria deve ser maior que a atual.',
      );
    }
    if (endAge != null && (endAge! <= retireAge || endAge! > maxAge)) {
      throw const DataError(
        'A idade final deve ser maior que a de aposentadoria.',
      );
    }
    if (currentWealth < Decimal.zero ||
        monthlyContribution < Decimal.zero ||
        desiredIncome < Decimal.zero ||
        (otherIncome ?? Decimal.zero) < Decimal.zero) {
      throw const DataError('Valores não podem ser negativos.');
    }
  }
}

/// Patrimônio no fim de um mês (em dinheiro de hoje).
class RetirementPoint {
  const RetirementPoint(this.month, this.wealth);

  /// Meses desde hoje.
  final int month;
  final Decimal wealth;
}

class RetirementResult {
  const RetirementResult({
    required this.input,
    required this.wealthAtRetirement,
    required this.requiredWealth,
    required this.requiredContribution,
    required this.sustainableIncome,
    required this.depletionMonth,
    required this.points,
  });

  final RetirementInput input;

  /// Patrimônio projetado na aposentadoria, com os aportes.
  final Decimal wealthAtRetirement;

  /// Patrimônio necessário para a renda; nulo quando não há como saber
  /// (renda para sempre com retorno real ≤ 0).
  final Decimal? requiredWealth;

  /// Aporte mensal que leva ao patrimônio necessário (zero se já basta).
  final Decimal? requiredContribution;

  /// Renda mensal (com as outras rendas) que o patrimônio projetado
  /// sustenta; nula para sempre com retorno real ≤ 0.
  final Decimal? sustainableIncome;

  /// Mês em que o dinheiro acaba (desde hoje); nulo se não acaba no
  /// horizonte.
  final int? depletionMonth;

  /// Do mês 0 até a idade final (ou 100 anos, se for para sempre).
  final List<RetirementPoint> points;

  /// Falta (positivo) ou sobra (negativo) de patrimônio.
  Decimal? get gap =>
      requiredWealth == null ? null : requiredWealth! - wealthAtRetirement;

  /// Idade em que o dinheiro acaba.
  int? get depletionAge =>
      depletionMonth == null ? null : input.currentAge + depletionMonth! ~/ 12;
}

abstract final class Retirement {
  static RetirementResult run(RetirementInput input) {
    input.validate();
    final i1 = Projection.monthlyRate(input.realReturnBeforePct);
    final i2 = Projection.monthlyRate(input.realReturnAfterPct);
    final accumulation = (input.retireAge - input.currentAge) * 12;
    final need = DecimalMath.max(
      Decimal.zero,
      input.desiredIncome - (input.otherIncome ?? Decimal.zero),
    );
    final wealthAt = Annuity.futureValue(
      input.currentWealth,
      input.monthlyContribution,
      i1,
      accumulation,
    );

    Decimal? required;
    Decimal? sustainable;
    final other = input.otherIncome ?? Decimal.zero;
    if (input.endAge == null) {
      // Renda perpétua: vive só dos rendimentos.
      if (i2 > Decimal.zero) {
        required = DecimalMath.divide(need, i2);
        sustainable = DecimalMath.rescale(wealthAt * i2) + other;
      }
    } else {
      final months = (input.endAge! - input.retireAge) * 12;
      required = Annuity.presentValue(need, i2, months);
      sustainable = Annuity.sustainablePayment(wealthAt, i2, months) + other;
    }
    final requiredContribution = required == null
        ? null
        : Annuity.paymentFor(required, input.currentWealth, i1, accumulation);

    // Série mês a mês: aportes até a aposentadoria, depois os saques.
    final endAge =
        input.endAge ?? (input.retireAge < 100 ? 100 : input.retireAge + 1);
    final total = (endAge - input.currentAge) * 12;
    var w = input.currentWealth;
    int? depleted;
    final points = [RetirementPoint(0, w)];
    for (var m = 1; m <= total; m++) {
      if (m <= accumulation) {
        w =
            DecimalMath.rescale(w * (Decimal.one + i1)) +
            input.monthlyContribution;
      } else {
        w = DecimalMath.rescale(w * (Decimal.one + i2)) - need;
        if (w <= Decimal.zero && depleted == null && need > Decimal.zero) {
          depleted = m;
        }
        if (w < Decimal.zero) w = Decimal.zero;
      }
      points.add(RetirementPoint(m, w));
    }
    return RetirementResult(
      input: input,
      wealthAtRetirement: wealthAt,
      requiredWealth: required,
      requiredContribution: requiredContribution,
      sustainableIncome: sustainable,
      depletionMonth: depleted,
      points: points,
    );
  }
}
