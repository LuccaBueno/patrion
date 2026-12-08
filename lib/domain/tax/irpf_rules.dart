import 'package:decimal/decimal.dart';

/// Ficha "Bens e Direitos": grupo e código do programa da Receita.
class AssetCode {
  const AssetCode(this.group, this.code, this.name);

  /// Grupo (`03` Participações societárias, `04` Aplicações e
  /// investimentos, `07` Fundos, `08` Criptoativos...).
  final String group;
  final String code;

  /// Nome oficial do código.
  final String name;

  String get label => '$group.$code — $name';

  /// Nome do grupo, como no programa IRPF2026 (`tipoBens.xml`).
  String get groupName => switch (group) {
    '03' => 'Participações Societárias',
    '04' => 'Aplicações e Investimentos',
    '06' => 'Depósito à Vista e Numerário',
    '07' => 'Fundos',
    '08' => 'Criptoativos',
    _ => 'Grupo $group',
  };
}

/// Linha das fichas de rendimentos do programa da Receita.
class IncomeCode {
  const IncomeCode(this.code, this.name);

  final String code;
  final String name;

  String get label => '$code — $name';
}

/// Regras do IRPF de um ano-calendário (DECISIONS D-74). Tudo o que muda
/// de um ano para outro (códigos, limites e alíquotas) fica nesta tabela,
/// num único arquivo: para um ano novo, copie o bloco do ano anterior,
/// confira cada valor na fonte oficial e registre a fonte e a data.
///
/// Auxílio ao preenchimento, não orientação fiscal.
class IrpfRules {
  const IrpfRules({
    required this.calendarYear,
    required this.confirmed,
    required this.sources,
    required this.notes,
    required this.stocks,
    required this.foreignStocks,
    required this.listedOther,
    required this.fii,
    required this.etf,
    required this.fixedIncomeEtf,
    required this.foreignFunds,
    required this.taxableFixedIncome,
    required this.exemptFixedIncome,
    required this.savings,
    required this.bitcoin,
    required this.altcoins,
    required this.stablecoins,
    required this.otherCrypto,
    required this.dividends,
    required this.otherExempt,
    required this.stockGainsExempt,
    required this.jcp,
    required this.stockExemptionLimit,
    required this.cryptoExemptionLimit,
    required this.jcpWithholdingRate,
    required this.swingTradeRate,
    required this.dayTradeRate,
    required this.swingWithholdingRate,
    required this.dayTradeWithholdingRate,
    required this.darfCode,
    required this.minDeclareStocks,
    required this.minDeclareCrypto,
    required this.minDeclareBalance,
    required this.fiiRate,
    required this.cryptoBrackets,
    required this.cryptoDarfCode,
    required this.darfMinimum,
    required this.foreignRate,
  });

  final int calendarYear;

  /// Exercício (ano da entrega da declaração).
  int get exercise => calendarYear + 1;

  /// `false`: o programa da Receita deste exercício ainda não saiu e os
  /// códigos foram repetidos do ano anterior. A tela avisa.
  final bool confirmed;

  /// Onde cada valor foi conferido, com a data da consulta.
  final List<String> sources;

  /// Mudanças do ano que a tela mostra como aviso.
  final List<String> notes;

  // -- Bens e Direitos --------------------------------------------------------

  final AssetCode stocks;

  /// Ações do exterior (mesmo código, localização fora do Brasil).
  final AssetCode foreignStocks;

  /// BDRs e outros ativos em bolsa que não são ações nem fundos.
  final AssetCode listedOther;
  final AssetCode fii;

  /// ETF de ações (fundo de índice) no Brasil.
  final AssetCode etf;
  final AssetCode fixedIncomeEtf;

  /// ETFs e REITs do exterior: fundos no exterior (Lei 14.754/2023).
  final AssetCode foreignFunds;

  /// Tesouro Direto, CDB, RDB e outros títulos tributados.
  final AssetCode taxableFixedIncome;

  /// LCI, LCA, CRI, CRA, debêntures incentivadas e outros isentos.
  final AssetCode exemptFixedIncome;
  final AssetCode savings;
  final AssetCode bitcoin;
  final AssetCode altcoins;
  final AssetCode stablecoins;
  final AssetCode otherCrypto;

