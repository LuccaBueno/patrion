import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/time/local_date.dart';
import 'package:patrion/domain/portfolio/codes.dart';
import 'package:patrion/domain/portfolio/entities.dart';
import 'package:patrion/domain/portfolio/operation_type.dart';
import 'package:patrion/domain/tax/cnpj.dart';
import 'package:patrion/domain/tax/irpf_report.dart';
import 'package:patrion/domain/tax/irpf_rules.dart';
import 'package:patrion/domain/tax/tax_settings.dart';

/// Relatório para a declaração anual (IR parte A; FORMULAS §19). Dados
/// fictícios, datas fixas; os CNPJs são números de exemplo com dígitos
/// válidos.
Decimal d(String s) => Decimal.parse(s);

const accA = 'conta-a';
const accB = 'conta-b';
const wallet = 'carteira';
const cnpjAcao = '11222333000181';
const cnpjCorretoraA = '12ABC34501DE35';

Asset _asset(
  String id,
  AssetClass c, {
  String? symbol,
  String currency = 'BRL',
  Market? market,
}) => Asset(
  id: id,
  symbol: symbol ?? id.toUpperCase(),
  market:
      market ??
      switch (c) {
        AssetClass.fixedIncome || AssetClass.bankProduct => Market.manual,
        AssetClass.crypto => Market.crypto,
        AssetClass.stockIntl => Market.nyse,
        _ => Market.b3,
      },
  assetClass: c,
  name: 'Empresa ${id.toUpperCase()}',
  currency: currency,
  country: currency == 'BRL' ? 'BR' : 'US',
);

final assets = {
  'acao1': _asset('acao1', AssetClass.stockBr),
  'acao2': _asset('acao2', AssetClass.stockBr),
  'fii1': _asset('fii1', AssetClass.fii),
  'bdr1': _asset('bdr1', AssetClass.bdr),
  'etf1': _asset('etf1', AssetClass.etfBr),
  'etfrf': _asset('etfrf', AssetClass.etfBr),
  'lci1': _asset('lci1', AssetClass.fixedIncome),
  'btc': _asset('btc', AssetClass.crypto, symbol: 'BTC'),
  'usdt': _asset('usdt', AssetClass.crypto, symbol: 'USDT'),
  'us1': _asset('us1', AssetClass.stockIntl, currency: 'USD'),
};

const institutions = {
  'inst-a': Institution(
    id: 'inst-a',
    name: 'Corretora A',
    kind: InstitutionKind.broker,
    country: 'BR',
  ),
  'inst-b': Institution(
    id: 'inst-b',
    name: 'Corretora B',
    kind: InstitutionKind.broker,
    country: 'BR',
  ),
  'inst-w': Institution(
    id: 'inst-w',
    name: 'Carteira própria',
    kind: InstitutionKind.other,
    country: 'BR',
  ),
};

const accounts = {
  accA: Account(
    id: accA,
    institutionId: 'inst-a',
    name: 'Principal',
    kind: AccountKind.brokerage,
    currency: 'BRL',
  ),
  accB: Account(
    id: accB,
    institutionId: 'inst-b',
    name: 'Principal',
    kind: AccountKind.brokerage,
    currency: 'BRL',
  ),
  wallet: Account(
    id: wallet,
    institutionId: 'inst-w',
    name: 'Hardware',
    kind: AccountKind.cryptoWallet,
    currency: 'BRL',
  ),
};

final lciTerms = FixedIncomeTerms(
  assetId: 'lci1',
  product: FixedIncomeProduct.lci,
  indexer: Indexer.cdi,
  rate: d('90'),
  dayCount: DayCount.bus252,
  issueDate: LocalDate(2024, 1, 10),
  maturityDate: LocalDate(2027, 1, 10),
  liquidity: Liquidity.atMaturity,
  taxRegime: TaxRegime.exempt,
);

var _seq = 0;

