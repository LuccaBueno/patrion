import 'package:decimal/decimal.dart';

import '../../core/errors/app_error.dart';
import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import '../finance/benchmark.dart';
import '../finance/cash_flow.dart';
import '../finance/returns.dart';
import '../finance/risk.dart';
import '../market/market_data.dart';
import '../market/price_series.dart';
import '../portfolio/codes.dart';
import 'hypo_portfolio.dart';

/// Backtest de uma carteira hipotética (SPEC §13.3 a §13.6;
/// `docs/FORMULAS.md` §16). Puro e determinístico: os mesmos dados com as
/// mesmas premissas dão o mesmo resultado (§13.10).
///
/// Regras (DECISIONS D-66):
/// - Calendário: os pregões com fechamento de pelo menos um ativo. Num dia
///   sem fechamento, o ativo vale pelo último fechamento até o dia (lacunas
///   maiores que [gapDays] viram aviso; nada é inventado).
/// - Sem look-ahead: tudo o que acontece no dia `t` (eventos, proventos,
///   aportes, saques, rebalanceamento) usa só dados até `t` e é executado no
///   fechamento de `t`.
/// - Preços brutos (os fechamentos publicados) com os eventos aplicados à
///   quantidade na data ex: desdobramento, grupamento e bonificação mudam a
///   quantidade; proventos em dinheiro são creditados no pagamento. Eventos
///   suspeitos não são aplicados (aviso).
/// - O caixa não rende.
abstract final class Backtest {
  /// Versão do motor, gravada em cada execução (`hypo_runs`).
  static const engineVersion = 'backtest-1';

  /// Dias corridos sem fechamento a partir dos quais há aviso de lacuna.
  static const gapDays = 10;

  static final _hundred = Decimal.fromInt(100);

  static BacktestResult run(BacktestInput input) => _Engine(input).run();
}

/// Um ativo com os dados guardados (fechamentos unitários brutos e eventos).
class BacktestAsset {
  const BacktestAsset({
    required this.id,
    required this.symbol,
    required this.currency,
    required this.assetClass,
    required this.closes,
    this.country = 'BR',
    this.sector,
    this.events = const [],
  });

  final String id;
  final String symbol;
  final String currency;
  final AssetClass assetClass;
  final String country;
  final String? sector;

  /// Em ordem de data (`PriceSeries.closes`).
  final List<PricePoint> closes;
  final List<CorporateEvent> events;

  /// Cripto: sempre com até 8 casas.
  bool get crypto => assetClass == AssetClass.crypto;
}

class BacktestInput {
  BacktestInput({
    required this.from,
    required this.to,
    required this.capital,
    required this.holdings,
    required this.assets,
    this.baseCurrency = 'BRL',
    this.mode = CompositionMode.weight,
    this.rebalance = const RebalanceRule.none(),
    HypoAssumptions? assumptions,
    this.cashflows = const [],
    this.fxToBrl = const {},
    this.ipca = const [],
  }) : assumptions = assumptions ?? HypoAssumptions();

  final LocalDate from;
  final LocalDate to;
  final Decimal capital;
  final String baseCurrency;
  final CompositionMode mode;
  final List<HypoHolding> holdings;

  /// Por id do ativo.
  final Map<String, BacktestAsset> assets;
  final RebalanceRule rebalance;
  final HypoAssumptions assumptions;
  final List<CashflowRule> cashflows;

  /// Câmbio para reais (PTAX), por moeda, em ordem de data.
  final Map<String, List<(LocalDate, Decimal)>> fxToBrl;

  /// IPCA mensal, para os aportes reajustados.
  final List<IndicatorPoint> ipca;
}

/// Motivo de uma compra ou venda teórica.
enum TradeReason {
  initial('Alocação inicial'),
  rebalance('Rebalanceamento'),
  contribution('Aporte'),
  withdrawal('Saque'),
  reinvestment('Reinvestimento de provento');

  const TradeReason(this.label);

  final String label;
}

/// Compra ou venda teórica (nunca uma ordem real; SPEC §13.4).
class BacktestTrade {
  const BacktestTrade({
    required this.date,
    required this.assetId,
    required this.buy,
    required this.quantity,
    required this.price,
    required this.cost,
    required this.reason,
  });

  final LocalDate date;
  final String assetId;
  final bool buy;
  final Decimal quantity;

  /// Preço unitário na moeda-base.
  final Decimal price;
  final Decimal cost;
  final TradeReason reason;

  Decimal get value => DecimalMath.rescale(quantity * price);
}

/// Um dia da simulação, no fechamento.
class BacktestPoint {
  const BacktestPoint({
    required this.date,
    required this.value,
    required this.cash,
    required this.invested,
    required this.assetValues,
  });

  final LocalDate date;

  /// Patrimônio (ativos + caixa), na moeda-base.
  final Decimal value;
  final Decimal cash;

