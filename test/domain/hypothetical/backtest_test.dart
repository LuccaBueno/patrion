import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/hypothetical/backtest.dart';
import 'package:patrion/domain/hypothetical/hypo_portfolio.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/market/price_series.dart';
import 'package:patrion/domain/portfolio/codes.dart';

Decimal d(String v) => Decimal.parse(v);
LocalDate day(String v) => LocalDate.parse(v);

BacktestAsset asset(
  String id,
  Map<String, String> closes, {
  String currency = 'BRL',
  AssetClass cls = AssetClass.stockBr,
  List<CorporateEvent> events = const [],
}) => BacktestAsset(
  id: id,
  symbol: id,
  currency: currency,
  assetClass: cls,
  closes: [for (final e in closes.entries) PricePoint(day(e.key), d(e.value))]
    ..sort((a, b) => a.date.compareTo(b.date)),
  events: events,
);

CorporateEvent event(
  String symbol,
  CorporateEventKind kind,
  String ex, {
  String? amount,
  String? factor,
  String? pay,
  CorporateEventStatus status = CorporateEventStatus.paid,
}) => CorporateEvent(
  symbol: symbol,
  market: 'B3',
  kind: kind,
  exDate: day(ex),
  source: 'teste',
  seq: 0,
  status: status,
  collectedAt: '2026-01-01T00:00:00.000Z',
  amount: amount == null ? null : d(amount),
  factor: factor == null ? null : d(factor),
  paymentDate: pay == null ? null : day(pay),
  rawLabel: kind.code,
);

/// CASOS_DE_TESTE §8: X 10 → 20 → 10, Y sempre 10.
const t0 = '2024-01-31';
const t1 = '2024-02-01';
const t2 = '2024-02-02';

BacktestInput casos({
  RebalanceRule rebalance = const RebalanceRule.none(),
  String x2 = '10',
}) => BacktestInput(
  from: day(t0),
  to: day(t2),
  capital: d('1000'),
  holdings: [
    HypoHolding(assetId: 'X', weightPct: d('50')),
    HypoHolding(assetId: 'Y', weightPct: d('50')),
  ],
  assets: {
    'X': asset('X', {t0: '10', t1: '20', t2: x2}),
    'Y': asset('Y', {t0: '10', t1: '10', t2: '10'}),
  },
  rebalance: rebalance,
  assumptions: HypoAssumptions(allowFractions: true),
);

