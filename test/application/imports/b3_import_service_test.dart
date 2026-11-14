import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/imports/b3_import_service.dart';
import 'package:patrion/core/errors/app_error.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/imports/b3_import_plan.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/portfolio/portfolio_calculator.dart';
import 'package:patrion/infrastructure/imports/xlsx_reader.dart';

import '../../helpers/portfolio_fixture.dart';
import '../../helpers/xlsx_builder.dart';

// Dados fictícios no formato da Área do Investidor. A instituição do
// extrato casa com a "Corretora Exemplo" do fixture.
const _corretora = 'CORRETORA EXEMPLO CCTVM S/A';
const _nova = 'NOVA CORRETORA DTVM LTDA';

StatementFile _negociacao(
  List<List<Object?>> rows, {
  String name = 'negociacao.xlsx',
}) => StatementFile(
  name,
  buildXlsx({
    'Negociação': [negociacaoHeader, ...rows],
  }),
);

StatementFile _movimentacao(List<List<Object?>> rows) => StatementFile(
  'movimentacao.xlsx',
  buildXlsx({
    'Movimentação': [movimentacaoHeader, ...rows],
  }),
);

StatementFile _posicao(List<List<Object?>> rows) => StatementFile(
  'posicao-2026-11-13.xlsx',
  buildXlsx({
    'Acoes': [posicaoHeader, ...rows],
  }),
);

List<Object?> _trade(
  String date,
  String side,
  String code,
  num qty,
  num price, {
  String inst = _corretora,
}) => [date, side, 'Mercado à Vista', '-', inst, code, qty, price, qty * price];

