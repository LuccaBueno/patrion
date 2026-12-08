import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/finance/business_calendar.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/tax/brl_conversion.dart';
import 'package:patrion/domain/tax/irpf_report.dart';
import 'package:patrion/domain/tax/irpf_rules.dart';
import 'package:patrion/domain/tax/monthly_tax.dart';
import 'package:patrion/domain/tax/tax_settings.dart';

import 'irpf_report_test.dart'
    show accA, accB, accounts, assets, d, institutions, op, resetSeq;

/// Apuração mensal e DARF, cripto e exterior (IR parte B; D-78; FORMULAS
/// §20). Dados fictícios, datas fixas.
const foreignBroker = Institution(
  id: 'inst-us',
  name: 'Broker US',
  kind: InstitutionKind.broker,
  country: 'US',
);
const accUs = Account(
  id: 'conta-us',
  institutionId: 'inst-us',
  name: 'Conta',
  kind: AccountKind.brokerage,
  currency: 'USD',
);

TaxLedgerMonthly ledger(
  List<Operation> ops, {
  int year = 2025,
  TaxSettings settings = const TaxSettings(),
  FxTable? fx,
}) {
  final allAccounts = {...accounts, accUs.id: accUs};
  final allInstitutions = {...institutions, foreignBroker.id: foreignBroker};
  final report = IrpfAnnualReport.compute(
    year: year,
    rules: IrpfRules.forYear(year)!,
    operations: ops,
    assets: assets,
    accounts: allAccounts,
    institutions: allInstitutions,
    fx: fx,
    settings: settings,
  );
  return TaxLedgerMonthly.compute(
    report: report,
    accounts: allAccounts,
    institutions: allInstitutions,
    foreignAssetIds: {'us1'},
    settings: settings,
  );
}

MonthTax month(TaxLedgerMonthly l, int y, int m) =>
    l.months.singleWhere((x) => x.year == y && x.month == m);

