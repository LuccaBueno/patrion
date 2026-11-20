import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:decimal/decimal.dart';

import '../../core/time/local_date.dart';
import '../finance/benchmark_comparison.dart';
import '../portfolio/codes.dart';
import 'backtest.dart';
import 'hypo_portfolio.dart';

/// Execução guardada (`hypo_runs`; SPEC §13.10): os parâmetros completos, a
/// identificação dos dados usados e o resumo do resultado.
class HypoRun {
  const HypoRun({
    required this.kind,
    required this.paramsJson,
    required this.fingerprintJson,
    required this.appVersion,
    required this.engineVersion,
    required this.summaryJson,
    required this.warningsJson,
    this.id,
    this.portfolioId,
    this.label,
    this.createdAt,
  });

  final String? id;
  final String? portfolioId;

  /// `backtest`.
  final String kind;
  final String? label;
  final String paramsJson;
  final String fingerprintJson;
  final String appVersion;
  final String engineVersion;
  final String summaryJson;
  final String warningsJson;

  /// Instante UTC da gravação.
  final String? createdAt;

  static const backtestKind = 'backtest';

  BacktestParams get params =>
      BacktestParams.fromJson(jsonDecode(paramsJson) as Map<String, Object?>);

  RunSummary get summary =>
      RunSummary.fromJson(jsonDecode(summaryJson) as Map<String, Object?>);

  List<String> get warnings =>
      (jsonDecode(warningsJson) as List<Object?>).cast<String>();

  DataFingerprint get fingerprint => DataFingerprint.fromJson(
    jsonDecode(fingerprintJson) as Map<String, Object?>,
  );
}

/// Ativo como ele estava na execução (o código fica junto do id: a execução
/// continua legível se o cadastro mudar).
class RunHolding {
  const RunHolding({
    required this.assetId,
    required this.symbol,
    required this.market,
    this.weightPct,
    this.amount,
    this.quantity,
  });

  final String assetId;
  final String symbol;
  final String market;
  final Decimal? weightPct;
  final Decimal? amount;
  final Decimal? quantity;

  HypoHolding get holding => HypoHolding(
    assetId: assetId,
    weightPct: weightPct,
    amount: amount,
    quantity: quantity,
  );
}

/// Parâmetros completos de um backtest: com eles e os mesmos dados, o
/// resultado é o mesmo (§13.10).
class BacktestParams {
  const BacktestParams({
    required this.from,
    required this.to,
    required this.capital,
    required this.baseCurrency,
    required this.mode,
    required this.holdings,
    required this.rebalance,
    required this.assumptions,
    required this.cashflows,
    required this.benchmarks,
  });

  /// Período da execução e a carteira como ela estava.
  factory BacktestParams.of(
    HypoPortfolio p, {
    required LocalDate from,
    required LocalDate to,
    required Map<String, (String, Market)> symbols,
  }) => BacktestParams(
    from: from,
    to: to,
    capital: p.initialCapital,
    baseCurrency: p.baseCurrency,
    mode: p.mode,
    holdings: [
      for (final h in p.holdings)
        RunHolding(
          assetId: h.assetId,
          symbol: symbols[h.assetId]?.$1 ?? '?',
          market: symbols[h.assetId]?.$2.code ?? '?',
          weightPct: h.weightPct,
          amount: h.amount,
          quantity: h.quantity,
        ),
    ],
    rebalance: p.rebalance,
    assumptions: p.assumptions,
    cashflows: p.cashflows,
    benchmarks: p.benchmarks,
  );

  final LocalDate from;
  final LocalDate to;
  final Decimal capital;
  final String baseCurrency;
  final CompositionMode mode;
  final List<RunHolding> holdings;
  final RebalanceRule rebalance;
  final HypoAssumptions assumptions;
  final List<CashflowRule> cashflows;
  final List<BenchmarkIndex> benchmarks;

  Map<String, Object?> toJson() => {
    'from': '$from',
    'to': '$to',
    'capital': capital.toString(),
    'base_currency': baseCurrency,
    'mode': mode.code,
    'holdings': [
      for (final h in holdings)
        {
          'asset_id': h.assetId,
          'symbol': h.symbol,
          'market': h.market,
          'weight_pct': h.weightPct?.toString(),
          'amount': h.amount?.toString(),
          'quantity': h.quantity?.toString(),
        },
    ],
    'rebalance': rebalance.toJson(),
    'assumptions': assumptions.toJson(),
    'cashflows': [for (final c in cashflows) c.toJson()],
    'benchmarks': [for (final b in benchmarks) b.name],
  };

  static BacktestParams fromJson(Map<String, Object?> j) {
    Decimal? d(Object? v) => v == null ? null : Decimal.parse(v as String);
    return BacktestParams(
      from: LocalDate.parse(j['from']! as String),
      to: LocalDate.parse(j['to']! as String),
      capital: Decimal.parse(j['capital']! as String),
      baseCurrency: j['base_currency']! as String,
      mode: byCode(CompositionMode.values, j['mode']! as String),
      holdings: [
        for (final h
            in (j['holdings']! as List<Object?>).cast<Map<String, Object?>>())
          RunHolding(
            assetId: h['asset_id']! as String,
            symbol: h['symbol']! as String,
            market: h['market']! as String,
            weightPct: d(h['weight_pct']),
            amount: d(h['amount']),
            quantity: d(h['quantity']),
          ),
      ],
      rebalance: RebalanceRule.fromJson(
        j['rebalance']! as Map<String, Object?>,
      ),
      assumptions: HypoAssumptions.fromJson(
        j['assumptions']! as Map<String, Object?>,
      ),
      cashflows: [
        for (final c
            in (j['cashflows']! as List<Object?>).cast<Map<String, Object?>>())
          CashflowRule.fromJson(c),
      ],
      benchmarks: [
        for (final n in (j['benchmarks']! as List<Object?>).cast<String>())
          for (final b in BenchmarkIndex.values)
            if (b.name == n) b,
      ],
    );
  }

