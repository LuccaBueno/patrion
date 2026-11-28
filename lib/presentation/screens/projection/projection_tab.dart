import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/hypothetical/hypo_portfolio.dart';
import '../../../domain/portfolio/codes.dart';
import '../../../domain/projection/projection.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../hypothetical/hypo_widgets.dart';
import '../simulators/simulator_widgets.dart';

/// Metodologia fixa da projeção (DECISIONS D-67; `docs/FORMULAS.md` §17).
const projectionMethodology = [
  'Só premissas: nenhum dado de mercado entra na conta. As premissas de '
      'exemplo servem para começar e não são previsão.',
  'Passos mensais, com a taxa ao mês equivalente à taxa ao ano. Os pesos '
      'são os da carteira (por valor ou quantidade, os da compra inicial).',
  'Aportes e saques da carteira, a partir de hoje, no fim de cada mês, '
      'trimestre ou ano; os reajustados pelo IPCA usam a inflação do cenário.',
  'Ativos em outra moeda somam a variação cambial do cenário. O caixa rende '
      'a taxa do caixa.',
  'Custos: taxa de administração ao ano sobre o investido e custo por '
      'operação nas compras, nos saques e no rebalanceamento.',
  'IR estimado só no resgate total, no fim, sobre o ganho acima do custo de '
      'aquisição; o IR das vendas do rebalanceamento e dos proventos não é '
      'calculado.',
];

/// Horizontes rápidos, em anos (SPEC §13.7).
const _horizons = [1, 3, 5, 10, 20, 30];

class _ScenarioEdit {
  _ScenarioEdit(ProjectionScenario s, List<ProjectionSleeve> sleeves)
    : id = s.id,
      kind = s.kind,
      name = TextEditingController(text: s.name) {
    final a = s.assumptions;
    void put(String key, Decimal? v) => fields[key] = TextEditingController(
      text: v == null ? '' : fieldText(v),
    );
    put('inflation', a.inflationPct);
    put('cash', a.cashReturnPct);
    put('fx', a.fxChangePct);
    put('fee', a.adminFeePct);
    put('cost', a.tradeCostPct);
    put('tax', a.taxPct);
    put('yield', a.incomeYieldPct);
    for (final c in projectionClasses) {
      put('class:${c.code}', a.classReturnPct[c]);
    }
    for (final sl in sleeves) {
      put('asset:${sl.assetId}', a.assetReturnPct[sl.assetId]);
    }
  }

  final String? id;
  final ScenarioKind kind;
  final TextEditingController name;
  final fields = <String, TextEditingController>{};

  Iterable<TextEditingController> get controllers => [name, ...fields.values];

  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
  }

  /// O cenário com as premissas dos campos, ou o motivo de não fechar.
  (ProjectionScenario?, String?) build(
    String? portfolioId,
    List<ProjectionSleeve> sleeves,
  ) {
    final label = name.text.trim().isEmpty ? kind.label : name.text.trim();
    Decimal? read(String key) => readDecimal(fields[key]!);
    final classes = <AssetClass, Decimal>{};
    for (final c in {for (final s in sleeves) s.assetClass}) {
      final v = read('class:${c.code}');
      if (v == null) {
        return (null, 'Informe o retorno de ${c.label} em $label.');
      }
      classes[c] = v;
    }
    final assets = <String, Decimal>{
      for (final s in sleeves) s.assetId: ?read('asset:${s.assetId}'),
    };
    final inflation = read('inflation');
    if (inflation == null) return (null, 'Informe a inflação em $label.');
    return (
      ProjectionScenario(
        id: id,
        portfolioId: portfolioId,
        name: label,
        kind: kind,
        assumptions: ProjectionAssumptions(
          classReturnPct: classes,
          assetReturnPct: assets,
          inflationPct: inflation,
          cashReturnPct: read('cash') ?? Decimal.zero,
          fxChangePct: read('fx'),
          adminFeePct: read('fee'),
          tradeCostPct: read('cost'),
          taxPct: read('tax'),
          incomeYieldPct: read('yield'),
        ),
      ),
      null,
    );
  }
}

/// Aba "Projeção" de uma carteira hipotética (SPEC §13.7; F10).
class ProjectionTab extends ConsumerStatefulWidget {
  const ProjectionTab(this.portfolio, {super.key});

  final HypoPortfolio portfolio;

  @override
  ConsumerState<ProjectionTab> createState() => _ProjectionTabState();
}