  /// Dinheiro aplicado até o dia: capital + aportes − saques (SPEC §13.3:
  /// sempre separado do rendimento).
  final Decimal invested;
  final Map<String, Decimal> assetValues;
}

enum WarningKind {
  startMoved,
  gap,
  stale,
  incomeGap,
  suspectEvent,
  suspectJump,
  missingFx,
  missingIpca,
  withdrawalLimited,
  pendingIncome,
  rounding,
}

/// Limitação dos dados ou da simulação (SPEC §13.6: lacunas sinalizadas,
/// nunca preenchidas inventando valores).
class BacktestWarning {
  const BacktestWarning(this.kind, this.message, {this.assetId, this.date});

  final WarningKind kind;
  final String message;
  final String? assetId;
  final LocalDate? date;
}

/// Resultado de um ativo no período.
class AssetOutcome {
  AssetOutcome(this.assetId);

  final String assetId;
  Decimal bought = Decimal.zero;
  Decimal sold = Decimal.zero;
  Decimal priceEffect = Decimal.zero;
  Decimal fxEffect = Decimal.zero;
  Decimal incomeNet = Decimal.zero;
  Decimal costs = Decimal.zero;
  Decimal finalValue = Decimal.zero;
  Decimal finalQuantity = Decimal.zero;

  /// Valorização + câmbio + proventos − custos.
  Decimal get result => priceEffect + fxEffect + incomeNet - costs;
}

/// Decomposição do resultado (SPEC §13.3): patrimônio final − inicial =
/// fluxos + valorização + câmbio + proventos − custos.
class Decomposition {
  const Decomposition({
    required this.flows,
    required this.price,
    required this.fx,
    required this.income,
    required this.costs,
  });

  /// Aportes − saques − proventos retirados.
  final Decimal flows;
  final Decimal price;
  final Decimal fx;

  /// Proventos líquidos creditados na carteira ou retirados.
  final Decimal income;
  final Decimal costs;
}

/// Pesos da carteira num dia (alocação ao longo do tempo).
class AllocationSample {
  const AllocationSample(this.date, this.weights, this.cash);

  final LocalDate date;

  /// Fração do patrimônio por ativo.
  final Map<String, Decimal> weights;
  final Decimal cash;
}

class BacktestSummary {
  const BacktestSummary({
    required this.start,
    required this.end,
    required this.initialValue,
    required this.finalValue,
    required this.contributions,
    required this.withdrawals,
    required this.distributions,
    required this.incomeGross,
    required this.incomeNet,
    required this.taxes,
    required this.costs,
    required this.pendingIncome,
    required this.trades,
    this.twr,
    this.priceReturn,
    this.annualized,
    this.cagr,
    this.mwr,
    this.volatility,
    this.drawdown,
  });

  /// Primeiro e último pregão simulados.
  final LocalDate start;
  final LocalDate end;

  /// Capital inicial e patrimônio no último pregão.
  final Decimal initialValue;
  final Decimal finalValue;
  final Decimal contributions;
  final Decimal withdrawals;

  /// Proventos retirados da carteira (política "retirar").
  final Decimal distributions;
  final Decimal incomeGross;
  final Decimal incomeNet;

  /// IR retido no JCP.
  final Decimal taxes;
  final Decimal costs;

  /// Proventos com data ex no período e pagamento depois do fim.
  final Decimal pendingIncome;
  final int trades;

  /// Retorno total (TWR) e só de preço (sem os proventos), no período.
  final Decimal? twr;
  final Decimal? priceReturn;

  /// TWR anualizado (só acima de um ano).
  final Decimal? annualized;

  /// Crescimento anual do patrimônio (inicial → final, ignorando fluxos).
  final Decimal? cagr;

  /// TIR (MWR) ao ano, com os fluxos.
  final Decimal? mwr;
  final Decimal? volatility;
  final Drawdown? drawdown;

  int get days => end.daysSince(start);

  /// Lucro ou prejuízo: final − inicial − aportes + saques + proventos
  /// retirados.
  Decimal get profit =>
      finalValue - initialValue - contributions + withdrawals + distributions;
}

class BacktestResult {
  const BacktestResult({
    required this.points,
    required this.twrIndex,
    required this.priceIndex,
    required this.trades,
    required this.warnings,
    required this.summary,
    required this.assets,
    required this.decomposition,
    required this.allocation,
    required this.targets,
    required this.targetCash,
  });

  final List<BacktestPoint> points;

  /// Índice do TWR (1 no primeiro pregão) e o só de preço.
  final List<(LocalDate, Decimal)> twrIndex;
  final List<(LocalDate, Decimal)> priceIndex;
  final List<BacktestTrade> trades;
  final List<BacktestWarning> warnings;
  final BacktestSummary summary;
  final Map<String, AssetOutcome> assets;
  final Decomposition decomposition;
  final List<AllocationSample> allocation;

