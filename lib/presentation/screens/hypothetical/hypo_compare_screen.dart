import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../application/hypothetical/backtest_service.dart';
import '../../../core/errors/app_error.dart';
import '../../../core/money/decimal_math.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/finance/benchmark.dart';
import '../../../domain/finance/benchmark_comparison.dart';
import '../../../domain/hypothetical/hypo_portfolio.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../router/app_router.dart';
import '../../widgets/common.dart';
import '../performance/benchmarks_tab.dart';
import 'hypo_widgets.dart';

/// Duas ou mais carteiras hipotéticas e índices no mesmo gráfico, no mesmo
/// período (SPEC §13.5). A comparação é pelo TWR, que não depende do capital
/// nem dos fluxos; diferenças de capital, fluxos e moeda são apontadas.
class HypoCompareScreen extends ConsumerStatefulWidget {
  const HypoCompareScreen({super.key});

  @override
  ConsumerState<HypoCompareScreen> createState() => _HypoCompareScreenState();
}

class _Line {
  const _Line(this.portfolio, this.outcome, this.base100);

  final HypoPortfolio portfolio;
  final BacktestOutcome outcome;
  final List<(LocalDate, Decimal)> base100;
}

class _HypoCompareScreenState extends ConsumerState<HypoCompareScreen> {
  final _selected = <String>{};
  final _benchmarks = <BenchmarkIndex>{BenchmarkIndex.cdi};
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _running = false;
  List<_Line>? _lines;
  List<(BenchmarkIndex, List<(LocalDate, Decimal)>?, String?)> _indices =
      const [];
  LocalDate? _start;
  LocalDate? _end;

  @override
  void initState() {
    super.initState();
    final today = LocalDate.fromDateTime(
      ref.read(wallClockProvider).now().toLocal(),
    );
    _from.text = Fmt.date(LocalDate(today.year - 5, 1, 2));
    _to.text = Fmt.date(today);
  }

