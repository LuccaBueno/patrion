// Capturas da página de apresentação (docs-site/) e do README: o app
// inteiro, com a Segoe UI e os ícones reais, sobre um banco EM MEMÓRIA com
// dados 100% fictícios (empresas, tickers, preços, CDI e proventos
// inventados). Nunca lê a pasta de dados do usuário nem bancos copiados.
//
// Uso manual (no CI fica pulado):
//   $env:PATRION_SITE_SHOTS_OUT = "<pasta>"
//   flutter test test/site/site_shots_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:decimal/decimal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/data/repositories/market_repository.dart';
import 'package:patrion/domain/finance/business_calendar.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';

import '../helpers/app_harness.dart';
import '../helpers/portfolio_fixture.dart';
import '../helpers/test_database.dart';

String? get _out => Platform.environment['PATRION_SITE_SHOTS_OUT'];

/// Ativo fictício: preço inicial, alta anual aproximada e provento.
typedef _Demo = ({
  String symbol,
  String name,
  AssetClass cls,
  String sector,
  double start,
  double growth,
  OperationType income,
  double incomeYield,
});

const _demos = <_Demo>[
  (
    symbol: 'EXEM3',
    name: 'Exemplo Energia ON',
    cls: AssetClass.stockBr,
    sector: 'Energia elétrica',
    start: 38,
    growth: 0.12,
    income: OperationType.dividend,
    incomeYield: 0.07,
  ),
  (
    symbol: 'DEMO4',
    name: 'Demo Bancos PN',
    cls: AssetClass.stockBr,
    sector: 'Bancos',
    start: 26,
    growth: 0.16,
    income: OperationType.jcp,
    incomeYield: 0.08,
  ),
  (
    symbol: 'MODL3',
    name: 'Modelo Varejo ON',
    cls: AssetClass.stockBr,
    sector: 'Varejo',
    start: 14,
    growth: 0.05,
    income: OperationType.dividend,
    incomeYield: 0.03,
  ),
  (
    symbol: 'FICT11',
    name: 'Fictício Logística FII',
    cls: AssetClass.fii,
    sector: 'Logística',
    start: 98,
    growth: 0.04,
    income: OperationType.fiiIncome,
    incomeYield: 0.09,
  ),
  (
    symbol: 'AMST11',
    name: 'Amostra Recebíveis FII',
    cls: AssetClass.fii,
    sector: 'Papel',
    start: 9.6,
    growth: 0.02,
    income: OperationType.fiiIncome,
    incomeYield: 0.11,
  ),
];

Decimal _money(double v) => Decimal.parse(v.toStringAsFixed(2));

