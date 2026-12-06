import 'package:decimal/decimal.dart';

import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import 'codes.dart';
import 'entities.dart';
import 'operation_type.dart';
import 'splits.dart';

/// Posição de um ativo em uma conta, calculada a partir das operações.
///
/// Valores na moeda das operações do ativo. Regras em `docs/FORMULAS.md` §1.
class Position {
  Position({
    required this.accountId,
    required this.assetId,
    required this.currency,
    required this.quantity,
    required this.totalCost,
    required this.realizedPnl,
    required this.incomeGross,
    required this.incomeNet,
    required this.lastOperationDate,
    this.dayActivity,
    Decimal? dayTradePnl,
  }) : dayTradePnl = dayTradePnl ?? Decimal.zero;

  final String accountId;
  final String assetId;
  final String currency;
  final Decimal quantity;

  /// Custo de aquisição do que ainda está na carteira, com custos de compra.
  final Decimal totalCost;

  /// Lucro ou prejuízo realizado (vendas, resgates, amortizações,
  /// vencimentos), líquido de custos e impostos. Inclui [dayTradePnl].
  final Decimal realizedPnl;

  /// Parte de [realizedPnl] que veio de day trade (compra e venda do mesmo
  /// ativo, na mesma conta, no mesmo dia; `docs/FORMULAS.md` §1.5).
  final Decimal dayTradePnl;

  /// Proventos recebidos: bruto e líquido de impostos e custos.
  final Decimal incomeGross;
  final Decimal incomeNet;
  final LocalDate lastOperationDate;

  /// Compras e vendas do último dia com negociação (variação do dia,
  /// `docs/FORMULAS.md` §2.4). Nulo se a posição nunca teve compra ou venda
  /// com quantidade.
  final DayActivity? dayActivity;

  /// Preço médio = custo total ÷ quantidade (20 casas, half-even). Nulo sem
  /// quantidade (posições acompanhadas só pelo valor).
  Decimal? get averagePrice =>
      quantity > Decimal.zero ? DecimalMath.divide(totalCost, quantity) : null;

  /// Ainda tem quantidade ou custo.
  bool get isOpen => quantity != Decimal.zero || totalCost != Decimal.zero;
}

/// Compras e vendas com quantidade de uma posição num dia, pelo valor
/// bruto (quantidade × preço, sem custos): a base da variação do dia
/// (`docs/FORMULAS.md` §2.4).
class DayActivity {
  const DayActivity({
    required this.date,
    required this.boughtQuantity,
    required this.boughtAmount,
    required this.soldQuantity,
    required this.soldAmount,
  });

  final LocalDate date;

  /// Compras, aportes e reinvestimentos com quantidade.
  final Decimal boughtQuantity;
  final Decimal boughtAmount;

  /// Vendas e resgates com quantidade.
  final Decimal soldQuantity;
  final Decimal soldAmount;
}

/// Day trade de um ativo numa conta num dia: a quantidade casada entre as
/// compras e as vendas do dia, `min(comprado, vendido)`, pelos preços
/// médios do dia (`docs/FORMULAS.md` §1.5). Não passa pelo estoque: não
/// muda o preço médio do que fica na carteira. É a base da apuração
/// separada do IR.
class DayTrade {
  const DayTrade({
    required this.accountId,
    required this.assetId,
    required this.date,
    required this.quantity,
    required this.cost,
    required this.proceeds,
  });

  final String accountId;
  final String assetId;
  final LocalDate date;
  final Decimal quantity;

  /// Preço médio das compras do dia (com custos) × [quantity].
  final Decimal cost;

  /// Preço médio líquido das vendas do dia × [quantity].
  final Decimal proceeds;

  Decimal get result => proceeds - cost;
}

/// Como o estoque de cada ativo é agrupado (`docs/FORMULAS.md` §1.6).
enum PositionScope {
  /// Uma posição por conta e ativo: a visão por corretora.
  account,

  /// Uma posição por ativo, somando as contas, nas classes de renda
  /// variável e cripto (preço médio único por CPF, como na apuração do IR).
  /// Renda fixa, Tesouro, produtos bancários e caixa continuam por conta.
  /// O day trade continua casado dentro de cada conta.
  taxpayer;

  /// Conta usada pelas posições somadas em [taxpayer].
  static const pooledAccount = '*';

