import 'package:clock/clock.dart';

import '../../core/errors/app_error.dart';
import '../../core/time/instant_format.dart';
import '../../data/repositories/hypo_repositories.dart';
import '../../domain/hypothetical/hypo_portfolio.dart';

/// Gestão das carteiras hipotéticas (SPEC §13.1): criar, editar, duplicar,
/// renomear, arquivar e excluir. Só escreve nas tabelas `hypo_` (regra 4).
class HypoPortfolioService {
  HypoPortfolioService(this._repos, {Clock wallClock = const Clock()})
    : _clock = wallClock;

  final HypoRepositories _repos;
  final Clock _clock;

  /// Carteira com a composição e os aportes; nula se não existe mais.
  Future<HypoPortfolio?> load(String id) async {
    final p = await _repos.portfolios.byId(id);
    if (p == null) return null;
    return p.copyWith(
      holdings: await _repos.holdings.forPortfolio(id),
      cashflows: await _repos.cashflows.forPortfolio(id),
    );
  }

  /// Todas, em ordem de nome, com a composição e os aportes.
  Future<List<HypoPortfolio>> all() async => [
    for (final p in await _repos.portfolios.all())
      p.copyWith(
        holdings: await _repos.holdings.forPortfolio(p.id!),
        cashflows: await _repos.cashflows.forPortfolio(p.id!),
      ),
  ];

  /// [all] a cada alteração nas tabelas hipotéticas.
  Stream<List<HypoPortfolio>> watchAll() async* {
    yield await all();
    await for (final _ in _repos.watchChanges()) {
      yield await all();
    }
  }

  Future<String> create(HypoPortfolio p) => _repos.transaction(() async {
    p.validate();
    final id = await _repos.portfolios.create(p);
    for (final h in p.holdings) {
      await _repos.holdings.create(id, h);
    }
    for (final c in p.cashflows) {
      await _repos.cashflows.create(id, c);
    }
    return id;
  });

  /// Grava a carteira [p] (com `id`), trocando a composição e os aportes:
  /// os que saíram ficam excluídos (tombstone).
  Future<void> update(HypoPortfolio p) => _repos.transaction(() async {
    p.validate();
    final id = p.id!;
    final current = await _repos.portfolios.byId(id);
    if (current == null) throw const DataError('A carteira não existe mais.');
    await _repos.portfolios.save(p.copyWith(archivedAt: (current.archivedAt,)));
    final holdings = await _repos.holdings.forPortfolio(id);
    final keep = {for (final h in p.holdings) ?h.id};
    for (final h in holdings) {
      if (!keep.contains(h.id)) await _repos.holdings.remove(h.id!);
    }
    for (final h in p.holdings) {
      if (h.id == null) {
        await _repos.holdings.create(id, h);
      } else {
        await _repos.holdings.save(id, h);
      }
    }
    final rules = await _repos.cashflows.forPortfolio(id);
    final keepRules = {for (final c in p.cashflows) ?c.id};
    for (final c in rules) {
      if (!keepRules.contains(c.id)) await _repos.cashflows.remove(c.id!);
    }
    for (final c in p.cashflows) {
      if (c.id == null) {
        await _repos.cashflows.create(id, c);
      } else {
        await _repos.cashflows.save(id, c);
      }
    }
  });

  /// Cópia com outro nome e os cenários de projeção, sem as execuções.
  Future<String> duplicate(String id, {String? name}) async {
    final p = await load(id);
    if (p == null) throw const DataError('A carteira não existe mais.');
    final copy = await create(
      p.copyWith(
        name: name ?? '${p.name} (cópia)',
        archivedAt: (null,),
        duplicatedFromId: id,
        holdings: [for (final h in p.holdings) h.withId(null)],
        cashflows: [for (final c in p.cashflows) c.withId(null)],
      ),
    );
    for (final s in await _repos.scenarios.forPortfolio(id)) {
      await _repos.scenarios.create(
        StoredScenario(
          portfolioId: copy,
          name: s.name,
          kind: s.kind,
          assumptionsJson: s.assumptionsJson,
        ),
      );
    }
    return copy;
  }

  Future<void> rename(String id, String name) => _repos.transaction(() async {
    final p = await _repos.portfolios.byId(id);
    if (p == null) throw const DataError('A carteira não existe mais.');
    if (name.trim().isEmpty) throw const DataError('Informe o nome.');
    await _repos.portfolios.save(p.copyWith(name: name.trim()));
  });

  Future<void> setArchived(String id, bool archived) =>
      _repos.transaction(() async {
        final p = await _repos.portfolios.byId(id);
        if (p == null) throw const DataError('A carteira não existe mais.');
        await _repos.portfolios.save(
          p.copyWith(
            archivedAt: (archived ? formatInstant(_clock.now()) : null,),
          ),
        );
      });

  /// Exclui (tombstone) a carteira, a composição, os aportes, as execuções
  /// e os cenários de projeção.
  Future<void> delete(String id) => _repos.transaction(() async {
    for (final h in await _repos.holdings.forPortfolio(id)) {
      await _repos.holdings.remove(h.id!);
    }
    for (final c in await _repos.cashflows.forPortfolio(id)) {
      await _repos.cashflows.remove(c.id!);
    }
    for (final r in await _repos.runs.forPortfolio(id)) {
      await _repos.runs.remove(r.id!);
    }
    for (final s in await _repos.scenarios.forPortfolio(id)) {
      await _repos.scenarios.remove(s.id!);
    }
    await _repos.portfolios.remove(id);
  });

  /// Alguma carteira hipotética usa o ativo (o catálogo não deve excluí-lo).
  Future<bool> usesAsset(String assetId) =>
      _repos.holdings.anyForAsset(assetId);
}
