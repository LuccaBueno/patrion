import 'package:decimal/decimal.dart';

import '../../core/errors/app_error.dart';
import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import '../hypothetical/hypo_portfolio.dart';
import '../portfolio/codes.dart';

/// Projeção hipotética de uma carteira (SPEC §13.7; F10, DECISIONS D-67;
/// `docs/FORMULAS.md` §17). Determinística, em passos mensais, só com as
/// premissas do usuário: não usa dados de mercado nem prevê nada (regra 3).

/// Versão do motor gravada com os resultados.
const projectionEngineVersion = 'projection-1';

/// Tipo de cenário (`hypo_scenarios.kind`).
enum ScenarioKind implements Coded {
  pessimistic('pessimistic'),
  base('base'),
  optimistic('optimistic'),
  custom('custom');

  const ScenarioKind(this.code);

  @override
  final String code;

  String get label => switch (this) {
    ScenarioKind.pessimistic => 'Pessimista',
    ScenarioKind.base => 'Base',
    ScenarioKind.optimistic => 'Otimista',
    ScenarioKind.custom => 'Personalizado',
  };
}

/// Classes que uma carteira hipotética pode ter (ativos com cotação).
const projectionClasses = [
  AssetClass.stockBr,
  AssetClass.fii,
  AssetClass.etfBr,
  AssetClass.bdr,
  AssetClass.stockIntl,
  AssetClass.etfIntl,
  AssetClass.reit,
  AssetClass.crypto,
];

/// Premissas de um cenário. Percentuais ao ano (10 = 10% a.a.).
class ProjectionAssumptions {
  ProjectionAssumptions({
    required this.classReturnPct,
    this.assetReturnPct = const {},
    required this.inflationPct,
    required this.cashReturnPct,
    Decimal? fxChangePct,
    Decimal? adminFeePct,
    Decimal? tradeCostPct,
    Decimal? taxPct,
    Decimal? incomeYieldPct,
  }) : fxChangePct = fxChangePct ?? Decimal.zero,
       adminFeePct = adminFeePct ?? Decimal.zero,
       tradeCostPct = tradeCostPct ?? Decimal.zero,
       taxPct = taxPct ?? Decimal.zero,
       incomeYieldPct = incomeYieldPct ?? Decimal.zero;

  /// Retorno total nominal de cada classe, na moeda do ativo.
  final Map<AssetClass, Decimal> classReturnPct;

  /// Retorno de um ativo específico (por id), no lugar do da classe.
  final Map<String, Decimal> assetReturnPct;

  final Decimal inflationPct;

  /// Rendimento do caixa.
  final Decimal cashReturnPct;

  /// Variação das moedas estrangeiras contra a moeda-base (positivo: a
  /// moeda estrangeira se valoriza).
  final Decimal fxChangePct;

  /// Custo anual sobre o patrimônio investido (taxa de administração,
  /// custódia).
  final Decimal adminFeePct;

  /// Custo por compra ou venda (aportes, saques e rebalanceamento).
  final Decimal tradeCostPct;

  /// IR estimado sobre o ganho no resgate total, no fim.
  final Decimal taxPct;

  /// Parte do retorno paga como proventos (usada quando a carteira retira
  /// os proventos).
  final Decimal incomeYieldPct;

  Decimal? returnOf(String assetId, AssetClass assetClass) =>
      assetReturnPct[assetId] ?? classReturnPct[assetClass];

  ProjectionAssumptions copyWith({
    Map<AssetClass, Decimal>? classReturnPct,
    Map<String, Decimal>? assetReturnPct,
    Decimal? inflationPct,
    Decimal? cashReturnPct,
    Decimal? fxChangePct,
    Decimal? adminFeePct,
    Decimal? tradeCostPct,
    Decimal? taxPct,
    Decimal? incomeYieldPct,
  }) => ProjectionAssumptions(
    classReturnPct: classReturnPct ?? this.classReturnPct,
    assetReturnPct: assetReturnPct ?? this.assetReturnPct,
    inflationPct: inflationPct ?? this.inflationPct,
    cashReturnPct: cashReturnPct ?? this.cashReturnPct,
    fxChangePct: fxChangePct ?? this.fxChangePct,
    adminFeePct: adminFeePct ?? this.adminFeePct,
    tradeCostPct: tradeCostPct ?? this.tradeCostPct,
    taxPct: taxPct ?? this.taxPct,
    incomeYieldPct: incomeYieldPct ?? this.incomeYieldPct,
  );

