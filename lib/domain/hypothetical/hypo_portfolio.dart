import 'dart:convert';

import 'package:decimal/decimal.dart';

import '../../core/errors/app_error.dart';
import '../../core/time/local_date.dart';
import '../finance/benchmark_comparison.dart';
import '../portfolio/codes.dart';

/// Carteiras hipotéticas (SPEC §13; F9). Ficam em tabelas próprias (`hypo_`)
/// e nunca alteram a carteira real (regra 4).

/// Forma de montar a composição (SPEC §13.2).
enum CompositionMode implements Coded {
  /// Percentual de cada ativo (e do caixa) sobre o capital.
  weight('weight'),

  /// Valor em dinheiro de cada ativo; o que sobra do capital fica em caixa.
  amount('amount'),

  /// Quantidade de cada ativo; o que sobra do capital fica em caixa.
  quantity('quantity');

  const CompositionMode(this.code);

  @override
  final String code;
}

/// Período do rebalanceamento periódico.
enum RebalancePeriod implements Coded {
  monthly('monthly', 1),
  quarterly('quarterly', 3),
  semiannual('semiannual', 6),
  annual('annual', 12);

  const RebalancePeriod(this.code, this.months);

  @override
  final String code;
  final int months;

  /// Número do período de [d] (meses desde o ano 0 ÷ tamanho do período).
  int indexOf(LocalDate d) => (d.year * 12 + d.month - 1) ~/ months;
}

enum RebalanceKind implements Coded {
  none('none'),
  periodic('periodic'),
  band('band');

  const RebalanceKind(this.code);

  @override
  final String code;
}

/// Regra de rebalanceamento (SPEC §13.4): nenhuma, periódica ou por banda de
/// tolerância (desvio de qualquer ativo, em pontos percentuais, a partir do
/// qual a carteira volta aos pesos-alvo).
class RebalanceRule {
  const RebalanceRule.none()
    : kind = RebalanceKind.none,
      period = null,
      bandPct = null;

  const RebalanceRule.periodic(RebalancePeriod this.period)
    : kind = RebalanceKind.periodic,
      bandPct = null;

  const RebalanceRule.band(Decimal this.bandPct)
    : kind = RebalanceKind.band,
      period = null;

  final RebalanceKind kind;
  final RebalancePeriod? period;

  /// Desvio em pontos percentuais (5 = 5 p.p.).
  final Decimal? bandPct;

  Map<String, Object?> toJson() => {
    'kind': kind.code,
    if (period != null) 'period': period!.code,
    if (bandPct != null) 'band_pct': bandPct.toString(),
  };