  /// Classes cujo estoque é somado entre as contas em [taxpayer].
  static bool pools(AssetClass assetClass) => switch (assetClass) {
    AssetClass.fixedIncome ||
    AssetClass.treasury ||
    AssetClass.bankProduct ||
    AssetClass.cash => false,
    _ => true,
  };
}

/// Um resultado realizado: venda, resgate, amortização ou vencimento (ou a
/// parte de uma venda apurada como day trade). Base das visões do lucro
/// realizado por corretora e por CPF.
class Realization {
  const Realization({
    required this.operationId,
    required this.accountId,
    required this.assetId,
    required this.currency,
    required this.date,
    required this.proceeds,
    required this.cost,
    required this.dayTrade,
    this.quantity,
  });

  final String operationId;

  /// Conta da operação (mesmo quando o estoque é por CPF).
  final String accountId;
  final String assetId;
  final String currency;
  final LocalDate date;

  /// Quantidade baixada; nula em resgates por valor e amortizações.
  final Decimal? quantity;

  /// Valor recebido, líquido de custos e impostos.
  final Decimal proceeds;

  /// Custo de aquisição baixado.
  final Decimal cost;

  /// Parte apurada como day trade (§1.5).
  final bool dayTrade;

  Decimal get result => proceeds - cost;
}

/// Tipos de inconsistência encontrados ao recalcular a carteira.
enum PortfolioIssueKind {
  /// Venda, resgate ou transferência maior que a posição na data.
  oversold,

  /// Ponta de entrada de uma transferência sem a ponta de saída.
  missingTransferLeg,

  /// Operação ligada a um ativo cujo cadastro não existe.
  unknownAsset,

  /// Moeda da operação diferente da moeda da posição.
  currencyMismatch,
}

class PortfolioIssue {
  const PortfolioIssue(this.kind, this.operationId, this.date);

  final PortfolioIssueKind kind;
  final String operationId;
  final LocalDate date;
}

/// Resultado do recálculo: posições por conta e ativo, caixa por conta e
/// moeda, e inconsistências.
class PortfolioState {
  const PortfolioState({
    required this.positions,
    required this.cash,
    required this.issues,
    this.dayTrades = const [],
    this.realizations = const [],
    this.scope = PositionScope.account,
  });

  static const empty = PortfolioState(positions: [], cash: {}, issues: []);

  final List<Position> positions;

  /// Caixa por conta e moeda: `{accountId: {moeda: saldo}}`.
  final Map<String, Map<String, Decimal>> cash;
  final List<PortfolioIssue> issues;

  /// Vendas (ou partes delas) apuradas como day trade, na ordem do
  /// processamento.
  final List<DayTrade> dayTrades;

  /// Resultados realizados, na ordem do processamento.
  final List<Realization> realizations;

  /// Agrupamento das posições.
  final PositionScope scope;

  Position? position(String accountId, String assetId) {
    for (final p in positions) {
      if (p.accountId == accountId && p.assetId == assetId) return p;
    }
    return null;
  }
}

/// Recalcula posições e caixa a partir de todas as operações (motor
/// financeiro, SPEC §9, convenções brasileiras):
///
/// - o preço médio inclui os custos de compra;
/// - proventos não alteram o preço médio;
/// - custos de venda reduzem o valor recebido;
/// - desdobramento e grupamento ajustam quantidade e preço médio, mantendo
///   o custo total;
/// - no mesmo dia, compras antes de vendas (`Operation.chronological`), e a
///   venda casada com compras do dia é day trade, fora do estoque.
///
/// É uma função pura: editar uma operação antiga e recalcular atualiza tudo
/// o que vem depois dela (SPEC §7).
abstract final class PortfolioCalculator {
  static PortfolioState compute({
    required Iterable<Operation> operations,
    Iterable<ManualValuation> valuations = const [],
    Map<String, Asset> assets = const {},
    LocalDate? until,
    PositionScope scope = PositionScope.account,
  }) => (PortfolioEngine(
    operations: operations,
    valuations: valuations,
    assets: assets,
    scope: scope,
  )..advanceTo(until)).state();

