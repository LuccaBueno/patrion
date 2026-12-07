import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/tax/brl_conversion.dart';
import 'package:patrion/domain/tax/irpf_report.dart';
import 'package:patrion/domain/tax/irpf_rules.dart';

import 'irpf_report_test.dart'
    show accounts, assets, d, institutions, op, resetSeq;

/// Conversão pela PTAX de venda da data de cada fato (D-75; FORMULAS
/// §19.4). Cotações fictícias.
FxTable fx(Map<String, (String, String)> byDate) => FxTable({
  'USD': [
    for (final MapEntry(key: date, value: (buy, sell)) in byDate.entries)
      PtaxRate(LocalDate.parse(date), buy: d(buy), sell: d(sell)),
  ],
});

IrpfAnnualReport report(List<dynamic> ops, FxTable table) =>
    IrpfAnnualReport.compute(
      year: 2025,
      rules: IrpfRules.forYear(2025)!,
      operations: ops.cast(),
      assets: assets,
      accounts: accounts,
      institutions: institutions,
      fx: table,
    );

void main() {
  setUp(resetSeq);

  test('custo em reais pela PTAX de venda de cada compra, com o valor em '
      'US\$ junto', () {
    final table = fx({
      '2024-06-03': ('4.90', '5.00'),
      '2025-01-02': ('5.90', '6.00'),
    });
    final r = report([
      op(
        OperationType.buy,
        '2024-06-03',
        asset: 'us1',
        qty: '1',
        price: '100',
        currency: 'USD',
      ),
      op(
        OperationType.buy,
        '2025-01-02',
        asset: 'us1',
        qty: '1',
        price: '110',
        currency: 'USD',
      ),
    ], table);
    final b = r.assets.single;
    expect(b.currency, 'BRL');
    expect(b.costBefore, d('500'));
    // 100 × 5,00 + 110 × 6,00.
    expect(b.cost, d('1160'));
    expect(b.original!.currency, 'USD');
    expect(b.original!.costBefore, d('100'));
    expect(b.original!.cost, d('210'));
    expect(b.fxMissing, isFalse);
    expect(b.warnings, isEmpty);
    expect(b.description, contains('US\$ 210,00, convertido pela PTAX'));
    expect(b.description, contains('02/01/2025: US\$ 110,00 a 6'));
    expect(r.missingFx, isEmpty);
  });

  test('venda: o ganho em reais inclui a variação cambial', () {
    final r = report([
      op(
        OperationType.buy,
        '2024-06-03',
        asset: 'us1',
        qty: '1',
        price: '100',
        currency: 'USD',
      ),
      op(
        OperationType.sell,
        '2025-03-03',
        asset: 'us1',
        qty: '1',
        price: '100',
        currency: 'USD',
      ),
    ], fx({'2024-06-03': ('4.90', '5.00'), '2025-03-03': ('5.90', '6.00')}));
    final sale = r.realized.single;
    expect(sale.currency, 'BRL');
    expect(sale.proceeds, d('600'));
    expect(sale.cost, d('500'));
    expect(sale.result, d('100'));
  });

  test('fim de semana usa a PTAX do último dia útil; sem cotação, fica na '
      'moeda original', () {
    final table = fx({'2025-01-03': ('5.90', '6.00')});
    // Sábado, 04/01/2025: vale a de sexta.
    expect(table.on('USD', LocalDate(2025, 1, 4))!.date, LocalDate(2025, 1, 3));
    expect(table.on('USD', LocalDate(2025, 1, 20)), isNull);
    final r = report([
      op(
        OperationType.buy,
        '2025-01-04',
        asset: 'us1',
        qty: '1',
        price: '100',
        currency: 'USD',
      ),
      op(
        OperationType.buy,
        '2025-02-10',
        asset: 'us1',
        qty: '1',
        price: '100',
        currency: 'USD',
      ),
    ], table);
    final b = r.assets.single;
    expect(b.fxMissing, isTrue);
    expect(b.currency, 'USD');
    expect(b.cost, d('200'));
    expect(r.missingFx, {'USD': LocalDate(2025, 2, 10)});
  });

  test('dividendo do exterior: bruto pela PTAX de venda e imposto retido '
      'pela de compra', () {
    final r = report([
      op(
        OperationType.buy,
        '2024-06-03',
        asset: 'us1',
        qty: '1',
        price: '100',
        currency: 'USD',
      ),
      op(
        OperationType.dividend,
        '2025-05-02',
        asset: 'us1',
        gross: '10',
        taxes: '3',
        currency: 'USD',
      ),
    ], fx({'2024-06-03': ('4.90', '5.00'), '2025-05-02': ('5.80', '6.00')}));
    final line = r.income.single;
    expect(line.treatment, IncomeTreatment.foreign);
    expect(line.currency, 'BRL');
    expect(line.gross, d('60'));
    expect(line.withheld, d('17.4'));
  });
}