  // -- Rendimentos ------------------------------------------------------------

  /// Isentos: lucros e dividendos recebidos.
  final IncomeCode dividends;

  /// Isentos: outros (rendimentos de FII e Fiagro).
  final IncomeCode otherExempt;

  /// Isentos: ganhos líquidos em ações até o limite mensal de vendas.
  final IncomeCode stockGainsExempt;

  /// Tributação exclusiva: juros sobre capital próprio.
  final IncomeCode jcp;

  // -- Limites e alíquotas ----------------------------------------------------

  /// Vendas de ações no mercado à vista por mês, para o conjunto de ações.
  final Decimal stockExemptionLimit;

  /// Alienações de criptoativos por mês (no Brasil).
  final Decimal cryptoExemptionLimit;

  /// IRRF dos juros sobre capital próprio.
  final Decimal jcpWithholdingRate;

  /// Ganho líquido em operações comuns na bolsa.
  final Decimal swingTradeRate;
  final Decimal dayTradeRate;

  /// IRRF ("dedo-duro") das operações comuns e do day trade.
  final Decimal swingWithholdingRate;
  final Decimal dayTradeWithholdingRate;

  /// Retenção do 0,005% igual ou menor que este valor é dispensada, pela
  /// soma do mês (Lei 11.033/2004, art. 2º, §§ 4º e 5º; P&R IRPF 2026,
  /// 706; D-82).
  Decimal get withholdingMinimum => Decimal.one;

  /// Código do DARF de renda variável (ganhos em bolsa).
  final String darfCode;

  /// Obrigatoriedade de declarar: ações de uma empresa a partir deste
  /// custo de aquisição.
  final Decimal minDeclareStocks;

  /// Cada tipo de criptoativo a partir deste custo de aquisição.
  final Decimal minDeclareCrypto;

  /// Contas e aplicações com saldo acima deste valor.
  final Decimal minDeclareBalance;

  /// Ganho na venda de cotas de FII e Fiagro em bolsa (comum e day trade).
  final Decimal fiiRate;

  /// Ganho de capital (cripto no Brasil): (limite superior da faixa,
  /// alíquota); o último limite é nulo (sem teto).
  final List<(Decimal?, Decimal)> cryptoBrackets;

  /// DARF do ganho de capital em cripto.
  final String cryptoDarfCode;

  /// Abaixo deste valor o DARF não é pago e acumula para o mês seguinte.
  final Decimal darfMinimum;

  /// Aplicações no exterior (Lei 14.754/2023), no ajuste anual.
  final Decimal foreignRate;

  /// Imposto progressivo do ganho de capital sobre [gain] (`cryptoBrackets`).
  Decimal capitalGainTax(Decimal gain) {
    var tax = Decimal.zero;
    var floor = Decimal.zero;
    for (final (ceiling, rate) in cryptoBrackets) {
      if (gain <= floor) break;
      final top = ceiling == null || gain < ceiling ? gain : ceiling;
      tax += (top - floor) * rate;
      if (ceiling == null) break;
      floor = ceiling;
    }
    return tax;
  }

  /// Regras do ano-calendário [year], ou nulo se a tabela não o tem.
  static IrpfRules? forYear(int year) => _byYear[year];

  /// Anos-calendário da tabela, do mais recente para o mais antigo.
  static List<int> get years =>
      _byYear.keys.toList()..sort((a, b) => b.compareTo(a));
}

Decimal _d(String s) => Decimal.parse(s);

