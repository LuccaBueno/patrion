import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../application/portfolio/portfolio_query.dart';
import '../../../domain/portfolio/entities.dart';
import '../../../domain/portfolio/operation_type.dart';
import '../../format/formatters.dart';
import '../../../domain/portfolio/codes.dart';
import '../../format/labels.dart';
import '../../providers.dart';
import '../../router/app_router.dart';
import '../../widgets/common.dart';
import 'operation_dialogs.dart';

/// Operações da carteira real (SPEC §7): lista com busca, filtros e
/// ordenação; criar, editar e excluir.
class OperationsScreen extends ConsumerWidget {
  const OperationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(portfolioSnapshotProvider);
    return AsyncBody(
      value: snapshot,
      builder: (snap) => PageScaffold(
        title: 'Operações',
        subtitle: 'Toda alteração recalcula as posições a partir dela',
        actions: [
          OutlinedButton.icon(
            key: const Key('b3-import'),
            onPressed: () => context.go(Routes.b3Import),
            icon: const Icon(Icons.upload_file),
            label: const Text('Importar da B3'),
          ),
          OutlinedButton.icon(
            onPressed: snap.accounts.length < 2
                ? null
                : () => showTransferDialog(context, snap),
            icon: const Icon(Icons.swap_horiz),
            label: const Text('Transferência'),
          ),
          FilledButton.icon(
            key: const Key('new-operation'),
            onPressed: snap.accounts.isEmpty
                ? null
                : () => showOperationEditor(context, snap),
            icon: const Icon(Icons.add),
            label: const Text('Nova operação'),
          ),
        ],
        child: OperationsTable(snap: snap),
      ),
    );
  }
}

enum _SortColumn { date, type, asset, account, quantity, amount }

/// Tabela de operações. Com [assetId], mostra só as do ativo.
class OperationsTable extends ConsumerStatefulWidget {
  const OperationsTable({required this.snap, this.assetId, super.key});

  final PortfolioSnapshot snap;
  final String? assetId;

  @override
  ConsumerState<OperationsTable> createState() => _OperationsTableState();
}

class _OperationsTableState extends ConsumerState<OperationsTable> {
  /// Linhas por página (I-7): com milhares de operações, a tabela inteira
  /// era montada e medida a cada tecla.
  static const pageSize = 100;

  String _search = '';
  Timer? _debounce;
  int _page = 0;

  /// Linhas filtradas e ordenadas, refeitas só quando o filtro, a ordem ou
  /// as operações mudam.
  List<Operation>? _cache;
  Object? _cacheKey;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Muda o filtro ou a ordem e volta para a primeira página.
  void _update(VoidCallback change) => setState(() {
    change();
    _page = 0;
  });

  List<Operation> _filtered() {
    final key = (
      widget.snap.operations,
      widget.assetId,
      _search,
      _accountFilter,
      _groupFilter,
      _sort,
      _ascending,
    );
    if (_cache != null && _cacheKey == key) return _cache!;
    _cacheKey = key;
    return _cache = _rows();
  }

  String? _accountFilter;
  OperationGroup? _groupFilter;
  _SortColumn _sort = _SortColumn.date;
  bool _ascending = false;

  List<Operation> _rows() {
    final snap = widget.snap;
    final s = _search.toLowerCase();
    final rows = snap.operations.where((o) {
      if (widget.assetId != null && o.assetId != widget.assetId) return false;
      if (_accountFilter != null && o.accountId != _accountFilter) {
        return false;
      }
      if (_groupFilter != null && o.type.group != _groupFilter) return false;
      if (s.isEmpty) return true;
      final asset = snap.assets[o.assetId];
      return [
        o.type.label,
        asset?.symbol ?? '',
        asset?.name ?? '',
        snap.accountLabel(o.accountId),
        o.notes ?? '',
        o.justification ?? '',
      ].any((t) => t.toLowerCase().contains(s));
    }).toList();

    int compare(Operation a, Operation b) => switch (_sort) {
      _SortColumn.date => Operation.chronological(a, b),
      _SortColumn.type => a.type.label.compareTo(b.type.label),
      _SortColumn.asset => (snap.assets[a.assetId]?.symbol ?? '').compareTo(
        snap.assets[b.assetId]?.symbol ?? '',
      ),
      _SortColumn.account =>
        snap
            .accountLabel(a.accountId)
            .compareTo(snap.accountLabel(b.accountId)),
      _SortColumn.quantity => (a.quantity ?? Decimal.zero).compareTo(
        b.quantity ?? Decimal.zero,
      ),
      _SortColumn.amount => a.amount.compareTo(b.amount),
    };
    rows.sort((a, b) => _ascending ? compare(a, b) : compare(b, a));
    return rows;
  }

  DataColumn _column(
    String label,
    _SortColumn column, {
    bool numeric = false,
  }) => DataColumn(
    label: Text(label),
    numeric: numeric,
    onSort: (_, _) => _update(() {
      if (_sort == column) {
        _ascending = !_ascending;
      } else {
        _sort = column;
        _ascending = column != _SortColumn.date;
      }
    }),
  );

