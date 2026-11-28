import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/errors/app_error.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/simulators/annuity.dart';
import 'package:patrion/domain/simulators/comparator.dart';
import 'package:patrion/domain/simulators/compound_interest.dart';
import 'package:patrion/domain/simulators/goal.dart';
import 'package:patrion/domain/simulators/retirement.dart';

Decimal d(String v) => Decimal.parse(v);

Matcher money(String expected) => predicate<Decimal>(
  (v) => v.round(scale: 2) == d(expected),
  'R\$ $expected',
);

void main() {
  group('séries uniformes', () {
    final i = d('0.01');
    test('valor futuro de 100 por mês a 1% a.m. em 12 meses', () {
      expect(
        Annuity.futureValue(Decimal.zero, d('100'), i, 12),
        money('1268.25'),
      );
      expect(
        Annuity.futureValue(d('1000'), d('100'), Decimal.zero, 12),
        d('2200'),
      );
    });

    test('pagamento, valor presente e renda sustentável', () {
      expect(
        Annuity.paymentFor(d('1268.250301'), Decimal.zero, i, 12),
        money('100.00'),
      );
      expect(Annuity.paymentFor(d('100'), d('200'), i, 12), Decimal.zero);
      // 100 por 12 meses a 1% a.m. valem 1.125,51 hoje.
      expect(Annuity.presentValue(d('100'), i, 12), money('1125.51'));
      expect(
        Annuity.sustainablePayment(d('1125.507747'), i, 12),
        money('100.00'),
      );
    });
  });

  group('juros compostos', () {
    test('sem juros, o saldo é o valor aplicado', () {
      final r = CompoundInterest.run(
        CompoundInput(
          initial: d('1000'),
          monthly: d('100'),
          annualRatePct: Decimal.zero,
          months: 12,
          inflationPct: Decimal.zero,
        ),
      );
      expect(r.last.balance, d('2200'));
      expect(r.last.invested, d('2200'));
      expect(r.last.interest, Decimal.zero);
      expect(r.yearly, hasLength(1));
    });

    test('12% a.a. sobre 1.000 em 2 anos e 6 meses; valor real', () {
      final r = CompoundInterest.run(
        CompoundInput(
          initial: d('1000'),
          monthly: Decimal.zero,
          annualRatePct: d('12'),
          months: 24,
          inflationPct: d('12'),
        ),
      );
      expect(r.last.balance, money('1254.40'));
      expect(r.last.real, money('1000.00'));
      expect(r.yearly.map((p) => p.month), [12, 24]);
    });

    test('aporte reajustado pela inflação', () {
      final r = CompoundInterest.run(
        CompoundInput(
          initial: Decimal.zero,
          monthly: d('100'),
          annualRatePct: Decimal.zero,
          months: 12,
          inflationPct: d('12.682503013197'),
          adjustContributions: true,
        ),
      );
      // 100 × (1,01 + 1,01² + … + 1,01¹²) = 1.280,93.
      expect(r.last.invested, money('1280.93'));
    });

    test('prazo inválido', () {
      expect(
        () => CompoundInterest.run(
          CompoundInput(
            initial: d('1'),
            monthly: Decimal.zero,
            annualRatePct: d('1'),
            months: 0,
            inflationPct: Decimal.zero,
          ),
        ),
        throwsA(isA<DataError>()),
      );
    });
  });

  group('aposentadoria', () {
    test('retorno real zero: patrimônio, necessidade e esgotamento', () {
      final r = Retirement.run(
        RetirementInput(
          currentAge: 30,
          retireAge: 60,
          endAge: 90,
          currentWealth: d('1800000'),
          monthlyContribution: Decimal.zero,
          desiredIncome: d('12000'),
          otherIncome: d('2000'),
          realReturnBeforePct: Decimal.zero,
          realReturnAfterPct: Decimal.zero,
        ),
      );
      expect(r.wealthAtRetirement, d('1800000'));
      // 10.000 por mês durante 30 anos.
      expect(r.requiredWealth, d('3600000'));
      expect(r.gap, d('1800000'));
      // Faltam 1,8 milhão em 360 meses.
      expect(r.requiredContribution, money('5000.00'));
      // 1,8 milhão sustenta 5.000 por 360 meses, mais os 2.000.
      expect(r.sustainableIncome, money('7000.00'));
      // Acaba em 180 meses de saques: aos 75 anos.
      expect(r.depletionAge, 75);
      expect(r.points.last.wealth, Decimal.zero);
    });

    test('renda perpétua com 4% reais ao ano', () {
      final r = Retirement.run(
        RetirementInput(
          currentAge: 40,
          retireAge: 41,
          currentWealth: d('3000000'),
          monthlyContribution: Decimal.zero,
          desiredIncome: d('10000'),
          realReturnBeforePct: Decimal.zero,
          realReturnAfterPct: d('4'),
        ),
      );
      // 10.000 ÷ ((1,04)^(1/12) − 1) = 3.054.610,53.
      expect(r.requiredWealth, money('3054610.53'));
      expect(r.depletionMonth, isNull);
      expect(r.sustainableIncome! < d('10000'), isTrue);
      expect(r.points.last.month, (100 - 40) * 12);
    });

    test('renda perpétua sem retorno real: indisponível', () {
      final r = Retirement.run(
        RetirementInput(
          currentAge: 40,
          retireAge: 60,
          currentWealth: d('100'),
          monthlyContribution: Decimal.zero,
          desiredIncome: d('10'),
          realReturnBeforePct: Decimal.zero,
          realReturnAfterPct: Decimal.zero,
        ),
      );
      expect(r.requiredWealth, isNull);
      expect(r.requiredContribution, isNull);
      expect(r.sustainableIncome, isNull);
    });

    test('idades inválidas', () {
      RetirementInput input(int now, int retire, int? end) => RetirementInput(
        currentAge: now,
        retireAge: retire,
        endAge: end,
        currentWealth: Decimal.zero,
        monthlyContribution: Decimal.zero,
        desiredIncome: d('1'),
        realReturnBeforePct: Decimal.zero,
        realReturnAfterPct: Decimal.zero,
      );
      expect(
        () => Retirement.run(input(60, 50, null)),
        throwsA(isA<DataError>()),
      );
      expect(
        () => Retirement.run(input(30, 60, 55)),
        throwsA(isA<DataError>()),
      );
    });
  });

  group('metas', () {
    test('aporte necessário sem juros nem inflação', () {
      final r = Goal.run(
        GoalInput(
          target: d('120000'),
          current: Decimal.zero,
          months: 12,
          annualRatePct: Decimal.zero,
          inflationPct: Decimal.zero,
          plannedContribution: d('5000'),
        ),
      );
      expect(r.requiredContribution, d('10000'));
      expect(r.balances.last, d('120000'));
      expect(r.totalContributed, d('120000'));
      expect(r.monthsWithPlanned, 24);
    });

    test('objetivo em dinheiro de hoje é corrigido pela inflação', () {
      final r = Goal.run(
        GoalInput(
          target: d('100000'),
          current: Decimal.zero,
          months: 12,
          annualRatePct: Decimal.zero,
          inflationPct: d('10'),
        ),
      );
      expect(r.nominalTarget, money('110000.00'));
      expect(r.monthsWithPlanned, isNull);
    });

    test('o que já existe basta', () {
      final r = Goal.run(
        GoalInput(
          target: d('1000'),
          current: d('1000'),
          months: 12,
          annualRatePct: d('5'),
          inflationPct: Decimal.zero,
          targetInTodayMoney: false,
          plannedContribution: Decimal.zero,
        ),
      );
      expect(r.requiredContribution, Decimal.zero);
      expect(r.monthsWithPlanned, 0);
    });
  });

  group('comparador', () {
    ComparatorOption option(
      String name,
      ReturnMode mode,
      String rate,
      TaxRule tax, {
      String fee = '0',
      String entry = '0',
    }) => ComparatorOption(
      name: name,
      mode: mode,
      ratePct: d(rate),
      taxRule: tax,
      adminFeePct: d(fee),
      entryCostPct: d(entry),
      liquidity: Liquidity.daily,
      risk: RiskLevel.low,
    );

    ComparatorInput input(List<ComparatorOption> options, {int months = 24}) =>
        ComparatorInput(
          start: LocalDate(2026, 1, 1),
          amount: d('10000'),
          months: months,
          cdiPct: d('10'),
          ipcaPct: d('4'),
          options: options,
        );

    test('tabela regressiva do IR', () {
      expect(TaxRule.regressive.ratePct(180, null), d('22.5'));
      expect(TaxRule.regressive.ratePct(181, null), d('20'));
      expect(TaxRule.regressive.ratePct(360, null), d('20'));
      expect(TaxRule.regressive.ratePct(720, null), d('17.5'));
      expect(TaxRule.regressive.ratePct(721, null), d('15'));
      expect(TaxRule.custom.ratePct(10, d('7')), d('7'));
    });

    test('CDB 100% do CDI × LCI isenta × IPCA + 6%, em 2 anos', () {
      final rows = Comparator.run(
        input([
          option('CDB', ReturnMode.cdiPct, '100', TaxRule.regressive),
          option('LCI', ReturnMode.cdiPct, '100', TaxRule.exempt),
          option('IPCA+', ReturnMode.ipcaPlus, '6', TaxRule.regressive),
        ]),
      );
      final cdb = rows[0];
      expect(cdb.grossAnnualPct.round(scale: 6), d('10.000000'));
      expect(cdb.grossFinal, money('12100.00'));
      expect(cdb.taxRatePct, d('15'));
      expect(cdb.tax, d('315.00'));
      expect(cdb.netFinal, money('11785.00'));
      expect(rows[1].netFinal, money('12100.00'));
      expect(rows[1].netAnnualPct.round(scale: 4), d('10.0000'));
      // (1,04 × 1,06) − 1 = 10,24%.
      expect(rows[2].grossAnnualPct, d('10.24'));
      // Real: 1,10 ÷ 1,04 − 1 = 5,77% para a LCI.
      expect(rows[1].realAnnualPct.round(scale: 2), d('5.77'));
    });

    test('90% do CDI incide sobre a taxa diária', () {
      final rows = Comparator.run(
        input([option('LCA', ReturnMode.cdiPct, '90', TaxRule.exempt)]),
      );
      // ((1,10)^(1/252) − 1) × 0,9, anualizado: 8,96%.
      expect(rows.single.grossAnnualPct.round(scale: 2), d('8.96'));
    });

    test('custos de entrada e de administração', () {
      final rows = Comparator.run(
        input([
          option(
            'Fundo',
            ReturnMode.prefixed,
            '0',
            TaxRule.flat15,
            fee: '1',
            entry: '2',
          ),
        ], months: 12),
      );
      final r = rows.single;
      // 10.000 × 0,98 × 0,99 = 9.702,00: prejuízo, sem IR.
      expect(r.netFinal, money('9702.00'));
      expect(r.costs, money('298.00'));
      expect(r.tax, Decimal.zero);
      expect(r.netAnnualPct.round(scale: 2), d('-2.98'));
    });

    test('opção em JSON vai e volta', () {
      final o = option('CDB', ReturnMode.cdiPct, '110', TaxRule.regressive);
      expect(ComparatorOption.fromJson(o.toJson()).toJson(), o.toJson());
    });

    test('sem investimentos é recusado', () {
      expect(() => Comparator.run(input(const [])), throwsA(isA<DataError>()));
    });
  });
}