  Map<String, Object?> toJson() => {
    'class_return_pct': {
      for (final e in classReturnPct.entries) e.key.code: e.value.toString(),
    },
    'asset_return_pct': {
      for (final e in assetReturnPct.entries) e.key: e.value.toString(),
    },
    'inflation_pct': inflationPct.toString(),
    'cash_return_pct': cashReturnPct.toString(),
    'fx_change_pct': fxChangePct.toString(),
    'admin_fee_pct': adminFeePct.toString(),
    'trade_cost_pct': tradeCostPct.toString(),
    'tax_pct': taxPct.toString(),
    'income_yield_pct': incomeYieldPct.toString(),
  };

  static ProjectionAssumptions fromJson(Map<String, Object?> j) {
    Decimal dec(String key) =>
        j[key] == null ? Decimal.zero : Decimal.parse(j[key]! as String);
    final classes = (j['class_return_pct'] as Map?) ?? const {};
    final assets = (j['asset_return_pct'] as Map?) ?? const {};
    return ProjectionAssumptions(
      classReturnPct: {
        for (final e in classes.entries)
          byCode(AssetClass.values, e.key as String): Decimal.parse(
            e.value as String,
          ),
      },
      assetReturnPct: {
        for (final e in assets.entries)
          e.key as String: Decimal.parse(e.value as String),
      },
      inflationPct: dec('inflation_pct'),
      cashReturnPct: dec('cash_return_pct'),
      fxChangePct: dec('fx_change_pct'),
      adminFeePct: dec('admin_fee_pct'),
      tradeCostPct: dec('trade_cost_pct'),
      taxPct: dec('tax_pct'),
      incomeYieldPct: dec('income_yield_pct'),
    );
  }

  /// Premissas iniciais de exemplo de cada cenário (DECISIONS D-67): só para
  /// a tela não abrir vazia. Não são previsão nem vêm de dados de mercado, e
  /// a tela pede que o usuário as revise.
  static ProjectionAssumptions example(
    ScenarioKind kind, {
    Decimal? tradeCostPct,
  }) {
    Decimal d(String v) => Decimal.parse(v);
    final (inflation, cash, br, intl, crypto) = switch (kind) {
      ScenarioKind.pessimistic => ('6', '8', '4', '3', '-20'),
      ScenarioKind.base || ScenarioKind.custom => ('4.5', '10', '11', '8', '5'),
      ScenarioKind.optimistic => ('3.5', '12', '16', '12', '30'),
    };
    return ProjectionAssumptions(
      classReturnPct: {
        AssetClass.stockBr: d(br),
        AssetClass.fii: d(br),
        AssetClass.etfBr: d(br),
        AssetClass.bdr: d(intl),
        AssetClass.stockIntl: d(intl),
        AssetClass.etfIntl: d(intl),
        AssetClass.reit: d(intl),
        AssetClass.crypto: d(crypto),
      },
      inflationPct: d(inflation),
      cashReturnPct: d(cash),
      tradeCostPct: tradeCostPct ?? Decimal.zero,
      taxPct: d('15'),
    );
  }
}

/// Cenário guardado em `hypo_scenarios`.
class ProjectionScenario {
  const ProjectionScenario({
    this.id,
    this.portfolioId,
    required this.name,
    required this.kind,
    required this.assumptions,
  });

  final String? id;
  final String? portfolioId;
  final String name;
  final ScenarioKind kind;
  final ProjectionAssumptions assumptions;

  ProjectionScenario copyWith({
    (String?,)? id,
    String? name,
    ProjectionAssumptions? assumptions,
  }) => ProjectionScenario(
    id: id == null ? this.id : id.$1,
    portfolioId: portfolioId,
    name: name ?? this.name,
    kind: kind,
    assumptions: assumptions ?? this.assumptions,
  );

  /// Pessimista, base e otimista com as premissas de exemplo.
  static List<ProjectionScenario> defaults({
    String? portfolioId,
    Decimal? tradeCostPct,
  }) => [
    for (final k in [
      ScenarioKind.pessimistic,
      ScenarioKind.base,
      ScenarioKind.optimistic,
    ])
      ProjectionScenario(
        portfolioId: portfolioId,
        name: k.label,
        kind: k,
        assumptions: ProjectionAssumptions.example(
          k,
          tradeCostPct: tradeCostPct,
        ),
      ),
  ];
}

/// Um ativo da projeção, com o peso-alvo.
class ProjectionSleeve {
  const ProjectionSleeve({
    required this.assetId,
    required this.symbol,
    required this.assetClass,
    required this.foreign,
    required this.weight,
  });

