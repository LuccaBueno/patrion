import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/tax/darf_payments.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/tax/irpf_report.dart';
import '../../../domain/tax/monthly_tax.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

/// Imposto → Apuração mensal (IR parte B; FORMULAS §20; D-78 e D-79):
/// DARFs do ano com o histórico "pago/não pago", a apuração por mês e
/// grupo, o IRRF e a cripto no Brasil.
class TaxMonthlyTab extends ConsumerWidget {
  const TaxMonthlyTab({required this.year, super.key});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(taxMonthlyProvider(year));
    final paid = ref.watch(darfPaidProvider).value ?? const {};
    final today = LocalDate.fromDateTime(ref.watch(wallClockProvider).now());
    return AsyncBody(
      value: value,
      builder: (ledger) {
        if (ledger == null) return const SizedBox.shrink();
        final months = ledger.ofYear(year).toList();
        final darfs = [
          for (final m in months) ...[?m.darf, ?m.cryptoDarf],
        ];
        final theme = Theme.of(context);
        final muted = theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
        final december = months.where((m) => m.month == 12).firstOrNull;
        final leftover = ledger.irrfLeftover[year] ?? Decimal.zero;
        return ListView(
          key: const Key('tax-monthly'),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Text(
              'Ações (comum), ETF e BDR a 15%; day trade a 20%; FII a 20%, '
              'cada grupo com os seus prejuízos. Cripto no Brasil acima de '
              'R\$ 35 mil de vendas no mês: ganho de capital (DARF 4600). '
              'Exterior: ajuste anual (aba Exterior).',
              style: muted,
            ),
            const SizedBox(height: 12),
            Text('DARFs de $year', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            if (darfs.isEmpty)
              Text(
                'Nenhum DARF no ano (sem imposto ou abaixo de R\$ 10,00).',
                style: muted,
              )
            else
              TableCard(
                child: DataTable(
                  key: const Key('tax-darfs'),
                  columns: const [
                    DataColumn(label: Text('Período')),
                    DataColumn(label: Text('Código')),
                    DataColumn(label: Text('Vencimento')),
                    DataColumn(label: Text('Valor'), numeric: true),
                    DataColumn(label: Text('Situação')),
                    DataColumn(label: Text('')),
                  ],
                  rows: [
                    for (final d in darfs)
                      _darfRow(context, ref, d, paid[d.key], today),
                  ],
                ),
              ),
            if (leftover > Decimal.zero) ...[
              const SizedBox(height: 8),
              Text(
                'IRRF não compensado até dezembro: '
                '${Fmt.money(leftover, 'BRL')}. Ele não passa para o ano '
                'seguinte; veja a aba Renda variável para a declaração.',
                key: const Key('tax-irrf-leftover'),
                style: muted,
              ),
            ],
            const SizedBox(height: 16),
            Text('Apuração por mês', style: theme.textTheme.titleMedium),
            Text(
              'Resultado e base de cálculo por grupo; IRRF lançado ou, sem '
              'lançamento, calculado (*).',
              style: muted,
            ),
            const SizedBox(height: 4),
            if (months.isEmpty)
              Text('Nenhuma venda de renda variável no ano.', style: muted)
            else
              TableCard(
                child: DataTable(
                  key: const Key('tax-months-b'),
                  columns: const [
                    DataColumn(label: Text('Mês')),
                    DataColumn(label: Text('Comum'), numeric: true),
                    DataColumn(label: Text('Day trade'), numeric: true),
                    DataColumn(label: Text('FII'), numeric: true),
                    DataColumn(label: Text('Imposto'), numeric: true),
                    DataColumn(label: Text('IRRF'), numeric: true),
                    DataColumn(label: Text('Acumulado'), numeric: true),
                    DataColumn(label: Text('DARF'), numeric: true),
                  ],
                  rows: [for (final m in months) _monthRow(m)],
                ),
              ),
            if (december != null) ...[
              const SizedBox(height: 8),
              Text(
                'Prejuízos a compensar em 31/12/$year: '
                '${[for (final b in TaxBucket.monthly) '${b.label} ${Fmt.money(december.buckets[b]?.lossAfter ?? Decimal.zero, 'BRL')}'].join(' · ')}. '
                'Prejuízos de antes das operações lançadas: Configurações '
                'do IR.',
                key: const Key('tax-losses'),
                style: muted,
              ),
            ],
            if (months.any((m) => m.crypto != null)) ...[
              const SizedBox(height: 16),
              Text('Cripto no Brasil', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              TableCard(
                child: DataTable(
                  key: const Key('tax-crypto'),
                  columns: const [
                    DataColumn(label: Text('Mês')),
                    DataColumn(label: Text('Vendas'), numeric: true),
                    DataColumn(label: Text('Ganho'), numeric: true),
                    DataColumn(label: Text('Isento')),
                    DataColumn(label: Text('Imposto'), numeric: true),
                  ],
                  rows: [
                    for (final m in months)
                      if (m.crypto case final c?)
                        DataRow(
                          cells: [
                            DataCell(Text(_period(m.year, m.month))),
                            DataCell(Text(Fmt.money(c.sales, 'BRL'))),
                            DataCell(Text(Fmt.money(c.gain, 'BRL'))),
                            DataCell(Text(c.exempt ? 'Sim' : 'Não')),
                            DataCell(Text(Fmt.money(c.tax, 'BRL'))),
                          ],
                        ),
                  ],
                ),
              ),
            ],
            if (months.any((m) => !m.rulesConfirmed)) ...[
              const SizedBox(height: 8),
              Text(
                'Meses de anos sem regras conferidas na tabela usam as do '
                'ano conferido mais recente.',
                style: muted,
              ),
            ],
          ],
        );
      },
    );
  }

