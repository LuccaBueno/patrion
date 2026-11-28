import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/simulators/simulator_presets.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/simulators/comparator.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../hypothetical/hypo_widgets.dart';
import 'simulator_widgets.dart';

/// Comparador de investimentos (SPEC §14): retorno, risco, liquidez, custos
/// e tributação estimada.
class ComparatorScreen extends ConsumerStatefulWidget {
  const ComparatorScreen({super.key});

  @override
  ConsumerState<ComparatorScreen> createState() => _ComparatorScreenState();
}

/// Modelos de investimento para começar (as taxas são exemplos editáveis).
enum _Preset {
  cdb(
    'CDB',
    ReturnMode.cdiPct,
    '100',
    TaxRule.regressive,
    '0',
    Liquidity.daily,
    RiskLevel.low,
  ),
  lci(
    'LCI/LCA',
    ReturnMode.cdiPct,
    '90',
    TaxRule.exempt,
    '0',
    Liquidity.maturity,
    RiskLevel.low,
  ),
  selic(
    'Tesouro Selic',
    ReturnMode.cdiPct,
    '100',
    TaxRule.regressive,
    '0.2',
    Liquidity.short,
    RiskLevel.low,
  ),
  ipca(
    'Tesouro IPCA+',
    ReturnMode.ipcaPlus,
    '6',
    TaxRule.regressive,
    '0.2',
    Liquidity.short,
    RiskLevel.medium,
  ),
  stocks(
    'Ações ou ETF',
    ReturnMode.prefixed,
    '12',
    TaxRule.flat15,
    '0',
    Liquidity.short,
    RiskLevel.high,
  ),
  custom(
    'Outro',
    ReturnMode.prefixed,
    '10',
    TaxRule.regressive,
    '0',
    Liquidity.daily,
    RiskLevel.medium,
  );

  const _Preset(
    this.label,
    this.mode,
    this.rate,
    this.tax,
    this.fee,
    this.liquidity,
    this.risk,
  );

  final String label;
  final ReturnMode mode;
  final String rate;
  final TaxRule tax;
  final String fee;
  final Liquidity liquidity;
  final RiskLevel risk;
}

class _OptionEdit {
  _OptionEdit.of(_Preset p)
    : name = TextEditingController(text: p.label),
      rate = TextEditingController(text: p.rate.replaceAll('.', ',')),
      customTax = TextEditingController(),
      fee = TextEditingController(text: p.fee.replaceAll('.', ',')),
      entry = TextEditingController(text: '0'),
      mode = p.mode,
      tax = p.tax,
      liquidity = p.liquidity,
      risk = p.risk;

  _OptionEdit.fromJson(Map<String, Object?> j)
    : name = TextEditingController(text: '${j['name'] ?? ''}'),
      rate = TextEditingController(text: '${j['rate'] ?? ''}'),
      customTax = TextEditingController(text: '${j['custom_tax'] ?? ''}'),
      fee = TextEditingController(text: '${j['fee'] ?? ''}'),
      entry = TextEditingController(text: '${j['entry'] ?? ''}'),
      mode = _code(ReturnMode.values, j['mode'], ReturnMode.prefixed),
      tax = _code(TaxRule.values, j['tax'], TaxRule.regressive),
      liquidity = _code(Liquidity.values, j['liquidity'], Liquidity.daily),
      risk = _code(RiskLevel.values, j['risk'], RiskLevel.medium);

  static T _code<T extends Enum>(List<T> values, Object? code, T fallback) {
    for (final v in values) {
      if ((v as dynamic).code == code) return v;
    }
    return fallback;
  }

  final TextEditingController name;
  final TextEditingController rate;
  final TextEditingController customTax;
  final TextEditingController fee;
  final TextEditingController entry;
  ReturnMode mode;
  TaxRule tax;
  Liquidity liquidity;
  RiskLevel risk;

  List<TextEditingController> get controllers => [
    name,
    rate,
    customTax,
    fee,
    entry,
  ];

  Map<String, Object?> toJson() => {
    'name': name.text,
    'rate': rate.text,
    'custom_tax': customTax.text,
    'fee': fee.text,
    'entry': entry.text,
    'mode': mode.code,
    'tax': tax.code,
    'liquidity': liquidity.code,
    'risk': risk.code,
  };