void main() {
  group('CASOS_DE_TESTE §8 (backtest mínimo)', () {
    test('sem rebalanceamento: 50 X e 50 Y; 1.000 → 1.500 → 1.000', () {
      final r = Backtest.run(casos());
      final buys = r.trades.where((t) => t.reason == TradeReason.initial);
      expect(
        {for (final t in buys) t.assetId: t.quantity},
        {'X': d('50'), 'Y': d('50')},
      );
      expect(
        [for (final p in r.points) p.value],
        [d('1000'), d('1500'), d('1000')],
      );
      expect(r.summary.twr, Decimal.zero);
    });

    test('com rebalanceamento em t1: 37,5 X e 75 Y; patrimônio 1.125', () {
      final r = Backtest.run(
        casos(rebalance: const RebalanceRule.periodic(RebalancePeriod.monthly)),
      );
      final atT1 = r.trades.where((t) => t.date == day(t1)).toList();
      expect(atT1, hasLength(2));
      expect(r.assets['X']!.finalQuantity, d('37.5'));
      expect(r.assets['Y']!.finalQuantity, d('75'));
      expect(r.points[1].value, d('1500'));
      expect(r.summary.finalValue, d('1125'));
    });

    test('sem look-ahead: mudar o preço de t2 não muda as decisões de t1', () {
      const rule = RebalanceRule.periodic(RebalancePeriod.monthly);
      final a = Backtest.run(casos(rebalance: rule));
      final b = Backtest.run(casos(rebalance: rule, x2: '35'));
      String decisions(BacktestResult r) => [
        for (final t in r.trades)
          if (!t.date.isAfter(day(t1)))
            '${t.date} ${t.assetId} ${t.buy} ${t.quantity} ${t.price}',
      ].join('\n');
      expect(decisions(b), decisions(a));
      expect(b.points[1].value, a.points[1].value);
      expect(b.summary.finalValue, isNot(a.summary.finalValue));
    });
  });

  test('reprodutível: duas execuções dão o mesmo resultado', () {
    final rule = RebalanceRule.band(d('5'));
    final a = Backtest.run(casos(rebalance: rule));
    final b = Backtest.run(casos(rebalance: rule));
    expect(b.summary.finalValue, a.summary.finalValue);
    expect(b.summary.twr, a.summary.twr);
    expect(b.trades.length, a.trades.length);
  });

  test('banda de 5 p.p.: rebalanceia quando X sai de 45% a 55%', () {
    final r = Backtest.run(casos(rebalance: RebalanceRule.band(d('5'))));
    final rebalances = r.trades.where((t) => t.reason == TradeReason.rebalance);
    // t1: X a 66,7%; t2: X a 33,3% (volta aos 50/50 nos dois dias).
    expect({for (final t in rebalances) t.date}, {day(t1), day(t2)});
    expect(r.summary.finalValue, d('1125'));
  });

  test('custos de 1% saem do capital e entram na decomposição', () {
    final r = Backtest.run(
      BacktestInput(
        from: day(t0),
        to: day(t1),
        capital: d('1010'),
        holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
        assets: {
          'X': asset('X', {t0: '10', t1: '11'}),
        },
        assumptions: HypoAssumptions(allowFractions: true, costPct: d('1')),
      ),
    );
    expect(r.assets['X']!.finalQuantity, d('100'));
    expect(r.summary.costs, d('10'));
    expect(r.summary.finalValue, d('1100'));
    final dec = r.decomposition;
    expect(
      dec.flows + dec.price + dec.fx + dec.income - dec.costs,
      r.summary.finalValue - r.summary.initialValue,
    );
  });

  test('sem frações: unidades inteiras e a sobra em caixa', () {
    final r = Backtest.run(
      BacktestInput(
        from: day(t0),
        to: day(t1),
        capital: d('1000'),
        holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
        assets: {
          'X': asset('X', {t0: '30', t1: '30'}),
        },
      ),
    );
    expect(r.assets['X']!.finalQuantity, d('33'));
    expect(r.points.last.cash, d('10'));
  });

  group('proventos', () {
    BacktestInput withDividend(DividendPolicy policy) => BacktestInput(
      from: day(t0),
      to: day('2024-02-05'),
      capital: d('1000'),
      holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
      assets: {
        'X': asset(
          'X',
          {t0: '10', t1: '9', t2: '9', '2024-02-05': '9'},
          events: [
            event(
              'X',
              CorporateEventKind.cashDividend,
              t1,
              amount: '1',
              pay: t2,
            ),
          ],
        ),
      },
      assumptions: HypoAssumptions(allowFractions: true, dividends: policy),
    );

    test('reinvestidos: a receber na data ex, compra no pagamento', () {
      final r = Backtest.run(withDividend(DividendPolicy.reinvest));
      // Em t1, 900 em ações + 100 a receber.
      expect(r.points[1].value, d('1000'));
      final reinvest = r.trades.singleWhere(
        (t) => t.reason == TradeReason.reinvestment,
      );
      expect(reinvest.date, day(t2));
      expect(r.summary.twr, Decimal.zero);
      expect(r.summary.priceReturn, d('-0.1'));
      expect(r.summary.incomeNet, d('100'));
    });

    test('retirados: saem da carteira e contam no lucro', () {
      final r = Backtest.run(withDividend(DividendPolicy.withdraw));
      expect(r.summary.finalValue, d('900'));
      expect(r.summary.distributions, d('100'));
      expect(r.summary.profit, Decimal.zero);
      expect(r.summary.twr, Decimal.zero);
      expect(r.points.last.invested, d('1000'));
    });

    test('sem frações, a sobra do provento espera o próximo do ativo', () {
      final r = Backtest.run(
        BacktestInput(
          from: day(t0),
          to: day('2024-02-05'),
          capital: d('3000'),
          holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
          assets: {
            'X': asset(
              'X',
              {t0: '30', t1: '30', t2: '30', '2024-02-05': '30'},
              events: [
                event('X', CorporateEventKind.fiiIncome, t1, amount: '0.2'),
                event(
                  'X',
                  CorporateEventKind.fiiIncome,
                  '2024-02-05',
                  amount: '0.2',
                ),
              ],
            ),
          },
        ),
      );
      // 100 cotas × 0,20 = 20 por provento: o primeiro não compra uma cota
      // de 30; com o segundo (40), compra uma.
      final buys = r.trades.where((t) => t.reason == TradeReason.reinvestment);
      expect(buys.single.date, day('2024-02-05'));
      expect(buys.single.quantity, d('1'));
      expect(r.points.last.cash, d('10'));
    });

    test('JCP com IR de 15%', () {
      final r = Backtest.run(
        BacktestInput(
          from: day(t0),
          to: day(t2),
          capital: d('1000'),
          holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
          assets: {
            'X': asset(
              'X',
              {t0: '10', t1: '10', t2: '10'},
              events: [event('X', CorporateEventKind.jcp, t1, amount: '1')],
            ),
          },
          assumptions: HypoAssumptions(allowFractions: true),
        ),
      );
      expect(r.summary.incomeGross, d('100'));
      expect(r.summary.taxes, d('15'));
      expect(r.summary.incomeNet, d('85'));
    });
  });

  test('desdobramento 1:2 dobra a quantidade sem mudar o valor', () {
    final r = Backtest.run(
      BacktestInput(
        from: day(t0),
        to: day(t1),
        capital: d('1000'),
        holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
        assets: {
          'X': asset(
            'X',
            {t0: '10', t1: '5'},
            events: [event('X', CorporateEventKind.split, t1, factor: '2')],
          ),
        },
      ),
    );
    expect(r.assets['X']!.finalQuantity, d('200'));
    expect(r.summary.finalValue, d('1000'));
    expect(r.assets['X']!.priceEffect, Decimal.zero);
  });

  test('evento suspeito não é aplicado e vira aviso', () {
    final r = Backtest.run(
      BacktestInput(
        from: day(t0),
        to: day(t1),
        capital: d('1000'),
        holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
        assets: {
          'X': asset(
            'X',
            {t0: '10', t1: '5'},
            events: [
              event(
                'X',
                CorporateEventKind.split,
                t1,
                factor: '2',
                status: CorporateEventStatus.suspect,
              ),
            ],
          ),
        },
      ),
    );
    expect(r.assets['X']!.finalQuantity, d('100'));
    expect(r.summary.finalValue, d('500'));
    final kinds = r.warnings.map((w) => w.kind).toSet();
    expect(kinds, containsAll([WarningKind.suspectEvent]));
  });

  test('câmbio: CASOS §7 com a decomposição em ativo e câmbio', () {
    final r = Backtest.run(
      BacktestInput(
        from: day(t0),
        to: day(t1),
        capital: d('5000'),
        holdings: [HypoHolding(assetId: 'A', quantity: d('10'))],
        mode: CompositionMode.quantity,
        assets: {
          'A': asset('A', {t0: '100', t1: '110'}, currency: 'USD'),
        },
        fxToBrl: {
          'USD': [(day(t0), d('5')), (day(t1), d('5.5'))],
        },
      ),
    );
    expect(r.summary.finalValue, d('6050'));
    expect(r.summary.twr, d('0.21'));
    // Ativo: 10 × (110 − 100) × 5 = 500; câmbio: 10 × 110 × 0,5 = 550.
    expect(r.decomposition.price, d('500'));
    expect(r.decomposition.fx, d('550'));
  });

  test('moeda-base em dólar converte o ativo em reais', () {
    final r = Backtest.run(
      BacktestInput(
        from: day(t0),
        to: day(t1),
        capital: d('200'),
        baseCurrency: 'USD',
        holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
        assets: {
          'X': asset('X', {t0: '10', t1: '10'}),
        },
        fxToBrl: {
          'USD': [(day(t0), d('5')), (day(t1), d('4'))],
        },
      ),
    );
    // 200 US$ = 1.000 R$ = 100 ações; em t1 valem 1.000 R$ = 250 US$.
    expect(r.assets['X']!.finalQuantity, d('100'));
    expect(r.summary.finalValue, d('250'));
  });

  group('aportes e saques', () {
    final months = {
      '2024-01-02': '10',
      '2024-02-01': '10',
      '2024-03-01': '10',
      '2024-04-01': '10',
    };

    test('aporte mensal fixo: separado do rendimento, TWR zero', () {
      final r = Backtest.run(
        BacktestInput(
          from: day('2024-01-02'),
          to: day('2024-04-01'),
          capital: d('1000'),
          holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
          assets: {'X': asset('X', months)},
          cashflows: [
            CashflowRule(
              kind: CashflowKind.contribution,
              frequency: CashflowFrequency.monthly,
              startDate: day('2024-02-01'),
              amount: d('100'),
            ),
          ],
        ),
      );
      expect(r.summary.contributions, d('300'));
      expect(r.summary.finalValue, d('1300'));
      expect(r.points.last.invested, d('1300'));
      expect(r.summary.twr, Decimal.zero);
      expect(r.summary.profit, Decimal.zero);
    });

    test('aporte reajustado pelo IPCA publicado até a data', () {
      final r = Backtest.run(
        BacktestInput(
          from: day('2024-01-02'),
          to: day('2024-04-01'),
          capital: d('1000'),
          holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
          assets: {'X': asset('X', months)},
          assumptions: HypoAssumptions(allowFractions: true),
          ipca: [
            IndicatorPoint(
              series: IndicatorSeries.ipca,
              refDate: day('2024-01-01'),
              value: d('1'),
              source: 'teste',
              collectedAt: '2026-01-01T00:00:00.000Z',
            ),
            IndicatorPoint(
              series: IndicatorSeries.ipca,
              refDate: day('2024-02-01'),
              value: d('1'),
              source: 'teste',
              collectedAt: '2026-01-01T00:00:00.000Z',
            ),
          ],
          cashflows: [
            CashflowRule(
              kind: CashflowKind.contribution,
              frequency: CashflowFrequency.monthly,
              startDate: day('2024-01-01'),
              amount: d('100'),
              adjustment: CashflowAdjustment.ipca,
            ),
          ],
        ),
      );
      // 01/02: o IPCA de janeiro só sai em fevereiro (dia 15): 100.
      // 01/03: IPCA de janeiro publicado → 101.
      // 01/04: janeiro e fevereiro → 102,01.
      expect(r.summary.contributions, d('303.01'));
    });

    test('saque maior que o caixa vende na proporção', () {
      final r = Backtest.run(
        BacktestInput(
          from: day('2024-01-02'),
          to: day('2024-02-01'),
          capital: d('1000'),
          holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
          assets: {'X': asset('X', months)},
          cashflows: [
            CashflowRule(
              kind: CashflowKind.withdrawal,
              frequency: CashflowFrequency.once,
              startDate: day('2024-02-01'),
              amount: d('250'),
            ),
          ],
        ),
      );
      expect(r.summary.withdrawals, d('250'));
      expect(r.assets['X']!.finalQuantity, d('75'));
      expect(r.summary.finalValue, d('750'));
    });
  });

  test('lacuna e ativo sem dados até o fim viram aviso', () {
    final r = Backtest.run(
      BacktestInput(
        from: day('2024-01-02'),
        to: day('2024-03-01'),
        capital: d('1000'),
        holdings: [
          HypoHolding(assetId: 'X', weightPct: d('50')),
          HypoHolding(assetId: 'Y', weightPct: d('50')),
        ],
        assets: {
          'X': asset('X', {
            '2024-01-02': '10',
            '2024-01-03': '10',
            '2024-02-20': '10',
            '2024-03-01': '10',
          }),
          'Y': asset('Y', {'2024-01-02': '10', '2024-01-03': '10'}),
        },
      ),
    );
    final kinds = r.warnings.map((w) => w.kind).toList();
    expect(kinds, contains(WarningKind.gap));
    expect(kinds, contains(WarningKind.stale));
    expect(r.summary.finalValue, d('1000'));
  });

  test('FII com rendimentos guardados só no fim do período: aviso', () {
    final r = Backtest.run(
      BacktestInput(
        from: day('2024-01-02'),
        to: day('2024-06-03'),
        capital: d('1000'),
        holdings: [HypoHolding(assetId: 'F', weightPct: d('100'))],
        assets: {
          'F': asset(
            'F',
            {'2024-01-02': '100', '2024-06-03': '100'},
            cls: AssetClass.fii,
            events: [
              event(
                'F',
                CorporateEventKind.fiiIncome,
                '2024-05-02',
                amount: '1',
              ),
            ],
          ),
        },
      ),
    );
    final w = r.warnings.singleWhere((w) => w.kind == WarningKind.incomeGap);
    expect(w.message, contains('02/05/2024'));
  });

  test('início depois do pedido quando um ativo começa mais tarde', () {
    final r = Backtest.run(
      BacktestInput(
        from: day(t0),
        to: day(t2),
        capital: d('1000'),
        holdings: [
          HypoHolding(assetId: 'X', weightPct: d('50')),
          HypoHolding(assetId: 'Y', weightPct: d('50')),
        ],
        assets: {
          'X': asset('X', {t0: '10', t1: '10', t2: '10'}),
          'Y': asset('Y', {t1: '10', t2: '10'}),
        },
      ),
    );
    expect(r.summary.start, day(t1));
    expect(r.warnings.first.kind, WarningKind.startMoved);
  });

  test('sem fechamentos no período: erro explicado', () {
    expect(
      () => Backtest.run(
        BacktestInput(
          from: day('2030-01-01'),
          to: day('2030-02-01'),
          capital: d('1000'),
          holdings: [HypoHolding(assetId: 'X', weightPct: d('100'))],
          assets: {
            'X': asset('X', {t0: '10'}),
          },
        ),
      ),
      throwsA(anything),
    );
  });
}