  /// Estado no fim de cada uma das [dates], numa única passada pelas
  /// operações (I-7): igual a [compute] com `until` em cada data, sem
  /// recalcular desde o início. Sem [withHistory], os estados não trazem
  /// `dayTrades` nem `realizations`.
  static Map<LocalDate, PortfolioState> statesAt({
    required Iterable<Operation> operations,
    required Iterable<LocalDate> dates,
    Iterable<ManualValuation> valuations = const [],
    Map<String, Asset> assets = const {},
    PositionScope scope = PositionScope.account,
    bool withHistory = false,
  }) {
    final engine = PortfolioEngine(
      operations: operations,
      valuations: valuations,
      assets: assets,
      scope: scope,
    );
    final sorted = dates.toSet().toList()..sort();
    return {
      for (final d in sorted)
        d: (engine..advanceTo(d)).state(withHistory: withHistory),
    };
  }

  /// Casa as vendas do dia ([soldQty] cotas, [soldNet] líquidos) com as
  /// compras do dia ([buys]) pelos preços médios (§1.5): tira da posição a
  /// quantidade casada pelo custo médio das compras do dia, que assim não
  /// entra no estoque, e devolve o day trade. Não depende da ordem das
  /// operações no dia.
  static DayTrade _settleDayTrade(
    _Acc p,
    _DayBuys buys,
    Decimal soldQty,
    Decimal soldNet,
    Operation op,
  ) {
    final matched = DecimalMath.min(soldQty, buys.quantity);
    final cost = matched == buys.quantity
        ? buys.cost
        : DecimalMath.divide(buys.cost * matched, buys.quantity);
    final proceeds = matched == soldQty
        ? soldNet
        : DecimalMath.divide(soldNet * matched, soldQty);
    p.quantity -= matched;
    p.cost -= cost;
    return DayTrade(
      accountId: op.accountId,
      assetId: p.assetId,
      date: op.tradeDate,
      quantity: matched,
      cost: cost,
      proceeds: proceeds,
    );
  }

  /// Retira [quantity] da posição e devolve o custo correspondente
  /// (custo × quantidade retirada ÷ quantidade da posição).
  static Decimal _removeQuantity(
    _Acc p,
    Decimal quantity,
    Operation op,
    List<PortfolioIssue> issues,
  ) {
    if (quantity > p.quantity) {
      issues.add(
        PortfolioIssue(PortfolioIssueKind.oversold, op.id, op.tradeDate),
      );
    }
    final Decimal costOut;
    if (p.quantity <= Decimal.zero) {
      costOut = Decimal.zero;
    } else if (quantity >= p.quantity) {
      costOut = p.cost;
    } else {
      costOut = DecimalMath.divide(p.cost * quantity, p.quantity);
    }
    p.quantity -= quantity;
    return costOut;
  }

  static Decimal _scale(Decimal value) =>
      DecimalMath.divide(value, Decimal.one);
}

/// Motor incremental de [PortfolioCalculator] (I-7): ordena as operações
/// uma vez e as aplica dia a dia. [advanceTo] só avança; [state] devolve o
/// retrato do ponto atual. Mesmas regras de [PortfolioCalculator.compute].
class PortfolioEngine {
  PortfolioEngine({
    required Iterable<Operation> operations,
    Iterable<ManualValuation> valuations = const [],
    this.assets = const {},
    this.scope = PositionScope.account,
  }) : _ordered = operations.toList()..sort(Operation.chronological),
       _balances = _BalanceHistory(valuations) {
    // Vendas com quantidade de cada conta, ativo e dia: quantidade e valor
    // líquido somados (day trade, §1.5).
    for (final op in _ordered) {
      final q = op.quantity;
      if (op.type != OperationType.sell ||
          op.assetId == null ||
          q == null ||
          q <= Decimal.zero) {
        continue;
      }
      final key = (op.accountId, op.assetId!, op.tradeDate);
      final (qty, net) = _daySells[key] ?? (Decimal.zero, Decimal.zero);
      _daySells[key] = (qty + q, net + op.amount - op.charges);
    }
  }

  final Map<String, Asset> assets;
  final PositionScope scope;
  final List<Operation> _ordered;
  final _BalanceHistory _balances;
  var _next = 0;
  final _acc = <(String, String), _Acc>{};
  final _cash = <String, Map<String, Decimal>>{};
  final _issues = <PortfolioIssue>[];
  final _dayTrades = <DayTrade>[];
  final _realizations = <Realization>[];
  final _daySells = <(String, String, LocalDate), (Decimal, Decimal)>{};

