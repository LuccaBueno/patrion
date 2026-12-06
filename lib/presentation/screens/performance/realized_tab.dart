import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../application/portfolio/portfolio_query.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/tax/realized_report.dart';
import '../../format/formatters.dart';
import '../../widgets/common.dart';

/// Como o lucro realizado é somado (I-3).
enum RealizedView {
  /// Preço médio único por ativo, somando todas as corretoras (IR).
  taxpayer('Por CPF (IR)'),

  /// Cada corretora com o seu preço médio.
  account('Por corretora');

  const RealizedView(this.label);

  final String label;
}

/// Painel → Realizado (I-3; `docs/FORMULAS.md` §1.6): o lucro realizado e
/// o day trade somados por CPF, com o preço médio único por ativo, ou por
/// corretora; por mês e por ativo ou conta.
class RealizedTab extends StatefulWidget {
  const RealizedTab({required this.snap, super.key});

  final PortfolioSnapshot snap;

  @override
  State<RealizedTab> createState() => _RealizedTabState();
}

class _RealizedTabState extends State<RealizedTab> {
  RealizedView _view = RealizedView.taxpayer;

  /// Ano escolhido; nulo = desde o início.
  int? _year;

  @override
  Widget build(BuildContext context) {
    final snap = widget.snap;
    final all = _view == RealizedView.taxpayer
        ? snap.taxLedger.realizations
        : snap.state.realizations;
    final years = {for (final r in all) r.date.year}.toList()
      ..sort((a, b) => b.compareTo(a));
    final year = years.contains(_year) ? _year : null;
    final selected = year == null
        ? all
        : RealizedReport.within(
            all,
            from: LocalDate(year, 1, 1),
            to: LocalDate(year, 12, 31),
          ).toList();
    final totals = RealizedReport.byCurrency(selected);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return ListView(
      key: const Key('realized-tab'),
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<RealizedView>(
              key: const Key('realized-view'),
              segments: [
                for (final v in RealizedView.values)
                  ButtonSegment(
                    value: v,
                    label: Text(v.label, key: Key('realized-view-${v.name}')),
                  ),
              ],
              selected: {_view},
              onSelectionChanged: (s) => setState(() => _view = s.single),
            ),
            DropdownButton<int?>(
              key: const Key('realized-year'),
              value: year,
              items: [
                const DropdownMenuItem(child: Text('Desde o início')),
                for (final y in years)
                  DropdownMenuItem(value: y, child: Text('$y')),
              ],
              onChanged: (y) => setState(() => _year = y),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _view == RealizedView.taxpayer
              ? 'Cada ativo de renda variável e cripto tem um único preço '
                    'médio, somando todas as corretoras, como na apuração do '
                    'IR. O day trade é a compra e a venda do mesmo ativo, no '
                    'mesmo dia, na mesma corretora, e não muda o preço médio. '
                    'Renda fixa continua por conta. Auxílio ao preenchimento, '
                    'não orientação fiscal: sem isenções, alíquotas nem '
                    'compensação de prejuízos.'
              : 'Cada corretora com o seu próprio preço médio: o lucro '
                    'realizado que aparece na Carteira e no Painel.',
          style: muted,
        ),
        const SizedBox(height: 12),
        if (selected.isEmpty)
          const MessageCard(
            key: Key('realized-empty'),
            icon: Icons.info_outline,
            title: 'Nenhum resultado realizado',
            message:
                'Vendas, resgates, amortizações e vencimentos aparecem aqui.',
          )
        else ...[
          for (final MapEntry(key: currency, value: t) in totals.entries)
            _TotalsCard(currency: currency, totals: t),
          _Table(
            key: const Key('realized-months'),
            title: 'Por mês',
            firstColumn: 'Mês',
            rows: RealizedReport.byMonth(selected).reversed.toList(),
            label: (key) => '${key.substring(5)}/${key.substring(0, 4)}',
          ),
          if (_view == RealizedView.account)
            _Table(
              key: const Key('realized-accounts'),
              title: 'Por corretora',
              firstColumn: 'Conta',
              rows: RealizedReport.byAccount(selected),
              label: snap.accountLabel,
            ),
          _Table(
            key: const Key('realized-assets'),
            title: 'Por ativo',
            firstColumn: 'Ativo',
            rows: RealizedReport.byAsset(selected),
            label: (id) => snap.assets[id]?.symbol ?? '—',
            average: _view == RealizedView.taxpayer
                ? (id) => snap.taxLedger.averagePrice(id)
                : null,
          ),
        ],
      ],
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.currency, required this.totals});

  final String currency;
  final RealizedTotals totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget figure(String label, Decimal value, String key) => Padding(
      padding: const EdgeInsets.only(right: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: muted),
          PnlText(
            key: Key(key),
            value: value,
            text: Fmt.signedMoney(value, currency),
            style: theme.textTheme.titleMedium,
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          runSpacing: 8,
          children: [
            figure(
              'Lucro realizado ($currency)',
              totals.total,
              'realized-total-$currency',
            ),
            figure(
              'Operações comuns',
              totals.swing,
              'realized-swing-$currency',
            ),
            figure('Day trade', totals.dayTrade, 'realized-daytrade-$currency'),
          ],
        ),
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({
    required this.title,
    required this.firstColumn,
    required this.rows,
    required this.label,
    this.average,
    super.key,
  });

  final String title;
  final String firstColumn;
  final List<RealizedRow> rows;
  final String Function(String key) label;

  /// Preço médio por CPF do ativo (só na visão por CPF).
  final Decimal? Function(String assetId)? average;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    DataCell money(Decimal v, String currency) => DataCell(
      PnlText(value: v, text: Fmt.signedMoney(v, currency), singleLine: true),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          TableCard(
            child: DataTable(
              columns: [
                DataColumn(label: Text(firstColumn)),
                if (average != null)
                  const DataColumn(
                    label: Text('Preço médio (CPF)'),
                    numeric: true,
                  ),
                const DataColumn(label: Text('Vendido'), numeric: true),
                const DataColumn(
                  label: Text('Operações comuns'),
                  numeric: true,
                ),
                const DataColumn(label: Text('Day trade'), numeric: true),
                const DataColumn(label: Text('Total'), numeric: true),
              ],
              rows: [
                for (final r in rows)
                  DataRow(
                    cells: [
                      DataCell(Text(label(r.key))),
                      if (average != null)
                        DataCell(
                          Text(switch (average!(r.key)) {
                            final a? => Fmt.unitPrice(a, r.currency),
                            null => '—',
                          }),
                        ),
                      DataCell(Text(Fmt.money(r.totals.proceeds, r.currency))),
                      money(r.totals.swing, r.currency),
                      money(r.totals.dayTrade, r.currency),
                      money(r.totals.total, r.currency),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lucro realizado por CPF de um ativo e o preço médio único, para a
/// página do ativo.
({Decimal realized, Decimal dayTrade, Decimal? average}) taxpayerFigures(
  PortfolioSnapshot snap,
  String assetId,
) {
  final rows = snap.taxLedger.realizations.where((r) => r.assetId == assetId);
  var realized = Decimal.zero;
  var dayTrade = Decimal.zero;
  for (final r in rows) {
    realized += r.result;
    if (r.dayTrade) dayTrade += r.result;
  }
  return (
    realized: realized,
    dayTrade: dayTrade,
    average: snap.taxLedger.averagePrice(assetId),
  );
}