Future<void> _seed(PortfolioFixture f) async {
  final cal = BusinessCalendar.brazil;
  final first = LocalDate(2024, 1, 2);
  final last = LocalDate(2026, 11, 27);
  final rnd = math.Random(7);
  final ids = <String, String>{};
  final closes = <String, Map<LocalDate, double>>{};
  final bars = <PriceBar>[];
  final cdi = <IndicatorPoint>[];
  const collected = '2026-11-30T12:00:00.000Z';
  for (final d in _demos) {
    ids[d.symbol] = await f.registry.createAsset(
      Asset(
        id: '',
        symbol: d.symbol,
        market: Market.b3,
        assetClass: d.cls,
        name: d.name,
        currency: 'BRL',
        country: 'BR',
        sector: d.sector,
        priceSource: PriceSource.market,
      ),
    );
    closes[d.symbol] = {};
  }
  var day = 0;
  for (var d = first; !d.isAfter(last); d = d.addDays(1)) {
    if (!cal.isBusinessDay(d)) continue;
    final years = day / 252;
    for (final a in _demos) {
      final wave = 0.06 * math.sin(years * 4.1 + a.start);
      final noise = (rnd.nextDouble() - 0.5) * 0.012;
      final close =
          a.start * math.pow(1 + a.growth, years) * (1 + wave + noise);
      closes[a.symbol]![d] = close;
      bars.add(
        PriceBar(
          symbol: a.symbol,
          market: 'B3',
          refDate: d,
          close: _money(close),
          currency: 'BRL',
          source: 'dados fictícios',
          dataType: MarketDataType.close,
          collectedAt: collected,
        ),
      );
    }
    cdi.add(
      IndicatorPoint(
        series: IndicatorSeries.cdi,
        refDate: d,
        value: Decimal.parse('0.0410'),
        source: 'dados fictícios',
        collectedAt: collected,
      ),
    );
    day++;
  }
  final market = MarketRepository(f.t.db);
  await market.savePrices(bars);
  await market.saveIndicators(cdi);

  double priceOn(String symbol, LocalDate d) {
    var x = d;
    while (closes[symbol]![x] == null) {
      x = x.addDays(1);
    }
    return closes[symbol]![x]!;
  }

  final held = {for (final a in _demos) a.symbol: 0};
  Future<void> trade(OperationType type, String s, LocalDate d, int q) async {
    held[s] = held[s]! + (type == OperationType.sell ? -q : q);
    await f.add(
      OperationDraft(
        accountId: f.account,
        assetId: ids[s],
        type: type,
        tradeDate: d,
        currency: 'BRL',
        quantity: Decimal.fromInt(q),
        unitPrice: _money(priceOn(s, d)),
      ),
    );
  }

  // Aportes mensais de cerca de R$ 2.500, alternando os ativos.
  var month = 0;
  for (
    var m = LocalDate(2024, 1, 10);
    m.isBefore(last);
    m = LocalDate(m.year + (m.month == 12 ? 1 : 0), m.month % 12 + 1, 10)
  ) {
    final a = _demos[month % _demos.length];
    final q = (2500 / priceOn(a.symbol, m)).floor();
    await trade(OperationType.buy, a.symbol, m, q);
    if (month == 4) {
      await trade(OperationType.buy, 'DEMO4', m.addDays(1), 900);
    }
    // Proventos do mês anterior, sobre a posição de então.
    final pay = LocalDate(m.year, m.month, 20);
    for (final i in _demos) {
      final monthly = i.cls == AssetClass.fii;
      if (!monthly && m.month % 3 != 0) continue;
      final shares = held[i.symbol]!;
      if (shares == 0) continue;
      final perPeriod = i.incomeYield / (monthly ? 12 : 4);
      await f.add(
        OperationDraft(
          accountId: f.account,
          assetId: ids[i.symbol],
          type: i.income,
          tradeDate: pay,
          currency: 'BRL',
          grossAmount: _money(shares * priceOn(i.symbol, pay) * perPeriod),
        ),
      );
    }
    // Troca com lucro em setembro de 2025: vende DEMO4 (mais de R$ 20 mil
    // no mês, com DARF) e compra EXEM3 com o valor.
    if (m == LocalDate(2025, 9, 10)) {
      final sold = LocalDate(2025, 9, 16);
      await trade(OperationType.sell, 'DEMO4', sold, 650);
      final value = 650 * priceOn('DEMO4', sold);
      await trade(
        OperationType.buy,
        'EXEM3',
        sold.addDays(1),
        (value / priceOn('EXEM3', sold.addDays(1))).floor(),
      );
    }
    month++;
  }
}

/// Segoe UI (a fonte do app no Windows) e os ícones do Material, no lugar
/// da fonte de teste, em que cada letra é um quadrado.
Future<void> _loadRealFonts() async {
  for (final family in ['Segoe UI', 'FlutterTest', 'Roboto']) {
    final loader = FontLoader(family);
    for (final f in ['segoeui.ttf', 'seguisb.ttf', 'segoeuib.ttf']) {
      final bytes = File(p.join(r'C:\Windows\Fonts', f)).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  var root = File(Platform.resolvedExecutable).parent;
  while (!Directory(p.join(root.path, 'bin', 'cache')).existsSync()) {
    root = root.parent;
  }
  final icons = File(
    p.join(
      root.path,
      'bin',
      'cache',
      'artifacts',
      'material_fonts',
      'materialicons-regular.otf',
    ),
  );
  final loader = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
  await loader.load();
}

void main() {
  testWidgets('site', skip: _out == null, (tester) async {
    await tester.runAsync(_loadRealFonts);
    final f = (await tester.runAsync(
      () async => PortfolioFixture.open(
        db: await TestDb.open(start: DateTime.utc(2026, 11, 30, 13)),
      ),
    ))!;
    await tester.runAsync(() => _seed(f));
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    Future<void> save(String name) async {
      await tester.pump();
      await tester.runAsync(() async {
        final view = tester.binding.renderViews.first;
        final layer = view.debugLayer! as OffsetLayer;
        final image = await layer.toImage(Offset.zero & view.paintBounds.size);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${_out!}/$name.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    const size = Size(1280, 800);
    try {
      final app = AppHarness(tester, f.t);
      await app.run(location: '/', size: size, () async {
        await app.pumpUntil(find.byKey(const Key('wealth-title')));
        await app.settle();
        await save('painel');
      });
      await app.run(location: '/carteira', size: size, () async {
        await app.settle();
        await save('carteira');
      });
      await app.run(location: '/renda', size: size, () async {
        await app.settle();
        await save('proventos');
      });
      await app.run(location: '/imposto-de-renda', size: size, () async {
        await app.pumpUntil(find.byKey(const Key('tax-assets')));
        await app.settle();
        await save('imposto-de-renda');
        await app.tap(find.text('Apuração mensal e DARF'));
        await save('darf');
      });
    } finally {
      debugDefaultTargetPlatformOverride = null;
      await tester.runAsync(f.t.close);
    }
  });
}
