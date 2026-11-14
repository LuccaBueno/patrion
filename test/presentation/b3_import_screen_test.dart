import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:patrion/application/imports/b3_import_service.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/infrastructure/imports/xlsx_reader.dart';
import 'package:patrion/presentation/providers.dart';
import 'package:patrion/presentation/services/file_dialogs.dart';

import '../helpers/app_harness.dart';
import '../helpers/portfolio_fixture.dart';
import '../helpers/test_database.dart';
import '../helpers/xlsx_builder.dart';

class _Dialogs implements FileDialogs {
  _Dialogs(this.files);

  final List<String> files;

  @override
  Future<List<String>> pickFiles({
    required String dialogTitle,
    required List<String> extensions,
  }) async => files;

  @override
  Future<String?> pickFile({
    required String dialogTitle,
    required List<String> extensions,
  }) async => files.firstOrNull;

  @override
  Future<String?> pickDirectory({required String dialogTitle}) async => null;

  @override
  Future<String?> saveBytes({
    required String dialogTitle,
    required String suggestedName,
    required String extension,
    required Uint8List bytes,
  }) async => null;
}

// Dados fictícios no formato da Área do Investidor.
const _corretora = 'CORRETORA EXEMPLO CCTVM S/A';

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('patrion_b3_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  testWidgets('prévia, preço do saldo inicial e confirmação', (tester) async {
    final t = (await tester.runAsync(TestDb.open))!;
    final f = (await tester.runAsync(() => PortfolioFixture.open(db: t)))!;
    final negociacao = p.join(tmp.path, 'negociacao.xlsx');
    final posicao = p.join(tmp.path, 'posicao-2026-11-13.xlsx');
    File(negociacao).writeAsBytesSync(
      buildXlsx({
        'Negociação': [
          negociacaoHeader,
          [
            '05/03/2025',
            'Compra',
            'Mercado à Vista',
            '-',
            _corretora,
            'PETR4',
            10,
            30,
            300,
          ],
        ],
      }),
    );
    File(posicao).writeAsBytesSync(
      buildXlsx({
        'Acoes': [
          posicaoHeader,
          [
            'PETR4 - EMPRESA',
            _corretora,
            '1',
            'PETR4',
            null,
            null,
            'PN',
            null,
            25,
          ],
        ],
      }),
    );
    final h = AppHarness(tester, t);
    await h.run(
      () async {
        await h.press(find.byKey(const Key('b3-pick')));
        await h.pumpUntil(find.byKey(const Key('b3-summary')));
        expect(
          find.textContaining('As compras vêm sem custos'),
          findsOneWidget,
        );
        expect(find.textContaining('1 novo(s)'), findsOneWidget);
        expect(find.text('Saldos iniciais propostos'), findsOneWidget);
        // Sem o preço do saldo inicial, não dá para confirmar.
        final commit = find.byKey(const Key('b3-commit'));
        expect(tester.widget<FilledButton>(commit).onPressed, isNull);

        final price = find.byKey(const Key('b3-price-PETR4|exemplo'));
        await tester.ensureVisible(price);
        await tester.enterText(price, '22,50');
        await h.settle();
        expect(tester.widget<FilledButton>(commit).onPressed, isNotNull);
        expect(find.text('Importar (2)'), findsOneWidget);

        await h.press(commit);
        await h.pumpUntil(find.text('Importar'));
        await h.press(find.widgetWithText(FilledButton, 'Importar'));
        await h.pumpUntil(find.textContaining('lançamento(s) importado(s)'));
      },
      location: '/operacoes/importar-b3',
      overrides: [
        fileDialogsProvider.overrideWithValue(_Dialogs([negociacao, posicao])),
        b3ImportServiceProvider.overrideWith(
          (ref) => B3ImportService(
            ref.watch(portfolioRepositoriesProvider),
            ref.watch(registryServiceProvider),
            readSheets: XlsxReader.read,
            wallClock: t.wall.clock,
          ),
        ),
      ],
    );
    final ops = (await tester.runAsync(f.repos.operations.all))!;
    expect(ops, hasLength(2));
    final saldo = ops.firstWhere(InitialBalance.isInitial);
    expect(saldo.quantity, dec('15'));
    expect(saldo.unitPrice, dec('22.5'));
    await tester.runAsync(t.close);
  });

  testWidgets('Operações tem o botão "Importar da B3"', (tester) async {
    final t = (await tester.runAsync(TestDb.open))!;
    await tester.runAsync(() => PortfolioFixture.open(db: t));
    final h = AppHarness(tester, t);
    await h.run(() async {
      await h.tap(find.byKey(const Key('b3-import')));
      expect(find.text('Escolha os extratos baixados da B3'), findsOneWidget);
    }, location: '/operacoes');
    await tester.runAsync(t.close);
  });
}
