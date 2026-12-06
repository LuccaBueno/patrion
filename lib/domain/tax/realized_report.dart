import 'package:decimal/decimal.dart';

import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import '../portfolio/entities.dart';
import '../portfolio/portfolio_calculator.dart';

/// Lucro realizado de um grupo (um ativo, uma conta, um mês), separado em
/// operações comuns (swing trade) e day trade (`docs/FORMULAS.md` §1.6).
class RealizedTotals {
  RealizedTotals({
    required this.swing,
    required this.dayTrade,
    required this.proceeds,
    required this.count,
  });

  RealizedTotals.zero()
    : swing = Decimal.zero,
      dayTrade = Decimal.zero,
      proceeds = Decimal.zero,
      count = 0;

  /// Resultado das vendas, resgates, amortizações e vencimentos que não
  /// são day trade.
  final Decimal swing;

  /// Resultado do day trade.
  final Decimal dayTrade;

  /// Valor recebido somado (líquido de custos).
  final Decimal proceeds;

  /// Número de resultados somados.
  final int count;

  Decimal get total => swing + dayTrade;

  RealizedTotals plus(Realization r) => RealizedTotals(
    swing: r.dayTrade ? swing : swing + r.result,
    dayTrade: r.dayTrade ? dayTrade + r.result : dayTrade,
    proceeds: proceeds + r.proceeds,
    count: count + 1,
  );
}

/// Linha de um relatório do lucro realizado: o grupo ([key]: id do ativo,
/// id da conta ou o mês `aaaa-mm`), a moeda e os totais.
class RealizedRow {
  const RealizedRow(this.key, this.currency, this.totals);

  final String key;
  final String currency;
  final RealizedTotals totals;
}

/// Agrupa resultados realizados ([Realization]) para as visões por
/// corretora e por CPF. Função pura; os valores ficam na moeda de cada
/// ativo (sem conversão).
abstract final class RealizedReport {
  /// Resultados com data entre [from] e [to] (inclusive; nulo = sem
  /// limite).
  static Iterable<Realization> within(
    Iterable<Realization> realizations, {
    LocalDate? from,
    LocalDate? to,
  }) => realizations.where(
    (r) =>
        (from == null || !r.date.isBefore(from)) &&
        (to == null || !r.date.isAfter(to)),
  );

  /// Totais por moeda.
  static Map<String, RealizedTotals> byCurrency(
    Iterable<Realization> realizations,
  ) {
    final out = <String, RealizedTotals>{};
    for (final r in realizations) {
      out[r.currency] = (out[r.currency] ?? RealizedTotals.zero()).plus(r);
    }
    return out;
  }

  /// Por ativo, na ordem do id.
  static List<RealizedRow> byAsset(Iterable<Realization> realizations) =>
      _group(realizations, (r) => r.assetId);

  /// Por conta (visão por corretora), na ordem do id.
  static List<RealizedRow> byAccount(Iterable<Realization> realizations) =>
      _group(realizations, (r) => r.accountId);

  /// Por mês (`aaaa-mm`), do mais antigo para o mais recente.
  static List<RealizedRow> byMonth(Iterable<Realization> realizations) =>
      _group(realizations, monthKey);

  static String monthKey(Realization r) =>
      '${r.date.year.toString().padLeft(4, '0')}-'
      '${r.date.month.toString().padLeft(2, '0')}';

  static List<RealizedRow> _group(
    Iterable<Realization> realizations,
    String Function(Realization) keyOf,
  ) {
    final totals = <(String, String), RealizedTotals>{};
    for (final r in realizations) {
      final key = (keyOf(r), r.currency);
      totals[key] = (totals[key] ?? RealizedTotals.zero()).plus(r);
    }
    final keys = totals.keys.toList()
      ..sort((a, b) {
        final byKey = a.$1.compareTo(b.$1);
        return byKey != 0 ? byKey : a.$2.compareTo(b.$2);
      });
    return [for (final k in keys) RealizedRow(k.$1, k.$2, totals[k]!)];
  }
}

/// Livro por CPF (I-3): a carteira recalculada com um único estoque por
/// ativo de renda variável e cripto, somando todas as contas, como a
/// Receita apura o ganho de capital (`docs/FORMULAS.md` §1.6). O day trade
/// continua casado dentro de cada corretora. A visão por corretora continua
/// em [PortfolioCalculator.compute] com [PositionScope.account].
///
/// Auxílio ao preenchimento, não orientação fiscal: não aplica isenções,
/// alíquotas nem compensação de prejuízos.
class TaxLedger {
  TaxLedger._(this.state);

  factory TaxLedger.compute({
    required Iterable<Operation> operations,
    Iterable<ManualValuation> valuations = const [],
    required Map<String, Asset> assets,
    LocalDate? until,
  }) => TaxLedger._(
    PortfolioCalculator.compute(
      operations: operations,
      valuations: valuations,
      assets: assets,
      until: until,
      scope: PositionScope.taxpayer,
    ),
  );

  final PortfolioState state;

  List<Realization> get realizations => state.realizations;

  /// Quantidade do ativo somando as contas.
  Decimal quantity(String assetId) => state.positions
      .where((p) => p.assetId == assetId)
      .fold(Decimal.zero, (s, p) => s + p.quantity);

  /// Custo de aquisição do que resta do ativo, somando as contas.
  Decimal totalCost(String assetId) => state.positions
      .where((p) => p.assetId == assetId)
      .fold(Decimal.zero, (s, p) => s + p.totalCost);

  /// Preço médio único por CPF; nulo sem quantidade.
  Decimal? averagePrice(String assetId) {
    final q = quantity(assetId);
    return q > Decimal.zero ? DecimalMath.divide(totalCost(assetId), q) : null;
  }
}
