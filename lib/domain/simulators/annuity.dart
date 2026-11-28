import 'package:decimal/decimal.dart';

import '../../core/money/decimal_math.dart';

/// Fórmulas de séries uniformes (pagamentos no fim de cada período), com a
/// taxa por período em fração (`docs/FORMULAS.md` §18).
abstract final class Annuity {
  /// `(1 + i)^n`.
  static Decimal factor(Decimal i, int n) =>
      DecimalMath.pow(Decimal.one + i, Decimal.fromInt(n));

  /// Valor futuro de [pv] hoje mais [pmt] por período, em [n] períodos:
  /// `PV × (1+i)^n + PMT × ((1+i)^n − 1) ÷ i` (com `i = 0`, `PV + PMT × n`).
  static Decimal futureValue(Decimal pv, Decimal pmt, Decimal i, int n) {
    if (i == Decimal.zero) return pv + pmt * Decimal.fromInt(n);
    final f = factor(i, n);
    return DecimalMath.rescale(
      pv * f + DecimalMath.divide(pmt * (f - Decimal.one), i),
    );
  }

  /// Pagamento por período que leva [pv] a [fv] em [n] períodos; zero se
  /// [pv] sozinho já chega lá.
  static Decimal paymentFor(Decimal fv, Decimal pv, Decimal i, int n) {
    final missing = i == Decimal.zero ? fv - pv : fv - pv * factor(i, n);
    if (missing <= Decimal.zero) return Decimal.zero;
    if (i == Decimal.zero) {
      return DecimalMath.divide(missing, Decimal.fromInt(n));
    }
    return DecimalMath.divide(missing * i, factor(i, n) - Decimal.one);
  }

  /// Valor presente de [pmt] por período durante [n] períodos:
  /// `PMT × (1 − (1+i)^−n) ÷ i` (com `i = 0`, `PMT × n`).
  static Decimal presentValue(Decimal pmt, Decimal i, int n) {
    if (i == Decimal.zero) return pmt * Decimal.fromInt(n);
    final f = factor(i, n);
    return DecimalMath.divide(pmt * (f - Decimal.one), i * f);
  }

  /// Pagamento por período que [pv] sustenta durante [n] períodos, até
  /// zerar.
  static Decimal sustainablePayment(Decimal pv, Decimal i, int n) {
    if (i == Decimal.zero) return DecimalMath.divide(pv, Decimal.fromInt(n));
    final f = factor(i, n);
    return DecimalMath.divide(pv * i * f, f - Decimal.one);
  }
}
