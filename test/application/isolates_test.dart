import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/portfolio/passive_income_service.dart';
import 'package:patrion/application/portfolio/portfolio_query.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/data/repositories/market_repository.dart';
import 'package:patrion/domain/market/market_data.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';

import '../helpers/portfolio_fixture.dart';
import '../helpers/sync_pc.dart';

/// Os cálculos levados para isolates (REVISAO I-7) funcionam de verdade:
/// os dados enviados e devolvidos são enviáveis e o resultado é igual ao
/// cálculo sem isolate. Dados fictícios; relógio falso do banco de teste.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
    'retrato da carteira num isolate, com a TIR e o livro por CPF',
    () async {
      final f = await PortfolioFixture.open();
      addTearDown(f.t.close);
      await f.add(
        f.draft(OperationType.buy, '2026-02-02', qty: '100', price: '10'),
      );
      await f.add(
        f.draft(
          OperationType.buy,
          '2026-02-03',
          account: f.account2,
          qty: '100',
          price: '20',
        ),
      );
      await f.add(
        f.draft(
          OperationType.sell,
          '2026-03-10',
          account: f.account2,
          qty: '100',
          price: '25',
        ),
      );
      final query = PortfolioQuery(
        f.repos,
        wallClock: f.t.wall.clock,
        useIsolate: true,
      );
      final snap = await query.load();
      final plain = await f.query.load();
      expect(snap.dataKey, plain.dataKey);
      expect(
        snap.taxLedger.realizations.single.result,
        plain.taxLedger.realizations.single.result,
      );
      expect(snap.taxLedger.realizations.single.result, dec('1000'));
      expect(
        snap.performance('BRL').invested,
        plain.performance('BRL').invested,
      );
    },
  );

  test('renda passiva num isolate', () async {
    final f = await PortfolioFixture.open();
    addTearDown(f.t.close);
    await f.add(
      f.draft(OperationType.buy, '2026-03-02', qty: '100', price: '30'),
    );
    final market = MarketRepository(f.t.db);
    await market.replaceEvents('PETR4', 'B3', 'b3_events', [
      CorporateEvent(
        symbol: 'PETR4',
        market: 'B3',
        kind: CorporateEventKind.cashDividend,
        comDate: LocalDate(2026, 4, 1),
        exDate: LocalDate(2026, 4, 2),
        paymentDate: LocalDate(2026, 4, 20),
        amount: Decimal.parse('0.5'),
        source: 'b3_events',
        seq: 0,
        status: CorporateEventStatus.paid,
        collectedAt: '2026-10-01T12:00:00.000Z',
      ),
    ]);
    final snap = await f.query.load();
    final inIsolate = await PassiveIncomeService(
      f.repos,
      market,
      useIsolate: true,
    ).load(snap);
    final plain = await PassiveIncomeService(f.repos, market).load(snap);
    expect(inIsolate.match.suggestions, hasLength(1));
    expect(
      inIsolate.match.suggestions.single.gross,
      plain.match.suggestions.single.gross,
    );
    expect(inIsolate.match.suggestions.single.gross, dec('50'));
  });

  test('save gerado, lido e mesclado em isolates', () async {
    final tmp = Directory.systemTemp.createTempSync('patrion_isolate_test_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final a = await SyncPc.open('PC-A', tmp, useIsolate: true);
    final b = await SyncPc.open('PC-B', tmp, useIsolate: true);
    addTearDown(a.t.close);
    addTearDown(b.t.close);
    // O mesmo cadastro criado nos dois PCs: a mesclagem unifica e grava
    // um apelido com id novo (gerado no isolate).
    final instA = await a.institution('Corretora Exemplo');
    final accA = await a.account(instA, 'Principal');
    final stock = await a.stock('ATIV3');
    await a.buy(accA, stock, '100');
    await b.institution('Corretora Exemplo');

    final bytes = await a.export();
    final preview = await b.preview(bytes);
    expect(preview.manifest.deviceId, a.deviceId);
    expect(preview.plan.unifications, isNotEmpty);
    await b.save.apply(preview);
    final ops = await b.repos.operations.all();
    expect(ops.single.quantity, dec('100'));
  });
}