  /// Pesos-alvo usados no rebalanceamento e nos aportes.
  final Map<String, Decimal> targets;
  final Decimal targetCash;
}

class _Pending {
  const _Pending(this.pay, this.assetId, this.net);

  final LocalDate pay;
  final String assetId;
  final Decimal net;
}

class _Engine {
  _Engine(this.input) : a = input.assumptions;

  final BacktestInput input;
  final HypoAssumptions a;

  final warnings = <BacktestWarning>[];
  final trades = <BacktestTrade>[];
  final qty = <String, Decimal>{};
  final outcomes = <String, AssetOutcome>{};
  final _cursor = <String, int>{};
  var cash = Decimal.zero;

  /// Proventos líquidos com data ex já passada e pagamento por vir: fazem
  /// parte do patrimônio (a receber) desde a data ex, quando o preço cai.
  var receivable = Decimal.zero;
  var costs = Decimal.zero;
  late LocalDate today;
  final _warnedFx = <String>{};

  static Decimal _r(Decimal v) => DecimalMath.rescale(v);

  List<BacktestAsset> get _assets => [
    for (final h in input.holdings) input.assets[h.assetId]!,
  ];

  BacktestResult run() {
    for (final h in input.holdings) {
      if (!input.assets.containsKey(h.assetId)) {
        throw const DataError('Um ativo da composição não existe mais.');
      }
    }
    final calendar = _calendar();
    if (calendar.isEmpty) {
      throw const DataError(
        'Sem fechamentos guardados no período para todos os ativos. Baixe o '
        'histórico em Configurações > Fontes de dados ou escolha outras datas.',
      );
    }
    _staticWarnings(calendar.first, calendar.last);
    for (final h in input.holdings) {
      qty[h.assetId] = Decimal.zero;
      outcomes[h.assetId] = AssetOutcome(h.assetId);
    }

    final points = <BacktestPoint>[];
    final twrPoints = <ValuationPoint>[];
    final priceIndex = <(LocalDate, Decimal)>[];
    final allocation = <AllocationSample>[];
    final pending = <_Pending>[];
    final schedule = <(LocalDate, CashflowRule)>[
      for (final c in input.cashflows)
        for (final d in c.scheduleUntil(calendar.last))
          if (d.isAfter(calendar.first)) (d, c),
    ]..sort((x, y) => x.$1.compareTo(y.$1));
    var nextFlow = 0;

    var contributions = Decimal.zero;
    var withdrawals = Decimal.zero;
    var distributions = Decimal.zero;
    var incomeGross = Decimal.zero;
    var incomeNet = Decimal.zero;
    var taxes = Decimal.zero;
    var priceTotal = Decimal.zero;
    var fxTotal = Decimal.zero;
    final xirr = <CashFlow>[];
    var priceLevel = Decimal.one;

    // Dia 0: alocação inicial no fechamento.
    today = calendar.first;
    cash = input.capital;
    final (targets, targetCash) = _initialAllocation();
    final initialValue = input.capital;
    xirr.add(CashFlow(today, -initialValue));
    var invested = initialValue;
    var previousValue = _value();
    points.add(_point(invested));
    twrPoints.add(ValuationPoint(today, previousValue));
    priceIndex.add((today, Decimal.one));
    allocation.add(_sample());
    final prevPrice = {for (final s in _assets) s.id: _price(s)};
    final prevFx = {for (final s in _assets) s.id: _fx(s.currency)};
    _yesterdayQty.addAll(qty);

    for (var i = 1; i < calendar.length; i++) {
      final previous = calendar[i - 1];
      today = calendar[i];
      var dayContrib = Decimal.zero;
      var dayWithdraw = Decimal.zero;
      var dayDistributed = Decimal.zero;
      var dayIncome = Decimal.zero;

      // 1. Eventos com data ex depois do pregão anterior, até hoje.
      for (final s in _assets) {
        for (final e in s.events) {
          if (!e.exDate.isAfter(previous) || e.exDate.isAfter(today)) continue;
          if (e.status == CorporateEventStatus.suspect) continue;
          final held = qty[s.id]!;
          if (PriceSeries.cashKinds.contains(e.kind)) {
            final amount = e.amount;
            if (amount == null || amount <= Decimal.zero) continue;
            if (held <= Decimal.zero) continue;
            final rate = _fx(e.currency ?? s.currency) ?? Decimal.one;
            final gross = _r(held * amount * rate);
            final tax = e.kind == CorporateEventKind.jcp
                ? _r(DecimalMath.divide(gross * a.jcpTaxPct, Backtest._hundred))
                : Decimal.zero;
            final pay = e.paymentDate == null || e.paymentDate!.isBefore(today)
                ? today
                : e.paymentDate!;
            final net = gross - tax;
            incomeGross += gross;
            taxes += tax;
            incomeNet += net;
            dayIncome += net;
            receivable += net;
            outcomes[s.id]!.incomeNet += net;
            pending.add(_Pending(pay, s.id, net));
          }
        }
        // Quantidade: depois dos proventos do mesmo dia (valor por ação de
        // antes do evento).
        for (final e in s.events) {
          if (!e.exDate.isAfter(previous) || e.exDate.isAfter(today)) continue;
          if (e.status == CorporateEventStatus.suspect) continue;
          if (!e.kind.changesQuantity) continue;
          final f = e.factor;
          if (f == null || f <= Decimal.zero) continue;
          qty[s.id] = _r(qty[s.id]! * f);
        }
      }

      // 2. Variação de mercado de cada ativo (antes das negociações do dia).
      for (final s in _assets) {
        final p = _price(s);
        final fx = _fx(s.currency);
        final p0 = prevPrice[s.id];
        final fx0 = prevFx[s.id];
        if (p != null && fx != null && p0 != null && fx0 != null) {
          final q = qty[s.id]!;
          // Valor de ontem na quantidade de ontem: a quantidade de hoje
          // inclui os eventos, então o valor de ontem é refeito pelo fator.
          final before = _r((_yesterdayQty[s.id] ?? Decimal.zero) * p0 * fx0);
          final now = _r(q * p * fx);
          final change = now - before;
          final fxPart = _r(q * p * (fx - fx0));
          outcomes[s.id]!
            ..fxEffect += fxPart
            ..priceEffect += change - fxPart;
          priceTotal += change - fxPart;
          fxTotal += fxPart;
        }
        // Frações de eventos sem frações permitidas: vendidas no
        // fechamento, sem custo (como o leilão de sobras da B3).
        if (!a.allowFractions && !s.crypto && p != null && fx != null) {
          final q = qty[s.id]!;
          final whole = q.floor();
          if (whole != q) {
            cash += _r((q - whole) * p * fx);
            qty[s.id] = whole;
          }
        }
        prevPrice[s.id] = p ?? prevPrice[s.id];
        prevFx[s.id] = fx ?? prevFx[s.id];
      }

      // 3. Proventos pagos hoje: saem do "a receber".
      pending.removeWhere((x) {
        if (x.pay.isAfter(today)) return false;
        receivable -= x.net;
        switch (a.dividends) {
          case DividendPolicy.reinvest:
            cash += x.net;
            final s = input.assets[x.assetId]!;
            // Sem frações, o que não comprou uma unidade inteira espera o
            // próximo provento do mesmo ativo (em caixa até lá).
            final budget = (_toReinvest[x.assetId] ?? Decimal.zero) + x.net;
            final spent = _buy(s, budget, TradeReason.reinvestment);
            _toReinvest[x.assetId] = budget - spent;
          case DividendPolicy.withdraw:
            dayDistributed += x.net;
            distributions += x.net;
            xirr.add(CashFlow(today, x.net));
        }
        return true;
      });

      // 4. Aportes e saques agendados até hoje.
      while (nextFlow < schedule.length &&
          !schedule[nextFlow].$1.isAfter(today)) {
        final (date, rule) = schedule[nextFlow++];
        final value = _value();
        final amount = rule.pct != null
            ? _r(DecimalMath.divide(value * rule.pct!, Backtest._hundred))
            : _r(rule.amount! * _ipcaFactor(rule, date));
        if (amount <= Decimal.zero) continue;
        if (rule.kind == CashflowKind.contribution) {
          cash += amount;
          dayContrib += amount;
          contributions += amount;
          xirr.add(CashFlow(today, -amount));
          for (final s in _assets) {
            final w = targets[s.id]!;
            if (w > Decimal.zero) {
              _buy(s, _r(amount * w), TradeReason.contribution);
            }
          }
        } else {
          final done = _withdraw(amount);
          if (done < amount) {
            warnings.add(
              BacktestWarning(
                WarningKind.withdrawalLimited,
                'O saque de ${_br(date)} foi limitado ao patrimônio disponível.',
                date: today,
              ),
            );
          }
          dayWithdraw += done;
          withdrawals += done;
          xirr.add(CashFlow(today, done));
        }
      }

      // 5. Rebalanceamento.
      if (_shouldRebalance(previous, targets)) {
        _rebalance(targets, targetCash, TradeReason.rebalance);
      }

      // 6. Fechamento do dia.
      invested += dayContrib - dayWithdraw;
      final value = _value();
      final flow = dayContrib - dayWithdraw - dayDistributed;
      twrPoints.add(ValuationPoint(today, value - flow, flow));
      if (previousValue > Decimal.zero) {
        final before = value - flow - dayIncome;
        priceLevel = _r(priceLevel * DecimalMath.divide(before, previousValue));
      }
      priceIndex.add((today, priceLevel));
      previousValue = value;
      points.add(_point(invested));
      final last = i == calendar.length - 1;
      if (last || calendar[i + 1].month != today.month) {
        allocation.add(_sample());
      }
      for (final s in _assets) {
        _yesterdayQty[s.id] = qty[s.id]!;
      }
    }

    final pendingIncome = receivable;
    if (pendingIncome > Decimal.zero) {
      warnings.add(
        BacktestWarning(
          WarningKind.pendingIncome,
          'Há proventos com data ex no período e pagamento depois do fim: '
          'entram no patrimônio final como valor a receber.',
        ),
      );
    }

    final finalValue = _value();
    xirr.add(CashFlow(today, finalValue));
    for (final s in _assets) {
      final o = outcomes[s.id]!;
      o.finalQuantity = qty[s.id]!;
      final p = _price(s);
      final fx = _fx(s.currency);
      o.finalValue = p == null || fx == null
          ? Decimal.zero
          : _r(qty[s.id]! * p * fx);
    }

    final twrIndex = Twr.index(twrPoints) ?? const [];
    final twr = twrIndex.isEmpty ? null : twrIndex.last.$2 - Decimal.one;
    final start = calendar.first;
    final end = calendar.last;
    final days = end.daysSince(start);
    final returns = Risk.returns(twrIndex);
    final mwr = days <= 0 ? null : Xirr.compute(xirr)?.rate;
    final summary = BacktestSummary(
      start: start,
      end: end,
      initialValue: initialValue,
      finalValue: finalValue,
      contributions: contributions,
      withdrawals: withdrawals,
      distributions: distributions,
      incomeGross: incomeGross,
      incomeNet: incomeNet,
      taxes: taxes,
      costs: costs,
      pendingIncome: pendingIncome,
      trades: trades.length,
      twr: twr,
      priceReturn: priceLevel - Decimal.one,
      annualized: twr == null || days <= 366
          ? null
          : Returns.annualize(twr, days),
      cagr: days <= 366
          ? null
          : Returns.cagr(initialValue, finalValue, start, end),
      mwr: mwr,
      volatility: Risk.volatility(returns),
      drawdown: Risk.maxDrawdown(twrIndex),
    );
    return BacktestResult(
      points: points,
      twrIndex: twrIndex,
      priceIndex: priceIndex,
      trades: trades,
      warnings: warnings,
      summary: summary,
      assets: outcomes,
      decomposition: Decomposition(
        flows: contributions - withdrawals - distributions,
        price: priceTotal,
        fx: fxTotal,
        income: incomeNet,
        costs: costs,
      ),
      allocation: allocation,
      targets: targets,
      targetCash: targetCash,
    );
  }

