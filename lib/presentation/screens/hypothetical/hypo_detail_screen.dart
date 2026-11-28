import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../application/hypothetical/backtest_service.dart';
import '../../../core/time/instant_format.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/hypothetical/backtest_benchmarks.dart';
import '../../../domain/hypothetical/hypo_portfolio.dart';
import '../../../domain/hypothetical/hypo_run.dart';
import '../../../domain/portfolio/entities.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../providers.dart';
import '../../router/app_router.dart';
import '../../widgets/common.dart';
import '../projection/projection_tab.dart';
import 'hypo_list_screen.dart';
import 'hypo_result_view.dart';
import 'hypo_widgets.dart';

/// Página de uma carteira hipotética: composição, backtest, projeção (F10)
/// e execuções.
class HypoDetailScreen extends ConsumerStatefulWidget {
  const HypoDetailScreen({required this.portfolioId, super.key});

  final String portfolioId;

  @override
  ConsumerState<HypoDetailScreen> createState() => _HypoDetailScreenState();
}

class _HypoDetailScreenState extends ConsumerState<HypoDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  BacktestOutcome? _outcome;

  /// Resultado de "Refazer e conferir" de uma execução guardada.
  String? _replayNote;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _show(BacktestOutcome outcome, {String? note}) {
    setState(() {
      _outcome = outcome;
      _replayNote = note;
    });
    _tabs.animateTo(1);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(hypoPortfoliosProvider);
    return AsyncBody(
      value: all,
      builder: (list) {
        HypoPortfolio? p;
        for (final x in list) {
          if (x.id == widget.portfolioId) p = x;
        }
        if (p == null) {
          return const Center(
            child: MessageCard(
              icon: Icons.search_off,
              title: 'Carteira hipotética não encontrada',
              message: 'Ela pode ter sido excluída.',
            ),
          );
        }
        final portfolio = p;
        return PageScaffold(
          title: portfolio.name,
          subtitle: [
            'Carteira hipotética',
            'início ${Fmt.date(portfolio.startDate)}',
            Fmt.money(portfolio.initialCapital, portfolio.baseCurrency),
            portfolio.rebalance.label.toLowerCase(),
            if (portfolio.archived) 'arquivada',
          ].join(' · '),
          actions: [
            OutlinedButton.icon(
              key: const Key('hypo-edit'),
              onPressed: () => context.go(Routes.hypoEdit(portfolio.id!)),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar'),
            ),
            PortfolioMenu(
              portfolio: portfolio,
              service: ref.read(hypoPortfolioServiceProvider),
              onDeleted: () => context.go(Routes.hypos),
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const HypoBanner(text: HypoBanner.portfolioText),
              TabBar(
                controller: _tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: const [
                  Tab(key: Key('tab-composition'), text: 'Composição'),
                  Tab(key: Key('tab-backtest'), text: 'Backtest'),
                  Tab(key: Key('tab-projection'), text: 'Projeção'),
                  Tab(key: Key('tab-runs'), text: 'Execuções'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _CompositionTab(portfolio),
                    _BacktestTab(
                      portfolio,
                      outcome: _outcome,
                      note: _replayNote,
                      onResult: _show,
                    ),
                    ProjectionTab(portfolio),
                    _RunsTab(portfolio, onReplay: _show),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// -- Composição ---------------------------------------------------------------

class _CompositionTab extends ConsumerStatefulWidget {
  const _CompositionTab(this.portfolio);

  final HypoPortfolio portfolio;

  @override
  ConsumerState<_CompositionTab> createState() => _CompositionTabState();
}

class _CompositionTabState extends ConsumerState<_CompositionTab> {
  late final _date = TextEditingController(
    text: Fmt.date(widget.portfolio.startDate),
  );
  Future<CompositionPreview>? _future;
  String? _for;

  /// O que muda a prévia (uma execução nova não muda).
  static String _keyOf(HypoPortfolio p) => [
    p.initialCapital,
    p.baseCurrency,
    p.mode.code,
    jsonEncode(p.assumptions.toJson()),
    for (final h in p.holdings) '${h.assetId}:${h.valueIn(p.mode)}',
  ].join('|');

  void _load() {
    LocalDate date;
    try {
      date = Fmt.parseDate(_date.text);
    } on FormatException {
      return;
    }
    _for = _keyOf(widget.portfolio);
    _future = ref.read(backtestServiceProvider).preview(widget.portfolio, date);
  }

  @override
  Widget build(BuildContext context) {
    if (_future == null || _for != _keyOf(widget.portfolio)) _load();
    final snap = ref.watch(portfolioSnapshotProvider).value;
    final assets = snap?.assets ?? const <String, Asset>{};
    final p = widget.portfolio;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        Row(
          children: [
            SizedBox(
              width: 200,
              child: DateField(
                controller: _date,
                label: 'Na data',
                fieldKey: const Key('comp-date'),
              ),
            ),
            const SizedBox(width: 12),
            OutlinedButton(
              key: const Key('comp-refresh'),
              onPressed: () => setState(_load),
              child: const Text('Calcular'),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Quantidades teóricas pelo último fechamento guardado até a '
                'data, com os arredondamentos e os custos das premissas.',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FutureBuilder<CompositionPreview>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return MessageCard(
                icon: Icons.info_outline,
                title: 'Sem prévia nesta data',
                message: errorMessage(snapshot.error!),
              );
            }
            final preview = snapshot.data;
            if (preview == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return _preview(context, p, preview, assets);
          },
        ),
      ],
    );
  }

  Widget _preview(
    BuildContext context,
    HypoPortfolio p,
    CompositionPreview c,
    Map<String, Asset> assets,
  ) {
    String money(Decimal v) => Fmt.money(v, p.baseCurrency);
    String share(Decimal v) => Fmt.percent(v, signed: false);
    String className(String key) => CompositionPreview.isCash(key)
        ? 'Caixa'
        : CompositionPreview.classOf(key)?.label ?? key;
    String plain(String key) => CompositionPreview.isCash(key) ? 'Caixa' : key;
    Widget distribution(
      String title,
      Map<String, Decimal> values,
      String Function(String) label,
    ) {
      final sorted = values.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return SizedBox(
        width: 300,
        child: SectionCard(
          title: title,
          child: Column(
            children: [
              for (final e in sorted)
                LabelValue(label(e.key), Text(share(e.value))),
            ],
          ),
        ),
      );
    }

    final conc = c.concentration;
    return Column(
      key: const Key('composition-preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionCard(
          title: 'Compra inicial em ${Fmt.date(c.date)}',
          trailing: const HypoTag(),
          child: TableCard(
            child: DataTable(
              columnSpacing: 20,
              columns: const [
                DataColumn(label: Text('Ativo')),
                DataColumn(label: Text('Classe')),
                DataColumn(label: Text('Peso-alvo'), numeric: true),
                DataColumn(label: Text('Preço'), numeric: true),
                DataColumn(label: Text('Quantidade'), numeric: true),
                DataColumn(label: Text('Valor'), numeric: true),
                DataColumn(label: Text('Custo'), numeric: true),
              ],
              rows: [
                for (final row in c.rows)
                  DataRow(
                    cells: [
                      DataCell(Text(assets[row.assetId]?.symbol ?? '?')),
                      DataCell(
                        Text(assets[row.assetId]?.assetClass.label ?? '—'),
                      ),
                      DataCell(Text(share(row.target))),
                      DataCell(
                        Text(
                          row.price == null
                              ? '—'
                              : Fmt.unitPrice(row.price!, p.baseCurrency),
                        ),
                      ),
                      DataCell(Text(Fmt.number(row.quantity))),
                      DataCell(Text(money(row.value))),
                      DataCell(Text(money(row.cost))),
                    ],
                  ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 300,
              child: SectionCard(
                title: 'Totais',
                child: Column(
                  children: [
                    LabelValue('Capital', Text(money(p.initialCapital))),
                    LabelValue(
                      'Caixa (alvo + sobras)',
                      Text(money(c.cash), key: const Key('comp-cash')),
                    ),
                    LabelValue('Custos', Text(money(c.costs))),
                    LabelValue(
                      'Patrimônio depois da compra',
                      Text(money(c.total)),
                      strong: true,
                    ),
                  ],
                ),
              ),
            ),
            distribution('Por classe', c.byClass, className),
            distribution('Por país', c.byCountry, plain),
            distribution('Por moeda', c.byCurrency, plain),
            if (conc != null)
              SizedBox(
                width: 300,
                child: SectionCard(
                  title: 'Concentração',
                  info:
                      'HHI: soma dos pesos ao quadrado (1 = um ativo só). '
                      'Número efetivo: 1 ÷ HHI.',
                  child: Column(
                    children: [
                      LabelValue(
                        'Maior posição',
                        Text(
                          '${assets[conc.largest]?.symbol ?? '?'} '
                          '${share(conc.largestWeight)}',
                        ),
                      ),
                      LabelValue('Cinco maiores', Text(share(conc.top5))),
                      LabelValue('HHI', Text(Fmt.fixed2(conc.hhi))),
                      LabelValue(
                        'Número efetivo',
                        Text(Fmt.number(conc.effective, maxDecimals: 1)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (c.warnings.isNotEmpty)
          SectionCard(
            title: 'Avisos',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final w in c.warnings) Text('• ${w.message}')],
            ),
          ),
      ],
    );
  }
}

// -- Backtest ------------------------------------------------------------------

class _BacktestTab extends ConsumerStatefulWidget {
  const _BacktestTab(
    this.portfolio, {
    required this.outcome,
    required this.note,
    required this.onResult,
  });

  final HypoPortfolio portfolio;
  final BacktestOutcome? outcome;
  final String? note;
  final void Function(BacktestOutcome, {String? note}) onResult;

  @override
  ConsumerState<_BacktestTab> createState() => _BacktestTabState();
}

class _BacktestTabState extends ConsumerState<_BacktestTab> {
  late final _from = TextEditingController(
    text: Fmt.date(widget.portfolio.startDate),
  );
  final _to = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _running = false;
  String? _range;

  @override
  void initState() {
    super.initState();
    final today = LocalDate.fromDateTime(
      ref.read(wallClockProvider).now().toLocal(),
    );
    _to.text = Fmt.date(today);
    ref.read(backtestServiceProvider).dataRange(widget.portfolio).then((r) {
      if (!mounted || r == null) return;
      setState(() {
        _range =
            'Dados guardados de todos os ativos: de ${Fmt.date(r.$1)} a '
            '${Fmt.date(r.$2)}.';
        _to.text = Fmt.date(r.$2);
      });
    });
  }

  Future<void> _run() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _running = true);
    try {
      final outcome = await ref
          .read(backtestServiceProvider)
          .run(widget.portfolio, from: dateOf(_from)!, to: dateOf(_to)!);
      if (mounted) widget.onResult(outcome);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final outcome = widget.outcome;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        Form(
          key: _form,
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 180,
                child: DateField(
                  controller: _from,
                  label: 'De',
                  fieldKey: const Key('bt-from'),
                ),
              ),
              SizedBox(
                width: 180,
                child: DateField(
                  controller: _to,
                  label: 'Até',
                  fieldKey: const Key('bt-to'),
                ),
              ),
              FilledButton.icon(
                key: const Key('bt-run'),
                onPressed: _running ? null : _run,
                icon: _running
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow),
                label: Text(_running ? 'Calculando…' : 'Executar backtest'),
              ),
              if (_range != null)
                Text(_range!, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (widget.note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              key: const Key('bt-replay-note'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(widget.note!),
              ),
            ),
          ),
        if (outcome == null)
          const MessageCard(
            icon: Icons.play_circle_outline,
            title: 'Nenhum backtest nesta sessão',
            message:
                'Escolha o período e clique em "Executar backtest". Cada '
                'execução fica guardada em "Execuções", com os parâmetros e '
                'os dados usados.',
          )
        else
          BacktestResultView(outcome: outcome),
      ],
    );
  }
}

// -- Execuções -----------------------------------------------------------------

class _RunsTab extends ConsumerWidget {
  const _RunsTab(this.portfolio, {required this.onReplay});

  final HypoPortfolio portfolio;
  final void Function(BacktestOutcome, {String? note}) onReplay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runs = ref.watch(hypoRunsProvider(portfolio.id!));
    return AsyncBody(
      value: runs,
      builder: (list) {
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Align(
              alignment: Alignment.topLeft,
              child: MessageCard(
                icon: Icons.history,
                title: 'Nenhuma execução guardada',
                message: 'As execuções do backtest aparecem aqui.',
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            for (final run in list) _RunTile(run, portfolio, onReplay),
          ],
        );
      },
    );
  }
}

class _RunTile extends ConsumerStatefulWidget {
  const _RunTile(this.run, this.portfolio, this.onReplay);

  final HypoRun run;
  final HypoPortfolio portfolio;
  final void Function(BacktestOutcome, {String? note}) onReplay;

  @override
  ConsumerState<_RunTile> createState() => _RunTileState();
}

class _RunTileState extends ConsumerState<_RunTile> {
  bool _busy = false;

  Future<void> _replay() async {
    setState(() => _busy = true);
    try {
      final outcome = await ref
          .read(backtestServiceProvider)
          .replay(widget.run);
      final note = outcome.reproduced == true
          ? 'Execução refeita: o resultado é idêntico ao guardado '
                '(mesmos parâmetros, mesmos dados).'
          : outcome.sameData == true
          ? 'Execução refeita: o resultado mudou com os mesmos dados de '
                'origem. Um fechamento pode ter sido corrigido na fonte.'
          : 'Execução refeita: os dados guardados mudaram desde a execução '
                '(histórico novo ou corrigido), então o resultado é outro.';
      if (mounted) widget.onReplay(outcome, note: note);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final s = run.summary;
    final params = run.params;
    final twr = s.decimal('twr');
    final finalValue = s.decimal('final');
    final at = run.createdAt == null
        ? ''
        : _local(parseInstant(run.createdAt!));
    return Card(
      child: ListTile(
        key: Key('run-${run.id}'),
        leading: const Icon(Icons.history),
        title: Text(
          '${Fmt.date(s.start)} a ${Fmt.date(s.end)} · '
          '${twr == null ? 'TWR indisponível' : 'TWR ${Fmt.percent(twr)}'} · '
          '${finalValue == null ? '' : Fmt.money(finalValue, params.baseCurrency)}',
        ),
        subtitle: Text(
          'Executado em $at · ${params.holdings.map((h) => h.symbol).join(', ')} · '
          'app ${run.appVersion}, motor ${run.engineVersion}'
          '${run.warnings.isEmpty ? '' : ' · ${run.warnings.length} avisos'}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              key: Key('run-replay-${run.id}'),
              onPressed: _busy ? null : _replay,
              child: Text(_busy ? 'Refazendo…' : 'Refazer e conferir'),
            ),
            IconButton(
              tooltip: 'Excluir execução',
              onPressed: () async {
                final ok = await confirm(
                  context,
                  title: 'Excluir execução?',
                  message: 'Os parâmetros e o resumo guardados saem do app.',
                );
                if (ok) {
                  await ref.read(backtestServiceProvider).deleteRun(run.id!);
                }
              },
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }

  static String _local(DateTime utc) {
    final t = utc.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${Fmt.date(LocalDate.fromDateTime(t))} ${two(t.hour)}:${two(t.minute)}';
  }
}
