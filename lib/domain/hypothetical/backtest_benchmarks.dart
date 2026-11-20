import 'package:decimal/decimal.dart';

import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import '../finance/benchmark.dart';
import '../finance/benchmark_comparison.dart';
import '../finance/risk.dart';
import '../portfolio/codes.dart';
import 'backtest.dart';

/// Um índice contra o backtest no mesmo intervalo (SPEC §13.5;
/// `docs/FORMULAS.md` §16.6). Sempre hipotético.
class BacktestBenchmark {
  const BacktestBenchmark({
    required this.index,
    this.base100 = const [],
    this.value,
    this.last,
    this.unavailable,
  });

  final BenchmarkIndex index;

  /// Série em base 100 no primeiro pregão do backtest, na moeda-base.
  final List<(LocalDate, Decimal)> base100;

  /// Retorno acumulado do índice (fração) até [last].
  final Decimal? value;

  /// Último dia com dado (pode ser antes do fim do backtest: o IPCA para
  /// no último mês publicado).
  final LocalDate? last;

  /// Motivo de "indisponível".
  final String? unavailable;
}

abstract final class BacktestBenchmarks {
  /// Níveis do índice na moeda-base: em dólar convertido pela PTAX para
  /// reais, e o contrário quando a base é o dólar.
  static IndexLevels toBase(
    IndexLevels levels, {
    required bool inUsd,
    required String base,
    required List<(LocalDate, Decimal)> usdToBrl,
  }) {
    final brl = inUsd ? levels.inBrl(usdToBrl) : levels;
    if (base == 'BRL') return brl;
    return IndexLevels(levels.series, [
      for (final (d, v) in brl.levels)
        if (IndexLevels.levelIn(usdToBrl, d) case final rate?
            when rate > Decimal.zero)
          (d, DecimalMath.rescale(DecimalMath.divide(v, rate))),
    ]);
  }

  /// Compara no intervalo do primeiro ao último pregão do backtest.
  static BacktestBenchmark compute(
    BenchmarkIndex index,
    IndexLevels levels,
    LocalDate start,
    LocalDate end,
  ) {
    final first = levels.first;
    final last = levels.last;
    if (first == null || last == null || first.isAfter(start)) {
      return BacktestBenchmark(
        index: index,
        unavailable: first == null
            ? 'Sem dados guardados do índice.'
            : 'O índice só tem dados desde ${_br(first)}, depois do início do '
                  'backtest (${_br(start)}).',
      );
    }
    final to = last.isBefore(end) ? last : end;
    final value = levels.growth(start, to);
    final series = levels.normalized(start, to);
    if (value == null || series.isEmpty) {
      return BacktestBenchmark(
        index: index,
        unavailable: 'Sem dados do índice depois de ${_br(start)}.',
      );
    }
    return BacktestBenchmark(
      index: index,
      base100: series,
      value: value,
      last: to,
    );
  }

  /// TWR do backtest entre o primeiro pregão e [to] (fração).
  static Decimal? portfolioUntil(BacktestResult r, LocalDate to) {
    final level = IndexLevels.levelIn(r.twrIndex, to);
    if (level == null || r.twrIndex.isEmpty) return null;
    return DecimalMath.divide(level, r.twrIndex.first.$2) - Decimal.one;
  }
}

/// Uma linha da prévia da composição.
class CompositionRow {
  const CompositionRow({
    required this.assetId,
    required this.target,
    required this.quantity,
    required this.price,
    required this.value,
    required this.cost,
  });

  final String assetId;

  /// Peso-alvo (fração).
  final Decimal target;

  /// Quantidade teórica, já arredondada pelas premissas.
  final Decimal quantity;

  /// Preço unitário na moeda-base (o fechamento até a data).
  final Decimal? price;
  final Decimal value;
  final Decimal cost;
}

/// O que a composição compraria numa data (SPEC §13.2): quantidades
/// teóricas, a sobra dos arredondamentos, os custos e as distribuições.
class CompositionPreview {
  const CompositionPreview({
    required this.date,
    required this.rows,
    required this.cash,
    required this.costs,
    required this.total,
    required this.byClass,
    required this.byCountry,
    required this.byCurrency,
    required this.warnings,
    this.concentration,
  });

  /// Pregão usado (o último até a data pedida).
  final LocalDate date;
  final List<CompositionRow> rows;

  /// Caixa que sobra (caixa-alvo + arredondamentos).
  final Decimal cash;
  final Decimal costs;
  final Decimal total;

  /// Frações do patrimônio (o caixa entra como `cash`).
  final Map<String, Decimal> byClass;
  final Map<String, Decimal> byCountry;
  final Map<String, Decimal> byCurrency;
  final Concentration? concentration;
  final List<BacktestWarning> warnings;

  static const cashKey = 'cash';

  /// A partir de um backtest de um pregão só (a alocação inicial).
  static CompositionPreview of(
    BacktestResult r,
    Map<String, BacktestAsset> assets,
    String baseCurrency,
  ) {
    final point = r.points.first;
    final rows = <CompositionRow>[];
    for (final MapEntry(key: id, value: outcome) in r.assets.entries) {
      final value = point.assetValues[id] ?? Decimal.zero;
      final q = outcome.finalQuantity;
      rows.add(
        CompositionRow(
          assetId: id,
          target: r.targets[id] ?? Decimal.zero,
          quantity: q,
          price: q > Decimal.zero
              ? DecimalMath.rescale(DecimalMath.divide(value, q))
              : null,
          value: value,
          cost: outcome.costs,
        ),
      );
    }
    final total = point.value;
    Map<String, Decimal> group(String Function(BacktestAsset) key) {
      final sums = <String, Decimal>{};
      for (final row in rows) {
        final k = key(assets[row.assetId]!);
        sums[k] = (sums[k] ?? Decimal.zero) + row.value;
      }
      if (point.cash > Decimal.zero) {
        sums[cashKey] = (sums[cashKey] ?? Decimal.zero) + point.cash;
      }
      return {
        for (final MapEntry(:key, :value) in sums.entries)
          key: total > Decimal.zero
              ? DecimalMath.divide(value, total)
              : Decimal.zero,
      };
    }

    return CompositionPreview(
      date: point.date,
      rows: rows,
      cash: point.cash,
      costs: r.summary.costs,
      total: total,
      byClass: group((a) => a.assetClass.code),
      byCountry: group((a) => a.country),
      byCurrency: group((a) => a.currency),
      concentration: Concentration.of({
        for (final row in rows) row.assetId: row.value,
      }),
      warnings: [
        for (final w in r.warnings)
          if (w.kind != WarningKind.startMoved) w,
      ],
    );
  }

  /// Rótulo de uma chave de [byClass].
  static bool isCash(String key) => key == cashKey;

  static AssetClass? classOf(String key) {
    for (final c in AssetClass.values) {
      if (c.code == key) return c;
    }
    return null;
  }
}

String _br(LocalDate d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';