void resetSeq() => _seq = 0;
Operation op(
  OperationType type,
  String date, {
  String account = accA,
  String asset = 'acao1',
  String? qty,
  String? price,
  String? gross,
  String fees = '0',
  String taxes = '0',
  String currency = 'BRL',
}) => Operation(
  id: 'op-${(++_seq).toString().padLeft(4, '0')}',
  accountId: account,
  assetId: asset,
  type: type,
  tradeDate: LocalDate.parse(date),
  currency: currency,
  quantity: qty == null ? null : d(qty),
  unitPrice: price == null ? null : d(price),
  grossAmount: gross == null ? null : d(gross),
  fees: d(fees),
  taxes: d(taxes),
);

IrpfAnnualReport report(
  List<Operation> ops, {
  int year = 2025,
  TaxIds taxIds = const TaxIds(),
  TaxSettings settings = const TaxSettings(),
}) => IrpfAnnualReport.compute(
  settings: settings,
  year: year,
  rules: IrpfRules.forYear(year)!,
  operations: ops,
  assets: assets,
  accounts: accounts,
  institutions: institutions,
  fixedIncome: {'lci1': lciTerms},
  taxIds: taxIds,
);

AssetDeclaration bem(IrpfAnnualReport r, String assetId) =>
    r.assets.singleWhere((a) => a.assetId == assetId);

