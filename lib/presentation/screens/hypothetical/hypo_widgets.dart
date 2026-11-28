import 'package:decimal/decimal.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/time/local_date.dart';
import '../../../domain/finance/benchmark.dart';
import '../../../domain/hypothetical/backtest.dart';
import '../../../domain/hypothetical/hypo_portfolio.dart';
import '../../format/formatters.dart';
import '../../theme/app_theme.dart';
import '../../widgets/date_axis.dart';
import '../dashboard/dashboard_charts.dart';

/// Faixa que identifica as telas de simulação (SPEC §13.9 e regra 3).
class HypoBanner extends StatelessWidget {
  const HypoBanner({this.text = backtestText, super.key});

  static const backtestText =
      'Simulação hipotética. Resultados passados não garantem resultados '
      'futuros; não é previsão nem recomendação. Nada aqui altera a sua '
      'carteira real.';

  /// Página de uma carteira hipotética, com o backtest e a projeção (F10).
  static const portfolioText =
      'Simulação hipotética: o backtest usa dados passados, que não garantem '
      'resultados futuros, e a projeção usa só as suas premissas. Não é '
      'previsão nem recomendação. Nada aqui altera a sua carteira real.';

  /// Projeções e simuladores (F10): só premissas, sem dados passados.
  static const projectionText =
      'Projeção hipotética, feita só com as premissas informadas: não é '
      'previsão nem recomendação. Nada aqui altera a sua carteira real.';

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = SemanticColors.of(context).hypothetical;
    final theme = Theme.of(context);
    return Container(
      key: const Key('hypo-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            Icons.science_outlined,
            color: color,
            semanticLabel: 'Simulação',
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}

/// Selo "HIPOTÉTICO" ao lado de títulos e números.
class HypoTag extends StatelessWidget {
  const HypoTag({super.key});

  @override
  Widget build(BuildContext context) {
    final color = SemanticColors.of(context).hypothetical;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        'HIPOTÉTICO',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}

/// Metodologia fixa do backtest (DECISIONS D-66; `docs/FORMULAS.md` §16).
const backtestMethodology = [
  'Dados: só os fechamentos, proventos, eventos, câmbio e índices já '
      'guardados no app, com fonte e datas (aba "Dados usados"). Nenhum dado '
      'é baixado ou inventado durante a simulação.',
  'Sem look-ahead: tudo o que acontece num dia usa só dados até ele e é '
      'executado no fechamento do mesmo dia.',
  'Dias sem fechamento de um ativo usam o último fechamento (lacunas de '
      'mais de 10 dias viram aviso).',
  'Desdobramentos, grupamentos e bonificações mudam a quantidade na data '
      'ex; proventos em dinheiro ficam "a receber" na data ex e entram no '
      'caixa no pagamento. Eventos suspeitos não são aplicados (aviso).',
  'Ativos em outra moeda: convertidos pela PTAX do dia (a última até a '
      'data).',
  'Retorno total (TWR) com os proventos; retorno de preço sem eles. TIR '
      '(MWR) com os aportes e saques nas datas. O caixa não rende.',
  'Custos: percentual e valor fixo por compra ou venda. IR: só o retido '
      'no JCP; o IR sobre vendas não é calculado.',
  'Viés de sobrevivência: a lista de ativos é a de hoje; ativos que '
      'deixaram de ser negociados ficam com o último fechamento (aviso).',
];

extension CompositionModeLabel on CompositionMode {
  String get label => switch (this) {
    CompositionMode.weight => 'Percentual',
    CompositionMode.amount => 'Valor',
    CompositionMode.quantity => 'Quantidade',
  };
}

extension RebalanceLabel on RebalanceRule {
  String get label => switch (kind) {
    RebalanceKind.none => 'Sem rebalanceamento',
    RebalanceKind.periodic => switch (period!) {
      RebalancePeriod.monthly => 'Mensal',
      RebalancePeriod.quarterly => 'Trimestral',
      RebalancePeriod.semiannual => 'Semestral',
      RebalancePeriod.annual => 'Anual',
    },
    RebalanceKind.band => 'Banda de ${Fmt.number(bandPct!)} p.p.',
  };
}

extension DividendPolicyLabel on DividendPolicy {
  String get label => switch (this) {
    DividendPolicy.reinvest => 'Reinvestir no mesmo ativo',
    DividendPolicy.withdraw => 'Retirar da carteira',
  };
}

extension CashflowFrequencyLabel on CashflowFrequency {
  String get label => switch (this) {
    CashflowFrequency.monthly => 'Mensal',
    CashflowFrequency.quarterly => 'Trimestral',
    CashflowFrequency.yearly => 'Anual',
    CashflowFrequency.once => 'Uma vez',
  };
}

extension CashflowKindLabel on CashflowKind {
  String get label => switch (this) {
    CashflowKind.contribution => 'Aporte',
    CashflowKind.withdrawal => 'Saque',
  };
}

extension WarningKindLabel on WarningKind {
  IconData get icon => switch (this) {
    WarningKind.suspectEvent ||
    WarningKind.suspectJump => Icons.report_outlined,
    WarningKind.gap || WarningKind.stale => Icons.timeline_outlined,
    _ => Icons.info_outline,
  };
}

/// Uma linha do gráfico.
class ChartLine {
  const ChartLine({
    required this.label,
    required this.points,
    required this.color,
    this.dash,
    this.width = 1.4,
  });

  final String label;
  final List<(LocalDate, Decimal)> points;
  final Color color;
  final List<int>? dash;
  final double width;
}

/// Gráfico de linhas por data das simulações. Em `double` só para desenhar
/// (regra 6, exceção).
class HypoLineChart extends StatelessWidget {
  const HypoLineChart({
    required this.lines,
    required this.valueText,
    this.height = 280,
    this.baseLine,
    super.key,
  });

  final List<ChartLine> lines;

  /// Texto de um valor no tooltip.
  final String Function(Decimal) valueText;
  final double height;

  /// Linha horizontal de referência (100 na base 100).
  final double? baseLine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final small = theme.textTheme.labelSmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final drawn = [
      for (final l in lines)
        if (l.points.length > 1) l,
    ];
    if (drawn.isEmpty) return SizedBox(height: height);
    var first = drawn.first.points.first.$1;
    var last = drawn.first.points.last.$1;
    for (final l in drawn) {
      if (l.points.first.$1.isBefore(first)) first = l.points.first.$1;
      if (l.points.last.$1.isAfter(last)) last = l.points.last.$1;
    }
    final axis = DateAxis(first, last.isAfter(first) ? last : first.addDays(1));
    List<FlSpot> spots(ChartLine l) => [
      for (final (d, v) in l.points) FlSpot(axis.x(d), v.toDouble()),
    ];
    final all = [for (final l in drawn) ...spots(l)];
    var minY = all.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    var maxY = all.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    if (baseLine != null) {
      minY = minY < baseLine! ? minY : baseLine!;
      maxY = maxY > baseLine! ? maxY : baseLine!;
    }
    final pad = (maxY - minY) * 0.06 + 0.5;
    minY -= pad;
    maxY += pad;

    String tooltip(double x) {
      final d = axis.dateAt(x);
      return [
        Fmt.date(d),
        for (final l in drawn)
          if (IndexLevels.levelIn(l.points, d) case final v?)
            '${l.label}: ${valueText(v)}'
          else
            '${l.label}: sem dado',
      ].join('\n');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (final l in drawn)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 14, height: 3, color: l.color),
                  const SizedBox(width: 6),
                  Text(l.label, style: theme.textTheme.bodySmall),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: height,
          child: LineChart(
            LineChartData(
              minX: axis.x(first),
              maxX: axis.x(last),
              minY: minY,
              maxY: maxY,
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: scheme.outlineVariant, strokeWidth: 0.5),
              ),
              borderData: FlBorderData(show: false),
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  if (baseLine != null)
                    HorizontalLine(
                      y: baseLine!,
                      color: scheme.outline,
                      strokeWidth: 0.8,
                    ),
                ],
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 56,
                    maxIncluded: false,
                    minIncluded: false,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        Fmt.hideMoney && baseLine == null ? '••••' : compact(v),
                        style: small,
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: axis.interval,
                    minIncluded: false,
                    maxIncluded: false,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                      child: Text(axis.label(v), style: small),
                    ),
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  maxContentWidth: 280,
                  getTooltipColor: (_) => scheme.inverseSurface,
                  getTooltipItems: (spots) => [
                    for (final (i, s) in spots.indexed)
                      i == 0
                          ? LineTooltipItem(
                              tooltip(s.x),
                              TextStyle(
                                color: scheme.onInverseSurface,
                                fontSize: 12,
                              ),
                              textAlign: TextAlign.left,
                            )
                          : null,
                  ],
                ),
              ),
              lineBarsData: [
                for (final l in drawn)
                  LineChartBarData(
                    spots: spots(l),
                    color: l.color,
                    barWidth: l.width,
                    dashArray: l.dash,
                    dotData: const FlDotData(show: false),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Cores das linhas das carteiras na comparação (a primeira é a cor das
/// simulações).
List<Color> hypoPalette(BuildContext context) {
  final base = SemanticColors.of(context).hypothetical;
  final scheme = Theme.of(context).colorScheme;
  return [
    base,
    scheme.primary,
    scheme.tertiary,
    scheme.secondary,
    scheme.error,
  ];
}

/// Linha de rótulo e valor dentro de um cartão.
class LabelValue extends StatelessWidget {
  const LabelValue(this.label, this.value, {this.strong = false, super.key});

  final String label;
  final Widget value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = strong
        ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)
        : theme.textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          DefaultTextStyle.merge(style: style, child: value),
        ],
      ),
    );
  }
}

/// Cartão com título.
class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.title,
    required this.child,
    this.info,
    this.trailing,
    super.key,
  });

  final String title;
  final String? info;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                // O título ocupa o espaço livre, e o botão fica à direita.
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(title, style: theme.textTheme.titleMedium),
                      ),
                      if (info != null) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: info,
                          child: Icon(
                            Icons.info_outline,
                            size: 16,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