  // Quantidade no fim do pregão anterior, antes dos eventos de hoje.
  final _yesterdayQty = <String, Decimal>{};

  // Proventos de cada ativo ainda não reinvestidos (sobra de unidades
  // inteiras).
  final _toReinvest = <String, Decimal>{};

  // -- Calendário e dados ----------------------------------------------------

  /// Pregões do período em que todos os ativos (e o câmbio de cada moeda)
  /// já têm dado.
  List<LocalDate> _calendar() {
    var start = input.from;
    String? limiting;
    for (final s in _assets) {
      if (s.closes.isEmpty) return const [];
      final first = s.closes.first.date;
      if (first.isAfter(start)) {
        start = first;
        limiting = s.symbol;
      }
      for (final c in {s.currency, input.baseCurrency}) {
        if (c == 'BRL') continue;
        final fx = input.fxToBrl[c];
        if (fx == null || fx.isEmpty) {
          throw DataError('Sem câmbio guardado para $c (PTAX).');
        }
        if (fx.first.$1.isAfter(start)) {
          start = fx.first.$1;
          limiting = 'câmbio $c';
        }
      }
    }
    final days = <LocalDate>{};
    for (final s in _assets) {
      for (final c in s.closes) {
        if (!c.date.isBefore(start) && !c.date.isAfter(input.to)) {
          days.add(c.date);
        }
      }
    }
    final result = days.toList()..sort();
    if (result.isNotEmpty && limiting != null && start.isAfter(input.from)) {
      warnings.add(
        BacktestWarning(
          WarningKind.startMoved,
          'O início pedido foi ${_br(input.from)}; a simulação começa em '
          '${_br(result.first)}, primeiro dia com dados de $limiting.',
          date: result.first,
        ),
      );
    }
    return result;
  }

