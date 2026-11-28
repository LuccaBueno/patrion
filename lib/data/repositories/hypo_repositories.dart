import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/time/local_date.dart';
import '../../domain/hypothetical/hypo_portfolio.dart';
import '../../domain/hypothetical/hypo_run.dart';
import '../../domain/portfolio/codes.dart';
import '../db/app_database.dart';
import '../sync/sync_context.dart';
import 'sync_repository.dart';

/// Carteiras hipotéticas (`hypo_portfolios`). Separadas da carteira real
/// (regra 4; `docs/BANCO.md` §8): nada aqui lê ou grava tabelas reais.
class HypoPortfolioRepository
    extends SyncRepository<$HypoPortfoliosTable, HypoPortfolioRow> {
  HypoPortfolioRepository(super.db, super.sync);

  @override
  $HypoPortfoliosTable get table => db.hypoPortfolios;

  Future<String> create(HypoPortfolio v) => insertRow(_companion(v));

  Future<void> save(HypoPortfolio v) => updateRow(v.id!, _companion(v));

  Future<void> remove(String id) => softDelete(id);

  Future<HypoPortfolio?> byId(String id) async {
    final row = await findRowById(id);
    return row == null ? null : _toEntity(row);
  }

  Future<List<HypoPortfolio>> all() async =>
      (await _ordered().get()).map(_toEntity).toList();

  SimpleSelectStatement<$HypoPortfoliosTable, HypoPortfolioRow> _ordered() =>
      selectAlive()..orderBy([(t) => OrderingTerm.asc(t.name)]);

  static HypoPortfoliosCompanion _companion(HypoPortfolio v) =>
      HypoPortfoliosCompanion(
        name: Value(v.name.trim()),
        description: Value(v.description),
        objective: Value(v.objective),
        startDate: Value(v.startDate.toString()),
        baseCurrency: Value(v.baseCurrency),
        initialCapital: Value(v.initialCapital),
        compositionMode: Value(v.mode.code),
        benchmarkJson: Value(HypoPortfolio.encodeBenchmarks(v.benchmarks)),
        rebalanceJson: Value(jsonEncode(v.rebalance.toJson())),
        assumptionsJson: Value(jsonEncode(v.assumptions.toJson())),
        methodology: Value(v.methodology),
        archivedAt: Value(v.archivedAt),
        duplicatedFromId: Value(v.duplicatedFromId),
      );

  static HypoPortfolio _toEntity(HypoPortfolioRow r) => HypoPortfolio(
    id: r.id,
    name: r.name,
    description: r.description,
    objective: r.objective,
    startDate: LocalDate.parse(r.startDate),
    baseCurrency: r.baseCurrency,
    initialCapital: r.initialCapital,
    mode: byCode(CompositionMode.values, r.compositionMode),
    benchmarks: HypoPortfolio.decodeBenchmarks(r.benchmarkJson),
    rebalance: RebalanceRule.fromJson(
      jsonDecode(r.rebalanceJson) as Map<String, Object?>,
    ),
    assumptions: HypoAssumptions.fromJson(
      jsonDecode(r.assumptionsJson) as Map<String, Object?>,
    ),
    methodology: r.methodology,
    archivedAt: r.archivedAt,
    duplicatedFromId: r.duplicatedFromId,
  );
}