void main() {
  setUp(() => _seq = 0);

  group('Bens e Direitos', () {
    test('ação em duas corretoras: custo por CPF, 31/12 dos dois anos', () {
      final r = report(
        [
          op(OperationType.buy, '2024-05-02', qty: '100', price: '10'),
          op(
            OperationType.buy,
            '2025-02-03',
            account: accB,
            qty: '100',
            price: '20',
          ),
          op(
            OperationType.sell,
            '2025-03-10',
            account: accB,
            qty: '50',
            price: '25',
          ),
        ],
        taxIds: TaxIds(
          assets: {assets['acao1']!.naturalKey: cnpjAcao},
          institutions: {'corretora a': cnpjCorretoraA},
        ),
      );
      final b = bem(r, 'acao1');
      expect(b.code, r.rules.stocks);
      expect('${b.code!.group}.${b.code!.code}', '03.01');
      expect(b.accountId, isNull);
      expect(b.quantityBefore, d('100'));
      expect(b.costBefore, d('1000'));
      // Preço médio por CPF: (1.000 + 2.000) ÷ 200 = 15; vendem-se 50.
      expect(b.quantity, d('150'));
      expect(b.cost, d('2250'));
      expect(b.averagePrice, d('15'));
      expect(b.cnpjOwner, CnpjOwner.issuer);
      expect(b.cnpj, cnpjAcao);
      expect(b.ticker, 'ACAO1');
      expect(
        b.description,
        '150 ações ACAO1 (Empresa ACAO1), custodiadas em Corretora A, CNPJ '
        '12.ABC.345/01DE-35 (100) e Corretora B (50). Custo médio de '
        'R\$ 15,00 por ação. Custo total de aquisição: R\$ 2.250,00.',
      );
      expect(b.warnings, isEmpty);
      expect(b.belowThreshold, isFalse);
    });

    test('posição vendida no ano aparece com situação atual zero', () {
      final r = report([
        op(OperationType.buy, '2024-05-02', qty: '100', price: '30'),
        op(OperationType.sell, '2025-06-02', qty: '100', price: '31'),
      ]);
      final b = bem(r, 'acao1');
      expect(b.costBefore, d('3000'));
      expect(b.cost, Decimal.zero);
      expect(b.description, contains('Posição encerrada em 31/12/2025'));
      expect(b.cnpjMissing, isTrue);
    });

    test('compra e venda dentro do ano não entram nos bens', () {
      final r = report([
        op(OperationType.buy, '2025-05-02', qty: '10', price: '30'),
        op(OperationType.sell, '2025-06-02', qty: '10', price: '31'),
      ]);
      expect(r.assets, isEmpty);
    });

    test('códigos por classe: FII, BDR, LCI, cripto e exterior', () {
      final r = report([
        op(
          OperationType.buy,
          '2025-01-02',
          asset: 'fii1',
          qty: '10',
          price: '100',
        ),
        op(
          OperationType.buy,
          '2025-01-02',
          asset: 'bdr1',
          qty: '10',
          price: '50',
        ),
        op(
          OperationType.contribution,
          '2025-01-02',
          asset: 'lci1',
          gross: '5000',
        ),
        op(
          OperationType.buy,
          '2025-01-02',
          account: wallet,
          asset: 'btc',
          qty: '0.1',
          price: '300000',
        ),
        op(
          OperationType.buy,
          '2025-01-02',
          asset: 'usdt',
          qty: '1000',
          price: '5.5',
        ),
        op(
          OperationType.buy,
          '2025-01-02',
          asset: 'us1',
          qty: '2',
          price: '100',
          currency: 'USD',
        ),
      ]);
      String code(String id) {
        final c = bem(r, id).code!;
        return '${c.group}.${c.code}';
      }

      expect(code('fii1'), '07.03');
      expect(bem(r, 'fii1').cnpjOwner, CnpjOwner.fund);
      expect(code('bdr1'), '04.04');
      expect(code('lci1'), '04.03');
      expect(bem(r, 'lci1').accountId, accA);
      expect(code('btc'), '08.01');
      expect(bem(r, 'btc').cnpjOwner, CnpjOwner.none);
      expect(bem(r, 'btc').description, contains('custódia própria'));
      expect(code('usdt'), '08.03');
      expect(bem(r, 'usdt').cnpjOwner, CnpjOwner.custodian);
      // USDT de R$ 5.500: abaixo do mínimo de R$ 5.000? Não: está acima.
      expect(bem(r, 'usdt').belowThreshold, isFalse);
      expect(code('us1'), '03.01');
      expect(bem(r, 'us1').abroad, isTrue);
      expect(bem(r, 'us1').cnpjOwner, CnpjOwner.none);
      expect(bem(r, 'us1').warnings.single, contains('USD'));
      // Ordem: grupo e código.
      expect(r.assets.map((a) => a.code!.group).toList(), [
        '03',
        '04',
        '04',
        '07',
        '08',
        '08',
      ]);
    });

    test('ações abaixo de R\$ 1.000 de custo ficam marcadas', () {
      final r = report([
        op(OperationType.buy, '2025-05-02', qty: '10', price: '99'),
      ]);
      expect(bem(r, 'acao1').belowThreshold, isTrue);
    });
  });

  test('tipo de ETF: 07.06 (renda variável) e 07.08 (renda fixa); o de '
      'renda fixa fica fora da renda variável', () {
    final ids = TaxIds(
      etfKinds: {
        assets['etf1']!.naturalKey: EtfKind.equity,
        assets['etfrf']!.naturalKey: EtfKind.fixedIncome,
      },
    );
    final r = report([
      op(
        OperationType.buy,
        '2025-01-02',
        asset: 'etf1',
        qty: '10',
        price: '100',
      ),
      op(
        OperationType.buy,
        '2025-01-02',
        asset: 'etfrf',
        qty: '10',
        price: '100',
      ),
      op(
        OperationType.sell,
        '2025-02-03',
        asset: 'etf1',
        qty: '5',
        price: '110',
      ),
      op(
        OperationType.sell,
        '2025-02-03',
        asset: 'etfrf',
        qty: '5',
        price: '110',
      ),
    ], taxIds: ids);
    String code(String id) {
      final c = bem(r, id).code!;
      return '${c.group}.${c.code}';
    }

    expect(code('etf1'), '07.06');
    expect(code('etfrf'), '07.08');
    expect(bem(r, 'etf1').warnings, isEmpty);
    expect(bem(r, 'etfrf').warnings, isEmpty);
    expect(r.months.single.category, VariableCategory.etf);
    // Sem o tipo no cadastro: renda variável, com o aviso específico.
    final unset = report([
      op(
        OperationType.buy,
        '2025-01-02',
        asset: 'etf1',
        qty: '10',
        price: '100',
      ),
    ]);
    expect(bem(unset, 'etf1').warnings.single, contains('não informado'));
  });

  group('Rendimentos', () {
    test('dividendos, JCP e FII por fonte pagadora; o resto a conferir', () {
      final r = report([
        op(OperationType.buy, '2024-01-02', qty: '100', price: '10'),
        op(OperationType.dividend, '2025-03-01', gross: '50'),
        op(OperationType.dividend, '2025-09-01', gross: '30'),
        op(OperationType.jcp, '2025-06-01', gross: '100', taxes: '15'),
        op(OperationType.fiiIncome, '2025-04-15', asset: 'fii1', gross: '80'),
        op(OperationType.dividend, '2025-05-15', asset: 'bdr1', gross: '20'),
        // Fora do ano.
        op(OperationType.dividend, '2024-12-30', gross: '999'),
      ]);
      final byKind = {for (final l in r.income) l.treatment: l};
      expect(byKind[IncomeTreatment.dividends]!.gross, d('80'));
      expect(byKind[IncomeTreatment.dividends]!.count, 2);
      expect(byKind[IncomeTreatment.dividends]!.code!.code, '09');
      expect(byKind[IncomeTreatment.jcp]!.code!.code, '10');
      expect(byKind[IncomeTreatment.jcp]!.withheld, d('15'));
      expect(byKind[IncomeTreatment.jcp]!.net, d('85'));
      expect(byKind[IncomeTreatment.fiiIncome]!.code!.code, '99');
      expect(byKind[IncomeTreatment.fiiIncome]!.gross, d('80'));
      expect(byKind[IncomeTreatment.unclassified]!.assetId, 'bdr1');
      expect(byKind[IncomeTreatment.unclassified]!.code, isNull);
    });

    test('2026: JCP com IRRF de 17,5% e regras ainda não confirmadas', () {
      final rules = IrpfRules.forYear(2026)!;
      expect(rules.confirmed, isFalse);
      expect(rules.jcpWithholdingRate, d('0.175'));
      expect(rules.notes, isNotEmpty);
      expect(IrpfRules.forYear(2025)!.jcpWithholdingRate, d('0.15'));
      expect(IrpfRules.forYear(2024), isNull);
    });
  });

  group('Renda variável e lucro isento de ações', () {
    test('mês até R\$ 20 mil é isento; acima não; FII não conta', () {
      final r = report([
        op(OperationType.buy, '2024-01-02', qty: '2000', price: '10'),
        op(
          OperationType.buy,
          '2024-01-02',
          asset: 'fii1',
          qty: '500',
          price: '100',
        ),
        // Março: 1.000 × 19 = 19.000 de vendas, lucro de 9.000: isento.
        op(OperationType.sell, '2025-03-10', qty: '1000', price: '19'),
        // FII no mesmo mês não entra no limite das ações.
        op(
          OperationType.sell,
          '2025-03-11',
          asset: 'fii1',
          qty: '200',
          price: '110',
        ),
        // Abril: 1.000 × 21 = 21.000, lucro de 11.000: tributável.
        op(OperationType.sell, '2025-04-10', qty: '1000', price: '21'),
      ]);
      final march = r.stockMonths.singleWhere((m) => m.month == 3);
      expect(march.sales, d('19000'));
      expect(march.exempt, isTrue);
      expect(march.exemptGain, d('9000'));
      final april = r.stockMonths.singleWhere((m) => m.month == 4);
      expect(april.exempt, isFalse);
      expect(april.exemptGain, Decimal.zero);
      expect(r.exemptStockGains, d('9000'));
      final fii = r.months.singleWhere(
        (m) => m.category == VariableCategory.fii,
      );
      expect(fii.sales, d('22000'));
      expect(fii.result, d('2000'));
    });

    test('day trade conta no limite e fica na sua categoria', () {
      final r = report([
        op(OperationType.buy, '2024-01-02', qty: '1000', price: '10'),
        // Maio: compra e venda de 1.000 no mesmo dia e conta (day trade de
        // 1.000 a 12 → 13) e mais 500 do estoque a 13.
        op(OperationType.buy, '2025-05-05', qty: '1000', price: '12'),
        op(OperationType.sell, '2025-05-05', qty: '1500', price: '13'),
      ]);
      final may = r.stockMonths.single;
      // Vendas: 1.500 × 13 = 19.500 (day trade e comum).
      expect(may.sales, d('19500'));
      expect(may.exempt, isTrue);
      // Só a parte comum: 500 × (13 − 10).
      expect(may.result, d('1500'));
      expect(may.exemptGain, d('1500'));
      final dt = r.months.singleWhere(
        (m) => m.category == VariableCategory.dayTrade,
      );
      expect(dt.sales, d('13000'));
      expect(dt.result, d('1000'));
      final swing = r.months.singleWhere(
        (m) => m.category == VariableCategory.stocks,
      );
      expect(swing.sales, d('6500'));
    });

    test('com a opção desligada, o day trade não conta no limite', () {
      final ops = [
        op(OperationType.buy, '2024-01-02', qty: '2000', price: '10'),
        // Day trade de 1.000 a 12 → 13 (13.000 de vendas) e 1.000 do
        // estoque a 13 (13.000): 26.000 com o day trade, 13.000 sem.
        op(OperationType.buy, '2025-05-05', qty: '1000', price: '12'),
        op(OperationType.sell, '2025-05-05', qty: '2000', price: '13'),
      ];
      final on = report(ops);
      expect(on.stockMonths.single.exempt, isFalse);
      expect(on.dayTradeInLimit, isTrue);
      resetSeq();
      final off = report(
        ops,
        settings: const TaxSettings(dayTradeInLimit: false),
      );
      expect(off.stockMonths.single.sales, d('13000'));
      expect(off.stockMonths.single.exempt, isTrue);
      expect(off.exemptStockGains, d('3000'));
    });

    test('prejuízo no mês isento não vira lucro isento', () {
      final r = report([
        op(OperationType.buy, '2024-01-02', qty: '100', price: '50'),
        op(OperationType.sell, '2025-07-01', qty: '100', price: '40'),
      ]);
      expect(r.stockMonths.single.exempt, isTrue);
      expect(r.stockMonths.single.result, d('-1000'));
      expect(r.exemptStockGains, Decimal.zero);
    });

    test('cripto e exterior ficam fora do limite das ações', () {
      final r = report([
        op(
          OperationType.buy,
          '2024-01-02',
          asset: 'usdt',
          qty: '1000',
          price: '5',
        ),
        op(
          OperationType.sell,
          '2025-02-01',
          asset: 'usdt',
          qty: '1000',
          price: '6',
        ),
        op(
          OperationType.buy,
          '2024-01-02',
          asset: 'us1',
          qty: '1',
          price: '100',
          currency: 'USD',
        ),
        op(
          OperationType.sell,
          '2025-02-01',
          asset: 'us1',
          qty: '1',
          price: '120',
          currency: 'USD',
        ),
      ]);
      expect(r.stockMonths, isEmpty);
      expect(r.months.map((m) => (m.category, m.currency)).toSet(), {
        (VariableCategory.crypto, 'BRL'),
        (VariableCategory.foreign, 'USD'),
      });
    });
  });

  group('CNPJ', () {
    test('numérico e alfanumérico, com e sem máscara', () {
      expect(Cnpj.isValid('11.222.333/0001-81'), isTrue);
      expect(Cnpj.isValid('11222333000181'), isTrue);
      expect(Cnpj.isValid('11.222.333/0001-82'), isFalse);
      // Exemplo de CNPJ alfanumérico da Receita (IN RFB 2.229/2024).
      expect(Cnpj.isValid('12.ABC.345/01DE-35'), isTrue);
      expect(Cnpj.isValid('12abc34501de35'), isTrue);
      expect(Cnpj.isValid('12ABC34501DE36'), isFalse);
      expect(Cnpj.isValid('00000000000000'), isFalse);
      expect(Cnpj.isValid('1122233300018'), isFalse);
      expect(Cnpj.format('11222333000181'), '11.222.333/0001-81');
    });
  });

  test('textos para copiar não dependem do olho de ocultar valores', () {
    expect(TaxText.money(d('1234.565'), 'BRL'), 'R\$ 1.234,57');
    expect(TaxText.number(d('0.12345678')), '0,12345678');
    expect(TaxText.amount(d('-10')), '-10,00');
  });
}
