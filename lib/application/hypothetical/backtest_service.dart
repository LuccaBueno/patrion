import 'dart:convert';
import 'dart:isolate';

import 'package:decimal/decimal.dart';

import '../../core/errors/app_error.dart';
import '../../core/time/local_date.dart';
import '../../data/repositories/asset_repository.dart';
import '../../data/repositories/hypo_repositories.dart';
import '../../data/repositories/market_repository.dart';
import '../../domain/finance/benchmark.dart';
import '../../domain/finance/benchmark_comparison.dart';
import '../../domain/hypothetical/backtest.dart';
import '../../domain/hypothetical/backtest_benchmarks.dart';
import '../../domain/hypothetical/hypo_portfolio.dart';
import '../../domain/hypothetical/hypo_run.dart';
import '../../domain/market/market_data.dart';
import '../../domain/market/price_series.dart';
import '../../domain/portfolio/codes.dart';
import '../../domain/portfolio/entities.dart';

/// Resultado de uma execução, com o que a tela precisa para mostrá-lo.
class BacktestOutcome {
  const BacktestOutcome({
    required this.params,
    required this.result,
    required this.fingerprint,
    required this.benchmarks,
    required this.assets,
    this.runId,
    this.reproduced,
    this.sameData,
  });

  final BacktestParams params;
  final BacktestResult result;
  final DataFingerprint fingerprint;
  final List<BacktestBenchmark> benchmarks;

  /// Cadastro de cada ativo da composição, por id.
  final Map<String, Asset> assets;

  /// Execução gravada; nula ao refazer uma execução já guardada.
  final String? runId;

  /// Ao refazer uma execução guardada: o resultado é idêntico ao guardado e
  /// os dados usados são os mesmos.
  final bool? reproduced;
  final bool? sameData;
}

/// Dados guardados para um backtest (sem rede: usa o histórico e os eventos
/// já baixados, SPEC §13.9).
class _Data {
  const _Data(
    this.input,
    this.fingerprint,
    this.assets,
    this.indices,
    this.usd,
  );

  final BacktestInput input;
  final DataFingerprint fingerprint;
  final Map<String, Asset> assets;
  final Map<BenchmarkIndex, (IndexLevels?, String?)> indices;
  final List<(LocalDate, Decimal)> usd;
}

/// Backtest das carteiras hipotéticas (SPEC §13.3 a §13.6 e §13.10). Lê os
/// dados de mercado e o catálogo de ativos; grava só em `hypo_runs`.
class BacktestService {
  BacktestService(
    this._repos,
    this._assets,
    this._market, {
    required this.appVersion,
    this.useIsolate = true,
  });

  final HypoRepositories _repos;
  final AssetRepository _assets;
  final MarketRepository _market;
  final String appVersion;

  /// Calcula num isolate (desligado nos testes de tela).
  final bool useIsolate;

  /// Roda o backtest de [p] (já gravada) de [from] a [to] e grava a
  /// execução.
  Future<BacktestOutcome> run(
    HypoPortfolio p, {
    required LocalDate from,
    required LocalDate to,
    bool save = true,
  }) async {
    if (to.isBefore(from)) {
      throw const DataError('O fim do backtest é antes do início.');
    }
    final assets = await _loadAssets(p);
    final params = BacktestParams.of(
      p,
      from: from,
      to: to,
      symbols: {
        for (final a in assets.values) a.id: (a.symbol.toUpperCase(), a.market),
      },
    );
    final data = await _load(params, assets);
    final outcome = await _compute(data, params);
    String? runId;
    if (save && p.id != null) {
      runId = await _repos.runs.create(
        HypoRun(
          portfolioId: p.id,
          kind: HypoRun.backtestKind,
          paramsJson: jsonEncode(params.toJson()),
          fingerprintJson: data.fingerprint.canonical,
          appVersion: appVersion,
          engineVersion: Backtest.engineVersion,
          summaryJson: jsonEncode(RunSummary.of(outcome.result).toJson()),
          warningsJson: jsonEncode([
            for (final w in outcome.result.warnings) w.message,
          ]),
        ),
      );
    }
    return BacktestOutcome(
      params: params,
      result: outcome.result,
      fingerprint: data.fingerprint,
      benchmarks: outcome.benchmarks,
      assets: assets,
      runId: runId,
    );
  }

