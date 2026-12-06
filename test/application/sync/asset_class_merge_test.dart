import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';

import '../../helpers/sync_pc.dart';

/// Ativo com classe diferente nos dois PCs (REVISAO I-6): nos mercados com
/// ticker, a chave natural é símbolo + mercado; a classe é um dado comum, e
/// vale a do registro alterado por último. Dados fictícios; relógios falsos.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late Directory tmp;
  late SyncPc a;
  late SyncPc b;
  late String account;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('patrion_class_merge_');
    a = await SyncPc.open('PC-A', tmp);
    b = await SyncPc.open('PC-B', tmp);
    final institution = await a.institution('Corretora Exemplo');
    account = await a.account(institution, 'Principal');
    await syncBoth(a, b);
  });

  tearDown(() async {
    await a.close();
    await b.close();
    tmp.deleteSync(recursive: true);
  });

  Future<String> create(
    SyncPc pc,
    String symbol,
    AssetClass assetClass, {
    Market market = Market.b3,
  }) {
    pc.tick();
    return pc.registry.createAsset(
      Asset(
        id: '',
        symbol: symbol,
        market: market,
        assetClass: assetClass,
        name: symbol,
        currency: 'BRL',
        country: 'BR',
      ),
    );
  }

  test('ETF num PC e ação (estimada) no outro viram um único ativo, com a '
      'classe do registro mais recente', () async {
    final etfA = await create(a, 'ETFX11', AssetClass.etfBr);
    final opA = await a.buy(account, etfA, '10');
    final stockB = await create(b, 'ETFX11', AssetClass.stockBr);
    final opB = await b.buy(account, stockB, '5');
    // A corrige a classe depois de B ter criado o seu: a de A é a mais
    // recente.
    a.tick(const Duration(hours: 2));
    b.tick(const Duration(hours: 1));
    final etf = (await a.repos.assets.byId(etfA))!;
    a.tick();
    await a.registry.updateAsset(
      Asset(
        id: etf.id,
        symbol: etf.symbol,
        market: etf.market,
        assetClass: AssetClass.etfBr,
        name: 'ETF exemplo',
        currency: etf.currency,
        country: etf.country,
      ),
    );

    final preview = await b.preview(await a.export());
    expect(preview.plan.unifications, hasLength(1));
    await b.save.apply(preview);
    await a.import(await b.export());

    for (final pc in [a, b]) {
      final alive = (await pc.repos.assets.all())
          .where((x) => x.symbol == 'ETFX11')
          .toList();
      expect(alive, hasLength(1), reason: pc.name);
      expect(alive.single.assetClass, AssetClass.etfBr, reason: pc.name);
      expect(alive.single.name, 'ETF exemplo', reason: pc.name);
      for (final op in [opA, opB]) {
        expect(
          (await pc.repos.operations.byId(op))!.assetId,
          alive.single.id,
          reason: pc.name,
        );
      }
    }
    expect(await b.dump(), await a.dump());
    expect((await b.preview(await a.export())).plan.totalChanges, 0);
  });

  test('save de uma versão anterior, com o mesmo ticker em duas classes, é '
      'unificado ao importar', () async {
    // Na 1.7.1, a chave tinha a classe: um banco podia ter os dois. O
    // repositório grava direto, sem a validação do cadastro.
    a.tick();
    final etf = await a.repos.assets.create(
      const Asset(
        id: '',
        symbol: 'DUPL11',
        market: Market.b3,
        assetClass: AssetClass.etfBr,
        name: 'DUPL11',
        currency: 'BRL',
        country: 'BR',
      ),
    );
    a.tick();
    final stock = await a.repos.assets.create(
      const Asset(
        id: '',
        symbol: 'DUPL11',
        market: Market.b3,
        assetClass: AssetClass.stockBr,
        name: 'DUPL11',
        currency: 'BRL',
        country: 'BR',
      ),
    );
    await a.buy(account, etf, '10');
    await a.buy(account, stock, '20');

    await b.import(await a.export());
    final alive = (await b.repos.assets.all())
        .where((x) => x.symbol == 'DUPL11')
        .toList();
    expect(alive, hasLength(1));
    final snap = await b.query.load();
    expect(
      snap.state.positions
          .where((p) => p.assetId == alive.single.id)
          .single
          .quantity,
      Decimal.fromInt(30),
    );
    // Volta para A: os dois convergem.
    await a.import(await b.export());
    expect(await b.dump(), await a.dump());
  });

  test('cadastro recusa o mesmo ticker e mercado com outra classe', () async {
    await create(a, 'ATIV3', AssetClass.stockBr);
    await expectLater(create(a, 'ATIV3', AssetClass.bdr), throwsA(anything));
  });

  test('mercado manual continua com a classe na chave', () async {
    await create(
      a,
      'MEU-TITULO',
      AssetClass.bankProduct,
      market: Market.manual,
    );
    await create(b, 'MEU-TITULO', AssetClass.crypto, market: Market.manual);
    final preview = await b.preview(await a.export());
    expect(preview.plan.unifications, isEmpty);
  });
}