  void _staticWarnings(LocalDate start, LocalDate end) {
    var lastAny = start;
    for (final s in _assets) {
      if (s.closes.last.date.isAfter(lastAny)) lastAny = s.closes.last.date;
    }
    if (lastAny.isAfter(end)) lastAny = end;
    for (final s in _assets) {
      final inRange = [
        for (final c in s.closes)
          if (!c.date.isAfter(end) && !c.date.isBefore(start)) c,
      ];
      var gaps = 0;
      String? firstGap;
      for (var i = 1; i < inRange.length; i++) {
        final d = inRange[i].date.daysSince(inRange[i - 1].date);
        if (d > Backtest.gapDays) {
          gaps++;
          firstGap ??= '${_br(inRange[i - 1].date)} a ${_br(inRange[i].date)}';
        }
      }
      if (gaps > 0) {
        warnings.add(
          BacktestWarning(
            WarningKind.gap,
            '${s.symbol}: $gaps ${gaps == 1 ? 'lacuna' : 'lacunas'} de mais de '
            '${Backtest.gapDays} dias sem fechamento (a primeira de '
            '$firstGap); nesses dias vale o último fechamento.',
            assetId: s.id,
          ),
        );
      }
      final last = inRange.isEmpty ? s.closes.last.date : inRange.last.date;
      if (lastAny.daysSince(last) > Backtest.gapDays) {
        warnings.add(
          BacktestWarning(
            WarningKind.stale,
            '${s.symbol}: sem fechamento desde ${_br(last)}; até o fim vale o último '
            'fechamento. Pode ter sido deslistado ou faltar dado (viés de '
            'sobrevivência).',
            assetId: s.id,
            date: last,
          ),
        );
      }
      // Proventos que só começam bem depois do início: a fonte pode trazer
      // só um trecho (a da B3 traz 12 meses de FII). Nada é estimado.
      LocalDate? firstCash;
      for (final e in s.events) {
        if (e.status == CorporateEventStatus.suspect) continue;
        if (!PriceSeries.cashKinds.contains(e.kind)) continue;
        if (firstCash == null || e.exDate.isBefore(firstCash)) {
          firstCash = e.exDate;
        }
      }
      final monthly = s.assetClass == AssetClass.fii;
      if (firstCash != null &&
          firstCash.daysSince(start) > (monthly ? 45 : 400)) {
        warnings.add(
          BacktestWarning(
            WarningKind.incomeGap,
            '${s.symbol}: proventos guardados só desde ${_br(firstCash)}. Antes '
            'disso a simulação não tem proventos desse ativo, e o retorno '
            'total fica subestimado.',
            assetId: s.id,
            date: firstCash,
          ),
        );
      }
      for (final e in s.events) {
        if (e.status != CorporateEventStatus.suspect) continue;
        if (e.exDate.isBefore(start) || e.exDate.isAfter(end)) continue;
        warnings.add(
          BacktestWarning(
            WarningKind.suspectEvent,
            '${s.symbol}: evento suspeito em ${_br(e.exDate)} '
            '(${e.rawLabel ?? e.kind.code}) não foi aplicado. Confira na '
            'fonte; o resultado pode estar distorcido.',
            assetId: s.id,
            date: e.exDate,
          ),
        );
      }
      for (final j in PriceSeries.suspectJumps(inRange, s.events)) {
        warnings.add(
          BacktestWarning(
            WarningKind.suspectJump,
            '${s.symbol}: salto de preço sem evento entre ${_br(j.from.date)} e '
            '${_br(j.to.date)}. Pode ser um desdobramento ou grupamento que a '
            'fonte não listou; nada foi corrigido.',
            assetId: s.id,
            date: j.to.date,
          ),
        );
      }
    }
  }

