import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/imports/b3_import_plan.dart';
import 'package:patrion/domain/imports/b3_statements.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/portfolio/portfolio_calculator.dart';

import '../../helpers/xlsx_builder.dart';

Decimal d(String s) => Decimal.parse(s);

// Dados fictícios.
const corretora = 'CORRETORA EXEMPLO CCTVM S/A';
const outra = 'OUTRA CORRETORA DTVM LTDA';

List<Object?> trade(
  String date,
  String side,
  String code,
  String qty,
  String price, {
  String market = 'Mercado à Vista',
  String inst = corretora,
}) => [date, side, market, '-', inst, code, qty, price, null];

List<Object?> mov(
  String io,
  String date,
  String kind,
  String product,
  String? qty, {
  String? price,
  String? value,
  String inst = corretora,
}) => [io, date, kind, product, inst, qty, price, value];

List<Object?> pos(String code, String qty, {String inst = corretora}) => [
  '$code - EMPRESA',
  inst,
  '1',
  code,
  null,
  null,
  'ON',
  null,
  qty,
];

B3Statement negociacao(List<List<Object?>> rows, {int file = 0}) =>
    B3StatementParser.parse('negociacao-$file.xlsx', file, [
      SheetRows('Negociação', [
        negociacaoHeader,
        for (final r in rows) [for (final c in r) c?.toString()],
      ]),
    ])!;

B3Statement movimentacao(List<List<Object?>> rows, {int file = 1}) =>
    B3StatementParser.parse('movimentacao-$file.xlsx', file, [
      SheetRows('Movimentação', [
        movimentacaoHeader,
        for (final r in rows) [for (final c in r) c?.toString()],
      ]),
    ])!;

B3Statement posicao(
  List<List<Object?>> rows, {
  int file = 2,
  String sheet = 'Acoes',
}) => B3StatementParser.parse('posicao-2026-11-13.xlsx', file, [
  SheetRows(sheet, [
    posicaoHeader,
    for (final r in rows) [for (final c in r) c?.toString()],
  ]),
])!;

const inst = Institution(
  id: 'i1',
  name: 'Corretora Exemplo',
  kind: InstitutionKind.broker,
  country: 'BR',
);
const acc = Account(
  id: 'a1',
  institutionId: 'i1',
  name: 'Principal',
  kind: AccountKind.brokerage,
  currency: 'BRL',
);
const bbas3 = Asset(
  id: 's1',
  symbol: 'BBAS3',
  market: Market.b3,
  assetClass: AssetClass.stockBr,
  name: 'Empresa Exemplo',
  currency: 'BRL',
  country: 'BR',
);
const knri11 = Asset(
  id: 'f1',
  symbol: 'KNRI11',
  market: Market.b3,
  assetClass: AssetClass.fii,
  name: 'Fundo Exemplo',
  currency: 'BRL',
  country: 'BR',
);

Operation op(
  String id,
  OperationType type,
  LocalDate date, {
  String asset = 's1',
  String qty = '0',
  String? price,
  String? amount,
  String? notes,
}) => Operation(
  id: id,
  accountId: 'a1',
  assetId: asset,
  type: type,
  tradeDate: date,
  currency: 'BRL',
  quantity: d(qty),
  unitPrice: price == null ? null : d(price),
  grossAmount: amount == null ? null : d(amount),
  notes: notes,
);

B3ImportPlan plan(
  List<B3Statement> statements, {
  List<Operation> ops = const [],
  List<Asset> assets = const [bbas3, knri11],
  B3ImportOptions options = const B3ImportOptions(),
}) => B3ImportPlanner.plan(
  B3ImportInput(
    statements: statements,
    institutions: const [inst],
    accounts: const [acc],
    assets: assets,
    operations: ops,
    today: LocalDate(2026, 11, 14),
  ),
  options,
);