  final String assetId;
  final String symbol;
  final AssetClass assetClass;

  /// Em moeda diferente da moeda-base (sofre a variação cambial).
  final bool foreign;

  /// Fração do patrimônio (0,6 = 60%).
  final Decimal weight;
}

/// Aporte ou saque recorrente da projeção.
class ProjectionFlow {
  const ProjectionFlow({
    required this.kind,
    required this.frequency,
    this.amount,
    this.pct,
    this.inflationAdjusted = false,
  });

  /// Os aportes e saques da carteira hipotética, contados a partir do
  /// início da projeção (as datas da regra servem ao backtest).
  factory ProjectionFlow.of(CashflowRule r) => ProjectionFlow(
    kind: r.kind,
    frequency: r.frequency,
    amount: r.amount,
    pct: r.pct,
    inflationAdjusted: r.adjustment == CashflowAdjustment.ipca,
  );

  final CashflowKind kind;
  final CashflowFrequency frequency;

  /// Valor fixo, na moeda-base, em dinheiro de hoje se [inflationAdjusted].
  final Decimal? amount;

  /// Percentual do patrimônio.
  final Decimal? pct;
  final bool inflationAdjusted;

  /// Acontece no fim do mês [month] (1 = fim do primeiro mês)?
  bool occursIn(int month) => switch (frequency) {
    CashflowFrequency.monthly => true,
    CashflowFrequency.quarterly => month % 3 == 0,
    CashflowFrequency.yearly => month % 12 == 0,
    CashflowFrequency.once => month == 1,
  };
}

/// Parâmetros comuns aos cenários.
class ProjectionParams {
  const ProjectionParams({
    required this.start,
    required this.months,
    required this.capital,
    required this.baseCurrency,
    required this.sleeves,
    required this.cashWeight,
    this.flows = const [],
    this.rebalance = const RebalanceRule.none(),
    this.dividends = DividendPolicy.reinvest,
  });

  /// Data de hoje: o mês 0.
  final LocalDate start;
  final int months;
  final Decimal capital;
  final String baseCurrency;
  final List<ProjectionSleeve> sleeves;

  /// Fração do caixa-alvo.
  final Decimal cashWeight;
  final List<ProjectionFlow> flows;
  final RebalanceRule rebalance;
  final DividendPolicy dividends;

  static const maxMonths = 100 * 12;

  void validate() {
    if (months < 1 || months > maxMonths) {
      throw const DataError('O prazo vai de 1 mês a 100 anos.');
    }
    if (capital < Decimal.zero) {
      throw const DataError('O capital não pode ser negativo.');
    }
    var sum = cashWeight;
    for (final s in sleeves) {
      sum += s.weight;
    }
    if (sleeves.isEmpty && cashWeight == Decimal.zero) {
      throw const DataError('A carteira não tem ativos.');
    }
    if ((sum - Decimal.one).abs() > Decimal.parse('0.000001')) {
      throw const DataError('Os pesos da carteira devem somar 100%.');
    }
  }
}

/// Um mês da projeção.
class ProjectionPoint {
  const ProjectionPoint({
    required this.month,
    required this.date,
    required this.value,
    required this.realValue,
    required this.invested,
  });

  final int month;
  final LocalDate date;

  /// Patrimônio nominal.
  final Decimal value;

  /// Patrimônio em dinheiro de hoje (descontada a inflação do cenário).
  final Decimal realValue;

  /// Capital + aportes − saques (acumulados, nominais).
  final Decimal invested;
}

/// Resultado de um cenário.
class ProjectionResult {
  const ProjectionResult({
    required this.scenario,
    required this.capital,
    required this.points,
    required this.contributions,
    required this.withdrawals,
    required this.incomeWithdrawn,
    required this.costs,
    required this.costBasis,
    required this.tax,
    required this.capitalLimited,
  });

  final ProjectionScenario scenario;
  final Decimal capital;
  final List<ProjectionPoint> points;
  final Decimal contributions;
  final Decimal withdrawals;

  /// Proventos retirados da carteira.
  final Decimal incomeWithdrawn;

  /// Custos de negociação e de administração.
  final Decimal costs;

  /// Custo de aquisição do que sobrou no fim (base do IR estimado).
  final Decimal costBasis;

  /// IR estimado no resgate total, no fim.
  final Decimal tax;

  /// Algum saque foi limitado ao patrimônio (o dinheiro acabou).
  final bool capitalLimited;

  ProjectionPoint get last => points.last;
  Decimal get finalValue => last.value;
  Decimal get finalReal => last.realValue;