void main() {
  late PortfolioFixture f;
  late B3ImportService service;
  late int backups;
  late List<String> lookedUp;

  setUp(() async {
    f = await PortfolioFixture.open();
    backups = 0;
    lookedUp = [];
    service = B3ImportService(
      f.repos,
      f.registry,
      readSheets: XlsxReader.read,
      resolveTicker: (symbol) async {
        lookedUp.add(symbol);
        if (symbol != 'ABCD3') return null;
        return const B3AssetInfo(
          symbol: 'ABCD3',
          name: 'Empresa Fictícia S.A.',
          assetClass: AssetClass.stockBr,
        );
      },
      backupBeforeImport: () async => backups++,
      wallClock: f.t.wall.clock,
    );
  });

  tearDown(() => f.t.close());

  test('lê, mostra a prévia e só grava depois da confirmação', () async {
    final session = await service.load([
      _negociacao([
        _trade('05/03/2025', 'Compra', 'ABCD3F', 30, 10.5),
        _trade('06/03/2025', 'Compra', 'PETR4', 100, 30),
        _trade('07/03/2025', 'Venda', 'PETR4', 40, 32),
      ]),
      _movimentacao([
        [
          'Credito',
          '10/04/2025',
          'Dividendo',
          'PETR4 - PETROLEO EXEMPLO',
          _corretora,
          60,
          0.5,
          30,
        ],
        [
          'Credito',
          '08/03/2025',
          'Transferência - Liquidação',
          'PETR4 - PETROLEO EXEMPLO',
          _corretora,
          100,
          30,
          3000,
        ],
      ]),
      StatementFile(
        'outra.xlsx',
        buildXlsx({
          'Plan1': [
            ['x'],
          ],
        }),
      ),
    ]);
    expect(session.unrecognized, ['outra.xlsx']);
    // Só o ticker que falta vai para a consulta.
    expect(lookedUp, ['ABCD3']);

    final plan = await service.preview(session);
    expect(plan.ready, hasLength(4));
    expect(plan.newAssets.single.name, 'Empresa Fictícia S.A.');
    expect(plan.skipped.single.reason, contains('Negociação'));
    // Nada foi gravado pela prévia.
    final before = await f.repos.operations.all();
    expect(before, isEmpty);

    final result = await service.commit(session, const B3ImportOptions());
    expect(result.operations, 4);
    expect(backups, 1);
    final ops = await f.repos.operations.all();
    expect(ops, hasLength(4));
    expect(ops.every((o) => o.origin == OperationOrigin.csvImport), isTrue);
    expect(ops.every((o) => o.accountId == f.account), isTrue);
    final abcd = (await f.repos.assets.all()).firstWhere(
      (a) => a.symbol == 'ABCD3',
    );
    expect(abcd.priceSource, PriceSource.market);
    expect(result.newAssetIds, [abcd.id]);
    final petrBuy = ops.firstWhere(
      (o) => o.assetId == f.petr && o.type == OperationType.buy,
    );
    expect(petrBuy.amount, dec('3000'));
    expect(petrBuy.fees, dec('0'));

    // De novo: tudo duplicado, nada a gravar.
    final again = await service.preview(session);
    expect(again.duplicates, hasLength(4));
    expect(again.canCommit, isFalse);
    expect(
      () => service.commit(session, const B3ImportOptions()),
      throwsA(isA<DataError>()),
    );
  });

  test('instituição nova é criada pelo nome do extrato', () async {
    final session = await service.load([
      _negociacao([
        _trade('05/03/2025', 'Compra', 'PETR4', 10, 30, inst: _nova),
      ]),
    ]);
    final plan = await service.preview(session);
    expect(plan.institutions.single.chosenId, isNull);
    await service.commit(session, const B3ImportOptions());
    final created = (await f.repos.institutions.all()).firstWhere(
      (i) => i.name == _nova,
    );
    final accounts = await f.repos.accounts.ofInstitution(created.id);
    expect(accounts.single.name, 'Principal');
    final op = (await f.repos.operations.all()).single;
    expect(op.accountId, accounts.single.id);
  });

  test(
    'saldo inicial da Posição grava antes das operações do mesmo dia',
    () async {
      final session = await service.load([
        _negociacao([
          _trade('05/03/2025', 'Venda', 'PETR4', 50, 30),
          _trade('05/03/2025', 'Compra', 'PETR4', 10, 28),
        ]),
        _posicao([
          [
            'PETR4 - EMPRESA',
            _corretora,
            '1',
            'PETR4',
            null,
            null,
            'PN',
            null,
            60,
          ],
        ]),
      ]);
      final plan = await service.preview(session);
      final key = plan.initialBalances.single.key;
      expect(plan.initialBalances.single.quantity, dec('100'));
      await expectLater(
        service.commit(session, const B3ImportOptions()),
        throwsA(isA<DataError>()),
      );
      expect(backups, 0);

      final result = await service.commit(
        session,
        B3ImportOptions(initialPrices: {key: dec('25')}),
      );
      expect(result.initialBalances, 1);
      final ops = await f.repos.operations.all();
      final saldo = ops.firstWhere(InitialBalance.isInitial);
      expect(saldo.tradeDate, LocalDate(2025, 3, 5));
      // No mesmo dia, o saldo vem primeiro, depois a compra e a venda.
      final ordered = [...ops]..sort(Operation.chronological);
      expect(ordered.map((o) => o.type), [
        OperationType.buy,
        OperationType.buy,
        OperationType.sell,
      ]);
      expect(InitialBalance.isInitial(ordered.first), isTrue);
      final calc = PortfolioCalculator.compute(operations: ops);
      expect(calc.issues, isEmpty);
      expect(calc.positions.single.quantity, dec('60'));
    },
  );

  test('substitui o saldo inicial do cadastro rápido pelo histórico', () async {
    // Saldo como o cadastro rápido grava (M-01).
    final saldo = await f.repos.operations.create(
      OperationDraft(
        accountId: f.account,
        assetId: f.petr,
        type: OperationType.buy,
        tradeDate: LocalDate(2026, 10, 22),
        currency: 'BRL',
        quantity: dec('100'),
        unitPrice: dec('28'),
        notes: InitialBalance.note,
      ),
    );
    final session = await service.load([
      _negociacao([
        _trade('05/03/2024', 'Compra', 'PETR4', 70, 25),
        _trade('05/03/2025', 'Compra', 'PETR4', 30, 31),
      ]),
    ]);
    final plan = await service.preview(session);
    expect(plan.replacements.single.selected, isTrue);
    final result = await service.commit(session, const B3ImportOptions());
    expect(result.replaced, 1);
    final ops = await f.repos.operations.all();
    expect(ops.any((o) => o.id == saldo), isFalse);
    final calc = PortfolioCalculator.compute(operations: ops);
    expect(calc.positions.single.quantity, dec('100'));
  });

  test('posição negativa cancela tudo: nada é gravado', () async {
    final session = await service.load([
      _negociacao([_trade('05/03/2025', 'Venda', 'PETR4', 10, 30)]),
    ]);
    await expectLater(
      service.commit(session, const B3ImportOptions()),
      throwsA(
        isA<DataError>().having(
          (e) => e.message,
          'message',
          contains('PETR4 ficaria com posição negativa'),
        ),
      ),
    );
    expect(await f.repos.operations.all(), isEmpty);
  });

  test('transferência de custódia grava as duas pontas ligadas', () async {
    final session = await service.load([
      _negociacao([_trade('05/03/2025', 'Compra', 'PETR4', 10, 30)]),
      _movimentacao([
        [
          'Debito',
          '10/05/2025',
          'Transferência',
          'PETR4 - X',
          _corretora,
          10,
          null,
          null,
        ],
        [
          'Credito',
          '10/05/2025',
          'Transferência',
          'PETR4 - X',
          _nova,
          10,
          null,
          null,
        ],
      ]),
    ]);
    await service.commit(session, const B3ImportOptions());
    final ops = await f.repos.operations.all();
    final legs = ops.where((o) => o.type.isTransfer).toList();
    expect(legs, hasLength(2));
    expect(legs.first.transferGroupId, legs.last.transferGroupId);
    final calc = PortfolioCalculator.compute(operations: ops);
    expect(calc.issues, isEmpty);
  });
}
