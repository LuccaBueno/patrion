import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_error.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/finance/benchmark_comparison.dart';
import '../../../domain/hypothetical/hypo_portfolio.dart';
import '../../../domain/portfolio/codes.dart';
import '../../../domain/portfolio/entities.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../router/app_router.dart';
import '../../widgets/common.dart';
import '../performance/benchmarks_tab.dart';
import 'hypo_catalog_dialog.dart';
import 'hypo_widgets.dart';

/// Criar ou editar uma carteira hipotética (SPEC §13.1 e §13.2).
class HypoEditorScreen extends ConsumerStatefulWidget {
  const HypoEditorScreen({this.portfolioId, super.key});

  /// Nulo para uma carteira nova.
  final String? portfolioId;

  @override
  ConsumerState<HypoEditorScreen> createState() => _HypoEditorScreenState();
}

class _HoldingRow {
  _HoldingRow({this.id, this.assetId, String value = ''})
    : value = TextEditingController(text: value);

  final String? id;
  String? assetId;
  final TextEditingController value;
}

class _FlowRow {
  _FlowRow({
    this.id,
    this.kind = CashflowKind.contribution,
    this.frequency = CashflowFrequency.monthly,
    this.usePct = false,
    this.ipca = false,
    String amount = '',
    String start = '',
    String end = '',
  }) : amount = TextEditingController(text: amount),
       start = TextEditingController(text: start),
       end = TextEditingController(text: end);

  final String? id;
  CashflowKind kind;
  CashflowFrequency frequency;
  bool usePct;
  bool ipca;
  final TextEditingController amount;
  final TextEditingController start;
  final TextEditingController end;
}