/// Composição (`hypo_holdings`).
class HypoHoldingRepository
    extends SyncRepository<$HypoHoldingsTable, HypoHoldingRow> {
  HypoHoldingRepository(super.db, super.sync);

  @override
  $HypoHoldingsTable get table => db.hypoHoldings;

  Future<String> create(String portfolioId, HypoHolding v) =>
      insertRow(_companion(portfolioId, v));

  Future<void> save(String portfolioId, HypoHolding v) =>
      updateRow(v.id!, _companion(portfolioId, v));

  Future<void> remove(String id) => softDelete(id);

  Future<List<HypoHolding>> forPortfolio(String portfolioId) async {
    final q = selectAlive()
      ..where((t) => t.portfolioId.equals(portfolioId))
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    return (await q.get()).map(_toEntity).toList();
  }

  /// Quantas composições vivas usam o ativo (para não excluí-lo do
  /// catálogo enquanto uma carteira hipotética o usa).
  Future<bool> anyForAsset(String assetId) async {
    final q = selectAlive()
      ..where((t) => t.assetId.equals(assetId))
      ..limit(1);
    return (await q.getSingleOrNull()) != null;
  }

  static HypoHoldingsCompanion _companion(String portfolioId, HypoHolding v) =>
      HypoHoldingsCompanion(
        portfolioId: Value(portfolioId),
        assetId: Value(v.assetId),
        weightPct: Value(v.weightPct),
        quantity: Value(v.quantity),
        amount: Value(v.amount),
      );

  static HypoHolding _toEntity(HypoHoldingRow r) => HypoHolding(
    id: r.id,
    assetId: r.assetId,
    weightPct: r.weightPct,
    quantity: r.quantity,
    amount: r.amount,
  );
}

/// Aportes e saques (`hypo_cashflow_rules`).
class HypoCashflowRuleRepository
    extends SyncRepository<$HypoCashflowRulesTable, HypoCashflowRuleRow> {
  HypoCashflowRuleRepository(super.db, super.sync);

  @override
  $HypoCashflowRulesTable get table => db.hypoCashflowRules;

  Future<String> create(String portfolioId, CashflowRule v) =>
      insertRow(_companion(portfolioId, v));

  Future<void> save(String portfolioId, CashflowRule v) =>
      updateRow(v.id!, _companion(portfolioId, v));

  Future<void> remove(String id) => softDelete(id);

  Future<List<CashflowRule>> forPortfolio(String portfolioId) async {
    final q = selectAlive()
      ..where((t) => t.portfolioId.equals(portfolioId))
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    return (await q.get()).map(_toEntity).toList();
  }

  static HypoCashflowRulesCompanion _companion(
    String portfolioId,
    CashflowRule v,
  ) => HypoCashflowRulesCompanion(
    portfolioId: Value(portfolioId),
    kind: Value(v.kind.code),
    frequency: Value(v.frequency.code),
    amount: Value(v.amount),
    pct: Value(v.pct),
    adjustment: Value(v.adjustment.code),
    startDate: Value(v.startDate.toString()),
    endDate: Value(v.endDate?.toString()),
  );

  static CashflowRule _toEntity(HypoCashflowRuleRow r) => CashflowRule(
    id: r.id,
    kind: byCode(CashflowKind.values, r.kind),
    frequency: byCode(CashflowFrequency.values, r.frequency),
    amount: r.amount,
    pct: r.pct,
    adjustment: byCode(CashflowAdjustment.values, r.adjustment),
    startDate: LocalDate.parse(r.startDate),
    endDate: r.endDate == null ? null : LocalDate.parse(r.endDate!),
  );
}

/// Execuções guardadas (`hypo_runs`).
class HypoRunRepository extends SyncRepository<$HypoRunsTable, HypoRunRow> {
  HypoRunRepository(super.db, super.sync);

  @override
  $HypoRunsTable get table => db.hypoRuns;

  Future<String> create(HypoRun v) => insertRow(
    HypoRunsCompanion(
      portfolioId: Value(v.portfolioId),
      kind: Value(v.kind),
      label: Value(v.label),
      paramsJson: Value(v.paramsJson),
      dataFingerprintJson: Value(v.fingerprintJson),
      appVersion: Value(v.appVersion),
      engineVersion: Value(v.engineVersion),
      summaryJson: Value(v.summaryJson),
      warningsJson: Value(v.warningsJson),
    ),
  );

  Future<void> remove(String id) => softDelete(id);

  Future<HypoRun?> byId(String id) async {
    final row = await findRowById(id);
    return row == null ? null : _toEntity(row);
  }

