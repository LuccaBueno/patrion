import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../application/hypothetical/hypo_portfolio_service.dart';
import '../../../domain/hypothetical/hypo_portfolio.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../router/app_router.dart';
import '../../widgets/common.dart';
import '../simulators/simulators_hub.dart';
import 'hypo_widgets.dart';

/// Simulações: as carteiras hipotéticas (SPEC §13.1) e os simuladores
/// (SPEC §14; F10), em duas abas.
class HypoListScreen extends ConsumerStatefulWidget {
  const HypoListScreen({this.simulators = false, super.key});

  /// Abre na aba dos simuladores (`/simulacoes/simuladores`).
  final bool simulators;

  @override
  ConsumerState<HypoListScreen> createState() => _HypoListScreenState();
}

class _HypoListScreenState extends ConsumerState<HypoListScreen> {
  bool _archived = false;

  @override
  Widget build(BuildContext context) {
    final value = ref.watch(hypoPortfoliosProvider);
    final active = value.value?.where((p) => !p.archived).length ?? 0;
    return PageScaffold(
      title: 'Simulações',
      subtitle:
          'Carteiras hipotéticas, backtest, projeções e simuladores, '
          'separados da carteira real',
      actions: widget.simulators
          ? const []
          : [
              OutlinedButton.icon(
                key: const Key('hypo-compare'),
                onPressed: active >= 2
                    ? () => context.go(Routes.hypoCompare)
                    : null,
                icon: const Icon(Icons.compare_arrows),
                label: const Text('Comparar'),
              ),
              FilledButton.icon(
                key: const Key('hypo-new'),
                onPressed: () => context.go(Routes.hypoNew),
                icon: const Icon(Icons.add),
                label: const Text('Nova carteira'),
              ),
            ],
      child: DefaultTabController(
        key: ValueKey(widget.simulators),
        length: 2,
        initialIndex: widget.simulators ? 1 : 0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HypoBanner(
              text: widget.simulators
                  ? HypoBanner.projectionText
                  : HypoBanner.backtestText,
            ),
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              onTap: (i) {
                if ((i == 1) != widget.simulators) {
                  context.go(i == 1 ? Routes.simulators : Routes.hypos);
                }
              },
              tabs: const [
                Tab(key: Key('tab-portfolios'), text: 'Carteiras hipotéticas'),
                Tab(key: Key('tab-simulators'), text: 'Simuladores'),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: widget.simulators
                  ? const SimulatorsHub()
                  : AsyncBody(value: value, builder: _portfolios),
            ),
          ],
        ),
      ),
    );
  }

  Widget _portfolios(List<HypoPortfolio> all) {
    final list = [
      for (final p in all)
        if (p.archived == _archived) p,
    ];
    final archivedCount = all.where((p) => p.archived).length;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (archivedCount > 0 || _archived)
          Align(
            alignment: Alignment.centerLeft,
            child: FilterChip(
              key: const Key('hypo-show-archived'),
              label: Text('Arquivadas ($archivedCount)'),
              selected: _archived,
              onSelected: (v) => setState(() => _archived = v),
            ),
          ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          MessageCard(
            icon: Icons.science_outlined,
            title: _archived
                ? 'Nenhuma carteira arquivada'
                : 'Nenhuma carteira hipotética',
            message:
                'Monte uma carteira com pesos, valores ou quantidades e '
                'veja como ela teria se saído com os dados guardados e como '
                'poderia evoluir com as suas premissas.',
            action: _archived
                ? null
                : FilledButton(
                    onPressed: () => context.go(Routes.hypoNew),
                    child: const Text('Nova carteira'),
                  ),
          )
        else
          for (final p in list) _PortfolioTile(p),
      ],
    );
  }
}

class _PortfolioTile extends ConsumerWidget {
  const _PortfolioTile(this.p);

  final HypoPortfolio p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.read(hypoPortfolioServiceProvider);
    final theme = Theme.of(context);
    final details = [
      'Início ${Fmt.date(p.startDate)}',
      'capital ${Fmt.money(p.initialCapital, p.baseCurrency)}',
      '${p.holdings.length} ${p.holdings.length == 1 ? 'ativo' : 'ativos'}',
      p.rebalance.label.toLowerCase(),
      if (p.cashflows.isNotEmpty)
        '${p.cashflows.length} ${p.cashflows.length == 1 ? 'aporte ou saque' : 'aportes ou saques'}',
    ].join(' · ');
    return Card(
      child: ListTile(
        key: Key('hypo-tile-${p.id}'),
        leading: const Icon(Icons.science_outlined),
        title: Text(p.name),
        subtitle: Text(
          [
            if (p.objective != null && p.objective!.isNotEmpty) p.objective!,
            details,
          ].join('\n'),
          style: theme.textTheme.bodySmall,
        ),
        isThreeLine: p.objective != null && p.objective!.isNotEmpty,
        onTap: () => context.go(Routes.hypo(p.id!)),
        trailing: PortfolioMenu(portfolio: p, service: service),
      ),
    );
  }
}

/// Ações de uma carteira hipotética (lista e página da carteira).
class PortfolioMenu extends StatelessWidget {
  const PortfolioMenu({
    required this.portfolio,
    required this.service,
    this.onDeleted,
    super.key,
  });

  final HypoPortfolio portfolio;
  final HypoPortfolioService service;
  final VoidCallback? onDeleted;

  @override
  Widget build(BuildContext context) {
    final p = portfolio;
    return PopupMenuButton<String>(
      key: Key('hypo-menu-${p.id}'),
      tooltip: 'Ações',
      onSelected: (action) => _act(context, action),
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'edit', child: Text('Editar')),
        const PopupMenuItem(value: 'duplicate', child: Text('Duplicar')),
        const PopupMenuItem(value: 'rename', child: Text('Renomear')),
        PopupMenuItem(
          value: 'archive',
          child: Text(p.archived ? 'Desarquivar' : 'Arquivar'),
        ),
        const PopupMenuItem(value: 'delete', child: Text('Excluir')),
      ],
    );
  }

  Future<void> _act(BuildContext context, String action) async {
    final p = portfolio;
    try {
      switch (action) {
        case 'edit':
          context.go(Routes.hypoEdit(p.id!));
        case 'duplicate':
          final id = await service.duplicate(p.id!);
          if (context.mounted) {
            showInfo(context, '"${p.name}" duplicada.');
            context.go(Routes.hypo(id));
          }
        case 'rename':
          final name = await _askName(context, p.name);
          if (name != null) await service.rename(p.id!, name);
        case 'archive':
          await service.setArchived(p.id!, !p.archived);
          if (context.mounted) {
            showInfo(
              context,
              p.archived
                  ? '"${p.name}" desarquivada.'
                  : '"${p.name}" arquivada.',
            );
          }
        case 'delete':
          final ok = await confirm(
            context,
            title: 'Excluir "${p.name}"?',
            message:
                'A carteira hipotética, a composição, os aportes e as '
                'execuções guardadas saem deste PC e, pelo save, dos outros. '
                'A carteira real não muda.',
          );
          if (ok) {
            await service.delete(p.id!);
            onDeleted?.call();
          }
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  static Future<String?> _askName(BuildContext context, String current) {
    final controller = TextEditingController(text: current);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Renomear'),
        content: TextField(
          key: const Key('hypo-rename-field'),
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Nome'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
  }
}