  /// Nulo (com o motivo) se algum campo não fecha.
  (ComparatorOption?, String?) build() {
    final r = readDecimal(rate);
    if (name.text.trim().isEmpty) {
      return (null, 'Dê um nome a cada investimento.');
    }
    if (r == null) return (null, 'Informe a taxa de ${name.text.trim()}.');
    final custom = readDecimal(customTax);
    if (tax == TaxRule.custom && custom == null) {
      return (null, 'Informe a alíquota de ${name.text.trim()}.');
    }
    return (
      ComparatorOption(
        name: name.text.trim(),
        mode: mode,
        ratePct: r,
        taxRule: tax,
        customTaxPct: custom,
        adminFeePct: readDecimal(fee) ?? Decimal.zero,
        entryCostPct: readDecimal(entry) ?? Decimal.zero,
        liquidity: liquidity,
        risk: risk,
      ),
      null,
    );
  }

  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
  }
}

class _ComparatorScreenState extends ConsumerState<ComparatorScreen> {
  final _amount = TextEditingController(text: '10000');
  final _period = TextEditingController(text: '2');
  final _cdi = TextEditingController(text: '10');
  final _ipca = TextEditingController(text: '4');
  PeriodUnit _unit = PeriodUnit.years;
  final _options = [
    _OptionEdit.of(_Preset.cdb),
    _OptionEdit.of(_Preset.lci),
    _OptionEdit.of(_Preset.ipca),
  ];

  @override
  void dispose() {
    for (final c in [_amount, _period, _cdi, _ipca]) {
      c.dispose();
    }
    for (final o in _options) {
      o.dispose();
    }
    super.dispose();
  }

  Map<String, Object?> _values() => {
    'amount': _amount.text,
    'period': _period.text,
    'unit': _unit.name,
    'cdi': _cdi.text,
    'ipca': _ipca.text,
    'options': [for (final o in _options) o.toJson()],
  };

  void _load(Map<String, Object?> v) => setState(() {
    _amount.text = '${v['amount'] ?? ''}';
    _period.text = '${v['period'] ?? ''}';
    _unit = v['unit'] == 'months' ? PeriodUnit.months : PeriodUnit.years;
    _cdi.text = '${v['cdi'] ?? ''}';
    _ipca.text = '${v['ipca'] ?? ''}';
    for (final o in _options) {
      o.dispose();
    }
    _options
      ..clear()
      ..addAll([
        for (final o in (v['options'] as List?) ?? const [])
          _OptionEdit.fromJson((o as Map).cast<String, Object?>()),
      ]);
  });

