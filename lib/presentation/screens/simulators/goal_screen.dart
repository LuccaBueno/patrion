import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/simulators/simulator_presets.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/simulators/goal.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/stat_card.dart';
import '../hypothetical/hypo_widgets.dart';
import 'simulator_widgets.dart';

/// Simulador de metas: aporte necessário para um objetivo (SPEC §14).
class GoalScreen extends ConsumerStatefulWidget {
  const GoalScreen({super.key});

  @override
  ConsumerState<GoalScreen> createState() => _GoalScreenState();
}

class _GoalScreenState extends ConsumerState<GoalScreen> {
  final _target = TextEditingController(text: '200000');
  final _current = TextEditingController(text: '20000');
  final _period = TextEditingController(text: '5');
  final _rate = TextEditingController(text: '10');
  final _inflation = TextEditingController(text: '4');
  final _planned = TextEditingController();
  PeriodUnit _unit = PeriodUnit.years;
  bool _todayMoney = true;

  late final _all = [_target, _current, _period, _rate, _inflation, _planned];

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, Object?> _values() => {
    'target': _target.text,
    'current': _current.text,
    'period': _period.text,
    'unit': _unit.name,
    'rate': _rate.text,
    'inflation': _inflation.text,
    'planned': _planned.text,
    'today_money': _todayMoney,
  };

  void _load(Map<String, Object?> v) => setState(() {
    _target.text = '${v['target'] ?? ''}';
    _current.text = '${v['current'] ?? ''}';
    _period.text = '${v['period'] ?? ''}';
    _unit = v['unit'] == 'months' ? PeriodUnit.months : PeriodUnit.years;
    _rate.text = '${v['rate'] ?? ''}';
    _inflation.text = '${v['inflation'] ?? ''}';
    _planned.text = '${v['planned'] ?? ''}';
    _todayMoney = v['today_money'] != false;
  });

  (GoalResult?, String?) _compute() {
    final target = readDecimal(_target);
    final months = PeriodField.monthsOf(_period, _unit);
    final rate = readDecimal(_rate);
    if (target == null) return (null, 'Informe o valor do objetivo.');
    if (months == null) {
      return (null, 'Informe o prazo em anos ou meses inteiros.');
    }
    if (rate == null) return (null, 'Informe a rentabilidade ao ano.');
    try {
      return (
        Goal.run(
          GoalInput(
            target: target,
            current: readDecimal(_current) ?? Decimal.zero,
            months: months,
            annualRatePct: rate,
            inflationPct: readDecimal(_inflation) ?? Decimal.zero,
            targetInTodayMoney: _todayMoney,
            plannedContribution: readDecimal(_planned),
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
      kind: SimulatorKind.goal,
      values: _values,
      onLoad: _load,
      inputs: SectionCard(
        title: 'Premissas',
        info:
            'Aportes iguais no fim de cada mês. Com o objetivo em dinheiro de '
            'hoje, ele é corrigido pela inflação até o prazo.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            fieldGrid([
              DecimalField(
                controller: _target,
                label: 'Objetivo',
                required: true,
                maxDecimals: 2,
                fieldKey: const Key('goal-target'),
              ),
              DecimalField(
                controller: _current,
                label: 'Já guardado',
                maxDecimals: 2,
                fieldKey: const Key('goal-current'),
              ),
              PeriodField(
                controller: _period,
                unit: _unit,
                onUnit: (u) => setState(() => _unit = u),
                fieldKey: const Key('goal-period'),
              ),
            ]),
            const SizedBox(height: 12),
            fieldGrid([
              withHint(
                DecimalField(
                  controller: _rate,
                  label: 'Rentabilidade',
                  suffix: '% a.a.',
                  required: true,
                  allowNegative: true,
                  fieldKey: const Key('goal-rate'),
                ),
                ReferenceHint(
                  label: 'CDI',
                  pick: (r) => r.cdi,
                  onUse: (v) => _rate.text = fieldText(v),
                ),
              ),
              withHint(
                DecimalField(
                  controller: _inflation,
                  label: 'Inflação',
                  suffix: '% a.a.',
                  allowNegative: true,
                ),
                ReferenceHint(
                  label: 'IPCA',
                  pick: (r) => r.ipca12m,
                  onUse: (v) => _inflation.text = fieldText(v),
                ),
              ),
              DecimalField(
                controller: _planned,
                label: 'Aporte que você pode fazer',
                helper: 'Opcional: em quanto tempo chega',
                maxDecimals: 2,
                fieldKey: const Key('goal-planned'),
              ),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _todayMoney,
              onChanged: (v) => setState(() => _todayMoney = v),
              title: const Text('Objetivo em dinheiro de hoje'),
            ),
          ],
        ),
      ),
      results: ListenableBuilder(
        listenable: Listenable.merge(_all),
        builder: (context, _) {
          final (result, problem) = _compute();
          if (result == null) return ResultMessage(problem!);
          return _Result(
            result,
            planned: readDecimal(_planned),
            today: LocalDate.fromDateTime(
              ref.read(wallClockProvider).now().toLocal(),
            ),
          );
        },
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result(this.r, {required this.planned, required this.today});

  final GoalResult r;
  final Decimal? planned;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    String money(Decimal v) => Fmt.money(v, 'BRL');
    final months = r.balances.length - 1;
    final interest = r.balances.last - r.balances.first - r.totalContributed;
    final reached = r.monthsWithPlanned;
    return Column(
      key: const Key('goal-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResultTitle(
          'Para ${money(r.nominalTarget)} em ${monthsText(months)} '
          '(${Fmt.monthYear(today.addMonths(months))})',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatCard(
              key: const Key('goal-required'),
              label: 'Aporte mensal necessário',
              value: money(r.requiredContribution),
              note: r.requiredContribution == Decimal.zero
                  ? 'o que já está guardado basta'
                  : 'todo mês, até o prazo',
            ),
            StatCard(
              label: 'Objetivo no prazo',
              value: money(r.nominalTarget),
              note: 'em dinheiro de ${today.addMonths(months).year}',
            ),
            StatCard(
              label: 'Total aportado',
              value: money(r.totalContributed),
              note: 'sem o que já está guardado',
            ),
            StatCard(
              label: 'Rendimento',
              value: money(interest),
              note: 'saldo final − guardado − aportes',
            ),
            if (planned != null)
              StatCard(
                key: const Key('goal-planned-result'),
                label: 'Com ${money(planned!)} por mês',
                value: reached == null
                    ? 'não chega em 100 anos'
                    : reached == 0
                    ? 'já chegou'
                    : 'chega em ${monthsText(reached)}',
                note: reached == null || reached == 0
                    ? 'com as mesmas premissas'
                    : 'em ${Fmt.monthYear(today.addMonths(reached))}',
              ),
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Saldo com o aporte necessário',
          trailing: const HypoTag(),
          child: HypoLineChart(
            valueText: money,
            lines: [
              ChartLine(
                label: 'Saldo',
                color: SemanticColors.of(context).hypothetical,
                width: 2,
                points: [
                  for (final (m, b) in r.balances.indexed)
                    (today.addMonths(m), b),
                ],
              ),
              ChartLine(
                label: 'Objetivo',
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                dash: const [4, 3],
                points: [
                  (today, r.nominalTarget),
                  (today.addMonths(months), r.nominalTarget),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