  // Compras do dia em curso de cada conta e ativo (day trade, §1.5): o
  // casamento é por conta mesmo com o estoque por CPF.
  final _dayBuysOf = <(String, String), _DayBuys?>{};

  // Custo levado pela ponta de saída de cada transferência de ativo.
  final _transferredCost = <String, Decimal>{};

  /// Retrato no ponto atual. Sem [withHistory], sem `dayTrades` nem
  /// `realizations` (mais barato em séries diárias).
  PortfolioState state({bool withHistory = true}) => PortfolioState(
    positions: [for (final p in _acc.values) p.toPosition()],
    cash: {
      for (final MapEntry(:key, :value) in _cash.entries) key: {...value},
    },
    issues: List.unmodifiable(_issues),
    dayTrades: withHistory ? List.unmodifiable(_dayTrades) : const [],
    realizations: withHistory ? List.unmodifiable(_realizations) : const [],
    scope: scope,
  );

  /// Aplica as operações até [date], inclusive (nulo = todas). Datas
  /// anteriores ao ponto atual não fazem nada.
  void advanceTo(LocalDate? date) {
    final balances = _balances;
    final acc = _acc;
    final issues = _issues;
    final dayTrades = _dayTrades;
    final realizations = _realizations;
    final dayBuysOf = _dayBuysOf;
    final daySells = _daySells;
    final transferredCost = _transferredCost;
    String stockAccount(Operation op) {
      if (scope == PositionScope.account) return op.accountId;
      final asset = assets[op.assetId];
      return asset != null && PositionScope.pools(asset.assetClass)
          ? PositionScope.pooledAccount
          : op.accountId;
    }

    void addCash(Operation op, Decimal delta) {
      if (delta == Decimal.zero) return;
      final byCurrency = _cash.putIfAbsent(op.accountId, () => {});
      byCurrency[op.currency] =
          (byCurrency[op.currency] ?? Decimal.zero) + delta;
    }

    while (_next < _ordered.length &&
        (date == null || !_ordered[_next].tradeDate.isAfter(date))) {
      final op = _ordered[_next++];
      final amount = op.amount;
      final charges = op.charges;
      final net = amount - charges;

      // Caixa da conta.
      switch (op.type) {
        case OperationType.buy ||
            OperationType.contribution ||
            OperationType.reinvestment ||
            OperationType.withdrawal ||
            OperationType.fee ||
            OperationType.tax ||
            OperationType.withholding:
          addCash(op, -(amount + charges));
        case OperationType.sell ||
            OperationType.redemption ||
            OperationType.deposit ||
            OperationType.dividend ||
            OperationType.jcp ||
            OperationType.fiiIncome ||
            OperationType.interest ||
            OperationType.amortization ||
            OperationType.maturity:
          addCash(op, net);
        case OperationType.transferOut:
          addCash(op, op.assetId == null ? -(amount + charges) : -charges);
        case OperationType.transferIn:
          addCash(op, op.assetId == null ? net : -charges);
        case OperationType.bonusShares ||
            OperationType.split ||
            OperationType.reverseSplit:
          addCash(op, -charges);
        case OperationType.manualAdjustment:
          if (op.assetId == null) addCash(op, op.grossAmount ?? Decimal.zero);
      }

      // Posição do ativo.
      final assetId = op.assetId;
      if (assetId == null) continue;
      if (assets.isNotEmpty && !assets.containsKey(assetId)) {
        issues.add(
          PortfolioIssue(PortfolioIssueKind.unknownAsset, op.id, op.tradeDate),
        );
      }
      final holder = stockAccount(op);
      final p = acc.putIfAbsent((
        holder,
        assetId,
      ), () => _Acc(holder, assetId, op.currency));
      final dayKey = (op.accountId, assetId);
      if (op.currency != p.currency) {
        issues.add(
          PortfolioIssue(
            PortfolioIssueKind.currencyMismatch,
            op.id,
            op.tradeDate,
          ),
        );
      }
      p.lastDate = op.tradeDate;
      final quantity = op.quantity ?? Decimal.zero;

      if ((op.type.isAcquisition || op.type.isDisposal) &&
          quantity > Decimal.zero) {
        p.recordTrade(op.tradeDate, op.type.isAcquisition, quantity, amount);
      }
      if (op.type == OperationType.buy && quantity > Decimal.zero) {
        dayBuysOf[dayKey] = _DayBuys.add(
          dayBuysOf[dayKey],
          op.tradeDate,
          quantity,
          amount + charges,
        );
      } else if (op.type.usesRatio || op.type == OperationType.transferOut) {
        // A quantidade ou o custo do dia mudaram de base: o que vier depois
        // no dia não é casado com as compras de antes.
        dayBuysOf[dayKey] = null;
      }

      void realize(
        Decimal proceeds,
        Decimal cost, {
        Decimal? quantity,
        bool dayTrade = false,
      }) => realizations.add(
        Realization(
          operationId: op.id,
          accountId: op.accountId,
          assetId: assetId,
          currency: op.currency,
          date: op.tradeDate,
          quantity: quantity,
          proceeds: proceeds,
          cost: cost,
          dayTrade: dayTrade,
        ),
      );

      switch (op.type) {
        case OperationType.buy ||
            OperationType.contribution ||
            OperationType.reinvestment:
          p.quantity += quantity;
          p.cost += amount + charges;

        case OperationType.sell || OperationType.redemption:
          final Decimal costOut;
          Decimal? soldOut;
          var proceeds = net;
          final buys = dayBuysOf[dayKey];
          if (op.type == OperationType.sell &&
              quantity > Decimal.zero &&
              buys != null &&
              buys.date == op.tradeDate) {
            // Venda no dia de compras: as vendas do dia são apuradas juntas
            // na primeira delas (day trade e o resto do estoque).
            if (buys.settled) break;
            buys.settled = true;
            final (soldQty, soldNet) =
                daySells[(op.accountId, assetId, op.tradeDate)]!;
            final dt = PortfolioCalculator._settleDayTrade(
              p,
              buys,
              soldQty,
              soldNet,
              op,
            );
            dayTrades.add(dt);
            p.dayTradeRealized += dt.result;
            p.realized += dt.result;
            realize(
              dt.proceeds,
              dt.cost,
              quantity: dt.quantity,
              dayTrade: true,
            );
            final rest = soldQty - dt.quantity;
            if (rest == Decimal.zero) break;
            proceeds = soldNet - dt.proceeds;
            soldOut = rest;
            costOut = PortfolioCalculator._removeQuantity(p, rest, op, issues);
          } else if (op.quantity != null && quantity > Decimal.zero) {
            soldOut = quantity;
            costOut = PortfolioCalculator._removeQuantity(
              p,
              quantity,
              op,
              issues,
            );
          } else {
            // Resgate por valor (sem quantidade): baixa o custo na proporção
            // do valor resgatado sobre o saldo informado; sem saldo, sobre o
            // próprio custo.
            final balance =
                balances.latest(op.accountId, assetId, op.tradeDate) ?? p.cost;
            final fraction = balance > Decimal.zero
                ? DecimalMath.min(
                    Decimal.one,
                    DecimalMath.divide(amount, balance),
                  )
                : Decimal.one;
            costOut = fraction == Decimal.one
                ? p.cost
                : PortfolioCalculator._scale(p.cost * fraction);
            if (fraction == Decimal.one) p.quantity = Decimal.zero;
          }
          p.cost -= costOut;
          p.realized += proceeds - costOut;
          realize(proceeds, costOut, quantity: soldOut);

        case OperationType.transferOut:
          final costOut = PortfolioCalculator._removeQuantity(
            p,
            quantity,
            op,
            issues,
          );
          p.cost -= costOut;
          final group = op.transferGroupId;
          if (group != null) transferredCost[group] = costOut;

        case OperationType.transferIn:
          final group = op.transferGroupId;
          final moved = group == null ? null : transferredCost[group];
          if (moved == null) {
            issues.add(
              PortfolioIssue(
                PortfolioIssueKind.missingTransferLeg,
                op.id,
                op.tradeDate,
              ),
            );
          }
          p.quantity += quantity;
          p.cost += moved ?? op.grossAmount ?? Decimal.zero;

        case OperationType.dividend ||
            OperationType.jcp ||
            OperationType.fiiIncome ||
            OperationType.interest:
          p.incomeGross += amount;
          p.incomeNet += net;

        case OperationType.amortization:
          // Devolução de principal: reduz o custo; o que passar dele é lucro.
          final reduction = DecimalMath.min(amount, p.cost);
          p.cost -= reduction;
          p.realized += net - reduction;
          realize(net, reduction);

        case OperationType.bonusShares:
          // Custo atribuído pela empresa, se houver, entra no custo.
          p.quantity += quantity;
          p.cost += op.grossAmount ?? Decimal.zero;

        case OperationType.split || OperationType.reverseSplit:
          p.quantity = Splits.apply(p.quantity, op.ratioFrom!, op.ratioTo!);

        case OperationType.maturity:
          realize(net, p.cost, quantity: p.quantity);
          p.realized += net - p.cost;
          p.quantity = Decimal.zero;
          p.cost = Decimal.zero;

        case OperationType.manualAdjustment:
          p.quantity += quantity;
          p.cost += op.grossAmount ?? Decimal.zero;

        case OperationType.fee ||
            OperationType.tax ||
            OperationType.withholding ||
            OperationType.deposit ||
            OperationType.withdrawal:
          // Só afetam o caixa.
          break;
      }
    }
  }
}