  (List<ComparatorRow>?, String?) _compute() {
    final amount = readDecimal(_amount);
    final months = PeriodField.monthsOf(_period, _unit);
    final cdi = readDecimal(_cdi);
    final ipca = readDecimal(_ipca);
    if (amount == null) return (null, 'Informe o valor aplicado.');
    if (months == null) {
      return (null, 'Informe o prazo em anos ou meses inteiros.');
    }
    if (cdi == null || ipca == null) {
      return (null, 'Informe as premissas de CDI e IPCA.');
    }
    final options = <ComparatorOption>[];
    for (final o in _options) {
      final (option, problem) = o.build();
      if (option == null) return (null, problem);
      options.add(option);
    }
    try {
      return (
        Comparator.run(
          ComparatorInput(
            start: LocalDate.fromDateTime(
              ref.read(wallClockProvider).now().toLocal(),
            ),
            amount: amount,
            months: months,
            cdiPct: cdi,
            ipcaPct: ipca,
            options: options,
          ),
        ),
        null,
      );
    } catch (e) {
      return (null, errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final listenable = Listenable.merge([
      _amount,
      _period,
      _cdi,
      _ipca,
      for (final o in _options) ...o.controllers,
    ]);
    return SimulatorPage(
      kind: SimulatorKind.comparator,
      values: _values,
      onLoad: _load,
      inputs: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            title: 'Premissas comuns',
            info:
                'O mesmo valor e o mesmo prazo para todos. CDI e IPCA são '
                'premissas para o período inteiro, não previsões.',
            child: fieldGrid([
              DecimalField(
                controller: _amount,
                label: 'Valor aplicado',
                required: true,
                maxDecimals: 2,
                fieldKey: const Key('cmp-amount'),
              ),
              PeriodField(
                controller: _period,
                unit: _unit,
                onUnit: (u) => setState(() => _unit = u),
                fieldKey: const Key('cmp-period'),
              ),
              withHint(
                DecimalField(
                  controller: _cdi,
                  label: 'CDI',
                  suffix: '% a.a.',
                  required: true,
                  fieldKey: const Key('cmp-cdi'),
                ),
                ReferenceHint(
                  label: 'CDI',
                  pick: (r) => r.cdi,
                  onUse: (v) => _cdi.text = fieldText(v),
                ),
              ),
              withHint(
                DecimalField(
                  controller: _ipca,
                  label: 'IPCA',
                  suffix: '% a.a.',
                  required: true,
                  allowNegative: true,
                  fieldKey: const Key('cmp-ipca'),
                ),
                ReferenceHint(
                  label: 'IPCA',
                  pick: (r) => r.ipca12m,
                  onUse: (v) => _ipca.text = fieldText(v),
                ),
              ),
            ], width: 220),
          ),
          SectionCard(
            title: 'Investimentos',
            info:
                'A taxa pode ser fixa ao ano, um percentual do CDI (sobre a '
                'taxa diária) ou IPCA mais uma taxa. Custos: administração ou '
                'custódia ao ano e custo de entrada. Liquidez e risco são '
                'informados por você.',
            trailing: MenuAnchor(
              menuChildren: [
                for (final p in _Preset.values)
                  MenuItemButton(
                    key: Key('cmp-add-${p.name}'),
                    onPressed: () =>
                        setState(() => _options.add(_OptionEdit.of(p))),
                    child: Text(p.label),
                  ),
              ],
              builder: (context, controller, _) => TextButton.icon(
                key: const Key('cmp-add'),
                onPressed: _options.length >= 6
                    ? null
                    : () => controller.isOpen
                          ? controller.close()
                          : controller.open(),
                icon: const Icon(Icons.add),
                label: const Text('Adicionar'),
              ),
            ),
            child: Column(
              children: [
                for (final (i, o) in _options.indexed)
                  _OptionRow(
                    key: ObjectKey(o),
                    index: i,
                    option: o,
                    onChanged: () => setState(() {}),
                    onRemove: _options.length == 1
                        ? null
                        : () => setState(() => _options.removeAt(i).dispose()),
                  ),
              ],
            ),
          ),
        ],
      ),
      results: ListenableBuilder(
        listenable: listenable,
        builder: (context, _) {
          final (rows, problem) = _compute();
          if (rows == null) return ResultMessage(problem!);
          return _Result(rows, months: PeriodField.monthsOf(_period, _unit)!);
        },
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.index,
    required this.option,
    required this.onChanged,
    required this.onRemove,
    super.key,
  });

