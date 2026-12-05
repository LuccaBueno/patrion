import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/portfolio/portfolio_query.dart';
import '../../../domain/portfolio/corporate_actions.dart';
import '../../../domain/portfolio/operation_type.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../providers.dart';
import '../operations/operation_dialogs.dart';

/// Desdobramentos, grupamentos e bonificações da B3 ainda não lançados
/// (REVISAO I-4), no Painel (todos os ativos) e na página do ativo
/// ([assetId]). Nada é lançado sozinho: "Lançar" abre o editor de
/// operações já preenchido, para revisar e confirmar.
class PendingEventsCard extends ConsumerWidget {
  const PendingEventsCard({required this.snap, this.assetId, super.key});

  final PortfolioSnapshot snap;
  final String? assetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = ref.watch(corporateActionsProvider).value;
    if (match == null) return const SizedBox.shrink();
    final id = assetId;
    final items = id == null ? match.suggestions : match.of(id);
    final skipped = [
      for (final s in match.skipped)
        if (id == null || s.assetId == id) s,
    ];
    if (items.isEmpty && skipped.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        key: const Key('pending-events'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.event_note_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      items.isEmpty
                          ? 'Eventos não sugeridos'
                          : 'Eventos pendentes: ${items.length} '
                                '${items.length == 1 ? 'evento da B3 não lançado' : 'eventos da B3 não lançados'}',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Desdobramentos, grupamentos e bonificações já baixados da B3 '
                'que não aparecem nas suas operações. Sem o lançamento, a '
                'quantidade e o patrimônio ficam errados a partir da data ex. '
                'Nada é lançado sem a sua confirmação.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              for (final s in items) _SuggestionTile(snap: snap, item: s),
              for (final s in skipped)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.info_outline),
                  title: Text(
                    '${s.event.kind.label} de '
                    '${snap.assets[s.assetId]?.symbol ?? '?'} '
                    '(data ex ${Fmt.date(s.event.exDate)}) não sugerido',
                  ),
                  subtitle: Text(
                    'O saldo inicial de ${Fmt.date(s.initialBalanceDate)} é '
                    'posterior à data-com: a quantidade daquele dia não é '
                    'conhecida. Se o saldo já considera o evento, não há o '
                    'que lançar.',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({required this.snap, required this.item});

  final PortfolioSnapshot snap;
  final CorporateActionSuggestion item;

  String get _symbol => snap.assets[item.assetId]?.symbol ?? '?';

  String get _what {
    final kind = item.event.kind.label;
    if (item.type == OperationType.bonusShares) {
      final pct = (item.event.factor! - Decimal.one) * Decimal.fromInt(100);
      return '$kind de ${Fmt.number(pct, maxDecimals: 4)}% em $_symbol';
    }
    final (from, to) = item.ratio;
    return '$kind ${Fmt.number(from, maxDecimals: 8)}:'
        '${Fmt.number(to, maxDecimals: 8)} de $_symbol';
  }

  String get _detail {
    final account = snap.accountLabel(item.accountId);
    final before = Fmt.number(item.quantityBefore);
    final after = Fmt.number(item.quantityAfter);
    final parts = [
      'Data ex ${Fmt.date(item.date)} · $account: $before → $after',
      if (item.fraction > Decimal.zero)
        'Fração de ${Fmt.number(item.fraction)} vai a leilão na B3: lance a '
            'venda quando o valor for creditado.',
      if (item.type == OperationType.bonusShares)
        'Confira o custo atribuído no aviso da empresa e preencha o valor '
            '(ele entra no preço médio e no IR).',
    ];
    return parts.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: Key('pending-event-${item.assetId}-${item.accountId}-${item.date}'),
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(_what),
      subtitle: Text(_detail),
      isThreeLine: _detail.contains('\n'),
      trailing: FilledButton.tonal(
        key: Key('pending-event-launch-${item.assetId}-${item.accountId}'),
        onPressed: () => showOperationEditor(
          context,
          snap,
          template: item.draft(snap.assets[item.assetId]?.currency ?? 'BRL'),
          title: 'Lançar ${item.event.kind.label.toLowerCase()}',
        ),
        child: const Text('Lançar'),
      ),
    );
  }
}
