import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/simulators/simulator_presets.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/simulators/compound_interest.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/stat_card.dart';
import '../hypothetical/hypo_widgets.dart';
import 'simulator_widgets.dart';

/// Simulador de juros compostos (SPEC §14).
class CompoundScreen extends ConsumerStatefulWidget {
  const CompoundScreen({super.key});

  @override
  ConsumerState<CompoundScreen> createState() => _CompoundScreenState();
}

class _CompoundScreenState extends ConsumerState<CompoundScreen> {
  final _initial = TextEditingController(text: '10000');
  final _monthly = TextEditingController(text: '1000');
  final _rate = TextEditingController(text: '10');
  final _period = TextEditingController(text: '10');
  final _inflation = TextEditingController(text: '4');
  PeriodUnit _unit = PeriodUnit.years;
  bool _adjust = false;

  late final _all = [_initial, _monthly, _rate, _period, _inflation];

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, Object?> _values() => {
    'initial': _initial.text,
    'monthly': _monthly.text,
    'rate': _rate.text,
    'period': _period.text,
    'unit': _unit.name,
    'inflation': _inflation.text,
    'adjust': _adjust,
  };

  void _load(Map<String, Object?> v) => setState(() {
    _initial.text = '${v['initial'] ?? ''}';
    _monthly.text = '${v['monthly'] ?? ''}';
    _rate.text = '${v['rate'] ?? ''}';
    _period.text = '${v['period'] ?? ''}';
    _unit = v['unit'] == 'months' ? PeriodUnit.months : PeriodUnit.years;
    _inflation.text = '${v['inflation'] ?? ''}';
    _adjust = v['adjust'] == true;
  });

  /// O resultado, ou o motivo de não haver.
  (CompoundResult?, String?) _compute() {
    final initial = readDecimal(_initial) ?? Decimal.zero;
    final monthly = readDecimal(_monthly) ?? Decimal.zero;
    final rate = readDecimal(_rate);
    final months = PeriodField.monthsOf(_period, _unit);
    final inflation = readDecimal(_inflation) ?? Decimal.zero;
    if (rate == null) return (null, 'Informe a taxa de juros ao ano.');
    if (months == null) {
      return (null, 'Informe o prazo em anos ou meses inteiros.');
    }
    try {
      return (
        CompoundInterest.run(
          CompoundInput(
            initial: initial,
            monthly: monthly,
            annualRatePct: rate,
            months: months,
            inflationPct: inflation,
            adjustContributions: _adjust,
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
    return SimulatorPage(
      kind: SimulatorKind.compound,
      values: _values,
      onLoad: _load,
      inputs: SectionCard(
        title: 'Premissas',
        info:
            'Juros compostos ao mês, equivalentes à taxa ao ano. Aportes no '
            'fim de cada mês. O valor em dinheiro de hoje desconta a inflação '
            'informada.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            fieldGrid([
              DecimalField(
                controller: _initial,
                label: 'Valor inicial',
                maxDecimals: 2,
                fieldKey: const Key('ci-initial'),
              ),
              DecimalField(
                controller: _monthly,
                label: 'Aporte mensal',
                maxDecimals: 2,
                fieldKey: const Key('ci-monthly'),
              ),
              withHint(
                DecimalField(
                  controller: _rate,
                  label: 'Juros',
                  suffix: '% a.a.',
                  required: true,
                  fieldKey: const Key('ci-rate'),
                ),
                ReferenceHint(
                  label: 'CDI',
                  pick: (r) => r.cdi,
                  onUse: (v) => _rate.text = fieldText(v),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            fieldGrid([
              PeriodField(
                controller: _period,
                unit: _unit,
                onUnit: (u) => setState(() => _unit = u),
                fieldKey: const Key('ci-period'),
              ),
              withHint(
                DecimalField(
                  controller: _inflation,
                  label: 'Inflação',
                  suffix: '% a.a.',
                  allowNegative: true,
                  fieldKey: const Key('ci-inflation'),
                ),
                ReferenceHint(
                  label: 'IPCA',
                  pick: (r) => r.ipca12m,
                  onUse: (v) => _inflation.text = fieldText(v),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _adjust,
                onChanged: (v) => setState(() => _adjust = v),
                title: const Text('Reajustar aportes pela inflação'),
              ),
            ], width: 300),
          ],
        ),
      ),
      results: ListenableBuilder(
        listenable: Listenable.merge(_all),
        builder: (context, _) {
          final (result, problem) = _compute();
          if (result == null) return ResultMessage(problem!);
          return _Result(result, today: _today());
        },
      ),
    );
  }

  LocalDate _today() =>
      LocalDate.fromDateTime(ref.read(wallClockProvider).now().toLocal());
}

class _Result extends StatelessWidget {
  const _Result(this.r, {required this.today});

  final CompoundResult r;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    String money(Decimal v) => Fmt.money(v, 'BRL');
    final last = r.last;
    final hypo = SemanticColors.of(context).hypothetical;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      key: const Key('ci-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResultTitle('Resultado em ${monthsText(last.month)}'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatCard(
              key: const Key('ci-final'),
              label: 'Saldo final',
              value: money(last.balance),
              note: 'em ${Fmt.date(today.addMonths(last.month))}',
            ),
            StatCard(
              label: 'Total aplicado',
              value: money(last.invested),
              note: 'valor inicial + aportes',
            ),
            StatCard(
              key: const Key('ci-interest'),
              label: 'Juros',
              value: money(last.interest),
              note: 'saldo − aplicado',
            ),
            StatCard(
              label: 'Em dinheiro de hoje',
              value: money(last.real),
              note: 'saldo final descontada a inflação',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Saldo ao longo do tempo',
          trailing: const HypoTag(),
          child: HypoLineChart(
            valueText: money,
            lines: [
              ChartLine(
                label: 'Saldo',
                color: hypo,
                width: 2,
                points: [
                  for (final p in r.points)
                    (today.addMonths(p.month), p.balance),
                ],
              ),
              ChartLine(
                label: 'Aplicado',
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                dash: const [4, 3],
                points: [
                  for (final p in r.points)
                    (today.addMonths(p.month), p.invested),
                ],
              ),
              ChartLine(
                label: 'Em dinheiro de hoje',
                color: scheme.tertiary,
                points: [
                  for (final p in r.points) (today.addMonths(p.month), p.real),
                ],
              ),
            ],
          ),
        ),
        SectionCard(
          title: 'Ano a ano',
          child: TableCard(
            child: DataTable(
              columnSpacing: 24,
              columns: const [
                DataColumn(label: Text('Ano')),
                DataColumn(label: Text('Aplicado'), numeric: true),
                DataColumn(label: Text('Juros'), numeric: true),
                DataColumn(label: Text('Saldo'), numeric: true),
                DataColumn(label: Text('Em dinheiro de hoje'), numeric: true),
              ],
              rows: [
                for (final p in r.yearly)
                  DataRow(
                    cells: [
                      DataCell(Text(monthsText(p.month))),
                      DataCell(Text(money(p.invested))),
                      DataCell(Text(money(p.interest))),
                      DataCell(Text(money(p.balance))),
                      DataCell(Text(money(p.real))),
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
