import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/portfolio/portfolio_query.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/finance/cash_flow.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/market/market_price.dart';
import 'package:patrion/domain/market/price_series.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/portfolio/passive_income.dart';
import 'package:patrion/domain/portfolio/portfolio_calculator.dart';
import 'package:patrion/domain/portfolio/wealth_history.dart';

/// Desempenho com muitos lançamentos (REVISAO I-7): cerca de 5.000
/// operações em 10 anos, 20 ativos em 3 contas e 10 anos de fechamentos.
/// Dados fictícios e determinísticos (sem aleatoriedade nem relógio real).
///
/// Os limites de tempo são folgados (várias vezes o medido neste PC em
/// 06/12/2026) para não falhar numa máquina de CI mais lenta; o que eles
/// pegam é a volta de uma conta quadrática.
Decimal d(String s) => Decimal.parse(s);

final start = LocalDate(2016, 1, 4);
final today = LocalDate(2026, 1, 2);
const accounts = ['conta-a', 'conta-b', 'conta-c'];

final assets = {
  for (var i = 0; i < 20; i++)
    'ativo$i': Asset(
      id: 'ativo$i',
      symbol: 'ATV${i.toString().padLeft(2, '0')}3',
      market: Market.b3,
      assetClass: i < 15 ? AssetClass.stockBr : AssetClass.fii,
      name: 'Ativo fictício $i',
      currency: 'BRL',
      country: 'BR',
      priceSource: PriceSource.market,
    ),
};

/// Preço fictício do ativo [i] no dia [n] (centavos inteiros).
Decimal price(int i, int n) => Decimal.parse(
  ((1000 + i * 150 + (n * (7 + i)) % 900 + n ~/ 10) / 100).toStringAsFixed(2),
);

final businessDays = [
  for (var day = start; !day.isAfter(today); day = day.addDays(1))
    if (!day.isWeekend) day,
];

List<Operation> buildOperations() {
  final ops = <Operation>[];
  var seq = 0;
  final held = <(String, String), int>{};
  String id() => 'op-${(seq++).toString().padLeft(6, '0')}';
  // Uma operação a cada dia útil, mais um provento a cada 40 dias úteis
  // por posição aberta: mais de 5.000 operações.
  for (var n = 0; n < businessDays.length; n++) {
    final day = businessDays[n];
    final i = n % 20;
    final account = accounts[n % 3];
    final key = (account, 'ativo$i');
    final q = held[key] ?? 0;
    final sell = n % 4 == 3 && q >= 10;
    final qty = sell ? q ~/ 2 : 10 + n % 50;
    held[key] = sell ? q - qty : q + qty;
    ops.add(
      Operation(
        id: id(),
        accountId: account,
        assetId: 'ativo$i',
        type: sell ? OperationType.sell : OperationType.buy,
        tradeDate: day,
        currency: 'BRL',
        quantity: Decimal.fromInt(qty),
        unitPrice: price(i, n),
        fees: d('1.50'),
      ),
    );
    if (n % 40 == 0) {
      for (final MapEntry(key: (acc, asset), value: h) in held.entries) {
        if (h <= 0) continue;
        ops.add(
          Operation(
            id: id(),
            accountId: acc,
            assetId: asset,
            type: OperationType.dividend,
            tradeDate: day,
            currency: 'BRL',
            grossAmount: Decimal.fromInt(h) * d('0.12'),
          ),
        );
      }
    }
  }
  return ops;
}