  static String _period(int year, int month) =>
      '${month.toString().padLeft(2, '0')}/$year';

  DataRow _monthRow(MonthTax m) {
    String cell(TaxBucket b) {
      final x = m.buckets[b];
      if (x == null) return '—';
      final base = x.base > Decimal.zero
          ? ' (base ${Fmt.money(x.base, 'BRL')})'
          : '';
      return '${Fmt.signedMoney(x.result, 'BRL')}$base';
    }

    return DataRow(
      cells: [
        DataCell(
          Text(
            '${_period(m.year, m.month)}'
            '${m.stockExempt ? ' · ações isentas' : ''}',
          ),
        ),
        DataCell(Text(cell(TaxBucket.common))),
        DataCell(Text(cell(TaxBucket.dayTrade))),
        DataCell(Text(cell(TaxBucket.fii))),
        DataCell(Text(Fmt.money(m.tax, 'BRL'))),
        DataCell(
          Text(
            '${Fmt.money(m.irrfOfMonth, 'BRL')}'
            '${m.irrfIsEstimate && m.irrfEstimated > Decimal.zero ? '*' : ''}',
          ),
        ),
        DataCell(Text(Fmt.money(m.pendingAfter, 'BRL'))),
        DataCell(Text(m.darf == null ? '—' : Fmt.money(m.darf!.amount, 'BRL'))),
      ],
    );
  }