void main() {
  setUp(resetSeq);

  test('operações comuns: prejuízo compensa o lucro seguinte; IRRF '
      'calculado; DARF 6015 no último dia útil do mês seguinte', () {
    final l = ledger([
      op(OperationType.buy, '2024-01-02', qty: '5000', price: '10'),
      // Jan: 2.500 a 9,60 = 24.000 de vendas, prejuízo de 1.000.
      op(OperationType.sell, '2025-01-10', qty: '2500', price: '9.6'),
      // Fev: 2.500 a 11,20 = 28.000, lucro de 3.000.
      op(OperationType.sell, '2025-02-10', qty: '2500', price: '11.2'),
    ]);
    final jan = month(l, 2025, 1);
    expect(jan.stockExempt, isFalse);
    expect(jan.buckets[TaxBucket.common]!.lossAfter, d('1000'));
    expect(jan.darf, isNull);
    final feb = month(l, 2025, 2);
    final common = feb.buckets[TaxBucket.common]!;
    expect(common.base, d('2000'));
    expect(feb.tax, d('300'));
    // 0,005% de 28.000 = 1,40 (> R$ 1): retido.
    expect(feb.irrfEstimated, d('1.4'));
    expect(feb.irrfIsEstimate, isTrue);
    expect(feb.darf!.code, '6015');
    expect(feb.darf!.amount, d('297.4'));
    expect(feb.darf!.due, LocalDate(2025, 3, 31));
    // Janeiro: 0,005% de 24.000 = 1,20, sem imposto: fica de saldo.
    expect(jan.irrfAvailable, d('1.2'));
    expect(feb.irrfAvailable, d('2.6'));
  });

  test('prejuízo em mês isento compensa; lucro em mês isento não entra', () {
    final l = ledger([
      op(OperationType.buy, '2024-01-02', qty: '5000', price: '10'),
      // Mar: 1.000 a 9,50 = 9.500 (isento), prejuízo de 500.
      op(OperationType.sell, '2025-03-10', qty: '1000', price: '9.5'),
      // Abr: 1.000 a 15 = 15.000 (isento), lucro de 5.000: fora.
      op(OperationType.sell, '2025-04-10', qty: '1000', price: '15'),
      // Mai: 2.500 a 12 = 30.000, lucro de 5.000; compensa os 500.
      op(OperationType.sell, '2025-05-10', qty: '2500', price: '12'),
    ]);
    expect(month(l, 2025, 3).buckets[TaxBucket.common]!.lossAfter, d('500'));
    final apr = month(l, 2025, 4);
    expect(apr.stockExempt, isTrue);
    expect(apr.exemptGain, d('5000'));
    expect(apr.buckets[TaxBucket.common]!.base, Decimal.zero);
    final may = month(l, 2025, 5);
    expect(may.buckets[TaxBucket.common]!.base, d('4500'));
    expect(may.tax, d('675'));
  });

  test('day trade e FII têm prejuízos e alíquotas próprios', () {
    final l = ledger([
      op(
        OperationType.buy,
        '2024-01-02',
        asset: 'fii1',
        qty: '100',
        price: '100',
      ),
      // Jun: day trade com prejuízo de 1.000.
      op(OperationType.buy, '2025-06-02', qty: '1000', price: '20'),
      op(OperationType.sell, '2025-06-02', qty: '1000', price: '19'),
      // Jun: FII com lucro de 1.000.
      op(
        OperationType.sell,
        '2025-06-03',
        asset: 'fii1',
        qty: '100',
        price: '110',
      ),
      // Jul: day trade com lucro de 1.500: compensa 1.000.
      op(OperationType.buy, '2025-07-01', qty: '1000', price: '20'),
      op(OperationType.sell, '2025-07-01', qty: '1000', price: '21.5'),
    ]);
    final jun = month(l, 2025, 6);
    expect(jun.buckets[TaxBucket.dayTrade]!.lossAfter, d('1000'));
    expect(jun.buckets[TaxBucket.fii]!.base, d('1000'));
    expect(jun.buckets[TaxBucket.fii]!.rate, d('0.2'));
    expect(jun.buckets[TaxBucket.common], isNull);
    final jul = month(l, 2025, 7);
    expect(jul.buckets[TaxBucket.dayTrade]!.base, d('500'));
    expect(jul.tax, d('100'));
    // IRRF de day trade: 1% do lucro do dia na corretora.
    expect(jul.irrfEstimated, d('15'));
    expect(jul.darf!.amount, d('85'));
  });

  test('DARF abaixo de R\$ 10 acumula para o mês seguinte', () {
    final l = ledger([
      op(
        OperationType.buy,
        '2024-01-02',
        asset: 'fii1',
        qty: '1000',
        price: '100',
      ),
      // Ago: FII com lucro de 30 → 6,00 de imposto.
      op(
        OperationType.sell,
        '2025-08-04',
        asset: 'fii1',
        qty: '10',
        price: '103',
      ),
      // Set: mais 30 → 6,00; com os 6,00 de agosto, 12,00.
      op(
        OperationType.sell,
        '2025-09-02',
        asset: 'fii1',
        qty: '10',
        price: '103',
      ),
    ]);
    final aug = month(l, 2025, 8);
    expect(aug.darf, isNull);
    expect(aug.pendingAfter, d('6'));
    final sep = month(l, 2025, 9);
    expect(sep.pendingBefore, d('6'));
    expect(sep.darf!.amount, d('12'));
  });

  test('IRRF lançado substitui o calculado; sobra de dezembro vai para a '
      'declaração e não passa de ano', () {
    final l = ledger([
      op(OperationType.buy, '2024-01-02', qty: '5000', price: '10'),
      op(OperationType.sell, '2025-12-01', qty: '2500', price: '9'),
      op(OperationType.withholding, '2025-12-01', gross: '50'),
    ], year: 2025);
    final dec = month(l, 2025, 12);
    expect(dec.irrfRegistered, d('50'));
    expect(dec.irrfIsEstimate, isFalse);
    expect(dec.irrfUsed, Decimal.zero);
    expect(l.irrfLeftover[2025], d('50'));
  });

  test('prejuízos de antes do app entram pelas configurações', () {
    final l = ledger([
      op(OperationType.buy, '2024-01-02', qty: '5000', price: '10'),
      op(OperationType.sell, '2025-02-10', qty: '2500', price: '11.2'),
    ], settings: TaxSettings(priorLosses: {TaxBucket.common.code: d('1000')}));
    expect(month(l, 2025, 2).buckets[TaxBucket.common]!.base, d('2000'));
  });

  test('cripto no Brasil: isento até R\$ 35 mil no mês; acima, ganho de '
      'capital com DARF 4600', () {
    final l = ledger([
      op(
        OperationType.buy,
        '2024-01-02',
        asset: 'usdt',
        qty: '20000',
        price: '5',
      ),
      // Mar: 6.000 × 5,50 = 33.000 (isento).
      op(
        OperationType.sell,
        '2025-03-10',
        asset: 'usdt',
        qty: '6000',
        price: '5.5',
      ),
      // Abr: 8.000 × 6 = 48.000, ganho de 8.000 → 15% = 1.200.
      op(
        OperationType.sell,
        '2025-04-10',
        asset: 'usdt',
        qty: '8000',
        price: '6',
      ),
    ]);
    expect(month(l, 2025, 3).crypto!.exempt, isTrue);
    expect(month(l, 2025, 3).cryptoDarf, isNull);
    final apr = month(l, 2025, 4);
    expect(apr.crypto!.gain, d('8000'));
    expect(apr.cryptoDarf!.code, '4600');
    expect(apr.cryptoDarf!.amount, d('1200'));
  });

  test('alíquotas progressivas do ganho de capital', () {
    final r = IrpfRules.forYear(2025)!;
    expect(r.capitalGainTax(d('1000')), d('150'));
    // 5 mi × 15% + 1 mi × 17,5%.
    expect(r.capitalGainTax(d('6000000')), d('925000'));
  });

  test('exterior (Lei 14.754): ganhos, perdas e dividendos no ano, 15%, '
      'dedução do imposto pago lá fora e perda levada ao ano seguinte', () {
    final fx = FxTable({
      'USD': [
        PtaxRate(LocalDate(2024, 6, 3), buy: d('5'), sell: d('5')),
        PtaxRate(LocalDate(2025, 3, 3), buy: d('6'), sell: d('6')),
        PtaxRate(LocalDate(2025, 5, 2), buy: d('5'), sell: d('5')),
        PtaxRate(LocalDate(2025, 9, 1), buy: d('4'), sell: d('4')),
      ],
    });
    final l = ledger([
      op(
        OperationType.buy,
        '2024-06-03',
        account: 'conta-us',
        asset: 'us1',
        qty: '10',
        price: '100',
        currency: 'USD',
      ),
      // Mar/2025: 5 a US$ 100 com PTAX 6: ganho de 5 × 100 × (6 − 5) = 500.
      op(
        OperationType.sell,
        '2025-03-03',
        account: 'conta-us',
        asset: 'us1',
        qty: '5',
        price: '100',
        currency: 'USD',
      ),
      // Mai/2025: dividendo de US$ 20 (R$ 100), US$ 6 retidos (R$ 30).
      op(
        OperationType.dividend,
        '2025-05-02',
        account: 'conta-us',
        asset: 'us1',
        gross: '20',
        taxes: '6',
        currency: 'USD',
      ),
      // Set/2025: 5 a US$ 100 com PTAX 4: perda de 500.
      op(
        OperationType.sell,
        '2025-09-01',
        account: 'conta-us',
        asset: 'us1',
        qty: '5',
        price: '100',
        currency: 'USD',
      ),
    ], fx: fx);
    final y = l.foreign.singleWhere((f) => f.year == 2025);
    expect(y.gains, d('500'));
    expect(y.losses, d('500'));
    expect(y.income, d('100'));
    expect(y.net, d('100'));
    expect(y.tax, d('15'));
    expect(y.foreignTax, d('30'));
    expect(y.credit, d('15'));
    expect(y.due, Decimal.zero);
    // Nada disso entra no DARF mensal.
    expect(l.darfs(), isEmpty);
  });

  test('vencimento: último dia útil do mês seguinte, sem o 31/12', () {
    final cal = BusinessCalendar.brazil;
    expect(TaxLedgerMonthly.dueDate(2025, 2, cal), LocalDate(2025, 3, 31));
    // Novembro/2025 vence em dezembro: 31/12 (quarta) não conta.
    expect(TaxLedgerMonthly.dueDate(2025, 11, cal), LocalDate(2025, 12, 30));
    // Agosto/2025 vence em setembro: 30/09 (terça).
    expect(TaxLedgerMonthly.dueDate(2025, 8, cal), LocalDate(2025, 9, 30));
    expect(accA, isNotEmpty);
  });

  group('ajustes do IR (D-82)', () {
    test(
      'IRRF de 0,005%: o mínimo de R\$ 1,00 vale para a soma do mês '
      'em cada corretora (Lei 11.033, art. 2º, §§ 4º a 6º), não por venda',
      () {
        final l = ledger([
          op(OperationType.buy, '2024-01-02', qty: '10000', price: '10'),
          op(
            OperationType.buy,
            '2024-01-02',
            account: accB,
            qty: '5000',
            price: '10',
          ),
          // Jan: duas vendas de 12.000 no mesmo dia (0,60 + 0,60 = 1,20).
          op(OperationType.sell, '2025-01-10', qty: '1200', price: '10'),
          op(OperationType.sell, '2025-01-10', qty: '1200', price: '10'),
          // Fev: 12.000 em dois dias do mês, mesma corretora: soma 1,20.
          op(OperationType.sell, '2025-02-10', qty: '1200', price: '10'),
          op(OperationType.sell, '2025-02-20', qty: '1200', price: '10'),
          // Mar: 12.000 em cada corretora: 0,60 em cada, dispensados.
          op(OperationType.sell, '2025-03-10', qty: '1200', price: '10'),
          op(
            OperationType.sell,
            '2025-03-10',
            account: accB,
            qty: '1200',
            price: '10',
          ),
          // Abr: uma só venda de 12.000: 0,60, dispensado.
          op(OperationType.sell, '2025-04-10', qty: '1200', price: '10'),
        ]);
        expect(month(l, 2025, 1).irrfEstimated, d('1.2'));
        expect(month(l, 2025, 2).irrfEstimated, d('1.2'));
        expect(month(l, 2025, 3).irrfEstimated, Decimal.zero);
        expect(month(l, 2025, 4).irrfEstimated, Decimal.zero);
      },
    );

    test('isenção de R\$ 20 mil só para ações: ETF, BDR e FII não contam no '
        'limite nem ficam isentos', () {
      final l = ledger([
        op(OperationType.buy, '2024-01-02', qty: '1000', price: '10'),
        for (final a in ['etf1', 'bdr1', 'fii1'])
          op(
            OperationType.buy,
            '2024-01-02',
            asset: a,
            qty: '1000',
            price: '10',
          ),
        // Jun: ETF, BDR e FII com 3.000 de vendas cada (lucro de 1.000):
        // bem abaixo de R$ 20 mil, mas nada isento.
        for (final a in ['etf1', 'bdr1', 'fii1'])
          op(
            OperationType.sell,
            '2025-06-10',
            asset: a,
            qty: '200',
            price: '15',
          ),
        // Jul: ações com 15.000 (isento, lucro de 5.000) e mais 15.000 de
        // ETF: o ETF não soma no limite e é tributado.
        op(OperationType.sell, '2025-07-10', qty: '1000', price: '15'),
        op(
          OperationType.sell,
          '2025-07-10',
          asset: 'etf1',
          qty: '800',
          price: '18.75',
        ),
      ]);
      final jun = month(l, 2025, 6);
      expect(jun.stockSales, Decimal.zero);
      expect(jun.stockExempt, isFalse);
      expect(jun.exemptGain, Decimal.zero);
      expect(jun.buckets[TaxBucket.common]!.base, d('2000'));
      expect(jun.buckets[TaxBucket.fii]!.base, d('1000'));
      expect(jun.tax, d('500'));
      final jul = month(l, 2025, 7);
      expect(jul.stockSales, d('15000'));
      expect(jul.stockExempt, isTrue);
      expect(jul.exemptGain, d('5000'));
      // ETF: 800 × (18,75 − 10) = 7.000, a 15%.
      expect(jul.buckets[TaxBucket.common]!.base, d('7000'));
      expect(jul.tax, d('1050'));
    });

    test('exterior: só o imposto de países com acordo ou reciprocidade '
        'marcados é deduzido (EUA marcado por padrão)', () {
      final fx = FxTable({
        'USD': [
          PtaxRate(LocalDate(2024, 6, 3), buy: d('5'), sell: d('5')),
          PtaxRate(LocalDate(2025, 3, 3), buy: d('6'), sell: d('6')),
          PtaxRate(LocalDate(2025, 5, 2), buy: d('5'), sell: d('5')),
        ],
      });
      List<Operation> ops() {
        resetSeq();
        return [
          op(
            OperationType.buy,
            '2024-06-03',
            account: 'conta-us',
            asset: 'us1',
            qty: '10',
            price: '100',
            currency: 'USD',
          ),
          // Ganho de 10 × 100 × (6 − 5) = 1.000.
          op(
            OperationType.sell,
            '2025-03-03',
            account: 'conta-us',
            asset: 'us1',
            qty: '10',
            price: '100',
            currency: 'USD',
          ),
          // Dividendo de US$ 20 (R$ 100), US$ 6 retidos (R$ 30).
          op(
            OperationType.dividend,
            '2025-05-02',
            account: 'conta-us',
            asset: 'us1',
            gross: '20',
            taxes: '6',
            currency: 'USD',
          ),
        ];
      }

      expect(const TaxSettings().creditCountries, {'US'});
      final withUs = ledger(ops(), fx: fx).foreign.single;
      expect(withUs.tax, d('165'));
      expect(withUs.foreignTaxByCountry, {'US': d('30')});
      expect(withUs.creditableTax, d('30'));
      expect(withUs.credit, d('30'));
      expect(withUs.due, d('135'));

      final none = ledger(
        ops(),
        fx: fx,
        settings: const TaxSettings(creditCountries: {}),
      ).foreign.single;
      expect(none.foreignTax, d('30'));
      expect(none.nonCreditableTax, d('30'));
      expect(none.credit, Decimal.zero);
      expect(none.due, d('165'));
    });

    test(
      'países marcados vão no JSON; configuração antiga fica com os EUA',
      () {
        expect(TaxSettings.fromJson(const {}).creditCountries, {'US'});
        expect(
          TaxSettings.fromJson(
            const TaxSettings(creditCountries: {'us', 'IE'}).toJson(),
          ).creditCountries,
          {'IE', 'US'},
        );
        final json = const TaxSettings(creditCountries: {'IE', 'US'}).toJson();
        expect(json['credit_countries'], ['IE', 'US']);
        expect(
          TaxSettings.fromJson(const TaxSettings(creditCountries: {}).toJson())
              .creditCountries,
          isEmpty,
        );
      },
    );

    test('saldo de IRRF não compensado para a declaração anual', () {
      final l = ledger([
        op(OperationType.buy, '2024-01-02', qty: '5000', price: '10'),
        op(OperationType.sell, '2025-02-10', qty: '2500', price: '11.2'),
        op(OperationType.sell, '2025-12-01', qty: '2500', price: '9'),
        op(OperationType.withholding, '2025-12-01', gross: '50'),
      ]);
      final y = IrrfYear.of(l, 2025);
      // Fev: 1,40 calculado e descontado do DARF; Dez: 50 lançado, sem
      // imposto no mês.
      expect(y.months, [(2, d('1.4'), true), (12, d('50'), false)]);
      expect(y.total, d('51.4'));
      expect(y.used, d('1.4'));
      expect(y.leftover, d('50'));
    });
  });
}
