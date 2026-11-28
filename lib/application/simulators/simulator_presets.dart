import 'dart:convert';

import '../../core/errors/app_error.dart';
import '../../data/repositories/hypo_repositories.dart';
import '../../domain/projection/projection.dart';

/// Simuladores da F10 (SPEC §14).
enum SimulatorKind {
  compound('compound_interest', 'Juros compostos'),
  retirement('retirement', 'Aposentadoria e independência financeira'),
  goal('goal', 'Metas'),
  comparator('comparator', 'Comparador de investimentos');

  const SimulatorKind(this.code, this.label);

  /// Também é o trecho da rota (`/simulacoes/simuladores/<code>`).
  final String code;
  final String label;
}

/// Premissas guardadas de um simulador (valores dos campos, como texto).
class SimulatorPreset {
  const SimulatorPreset({
    this.id,
    required this.name,
    required this.kind,
    required this.values,
  });

  final String? id;
  final String name;
  final SimulatorKind kind;

  /// Campo → texto (e listas, no comparador), como a tela os usa.
  final Map<String, Object?> values;
}

/// Guarda as premissas dos simuladores em `hypo_scenarios`, sem carteira
/// (`portfolio_id` nulo, `kind` `custom`, DECISIONS D-67). Só escreve nas
/// tabelas `hypo_` (regra 4).
class SimulatorPresetService {
  SimulatorPresetService(this._repos);

  final HypoRepositories _repos;

  Future<List<SimulatorPreset>> all(SimulatorKind kind) async {
    final list = <SimulatorPreset>[];
    for (final s in await _repos.scenarios.forPortfolio(null)) {
      final json = jsonDecode(s.assumptionsJson);
      if (json is! Map<String, Object?> || json['simulator'] != kind.code) {
        continue;
      }
      list.add(
        SimulatorPreset(
          id: s.id,
          name: s.name,
          kind: kind,
          values: (json['values'] as Map<String, Object?>?) ?? const {},
        ),
      );
    }
    return list..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Grava com o nome dado; se já existe um com o mesmo nome no mesmo
  /// simulador, substitui.
  Future<String> save(SimulatorPreset p) => _repos.transaction(() async {
    final name = p.name.trim();
    if (name.isEmpty) throw const DataError('Dê um nome às premissas.');
    final row = StoredScenario(
      portfolioId: null,
      name: name,
      kind: ScenarioKind.custom.code,
      assumptionsJson: jsonEncode({
        'simulator': p.kind.code,
        'values': p.values,
      }),
    );
    for (final existing in await all(p.kind)) {
      if (existing.name == name) {
        await _repos.scenarios.save(
          StoredScenario(
            id: existing.id,
            portfolioId: null,
            name: name,
            kind: row.kind,
            assumptionsJson: row.assumptionsJson,
          ),
        );
        return existing.id!;
      }
    }
    return _repos.scenarios.create(row);
  });

  Future<void> delete(String id) => _repos.scenarios.remove(id);
}