  DataRow _darfRow(
    BuildContext context,
    WidgetRef ref,
    Darf d,
    DarfPayment? payment,
    LocalDate today,
  ) {
    final late = payment == null && today.isAfter(d.due);
    final status = payment != null
        ? 'Pago em ${Fmt.date(payment.paidOn)}'
        : late
        ? 'Vencido: com multa e juros (Sicalc)'
        : 'Não pago';
    final text =
        'DARF\nCódigo da receita: ${d.code}\n'
        'Período de apuração: ${Fmt.date(LocalDate(d.year, d.month, 1).addMonths(1).addDays(-1))}\n'
        'Vencimento: ${Fmt.date(d.due)}\n'
        'Valor do principal: ${TaxText.amount(d.amount)}';
    return DataRow(
      key: ValueKey('tax-darf-${d.key}'),
      cells: [
        DataCell(Text(_period(d.year, d.month))),
        DataCell(Text(d.code)),
        DataCell(Text(Fmt.date(d.due))),
        DataCell(Text(Fmt.money(d.amount, 'BRL'))),
        DataCell(Text(status, key: Key('tax-darf-status-${d.key}'))),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Copiar',
                icon: const Icon(Icons.copy_outlined, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: text));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Copiado.')));
                },
              ),
              if (payment == null)
                TextButton(
                  key: Key('tax-darf-pay-${d.key}'),
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => _PayDialog(darf: d, today: today),
                  ),
                  child: const Text('Marcar pago'),
                )
              else
                TextButton(
                  key: Key('tax-darf-unpay-${d.key}'),
                  onPressed: () =>
                      ref.read(darfPaymentsProvider).markUnpaid(d.key),
                  child: const Text('Desmarcar'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PayDialog extends ConsumerStatefulWidget {
  const _PayDialog({required this.darf, required this.today});

  final Darf darf;
  final LocalDate today;

  @override
  ConsumerState<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends ConsumerState<_PayDialog> {
  final _form = GlobalKey<FormState>();
  late final _date = TextEditingController(
    text: Fmt.date(
      widget.today.isAfter(widget.darf.due) ? widget.darf.due : widget.today,
    ),
  );
  late final _amount = TextEditingController(
    text: Fmt.number(widget.darf.amount),
  );
  bool _saving = false;

  @override
  void dispose() {
    _date.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    await ref
        .read(darfPaymentsProvider)
        .markPaid(
          widget.darf.key,
          DarfPayment(
            paidOn: Fmt.parseDate(_date.text.trim()),
            amount: Fmt.parseDecimal(_amount.text.trim())!,
          ),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title:
        'DARF ${widget.darf.code} de ${TaxMonthlyTab._period(widget.darf.year, widget.darf.month)}',
    formKey: _form,
    width: 420,
    saving: _saving,
    onSave: _save,
    children: [
      TextFormField(
        key: const Key('tax-pay-date'),
        controller: _date,
        decoration: const InputDecoration(labelText: 'Pago em (dd/mm/aaaa)'),
        validator: (v) {
          try {
            Fmt.parseDate((v ?? '').trim());
            return null;
          } on Object {
            return 'Data inválida';
          }
        },
      ),
      TextFormField(
        key: const Key('tax-pay-amount'),
        controller: _amount,
        decoration: const InputDecoration(
          labelText: 'Valor pago (R\$)',
          helperText: 'Com multa e juros, se pagou atrasado',
        ),
        validator: (v) {
          final value = Fmt.parseDecimal((v ?? '').trim());
          return value == null || value <= Decimal.zero
              ? 'Valor inválido'
              : null;
        },
      ),
    ],
  );
}

/// Imposto → Exterior (Lei 14.754/2023; FORMULAS §20.4): o ajuste anual
/// das aplicações no exterior.
class TaxForeignTab extends ConsumerWidget {
  const TaxForeignTab({required this.year, super.key});

  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(taxMonthlyProvider(year));
    return AsyncBody(
      value: value,
      builder: (ledger) {
        final theme = Theme.of(context);
        final muted = theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
        final y = ledger?.foreign.where((f) => f.year == year).firstOrNull;
        Widget line(String label, String value, [String? key]) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              Expanded(child: Text(label)),
              Text(value, key: key == null ? null : Key(key)),
            ],
          ),
        );
        return ListView(
          key: const Key('tax-foreign'),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Text(
              'Aplicações no exterior (ações, ETFs, REITs e cripto em exchange '
              'de fora): ganhos e perdas nas vendas, com a variação cambial, '
              'e os dividendos, em reais pela PTAX de venda de cada data. '
              'Tributação de 15% no ajuste anual, sem isenção; as perdas '
              'compensam no ano e nos anos seguintes (Lei 14.754/2023). '
              'Informe no quadro "Aplicação Financeira" de cada bem.',
              style: muted,
            ),
            const SizedBox(height: 12),
            if (y == null)
              const MessageCard(
                key: Key('tax-foreign-empty'),
                icon: Icons.info_outline,
                title: 'Nada no exterior neste ano',
                message:
                    'Vendas e proventos de ativos do exterior aparecem aqui.',
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ajuste anual de $year',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        line('Ganhos nas vendas', Fmt.money(y.gains, 'BRL')),
                        line('Perdas nas vendas', Fmt.money(y.losses, 'BRL')),
                        line(
                          'Dividendos e rendimentos',
                          Fmt.money(y.income, 'BRL'),
                        ),
                        line('Resultado do ano', Fmt.signedMoney(y.net, 'BRL')),
                        line(
                          'Perdas de anos anteriores',
                          Fmt.money(y.lossBefore, 'BRL'),
                        ),
                        line('Base de cálculo', Fmt.money(y.base, 'BRL')),
                        line(
                          'Imposto (${Fmt.percent(y.rate, signed: false)})',
                          Fmt.money(y.tax, 'BRL'),
                          'tax-foreign-tax',
                        ),
                        line(
                          'Imposto pago no exterior',
                          Fmt.money(y.foreignTax, 'BRL'),
                        ),
                        if (y.nonCreditableTax > Decimal.zero) ...[
                          line(
                            '  De países com acordo ou reciprocidade',
                            Fmt.money(y.creditableTax, 'BRL'),
                          ),
                          line(
                            '  De outros países (sem dedução)',
                            Fmt.money(y.nonCreditableTax, 'BRL'),
                            'tax-foreign-noncreditable',
                          ),
                        ],
                        line(
                          'Dedução (até o imposto)',
                          Fmt.money(y.credit, 'BRL'),
                          'tax-foreign-credit',
                        ),
                        const Divider(),
                        line(
                          'Imposto estimado na declaração',
                          Fmt.money(y.due, 'BRL'),
                          'tax-foreign-due',
                        ),
                        line(
                          'Perdas para os anos seguintes',
                          Fmt.money(y.lossAfter, 'BRL'),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Só o imposto pago em países com acordo ou '
                          'reciprocidade é deduzido (art. 4º). Marcados nas '
                          'Configurações do IR: '
                          '${(y.creditCountries.toList()..sort()).join(', ')}'
                          '${y.foreignTaxByCountry.keys.any((c) => !y.creditCountries.contains(c)) ? '. Sem dedução: ${(y.foreignTaxByCountry.keys.where((c) => !y.creditCountries.contains(c)).toList()..sort()).join(', ')}' : ''}. '
                          'O valor é pago com o imposto da declaração, não '
                          'por DARF mensal.',
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
