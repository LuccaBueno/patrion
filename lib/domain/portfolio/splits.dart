import 'package:decimal/decimal.dart';

import '../../core/money/decimal_math.dart';

/// Desdobramento e grupamento (`docs/FORMULAS.md` §1.3).
///
/// Única conta da quantidade depois do evento, usada pelo motor de posições
/// e pela prévia da importação da B3: os dois chegam ao mesmo número, sem
/// resíduos de precisão (REVISAO I-8).
abstract final class Splits {
  /// Quantidade depois de um evento de [from] para [to]:
  /// `quantidade × to ÷ from`, com 20 casas, meio para o par
  /// (`DecimalMath.divide`).
  static Decimal apply(Decimal quantity, Decimal from, Decimal to) =>
      DecimalMath.divide(quantity * to, from);
}