class _Acc {
  _Acc(this.accountId, this.assetId, this.currency);

  final String accountId;
  final String assetId;
  final String currency;
  Decimal quantity = Decimal.zero;
  Decimal cost = Decimal.zero;
  Decimal realized = Decimal.zero;
  Decimal incomeGross = Decimal.zero;
  Decimal incomeNet = Decimal.zero;
  late LocalDate lastDate;
  DayActivity? day;
  Decimal dayTradeRealized = Decimal.zero;

  void recordTrade(LocalDate date, bool buy, Decimal q, Decimal amount) {
    final current = day != null && day!.date == date ? day! : null;
    day = DayActivity(
      date: date,
      boughtQuantity:
          (current?.boughtQuantity ?? Decimal.zero) + (buy ? q : Decimal.zero),
      boughtAmount:
          (current?.boughtAmount ?? Decimal.zero) +
          (buy ? amount : Decimal.zero),
      soldQuantity:
          (current?.soldQuantity ?? Decimal.zero) + (buy ? Decimal.zero : q),
      soldAmount:
          (current?.soldAmount ?? Decimal.zero) + (buy ? Decimal.zero : amount),
    );
  }

  Position toPosition() => Position(
    accountId: accountId,
    assetId: assetId,
    currency: currency,
    quantity: quantity,
    totalCost: cost,
    realizedPnl: realized,
    incomeGross: incomeGross,
    incomeNet: incomeNet,
    lastOperationDate: lastDate,
    dayActivity: day,
    dayTradePnl: dayTradeRealized,
  );
}