  final int index;
  final _OptionEdit option;
  final VoidCallback onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final o = option;
    final rateSuffix = switch (o.mode) {
      ReturnMode.prefixed => '% a.a.',
      ReturnMode.cdiPct => '% do CDI',
      ReturnMode.ipcaPlus => '% a.a. + IPCA',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 170,
                  child: TextField(
                    key: Key('cmp-name-$index'),
                    controller: o.name,
                    decoration: const InputDecoration(labelText: 'Nome'),
                  ),
                ),
                SizedBox(
                  width: 170,
                  child: Choice<ReturnMode>(
                    label: 'Rentabilidade',
                    value: o.mode,
                    items: ReturnMode.values,
                    labelOf: (m) => m.label,
                    onChanged: (v) {
                      o.mode = v ?? o.mode;
                      onChanged();
                    },
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: DecimalField(
                    controller: o.rate,
                    label: 'Taxa',
                    suffix: rateSuffix,
                    required: true,
                    allowNegative: true,
                    fieldKey: Key('cmp-rate-$index'),
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: Choice<TaxRule>(
                    label: 'IR',
                    value: o.tax,
                    items: TaxRule.values,
                    labelOf: (t) => t.label,
                    fieldKey: Key('cmp-tax-$index'),
                    onChanged: (v) {
                      o.tax = v ?? o.tax;
                      onChanged();
                    },
                  ),
                ),
                if (o.tax == TaxRule.custom)
                  SizedBox(
                    width: 110,
                    child: DecimalField(
                      controller: o.customTax,
                      label: 'Alíquota',
                      suffix: '%',
                      required: true,
                    ),
                  ),
                SizedBox(
                  width: 130,
                  child: DecimalField(
                    controller: o.fee,
                    label: 'Custo anual',
                    suffix: '% a.a.',
                  ),
                ),
                SizedBox(
                  width: 120,
                  child: DecimalField(
                    controller: o.entry,
                    label: 'Entrada',
                    suffix: '%',
                  ),
                ),
                SizedBox(
                  width: 160,
                  child: Choice<Liquidity>(
                    label: 'Liquidez',
                    value: o.liquidity,
                    items: Liquidity.values,
                    labelOf: (l) => l.label,
                    onChanged: (v) {
                      o.liquidity = v ?? o.liquidity;
                      onChanged();
                    },
                  ),
                ),
                SizedBox(
                  width: 110,
                  child: Choice<RiskLevel>(
                    label: 'Risco',
                    value: o.risk,
                    items: RiskLevel.values,
                    labelOf: (r) => r.label,
                    onChanged: (v) {
                      o.risk = v ?? o.risk;
                      onChanged();
                    },
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remover',
            onPressed: onRemove,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result(this.rows, {required this.months});

  final List<ComparatorRow> rows;
  final int months;

  @override
  Widget build(BuildContext context) {
    String money(Decimal v) => Fmt.money(v, 'BRL');
    final best = rows.reduce((a, b) => b.netFinal > a.netFinal ? b : a);
    final hypo = SemanticColors.of(context).hypothetical;
    final strong = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontWeight: FontWeight.w600, color: hypo);
    return Column(
      key: const Key('cmp-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResultTitle(
          'Em ${monthsText(months)}, o maior valor líquido estimado é '
          '${best.option.name}: ${money(best.netFinal)}',
        ),
        SectionCard(
          title: 'Comparação',
          info:
              'Bruto: sem custos nem IR. Líquido: depois dos custos e do IR '
              'estimado sobre o ganho no resgate (tabela regressiva pelos dias '
              'corridos; isenção de R\$ 20 mil em vendas de ações, IOF e '
              'come-cotas não são considerados). Real: acima do IPCA da '
              'premissa.',
          trailing: const HypoTag(),
          child: TableCard(
            child: DataTable(
              columnSpacing: 16,
              columns: const [
                DataColumn(label: Text('Investimento')),
                DataColumn(label: Text('Bruto a.a.'), numeric: true),
                DataColumn(label: Text('Valor bruto'), numeric: true),
                DataColumn(label: Text('Custos'), numeric: true),
                DataColumn(label: Text('IR'), numeric: true),
                DataColumn(label: Text('Líquido'), numeric: true),
                DataColumn(label: Text('Líquido a.a.'), numeric: true),
                DataColumn(label: Text('Real a.a.'), numeric: true),
                DataColumn(label: Text('Liquidez')),
                DataColumn(label: Text('Risco')),
              ],
              rows: [
                for (final (i, r) in rows.indexed)
                  DataRow(
                    key: ValueKey('cmp-row-$i'),
                    cells: [
                      DataCell(
                        Text(r.option.name, style: r == best ? strong : null),
                      ),
                      DataCell(Text(pct(r.grossAnnualPct))),
                      DataCell(Text(money(r.grossFinal))),
                      DataCell(Text(money(r.costs))),
                      DataCell(
                        Tooltip(
                          message: 'Alíquota de ${pct(r.taxRatePct)}',
                          child: Text(money(r.tax)),
                        ),
                      ),
                      DataCell(
                        Text(
                          money(r.netFinal),
                          key: Key('cmp-net-$i'),
                          style: r == best ? strong : null,
                        ),
                      ),
                      DataCell(Text(pct(r.netAnnualPct, signed: true))),
                      DataCell(Text(pct(r.realAnnualPct, signed: true))),
                      DataCell(Text(r.option.liquidity.label)),
                      DataCell(Text(r.option.risk.label)),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