class _HypoEditorScreenState extends ConsumerState<HypoEditorScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _objective = TextEditingController();
  final _description = TextEditingController();
  final _start = TextEditingController();
  final _capital = TextEditingController();
  final _cashPct = TextEditingController(text: '0');
  final _costPct = TextEditingController(text: '0');
  final _fixedCost = TextEditingController(text: '0');
  final _jcpTax = TextEditingController(text: '15');
  final _band = TextEditingController(text: '5');
  final _methodology = TextEditingController();
  String _currency = 'BRL';
  CompositionMode _mode = CompositionMode.weight;
  bool _fractions = false;
  DividendPolicy _dividends = DividendPolicy.reinvest;
  RebalanceKind _rebalance = RebalanceKind.none;
  RebalancePeriod _period = RebalancePeriod.annual;
  final Set<BenchmarkIndex> _benchmarks = {
    BenchmarkIndex.cdi,
    BenchmarkIndex.ibovespa,
  };
  final _rows = <_HoldingRow>[_HoldingRow()];
  final _flows = <_FlowRow>[];
  HypoPortfolio? _loaded;
  bool _loading = false;
  bool _saving = false;

  bool get _editing => widget.portfolioId != null;

  @override
  void initState() {
    super.initState();
    final today = LocalDate.fromDateTime(
      ref.read(wallClockProvider).now().toLocal(),
    );
    _start.text = Fmt.date(LocalDate(today.year - 5, 1, 2));
    _capital.text = '10.000,00';
    if (_editing) {
      _loading = true;
      ref.read(hypoPortfolioServiceProvider).load(widget.portfolioId!).then((
        p,
      ) {
        if (!mounted || p == null) return;
        setState(() {
          _fill(p);
          _loading = false;
        });
      });
    }
  }

  /// Texto para um campo: sem separador de milhar ("10.000" seria lido
  /// como 10), vírgula decimal.
  static String _num(Decimal v) => v.toString().replaceAll('.', ',');

  void _fill(HypoPortfolio p) {
    _loaded = p;
    _name.text = p.name;
    _objective.text = p.objective ?? '';
    _description.text = p.description ?? '';
    _start.text = Fmt.date(p.startDate);
    _capital.text = _num(p.initialCapital);
    _currency = p.baseCurrency;
    _mode = p.mode;
    final a = p.assumptions;
    _cashPct.text = _num(a.cashPct);
    _costPct.text = _num(a.costPct);
    _fixedCost.text = _num(a.fixedCost);
    _jcpTax.text = _num(a.jcpTaxPct);
    _fractions = a.allowFractions;
    _dividends = a.dividends;
    _rebalance = p.rebalance.kind;
    _period = p.rebalance.period ?? RebalancePeriod.annual;
    if (p.rebalance.bandPct != null) {
      _band.text = _num(p.rebalance.bandPct!);
    }
    _benchmarks
      ..clear()
      ..addAll(p.benchmarks);
    _methodology.text = p.methodology ?? '';
    _rows
      ..clear()
      ..addAll([
        for (final h in p.holdings)
          _HoldingRow(
            id: h.id,
            assetId: h.assetId,
            value: _num(h.valueIn(p.mode) ?? Decimal.zero),
          ),
      ]);
    _flows
      ..clear()
      ..addAll([
        for (final c in p.cashflows)
          _FlowRow(
            id: c.id,
            kind: c.kind,
            frequency: c.frequency,
            usePct: c.pct != null,
            ipca: c.adjustment == CashflowAdjustment.ipca,
            amount: _num((c.pct ?? c.amount)!),
            start: Fmt.date(c.startDate),
            end: c.endDate == null ? '' : Fmt.date(c.endDate!),
          ),
      ]);
  }

  Decimal _dec(TextEditingController c) => decimalOf(c) ?? Decimal.zero;

  /// Soma dos percentuais (com o caixa); nula se algum campo é inválido.
  Decimal? _sum() {
    try {
      var sum = _dec(_cashPct);
      for (final r in _rows) {
        sum += _dec(r.value);
      }
      return sum;
    } on FormatException {
      return null;
    }
  }

  HypoPortfolio _build() => HypoPortfolio(
    id: widget.portfolioId,
    name: _name.text.trim(),
    objective: textOrNull(_objective),
    description: textOrNull(_description),
    startDate: dateOf(_start)!,
    baseCurrency: _currency,
    initialCapital: _dec(_capital),
    mode: _mode,
    benchmarks: [
      for (final b in BenchmarkIndex.values)
        if (_benchmarks.contains(b)) b,
    ],
    rebalance: switch (_rebalance) {
      RebalanceKind.none => const RebalanceRule.none(),
      RebalanceKind.periodic => RebalanceRule.periodic(_period),
      RebalanceKind.band => RebalanceRule.band(_dec(_band)),
    },
    assumptions: HypoAssumptions(
      costPct: _dec(_costPct),
      fixedCost: _dec(_fixedCost),
      allowFractions: _fractions,
      dividends: _dividends,
      jcpTaxPct: _dec(_jcpTax),
      cashPct: _mode == CompositionMode.weight ? _dec(_cashPct) : Decimal.zero,
    ),
    methodology: textOrNull(_methodology),
    archivedAt: _loaded?.archivedAt,
    duplicatedFromId: _loaded?.duplicatedFromId,
    holdings: [
      for (final r in _rows)
        if (r.assetId != null)
          HypoHolding(
            id: r.id,
            assetId: r.assetId!,
            weightPct: _mode == CompositionMode.weight ? _dec(r.value) : null,
            amount: _mode == CompositionMode.amount ? _dec(r.value) : null,
            quantity: _mode == CompositionMode.quantity ? _dec(r.value) : null,
          ),
    ],
    cashflows: [
      for (final f in _flows)
        CashflowRule(
          id: f.id,
          kind: f.kind,
          frequency: f.frequency,
          amount: f.usePct ? null : _dec(f.amount),
          pct: f.usePct ? _dec(f.amount) : null,
          adjustment: !f.usePct && f.ipca
              ? CashflowAdjustment.ipca
              : CashflowAdjustment.none,
          startDate: dateOf(f.start)!,
          endDate: dateOf(f.end),
        ),
    ],
  );

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_rows.any((r) => r.assetId == null)) {
      showError(
        context,
        const DataError('Escolha o ativo de cada linha ou remova a linha.'),
      );
      return;
    }
    setState(() => _saving = true);
    final service = ref.read(hypoPortfolioServiceProvider);
    try {
      final p = _build();
      final String id;
      if (_editing) {
        await service.update(p);
        id = p.id!;
      } else {
        id = await service.create(p);
      }
      if (mounted) context.go(Routes.hypo(id));
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showError(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final snap = ref.watch(portfolioSnapshotProvider).value;
    final catalog = [
      for (final a in snap?.assets.values ?? const <Asset>[])
        if (a.priceSource == PriceSource.market &&
            !a.assetClass.valuedByBalance &&
            a.assetClass != AssetClass.treasury)
          a,
    ]..sort((a, b) => a.symbol.compareTo(b.symbol));
    return PageScaffold(
      title: _editing
          ? 'Editar carteira hipotética'
          : 'Nova carteira hipotética',
      subtitle: 'Simulação: nada aqui altera a carteira real',
      actions: [
        TextButton(
          onPressed: _saving
              ? null
              : () => context.go(
                  _editing ? Routes.hypo(widget.portfolioId!) : Routes.hypos,
                ),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('hypo-save'),
          onPressed: _saving || _loading ? null : _save,
          child: const Text('Salvar'),
        ),
      ],
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  const HypoBanner(),
                  const SizedBox(height: 12),
                  _general(),
                  _composition(catalog),
                  _assumptions(),
                  _rebalancing(),
                  _cashflows(),
                  _benchmarksCard(),
                  _methodologyCard(),
                ],
              ),
            ),
    );
  }

  Widget _grid(List<Widget> children, {double width = 260}) => Wrap(
    spacing: 16,
    runSpacing: 12,
    children: [for (final c in children) SizedBox(width: width, child: c)],
  );

  Widget _general() => SectionCard(
    title: 'Dados',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _grid([
          TextFormField(
            key: const Key('hypo-name'),
            controller: _name,
            decoration: const InputDecoration(labelText: 'Nome *'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Obrigatório' : null,
          ),
          TextFormField(
            controller: _objective,
            decoration: const InputDecoration(labelText: 'Objetivo'),
          ),
          DateField(
            controller: _start,
            label: 'Data inicial',
            fieldKey: const Key('hypo-start'),
          ),
          DecimalField(
            controller: _capital,
            label: 'Capital',
            required: true,
            maxDecimals: 2,
            fieldKey: const Key('hypo-capital'),
          ),
          Choice<String>(
            label: 'Moeda-base',
            value: _currency,
            items: HypoPortfolio.currencies,
            labelOf: (c) => c == 'BRL' ? 'Real (BRL)' : 'Dólar (USD)',
            onChanged: (v) => setState(() => _currency = v ?? 'BRL'),
          ),
        ]),
        const SizedBox(height: 12),
        TextFormField(
          controller: _description,
          decoration: const InputDecoration(labelText: 'Descrição'),
          maxLines: 2,
        ),
      ],
    ),
  );

  Widget _composition(List<Asset> catalog) {
    final theme = Theme.of(context);
    final valueLabel = switch (_mode) {
      CompositionMode.weight => 'Percentual',
      CompositionMode.amount => 'Valor',
      CompositionMode.quantity => 'Quantidade',
    };
    return SectionCard(
      title: 'Composição',
      info:
          'Por percentual: os ativos e o caixa somam 100%. Por valor ou '
          'quantidade: o que sobra do capital fica em caixa, e os pesos da '
          'compra inicial viram os pesos-alvo do rebalanceamento e dos '
          'aportes.',
      trailing: TextButton.icon(
        key: const Key('hypo-add-catalog'),
        onPressed: () async {
          final id = await showDialog<String>(
            context: context,
            builder: (_) => const AddToCatalogDialog(),
          );
          if (id != null && mounted) {
            setState(() {
              final empty = _rows.where((r) => r.assetId == null);
              if (empty.isNotEmpty) {
                empty.first.assetId = id;
              } else {
                _rows.add(_HoldingRow(assetId: id));
              }
            });
          }
        },
        icon: const Icon(Icons.library_add_outlined),
        label: const Text('Ativo fora da lista'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<CompositionMode>(
            key: const Key('hypo-mode'),
            segments: [
              for (final m in CompositionMode.values)
                ButtonSegment(value: m, label: Text(m.label)),
            ],
            selected: {_mode},
            onSelectionChanged: (s) => setState(() => _mode = s.first),
          ),
          const SizedBox(height: 12),
          for (final (i, r) in _rows.indexed)
            Padding(
              key: ObjectKey(r),
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: DropdownMenu<String>(
                      key: Key('hypo-asset-$i'),
                      initialSelection: r.assetId,
                      expandedInsets: EdgeInsets.zero,
                      enableFilter: true,
                      requestFocusOnTap: true,
                      label: const Text('Ativo'),
                      dropdownMenuEntries: [
                        for (final a in catalog)
                          DropdownMenuEntry(
                            value: a.id,
                            label: '${a.symbol} — ${a.name}',
                          ),
                      ],
                      onSelected: (v) => setState(() => r.assetId = v),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DecimalField(
                      controller: r.value,
                      label: valueLabel,
                      required: true,
                      suffix: _mode == CompositionMode.weight ? '%' : null,
                      fieldKey: Key('hypo-value-$i'),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remover',
                    onPressed: _rows.length == 1
                        ? null
                        : () => setState(() => _rows.removeAt(i)),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              TextButton.icon(
                key: const Key('hypo-add-row'),
                onPressed: () => setState(() => _rows.add(_HoldingRow())),
                icon: const Icon(Icons.add),
                label: const Text('Adicionar ativo'),
              ),
              const Spacer(),
              if (_mode == CompositionMode.weight) ...[
                SizedBox(
                  width: 140,
                  child: DecimalField(
                    controller: _cashPct,
                    label: 'Caixa',
                    suffix: '%',
                    fieldKey: const Key('hypo-cash'),
                  ),
                ),
                const SizedBox(width: 16),
                ListenableBuilder(
                  listenable: Listenable.merge([
                    _cashPct,
                    for (final r in _rows) r.value,
                  ]),
                  builder: (context, _) {
                    final sum = _sum();
                    return Text(
                      sum == null ? 'Soma: —' : 'Soma: ${Fmt.number(sum)}%',
                      key: const Key('hypo-sum'),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: sum == Decimal.fromInt(100)
                            ? null
                            : theme.colorScheme.error,
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
          if (catalog.isEmpty)
            Text(
              'Nenhum ativo com cotação automática no catálogo: use "Ativo '
              'fora da lista".',
              style: theme.textTheme.bodySmall,
            ),
        ],
      ),
    );
  }

  Widget _assumptions() => SectionCard(
    title: 'Premissas',
    info:
        'Custos por compra ou venda. Sem frações, ações e fundos vão em '
        'unidades inteiras (cripto com até 8 casas) e a sobra fica em caixa.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _grid([
          DecimalField(
            controller: _costPct,
            label: 'Custo por operação',
            suffix: '%',
          ),
          DecimalField(
            controller: _fixedCost,
            label: 'Custo fixo por operação',
            suffix: _currency,
          ),
          DecimalField(controller: _jcpTax, label: 'IR do JCP', suffix: '%'),
          Choice<DividendPolicy>(
            label: 'Proventos',
            value: _dividends,
            items: DividendPolicy.values,
            labelOf: (d) => d.label,
            onChanged: (v) =>
                setState(() => _dividends = v ?? DividendPolicy.reinvest),
          ),
        ]),
        const SizedBox(height: 8),
        SwitchListTile(
          key: const Key('hypo-fractions'),
          contentPadding: EdgeInsets.zero,
          value: _fractions,
          onChanged: (v) => setState(() => _fractions = v),
          title: const Text('Permitir frações de ativos'),
        ),
      ],
    ),
  );

  Widget _rebalancing() => SectionCard(
    title: 'Rebalanceamento',
    info:
        'Volta aos pesos-alvo vendendo o que passou e comprando o que falta, '
        'com os custos. Periódico: no primeiro pregão de cada período. Por '
        'banda: quando algum ativo se afasta do alvo mais que a banda. São '
        'operações teóricas, nunca ordens reais.',
    child: _grid([
      Choice<String>(
        label: 'Regra',
        fieldKey: const Key('hypo-rebalance'),
        value: _rebalance == RebalanceKind.periodic
            ? _period.code
            : _rebalance.code,
        items: [
          RebalanceKind.none.code,
          for (final p in RebalancePeriod.values) p.code,
          RebalanceKind.band.code,
        ],
        labelOf: (c) => switch (c) {
          'none' => 'Sem rebalanceamento',
          'band' => 'Por banda de tolerância',
          _ => RebalanceRule.periodic(byCode(RebalancePeriod.values, c)).label,
        },
        onChanged: (c) => setState(() {
          if (c == null || c == 'none') {
            _rebalance = RebalanceKind.none;
          } else if (c == 'band') {
            _rebalance = RebalanceKind.band;
          } else {
            _rebalance = RebalanceKind.periodic;
            _period = byCode(RebalancePeriod.values, c);
          }
        }),
      ),
      if (_rebalance == RebalanceKind.band)
        DecimalField(
          controller: _band,
          label: 'Banda',
          suffix: 'p.p.',
          required: true,
        ),
    ]),
  );

  Widget _cashflows() => SectionCard(
    title: 'Aportes e saques',
    info:
        'No primeiro pregão a partir de cada data. Aportes compram nos '
        'pesos-alvo; saques saem do caixa e, se faltar, vendem na proporção. '
        'Valor fixo pode ser reajustado pelo IPCA publicado até a data.',
    trailing: TextButton.icon(
      key: const Key('hypo-add-flow'),
      onPressed: () => setState(() => _flows.add(_FlowRow(start: _start.text))),
      icon: const Icon(Icons.add),
      label: const Text('Adicionar'),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_flows.isEmpty)
          Text(
            'Sem aportes nem saques: só o capital inicial.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        for (final (i, f) in _flows.indexed)
          Padding(
            key: ObjectKey(f),
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 130,
                  child: Choice<CashflowKind>(
                    label: 'Tipo',
                    value: f.kind,
                    items: CashflowKind.values,
                    labelOf: (k) => k.label,
                    onChanged: (v) => setState(() => f.kind = v ?? f.kind),
                  ),
                ),
                SizedBox(
                  width: 130,
                  child: Choice<CashflowFrequency>(
                    label: 'Frequência',
                    value: f.frequency,
                    items: CashflowFrequency.values,
                    labelOf: (k) => k.label,
                    onChanged: (v) =>
                        setState(() => f.frequency = v ?? f.frequency),
                  ),
                ),
                SizedBox(
                  width: 140,
                  child: Choice<bool>(
                    label: 'Forma',
                    value: f.usePct,
                    items: const [false, true],
                    labelOf: (p) => p ? '% do patrimônio' : 'Valor fixo',
                    onChanged: (v) => setState(() => f.usePct = v ?? false),
                  ),
                ),
                SizedBox(
                  width: 130,
                  child: DecimalField(
                    controller: f.amount,
                    label: f.usePct ? 'Percentual' : 'Valor',
                    suffix: f.usePct ? '%' : _currency,
                    required: true,
                    fieldKey: Key('hypo-flow-amount-$i'),
                  ),
                ),
                SizedBox(
                  width: 160,
                  child: DateField(controller: f.start, label: 'Início'),
                ),
                SizedBox(
                  width: 160,
                  child: DateField(
                    controller: f.end,
                    label: 'Fim',
                    required: false,
                  ),
                ),
                if (!f.usePct)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Checkbox(
                        value: f.ipca,
                        onChanged: (v) => setState(() => f.ipca = v ?? false),
                      ),
                      const Text('Reajustar pelo IPCA'),
                    ],
                  ),
                IconButton(
                  tooltip: 'Remover',
                  onPressed: () => setState(() => _flows.removeAt(i)),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _benchmarksCard() => SectionCard(
    title: 'Comparar com',
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final b in BenchmarkIndex.values)
          FilterChip(
            label: Text(b.label),
            selected: _benchmarks.contains(b),
            onSelected: (v) =>
                setState(() => v ? _benchmarks.add(b) : _benchmarks.remove(b)),
          ),
      ],
    ),
  );

  Widget _methodologyCard() {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Metodologia',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in backtestMethodology)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('• $line', style: theme.textTheme.bodySmall),
            ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _methodology,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Notas sobre a metodologia (opcional)',
            ),
          ),
        ],
      ),
    );
  }
}
