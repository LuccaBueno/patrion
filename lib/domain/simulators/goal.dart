import 'package:decimal/decimal.dart';

import '../../core/errors/app_error.dart';
import '../../core/money/decimal_math.dart';
import '../projection/projection.dart';
import 'annuity.dart';

/// Simulador de metas: aporte necessário para um objetivo (SPEC §14;
/// `docs/FORMULAS.md` §18.3). Hipotético.
class GoalInput {
  const GoalInput({
    required this.target,
    required this.current,
    required this.months,
    required this.annualRatePct,
    required this.inflationPct,
    this.targetInTodayMoney = true,
    this.plannedContribution,
  });

  /// Valor do objetivo.
  final Decimal target;

  /// Quanto já está guardado para ele.
  final Decimal current;
  final int months;
  final Decimal annualRatePct;
  final Decimal inflationPct;

  /// O objetivo está em dinheiro de hoje (corrigido pela inflação até o
  /// prazo).
  final bool targetInTodayMoney;

  /// Aporte mensal que o usuário pretende fazer: o simulador diz em quanto
  /// tempo ele chega lá.
  final Decimal? plannedContribution;

  void validate() {
    if (months < 1 || months > 100 * 12) {
      throw const DataError('O prazo vai de 1 mês a 100 anos.');
    }
    if (target <= Decimal.zero) {
      throw const DataError('Informe o valor do objetivo.');
    }
    if (current < Decimal.zero ||
        (plannedContribution ?? Decimal.zero) < Decimal.zero) {
      throw const DataError('Valores não podem ser negativos.');
    }
  }
}

class GoalResult {
  const GoalResult({
    required this.nominalTarget,
    required this.requiredContribution,
    required this.balances,
    required this.monthsWithPlanned,
  });

  /// Objetivo no prazo, em dinheiro do prazo.
  final Decimal nominalTarget;

  /// Aporte mensal necessário (zero se o que já existe basta).
  final Decimal requiredContribution;

  /// Saldo no fim de cada mês com o aporte necessário (do mês 0 ao prazo).
  final List<Decimal> balances;

  /// Meses até chegar lá com o aporte pretendido; nulo sem aporte
  /// pretendido ou se não chega em 100 anos.
  final int? monthsWithPlanned;

  Decimal get totalContributed =>
      requiredContribution * Decimal.fromInt(balances.length - 1);
}

abstract final class Goal {
  static GoalResult run(GoalInput input) {
    input.validate();
    final i = Projection.monthlyRate(input.annualRatePct);
    final inflation = Decimal.one + Projection.monthlyRate(input.inflationPct);
    Decimal targetAt(int month) => input.targetInTodayMoney
        ? DecimalMath.rescale(
            input.target * Annuity.factor(inflation - Decimal.one, month),
          )
        : input.target;
    final nominal = targetAt(input.months);
    final pmt = Annuity.paymentFor(nominal, input.current, i, input.months);
    final balances = <Decimal>[input.current];
    var b = input.current;
    for (var m = 1; m <= input.months; m++) {
      b = DecimalMath.rescale(b * (Decimal.one + i)) + pmt;
      balances.add(b);
    }

    int? reached;
    final planned = input.plannedContribution;
    if (planned != null) {
      var w = input.current;
      var target = input.target;
      for (var m = 1; m <= 100 * 12; m++) {
        w = DecimalMath.rescale(w * (Decimal.one + i)) + planned;
        if (input.targetInTodayMoney) {
          target = DecimalMath.rescale(target * inflation);
        }
        if (w >= target) {
          reached = m;
          break;
        }
      }
      if (input.current >= input.target) reached = 0;
    }
    return GoalResult(
      nominalTarget: nominal,
      requiredContribution: pmt,
      balances: balances,
      monthsWithPlanned: reached,
    );
  }
}
