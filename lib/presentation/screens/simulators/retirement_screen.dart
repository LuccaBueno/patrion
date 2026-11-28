import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/simulators/simulator_presets.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/simulators/retirement.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/stat_card.dart';
import '../hypothetical/hypo_widgets.dart';
import 'simulator_widgets.dart';

/// Simulador de aposentadoria e independência financeira (SPEC §14).
class RetirementScreen extends ConsumerStatefulWidget {
  const RetirementScreen({super.key});

  @override
  ConsumerState<RetirementScreen> createState() => _RetirementScreenState();
}

class _RetirementScreenState extends ConsumerState<RetirementScreen> {
  final _age = TextEditingController(text: '35');
  final _retire = TextEditingController(text: '60');
  final _end = TextEditingController(text: '90');
  final _wealth = TextEditingController(text: '100000');
  final _monthly = TextEditingController(text: '2000');
  final _income = TextEditingController(text: '10000');
  final _other = TextEditingController(text: '0');
  final _before = TextEditingController(text: '4');
  final _after = TextEditingController(text: '3');

  late final _fields = {
    'age': _age,
    'retire': _retire,
    'end': _end,
    'wealth': _wealth,
    'monthly': _monthly,
    'income': _income,
    'other': _other,
    'before': _before,
    'after': _after,
  };

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  (RetirementResult?, String?) _compute() {
    final age = readInt(_age);
    final retire = readInt(_retire);
    final income = readDecimal(_income);
    final before = readDecimal(_before);
    final after = readDecimal(_after);
    if (age == null || retire == null) {
      return (null, 'Informe a idade atual e a de aposentadoria.');
    }
    if (income == null) return (null, 'Informe a renda mensal desejada.');
    if (before == null || after == null) {
      return (null, 'Informe os retornos reais ao ano.');
    }
    final endText = _end.text.trim();
    final end = endText.isEmpty ? null : readInt(_end);
    if (endText.isNotEmpty && end == null) {
      return (null, 'Idade final inválida (deixe vazio para renda perpétua).');
    }
    try {
      return (
        Retirement.run(
          RetirementInput(
            currentAge: age,
            retireAge: retire,
            endAge: end,
            currentWealth: readDecimal(_wealth) ?? Decimal.zero,
            monthlyContribution: readDecimal(_monthly) ?? Decimal.zero,
            desiredIncome: income,
            otherIncome: readDecimal(_other),
            realReturnBeforePct: before,
            realReturnAfterPct: after,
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
      kind: SimulatorKind.retirement,
      values: () => {for (final e in _fields.entries) e.key: e.value.text},
      onLoad: (v) {
        for (final e in _fields.entries) {
          e.value.text = '${v[e.key] ?? ''}';
        }
      },
      inputs: SectionCard(
        title: 'Premissas (em dinheiro de hoje)',
        info:
            'Tudo em dinheiro de hoje: os retornos são reais, acima da '
            'inflação. Aportes no fim de cada mês até a aposentadoria; depois, '
            'saques mensais da renda que falta (desejada − outras rendas). '
            'Sem idade final, a renda vem só dos rendimentos (perpétua).',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            fieldGrid([
              DecimalField(
                controller: _age,
                label: 'Idade atual',
                required: true,
                maxDecimals: 0,
                fieldKey: const Key('ret-age'),
              ),
              DecimalField(
                controller: _retire,
                label: 'Idade de aposentadoria',
                required: true,
                maxDecimals: 0,
                fieldKey: const Key('ret-retire'),
              ),
              DecimalField(
                controller: _end,
                label: 'Renda até a idade',
                helper: 'Vazio: renda perpétua',
                maxDecimals: 0,
                fieldKey: const Key('ret-end'),
              ),
            ], width: 200),
            const SizedBox(height: 12),
            fieldGrid([
              DecimalField(
                controller: _wealth,
                label: 'Patrimônio atual',
                maxDecimals: 2,
              ),
              DecimalField(
                controller: _monthly,
                label: 'Aporte mensal',
                maxDecimals: 2,
                fieldKey: const Key('ret-monthly'),
              ),
              DecimalField(
                controller: _income,
                label: 'Renda mensal desejada',
                required: true,
                maxDecimals: 2,
                fieldKey: const Key('ret-income'),
              ),
              DecimalField(
                controller: _other,
                label: 'Outras rendas por mês',
                helper: 'INSS, aluguéis…',
                maxDecimals: 2,
              ),
            ], width: 200),
            const SizedBox(height: 12),
            fieldGrid([
              DecimalField(
                controller: _before,
                label: 'Retorno real até aposentar',
                suffix: '% a.a.',
                required: true,
                allowNegative: true,
              ),
              DecimalField(
                controller: _after,
                label: 'Retorno real aposentado',
                suffix: '% a.a.',
                required: true,
                allowNegative: true,
              ),
            ], width: 260),
          ],
        ),
      ),
      results: ListenableBuilder(
        listenable: Listenable.merge(_fields.values.toList()),
        builder: (context, _) {
          final (result, problem) = _compute();
          if (result == null) return ResultMessage(problem!);
          return _Result(
            result,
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
  const _Result(this.r, {required this.today});

  final RetirementResult r;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    String money(Decimal v) => Fmt.money(v, 'BRL');
    final input = r.input;
    final gap = r.gap;
    final scheme = Theme.of(context).colorScheme;
    final retireMonth = (input.retireAge - input.currentAge) * 12;
    return Column(
      key: const Key('ret-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResultTitle(
          'Aposentadoria aos ${input.retireAge} anos, em '
          '${today.addMonths(retireMonth).year} (em dinheiro de hoje)',
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            StatCard(
              key: const Key('ret-at'),
              label: 'Patrimônio na aposentadoria',
              value: money(r.wealthAtRetirement),
              note: 'com o patrimônio atual e os aportes',
            ),
            StatCard(
              key: const Key('ret-required'),
              label: 'Patrimônio necessário',
              value: r.requiredWealth == null ? null : money(r.requiredWealth!),
              unavailableReason:
                  'Renda perpétua precisa de retorno real positivo na '
                  'aposentadoria.',
              note: input.endAge == null
                  ? 'para viver só dos rendimentos'
                  : 'para a renda até os ${input.endAge} anos',
            ),
            StatCard(
              key: const Key('ret-gap'),
              label: gap != null && gap <= Decimal.zero ? 'Sobra' : 'Falta',
              value: gap == null ? null : money(gap.abs()),
              pnl: gap == null ? null : -gap,
              unavailableReason: 'Sem o patrimônio necessário.',
              note: 'necessário − projetado',
            ),
            StatCard(
              key: const Key('ret-contribution'),
              label: 'Aporte mensal necessário',
              value: r.requiredContribution == null
                  ? null
                  : money(r.requiredContribution!),
              unavailableReason: 'Sem o patrimônio necessário.',
              note: 'para chegar ao necessário na idade',
            ),
            StatCard(
              label: 'Renda que o projetado sustenta',
              value: r.sustainableIncome == null
                  ? null
                  : money(r.sustainableIncome!),
              unavailableReason:
                  'Renda perpétua precisa de retorno real positivo.',
              note: 'por mês, com as outras rendas',
            ),
            StatCard(
              key: const Key('ret-depletion'),
              label: 'O dinheiro dura',
              value: r.depletionAge == null
                  ? (input.endAge == null
                        ? 'até os 100 anos ou mais'
                        : 'até os ${input.endAge} anos')
                  : 'até os ${r.depletionAge} anos',
              note: r.depletionAge == null
                  ? 'com a renda desejada'
                  : 'com a renda desejada, depois acaba',
            ),
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          title: 'Patrimônio ao longo da vida (em dinheiro de hoje)',
          trailing: const HypoTag(),
          child: HypoLineChart(
            valueText: money,
            lines: [
              ChartLine(
                label: 'Patrimônio',
                color: SemanticColors.of(context).hypothetical,
                width: 2,
                points: [
                  for (final p in r.points)
                    if (p.month % 3 == 0 || p == r.points.last)
                      (today.addMonths(p.month), p.wealth),
                ],
              ),
              if (r.requiredWealth != null)
                ChartLine(
                  label: 'Necessário na aposentadoria',
                  color: scheme.outline,
                  dash: const [4, 3],
                  points: [
                    (today, r.requiredWealth!),
                    (today.addMonths(retireMonth), r.requiredWealth!),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}
