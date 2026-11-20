import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../application/hypothetical/backtest_service.dart';
import '../../../core/money/decimal_math.dart';
import '../../../domain/finance/benchmark.dart';
import '../../../domain/hypothetical/backtest.dart';
import '../../../domain/hypothetical/backtest_benchmarks.dart';
import '../../../domain/hypothetical/hypo_run.dart';
import '../../format/formatters.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/stat_card.dart';
import '../performance/benchmarks_tab.dart';
import 'hypo_widgets.dart';

/// Resultado de um backtest (SPEC §13.3): números, gráficos, decomposição,
/// por ativo, alocação, negociações teóricas, avisos e dados usados.
class BacktestResultView extends StatelessWidget {
  const BacktestResultView({required this.outcome, super.key});

  final BacktestOutcome outcome;

  BacktestResult get r => outcome.result;
  String get currency => outcome.params.baseCurrency;

  String _money(Decimal v) => Fmt.money(v, currency);
  String _symbol(String id) => outcome.assets[id]?.symbol ?? '?';

  /// No máximo ~[max] pontos para desenhar (o último sempre entra).
  static List<T> _thin<T>(List<T> points, {int max = 1200}) {
    if (points.length <= max) return points;
    final step = (points.length / max).ceil();
    return [
      for (var i = 0; i < points.length; i += step) points[i],
      if ((points.length - 1) % step != 0) points.last,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = r.summary;
    return Column(
      key: const Key('backtest-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const HypoTag(),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Backtest de ${Fmt.date(s.start)} a ${Fmt.date(s.end)} '
                '(${s.days} dias), em $currency',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _cards(context),
        const SizedBox(height: 12),
        _wealthChart(context),
        _benchmarks(context),
        _decomposition(context),
        _perAsset(context),
        _allocation(context),
        _trades(context),
        _warnings(context),
        _data(context),
      ],
    );
  }

  Widget _cards(BuildContext context) {
    final s = r.summary;
    final invested = s.initialValue + s.contributions - s.withdrawals;
    final dd = s.drawdown;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        StatCard(
          key: const Key('bt-final'),
          label: 'Patrimônio final',
          value: _money(s.finalValue),
          note: 'em ${Fmt.date(s.end)}, último pregão',
        ),
        StatCard(
          label: 'Dinheiro aplicado',
          value: _money(invested),
          note:
              'capital ${_money(s.initialValue)} + aportes '
              '${_money(s.contributions)} − saques ${_money(s.withdrawals)}',
        ),
        StatCard(
          key: const Key('bt-profit'),
          label: 'Lucro ou prejuízo',
          value: Fmt.signedMoney(s.profit, currency),
          pnl: s.profit,
          note: 'rendimento gerado, sem o dinheiro aplicado',
          info:
              'Patrimônio final − capital − aportes + saques + proventos '
              'retirados.',
        ),
        StatCard(
          key: const Key('bt-twr'),
          label: 'Retorno total (TWR)',
          value: s.twr == null ? null : Fmt.percent(s.twr!),
          pnl: s.twr,
          unavailableReason: 'Sem patrimônio para medir o retorno.',
          note: s.priceReturn == null
              ? 'no período'
              : 'só de preço: ${Fmt.percent(s.priceReturn!)}',
          info:
              'Retorno ponderado pelo tempo: não depende do tamanho dos '
              'aportes e saques. O de preço não conta os proventos.',
        ),
        StatCard(
          label: 'Retorno anualizado',
          value: s.annualized == null ? null : Fmt.percent(s.annualized!),
          unavailableReason: 'Só para períodos de mais de um ano.',
          note: s.cagr == null
              ? 'TWR ao ano'
              : 'TWR ao ano; CAGR do patrimônio ${Fmt.percent(s.cagr!)}',
          info:
              'CAGR: crescimento anual do patrimônio do início ao fim, sem '
              'descontar aportes e saques.',
        ),
        StatCard(
          label: 'TIR (MWR)',
          value: s.mwr == null ? null : '${Fmt.percent(s.mwr!)} a.a.',
          unavailableReason:
              'Sem solução para os fluxos (ou período de um dia).',
          note: 'com o capital, os aportes e os saques nas datas',
        ),
        StatCard(
          label: 'Volatilidade',
          value: s.volatility == null
              ? null
              : '${Fmt.percent(s.volatility!, signed: false)} a.a.',
          unavailableReason: 'Menos de 20 retornos diários.',
          note: 'desvio padrão dos retornos diários, anualizado',
        ),
        StatCard(
          label: 'Queda máxima',
          value: dd == null ? null : Fmt.percent(dd.depth),
          pnl: dd?.depth,
          unavailableReason: 'Menos de dois pregões.',
          note: dd == null || dd.depth == Decimal.zero
              ? 'sem queda no período'
              : 'de ${Fmt.date(dd.peak)} a ${Fmt.date(dd.trough)}; '
                    '${dd.recovery == null ? 'não recuperada' : 'recuperada em ${Fmt.date(dd.recovery!)}'}',
        ),
        StatCard(
          label: 'Proventos',
          value: _money(s.incomeNet),
          note:
              'líquidos; IR do JCP ${_money(s.taxes)}'
              '${s.distributions > Decimal.zero ? '; retirados ${_money(s.distributions)}' : ''}',
        ),
        StatCard(
          label: 'Custos',
          value: _money(s.costs),
          note: '${s.trades} negociações teóricas',
        ),
      ],
    );
  }

  Widget _wealthChart(BuildContext context) {
    final color = SemanticColors.of(context).hypothetical;
    final points = _thin(r.points);
    return SectionCard(
      title: 'Patrimônio e dinheiro aplicado',
      info: 'O dinheiro aplicado aparece separado do rendimento (SPEC §13.3).',
      child: HypoLineChart(
        key: const Key('bt-wealth-chart'),
        valueText: _money,
        lines: [
          ChartLine(
            label: 'Patrimônio (hipotético)',
            points: [for (final p in points) (p.date, p.value)],
            color: color,
            width: 2,
          ),
          ChartLine(
            label: 'Dinheiro aplicado',
            points: [for (final p in points) (p.date, p.invested)],
            color: Theme.of(context).colorScheme.outline,
            dash: const [6, 4],
          ),
        ],
      ),
    );
  }

  Widget _benchmarks(BuildContext context) {
    final theme = Theme.of(context);
    final s = r.summary;
    final color = SemanticColors.of(context).hypothetical;
    final portfolio = _thin(IndexLevels.normalize(r.twrIndex, s.start, s.end));
    final scheme = theme.colorScheme;
    final styles = [
      (scheme.onSurfaceVariant, const [5, 3]),
      (scheme.onSurface.withValues(alpha: 0.8), const [2, 3]),
      (scheme.outline, const [10, 4]),
      (scheme.onSurfaceVariant, const [1, 2]),
      (scheme.outline, const [6, 6]),
    ];
    final available = [
      for (final b in outcome.benchmarks)
        if (b.unavailable == null) b,
    ];
    return SectionCard(
      title: 'Retorno × índices',
      info:
          'Base 100 no primeiro pregão do backtest, na moeda-base. O índice '
          'que para antes do fim (o IPCA no último mês publicado) é '
          'comparado até a data dele.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HypoLineChart(
            key: const Key('bt-bench-chart'),
            baseLine: 100,
            valueText: (v) => Fmt.percent(
              DecimalMath.divide(v, Decimal.fromInt(100)) - Decimal.one,
            ),
            lines: [
              ChartLine(
                label: 'Carteira (TWR)',
                points: portfolio,
                color: color,
                width: 2,
              ),
              for (final (i, b) in available.indexed)
                ChartLine(
                  label: b.index.label,
                  points: _thin(b.base100),
                  color: styles[i % styles.length].$1,
                  dash: styles[i % styles.length].$2,
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (outcome.benchmarks.isEmpty)
            Text(
              'Nenhum índice escolhido para comparar (Editar > Comparar com).',
              style: theme.textTheme.bodySmall,
            ),
          for (final b in outcome.benchmarks) _benchmarkRow(context, b),
        ],
      ),
    );
  }

  Widget _benchmarkRow(BuildContext context, BacktestBenchmark b) {
    final theme = Theme.of(context);
    if (b.unavailable != null) {
      return LabelValue(
        b.index.label,
        UnavailableText(tooltip: b.unavailable!),
      );
    }
    final mine = BacktestBenchmarks.portfolioUntil(r, b.last!);
    final diff = mine == null ? null : mine - b.value!;
    return LabelValue(
      '${b.index.label} (até ${Fmt.date(b.last!)})',
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(Fmt.percent(b.value!)),
          if (diff != null) ...[
            const SizedBox(width: 12),
            PnlText(
              value: diff,
              text:
                  'carteira ${Fmt.signedNumber(diff * Decimal.fromInt(100))} p.p.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }

  Widget _decomposition(BuildContext context) {
    final d = r.decomposition;
    final s = r.summary;
    final change = s.finalValue - s.initialValue;
    return SectionCard(
      title: 'De onde veio o resultado',
      info:
          'Patrimônio final − capital = fluxos + valorização + câmbio + '
          'proventos − custos. Valorização e câmbio somam a variação diária '
          'de cada ativo.',
      child: Column(
        key: const Key('bt-decomposition'),
        children: [
          LabelValue(
            'Aportes − saques − proventos retirados',
            Text(Fmt.signedMoney(d.flows, currency)),
          ),
          LabelValue(
            'Valorização dos ativos',
            Text(Fmt.signedMoney(d.price, currency)),
          ),
          LabelValue('Câmbio', Text(Fmt.signedMoney(d.fx, currency))),
          LabelValue(
            'Proventos (líquidos)',
            Text(Fmt.signedMoney(d.income, currency)),
          ),
          LabelValue('Custos', Text(Fmt.signedMoney(-d.costs, currency))),
          const Divider(),
          LabelValue(
            'Variação do patrimônio',
            Text(Fmt.signedMoney(change, currency)),
            strong: true,
          ),
        ],
      ),
    );
  }

  Widget _perAsset(BuildContext context) {
    final total = r.summary.finalValue;
    return SectionCard(
      title: 'Por ativo',
      child: TableCard(
        child: DataTable(
          key: const Key('bt-assets'),
          columnSpacing: 20,
          columns: const [
            DataColumn(label: Text('Ativo')),
            DataColumn(label: Text('Comprado'), numeric: true),
            DataColumn(label: Text('Vendido'), numeric: true),
            DataColumn(label: Text('Valorização'), numeric: true),
            DataColumn(label: Text('Câmbio'), numeric: true),
            DataColumn(label: Text('Proventos'), numeric: true),
            DataColumn(label: Text('Custos'), numeric: true),
            DataColumn(label: Text('Resultado'), numeric: true),
            DataColumn(label: Text('Valor final'), numeric: true),
            DataColumn(label: Text('Peso'), numeric: true),
          ],
          rows: [
            for (final o in r.assets.values)
              DataRow(
                cells: [
                  DataCell(Text(_symbol(o.assetId))),
                  DataCell(Text(_money(o.bought))),
                  DataCell(Text(_money(o.sold))),
                  DataCell(Text(Fmt.signedMoney(o.priceEffect, currency))),
                  DataCell(Text(Fmt.signedMoney(o.fxEffect, currency))),
                  DataCell(Text(_money(o.incomeNet))),
                  DataCell(Text(_money(o.costs))),
                  DataCell(
                    PnlText(
                      value: o.result,
                      text: Fmt.signedMoney(o.result, currency),
                      singleLine: true,
                    ),
                  ),
                  DataCell(Text(_money(o.finalValue))),
                  DataCell(
                    Text(
                      total > Decimal.zero
                          ? Fmt.percent(
                              DecimalMath.divide(o.finalValue, total),
                              signed: false,
                            )
                          : '—',
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _allocation(BuildContext context) {
    // Um ponto por ano (o último pregão de cada ano) mais o primeiro e o
    // último dia.
    final samples = <AllocationSample>[];
    for (final (i, a) in r.allocation.indexed) {
      final last = i == r.allocation.length - 1;
      final yearEnd = !last && r.allocation[i + 1].date.year != a.date.year;
      if (i == 0 || last || yearEnd) samples.add(a);
    }
    final ids = r.assets.keys.toList();
    String pct(Decimal? v) => v == null ? '—' : Fmt.percent(v, signed: false);
    return SectionCard(
      title: 'Alocação ao longo do tempo',
      info: 'Peso de cada ativo e do caixa no fim de cada ano.',
      child: TableCard(
        child: DataTable(
          key: const Key('bt-allocation'),
          columnSpacing: 20,
          columns: [
            const DataColumn(label: Text('Data')),
            for (final id in ids)
              DataColumn(label: Text(_symbol(id)), numeric: true),
            const DataColumn(label: Text('Caixa'), numeric: true),
          ],
          rows: [
            for (final a in samples)
              DataRow(
                cells: [
                  DataCell(Text(Fmt.date(a.date))),
                  for (final id in ids) DataCell(Text(pct(a.weights[id]))),
                  DataCell(Text(pct(a.cash))),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _trades(BuildContext context) {
    const shown = 300;
    final trades = r.trades;
    return Card(
      child: ExpansionTile(
        key: const Key('bt-trades'),
        title: Text('Negociações teóricas (${trades.length})'),
        subtitle: const Text(
          'Compras e vendas calculadas pela simulação; nunca são ordens '
          'reais.',
        ),
        children: [
          TableCard(
            child: DataTable(
              columnSpacing: 20,
              columns: const [
                DataColumn(label: Text('Data')),
                DataColumn(label: Text('Ativo')),
                DataColumn(label: Text('Operação')),
                DataColumn(label: Text('Quantidade'), numeric: true),
                DataColumn(label: Text('Preço'), numeric: true),
                DataColumn(label: Text('Valor'), numeric: true),
                DataColumn(label: Text('Custo'), numeric: true),
                DataColumn(label: Text('Motivo')),
              ],
              rows: [
                for (final t in trades.take(shown))
                  DataRow(
                    cells: [
                      DataCell(Text(Fmt.date(t.date))),
                      DataCell(Text(_symbol(t.assetId))),
                      DataCell(Text(t.buy ? 'Compra' : 'Venda')),
                      DataCell(Text(Fmt.number(t.quantity))),
                      DataCell(Text(Fmt.unitPrice(t.price, currency))),
                      DataCell(Text(_money(t.value))),
                      DataCell(Text(_money(t.cost))),
                      DataCell(Text(t.reason.label)),
                    ],
                  ),
              ],
            ),
          ),
          if (trades.length > shown)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text('Mostrando as primeiras $shown de ${trades.length}.'),
            ),
        ],
      ),
    );
  }

  Widget _warnings(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Avisos e limitações',
      child: Column(
        key: const Key('bt-warnings'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (r.warnings.isEmpty)
            Text(
              'Nenhuma lacuna nem evento suspeito nos dados usados.',
              style: theme.textTheme.bodySmall,
            ),
          for (final w in r.warnings)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(w.kind.icon, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(w.message)),
                ],
              ),
            ),
          const Divider(),
          for (final line in backtestMethodology)
            Text('• $line', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _data(BuildContext context) {
    final f = outcome.fingerprint;
    String range(DataRange d) => d.first == null
        ? 'nada guardado'
        : '${Fmt.date(d.first!)} a ${Fmt.date(d.last!)} (${d.count})';
    return Card(
      child: ExpansionTile(
        key: const Key('bt-data'),
        title: const Text('Dados usados'),
        subtitle: const Text(
          'Fonte e datas de cada série, guardadas com a execução.',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          for (final MapEntry(key: symbol, value: d) in f.prices.entries)
            LabelValue(
              '$symbol: fechamentos (${d.sources.join(', ')})',
              Text(range(d)),
            ),
          for (final MapEntry(key: symbol, value: d) in f.events.entries)
            LabelValue(
              '$symbol: proventos e eventos'
              '${d.sources.isEmpty ? '' : ' (${d.sources.join(', ')})'}',
              Text(range(d)),
            ),
          for (final MapEntry(key: c, value: d) in f.fx.entries)
            LabelValue('Câmbio $c (PTAX)', Text(range(d))),
          if (f.ipca case final ipca?)
            LabelValue('IPCA (reajuste dos aportes)', Text(range(ipca))),
          for (final MapEntry(key: code, value: d) in f.benchmarks.entries)
            LabelValue('Índice $code', Text(range(d))),
        ],
      ),
    );
  }
}