void main() {
  test('instituição do extrato casa com a cadastrada pelo nome', () {
    expect(
      B3ImportPlanner.institutionKey(corretora),
      B3ImportPlanner.institutionKey('Corretora Exemplo'),
    );
    expect(B3ImportPlanner.institutionKey('XP INVESTIMENTOS CCTVM S/A'), 'xp');
    final p = plan([
      negociacao([trade('05/03/2025', 'Compra', 'BBAS3', '10', '20')]),
    ]);
    expect(p.institutions.single.chosenId, 'i1');
    expect(p.ready.single.accountRef, 'inst:i1');
  });

  test(
    'compras, vendas e proventos; liquidação e desconhecidos não entram',
    () {
      final p = plan([
        negociacao([
          trade('05/03/2025', 'Compra', 'BBAS3F', '10', '20'),
          trade('06/03/2025', 'Venda', 'BBAS3', '4', '22'),
          trade(
            '06/03/2025',
            'Compra',
            'PETRA123',
            '100',
            '1',
            market: 'Opção de Compra',
          ),
        ]),
        movimentacao([
          mov(
            'Credito',
            '07/03/2025',
            'Transferência - Liquidação',
            'BBAS3 - EMPRESA',
            '10',
          ),
          mov(
            'Credito',
            '10/04/2025',
            'Dividendo',
            'BBAS3 - EMPRESA',
            '6',
            value: '3,00',
          ),
          mov(
            'Credito',
            '11/04/2025',
            'Juros Sobre Capital Próprio',
            'BBAS3 - EMPRESA',
            '6',
            value: '2,55',
          ),
          mov(
            'Credito',
            '12/04/2025',
            'Rendimento',
            'KNRI11 - FUNDO',
            '5',
            value: '4,00',
          ),
          mov(
            'Credito',
            '13/04/2025',
            'Rendimento',
            'BBAS3 - EMPRESA',
            '6',
            value: '1,00',
          ),
          mov(
            'Debito',
            '14/04/2025',
            'Cessão de Direitos',
            'BBAS3 - EMPRESA',
            '1',
          ),
          mov('Credito', '15/04/2025', 'Coisa Nova', 'BBAS3 - EMPRESA', '1'),
          mov(
            'Credito',
            '16/04/2025',
            'Juros',
            'Tesouro Selic 2029',
            '1',
            value: '9',
          ),
        ]),
      ]);
      expect(p.ready.map((e) => e.type), [
        OperationType.buy,
        OperationType.sell,
        OperationType.dividend,
        OperationType.jcp,
        OperationType.fiiIncome,
        OperationType.dividend,
      ]);
      expect(p.ready.first.symbol, 'BBAS3');
      expect(p.ready.first.amount, d('200'));
      expect(p.ready.elementAt(3).notes, contains('líquido'));
      final reasons = p.skipped.map((s) => s.reason).join('\n');
      expect(reasons, contains('Mercado não suportado'));
      expect(reasons, contains('Negociação'));
      expect(reasons, contains('Direitos'));
      expect(reasons, contains('não reconhecido: "Coisa Nova"'));
      expect(reasons, contains('Tesouro Direto'));
      expect(p.skipped, hasLength(5));
    },
  );

  test('duplicatas por contagem: três compras iguais, uma já registrada', () {
    final row = trade('05/03/2025', 'Compra', 'BBAS3', '10', '20');
    final p = plan(
      [
        negociacao([row, row, row]),
      ],
      ops: [
        op(
          'o1',
          OperationType.buy,
          LocalDate(2025, 3, 5),
          qty: '10',
          price: '20',
        ),
      ],
    );
    expect(p.duplicates, hasLength(1));
    expect(p.ready, hasLength(2));
  });

  test('o mesmo lançamento em dois arquivos do mesmo tipo conta uma vez', () {
    final row = trade('05/03/2025', 'Compra', 'BBAS3', '10', '20');
    final p = plan([
      negociacao([row, row], file: 0),
      negociacao([row], file: 1),
    ]);
    expect(p.ready, hasLength(2));
    expect(p.warnings.join(), contains('mais de um arquivo'));
  });

  test('ativo novo: classe pela aba da Posição ou estimada pelo código', () {
    final p = plan([
      negociacao([
        trade('05/03/2025', 'Compra', 'ABCD11', '10', '20'),
        trade('05/03/2025', 'Compra', 'WXYZ34', '1', '50'),
      ]),
      posicao([pos('ABCD11', '10'), pos('WXYZ34', '1')], sheet: 'ETF'),
    ], assets: const []);
    final classes = {for (final a in p.newAssets) a.symbol: a.assetClass};
    expect(classes, {'ABCD11': AssetClass.etfBr, 'WXYZ34': AssetClass.etfBr});
    expect(p.newAssets.every((a) => a.estimated), isTrue);

    final noPosition = plan([
      negociacao([trade('05/03/2025', 'Compra', 'WXYZ34', '1', '50')]),
    ], assets: const []);
    expect(noPosition.newAssets.single.assetClass, AssetClass.bdr);
  });

  group('eventos', () {
    test('desdobro com posição conhecida: proporção pela posição antes', () {
      final p = plan([
        negociacao([trade('05/03/2025', 'Compra', 'BBAS3', '100', '20')]),
        movimentacao([
          mov('Credito', '10/06/2025', 'Desdobro', 'BBAS3 - EMPRESA', '100'),
          mov(
            'Credito',
            '11/06/2025',
            'Bonificação em Ativos',
            'BBAS3 - EMPRESA',
            '20',
            price: '5',
          ),
          mov('Debito', '12/06/2025', 'Grupamento', 'BBAS3 - EMPRESA', '165'),
        ]),
      ]);
      final split = p.ready.firstWhere((e) => e.type == OperationType.split);
      expect((split.ratioFrom, split.ratioTo), (d('100'), d('200')));
      final bonus = p.ready.firstWhere(
        (e) => e.type == OperationType.bonusShares,
      );
      expect(bonus.amount, d('100'));
      final group = p.ready.firstWhere(
        (e) => e.type == OperationType.reverseSplit,
      );
      expect((group.ratioFrom, group.ratioTo), (d('220'), d('55')));
    });

    test('evento da Movimentação vale antes das operações do dia', () {
      // 100 cotas antes. No dia do desdobro (crédito de 100), compra de 50
      // em ações novas e venda de 30, digitada antes da compra.
      final existing = [
        op(
          'e1',
          OperationType.sell,
          LocalDate(2025, 6, 10),
          qty: '30',
          price: '11',
        ),
        op(
          'e2',
          OperationType.buy,
          LocalDate(2025, 6, 2),
          qty: '100',
          price: '20',
        ),
        op(
          'e3',
          OperationType.buy,
          LocalDate(2025, 6, 10),
          qty: '50',
          price: '10.5',
        ),
      ];
      final p = plan([
        movimentacao([
          mov('Credito', '10/06/2025', 'Desdobro', 'BBAS3 - EMPRESA', '100'),
        ]),
        posicao([pos('BBAS3', '220')]),
      ], ops: existing);
      final split = p.ready.single;
      // Antes do desdobro: só as 100 da véspera (1 para 2).
      expect((split.ratioFrom, split.ratioTo), (d('100'), d('200')));
      expect(p.checks.single.ok, isTrue);
      final recorded = [
        ...existing,
        Operation(
          id: 'n1',
          accountId: 'a1',
          assetId: 's1',
          type: OperationType.split,
          tradeDate: LocalDate(2025, 6, 10),
          currency: 'BRL',
          ratioFrom: split.ratioFrom,
          ratioTo: split.ratioTo,
        ),
      ];
      final state = PortfolioCalculator.compute(operations: recorded);
      expect(state.issues, isEmpty);
      expect(state.positions.single.quantity, d('220'));
    });

    test('sem posição antes do evento: não importa e diz o motivo', () {
      final p = plan([
        movimentacao([
          mov('Credito', '10/06/2025', 'Desdobro', 'BBAS3 - EMPRESA', '100'),
        ]),
      ]);
      expect(p.ready, isEmpty);
      expect(p.skipped.single.reason, B3ImportPlanner.unknownPosition);
    });

    test('Posição não bate: histórico incompleto, o evento não entra', () {
      final p = plan([
        negociacao([trade('05/03/2025', 'Compra', 'BBAS3', '100', '20')]),
        movimentacao([
          mov('Credito', '10/06/2025', 'Desdobro', 'BBAS3 - EMPRESA', '100'),
        ]),
        posicao([pos('BBAS3', '300')]),
      ]);
      expect(p.ready.map((e) => e.type), [OperationType.buy]);
      expect(p.skipped.single.reason, B3ImportPlanner.incompleteHistory);
      // O saldo inicial cobre a diferença sem o evento.
      expect(p.initialBalances.single.quantity, d('200'));
    });

    test('Posição bate: o evento entra', () {
      final p = plan([
        negociacao([trade('05/03/2025', 'Compra', 'BBAS3', '100', '20')]),
        movimentacao([
          mov('Credito', '10/06/2025', 'Desdobro', 'BBAS3 - EMPRESA', '100'),
        ]),
        posicao([pos('BBAS3', '200')]),
      ]);
      expect(p.ready.map((e) => e.type), [
        OperationType.buy,
        OperationType.split,
      ]);
      expect(p.initialBalances, isEmpty);
      expect(p.checks.single.ok, isTrue);
    });
  });

  group('precisão do grupamento (I-8)', () {
    // Grupamento de 3 para 1 sobre 100 cotas: 33,333… (dízima). A prévia e o
    // motor precisam chegar ao mesmo número.
    Operation reverse(String id, LocalDate date) => Operation(
      id: id,
      accountId: 'a1',
      assetId: 's1',
      type: OperationType.reverseSplit,
      tradeDate: date,
      currency: 'BRL',
      ratioFrom: d('3'),
      ratioTo: d('1'),
    );

    test('venda de tudo depois do grupamento: sem resíduo nem saldo '
        'inicial falso', () {
      final buy = op(
        'e1',
        OperationType.buy,
        LocalDate(2025, 1, 6),
        qty: '100',
        price: '10',
      );
      final group = reverse('e2', LocalDate(2025, 2, 3));
      // "Vender tudo" preenche a quantidade calculada pelo motor.
      final all = PortfolioCalculator.compute(operations: [buy, group])
          .positions
          .single
          .quantity;
      expect(all.toString(), '33.33333333333333333333');
      final sell = op(
        'e3',
        OperationType.sell,
        LocalDate(2025, 3, 3),
        qty: all.toString(),
        price: '30',
      );
      final existing = [buy, group, sell];
      expect(PortfolioCalculator.compute(operations: existing).issues, isEmpty);

      final p = plan([
        negociacao([trade('05/05/2025', 'Compra', 'BBAS3', '10', '31')]),
        posicao([pos('BBAS3', '10')]),
      ], ops: existing);
      // Antes, a prévia usava 10 casas: 33,3333333333 − 33,333…33 deixava
      // −0,0000000000333 e propunha um saldo inicial dessa diferença.
      expect(p.initialBalances, isEmpty);
      expect(p.checks.single.computed, d('10'));
      expect(p.checks.single.ok, isTrue);
    });

    test('quantidade da prévia igual à do motor depois do grupamento', () {
      final existing = [
        op(
          'e1',
          OperationType.buy,
          LocalDate(2025, 1, 6),
          qty: '100',
          price: '10',
        ),
        reverse('e2', LocalDate(2025, 2, 3)),
      ];
      final p = plan([
        negociacao([trade('05/05/2025', 'Compra', 'BBAS3', '5', '31')]),
        posicao([pos('BBAS3', '38')]),
      ], ops: existing);
      final engine = PortfolioCalculator.compute(
        operations: [
          ...existing,
          op(
            'n1',
            OperationType.buy,
            LocalDate(2025, 5, 5),
            qty: '5',
            price: '31',
          ),
        ],
      ).positions.single.quantity;
      expect(engine, d('38.33333333333333333333'));
      // Antes: 38,3333333333 (10 casas) na prévia.
      expect(p.checks.single.computed, engine);
    });
  });

  group('Posição e saldo inicial', () {
    test('diferença vira saldo inicial na data do primeiro lançamento', () {
      final statements = [
        negociacao([
          trade('05/03/2025', 'Compra', 'BBAS3', '50', '20'),
          trade('06/03/2025', 'Venda', 'BBAS3', '10', '21'),
        ]),
        posicao([pos('BBAS3', '70')]),
      ];
      final p = plan(statements);
      final b = p.initialBalances.single;
      expect(b.quantity, d('30'));
      expect(b.date, LocalDate(2025, 3, 5));
      expect(b.price, isNull);
      expect(p.missingPrices, isTrue);
      expect(p.canCommit, isFalse);
      expect(p.checks.single.ok, isTrue);

      final withPrice = plan(
        statements,
        options: B3ImportOptions(initialPrices: {b.key: d('15')}),
      );
      expect(withPrice.canCommit, isTrue);
      expect(withPrice.acceptedBalances.single.price, d('15'));

      final skipped = plan(
        statements,
        options: B3ImportOptions(skipInitial: {b.key}),
      );
      expect(skipped.canCommit, isTrue);
      expect(skipped.checks.single.ok, isFalse);
    });

    test('mais cotas que a Posição gera aviso', () {
      final p = plan(
        [
          negociacao([trade('05/03/2025', 'Compra', 'BBAS3', '50', '20')]),
          posicao([pos('BBAS3', '50')]),
        ],
        ops: [
          op(
            'o1',
            OperationType.buy,
            LocalDate(2024, 1, 2),
            qty: '5',
            price: '10',
          ),
        ],
      );
      expect(p.checks.single.computed, d('55'));
      expect(p.warnings.join(), contains('mais cotas do que a Posição'));
    });

    test('ativo só na Posição: saldo na data da Posição', () {
      final p = plan([
        posicao([pos('KNRI11', '8')]),
      ]);
      expect(p.initialBalances.single.date, LocalDate(2026, 11, 13));
    });
  });

  group('saldo inicial já registrado', () {
    final saldo = op(
      'saldo',
      OperationType.buy,
      LocalDate(2026, 10, 22),
      qty: '100',
      price: '18',
      notes: InitialBalance.note,
    );
    final history = negociacao([
      trade('05/03/2024', 'Compra', 'BBAS3', '60', '15'),
      trade('05/03/2025', 'Compra', 'BBAS3', '40', '20'),
    ]);

    test('o histórico explica o saldo: substituição marcada', () {
      final p = plan([history], ops: [saldo]);
      final r = p.replacements.single;
      expect(r.matches, isTrue);
      expect(r.selected, isTrue);
      expect(p.writeCount, 3);
    });

    test('com a Posição, marcada quando a Posição bate com o saldo', () {
      final p = plan(
        [
          history,
          posicao([pos('BBAS3', '100')]),
        ],
        ops: [saldo],
      );
      expect(p.replacements.single.selected, isTrue);
      expect(p.initialBalances, isEmpty);
      expect(p.checks.single.ok, isTrue);

      final off = plan(
        [
          history,
          posicao([pos('BBAS3', '100')]),
        ],
        ops: [saldo],
        options: const B3ImportOptions(replaceInitial: {'saldo': false}),
      );
      expect(off.checks.single.computed, d('200'));
    });

    test('falta histórico: o preço do saldo substituído preenche o novo', () {
      final p = plan(
        [
          negociacao([trade('05/03/2025', 'Compra', 'BBAS3', '40', '20')]),
          posicao([pos('BBAS3', '100')]),
        ],
        ops: [saldo],
      );
      expect(p.replacements.single.selected, isTrue);
      final b = p.initialBalances.single;
      expect(b.quantity, d('60'));
      expect(b.price, d('18'));
      expect(b.priceFromReplaced, isTrue);
    });

    test('saldo anterior ao histórico (de uma importação passada) fica', () {
      final p = plan(
        [
          negociacao([trade('05/12/2026', 'Compra', 'BBAS3', '5', '20')]),
        ],
        ops: [saldo],
      );
      expect(p.replacements, isEmpty);
    });
  });

  group('transferência de custódia', () {
    test('débito e crédito em instituições diferentes formam o par', () {
      final p = plan([
        negociacao([trade('05/03/2025', 'Compra', 'BBAS3', '10', '20')]),
        movimentacao([
          mov('Debito', '10/05/2025', 'Transferência', 'BBAS3 - EMPRESA', '10'),
          mov(
            'Credito',
            '10/05/2025',
            'Transferência',
            'BBAS3 - EMPRESA',
            '10',
            inst: outra,
          ),
          mov(
            'Credito',
            '11/05/2025',
            'Transferência',
            'BBAS3 - EMPRESA',
            '3',
            inst: outra,
          ),
        ]),
      ]);
      final t = p.ready.firstWhere((e) => e.isTransfer);
      expect(t.accountRef, 'inst:i1');
      expect(t.toAccountRef, 'new:${B3ImportPlanner.institutionKey(outra)}');
      expect(p.skipped.single.reason, contains('sem a outra ponta'));
      expect(
        p.institutions.firstWhere((i) => i.fileName == outra).chosenId,
        isNull,
      );
    });

    test('escolher a instituição cadastrada para o destino', () {
      final key = B3ImportPlanner.institutionKey(outra);
      final p = plan([
        negociacao([
          trade('05/03/2025', 'Compra', 'BBAS3', '10', '20', inst: outra),
        ]),
      ], options: B3ImportOptions(institutions: {key: 'i1'}));
      expect(p.ready.single.accountRef, 'inst:i1');
    });
  });
}