  /// Refaz uma execução guardada com os parâmetros dela e confere se o
  /// resultado é o mesmo (SPEC §13.10). Não grava nada.
  Future<BacktestOutcome> replay(HypoRun run) async {
    final params = run.params;
    final assets = <String, Asset>{};
    for (final h in params.holdings) {
      final a = await _assets.byId(h.assetId);
      if (a == null) {
        throw DataError(
          '${h.symbol} não está mais no catálogo: a execução não pode ser '
          'refeita.',
        );
      }
      assets[a.id] = a;
    }
    final data = await _load(params, assets);
    final outcome = await _compute(data, params);
    final stored = DataFingerprint.fromJson(
      jsonDecode(run.fingerprintJson) as Map<String, Object?>,
    );
    return BacktestOutcome(
      params: params,
      result: outcome.result,
      fingerprint: data.fingerprint,
      benchmarks: outcome.benchmarks,
      assets: assets,
      reproduced: RunSummary.digestOf(outcome.result) == run.summary.digest,
      sameData: stored.canonical == data.fingerprint.canonical,
    );
  }

  /// O que a composição compraria no último pregão até [date].
  Future<CompositionPreview> preview(HypoPortfolio p, LocalDate date) async {
    final assets = await _loadAssets(p);
    final params = BacktestParams.of(
      p,
      from: date,
      to: date,
      symbols: {
        for (final a in assets.values) a.id: (a.symbol.toUpperCase(), a.market),
      },
    );
    final data = await _load(params, assets);
    // O último pregão até a data com fechamento de algum ativo.
    LocalDate? day;
    for (final a in data.input.assets.values) {
      if (a.closes.isEmpty) continue;
      final last = a.closes.last.date;
      if (day == null || last.isAfter(day)) day = last;
    }
    if (day == null) {
      throw const DataError(
        'Sem fechamentos guardados até a data para os ativos da composição.',
      );
    }
    final input = BacktestInput(
      from: day,
      to: day,
      capital: p.initialCapital,
      holdings: data.input.holdings,
      assets: data.input.assets,
      baseCurrency: p.baseCurrency,
      mode: p.mode,
      assumptions: p.assumptions,
      fxToBrl: data.input.fxToBrl,
    );
    final result = Backtest.run(input);
    return CompositionPreview.of(result, input.assets, p.baseCurrency);
  }

  /// Primeiro dia em que todos os ativos têm fechamento guardado e o último
  /// fechamento guardado de algum deles (sugestão das datas do backtest).
  Future<(LocalDate, LocalDate)?> dataRange(HypoPortfolio p) async {
    LocalDate? start;
    LocalDate? end;
    for (final h in p.holdings) {
      final a = await _assets.byId(h.assetId);
      if (a == null) return null;
      final range = await _market.priceRange(
        a.symbol.toUpperCase(),
        a.market.code,
      );
      if (range == null) return null;
      final (first, last, _) = range;
      if (start == null || first.isAfter(start)) start = first;
      if (end == null || last.isAfter(end)) end = last;
    }
    if (start == null || end == null || end.isBefore(start)) return null;
    return (start, end);
  }

  Future<List<HypoRun>> runs(String portfolioId) =>
      _repos.runs.forPortfolio(portfolioId);

  Future<void> deleteRun(String id) => _repos.runs.remove(id);

  Future<Map<String, Asset>> _loadAssets(HypoPortfolio p) async {
    final assets = <String, Asset>{};
    for (final h in p.holdings) {
      final a = await _assets.byId(h.assetId);
      if (a == null) {
        throw const DataError('Um ativo da composição não existe mais.');
      }
      if (a.priceSource != PriceSource.market) {
        throw DataError(
          '${a.symbol} usa preço informado: o backtest precisa de cotações '
          'guardadas.',
        );
      }
      assets[a.id] = a;
    }
    return assets;
  }