  /// Patrimônio depois do IR estimado.
  Decimal get net => finalValue - tax;

  /// Em dinheiro de hoje.
  Decimal get netReal => finalValue == Decimal.zero
      ? Decimal.zero
      : DecimalMath.divide(net * last.realValue, finalValue);

  /// Ganho = patrimônio final − capital − aportes + saques + proventos
  /// retirados (antes do IR).
  Decimal get gain =>
      finalValue - capital - contributions + withdrawals + incomeWithdrawn;
}

/// O motor (`docs/FORMULAS.md` §17).
abstract final class Projection {
  static final _hundred = Decimal.fromInt(100);
  static final _twelfth = DecimalMath.divide(Decimal.one, Decimal.fromInt(12));

  /// Taxa mensal equivalente a [annualPct] % a.a.: `(1 + a)^(1/12) − 1`.
  static Decimal monthlyRate(Decimal annualPct) {
    final a = DecimalMath.divide(annualPct, _hundred);
    if (a <= -Decimal.one) {
      throw const DataError('Um retorno anual não pode ser de −100% ou menos.');
    }
    return DecimalMath.pow(Decimal.one + a, _twelfth) - Decimal.one;
  }

  static List<ProjectionResult> runAll(
    ProjectionParams p,
    List<ProjectionScenario> scenarios,
  ) => [for (final s in scenarios) run(p, s)];

  static ProjectionResult run(ProjectionParams p, ProjectionScenario scenario) {
    p.validate();
    final a = scenario.assumptions;
    final n = p.sleeves.length;
    Decimal r(Decimal v) => DecimalMath.rescale(v);
    Decimal pct(Decimal v) => DecimalMath.divide(v, _hundred);

    // Fatores mensais, calculados uma vez.
    final fx = monthlyRate(a.fxChangePct);
    final growth = <Decimal>[];
    for (final s in p.sleeves) {
      final ret = a.returnOf(s.assetId, s.assetClass);
      if (ret == null) {
        throw DataError(
          'Falta o retorno de ${s.symbol} no cenário ${scenario.name}.',
        );
      }
      var g = Decimal.one + monthlyRate(ret);
      if (s.foreign) g = r(g * (Decimal.one + fx));
      growth.add(g);
    }
    final yieldM = monthlyRate(a.incomeYieldPct);
    final cashM = Decimal.one + monthlyRate(a.cashReturnPct);
    final inflationM = Decimal.one + monthlyRate(a.inflationPct);
    final feePct = pct(a.adminFeePct);
    if (feePct >= Decimal.one) {
      throw const DataError('A taxa de administração deve ser menor que 100%.');
    }
    final feeM =
        Decimal.one -
        DecimalMath.pow(Decimal.one - feePct, _twelfth); // fração ao mês
    final cost = pct(a.tradeCostPct);
    if (cost >= Decimal.one) {
      throw const DataError('O custo por operação deve ser menor que 100%.');
    }

    // Compra inicial pelos pesos, com o custo.
    final values = List<Decimal>.filled(n, Decimal.zero);
    var costs = Decimal.zero;
    var cash = r(p.capital * p.cashWeight);
    for (var i = 0; i < n; i++) {
      final budget = r(p.capital * p.sleeves[i].weight);
      final net = DecimalMath.divide(budget, Decimal.one + cost);
      values[i] = net;
      costs += budget - net;
    }
    var basis = p.capital;
    var invested = p.capital;
    var contributions = Decimal.zero;
    var withdrawals = Decimal.zero;
    var income = Decimal.zero;
    var deflator = Decimal.one;
    var limited = false;

    Decimal total() => values.fold(cash, (s, v) => s + v);

    final points = <ProjectionPoint>[
      ProjectionPoint(
        month: 0,
        date: p.start,
        value: r(total()),
        realValue: r(total()),
        invested: invested,
      ),
    ];

    for (var m = 1; m <= p.months; m++) {
      // 1. Rendimento do mês, custo de administração e proventos retirados.
      for (var i = 0; i < n; i++) {
        final start = values[i];
        var v = r(start * growth[i]);
        if (p.dividends == DividendPolicy.withdraw) {
          final paid = r(start * yieldM);
          v -= paid;
          income += paid;
        }
        final fee = r(v * feeM);
        values[i] = v - fee;
        costs += fee;
      }
      cash = r(cash * cashM);
      deflator = r(deflator * inflationM);

      // 2. Aportes e saques do fim do mês.
      for (final f in p.flows) {
        if (!f.occursIn(m)) continue;
        Decimal amount;
        if (f.pct != null) {
          amount = r(total() * pct(f.pct!));
        } else {
          amount = f.amount ?? Decimal.zero;
          if (f.inflationAdjusted) amount = r(amount * deflator);
        }
        if (amount <= Decimal.zero) continue;
        if (f.kind == CashflowKind.contribution) {
          contributions += amount;
          invested += amount;
          basis += amount;
          cash += r(amount * p.cashWeight);
          for (var i = 0; i < n; i++) {
            final budget = r(amount * p.sleeves[i].weight);
            final net = DecimalMath.divide(budget, Decimal.one + cost);
            values[i] += net;
            costs += budget - net;
          }
        } else {
          final before = total();
          final taken = _withdraw(amount, values, cash, cost);
          cash = taken.cash;
          costs += taken.cost;
          if (taken.paid < amount) limited = true;
          withdrawals += taken.paid;
          invested -= taken.paid;
          if (before > Decimal.zero) {
            // O custo de aquisição sai na proporção do que foi vendido.
            final after = total();
            basis = r(DecimalMath.divide(basis * after, before));
          }
        }
      }

      // 3. Rebalanceamento.
      if (_rebalanceDue(p, m, values, total())) {
        final v = total();
        var turnover = Decimal.zero;
        for (var i = 0; i < n; i++) {
          turnover += (r(v * p.sleeves[i].weight) - values[i]).abs();
        }
        final c = r(turnover * cost);
        costs += c;
        final after = v - c;
        for (var i = 0; i < n; i++) {
          values[i] = r(after * p.sleeves[i].weight);
        }
        cash = r(after * p.cashWeight);
      }

      final t = r(total());
      points.add(
        ProjectionPoint(
          month: m,
          date: p.start.addMonths(m),
          value: t,
          realValue: DecimalMath.divide(t, deflator),
          invested: invested,
        ),
      );
    }

    final end = points.last.value;
    final gainForTax = end - basis;
    final tax = gainForTax > Decimal.zero
        ? DecimalMath.roundHalfUp(gainForTax * pct(a.taxPct))
        : Decimal.zero;
    return ProjectionResult(
      scenario: scenario,
      capital: p.capital,
      points: points,
      contributions: contributions,
      withdrawals: withdrawals,
      incomeWithdrawn: r(income),
      costs: r(costs),
      costBasis: r(basis),
      tax: tax,
      capitalLimited: limited,
    );
  }

