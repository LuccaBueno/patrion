import 'dart:async';
import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../../../application/imports/b3_import_service.dart';
import '../../../domain/imports/b3_import_plan.dart';
import '../../../domain/portfolio/entities.dart';
import '../../../domain/portfolio/operation_type.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../providers.dart';
import '../../router/app_router.dart';
import '../../widgets/common.dart';

/// Importação dos extratos da Área do Investidor da B3 (SPEC §17.1): lê os
/// arquivos, mostra a prévia e só grava depois da confirmação.
class B3ImportScreen extends ConsumerStatefulWidget {
  const B3ImportScreen({super.key});

  @override
  ConsumerState<B3ImportScreen> createState() => _B3ImportScreenState();
}

class _B3ImportScreenState extends ConsumerState<B3ImportScreen> {
  B3ImportSession? _session;
  B3ImportPlan? _plan;
  B3ImportOptions _options = const B3ImportOptions();
  List<Institution> _institutions = const [];
  bool _loading = false;
  bool _saving = false;
  int _planVersion = 0;
  final _prices = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final c in _prices.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final paths = await ref
        .read(fileDialogsProvider)
        .pickFiles(
          dialogTitle: 'Escolha os extratos da B3 (.xlsx)',
          extensions: const ['xlsx'],
        );
    if (paths.isEmpty || !mounted) return;
    setState(() => _loading = true);
    try {
      final files = [
        for (final path in paths)
          StatementFile(p.basename(path), await File(path).readAsBytes()),
      ];
      final service = ref.read(b3ImportServiceProvider);
      final session = await service.load(files);
      final institutions = await ref
          .read(portfolioRepositoriesProvider)
          .institutions
          .all();
      if (!mounted) return;
      for (final c in _prices.values) {
        c.dispose();
      }
      _prices.clear();
      _session = session;
      _institutions = institutions;
      _options = const B3ImportOptions();
      await _replan();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _replan() async {
    final session = _session;
    if (session == null) return;
    final version = ++_planVersion;
    final plan = await ref
        .read(b3ImportServiceProvider)
        .preview(session, _options);
    if (!mounted || version != _planVersion) return;
    setState(() {
      _plan = plan;
      for (final b in plan.initialBalances) {
        _prices.putIfAbsent(
          b.key,
          () => TextEditingController(
            text: b.price == null ? '' : Fmt.fixed2(b.price!),
          ),
        );
      }
    });
  }

  void _update(B3ImportOptions options) {
    _options = options;
    unawaited(_replan());
  }

  Future<void> _commit() async {
    final session = _session;
    final plan = _plan;
    if (session == null || plan == null) return;
    final ok = await confirm(
      context,
      title: 'Importar da B3',
      message:
          'Gravar ${plan.writeCount} alteração(ões) na carteira? Antes, o '
          'app faz um backup automático do banco.',
      confirmLabel: 'Importar',
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      final result = await ref
          .read(b3ImportServiceProvider)
          .commit(session, _options);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      context.go(Routes.operations);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            [
              '${result.operations} lançamento(s) importado(s)',
              if (result.initialBalances > 0)
                '${result.initialBalances} saldo(s) inicial(is)',
              if (result.replaced > 0)
                '${result.replaced} saldo(s) antigo(s) substituído(s)',
              if (result.newAssetIds.isNotEmpty)
                '${result.newAssetIds.length} ativo(s) novo(s)',
            ].join(' · '),
          ),
        ),
      );
      // Cotações e histórico dos ativos novos, em segundo plano (M-08).
      final refresh = ref.read(marketRefreshProvider.notifier);
      final backfill = ref.read(historyBackfillProvider.notifier);
      unawaited(() async {
        await refresh.refreshPortfolio();
        await backfill.start();
      }());
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    return PageScaffold(
      title: 'Importar da B3',
      subtitle:
          'Extratos da Área do Investidor: Negociação, Movimentação e Posição',
      actions: [
        OutlinedButton.icon(
          onPressed: () => context.go(Routes.operations),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Voltar'),
        ),
        OutlinedButton.icon(
          key: const Key('b3-pick'),
          onPressed: _loading || _saving ? null : _pick,
          icon: const Icon(Icons.upload_file),
          label: Text(plan == null ? 'Escolher arquivos' : 'Escolher outros'),
        ),
        if (plan != null)
          Tooltip(
            message: plan.missingPrices
                ? 'Informe o preço médio dos saldos iniciais marcados'
                : plan.writeCount == 0
                ? 'Nada novo para importar'
                : '',
            child: FilledButton.icon(
              key: const Key('b3-commit'),
              onPressed: plan.canCommit && !_saving ? _commit : null,
              icon: const Icon(Icons.check),
              label: Text('Importar (${plan.writeCount})'),
            ),
          ),
      ],
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : plan == null
          ? const _Intro()
          : _Preview(
              plan: plan,
              session: _session!,
              institutions: _institutions,
              options: _options,
              prices: _prices,
              onChanged: _update,
            ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) => const Align(
    alignment: Alignment.topLeft,
    child: MessageCard(
      icon: Icons.upload_file,
      title: 'Escolha os extratos baixados da B3',
      message:
          'Na Área do Investidor (investidor.b3.com.br), em Extratos, baixe '
          'em Excel a Negociação e a Movimentação do período que quiser e, '
          'em Posição, a posição de hoje. Escolha os arquivos juntos: o app '
          'mostra uma prévia e só grava depois da sua confirmação.\n\n'
          'Os arquivos são lidos só neste computador. Para os ativos que '
          'ainda não estão cadastrados, o app consulta apenas o código nas '
          'fontes de cotação.',
    ),
  );
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.plan,
    required this.session,
    required this.institutions,
    required this.options,
    required this.prices,
    required this.onChanged,
  });

  final B3ImportPlan plan;
  final B3ImportSession session;
  final List<Institution> institutions;
  final B3ImportOptions options;
  final Map<String, TextEditingController> prices;
  final void Function(B3ImportOptions) onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errors = session.rowErrors;
    final hasBuys = plan.ready.any((e) => e.type == OperationType.buy);
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in session.statements)
              Chip(
                avatar: const Icon(Icons.description_outlined, size: 18),
                label: Text('${s.kind.label}: ${s.file}'),
              ),
            for (final f in session.unrecognized)
              Chip(
                avatar: Icon(
                  Icons.error_outline,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
                label: Text('Não reconhecido: $f'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _Notice(
          icon: Icons.info_outline,
          lines: [
            if (hasBuys || plan.acceptedBalances.isNotEmpty)
              'As compras vêm sem custos: o extrato da B3 não traz '
                  'corretagem nem emolumentos, então o preço médio pode ficar '
                  'um pouco abaixo do da corretora. Se quiser, edite as '
                  'operações depois para incluir os custos.',
            ...plan.warnings,
            if (errors.isNotEmpty)
              '${errors.length} linha(s) não puderam ser lidas: '
                  '${errors.take(3).map((e) => '${e.source} (${e.reason})').join('; ')}'
                  '${errors.length > 3 ? '…' : ''}',
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '${plan.ready.length} novo(s) · ${plan.duplicates.length} já '
          'registrado(s) · ${plan.skipped.length} não importado(s)',
          key: const Key('b3-summary'),
          style: theme.textTheme.titleMedium,
        ),
        if (plan.institutions.isNotEmpty) ...[
          const _Section('Custodiantes'),
          for (final i in plan.institutions)
            _InstitutionRow(
              choice: i,
              institutions: institutions,
              onChanged: (id) => onChanged(
                options.copyWith(
                  institutions: {...options.institutions, i.key: id},
                ),
              ),
            ),
        ],
        if (plan.newAssets.isNotEmpty) ...[
          const _Section('Ativos que serão cadastrados'),
          for (final a in plan.newAssets)
            ListTile(
              dense: true,
              leading: const Icon(Icons.add_circle_outline),
              title: Text('${a.symbol} · ${a.name}'),
              subtitle: Text(
                a.estimated
                    ? '${a.assetClass.label} (estimada pelo código; confira '
                          'em Configurações > Corretoras e ativos)'
                    : a.assetClass.label,
              ),
            ),
        ],
        if (plan.replacements.isNotEmpty) ...[
          const _Section('Saldos iniciais já registrados'),
          Text(
            'Posições lançadas como "saldo inicial" que o histórico importado '
            'passa a explicar. Substituir exclui o saldo antigo; manter soma '
            'o histórico a ele (a quantidade dobra).',
            style: theme.textTheme.bodySmall,
          ),
          for (final r in plan.replacements)
            CheckboxListTile(
              key: Key('b3-replace-${r.operationId}'),
              dense: true,
              value: r.selected,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                'Substituir o saldo inicial de ${r.symbol} '
                '(${plan.institutionName(r.institutionKey)}): '
                '${Fmt.number(r.quantity)} em ${Fmt.date(r.date)}',
              ),
              subtitle: Text(
                r.matches
                    ? 'A quantidade depois da importação bate com a de hoje.'
                    : 'A quantidade depois da importação não bate com a de '
                          'hoje: confira antes de substituir.',
              ),
              onChanged: (v) => onChanged(
                options.copyWith(
                  replaceInitial: {
                    ...options.replaceInitial,
                    r.operationId: v ?? false,
                  },
                ),
              ),
            ),
        ],
        if (plan.initialBalances.isNotEmpty) ...[
          const _Section('Saldos iniciais propostos'),
          Text(
            'A Posição tem mais cotas do que os lançamentos importados '
            'explicam (compras anteriores ao período do extrato). O saldo '
            'entra na data do primeiro lançamento importado do ativo. '
            'Informe o preço médio dessas cotas.',
            style: theme.textTheme.bodySmall,
          ),
          for (final b in plan.initialBalances)
            _BalanceRow(
              balance: b,
              institution: plan.institutionName(b.institutionKey),
              controller: prices[b.key]!,
              onEnabled: (v) {
                final skip = {...options.skipInitial};
                v ? skip.remove(b.key) : skip.add(b.key);
                onChanged(options.copyWith(skipInitial: skip));
              },
              onPrice: (price) {
                final map = {...options.initialPrices};
                if (price == null) {
                  map.remove(b.key);
                } else {
                  map[b.key] = price;
                }
                onChanged(options.copyWith(initialPrices: map));
              },
            ),
        ],
        if (plan.checks.isNotEmpty) ...[
          const _Section('Conferência com a Posição'),
          _Table(
            columns: const [
              ('Ativo', 120),
              ('Custodiante', 260),
              ('Posição', 110),
              ('Depois da importação', 170),
              ('', 60),
            ],
            rows: [
              for (final c in plan.checks)
                [
                  Text(c.symbol),
                  Text(plan.institutionName(c.institutionKey)),
                  Text(Fmt.number(c.expected)),
                  Text(Fmt.number(c.computed)),
                  Icon(
                    c.ok ? Icons.check_circle_outline : Icons.error_outline,
                    size: 18,
                    color: c.ok
                        ? theme.colorScheme.primary
                        : theme.colorScheme.error,
                    semanticLabel: c.ok ? 'confere' : 'não confere',
                  ),
                ],
            ],
          ),
        ],
        const _Section('Lançamentos'),
        if (plan.entries.isEmpty)
          const Text('Nenhum lançamento importável nos arquivos.')
        else
          _Table(
            columns: const [
              ('Data', 100),
              ('Tipo', 210),
              ('Ativo', 90),
              ('Custodiante', 220),
              ('Quantidade', 110),
              ('Preço', 110),
              ('Valor', 130),
              ('Situação', 130),
            ],
            rows: [
              for (final e in plan.entries)
                [
                  Text(Fmt.date(e.date)),
                  Text(_typeLabel(e)),
                  Text(e.symbol),
                  Text(
                    e.isTransfer
                        ? '${plan.institutionName(e.institutionKey)} → '
                              '${plan.institutionName(e.toInstitutionKey!)}'
                        : plan.institutionName(e.institutionKey),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(e.quantity == null ? '' : Fmt.number(e.quantity!)),
                  Text(
                    e.unitPrice == null
                        ? ''
                        : Fmt.unitPrice(e.unitPrice!, 'BRL'),
                  ),
                  Text(
                    e.amount == Decimal.zero ? '' : Fmt.money(e.amount, 'BRL'),
                  ),
                  Text(
                    e.status == B3EntryStatus.ready ? 'Novo' : 'Já registrado',
                    style: e.status == B3EntryStatus.ready
                        ? null
                        : TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
            ],
          ),
        if (plan.skipped.isNotEmpty) ...[
          const _Section('Não importados'),
          _Table(
            columns: const [
              ('Data', 100),
              ('Lançamento', 230),
              ('Ativo', 140),
              ('Motivo', 420),
              ('Origem', 220),
            ],
            rowHeight: 52,
            rows: [
              for (final s in plan.skipped)
                [
                  Text(s.date == null ? '' : Fmt.date(s.date!)),
                  Text(s.description, maxLines: 2),
                  Text(s.symbol ?? '', overflow: TextOverflow.ellipsis),
                  Tooltip(
                    message: s.reason,
                    child: Text(
                      s.reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    s.source?.toString() ?? '',
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
            ],
          ),
        ],
      ],
    );
  }

  static String _typeLabel(B3PlannedEntry e) {
    if (e.isTransfer) return 'Transferência de custódia';
    final label = e.type.label;
    if ((e.type == OperationType.split ||
            e.type == OperationType.reverseSplit) &&
        e.ratioFrom != null &&
        e.ratioTo != null) {
      return '$label (${Fmt.number(e.ratioFrom!)} → ${Fmt.number(e.ratioTo!)})';
    }
    return label;
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.lines});

  final IconData icon;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    if (lines.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final l in lines)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(l),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InstitutionRow extends StatelessWidget {
  const _InstitutionRow({
    required this.choice,
    required this.institutions,
    required this.onChanged,
  });

  final B3InstitutionChoice choice;
  final List<Institution> institutions;
  final void Function(String?) onChanged;

  static const _create = '';

  @override
  Widget build(BuildContext context) {
    final sorted = [...institutions]..sort((a, b) => a.name.compareTo(b.name));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 360,
            child: Text(choice.fileName, overflow: TextOverflow.ellipsis),
          ),
          const Icon(Icons.arrow_forward, size: 18),
          const SizedBox(width: 12),
          SizedBox(
            width: 360,
            child: DropdownButtonFormField<String>(
              key: Key('b3-inst-${choice.key}'),
              initialValue: choice.chosenId ?? _create,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true),
              items: [
                DropdownMenuItem(
                  value: _create,
                  child: Text('Criar "${choice.fileName}"'),
                ),
                for (final i in sorted)
                  DropdownMenuItem(value: i.id, child: Text(i.name)),
              ],
              onChanged: (v) => onChanged(v == null || v == _create ? null : v),
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceRow extends StatelessWidget {
  const _BalanceRow({
    required this.balance,
    required this.institution,
    required this.controller,
    required this.onEnabled,
    required this.onPrice,
  });

  final B3InitialBalance balance;
  final String institution;
  final TextEditingController controller;
  final void Function(bool) onEnabled;
  final void Function(Decimal?) onPrice;

  @override
  Widget build(BuildContext context) {
    final b = balance;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Checkbox(
            key: Key('b3-balance-${b.key}'),
            value: b.enabled,
            onChanged: (v) => onEnabled(v ?? false),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${b.symbol} · $institution: ${Fmt.number(b.quantity)} '
                  '${b.quantity == Decimal.one ? 'cota' : 'cotas'} em '
                  '${Fmt.date(b.date)}',
                ),
                if (b.priceFromReplaced)
                  Text(
                    'Preço médio do saldo inicial substituído; confira.',
                    style: theme.textTheme.bodySmall,
                  ),
                if (b.missingPrice)
                  Text(
                    'Informe o preço médio ou desmarque.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 180,
            child: TextField(
              key: Key('b3-price-${b.key}'),
              controller: controller,
              enabled: b.enabled,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Preço médio',
                prefixText: 'R\$ ',
              ),
              onChanged: (text) {
                final v = Fmt.parseDecimal(text);
                onPrice(v != null && v > Decimal.zero ? v : null);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Tabela com rolagem própria, que só desenha as linhas visíveis (um
/// extrato pode ter milhares de lançamentos).
class _Table extends StatelessWidget {
  const _Table({
    required this.columns,
    required this.rows,
    this.rowHeight = 36,
  });

  final List<(String, double)> columns;
  final List<List<Widget>> rows;
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = columns.fold<double>(32, (s, c) => s + c.$2);
    Widget line(List<Widget> cells, {TextStyle? style}) => SizedBox(
      height: rowHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (var i = 0; i < columns.length; i++)
              SizedBox(
                width: columns[i].$2,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: style == null
                        ? cells[i]
                        : DefaultTextStyle.merge(style: style, child: cells[i]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final height = (rows.length * rowHeight).clamp(rowHeight, 420.0);
    return TableCard(
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line([
              for (final c in columns) Text(c.$1),
            ], style: theme.textTheme.labelLarge),
            const Divider(height: 1),
            SizedBox(
              height: height,
              child: ListView.builder(
                itemCount: rows.length,
                itemExtent: rowHeight,
                itemBuilder: (context, i) => line(rows[i]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