// Ano-calendário 2025 (exercício 2026): conferido em 07/12/2026 no programa
// IRPF2026 v1.5 (tabelas `tipoBens.xml`, `tipoRendIsento.xml`,
// `tipoRendTributExclusiva.xml` e a Ajuda do programa) e no "Perguntas e
// Respostas IRPF 2026" v1.00 (23/04/2026). Ver DECISIONS D-74.
final _y2025 = IrpfRules(
  calendarYear: 2025,
  confirmed: true,
  sources: const [
    'Programa IRPF2026 v1.5 da Receita Federal: tabelas de códigos de Bens e '
        'Direitos, Rendimentos Isentos e Tributação Exclusiva, e a Ajuda do '
        'programa (consultado em 07/12/2026).',
    'Receita Federal, "Perguntas e Respostas IRPF 2026", v1.00 de '
        '23/04/2026: perguntas 320, 473, 704 a 712 e 730 (consultado em '
        '07/12/2026).',
    'Lei 11.033/2004, art. 3º, I (isenção de R\$ 20.000 em ações); IN RFB '
        '1.585/2015, arts. 56 a 65.',
  ],
  notes: const [],
  stocks: const AssetCode('03', '01', 'Ações (inclusive as listadas em bolsa)'),
  foreignStocks: const AssetCode(
    '03',
    '01',
    'Ações (inclusive as listadas em bolsa)',
  ),
  listedOther: const AssetCode(
    '04',
    '04',
    'Ativos negociados em bolsa no Brasil (BDRs, opções e outros - exceto '
        'ações e fundos)',
  ),
  fii: const AssetCode(
    '07',
    '03',
    'Fundos de Investimento Imobiliário (FII) - Lei 8.668/1993',
  ),
  etf: const AssetCode(
    '07',
    '06',
    'FIP - Entidade de investimento, FIDC - Entidade de investimento sem '
        'tributação periódica (come-cotas), ETF - Entidade de investimento - '
        'Lei 14.754/2023',
  ),
  fixedIncomeEtf: const AssetCode(
    '07',
    '08',
    'Fundos de Índice de Renda Fixa (ETFs) - Lei 13.043/2014, art. 2º',
  ),
  foreignFunds: const AssetCode(
    '07',
    '99',
    'Fundos de Investimento no Exterior - Lei 14.754/2023, arts. 2º a 14',
  ),
  taxableFixedIncome: const AssetCode(
    '04',
    '02',
    'Títulos públicos e privados sujeitos à tributação (Tesouro Direto, CDB, '
        'RDB e Outros)',
  ),
  exemptFixedIncome: const AssetCode(
    '04',
    '03',
    'Títulos isentos de tributação (LCI, LCA, LCD, CRI, CRA, LIG, Debêntures '
        'de Infraestrutura e outros)',
  ),
  savings: const AssetCode('04', '01', 'Depósito em conta poupança'),
  bitcoin: const AssetCode('08', '01', 'Criptoativo Bitcoin - BTC'),
  altcoins: const AssetCode(
    '08',
    '02',
    'Outras criptomoedas, conhecidas como altcoins',
  ),
  stablecoins: const AssetCode(
    '08',
    '03',
    'Criptoativos conhecidos como stablecoins',
  ),
  otherCrypto: const AssetCode('08', '99', 'Outros criptoativos'),
  dividends: const IncomeCode('09', 'Lucros e dividendos recebidos'),
  otherExempt: const IncomeCode('99', 'Outros'),
  stockGainsExempt: const IncomeCode(
    '20',
    'Ganhos líquidos em operações no mercado à vista de ações negociadas em '
        'bolsas de valores nas alienações realizadas até R\$ 20.000,00 em cada '
        'mês, para o conjunto de ações',
  ),
  jcp: const IncomeCode('10', 'Juros sobre capital próprio'),
  stockExemptionLimit: _d('20000'),
  cryptoExemptionLimit: _d('35000'),
  jcpWithholdingRate: _d('0.15'),
  swingTradeRate: _d('0.15'),
  dayTradeRate: _d('0.20'),
  swingWithholdingRate: _d('0.00005'),
  dayTradeWithholdingRate: _d('0.01'),
  darfCode: '6015',
  minDeclareStocks: _d('1000'),
  minDeclareCrypto: _d('5000'),
  minDeclareBalance: _d('140'),
  // P&R 574 (Lei 8.668/1993, art. 18; Lei 8.981/1995, art. 21, com a Lei
  // 13.259/2016), P&R 653 (cripto: DARF 4600, isenção de R$ 35.000 no
  // mês), Lei 9.430/1996, art. 68 (DARF abaixo de R$ 10 acumula) e Lei
  // 14.754/2023, art. 2º, § 1º (15% no ajuste anual).
  fiiRate: _d('0.20'),
  cryptoBrackets: [
    (_d('5000000'), _d('0.15')),
    (_d('10000000'), _d('0.175')),
    (_d('30000000'), _d('0.20')),
    (null, _d('0.225')),
  ],
  cryptoDarfCode: '4600',
  darfMinimum: _d('10'),
  foreignRate: _d('0.15'),
);