  static bool _rebalanceDue(
    ProjectionParams p,
    int month,
    List<Decimal> values,
    Decimal total,
  ) {
    final rule = p.rebalance;
    switch (rule.kind) {
      case RebalanceKind.none:
        return false;
      case RebalanceKind.periodic:
        return month % rule.period!.months == 0;
      case RebalanceKind.band:
        if (total <= Decimal.zero) return false;
        final band = DecimalMath.divide(rule.bandPct!, _hundred);
        for (var i = 0; i < values.length; i++) {
          final w = DecimalMath.divide(values[i], total);
          if ((w - p.sleeves[i].weight).abs() > band) return true;
        }
        return false;
    }
  }

  /// Tira [amount] do caixa e, se faltar, vende na proporção do valor de
  /// cada ativo: para receber `F`, vende `F ÷ (1 − custo)`. Limitado ao que
  /// existe.
  static ({Decimal cash, Decimal paid, Decimal cost}) _withdraw(
    Decimal amount,
    List<Decimal> values,
    Decimal cash,
    Decimal cost,
  ) {
    if (amount <= cash) return (cash: cash - amount, paid: amount, cost: _z);
    final missing = amount - cash;
    final invested = values.fold(Decimal.zero, (s, v) => s + v);
    final available = invested * (Decimal.one - cost);
    if (invested <= Decimal.zero || available <= missing) {
      // Vende tudo.
      final paid = cash + available;
      for (var i = 0; i < values.length; i++) {
        values[i] = Decimal.zero;
      }
      return (
        cash: Decimal.zero,
        paid: DecimalMath.rescale(paid),
        cost: DecimalMath.rescale(invested - available),
      );
    }
    final gross = DecimalMath.divide(missing, Decimal.one - cost);
    for (var i = 0; i < values.length; i++) {
      values[i] -= DecimalMath.divide(gross * values[i], invested);
    }
    return (
      cash: Decimal.zero,
      paid: amount,
      cost: DecimalMath.rescale(gross - missing),
    );
  }

  static final _z = Decimal.zero;
}
