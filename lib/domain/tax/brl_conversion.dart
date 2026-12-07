import 'package:decimal/decimal.dart';

import '../../core/time/local_date.dart';
import '../portfolio/entities.dart';

/// PTAX de fechamento de um dia: reais por 1 unidade da moeda.
class PtaxRate {
  const PtaxRate(this.date, {this.buy, this.sell});

  final LocalDate date;

  /// Cotação de compra.
  final Decimal? buy;

  /// Cotação de venda.
  final Decimal? sell;
}

/// PTAX guardadas, por moeda (DECISIONS D-75).
class FxTable {
  FxTable(Map<String, List<PtaxRate>> byCurrency)
    : _byCurrency = {
        for (final MapEntry(:key, :value) in byCurrency.entries)
          key: [...value]..sort((a, b) => a.date.compareTo(b.date)),
      };

  static final empty = FxTable(const {});

  final Map<String, List<PtaxRate>> _byCurrency;

  /// Dias corridos que a busca volta quando a data não tem PTAX (fim de
  /// semana e feriado).
  static const lookbackDays = 7;

  /// PTAX da data ou, se não houver (fim de semana, feriado), a do último
  /// dia anterior com cotação, até [lookbackDays] dias antes. Nula se não
  /// houver ou se faltar o lado pedido.
  PtaxRate? on(String currency, LocalDate date, {bool sell = true}) {
    final list = _byCurrency[currency];
    if (list == null || list.isEmpty) return null;
    var lo = 0;
    var hi = list.length - 1;
    var found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (list[mid].date.isAfter(date)) {
        hi = mid - 1;
      } else {
        found = mid;
        lo = mid + 1;
      }
    }
    for (var i = found; i >= 0; i--) {
      final r = list[i];
      if (r.date.isBefore(date.addDays(-lookbackDays))) return null;
      if ((sell ? r.sell : r.buy) != null) return r;
    }
    return null;
  }
}

/// Uma compra em moeda estrangeira convertida, para a discriminação.
class ConvertedPurchase {
  const ConvertedPurchase({
    required this.date,
    required this.amount,
    required this.rate,
  });

  final LocalDate date;

  /// Valor na moeda estrangeira (com os custos).
  final Decimal amount;

  /// PTAX de venda usada (e o dia dela em [rateDate]).
  final PtaxRate rate;
}

/// Operações de ativos em moeda estrangeira convertidas para reais pela
/// PTAX de venda da data de cada fato (Lei 14.754/2023, art. 15; Perguntas
/// e Respostas IRPF 2026, pergunta 474), para o mesmo motor por CPF apurar
/// o custo e o ganho em reais, com a variação cambial (`docs/FORMULAS.md`
/// §19.4). O imposto pago no exterior nos proventos usa a PTAX de compra do
/// dia do pagamento (art. 4º, § 2º).
class BrlConversion {
  BrlConversion._({
    required this.operations,
    required this.assets,
    required this.converted,
    required this.missing,
    required this.purchases,
  });

  /// Todas as operações; as dos ativos convertidos, em reais.
  final List<Operation> operations;

  /// Catálogo com os ativos convertidos em reais.
  final Map<String, Asset> assets;

  /// Ativos em moeda estrangeira convertidos (moeda original).
  final Map<String, String> converted;

  /// Moeda → data mais antiga sem PTAX. Os ativos com alguma data sem PTAX
  /// ficam na moeda original.
  final Map<String, LocalDate> missing;

  /// Compras convertidas por ativo, em ordem.
  final Map<String, List<ConvertedPurchase>> purchases;

  static BrlConversion of({
    required List<Operation> operations,
    required Map<String, Asset> assets,
    required FxTable fx,
  }) {
    final foreign = {
      for (final a in assets.values)
        if (a.currency != 'BRL') a.id: a,
    };
    if (foreign.isEmpty) {
      return BrlConversion._(
        operations: operations,
        assets: assets,
        converted: const {},
        missing: const {},
        purchases: const {},
      );
    }
    final missing = <String, LocalDate>{};
    final blocked = <String>{};
    final byOp = <String, Operation>{};
    final purchases = <String, List<ConvertedPurchase>>{};
    for (final o in operations) {
      final asset = o.assetId == null ? null : foreign[o.assetId];
      if (asset == null || o.currency != asset.currency) continue;
      final sell = fx.on(asset.currency, o.tradeDate);
      final buy = o.type.isIncome && o.taxes > Decimal.zero
          ? fx.on(asset.currency, o.tradeDate, sell: false)
          : sell;
      if (sell == null || buy == null) {
        blocked.add(asset.id);
        final first = missing[asset.currency];
        if (first == null || o.tradeDate.isBefore(first)) {
          missing[asset.currency] = o.tradeDate;
        }
        continue;
      }
      final s = sell.sell!;
      Decimal? times(Decimal? v) => v == null ? null : v * s;
      byOp[o.id] = Operation(
        id: o.id,
        accountId: o.accountId,
        assetId: o.assetId,
        type: o.type,
        tradeDate: o.tradeDate,
        settlementDate: o.settlementDate,
        currency: 'BRL',
        quantity: o.quantity,
        unitPrice: times(o.unitPrice),
        grossAmount: times(o.grossAmount),
        fees: o.fees * s,
        taxes: o.type.isIncome ? o.taxes * (buy.buy ?? s) : o.taxes * s,
        fxRate: s,
        ratioFrom: o.ratioFrom,
        ratioTo: o.ratioTo,
        transferGroupId: o.transferGroupId,
        relatedOperationId: o.relatedOperationId,
        justification: o.justification,
        notes: o.notes,
        origin: o.origin,
      );
      if (o.type.isAcquisition) {
        (purchases[asset.id] ??= []).add(
          ConvertedPurchase(
            date: o.tradeDate,
            amount: o.amount + o.charges,
            rate: sell,
          ),
        );
      }
    }
    final ok = {
      for (final id in foreign.keys)
        if (!blocked.contains(id)) id: foreign[id]!.currency,
    };
    return BrlConversion._(
      operations: [
        for (final o in operations)
          if (o.assetId != null && ok.containsKey(o.assetId))
            byOp[o.id] ?? o
          else
            o,
      ],
      assets: {
        for (final a in assets.values)
          a.id: ok.containsKey(a.id) ? _inBrl(a) : a,
      },
      converted: ok,
      missing: missing,
      purchases: {
        for (final MapEntry(:key, :value) in purchases.entries)
          if (ok.containsKey(key)) key: value,
      },
    );
  }

  static Asset _inBrl(Asset a) => Asset(
    id: a.id,
    symbol: a.symbol,
    market: a.market,
    assetClass: a.assetClass,
    name: a.name,
    currency: 'BRL',
    country: a.country,
    priceSource: a.priceSource,
    isin: a.isin,
    sector: a.sector,
    segment: a.segment,
    liquidity: a.liquidity,
    notes: a.notes,
  );
}