  static RebalanceRule fromJson(Map<String, Object?> json) {
    final kind = byCode(RebalanceKind.values, json['kind']! as String);
    return switch (kind) {
      RebalanceKind.none => const RebalanceRule.none(),
      RebalanceKind.periodic => RebalanceRule.periodic(
        byCode(RebalancePeriod.values, json['period']! as String),
      ),
      RebalanceKind.band => RebalanceRule.band(
        Decimal.parse(json['band_pct']! as String),
      ),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is RebalanceRule &&
      other.kind == kind &&
      other.period == period &&
      other.bandPct == bandPct;

  @override
  int get hashCode => Object.hash(kind, period, bandPct);
}

/// O que fazer com os proventos em dinheiro.
enum DividendPolicy implements Coded {
  /// Compra mais do mesmo ativo no dia do pagamento.
  reinvest('reinvest'),

  /// Sai da carteira (fica com o investidor) no dia do pagamento.
  withdraw('withdraw');

  const DividendPolicy(this.code);

  @override
  final String code;
}

/// Premissas da simulação (`assumptions_json`).
class HypoAssumptions {
  HypoAssumptions({
    Decimal? costPct,
    Decimal? fixedCost,
    this.allowFractions = false,
    this.dividends = DividendPolicy.reinvest,
    Decimal? jcpTaxPct,
    Decimal? cashPct,
  }) : costPct = costPct ?? Decimal.zero,
       fixedCost = fixedCost ?? Decimal.zero,
       jcpTaxPct = jcpTaxPct ?? Decimal.fromInt(15),
       cashPct = cashPct ?? Decimal.zero;

  /// Custo de cada compra ou venda, em % do valor negociado (corretagem,
  /// emolumentos, spread).
  final Decimal costPct;

  /// Custo fixo de cada compra ou venda, na moeda-base.
  final Decimal fixedCost;

  /// Permite frações de ativo; sem elas, ações e fundos vão em unidades
  /// inteiras (cripto sempre com até 8 casas) e a sobra fica em caixa.
  final bool allowFractions;
  final DividendPolicy dividends;

  /// IR retido no JCP (%). Os demais proventos são isentos para pessoa
  /// física; IR sobre vendas não é calculado (é um aviso da execução).
  final Decimal jcpTaxPct;

  /// Caixa-alvo, em % (só na composição por percentual): soma com os
  /// ativos 100%.
  final Decimal cashPct;

  /// Regra de execução, sempre a mesma: as decisões do dia usam só dados até
  /// o dia e são executadas no fechamento dele.
  static const executionRule = 'close_same_day';

  Map<String, Object?> toJson() => {
    'cost_pct': costPct.toString(),
    'fixed_cost': fixedCost.toString(),
    'allow_fractions': allowFractions,
    'dividends': dividends.code,
    'jcp_tax_pct': jcpTaxPct.toString(),
    'cash_pct': cashPct.toString(),
    'execution': executionRule,
  };

  static HypoAssumptions fromJson(Map<String, Object?> json) {
    Decimal? d(String key) =>
        json[key] == null ? null : Decimal.parse(json[key]! as String);
    return HypoAssumptions(
      costPct: d('cost_pct'),
      fixedCost: d('fixed_cost'),
      allowFractions: json['allow_fractions'] as bool? ?? false,
      dividends: json['dividends'] == null
          ? DividendPolicy.reinvest
          : byCode(DividendPolicy.values, json['dividends']! as String),
      jcpTaxPct: d('jcp_tax_pct'),
      cashPct: d('cash_pct'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HypoAssumptions &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// Ativo da composição (`hypo_holdings`).
class HypoHolding {
  const HypoHolding({
    required this.assetId,
    this.id,
    this.weightPct,
    this.amount,
    this.quantity,
  });

  /// Nulo antes de gravar.
  final String? id;
  final String assetId;
  final Decimal? weightPct;
  final Decimal? amount;
  final Decimal? quantity;

  HypoHolding withId(String? id) => HypoHolding(
    id: id,
    assetId: assetId,
    weightPct: weightPct,
    amount: amount,
    quantity: quantity,
  );

  /// O valor que vale no [mode].
  Decimal? valueIn(CompositionMode mode) => switch (mode) {
    CompositionMode.weight => weightPct,
    CompositionMode.amount => amount,
    CompositionMode.quantity => quantity,
  };
}

enum CashflowKind implements Coded {
  contribution('contribution'),
  withdrawal('withdrawal');

  const CashflowKind(this.code);

  @override
  final String code;
}

enum CashflowFrequency implements Coded {
  monthly('monthly', 1),
  quarterly('quarterly', 3),
  yearly('yearly', 12),
  once('once', 0);

  const CashflowFrequency(this.code, this.months);

  @override
  final String code;
  final int months;
}

enum CashflowAdjustment implements Coded {
  none('none'),

  /// Valor fixo reajustado pelo IPCA acumulado desde o início da regra.
  ipca('ipca');

  const CashflowAdjustment(this.code);

  @override
  final String code;
}

/// Aporte ou saque periódico (`hypo_cashflow_rules`; SPEC §13.3): valor fixo
/// (com ou sem reajuste pelo IPCA) ou percentual do patrimônio.
class CashflowRule {
  const CashflowRule({
    required this.kind,
    required this.frequency,
    required this.startDate,
    this.id,
    this.amount,
    this.pct,
    this.adjustment = CashflowAdjustment.none,
    this.endDate,
  });

  final String? id;
  final CashflowKind kind;
  final CashflowFrequency frequency;

  /// Valor fixo na moeda-base, ou [pct] do patrimônio do dia (%).
  final Decimal? amount;
  final Decimal? pct;
  final CashflowAdjustment adjustment;
  final LocalDate startDate;

  /// Nulo: sem fim.
  final LocalDate? endDate;

  CashflowRule withId(String? id) => CashflowRule(
    id: id,
    kind: kind,
    frequency: frequency,
    startDate: startDate,
    amount: amount,
    pct: pct,
    adjustment: adjustment,
    endDate: endDate,
  );

  /// Datas agendadas até [to] (inclusive), a partir de [startDate].
  List<LocalDate> scheduleUntil(LocalDate to) {
    final result = <LocalDate>[];
    final end = endDate != null && endDate!.isBefore(to) ? endDate! : to;
    if (frequency == CashflowFrequency.once) {
      if (!startDate.isAfter(end)) result.add(startDate);
      return result;
    }
    for (var i = 0; ; i++) {
      final d = startDate.addMonths(i * frequency.months);
      if (d.isAfter(end)) break;
      result.add(d);
    }
    return result;
  }

  Map<String, Object?> toJson() => {
    'kind': kind.code,
    'frequency': frequency.code,
    'amount': amount?.toString(),
    'pct': pct?.toString(),
    'adjustment': adjustment.code,
    'start_date': '$startDate',
    'end_date': endDate?.toString(),
  };

  static CashflowRule fromJson(Map<String, Object?> json) => CashflowRule(
    kind: byCode(CashflowKind.values, json['kind']! as String),
    frequency: byCode(CashflowFrequency.values, json['frequency']! as String),
    amount: json['amount'] == null
        ? null
        : Decimal.parse(json['amount']! as String),
    pct: json['pct'] == null ? null : Decimal.parse(json['pct']! as String),
    adjustment: byCode(
      CashflowAdjustment.values,
      json['adjustment']! as String,
    ),
    startDate: LocalDate.parse(json['start_date']! as String),
    endDate: json['end_date'] == null
        ? null
        : LocalDate.parse(json['end_date']! as String),
  );
}

/// Carteira hipotética (`hypo_portfolios`).
class HypoPortfolio {
  HypoPortfolio({
    required this.name,
    required this.startDate,
    required this.initialCapital,
    this.id,
    this.description,
    this.objective,
    this.baseCurrency = 'BRL',
    this.mode = CompositionMode.weight,
    this.benchmarks = const [BenchmarkIndex.cdi, BenchmarkIndex.ibovespa],
    this.rebalance = const RebalanceRule.none(),
    HypoAssumptions? assumptions,
    this.methodology,
    this.archivedAt,
    this.duplicatedFromId,
    this.holdings = const [],
    this.cashflows = const [],
  }) : assumptions = assumptions ?? HypoAssumptions();

  final String? id;
  final String name;
  final String? description;
  final String? objective;
  final LocalDate startDate;

  /// `BRL` ou `USD`.
  final String baseCurrency;
  final Decimal initialCapital;
  final CompositionMode mode;
  final List<BenchmarkIndex> benchmarks;
  final RebalanceRule rebalance;
  final HypoAssumptions assumptions;

  /// Notas do usuário sobre a metodologia (a do app é fixa e documentada).
  final String? methodology;

  /// Instante UTC do arquivamento; nulo se ativa.
  final String? archivedAt;
  final String? duplicatedFromId;

  bool get archived => archivedAt != null;
  final List<HypoHolding> holdings;
  final List<CashflowRule> cashflows;

  static const currencies = ['BRL', 'USD'];

  HypoPortfolio copyWith({
    String? id,
    String? name,
    (String?,)? archivedAt,
    String? duplicatedFromId,
    List<HypoHolding>? holdings,
    List<CashflowRule>? cashflows,
    List<BenchmarkIndex>? benchmarks,
  }) => HypoPortfolio(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description,
    objective: objective,
    startDate: startDate,
    baseCurrency: baseCurrency,
    initialCapital: initialCapital,
    mode: mode,
    benchmarks: benchmarks ?? this.benchmarks,
    rebalance: rebalance,
    assumptions: assumptions,
    methodology: methodology,
    archivedAt: archivedAt == null ? this.archivedAt : archivedAt.$1,
    duplicatedFromId: duplicatedFromId ?? this.duplicatedFromId,
    holdings: holdings ?? this.holdings,
    cashflows: cashflows ?? this.cashflows,
  );

  static String encodeBenchmarks(List<BenchmarkIndex> list) =>
      jsonEncode([for (final b in list) b.name]);

  static List<BenchmarkIndex> decodeBenchmarks(String? json) {
    if (json == null) return const [];
    final names = (jsonDecode(json) as List<Object?>).cast<String>();
    return [
      for (final n in names)
        for (final b in BenchmarkIndex.values)
          if (b.name == n) b,
    ];
  }

  /// Confere as regras de SPEC §13.2. Lança [DataError] na primeira falha.
  void validate() {
    if (name.trim().isEmpty) throw const DataError('Informe o nome.');
    if (!currencies.contains(baseCurrency)) {
      throw const DataError('Moeda-base deve ser BRL ou USD.');
    }
    if (initialCapital <= Decimal.zero) {
      throw const DataError('Informe um capital maior que zero.');
    }
    if (holdings.isEmpty) throw const DataError('Inclua pelo menos um ativo.');
    final ids = <String>{};
    for (final h in holdings) {
      if (!ids.add(h.assetId)) {
        throw const DataError('Um ativo aparece duas vezes na composição.');
      }
      final v = h.valueIn(mode);
      if (v == null || v <= Decimal.zero) {
        throw DataError(switch (mode) {
          CompositionMode.weight => 'Informe o percentual de cada ativo.',
          CompositionMode.amount => 'Informe o valor de cada ativo.',
          CompositionMode.quantity => 'Informe a quantidade de cada ativo.',
        });
      }
    }
    final a = assumptions;
    if (a.costPct < Decimal.zero || a.fixedCost < Decimal.zero) {
      throw const DataError('Custos não podem ser negativos.');
    }
    if (a.jcpTaxPct < Decimal.zero || a.jcpTaxPct > Decimal.fromInt(100)) {
      throw const DataError('IR do JCP deve ficar entre 0% e 100%.');
    }
    switch (mode) {
      case CompositionMode.weight:
        if (a.cashPct < Decimal.zero) {
          throw const DataError('O caixa não pode ser negativo.');
        }
        final total = holdings.fold(
          a.cashPct,
          (s, h) => s + (h.weightPct ?? Decimal.zero),
        );
        if (total != Decimal.fromInt(100)) {
          throw DataError(
            'Os percentuais somam $total%; devem somar 100% (com o caixa).',
          );
        }
      case CompositionMode.amount:
        final total = holdings.fold(
          Decimal.zero,
          (s, h) => s + (h.amount ?? Decimal.zero),
        );
        if (total > initialCapital) {
          throw const DataError('Os valores passam do capital.');
        }
      case CompositionMode.quantity:
        break;
    }
    if (rebalance.kind == RebalanceKind.band &&
        (rebalance.bandPct == null || rebalance.bandPct! <= Decimal.zero)) {
      throw const DataError('Informe a banda em pontos percentuais.');
    }
    for (final c in cashflows) {
      final hasAmount = c.amount != null && c.amount! > Decimal.zero;
      final hasPct = c.pct != null && c.pct! > Decimal.zero;
      if (hasAmount == hasPct) {
        throw const DataError(
          'Cada aporte ou saque tem um valor fixo ou um percentual.',
        );
      }
      if (hasPct && c.adjustment != CashflowAdjustment.none) {
        throw const DataError('Percentual do patrimônio não tem reajuste.');
      }
      if (c.endDate != null && c.endDate!.isBefore(c.startDate)) {
        throw const DataError('O fim de um aporte ou saque é antes do início.');
      }
    }
  }
}
