import 'package:decimal/decimal.dart';

import '../../core/money/decimal_math.dart';
import '../market/market_price.dart';
import 'entities.dart';
import 'portfolio_calculator.dart';
import 'portfolio_valuation.dart';

/// Variação do dia de uma posição (`docs/FORMULAS.md` §2.4): o resultado
/// do dia e a base sobre a qual ele é medido.
class DayMove {
  const DayMove(this.amount, this.base);

  static final zero = DayMove(Decimal.zero, Decimal.zero);

  /// Ganho ou perda do dia.
  final Decimal amount;

  /// Valor de partida: quantidade da véspera × fechamento anterior + o
  /// valor pago nas compras do dia.
  final Decimal base;

  DayMove operator +(DayMove other) =>
      DayMove(amount + other.amount, base + other.base);

  /// Variação do dia de uma posição com [quantity] cotas hoje, contra a
  /// variação do preço [change] (`P` = cotação, `F` = fechamento anterior).
  ///
  /// Sem compras nem vendas na data da cotação: `Q × (P − F)`, base `Q × F`.
  /// Com compras (`B` cotas, `VB` pagos) e vendas (`S` cotas, `VS`
  /// recebidos) na data da cotação, a compra parte do preço pago e a venda
  /// termina no preço de venda:
  /// `(Q − B) × (P − F) + (B × P − VB) + (VS − S × F)`, base
  /// `(Q − B + S) × F + VB`. Negociações depois da data da cotação ainda não
  /// valem: conta a quantidade de antes delas, `Q − B + S`.
  static DayMove of(Decimal quantity, DayActivity? day, PriceChange change) {
    final close = change.from.price;
    final price = change.to;
    if (day == null || day.date.isBefore(change.toDate)) {
      return DayMove(quantity * (price - close), quantity * close);
    }
    final before = quantity - day.boughtQuantity + day.soldQuantity;
    if (day.date.isAfter(change.toDate)) {
      return DayMove(before * (price - close), before * close);
    }
    return DayMove(
      (quantity - day.boughtQuantity) * (price - close) +
          (day.boughtQuantity * price - day.boughtAmount) +
          (day.soldAmount - day.soldQuantity * close),
      before * close + day.boughtAmount,
    );
  }
}

/// Um ativo na carteira, somando todas as contas (lista da Carteira, M-05).
///
/// Regras em `docs/FORMULAS.md` §2.4.
class Holding {
  Holding(this.assetId, this.asset, this.currency, this.positions);

  final String assetId;
  final Asset? asset;
  final String currency;

  /// Posições do ativo em cada conta (inclusive encerradas).
  final List<ValuedPosition> positions;

  Iterable<ValuedPosition> get _open =>
      positions.where((v) => v.position.isOpen);

  bool get isOpen => _open.isNotEmpty;

  Decimal get quantity =>
      _open.fold(Decimal.zero, (s, v) => s + v.position.quantity);

  /// Total aplicado: custo da posição atual (preço médio × quantidade).
  Decimal get totalCost =>
      _open.fold(Decimal.zero, (s, v) => s + v.position.totalCost);

  /// Valor da posição; nulo se alguma conta não tem preço nem saldo
  /// ("indisponível", regra 1).
  Decimal? get marketValue {
    if (!isOpen) return null;
    var total = Decimal.zero;
    for (final v in _open) {
      final value = v.marketValue;
      if (value == null) return null;
      total += value;
    }
    return total;
  }

  /// Preço médio = total aplicado ÷ quantidade.
  Decimal? get averagePrice =>
      quantity > Decimal.zero ? DecimalMath.divide(totalCost, quantity) : null;

  /// Posição que dá o preço atual (com fonte e data).
  ValuedPosition? get priced {
    for (final v in _open) {
      if (v.unitPrice != null) return v;
    }
    return null;
  }

  Decimal? get unitPrice => priced?.unitPrice;

  MarketPrice? get marketPrice => priced?.marketPrice;

