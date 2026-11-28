import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../application/simulators/simulator_presets.dart';
import '../../router/app_router.dart';

/// Aba "Simuladores" da tela Simulações (SPEC §14; F10).
class SimulatorsHub extends StatelessWidget {
  const SimulatorsHub({super.key});

  static const _about = {
    SimulatorKind.compound:
        'Quanto um valor inicial e aportes mensais rendem com juros '
        'compostos, em valores do prazo e em dinheiro de hoje.',
    SimulatorKind.retirement:
        'Quanto patrimônio a renda desejada exige, quanto aportar e até '
        'quando o dinheiro dura, com retornos reais.',
    SimulatorKind.goal:
        'O aporte mensal para chegar a um objetivo no prazo, ou em quanto '
        'tempo um aporte chega lá.',
    SimulatorKind.comparator:
        'Investimentos lado a lado: rentabilidade, custos, IR estimado, '
        'liquidez e risco no mesmo prazo.',
  };

  static const _icons = {
    SimulatorKind.compound: Icons.trending_up,
    SimulatorKind.retirement: Icons.beach_access_outlined,
    SimulatorKind.goal: Icons.flag_outlined,
    SimulatorKind.comparator: Icons.compare_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final kind in SimulatorKind.values)
              SizedBox(
                width: 470,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: Key('sim-${kind.code}'),
                    onTap: () => context.go(Routes.simulator(kind.code)),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(_icons[kind], color: theme.colorScheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  kind.label,
                                  style: theme.textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _about[kind]!,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'A projeção de uma carteira hipotética, com cenários pessimista, '
          'base e otimista, fica na aba "Projeção" da carteira.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