/// Compras do dia em curso de uma conta e ativo (com custos), para casar o
/// day trade.
class _DayBuys {
  _DayBuys(this.date);

  /// [current] mais uma compra em [date] (um dia novo recomeça a soma).
  static _DayBuys add(_DayBuys? current, LocalDate date, Decimal q, Decimal c) {
    if (current == null || current.date != date) {
      return _DayBuys(date)
        ..quantity = q
        ..cost = c;
    }
    return current
      ..quantity += q
      ..cost += c;
  }

  final LocalDate date;
  Decimal quantity = Decimal.zero;
  Decimal cost = Decimal.zero;

  /// As vendas do dia já foram apuradas.
  bool settled = false;
}

/// Saldos informados (`balance`) por conta e ativo, para consulta por data.
class _BalanceHistory {
  _BalanceHistory(Iterable<ManualValuation> valuations) {
    for (final v in valuations) {
      if (v.kind != ValuationKind.balance || v.accountId == null) continue;
      _byKey.putIfAbsent((v.accountId!, v.assetId), () => []).add(v);
    }
    for (final list in _byKey.values) {
      list.sort((a, b) => a.refDate.compareTo(b.refDate));
    }
  }

  final _byKey = <(String, String), List<ManualValuation>>{};

  /// Último saldo com data de referência até [date] (inclusive).
  Decimal? latest(String accountId, String assetId, LocalDate date) {
    final list = _byKey[(accountId, assetId)];
    if (list == null) return null;
    Decimal? result;
    for (final v in list) {
      if (v.refDate.isAfter(date)) break;
      result = v.value;
    }
    return result;
  }
}