void main() {
  final ops = buildOperations();
  final closes = {
    for (var i = 0; i < 20; i++)
      'ativo$i': [
        for (var n = 0; n < businessDays.length; n++)
          PricePoint(businessDays[n], price(i, n)),
      ],
  };

  test('volume do teste', () {
    expect(ops.length, greaterThan(5000));
    expect(businessDays.length, greaterThan(2500));
  });

  test('motor incremental igual ao recálculo completo em cada data', () {
    final dates = [
      for (var n = 0; n < businessDays.length; n += 97) businessDays[n],
      today,
    ];
    final states = PortfolioCalculator.statesAt(
      operations: ops,
      assets: assets,
      dates: dates,
      withHistory: true,
    );
    for (final date in dates) {
      final full = PortfolioCalculator.compute(
        operations: ops,
        assets: assets,
        until: date,
      );
      final step = states[date]!;
      expect(step.positions.length, full.positions.length, reason: '$date');
      for (final p in full.positions) {
        final q = step.position(p.accountId, p.assetId)!;
        expect(
          (q.quantity, q.totalCost, q.realizedPnl, q.incomeNet),
          (p.quantity, p.totalCost, p.realizedPnl, p.incomeNet),
          reason: '$date ${p.accountId} ${p.assetId}',
        );
      }
      expect(step.realizations.length, full.realizations.length);
      expect(step.cash, full.cash);
    }
  });

  test('evolução patrimonial de 10 anos', () {
    final watch = Stopwatch()..start();
    final series = WealthHistory.build(
      operations: ops,
      valuations: const [],
      assets: assets,
      closes: closes,
      fxToBrl: const {},
      today: today,
    );
    watch.stop();
    expect(series.points.length, greaterThan(2500));
    // ignore: avoid_print
    print('Evolução: ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsed, lessThan(const Duration(seconds: 15)));
  });

  test('retrato da carteira com TIR e livro por CPF', () {
    final watch = Stopwatch()..start();
    final snap = PortfolioSnapshot.compute(
      asOf: today,
      institutions: const [],
      accounts: const [],
      assets: assets.values.toList(),
      fixedIncome: const [],
      operations: ops.reversed.toList(),
      valuations: const [],
      marketPrices: {
        for (final id in assets.keys)
          id: MarketPrice(
            assetId: id,
            price: closes[id]!.last.price,
            currency: 'BRL',
            refDate: today,
            source: 'teste',
            dataType: MarketDataType.close,
            collectedAt: '2026-01-02T20:00:00.000Z',
          ),
      },
    ).warmUp();
    watch.stop();
    expect(snap.performance('BRL').invested, greaterThan(Decimal.zero));
    expect(snap.performance('BRL').net, isNotNull, reason: 'TIR calculada');
    expect(snap.taxLedger.realizations, isNotEmpty);
    // ignore: avoid_print
    print('Retrato com TIR: ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
  });

  test('XIRR de 5.000 fluxos agrupa por data', () {
    final flows = [
      for (final o in ops)
        CashFlow(
          o.tradeDate,
          o.type == OperationType.buy ? -o.amount : o.amount,
        ),
      CashFlow(today, d('5000000')),
    ];
    final watch = Stopwatch()..start();
    final result = Xirr.compute(flows);
    watch.stop();
    expect(result, isNotNull);
    // ignore: avoid_print
    print('XIRR: ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
  });

  test('proventos da B3 contra 10 anos de operações', () {
    final events = {
      for (var i = 0; i < 20; i++)
        'ativo$i': [
          for (var n = 30; n < businessDays.length; n += 21)
            CorporateEvent(
              symbol: assets['ativo$i']!.symbol,
              market: 'B3',
              kind: CorporateEventKind.cashDividend,
              comDate: businessDays[n],
              exDate: businessDays[n + 1],
              paymentDate: businessDays[n].addDays(20),
              amount: d('0.10'),
              source: 'b3_events',
              seq: n,
              status: CorporateEventStatus.paid,
              collectedAt: '2026-01-02T12:00:00.000Z',
            ),
        ],
    };
    final watch = Stopwatch()..start();
    final match = IncomeEventMatch.match(
      operations: ops,
      assets: assets,
      events: events,
      today: today,
    );
    watch.stop();
    expect(match.suggestions, isNotEmpty);
    // ignore: avoid_print
    print('Proventos: ${watch.elapsedMilliseconds} ms');
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
  });
}