  /// A carteira equivalente, para rodar de novo.
  HypoPortfolio portfolio(String name) => HypoPortfolio(
    name: name,
    startDate: from,
    initialCapital: capital,
    baseCurrency: baseCurrency,
    mode: mode,
    holdings: [for (final h in holdings) h.holding],
    rebalance: rebalance,
    assumptions: assumptions,
    cashflows: cashflows,
    benchmarks: benchmarks,
  );
}

/// Um intervalo de dados guardados de uma série.
class DataRange {
  const DataRange({
    required this.first,
    required this.last,
    required this.count,
    this.sources = const [],
    this.collectedAt,
  });

  final LocalDate? first;
  final LocalDate? last;
  final int count;
  final List<String> sources;

  /// Coleta mais recente entre os dados usados.
  final String? collectedAt;

  Map<String, Object?> toJson() => {
    'first': first?.toString(),
    'last': last?.toString(),
    'count': count,
    'sources': sources,
    'collected_at': collectedAt,
  };

  static DataRange fromJson(Map<String, Object?> j) => DataRange(
    first: j['first'] == null ? null : LocalDate.parse(j['first']! as String),
    last: j['last'] == null ? null : LocalDate.parse(j['last']! as String),
    count: j['count']! as int,
    sources: (j['sources'] as List<Object?>? ?? const []).cast<String>(),
    collectedAt: j['collected_at'] as String?,
  );
}

/// Identificação dos dados usados (fonte e datas; §13.10). Duas execuções
/// com a mesma identificação e os mesmos parâmetros dão o mesmo resultado.
class DataFingerprint {
  const DataFingerprint({
    required this.prices,
    required this.events,
    this.fx = const {},
    this.ipca,
    this.benchmarks = const {},
  });

  /// Por código do ativo.
  final Map<String, DataRange> prices;
  final Map<String, DataRange> events;
  final Map<String, DataRange> fx;
  final DataRange? ipca;
  final Map<String, DataRange> benchmarks;

  Map<String, Object?> toJson() => {
    'prices': {for (final e in prices.entries) e.key: e.value.toJson()},
    'events': {for (final e in events.entries) e.key: e.value.toJson()},
    'fx': {for (final e in fx.entries) e.key: e.value.toJson()},
    'ipca': ipca?.toJson(),
    'benchmarks': {for (final e in benchmarks.entries) e.key: e.value.toJson()},
  };

  static DataFingerprint fromJson(Map<String, Object?> j) {
    Map<String, DataRange> map(Object? v) => {
      for (final MapEntry(:key, :value)
          in ((v as Map<String, Object?>?) ?? const {}).entries)
        key: DataRange.fromJson(value! as Map<String, Object?>),
    };
    return DataFingerprint(
      prices: map(j['prices']),
      events: map(j['events']),
      fx: map(j['fx']),
      ipca: j['ipca'] == null
          ? null
          : DataRange.fromJson(j['ipca']! as Map<String, Object?>),
      benchmarks: map(j['benchmarks']),
    );
  }

  String get canonical => jsonEncode(toJson());
}

/// Resumo guardado de uma execução, com a impressão digital do resultado
/// (para conferir se uma nova execução reproduz a guardada).
class RunSummary {
  const RunSummary(this.values, this.digest);

  final Map<String, String?> values;
  final String digest;

  static RunSummary of(BacktestResult r) {
    final s = r.summary;
    String? t(Decimal? v) => v?.toString();
    return RunSummary({
      'start': '${s.start}',
      'end': '${s.end}',
      'initial': t(s.initialValue),
      'final': t(s.finalValue),
      'contributions': t(s.contributions),
      'withdrawals': t(s.withdrawals),
      'distributions': t(s.distributions),
      'income_net': t(s.incomeNet),
      'taxes': t(s.taxes),
      'costs': t(s.costs),
      'profit': t(s.profit),
      'twr': t(s.twr),
      'price_return': t(s.priceReturn),
      'annualized': t(s.annualized),
      'mwr': t(s.mwr),
      'volatility': t(s.volatility),
      'drawdown': t(s.drawdown?.depth),
      'trades': '${s.trades}',
    }, digestOf(r));
  }

  /// SHA-256 de todos os pontos e negociações do resultado.
  static String digestOf(BacktestResult r) {
    final b = StringBuffer();
    for (final p in r.points) {
      b.writeln('${p.date} ${p.value} ${p.invested}');
    }
    for (final t in r.trades) {
      b.writeln('${t.date} ${t.assetId} ${t.buy} ${t.quantity} ${t.price}');
    }
    return sha256.convert(utf8.encode(b.toString())).toString();
  }

  Decimal? decimal(String key) =>
      values[key] == null ? null : Decimal.parse(values[key]!);

  LocalDate get start => LocalDate.parse(values['start']!);
  LocalDate get end => LocalDate.parse(values['end']!);

  Map<String, Object?> toJson() => {...values, 'digest': digest};

  static RunSummary fromJson(Map<String, Object?> j) => RunSummary({
    for (final MapEntry(:key, :value) in j.entries)
      if (key != 'digest') key: value as String?,
  }, j['digest']! as String);
}