  /// Último fechamento do ativo até [today] (na moeda dele).
  Decimal? _price(BacktestAsset s) {
    final closes = s.closes;
    var i = _cursor[s.id] ?? -1;
    while (i + 1 < closes.length && !closes[i + 1].date.isAfter(today)) {
      i++;
    }
    _cursor[s.id] = i;
    return i < 0 ? null : closes[i].price;
  }

  /// Quantos da moeda-base vale uma unidade de [currency] em [today].
  Decimal? _fx(String currency) {
    if (currency == input.baseCurrency) return Decimal.one;
    Decimal? toBrl(String c) => c == 'BRL'
        ? Decimal.one
        : IndexLevels.levelIn(input.fxToBrl[c] ?? const [], today);
    final from = toBrl(currency);
    final base = toBrl(input.baseCurrency);
    if (from == null || base == null || base <= Decimal.zero) {
      if (_warnedFx.add(currency)) {
        warnings.add(
          BacktestWarning(
            WarningKind.missingFx,
            'Sem câmbio de $currency em ${_br(today)}: o ativo fica sem valor até o '
            'primeiro câmbio guardado.',
            date: today,
          ),
        );
      }
      return null;
    }
    return _r(DecimalMath.divide(from, base));
  }

  /// Preço unitário na moeda-base em [today].
  Decimal? _basePrice(BacktestAsset s) {
    final p = _price(s);
    final fx = _fx(s.currency);
    return p == null || fx == null ? null : _r(p * fx);
  }

  Decimal _assetValue(BacktestAsset s) {
    final p = _basePrice(s);
    return p == null ? Decimal.zero : _r(qty[s.id]! * p);
  }

  Decimal _value() {
    var total = cash + receivable;
    for (final s in _assets) {
      total += _assetValue(s);
    }
    return _r(total);
  }

