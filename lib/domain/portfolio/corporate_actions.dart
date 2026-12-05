import 'package:decimal/decimal.dart';

import '../../core/time/local_date.dart';
import '../market/market_data.dart';
import 'entities.dart';
import 'operation_type.dart';
import 'portfolio_calculator.dart';
import 'splits.dart';

/// Desdobramento, grupamento ou bonificação da B3 que já aconteceu (data ex
/// até hoje) e ainda não foi lançado numa conta (`docs/FORMULAS.md` §12.1).
///
/// É só uma sugestão: nada é gravado até o usuário revisar e confirmar.
class CorporateActionSuggestion {
  const CorporateActionSuggestion({
    required this.assetId,
    required this.accountId,
    required this.event,
    required this.type,
    required this.quantityBefore,
  });

  final String assetId;
  final String accountId;
  final CorporateEvent event;

  /// `split`, `reverseSplit` ou `bonusShares`.
  final OperationType type;

  /// Quantidade na conta no fim da data-com, pelas operações.
  final Decimal quantityBefore;

  /// Data da operação: a data ex, quando a quantidade muda no pregão.
  LocalDate get date => event.exDate;

  /// Proporção do desdobramento ou grupamento, `de:para` em inteiros
  /// quando possível (fator 2 → 1:2; 0,01 → 100:1; 1,5 → 2:3).
  (Decimal, Decimal) get ratio => CorporateActionMatch.ratioOf(event.factor!);

  /// Quantidade exata depois do evento (com a fração, se houver).
  Decimal get exactAfter => switch (type) {
    OperationType.bonusShares => quantityBefore * event.factor!,
    _ => Splits.apply(quantityBefore, ratio.$1, ratio.$2),
  };

  /// Ações recebidas na bonificação: a parte inteira de
  /// `quantidade × (fator − 1)`.
  Decimal get bonusQuantity =>
      (quantityBefore * (event.factor! - Decimal.one)).floor();

  /// Fração que não vira ação inteira (a B3 vende em leilão e credita o
  /// dinheiro depois): na bonificação, a sobra de `quantidade × (fator −
  /// 1)`; no grupamento, a parte decimal da quantidade final. Zero se não
  /// houver.
  Decimal get fraction => switch (type) {
    OperationType.bonusShares =>
      quantityBefore * (event.factor! - Decimal.one) - bonusQuantity,
    _ => exactAfter - exactAfter.floor(),
  };

  /// Quantidade da conta depois do lançamento.
  Decimal get quantityAfter => switch (type) {
    OperationType.bonusShares => quantityBefore + bonusQuantity,
    _ => exactAfter,
  };

  /// Operação a revisar no editor antes de gravar.
  OperationDraft draft(String currency) {
    final (from, to) = ratio;
    return OperationDraft(
      accountId: accountId,
      assetId: assetId,
      type: type,
      tradeDate: date,
      currency: currency,
      quantity: type == OperationType.bonusShares ? bonusQuantity : null,
      ratioFrom: type.usesRatio ? from : null,
      ratioTo: type.usesRatio ? to : null,
      notes: CorporateActionMatch.note(event),
    );
  }
}

/// Evento que não é sugerido porque a quantidade na data-com não é
/// conhecida (saldo inicial lançado depois dela).
class CorporateActionSkip {
  const CorporateActionSkip({
    required this.assetId,
    required this.event,
    required this.initialBalanceDate,
  });

  final String assetId;
  final CorporateEvent event;
  final LocalDate initialBalanceDate;
}

/// Eventos em ações da B3 contra as operações (`docs/FORMULAS.md` §12.1).
class CorporateActionMatch {
  const CorporateActionMatch({
    required this.suggestions,
    required this.skipped,
  });

  static const empty = CorporateActionMatch(suggestions: [], skipped: []);

  final List<CorporateActionSuggestion> suggestions;
  final List<CorporateActionSkip> skipped;

  /// Dias depois da data ex em que uma operação do mesmo tipo ainda conta
  /// como o lançamento do evento (a B3 credita as ações alguns dias depois,
  /// e a importação da Movimentação grava nessa data).
  static const registeredWindowDays = 45;

  static OperationType? typeOf(CorporateEventKind k) => switch (k) {
    CorporateEventKind.split => OperationType.split,
    CorporateEventKind.reverseSplit => OperationType.reverseSplit,
    CorporateEventKind.bonusShares => OperationType.bonusShares,
    _ => null,
  };

