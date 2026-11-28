import 'package:decimal/decimal.dart';

import '../../core/errors/app_error.dart';
import '../../core/money/decimal_math.dart';
import '../projection/projection.dart';

/// Simulador de juros compostos (SPEC §14; `docs/FORMULAS.md` §18.1).
/// Hipotético: só com as premissas informadas.
class CompoundInput {
  const CompoundInput({
    required this.initial,
    required this.monthly,
    required this.annualRatePct,
    required this.months,
    required this.inflationPct,
    this.adjustContributions = false,
  });

  final Decimal initial;

  /// Aporte no fim de cada mês.
  final Decimal monthly;
  final Decimal annualRatePct;
  final int months;

  /// Inflação, para o valor em dinheiro de hoje.
  final Decimal inflationPct;

  /// Aporte reajustado pela inflação a cada mês.
  final bool adjustContributions;

  void validate() {
    if (months < 1 || months > 100 * 12) {
      throw const DataError('O prazo vai de 1 mês a 100 anos.');
    }
    if (initial < Decimal.zero || monthly < Decimal.zero) {
      throw const DataError('Valores não podem ser negativos.');
    }
  }
}

/// Saldo no fim de um mês.
class CompoundPoint {
  const CompoundPoint({
    required this.month,
    required this.invested,
    required this.balance,
    required this.real,
  });

  final int month;
  final Decimal invested;
  final Decimal balance;

  /// Em dinheiro de hoje.
  final Decimal real;

  Decimal get interest => balance - invested;
}

class CompoundResult {
  const CompoundResult(this.points);

  /// Do mês 0 (só o valor inicial) ao último.
  final List<CompoundPoint> points;

  CompoundPoint get last => points.last;

  /// Um ponto por ano (meses 12, 24…), mais o último se não for inteiro.
  List<CompoundPoint> get yearly => [
    for (final p in points)
      if (p.month > 0 && (p.month % 12 == 0 || p == last)) p,
  ];
}

abstract final class CompoundInterest {
  static CompoundResult run(CompoundInput input) {
    input.validate();
    final i = Projection.monthlyRate(input.annualRatePct);
    final inflation = Decimal.one + Projection.monthlyRate(input.inflationPct);
    var balance = input.initial;
    var invested = input.initial;
    var deflator = Decimal.one;
    final points = [
      CompoundPoint(
        month: 0,
        invested: invested,
        balance: balance,
        real: balance,
      ),
    ];
    for (var m = 1; m <= input.months; m++) {
      deflator = DecimalMath.rescale(deflator * inflation);
      final contribution = input.adjustContributions
          ? DecimalMath.rescale(input.monthly * deflator)
          : input.monthly;
      balance = DecimalMath.rescale(balance * (Decimal.one + i)) + contribution;
      invested += contribution;
      points.add(
        CompoundPoint(
          month: m,
          invested: invested,
          balance: balance,
          real: DecimalMath.divide(balance, deflator),
        ),
      );
    }
    return CompoundResult(points);
  }
}