  BacktestPoint _point(Decimal invested) => BacktestPoint(
    date: today,
    value: _value(),
    cash: cash,
    invested: invested,
    assetValues: {for (final s in _assets) s.id: _assetValue(s)},
  );

  AllocationSample _sample() {
    final v = _value();
    if (v <= Decimal.zero) {
      return AllocationSample(today, const {}, Decimal.zero);
    }
    return AllocationSample(today, {
      for (final s in _assets) s.id: DecimalMath.divide(_assetValue(s), v),
    }, DecimalMath.divide(cash, v));
  }

  // -- Negociações -----------------------------------------------------------

  Decimal _round(BacktestAsset s, Decimal q) {
    if (q <= Decimal.zero) return Decimal.zero;
    if (s.crypto) return q.floor(scale: 8);
    if (a.allowFractions) return _r(q);
    return q.floor();
  }

  Decimal _cost(Decimal value) =>
      _r(DecimalMath.divide(value * a.costPct, Backtest._hundred)) +
      a.fixedCost;

  /// Compra com até [budget] (custos incluídos). Devolve o valor gasto.
  Decimal _buy(BacktestAsset s, Decimal budget, TradeReason reason) {
    final price = _basePrice(s);
    if (price == null || price <= Decimal.zero) return Decimal.zero;
    final available = DecimalMath.min(budget, cash);
    if (available <= a.fixedCost) return Decimal.zero;
    final gross = DecimalMath.divide(
      (available - a.fixedCost) * Backtest._hundred,
      Backtest._hundred + a.costPct,
    );
    final q = _round(s, DecimalMath.divide(gross, price));
    if (q <= Decimal.zero) return Decimal.zero;
    final value = _r(q * price);
    final cost = _cost(value);
    cash = _r(cash - value - cost);
    costs += cost;
    qty[s.id] = qty[s.id]! + q;
    outcomes[s.id]!
      ..bought += value
      ..costs += cost;
    trades.add(
      BacktestTrade(
        date: today,
        assetId: s.id,
        buy: true,
        quantity: q,
        price: price,
        cost: cost,
        reason: reason,
      ),
    );
    return value + cost;
  }

  void _sell(BacktestAsset s, Decimal quantity, TradeReason reason) {
    final price = _basePrice(s);
    if (price == null || price <= Decimal.zero) return;
    final q = DecimalMath.min(quantity, qty[s.id]!);
    if (q <= Decimal.zero) return;
    final value = _r(q * price);
    final cost = DecimalMath.min(_cost(value), value);
    cash = _r(cash + value - cost);
    costs += cost;
    qty[s.id] = qty[s.id]! - q;
    outcomes[s.id]!
      ..sold += value
      ..costs += cost;
    trades.add(
      BacktestTrade(
        date: today,
        assetId: s.id,
        buy: false,
        quantity: q,
        price: price,
        cost: cost,
        reason: reason,
      ),
    );
  }

  /// Compra inicial pela composição; devolve os pesos-alvo.
  (Map<String, Decimal>, Decimal) _initialAllocation() {
    switch (input.mode) {
      case CompositionMode.weight:
        final targets = {
          for (final h in input.holdings)
            h.assetId: DecimalMath.divide(h.weightPct!, Backtest._hundred),
        };
        final targetCash = DecimalMath.divide(a.cashPct, Backtest._hundred);
        _rebalance(targets, targetCash, TradeReason.initial);
        return (targets, targetCash);
      case CompositionMode.amount:
        for (final h in input.holdings) {
          final s = input.assets[h.assetId]!;
          final budget = h.amount! + _cost(h.amount!);
          _buy(s, budget, TradeReason.initial);
        }
      case CompositionMode.quantity:
        var needed = Decimal.zero;
        for (final h in input.holdings) {
          final s = input.assets[h.assetId]!;
          final price = _basePrice(s)!;
          final value = _r(h.quantity! * price);
          needed += value + _cost(value);
        }
        if (needed > cash) {
          throw DataError(
            'O capital não cobre as quantidades na data de início: são '
            'necessários ${DecimalMath.roundHalfUp(needed)} '
            '${input.baseCurrency}.',
          );
        }
        for (final h in input.holdings) {
          final s = input.assets[h.assetId]!;
          final price = _basePrice(s)!;
          final q = h.quantity!;
          final value = _r(q * price);
          final cost = _cost(value);
          cash = _r(cash - value - cost);
          costs += cost;
          qty[s.id] = qty[s.id]! + q;
          outcomes[s.id]!
            ..bought += value
            ..costs += cost;
          trades.add(
            BacktestTrade(
              date: today,
              assetId: s.id,
              buy: true,
              quantity: q,
              price: price,
              cost: cost,
              reason: TradeReason.initial,
            ),
          );
        }
    }
    // Valor ou quantidade: os pesos-alvo são os da compra inicial.
    final v = _value();
    return (
      {for (final s in _assets) s.id: DecimalMath.divide(_assetValue(s), v)},
      DecimalMath.divide(cash, v),
    );
  }