  /// Valorização = (cotação atual − preço médio) ÷ preço médio. Sem preço
  /// unitário (avaliação por saldo): valor da posição ÷ total aplicado − 1.
  Decimal? get appreciation {
    final price = unitPrice;
    final average = averagePrice;
    if (price != null && average != null && average > Decimal.zero) {
      return DecimalMath.divide(price - average, average);
    }
    final value = marketValue;
    final cost = totalCost;
    if (value == null || cost <= Decimal.zero) return null;
    return DecimalMath.divide(value - cost, cost);
  }

  /// Lucro não realizado: valor da posição − total aplicado.
  Decimal? get unrealizedPnl {
    final value = marketValue;
    return value == null ? null : value - totalCost;
  }

  /// Lucro realizado em vendas, resgates e vencimentos (todas as contas).
  Decimal get realizedPnl =>
      positions.fold(Decimal.zero, (s, v) => s + v.position.realizedPnl);

  /// Lucro em R$ = não realizado + realizado.
  Decimal? get profit {
    final unrealized = unrealizedPnl;
    return unrealized == null ? null : unrealized + realizedPnl;
  }

  /// Proventos recebidos, líquidos.
  Decimal get incomeNet =>
      positions.fold(Decimal.zero, (s, v) => s + v.position.incomeNet);

  /// Cotação usada na variação do dia: a das posições abertas ou, se o
  /// ativo foi todo vendido no dia, a guardada na posição encerrada.
  MarketPrice? get _dayPrice {
    final open = marketPrice;
    if (open != null) return open;
    for (final v in positions) {
      if (v.marketPrice != null) return v.marketPrice;
    }
    return null;
  }

  /// Variação do dia do ativo, somando as contas abertas e as encerradas
  /// por venda na data da cotação (`DayMove.of`). Nula sem cotação de
  /// mercado ou sem o fechamento anterior.
  PriceChange? get dayPriceChange => _dayPrice?.dayChange;

  DayMove? get dayMove {
    final change = dayPriceChange;
    if (change == null) return null;
    var total = DayMove.zero;
    var any = false;
    for (final v in positions) {
      final p = v.position;
      if (!p.isOpen && p.dayActivity?.date != change.toDate) continue;
      total += DayMove.of(p.quantity, p.dayActivity, change);
      any = true;
    }
    return any ? total : null;
  }

  /// Ganho ou perda do dia em dinheiro (`dayMove`).
  Decimal? get dayChangeAmount => dayMove?.amount;
}

/// Monta e ordena a lista da Carteira.
abstract final class Holdings {
  /// Um item por ativo, na ordem da lista:
  /// 1. com posição, pelo valor da posição, do maior para o menor; sem
  ///    cotação, pelo total aplicado (o valor aparece "indisponível");
  /// 2. com zero cotas, no fim, pelo código.
  ///
  /// [toBrl] converte valores de outras moedas só para ordenar; sem a taxa,
  /// vale o número na moeda original.
  static List<Holding> build(
    Iterable<ValuedPosition> valued, {
    Map<String, Decimal> toBrl = const {},
  }) {
    final byAsset = <String, List<ValuedPosition>>{};
    for (final v in valued) {
      (byAsset[v.position.assetId] ??= []).add(v);
    }
    final list = [
      for (final MapEntry(key: id, value: ps) in byAsset.entries)
        Holding(id, ps.first.asset, ps.first.position.currency, ps),
    ];
    Decimal weight(Holding h) {
      final amount = h.marketValue ?? h.totalCost;
      return amount * (toBrl[h.currency] ?? Decimal.one);
    }

    String code(Holding h) => h.asset?.symbol ?? h.assetId;
    list.sort((a, b) {
      if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
      if (!a.isOpen) return code(a).compareTo(code(b));
      final byWeight = weight(b).compareTo(weight(a));
      return byWeight != 0 ? byWeight : code(a).compareTo(code(b));
    });
    return list;
  }

  /// Fração da carteira na moeda do ativo (valor da posição ÷ soma dos
  /// valores com preço na mesma moeda).
  static Decimal? shareOf(Holding h, List<Holding> all) {
    final value = h.marketValue;
    if (value == null) return null;
    var total = Decimal.zero;
    for (final other in all) {
      if (other.currency != h.currency) continue;
      total += other.marketValue ?? Decimal.zero;
    }
    return total > Decimal.zero ? DecimalMath.divide(value, total) : null;
  }
}
