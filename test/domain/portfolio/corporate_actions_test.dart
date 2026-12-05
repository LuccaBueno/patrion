import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/portfolio/corporate_actions.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/portfolio/portfolio_calculator.dart';

/// Eventos em ações pendentes (REVISAO I-4; FORMULAS §12.1). Dados
/// fictícios; "hoje" é fixo em 05/12/2026.
Decimal d(String s) => Decimal.parse(s);

final today = LocalDate(2026, 12, 5);
const acc = 'conta-a';
const acc2 = 'conta-b';
const asset = 'ativo-1';

CorporateEvent ev(
  CorporateEventKind kind,
  String com,
  String factor, {
  CorporateEventStatus status = CorporateEventStatus.paid,
}) => CorporateEvent(
  symbol: 'ATIVO1',
  market: 'B3',
  kind: kind,
  comDate: LocalDate.parse(com),
  exDate: LocalDate.parse(com).addDays(1),
  factor: d(factor),
  source: 'b3_events',
  seq: 0,
  status: status,
  collectedAt: '2026-12-01T12:00:00.000Z',
);

var _seq = 0;

Operation op(
  OperationType type,
  String date, {
  String account = acc,
  String? qty,
  String? from,
  String? to,
  String? notes,
}) {
  _seq++;
  return Operation(
    id: 'op-${_seq.toString().padLeft(4, '0')}',
    accountId: account,
    assetId: asset,
    type: type,
    tradeDate: LocalDate.parse(date),
    currency: 'BRL',
    quantity: qty == null ? null : d(qty),
    unitPrice: qty == null || type.usesRatio ? null : d('10'),
    ratioFrom: from == null ? null : d(from),
    ratioTo: to == null ? null : d(to),
    notes: notes,
  );
}

CorporateActionMatch match(List<Operation> ops, List<CorporateEvent> events) =>
    CorporateActionMatch.match(
      operations: ops,
      assets: const {},
      events: {asset: events},
      today: today,
    );

