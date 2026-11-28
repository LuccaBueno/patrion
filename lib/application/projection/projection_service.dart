import 'dart:convert';

import 'package:decimal/decimal.dart';

import '../../core/errors/app_error.dart';
import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import '../../data/repositories/hypo_repositories.dart';
import '../../data/repositories/asset_repository.dart';
import '../../domain/hypothetical/hypo_portfolio.dart';
import '../../domain/portfolio/codes.dart';
import '../../domain/projection/projection.dart';
import '../hypothetical/backtest_service.dart';

/// Projeção das carteiras hipotéticas (SPEC §13.7; DECISIONS D-67). Lê a
/// carteira e o catálogo e só escreve em `hypo_scenarios` (regra 4).
class ProjectionService {
  ProjectionService(this._repos, this._assets, this._backtest);

  final HypoRepositories _repos;
  final AssetRepository _assets;
  final BacktestService _backtest;

  static final _hundred = Decimal.fromInt(100);

  /// Cenários guardados da carteira; sem nenhum, os três de exemplo (ainda
  /// não guardados, sem `id`).
  Future<List<ProjectionScenario>> scenarios(HypoPortfolio p) async {
    final stored = await _repos.scenarios.forPortfolio(p.id);
    if (stored.isEmpty) {
      return ProjectionScenario.defaults(
        portfolioId: p.id,
        tradeCostPct: p.assumptions.costPct,
      );
    }
    final order = {for (final (i, k) in ScenarioKind.values.indexed) k: i};
    return [
      for (final s in stored)
        ProjectionScenario(
          id: s.id,
          portfolioId: s.portfolioId,
          name: s.name,
          kind: byCode(ScenarioKind.values, s.kind),
          assumptions: ProjectionAssumptions.fromJson(
            jsonDecode(s.assumptionsJson) as Map<String, Object?>,
          ),
        ),
    ]..sort((a, b) => order[a.kind]!.compareTo(order[b.kind]!));
  }

  /// Grava os cenários da carteira: cria os novos, atualiza os que têm `id`
  /// e exclui (tombstone) os que saíram.
  Future<void> saveScenarios(
    String portfolioId,
    List<ProjectionScenario> scenarios,
  ) => _repos.transaction(() async {
    for (final s in scenarios) {
      if (s.name.trim().isEmpty) {
        throw const DataError('Dê um nome a cada cenário.');
      }
    }
    final keep = {for (final s in scenarios) ?s.id};
    for (final s in await _repos.scenarios.forPortfolio(portfolioId)) {
      if (!keep.contains(s.id)) await _repos.scenarios.remove(s.id!);
    }
    for (final s in scenarios) {
      final row = StoredScenario(
        id: s.id,
        portfolioId: portfolioId,
        name: s.name,
        kind: s.kind.code,
        assumptionsJson: jsonEncode(s.assumptions.toJson()),
      );
      if (s.id == null) {
        await _repos.scenarios.create(row);
      } else {
        await _repos.scenarios.save(row);
      }
    }
  });

  /// Ativos e pesos-alvo da carteira. Por percentual, os da composição; por
  /// valor ou quantidade, os da compra inicial na data de início, como no
  /// backtest (DECISIONS D-66), para a projeção não mudar com a cotação do
  /// dia.
  Future<({List<ProjectionSleeve> sleeves, Decimal cash})> sleeves(
    HypoPortfolio p,
  ) async {
    final assets = {
      for (final h in p.holdings) h.assetId: await _assets.byId(h.assetId),
    };
    ProjectionSleeve sleeve(String id, Decimal weight) {
      final a = assets[id];
      if (a == null) {
        throw const DataError('Um ativo da carteira não existe mais.');
      }
      return ProjectionSleeve(
        assetId: id,
        symbol: a.symbol,
        assetClass: a.assetClass,
        foreign: a.currency != p.baseCurrency,
        weight: weight,
      );
    }

    if (p.mode == CompositionMode.weight) {
      return (
        sleeves: [
          for (final h in p.holdings)
            sleeve(h.assetId, DecimalMath.divide(h.weightPct!, _hundred)),
        ],
        cash: DecimalMath.divide(p.assumptions.cashPct, _hundred),
      );
    }
    final preview = await _backtest.preview(p, p.startDate);
    if (preview.total <= Decimal.zero) {
      throw const DataError('A compra inicial não tem valor.');
    }
    final list = [
      for (final r in preview.rows)
        sleeve(r.assetId, DecimalMath.divide(r.value, preview.total)),
    ];
    // O caixa fecha os 100%, sem resíduo dos arredondamentos.
    final invested = list.fold(Decimal.zero, (s, x) => s + x.weight);
    return (sleeves: list, cash: Decimal.one - invested);
  }

  /// Parâmetros da projeção de [p] por [months] meses, a partir de
  /// [start] (hoje).
  Future<ProjectionParams> params(
    HypoPortfolio p, {
    required LocalDate start,
    required int months,
    Decimal? capital,
  }) async {
    final s = await sleeves(p);
    return ProjectionParams(
      start: start,
      months: months,
      capital: capital ?? p.initialCapital,
      baseCurrency: p.baseCurrency,
      sleeves: s.sleeves,
      cashWeight: s.cash,
      flows: [for (final c in p.cashflows) ProjectionFlow.of(c)],
      rebalance: p.rebalance,
      dividends: p.assumptions.dividends,
    );
  }

  List<ProjectionResult> run(
    ProjectionParams params,
    List<ProjectionScenario> scenarios,
  ) => Projection.runAll(params, scenarios);
}