  Future<List<HypoRun>> forPortfolio(String portfolioId) async {
    final q = selectAlive()
      ..where((t) => t.portfolioId.equals(portfolioId))
      ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return (await q.get()).map(_toEntity).toList();
  }

  static HypoRun _toEntity(HypoRunRow r) => HypoRun(
    id: r.id,
    portfolioId: r.portfolioId,
    kind: r.kind,
    label: r.label,
    paramsJson: r.paramsJson,
    fingerprintJson: r.dataFingerprintJson,
    appVersion: r.appVersion,
    engineVersion: r.engineVersion,
    summaryJson: r.summaryJson,
    warningsJson: r.warningsJson,
    createdAt: r.createdAt,
  );
}

/// Cenários de projeção e premissas guardadas dos simuladores
/// (`hypo_scenarios`, F10). O JSON fica como está: quem lê é o serviço.
class HypoScenarioRepository
    extends SyncRepository<$HypoScenariosTable, HypoScenarioRow> {
  HypoScenarioRepository(super.db, super.sync);

  @override
  $HypoScenariosTable get table => db.hypoScenarios;

  Future<String> create(StoredScenario v) => insertRow(_companion(v));

  Future<void> save(StoredScenario v) => updateRow(v.id!, _companion(v));

  Future<void> remove(String id) => softDelete(id);

  /// Os da carteira [portfolioId] (nulo: os dos simuladores), na ordem em
  /// que foram criados.
  Future<List<StoredScenario>> forPortfolio(String? portfolioId) async {
    final q = selectAlive()
      ..where(
        (t) => portfolioId == null
            ? t.portfolioId.isNull()
            : t.portfolioId.equals(portfolioId),
      )
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    return (await q.get()).map(_toEntity).toList();
  }

  static HypoScenariosCompanion _companion(StoredScenario v) =>
      HypoScenariosCompanion(
        portfolioId: Value(v.portfolioId),
        name: Value(v.name.trim()),
        kind: Value(v.kind),
        assumptionsJson: Value(v.assumptionsJson),
      );

  static StoredScenario _toEntity(HypoScenarioRow r) => StoredScenario(
    id: r.id,
    portfolioId: r.portfolioId,
    name: r.name,
    kind: r.kind,
    assumptionsJson: r.assumptionsJson,
  );
}

/// Uma linha de `hypo_scenarios`.
class StoredScenario {
  const StoredScenario({
    this.id,
    this.portfolioId,
    required this.name,
    required this.kind,
    required this.assumptionsJson,
  });

  final String? id;
  final String? portfolioId;
  final String name;

  /// `pessimistic`, `base`, `optimistic` ou `custom`.
  final String kind;
  final String assumptionsJson;
}

/// Repositórios das carteiras hipotéticas, criados juntos sobre o mesmo
/// banco.
class HypoRepositories {
  HypoRepositories(this.db, SyncContext sync)
    : portfolios = HypoPortfolioRepository(db, sync),
      holdings = HypoHoldingRepository(db, sync),
      cashflows = HypoCashflowRuleRepository(db, sync),
      runs = HypoRunRepository(db, sync),
      scenarios = HypoScenarioRepository(db, sync);

  final AppDatabase db;
  final HypoPortfolioRepository portfolios;
  final HypoHoldingRepository holdings;
  final HypoCashflowRuleRepository cashflows;
  final HypoRunRepository runs;
  final HypoScenarioRepository scenarios;

  Future<T> transaction<T>(Future<T> Function() action) =>
      db.transaction(action);

  /// Avisa a cada alteração nas tabelas hipotéticas (e no catálogo de
  /// ativos, que elas referenciam).
  Stream<void> watchChanges() => db.tableUpdates(
    TableUpdateQuery.onAllTables([
      db.hypoPortfolios,
      db.hypoHoldings,
      db.hypoCashflowRules,
      db.hypoRuns,
      db.hypoScenarios,
      db.assets,
    ]),
  );
}