  Future<void> _compare(List<HypoPortfolio> all) async {
    if (!_form.currentState!.validate()) return;
    final chosen = [
      for (final p in all)
        if (_selected.contains(p.id)) p,
    ];
    if (chosen.length < 2) {
      showError(context, const DataError('Escolha pelo menos duas carteiras.'));
      return;
    }
    setState(() => _running = true);
    final service = ref.read(backtestServiceProvider);
    try {
      final outcomes = [
        for (final p in chosen)
          (
            p,
            await service.run(
              p.copyWith(benchmarks: _benchmarks.toList()),
              from: dateOf(_from)!,
              to: dateOf(_to)!,
              save: false,
            ),
          ),
      ];
      // O mesmo período para todas: do último início ao primeiro fim.
      var start = outcomes.first.$2.result.summary.start;
      var end = outcomes.first.$2.result.summary.end;
      for (final (_, o) in outcomes) {
        final s = o.result.summary;
        if (s.start.isAfter(start)) start = s.start;
        if (s.end.isBefore(end)) end = s.end;
      }
      if (!end.isAfter(start)) {
        throw const DataError('Sem período em comum entre as carteiras.');
      }
      setState(() {
        _start = start;
        _end = end;
        _lines = [
          for (final (p, o) in outcomes)
            _Line(p, o, IndexLevels.normalize(o.result.twrIndex, start, end)),
        ];
        _indices = [
          for (final b in outcomes.first.$2.benchmarks)
            b.unavailable != null
                ? (b.index, null, b.unavailable)
                : (b.index, IndexLevels.normalize(b.base100, start, end), null),
        ];
        _running = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _running = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(hypoPortfoliosProvider);
    return PageScaffold(
      title: 'Comparar carteiras hipotéticas',
      subtitle: 'Mesmo período, mesma metodologia; comparação pelo TWR',
      actions: [
        TextButton(
          onPressed: () => context.go(Routes.hypos),
          child: const Text('Voltar'),
        ),
      ],
      child: AsyncBody(
        value: all,
        builder: (list) {
          final active = [
            for (final p in list)
              if (!p.archived) p,
          ];
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const HypoBanner(),
              const SizedBox(height: 12),
              SectionCard(
                title: 'O que comparar',
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final p in active)
                            FilterChip(
                              key: Key('cmp-${p.id}'),
                              label: Text(p.name),
                              selected: _selected.contains(p.id),
                              onSelected: (v) => setState(
                                () => v
                                    ? _selected.add(p.id!)
                                    : _selected.remove(p.id),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final b in [
                            BenchmarkIndex.cdi,
                            BenchmarkIndex.ibovespa,
                            BenchmarkIndex.ipca,
                            BenchmarkIndex.ifix,
                          ])
                            FilterChip(
                              label: Text(b.label),
                              selected: _benchmarks.contains(b),
                              onSelected: (v) => setState(
                                () => v
                                    ? _benchmarks.add(b)
                                    : _benchmarks.remove(b),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 180,
                            child: DateField(controller: _from, label: 'De'),
                          ),
                          SizedBox(
                            width: 180,
                            child: DateField(controller: _to, label: 'Até'),
                          ),
                          FilledButton.icon(
                            key: const Key('cmp-run'),
                            onPressed: _running ? null : () => _compare(list),
                            icon: const Icon(Icons.compare_arrows),
                            label: Text(_running ? 'Calculando…' : 'Comparar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (_lines != null) ..._result(context),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _result(BuildContext context) {
    final lines = _lines!;
    final palette = hypoPalette(context);
    final scheme = Theme.of(context).colorScheme;
    final start = _start!;
    final end = _end!;
    Decimal? growth(List<(LocalDate, Decimal)> s) => s.length < 2
        ? null
        : DecimalMath.divide(s.last.$2, Decimal.fromInt(100)) - Decimal.one;
    final differences = <String>[
      if ({for (final l in lines) l.portfolio.initialCapital}.length > 1)
        'capital',
      if ({for (final l in lines) l.portfolio.baseCurrency}.length > 1)
        'moeda-base',
      if (lines.any((l) => l.portfolio.cashflows.isNotEmpty))
        'aportes e saques',
      if ({for (final l in lines) l.portfolio.rebalance}.length > 1)
        'rebalanceamento',
    ];
    return [
      SectionCard(
        title:
            'Base 100 em ${Fmt.date(start)}, até ${Fmt.date(end)} (período em '
            'comum)',
        trailing: const HypoTag(),
        child: HypoLineChart(
          key: const Key('cmp-chart'),
          baseLine: 100,
          valueText: (v) => Fmt.percent(
            DecimalMath.divide(v, Decimal.fromInt(100)) - Decimal.one,
          ),
          lines: [
            for (final (i, l) in lines.indexed)
              ChartLine(
                label: l.portfolio.name,
                points: l.base100,
                color: palette[i % palette.length],
                width: 2,
              ),
            for (final (b, s, _) in _indices)
              if (s != null)
                ChartLine(
                  label: b.label,
                  points: s,
                  color: scheme.outline,
                  dash: const [5, 3],
                ),
          ],
        ),
      ),
      SectionCard(
        title: 'Resultados',
        info:
            'TWR e volatilidade no período em comum; os demais números são '
            'de cada execução inteira.',
        child: TableCard(
          child: DataTable(
            key: const Key('cmp-table'),
            columnSpacing: 20,
            columns: const [
              DataColumn(label: Text('Carteira')),
              DataColumn(label: Text('TWR'), numeric: true),
              DataColumn(label: Text('Ao ano'), numeric: true),
              DataColumn(label: Text('TIR'), numeric: true),
              DataColumn(label: Text('Volatilidade'), numeric: true),
              DataColumn(label: Text('Queda máx.'), numeric: true),
              DataColumn(label: Text('Patrimônio final'), numeric: true),
            ],
            rows: [
              for (final l in lines)
                DataRow(
                  cells: [
                    DataCell(Text(l.portfolio.name)),
                    DataCell(_pct(growth(l.base100))),
                    DataCell(_pct(l.outcome.result.summary.annualized)),
                    DataCell(_pct(l.outcome.result.summary.mwr)),
                    DataCell(
                      _pct(l.outcome.result.summary.volatility, signed: false),
                    ),
                    DataCell(_pct(l.outcome.result.summary.drawdown?.depth)),
                    DataCell(
                      Text(
                        Fmt.money(
                          l.outcome.result.summary.finalValue,
                          l.portfolio.baseCurrency,
                        ),
                      ),
                    ),
                  ],
                ),
              for (final (b, s, reason) in _indices)
                DataRow(
                  cells: [
                    DataCell(Text(b.label)),
                    DataCell(
                      s == null
                          ? UnavailableText(tooltip: reason ?? 'Sem dados.')
                          : _pct(growth(s)),
                    ),
                    for (var i = 0; i < 5; i++) const DataCell(Text('—')),
                  ],
                ),
            ],
          ),
        ),
      ),
      if (differences.isNotEmpty)
        Card(
          key: const Key('cmp-differences'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'As carteiras diferem em ${differences.join(', ')}. O TWR não '
              'depende do capital nem dos fluxos; o patrimônio final e a TIR '
              'dependem, então compare-os com cuidado.',
            ),
          ),
        ),
    ];
  }

  Widget _pct(Decimal? v, {bool signed = true}) => v == null
      ? const UnavailableText(tooltip: 'Sem dados suficientes.')
      : Text(Fmt.percent(v, signed: signed));
}