  Future<void> _delete(Operation op) async {
    final ok = await confirm(
      context,
      title: 'Excluir operação?',
      message: op.type.isTransfer
          ? 'As duas pontas da transferência serão excluídas.'
          : '${op.type.label} de ${Fmt.date(op.tradeDate)}. As posições '
                'serão recalculadas.',
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(operationServiceProvider).delete(op.id);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final snap = widget.snap;
    if (snap.operations.isEmpty) {
      return Align(
        alignment: Alignment.topLeft,
        child: MessageCard(
          icon: Icons.receipt_long_outlined,
          title: 'Nenhuma operação registrada',
          message: snap.accounts.isEmpty
              ? 'Use "Adicionar ativo" na Carteira (basta informar a '
                    'corretora) ou cadastre a corretora em Configurações → '
                    'Corretoras e ativos.'
              : 'Registre compras, vendas, aportes, proventos e eventos. '
                    'As posições são calculadas a partir delas.',
        ),
      );
    }
    final all = _filtered();
    final pages = all.isEmpty ? 1 : (all.length + pageSize - 1) ~/ pageSize;
    final page = _page.clamp(0, pages - 1);
    final first = page * pageSize;
    final rows = all.sublist(
      first,
      first + pageSize > all.length ? all.length : first + pageSize,
    );
    final sortIndex = _SortColumn.values.indexOf(_sort);
    final accounts = [for (final a in snap.accounts.values) a.id]
      ..sort((a, b) => snap.accountLabel(a).compareTo(snap.accountLabel(b)));

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 260,
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Buscar',
                  isDense: true,
                ),
                // Atraso de 200 ms (M-21): não filtra a cada tecla.
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 200), () {
                    if (mounted) _update(() => _search = v.trim());
                  });
                },
              ),
            ),
            if (widget.assetId == null)
              SizedBox(
                width: 260,
                child: DropdownButtonFormField<String?>(
                  initialValue: _accountFilter,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Conta',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(child: Text('Todas')),
                    for (final id in accounts)
                      DropdownMenuItem(
                        value: id,
                        child: Text(snap.accountLabel(id)),
                      ),
                  ],
                  onChanged: (v) => _update(() => _accountFilter = v),
                ),
              ),
            SizedBox(
              width: 200,
              child: DropdownButtonFormField<OperationGroup?>(
                initialValue: _groupFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Grupo',
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem(child: Text('Todos')),
                  for (final g in OperationGroup.values)
                    DropdownMenuItem(value: g, child: Text(g.label)),
                ],
                onChanged: (v) => _update(() => _groupFilter = v),
              ),
            ),
            Text(
              '${all.length} de ${widget.assetId == null ? snap.operations.length : snap.operations.where((o) => o.assetId == widget.assetId).length}',
              key: const Key('operations-count'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (pages > 1)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: const Key('operations-prev'),
                    tooltip: 'Página anterior',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: page == 0
                        ? null
                        : () => setState(() => _page = page - 1),
                  ),
                  Text(
                    '${first + 1}–${first + rows.length} '
                    '(página ${page + 1} de $pages)',
                    key: const Key('operations-page'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  IconButton(
                    key: const Key('operations-next'),
                    tooltip: 'Próxima página',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: page >= pages - 1
                        ? null
                        : () => setState(() => _page = page + 1),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        TableCard(
          child: DataTable(
            sortColumnIndex: sortIndex,
            sortAscending: _ascending,
            columns: [
              _column('Data', _SortColumn.date),
              _column('Tipo', _SortColumn.type),
              _column('Ativo', _SortColumn.asset),
              _column('Conta', _SortColumn.account),
              _column('Quantidade', _SortColumn.quantity, numeric: true),
              _column('Valor', _SortColumn.amount, numeric: true),
              const DataColumn(label: Text('Custos e impostos'), numeric: true),
              const DataColumn(label: Text('')),
            ],
            rows: [
              for (final op in rows)
                DataRow(
                  cells: [
                    DataCell(Text(Fmt.date(op.tradeDate))),
                    DataCell(
                      Tooltip(
                        message:
                            op.justification ?? op.notes ?? op.type.group.label,
                        child: Text(op.type.label),
                      ),
                    ),
                    DataCell(Text(snap.assets[op.assetId]?.symbol ?? '—')),
                    DataCell(Text(snap.accountLabel(op.accountId))),
                    DataCell(
                      Text(
                        op.type.usesRatio
                            ? '${Fmt.number(op.ratioFrom!)}:'
                                  '${Fmt.number(op.ratioTo!)}'
                            : op.quantity == null
                            ? '—'
                            : snap.assets[op.assetId]?.assetClass ==
                                  AssetClass.crypto
                            ? Units.quantity(
                                op.quantity!,
                                snap.assets[op.assetId],
                              )
                            : Fmt.number(op.quantity!),
                      ),
                    ),
                    DataCell(
                      Text(
                        op.type.usesRatio
                            ? '—'
                            : Fmt.money(op.amount, op.currency),
                      ),
                    ),
                    DataCell(
                      Text(
                        op.charges == Decimal.zero
                            ? '—'
                            : Fmt.money(op.charges, op.currency),
                      ),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Editar',
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed: () =>
                                showOperationEditor(context, snap, initial: op),
                          ),
                          IconButton(
                            tooltip: 'Excluir',
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () => _delete(op),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