  bool _shouldRebalance(LocalDate previous, Map<String, Decimal> targets) {
    final rule = input.rebalance;
    switch (rule.kind) {
      case RebalanceKind.none:
        return false;
      case RebalanceKind.periodic:
        final p = rule.period!;
        return p.indexOf(today) != p.indexOf(previous);
      case RebalanceKind.band:
        final v = _value();
        if (v <= Decimal.zero) return false;
        final band = DecimalMath.divide(rule.bandPct!, Backtest._hundred);
        for (final s in _assets) {
          final w = DecimalMath.divide(_assetValue(s), v);
          if ((w - targets[s.id]!).abs() > band) return true;
        }
        return false;
    }
  }

  /// Volta aos pesos-alvo: vende o que passou, depois compra o que falta
  /// com o caixa acima do caixa-alvo (custos incluídos).
  void _rebalance(
    Map<String, Decimal> targets,
    Decimal targetCash,
    TradeReason reason,
  ) {
    final v = _value();
    if (v <= Decimal.zero) return;
    for (final s in _assets) {
      final price = _basePrice(s);
      if (price == null || price <= Decimal.zero) continue;
      final excess = _assetValue(s) - _r(v * targets[s.id]!);
      if (excess <= Decimal.zero) continue;
      final q = _round(s, DecimalMath.divide(excess, price));
      _sell(s, q, reason);
    }
    final wants = <BacktestAsset, Decimal>{};
    for (final s in _assets) {
      final missing = _r(v * targets[s.id]!) - _assetValue(s);
      if (missing > Decimal.zero) wants[s] = missing;
    }
    if (wants.isEmpty) return;
    final available = cash - _r(v * targetCash);
    if (available <= Decimal.zero) return;
    var needed = Decimal.zero;
    for (final w in wants.values) {
      needed += w + _cost(w);
    }
    for (final MapEntry(key: s, value: w) in wants.entries) {
      final budget = needed <= available
          ? w + _cost(w)
          : _r(DecimalMath.divide(available * (w + _cost(w)), needed));
      _buy(s, budget, reason);
    }
  }

  /// Saca [amount]: do caixa e, se faltar, vendendo na proporção do valor de
  /// cada ativo. Devolve o valor sacado.
  Decimal _withdraw(Decimal amount) {
    if (cash < amount) {
      final missing = amount - cash;
      var invested = Decimal.zero;
      for (final s in _assets) {
        invested += _assetValue(s);
      }
      if (invested > Decimal.zero) {
        for (final s in _assets) {
          final price = _basePrice(s);
          final held = _assetValue(s);
          if (price == null || held <= Decimal.zero) continue;
          // Bruto para que, descontado o custo, o caixa cubra a parte do
          // ativo.
          final part = DecimalMath.divide(missing * held, invested);
          final gross = DecimalMath.divide(
            (part + a.fixedCost) * Backtest._hundred,
            Backtest._hundred - a.costPct,
          );
          var q = DecimalMath.divide(gross, price);
          q = s.crypto
              ? q.ceil(scale: 8)
              : a.allowFractions
              ? _r(q)
              : q.ceil();
          _sell(s, q, TradeReason.withdrawal);
        }
      }
    }
    final done = DecimalMath.min(amount, cash);
    cash = _r(cash - done);
    return done;
  }

  /// IPCA acumulado do mês de início da regra até o último mês publicado
  /// até [today] (o IPCA de um mês sai por volta do dia 10 do seguinte;
  /// conta a partir do dia 15, sem look-ahead).
  Decimal _ipcaFactor(CashflowRule rule, LocalDate scheduled) {
    if (rule.adjustment != CashflowAdjustment.ipca) return Decimal.one;
    final startMonth = LocalDate(rule.startDate.year, rule.startDate.month, 1);
    final byMonth = {
      for (final p in input.ipca)
        LocalDate(p.refDate.year, p.refDate.month, 1): p.value,
    };
    var factor = Decimal.one;
    for (var m = startMonth; ; m = m.addMonths(1)) {
      final published = m.addMonths(1).addDays(14);
      if (published.isAfter(today)) break;
      final v = byMonth[m];
      if (v == null) {
        warnings.add(
          BacktestWarning(
            WarningKind.missingIpca,
            'IPCA de ${m.month.toString().padLeft(2, '0')}/${m.year} não está '
            'guardado: o reajuste do aporte de ${_br(scheduled)} parou antes dele.',
            date: today,
          ),
        );
        break;
      }
      factor = _r(
        factor * (Decimal.one + DecimalMath.divide(v, Backtest._hundred)),
      );
    }
    return factor;
  }
}

/// Data das mensagens: `dd/mm/aaaa`.
String _br(LocalDate d) =>
    '${d.day.toString().padLeft(2, '0')}/'
    '${d.month.toString().padLeft(2, '0')}/${d.year}';