  /// Nota gravada na operação lançada, com a data-com.
  static String note(CorporateEvent e) =>
      'Lançado dos eventos da B3 (data-com ${_br(e.comDate!)})';

  static String _br(LocalDate d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// Fator da B3 como proporção `de:para`: a fração decimal reduzida
  /// (1,5 = 15/10 = 3/2 → 2:3). Fatores menores que 1 viram `n:1` quando
  /// `1 ÷ fator` é inteiro (0,01 → 100:1).
  static (Decimal, Decimal) ratioOf(Decimal factor) {
    final scale = factor.scale;
    var den = BigInt.from(10).pow(scale);
    var num = (factor * Decimal.fromBigInt(den)).toBigInt();
    final g = num.gcd(den);
    if (g > BigInt.one) {
      num ~/= g;
      den ~/= g;
    }
    return (Decimal.fromBigInt(den), Decimal.fromBigInt(num));
  }

  /// [events] por ativo (só ativos da B3 com eventos guardados).
  ///
  /// - Entram desdobramentos, grupamentos e bonificações com fator, data-com
  ///   e data ex até [today], que não estejam marcados como suspeitos. O
  ///   fator precisa ser coerente com o tipo (maior que 1 no desdobramento
  ///   e na bonificação, menor que 1 no grupamento).
  /// - Para cada conta com quantidade positiva no fim da data-com, sugere o
  ///   lançamento, a menos que a conta já tenha uma operação do mesmo tipo e
  ///   ativo com a nota daquela data-com ou com data entre a data-com e
  ///   [registeredWindowDays] dias depois da data ex.
  /// - Com um saldo inicial (cadastro rápido) depois da data-com, a
  ///   quantidade daquele dia não é conhecida: o evento entra em [skipped].
  static CorporateActionMatch match({
    required List<Operation> operations,
    required Map<String, Asset> assets,
    required Map<String, List<CorporateEvent>> events,
    required LocalDate today,
  }) {
    final suggestions = <CorporateActionSuggestion>[];
    final skipped = <CorporateActionSkip>[];
    final states = <LocalDate, PortfolioState>{};
    PortfolioState stateAt(LocalDate d) =>
        states[d] ??= PortfolioCalculator.compute(
          operations: operations,
          assets: assets,
          until: d,
        );

    for (final MapEntry(key: assetId, value: list) in events.entries) {
      final initialDates = [
        for (final o in operations)
          if (o.assetId == assetId && InitialBalance.isInitial(o)) o.tradeDate,
      ];
      for (final e in list) {
        final type = typeOf(e.kind);
        final com = e.comDate;
        final factor = e.factor;
        if (type == null ||
            com == null ||
            factor == null ||
            e.status == CorporateEventStatus.suspect ||
            e.exDate.isAfter(today) ||
            !_coherent(type, factor)) {
          continue;
        }
        final laterInitial = initialDates.where((d) => d.isAfter(com));
        if (laterInitial.isNotEmpty) {
          skipped.add(
            CorporateActionSkip(
              assetId: assetId,
              event: e,
              initialBalanceDate: laterInitial.reduce(
                (a, b) => a.isBefore(b) ? a : b,
              ),
            ),
          );
          continue;
        }
        final until = e.exDate.addDays(registeredWindowDays);
        for (final p in stateAt(com).positions) {
          if (p.assetId != assetId || p.quantity <= Decimal.zero) continue;
          final registered = operations.any(
            (o) =>
                o.assetId == assetId &&
                o.accountId == p.accountId &&
                o.type == type &&
                (o.notes == note(e) ||
                    (!o.tradeDate.isBefore(com) &&
                        !o.tradeDate.isAfter(until))),
          );
          if (registered) continue;
          suggestions.add(
            CorporateActionSuggestion(
              assetId: assetId,
              accountId: p.accountId,
              event: e,
              type: type,
              quantityBefore: p.quantity,
            ),
          );
        }
      }
    }
    suggestions.sort((a, b) => a.date.compareTo(b.date));
    skipped.sort((a, b) => a.event.exDate.compareTo(b.event.exDate));
    return CorporateActionMatch(suggestions: suggestions, skipped: skipped);
  }

  static bool _coherent(OperationType type, Decimal factor) => switch (type) {
    OperationType.reverseSplit => factor > Decimal.zero && factor < Decimal.one,
    _ => factor > Decimal.one,
  };

  /// Sugestões de um ativo.
  List<CorporateActionSuggestion> of(String assetId) => [
    for (final s in suggestions)
      if (s.assetId == assetId) s,
  ];
}