void main() {
  final buy = op(OperationType.buy, '2026-01-05', qty: '100');

  test('desdobramento 1:2 não lançado: sugestão por conta, na data ex', () {
    final split = ev(CorporateEventKind.split, '2026-03-09', '2');
    final m = match(
      [buy, op(OperationType.buy, '2026-02-02', account: acc2, qty: '40')],
      [split],
    );
    expect(m.suggestions, hasLength(2));
    final s = m.suggestions.firstWhere((s) => s.accountId == acc);
    expect(s.type, OperationType.split);
    expect(s.date, LocalDate(2026, 3, 10));
    expect(s.ratio, (d('1'), d('2')));
    expect(s.quantityBefore, d('100'));
    expect(s.quantityAfter, d('200'));
    expect(s.fraction, Decimal.zero);

    final draft = s.draft('BRL');
    expect(draft.type, OperationType.split);
    expect(draft.tradeDate, LocalDate(2026, 3, 10));
    expect((draft.ratioFrom, draft.ratioTo), (d('1'), d('2')));
    expect(draft.notes, 'Lançado dos eventos da B3 (data-com 09/03/2026)');
  });

  test('depois de lançado (pela nota ou pela importação), some', () {
    final split = ev(CorporateEventKind.split, '2026-03-09', '2');
    final s = match([buy], [split]).suggestions.single;
    final d0 = s.draft('BRL');
    final launched = Operation(
      id: 'op-9000',
      accountId: d0.accountId,
      assetId: d0.assetId,
      type: d0.type,
      tradeDate: d0.tradeDate,
      currency: d0.currency,
      ratioFrom: d0.ratioFrom,
      ratioTo: d0.ratioTo,
      notes: d0.notes,
    );
    expect(match([buy, launched], [split]).suggestions, isEmpty);
    final state = PortfolioCalculator.compute(operations: [buy, launched]);
    expect(state.positions.single.quantity, s.quantityAfter);

    // Importado da Movimentação da B3: data do crédito, dias depois da ex.
    final imported = op(
      OperationType.split,
      '2026-03-16',
      from: '100',
      to: '200',
    );
    expect(match([buy, imported], [split]).suggestions, isEmpty);
  });

  test('grupamento 100:1 com fração', () {
    final m = match(
      [op(OperationType.buy, '2026-01-05', qty: '150')],
      [ev(CorporateEventKind.reverseSplit, '2026-04-01', '0.01')],
    );
    final s = m.suggestions.single;
    expect(s.type, OperationType.reverseSplit);
    expect(s.ratio, (d('100'), d('1')));
    expect(s.quantityAfter, d('1.5'));
    expect(s.fraction, d('0.5'));
  });

  test('bonificação de 10%: ações inteiras e a fração à parte', () {
    final m = match(
      [op(OperationType.buy, '2026-01-05', qty: '105')],
      [ev(CorporateEventKind.bonusShares, '2026-05-04', '1.1')],
    );
    final s = m.suggestions.single;
    expect(s.type, OperationType.bonusShares);
    expect(s.bonusQuantity, d('10'));
    expect(s.fraction, d('0.5'));
    expect(s.quantityAfter, d('115'));
    final draft = s.draft('BRL');
    expect(draft.quantity, d('10'));
    expect(draft.grossAmount, isNull, reason: 'custo atribuído: o usuário');
  });

  test('a posição é a do fim da data-com', () {
    final split = ev(CorporateEventKind.split, '2026-03-09', '2');
    final m = match(
      [
        buy,
        // Compra na data ex: já vem desdobrada, não entra na conta.
        op(OperationType.buy, '2026-03-10', qty: '50'),
      ],
      [split],
    );
    final s = m.suggestions.single;
    expect(s.quantityBefore, d('100'));
    // Lançado na data ex, o evento vale antes da compra do dia.
    final d0 = s.draft('BRL');
    final state = PortfolioCalculator.compute(
      operations: [
        buy,
        op(OperationType.buy, '2026-03-10', qty: '50'),
        Operation(
          id: 'op-9999',
          accountId: d0.accountId,
          assetId: d0.assetId,
          type: d0.type,
          tradeDate: d0.tradeDate,
          currency: d0.currency,
          ratioFrom: d0.ratioFrom,
          ratioTo: d0.ratioTo,
          notes: d0.notes,
        ),
      ],
    );
    expect(state.positions.single.quantity, d('250'));
  });

  test('não sugere: data ex no futuro, suspeito, sem posição, fator '
      'incoerente ou provento em dinheiro', () {
    final m = match(
      [buy],
      [
        ev(CorporateEventKind.split, '2026-12-07', '2'),
        ev(
          CorporateEventKind.split,
          '2026-03-09',
          '2',
          status: CorporateEventStatus.suspect,
        ),
        ev(CorporateEventKind.split, '2025-12-01', '2'),
        ev(CorporateEventKind.reverseSplit, '2026-04-01', '2'),
        ev(CorporateEventKind.cashDividend, '2026-04-01', '1'),
      ],
    );
    expect(m.suggestions, isEmpty);
    expect(m.skipped, isEmpty);
  });

  test('data ex hoje já é sugerida', () {
    final m = match([buy], [ev(CorporateEventKind.split, '2026-12-04', '3')]);
    expect(m.suggestions.single.date, today);
    expect(m.suggestions.single.quantityAfter, d('300'));
  });

  test('saldo inicial depois da data-com: não sugere e explica', () {
    final initial = op(
      OperationType.buy,
      '2026-06-01',
      qty: '200',
      notes: InitialBalance.note,
    );
    final m = match(
      [initial],
      [ev(CorporateEventKind.split, '2026-03-09', '2')],
    );
    expect(m.suggestions, isEmpty);
    expect(m.skipped.single.initialBalanceDate, LocalDate(2026, 6, 1));
  });

  test('proporção pelo fator da B3', () {
    expect(CorporateActionMatch.ratioOf(d('2')), (d('1'), d('2')));
    expect(CorporateActionMatch.ratioOf(d('1.5')), (d('2'), d('3')));
    expect(CorporateActionMatch.ratioOf(d('0.01')), (d('100'), d('1')));
    expect(CorporateActionMatch.ratioOf(d('0.2')), (d('5'), d('1')));
  });
}