// Ano-calendário 2026 (exercício 2027): o programa IRPF2027 ainda não foi
// publicado (consulta de 07/12/2026). Os códigos repetem os do ano anterior
// e a tela avisa. Mudanças de lei já conferidas: JCP a 17,5% (LC 224/2025,
// art. 8º, efeitos a partir de 01/01/2026, art. 14, III) e retenção de 10%
// sobre dividendos acima de R$ 50.000 por mês de uma mesma empresa (Lei
// 9.250/1995, art. 6º-A, incluído pela Lei 15.270/2025).
final _y2026 = IrpfRules(
  calendarYear: 2026,
  confirmed: false,
  sources: [
    ..._y2025.sources,
    'Lei Complementar 224/2025, art. 8º (JCP a 17,5% a partir de '
        '01/01/2026) e Lei 15.270/2025 (retenção de 10% sobre dividendos '
        'acima de R\$ 50.000 por mês de uma mesma empresa e imposto mínimo), '
        'textos do Planalto consultados em 07/12/2026.',
  ],
  notes: const [
    'O programa da declaração de 2027 ainda não foi publicado: os códigos '
        'são os da declaração de 2026 e podem mudar.',
    'Juros sobre capital próprio pagos a partir de 01/01/2026 têm IRRF de '
        '17,5% (LC 224/2025).',
    'Dividendos acima de R\$ 50.000 num mês, de uma mesma empresa, têm '
        'retenção de 10% sobre o total (Lei 15.270/2025). Quem recebe mais '
        'de R\$ 600.000 no ano pode dever o imposto mínimo (IRPFM) na '
        'declaração.',
  ],
  stocks: _y2025.stocks,
  foreignStocks: _y2025.foreignStocks,
  listedOther: _y2025.listedOther,
  fii: _y2025.fii,
  etf: _y2025.etf,
  fixedIncomeEtf: _y2025.fixedIncomeEtf,
  foreignFunds: _y2025.foreignFunds,
  taxableFixedIncome: _y2025.taxableFixedIncome,
  exemptFixedIncome: _y2025.exemptFixedIncome,
  savings: _y2025.savings,
  bitcoin: _y2025.bitcoin,
  altcoins: _y2025.altcoins,
  stablecoins: _y2025.stablecoins,
  otherCrypto: _y2025.otherCrypto,
  dividends: _y2025.dividends,
  otherExempt: _y2025.otherExempt,
  stockGainsExempt: _y2025.stockGainsExempt,
  jcp: _y2025.jcp,
  stockExemptionLimit: _y2025.stockExemptionLimit,
  cryptoExemptionLimit: _y2025.cryptoExemptionLimit,
  jcpWithholdingRate: _d('0.175'),
  swingTradeRate: _y2025.swingTradeRate,
  dayTradeRate: _y2025.dayTradeRate,
  swingWithholdingRate: _y2025.swingWithholdingRate,
  dayTradeWithholdingRate: _y2025.dayTradeWithholdingRate,
  darfCode: _y2025.darfCode,
  minDeclareStocks: _y2025.minDeclareStocks,
  minDeclareCrypto: _y2025.minDeclareCrypto,
  minDeclareBalance: _y2025.minDeclareBalance,
  fiiRate: _y2025.fiiRate,
  cryptoBrackets: _y2025.cryptoBrackets,
  cryptoDarfCode: _y2025.cryptoDarfCode,
  darfMinimum: _y2025.darfMinimum,
  foreignRate: _y2025.foreignRate,
);

final _byYear = {2025: _y2025, 2026: _y2026};