  Future<_Data> _load(BacktestParams params, Map<String, Asset> assets) async {
    final to = params.to;
    final engineAssets = <String, BacktestAsset>{};
    final prices = <String, DataRange>{};
    final events = <String, DataRange>{};
    for (final a in assets.values) {
      final symbol = a.symbol.toUpperCase();
      // Só até o fim do backtest: dados posteriores nem chegam ao motor.
      final bars = [...await _market.prices(symbol, a.market.code, to: to)]
        ..sort((x, y) {
          final c = x.refDate.compareTo(y.refDate);
          return c != 0 ? c : x.source.compareTo(y.source);
        });
      final evs = [
        for (final e in await _market.events(symbol, a.market.code))
          if (!e.exDate.isAfter(to)) e,
      ]..sort((x, y) => x.exDate.compareTo(y.exDate));
      engineAssets[a.id] = BacktestAsset(
        id: a.id,
        symbol: symbol,
        currency: a.currency,
        assetClass: a.assetClass,
        country: a.country,
        sector: a.sector,
        closes: PriceSeries.closes(bars),
        events: evs,
      );
      prices[symbol] = DataRange(
        first: bars.isEmpty ? null : bars.first.refDate,
        last: bars.isEmpty ? null : bars.last.refDate,
        count: bars.length,
        sources: ({for (final b in bars) b.source}.toList()..sort()),
        collectedAt: _maxCollected([for (final b in bars) b.collectedAt]),
      );
      events[symbol] = DataRange(
        first: evs.isEmpty ? null : evs.first.exDate,
        last: evs.isEmpty ? null : evs.last.exDate,
        count: evs.length,
        sources: ({for (final e in evs) e.source}.toList()..sort()),
        collectedAt: _maxCollected([for (final e in evs) e.collectedAt]),
      );
    }

    final currencies = {
      for (final a in assets.values)
        if (a.currency != 'BRL') a.currency,
      if (params.baseCurrency != 'BRL') params.baseCurrency,
      if (params.benchmarks.any((b) => b.inUsd) || params.baseCurrency != 'BRL')
        'USD',
    };
    final fx = <String, List<(LocalDate, Decimal)>>{};
    final fxRanges = <String, DataRange>{};
    for (final c in currencies.toList()..sort()) {
      final series = [
        for (final e in await _market.fxHistory(c))
          if (!e.$1.isAfter(to)) e,
      ];
      fx[c] = series;
      fxRanges[c] = DataRange(
        first: series.isEmpty ? null : series.first.$1,
        last: series.isEmpty ? null : series.last.$1,
        count: series.length,
      );
    }

    final ipca = [
      for (final p in await _market.indicator(IndicatorSeries.ipca))
        if (!p.refDate.isAfter(to)) p,
    ];
    final usesIpca = params.cashflows.any(
      (c) => c.adjustment == CashflowAdjustment.ipca,
    );

    final indices = <BenchmarkIndex, (IndexLevels?, String?)>{};
    final benchmarkRanges = <String, DataRange>{};
    final since = LocalDate(
      params.from.year,
      params.from.month,
      1,
    ).addMonths(-2);
    for (final b in params.benchmarks) {
      final series = b.series;
      if (series == null) {
        indices[b] = (
          null,
          'Sem fonte gratuita com histórico (ANBIMA publica só os últimos '
              'dias).',
        );
        continue;
      }
      final raw = [
        for (final p
            in series == IndicatorSeries.ipca
                ? ipca
                : await _market.indicator(series, from: since))
          if (!p.refDate.isAfter(to) && !p.refDate.isBefore(since)) p,
      ];
      benchmarkRanges[series.code] = DataRange(
        first: raw.isEmpty ? null : raw.first.refDate,
        last: raw.isEmpty ? null : raw.last.refDate,
        count: raw.length,
        sources: ({for (final p in raw) p.source}.toList()..sort()),
      );
      if (raw.isEmpty) {
        indices[b] = (
          null,
          b.inUsd && b != BenchmarkIndex.btc
              ? 'Sem dados guardados: ative o Yahoo em Fontes de dados.'
              : 'Sem dados guardados do índice.',
        );
        continue;
      }
      indices[b] = (IndexLevels.of(series, raw), null);
    }

    final input = BacktestInput(
      from: params.from,
      to: to,
      capital: params.capital,
      holdings: [for (final h in params.holdings) h.holding],
      assets: engineAssets,
      baseCurrency: params.baseCurrency,
      mode: params.mode,
      rebalance: params.rebalance,
      assumptions: params.assumptions,
      cashflows: params.cashflows,
      fxToBrl: fx,
      ipca: ipca,
    );
    return _Data(
      input,
      DataFingerprint(
        prices: prices,
        events: events,
        fx: fxRanges,
        ipca: usesIpca
            ? DataRange(
                first: ipca.isEmpty ? null : ipca.first.refDate,
                last: ipca.isEmpty ? null : ipca.last.refDate,
                count: ipca.length,
              )
            : null,
        benchmarks: benchmarkRanges,
      ),
      assets,
      indices,
      fx['USD'] ?? const [],
    );
  }

  Future<({BacktestResult result, List<BacktestBenchmark> benchmarks})>
  _compute(_Data data, BacktestParams params) async {
    final input = data.input;
    final indices = data.indices;
    final usd = data.usd;
    final base = params.baseCurrency;
    ({BacktestResult result, List<BacktestBenchmark> benchmarks}) compute() {
      final result = Backtest.run(input);
      final start = result.summary.start;
      final end = result.summary.end;
      return (
        result: result,
        benchmarks: [
          for (final MapEntry(key: index, value: (levels, reason))
              in indices.entries)
            levels == null
                ? BacktestBenchmark(index: index, unavailable: reason)
                : BacktestBenchmarks.compute(
                    index,
                    BacktestBenchmarks.toBase(
                      levels,
                      inUsd: index.inUsd,
                      base: base,
                      usdToBrl: usd,
                    ),
                    start,
                    end,
                  ),
        ],
      );
    }

    return useIsolate ? Isolate.run(compute) : compute();
  }

  static String? _maxCollected(List<String> values) {
    String? max;
    for (final v in values) {
      if (max == null || v.compareTo(max) > 0) max = v;
    }
    return max;
  }
}
