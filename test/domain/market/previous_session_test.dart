import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/market/market_price.dart';

Decimal d(String v) => Decimal.parse(v);

PriceBar close(String symbol, String date, String value) => PriceBar(
  symbol: symbol,
  market: symbol == 'BTC' ? 'CRYPTO' : 'B3',
  refDate: LocalDate.parse(date),
  close: d(value),
  currency: 'BRL',
  source: symbol == 'BTC' ? 'binance' : 'b3_cotahist',
  dataType: MarketDataType.close,
  collectedAt: '2026-11-28T03:00:00.000Z',
);

MarketPrice quote(String date, String price) => MarketPrice(
  assetId: 'a',
  price: d(price),
  currency: 'BRL',
  refDate: LocalDate.parse(date),
  source: 'binance',
  dataType: MarketDataType.intraday,
  collectedAt: '2026-11-28T03:00:00.000Z',
);

void main() {
  test(
    'histórico atrasado: a variação do dia não usa um fechamento de dias atrás '
    '(regressão: "Hoje" oscilando entre atualizações)',
    () {
      // O app reabriu em 28/11: a cotação já chegou, os fechamentos de 20 a
      // 27/11 ainda não.
      final late = MarketPricing.withReferences(quote('2026-11-28', '337000'), [
        close('BTC', '2026-11-18', '372384'),
        close('BTC', '2026-11-19', '369822'),
      ], market: 'CRYPTO');
      expect(late.previousClose, isNull);
      expect(late.dayChange, isNull);
      // Sem fechamento de outubro na lista, nem a referência do mês.
      expect(late.previousMonthClose, isNull);

      // Com o fechamento de 27/11, volta a variação do dia.
      final ok = MarketPricing.withReferences(quote('2026-11-28', '337000'), [
        close('BTC', '2026-11-19', '369822'),
        close('BTC', '2026-11-27', '335700'),
      ], market: 'CRYPTO');
      expect(ok.previousClose!.refDate, LocalDate(2026, 11, 27));
      expect(ok.dayChange!.fraction.round(scale: 4), d('0.0039'));
    },
  );

  test('pregão anterior na B3, em cripto e nos EUA', () {
    bool prev(String c, String p, String market) =>
        MarketPricing.isPreviousSession(
          LocalDate.parse(c),
          LocalDate.parse(p),
          market: market,
        );
    // Segunda-feira: o pregão anterior é a sexta.
    expect(prev('2026-11-27', '2026-11-30', 'B3'), isTrue);
    expect(prev('2026-11-26', '2026-11-30', 'B3'), isFalse);
    // Depois do feriado de 20/11 (sexta), na segunda 23/11 vale o 19/11.
    expect(prev('2026-11-19', '2026-11-23', 'B3'), isTrue);
    expect(prev('2026-11-19', '2026-11-24', 'B3'), isFalse);
    // Cripto negocia todo dia.
    expect(prev('2026-11-27', '2026-11-28', 'CRYPTO'), isTrue);
    expect(prev('2026-11-26', '2026-11-28', 'CRYPTO'), isFalse);
    // EUA: até 4 dias corridos (Ação de Graças em 26/11).
    expect(prev('2026-11-25', '2026-11-27', 'NYSE'), isTrue);
    expect(prev('2026-11-20', '2026-11-27', 'NASDAQ'), isFalse);
    // Fechamento na mesma data não é "anterior".
    expect(prev('2026-11-28', '2026-11-28', 'CRYPTO'), isFalse);
  });
}