class _ProjectionTabState extends ConsumerState<ProjectionTab> {
  late final _capital = TextEditingController(
    text: fieldText(widget.portfolio.initialCapital),
  );
  final _customYears = TextEditingController(text: '15');
  int? _years = 10;
  bool _real = false;
  bool _byAsset = false;
  bool _saving = false;
  bool _dirty = false;

  List<ProjectionSleeve>? _sleeves;
  Decimal _cashWeight = Decimal.zero;
  List<_ScenarioEdit> _edits = [];
  String? _loadError;
  String? _loadedFor;

  HypoPortfolio get p => widget.portfolio;

  /// O que muda os pesos da projeção.
  String get _key => [
    p.mode.code,
    p.initialCapital,
    p.assumptions.cashPct,
    for (final h in p.holdings) '${h.assetId}:${h.valueIn(p.mode)}',
  ].join('|');

  @override
  void dispose() {
    _capital.dispose();
    _customYears.dispose();
    for (final e in _edits) {
      e.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final key = _key;
    _loadedFor = key;
    final service = ref.read(projectionServiceProvider);
    try {
      final s = await service.sleeves(p);
      final scenarios = await service.scenarios(p);
      if (!mounted || _loadedFor != key) return;
      setState(() {
        for (final e in _edits) {
          e.dispose();
        }
        _sleeves = s.sleeves;
        _cashWeight = s.cash;
        _edits = [
          for (final sc in scenarios) _watch(_ScenarioEdit(sc, s.sleeves)),
        ];
        _byAsset = scenarios.any(
          (sc) => sc.assumptions.assetReturnPct.isNotEmpty,
        );
        _loadError = null;
        _dirty = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = errorMessage(e));
    }
  }

  _ScenarioEdit _watch(_ScenarioEdit e) {
    for (final c in e.controllers) {
      c.addListener(_markDirty);
    }
    return e;
  }

  void _markDirty() {
    if (!_dirty && mounted) setState(() => _dirty = true);
  }

  int? get _months => _years != null
      ? _years! * 12
      : PeriodField.monthsOf(_customYears, PeriodUnit.years);

  List<ProjectionScenario>? _scenarios() {
    final list = <ProjectionScenario>[];
    for (final e in _edits) {
      final (s, _) = e.build(p.id, _sleeves!);
      if (s == null) return null;
      list.add(s);
    }
    return list;
  }

  Future<void> _save() async {
    final list = <ProjectionScenario>[];
    for (final e in _edits) {
      final (s, problem) = e.build(p.id, _sleeves!);
      if (s == null) {
        showError(context, DataError(problem!));
        return;
      }
      list.add(s);
    }
    setState(() => _saving = true);
    try {
      await ref.read(projectionServiceProvider).saveScenarios(p.id!, list);
      if (mounted) showInfo(context, 'Premissas da projeção guardadas.');
      await _load();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addCustom() async {
    final name = await askName(
      context,
      title: 'Novo cenário',
      label: 'Nome',
      hint: 'ex.: Juros altos',
    );
    if (name == null || !mounted) return;
    // Começa com as premissas do base (ou do último).
    final from = _edits.firstWhere(
      (e) => e.kind == ScenarioKind.base,
      orElse: () => _edits.last,
    );
    final (base, _) = from.build(p.id, _sleeves!);
    setState(() {
      _edits.add(
        _watch(
          _ScenarioEdit(
            ProjectionScenario(
              portfolioId: p.id,
              name: name,
              kind: ScenarioKind.custom,
              assumptions:
                  base?.assumptions ??
                  ProjectionAssumptions.example(ScenarioKind.custom),
            ),
            _sleeves!,
          ),
        ),
      );
      _dirty = true;
    });
  }

  void _restoreExamples() {
    setState(() {
      final ids = {for (final e in _edits) e.kind: e.id};
      for (final e in _edits) {
        e.dispose();
      }
      _edits = [
        for (final s in ProjectionScenario.defaults(
          portfolioId: p.id,
          tradeCostPct: p.assumptions.costPct,
        ))
          _watch(_ScenarioEdit(s.copyWith(id: (ids[s.kind],)), _sleeves!)),
      ];
      _dirty = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loadedFor != _key) _load();
    if (_loadError != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Align(
          alignment: Alignment.topLeft,
          child: MessageCard(
            icon: Icons.info_outline,
            title: 'Sem projeção para esta carteira',
            message: _loadError!,
          ),
        ),
      );
    }
    if (_sleeves == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final today = LocalDate.fromDateTime(
      ref.read(wallClockProvider).now().toLocal(),
    );
    return ListView(
      key: const Key('projection-tab'),
      padding: const EdgeInsets.symmetric(vertical: 16),
      children: [
        const HypoBanner(text: HypoBanner.projectionText),
        const SizedBox(height: 12),
        _controls(),
        _assumptionsCard(),
        ListenableBuilder(
          listenable: Listenable.merge([
            _capital,
            _customYears,
            for (final e in _edits) ...e.controllers,
          ]),
          builder: (context, _) => _results(today),
        ),
      ],
    );
  }

  Widget _controls() {
    final theme = Theme.of(context);
    final flows = p.cashflows;
    String flowText(CashflowRule c) {
      final what = c.pct != null
          ? '${pct(c.pct!)} do patrimônio'
          : Fmt.money(c.amount!, p.baseCurrency);
      final adj = c.adjustment == CashflowAdjustment.ipca
          ? ', reajustado pela inflação do cenário'
          : '';
      return '${c.kind.label} ${c.frequency.label.toLowerCase()} de $what$adj';
    }

    return SectionCard(
      title: 'Prazo e capital',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<int>(
                key: const Key('proj-horizon'),
                showSelectedIcon: false,
                segments: [
                  for (final y in _horizons)
                    ButtonSegment(
                      value: y,
                      label: Text('$y ${y == 1 ? 'ano' : 'anos'}'),
                    ),
                  const ButtonSegment(value: 0, label: Text('Outro')),
                ],
                selected: {_years ?? 0},
                onSelectionChanged: (s) =>
                    setState(() => _years = s.first == 0 ? null : s.first),
              ),
              if (_years == null)
                SizedBox(
                  width: 120,
                  child: DecimalField(
                    controller: _customYears,
                    label: 'Anos',
                    required: true,
                    maxDecimals: 0,
                    fieldKey: const Key('proj-years'),
                  ),
                ),
              SizedBox(
                width: 200,
                child: DecimalField(
                  controller: _capital,
                  label: 'Capital inicial',
                  suffix: p.baseCurrency,
                  required: true,
                  maxDecimals: 2,
                  fieldKey: const Key('proj-capital'),
                ),
              ),
              SegmentedButton<bool>(
                key: const Key('proj-real'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Nominal')),
                  ButtonSegment(
                    value: true,
                    label: Text('Em dinheiro de hoje'),
                  ),
                ],
                selected: {_real},
                onSelectionChanged: (s) => setState(() => _real = s.first),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            [
              if (flows.isEmpty)
                'Sem aportes nem saques'
              else
                'Aportes e saques da carteira: ${flows.map(flowText).join('; ')}',
              'Rebalanceamento: ${p.rebalance.label.toLowerCase()}',
              'Proventos: ${p.assumptions.dividends.label.toLowerCase()}',
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
          Text(
            'Para mudar a composição, os aportes ou o rebalanceamento, use '
            '"Editar".',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _assumptionsCard() {
    final theme = Theme.of(context);
    final sleeves = _sleeves!;
    final classes = [
      for (final c in projectionClasses)
        if (sleeves.any((s) => s.assetClass == c)) c,
    ];
    final foreign = sleeves.any((s) => s.foreign);
    final unsaved = _edits.every((e) => e.id == null);
    final rows = <(String, String, String?)>[
      ('inflation', 'Inflação (% a.a.)', null),
      if (_cashWeight > Decimal.zero) ('cash', 'Caixa (% a.a.)', null),
      for (final c in classes) ('class:${c.code}', '${c.label} (% a.a.)', null),
      if (_byAsset)
        for (final s in sleeves)
          ('asset:${s.assetId}', '   ${s.symbol} (% a.a.)', 'vazio = classe'),
      if (foreign) ('fx', 'Câmbio (% a.a.)', 'moeda estrangeira contra a base'),
      if (p.assumptions.dividends == DividendPolicy.withdraw)
        ('yield', 'Proventos pagos (% a.a.)', 'parte do retorno retirada'),
      ('fee', 'Taxa de administração (% a.a.)', null),
      ('cost', 'Custo por operação (%)', null),
      ('tax', 'IR estimado no resgate (%)', 'sobre o ganho, no fim'),
    ];
    return SectionCard(
      title: 'Premissas dos cenários',
      info:
          'Retornos totais nominais ao ano (com os proventos), na moeda de '
          'cada ativo. São hipóteses suas, não previsões.',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton.icon(
            key: const Key('proj-add-scenario'),
            onPressed: _edits.length >= 5 ? null : _addCustom,
            icon: const Icon(Icons.add),
            label: const Text('Cenário'),
          ),
          TextButton(
            key: const Key('proj-restore'),
            onPressed: _restoreExamples,
            child: const Text('Restaurar exemplos'),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: const Key('proj-save'),
            onPressed: _saving || !(_dirty || unsaved) ? null : _save,
            child: const Text('Guardar premissas'),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (unsaved)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Premissas iniciais de exemplo, não são previsão: revise-as '
                'e guarde.',
                key: const Key('proj-examples-note'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              columnWidths: {
                0: const FixedColumnWidth(250),
                for (var i = 0; i < _edits.length; i++)
                  i + 1: const FixedColumnWidth(130),
              },
              children: [
                TableRow(
                  children: [
                    const SizedBox.shrink(),
                    for (final (i, e) in _edits.indexed) _header(i, e),
                  ],
                ),
                for (final (key, label, hint) in rows)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: theme.textTheme.bodyMedium),
                            if (hint != null)
                              Text(hint, style: theme.textTheme.bodySmall),
                          ],
                        ),
                      ),
                      for (final (i, e) in _edits.indexed)
                        Padding(
                          padding: const EdgeInsets.all(4),
                          child: TextField(
                            key: Key('proj-$i-$key'),
                            controller: e.fields[key],
                            textAlign: TextAlign.end,
                            decoration: const InputDecoration(isDense: true),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 24,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilterChip(
                key: const Key('proj-by-asset'),
                label: const Text('Retorno por ativo'),
                selected: _byAsset,
                onSelected: (v) => setState(() => _byAsset = v),
              ),
              ReferenceHint(
                label: 'CDI',
                pick: (r) => r.cdi,
                onUse: (v) => _setAll('cash', v),
              ),
              ReferenceHint(
                label: 'IPCA',
                pick: (r) => r.ipca12m,
                onUse: (v) => _setAll('inflation', v),
              ),
            ],
          ),
          Text(
            '"Usar" do CDI preenche o caixa e o do IPCA preenche a inflação, '
            'nos cenários todos.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  void _setAll(String key, Decimal v) {
    for (final e in _edits) {
      e.fields[key]!.text = fieldText(v);
    }
  }

  Widget _header(int i, _ScenarioEdit e) {
    final style = Theme.of(context).textTheme.titleSmall;
    if (e.kind != ScenarioKind.custom) {
      return Padding(
        padding: const EdgeInsets.all(4),
        child: Text(e.kind.label, style: style, textAlign: TextAlign.end),
      );
    }
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: Key('proj-name-$i'),
            controller: e.name,
            style: style,
            decoration: const InputDecoration(isDense: true),
          ),
        ),
        IconButton(
          tooltip: 'Remover cenário',
          visualDensity: VisualDensity.compact,
          onPressed: () => setState(() {
            _edits.removeAt(i).dispose();
            _dirty = true;
          }),
          icon: const Icon(Icons.close, size: 16),
        ),
      ],
    );
  }

  Widget _results(LocalDate today) {
    final months = _months;
    final capital = readDecimal(_capital);
    if (months == null || months > ProjectionParams.maxMonths) {
      return const ResultMessage('Informe o prazo em anos inteiros (até 100).');
    }
    if (capital == null) {
      return const ResultMessage('Informe o capital inicial.');
    }
    final scenarios = _scenarios();
    if (scenarios == null) {
      final problem = [for (final e in _edits) e.build(p.id, _sleeves!).$2]
          .whereType<String>()
          .first;
      return ResultMessage(problem);
    }
    if (scenarios.isEmpty) return const ResultMessage('Inclua um cenário.');
    final List<ProjectionResult> results;
    try {
      results = ref
          .read(projectionServiceProvider)
          .run(
            ProjectionParams(
              start: today,
              months: months,
              capital: capital,
              baseCurrency: p.baseCurrency,
              sleeves: _sleeves!,
              cashWeight: _cashWeight,
              flows: [for (final c in p.cashflows) ProjectionFlow.of(c)],
              rebalance: p.rebalance,
              dividends: p.assumptions.dividends,
            ),
            scenarios,
          );
    } catch (e) {
      return ResultMessage(errorMessage(e));
    }
    return _ProjectionResults(
      results: results,
      currency: p.baseCurrency,
      real: _real,
      months: months,
    );
  }
}

class _ProjectionResults extends StatelessWidget {
  const _ProjectionResults({
    required this.results,
    required this.currency,
    required this.real,
    required this.months,
  });

  final List<ProjectionResult> results;
  final String currency;
  final bool real;
  final int months;

  @override
  Widget build(BuildContext context) {
    String money(Decimal v) => Fmt.money(v, currency);
    final palette = hypoPalette(context);
    final theme = Theme.of(context);
    final end = results.first.last.date;
    final step = months > 120 ? 3 : 1;
    List<(LocalDate, Decimal)> series(
      ProjectionResult r,
      Decimal Function(ProjectionPoint) f,
    ) => [
      for (final pt in r.points)
        if (pt.month % step == 0 || pt == r.last) (pt.date, f(pt)),
    ];
    Color colorOf(int i, ProjectionScenario s) => switch (s.kind) {
      ScenarioKind.pessimistic => theme.colorScheme.error,
      ScenarioKind.base => palette[0],
      ScenarioKind.optimistic => palette[1],
      ScenarioKind.custom => palette[2 + i % 3],
    };
    final limited = [
      for (final r in results)
        if (r.capitalLimited) r.scenario.name,
    ];
    final metrics = <(String, String, Decimal Function(ProjectionResult))>[
      ('Patrimônio final', 'nominal, antes do IR', (r) => r.finalValue),
      (
        'Em dinheiro de hoje',
        'descontada a inflação do cenário',
        (r) => r.finalReal,
      ),
      ('Aplicado', 'capital + aportes − saques', (r) => r.last.invested),
      ('Ganho', 'antes do IR, com os proventos retirados', (r) => r.gain),
      ('Custos', 'administração e operações', (r) => r.costs),
      ('IR estimado', 'no resgate total, no fim', (r) => r.tax),
      ('Líquido após o IR', 'nominal', (r) => r.net),
      ('Líquido em dinheiro de hoje', '', (r) => r.netReal),
      if (results.any((r) => r.incomeWithdrawn > Decimal.zero))
        ('Proventos retirados', 'somados no período', (r) => r.incomeWithdrawn),
    ];
    return Column(
      key: const Key('projection-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResultTitle(
          'Projeção de ${monthsText(months)}, até ${Fmt.monthYear(end)}, '
          '${real ? 'em dinheiro de hoje' : 'em valores nominais'}',
        ),
        SectionCard(
          title: real
              ? 'Patrimônio em dinheiro de hoje'
              : 'Patrimônio nominal e dinheiro aplicado',
          trailing: const HypoTag(),
          child: HypoLineChart(
            key: const Key('proj-chart'),
            valueText: money,
            height: 300,
            lines: [
              for (final (i, r) in results.indexed)
                ChartLine(
                  label: r.scenario.name,
                  color: colorOf(i, r.scenario),
                  width: 2,
                  points: series(r, (pt) => real ? pt.realValue : pt.value),
                ),
              if (!real)
                ChartLine(
                  label: 'Aplicado',
                  color: theme.colorScheme.outline,
                  dash: const [4, 3],
                  points: series(results.first, (pt) => pt.invested),
                ),
            ],
          ),
        ),
        if (limited.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'O dinheiro acaba antes do fim em: ${limited.join(', ')} (os '
              'saques foram limitados ao patrimônio).',
              key: const Key('proj-limited'),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        SectionCard(
          title: 'Resultado por cenário',
          trailing: const HypoTag(),
          child: TableCard(
            child: DataTable(
              columnSpacing: 20,
              columns: [
                const DataColumn(label: Text('')),
                for (final r in results)
                  DataColumn(label: Text(r.scenario.name), numeric: true),
              ],
              rows: [
                for (final (label, note, f) in metrics)
                  DataRow(
                    cells: [
                      DataCell(Tooltip(message: note, child: Text(label))),
                      for (final (i, r) in results.indexed)
                        DataCell(Text(money(f(r)), key: Key('proj-$label-$i'))),
                    ],
                  ),
              ],
            ),
          ),
        ),
        SectionCard(
          title: 'Metodologia',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in projectionMethodology)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $line', style: theme.textTheme.bodySmall),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
