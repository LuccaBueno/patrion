import 'package:decimal/decimal.dart';

import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import '../portfolio/codes.dart';
import '../portfolio/entities.dart';
import '../portfolio/operation_type.dart';
import '../portfolio/portfolio_calculator.dart';
import 'brl_conversion.dart';
import 'cnpj.dart';
import 'irpf_rules.dart';
import 'tax_settings.dart';

/// CNPJs informados pelo usuário (`shared_settings`, DECISIONS D-74), pela
/// chave natural do ativo (emissora ou fundo) e da instituição
/// (custodiante), para valerem nos dois PCs mesmo antes de a mesclagem
/// unificar os ids.
/// Tipo de ETF da B3 para o IR (D-76): o de renda fixa tem código e
/// tributação próprios.
enum EtfKind {
  equity('equity', 'Renda variável'),
  fixedIncome('fixed_income', 'Renda fixa');

  const EtfKind(this.code, this.label);

  final String code;
  final String label;

  static EtfKind? byCode(String? code) =>
      values.where((k) => k.code == code).firstOrNull;
}

class TaxIds {
  const TaxIds({
    this.assets = const {},
    this.institutions = const {},
    this.etfKinds = const {},
  });

  /// Chave natural do ETF (`Asset.naturalKey`) → tipo informado no
  /// cadastro.
  final Map<String, EtfKind> etfKinds;

  EtfKind? etfKindOf(Asset? asset) =>
      asset == null ? null : etfKinds[asset.naturalKey];

  /// Chave natural do ativo (`Asset.naturalKey`) → CNPJ limpo.
  final Map<String, String> assets;

  /// Nome normalizado da instituição (`Institution.nameKey`) → CNPJ limpo.
  final Map<String, String> institutions;

  String? ofAsset(Asset? asset) =>
      asset == null ? null : assets[asset.naturalKey];

  String? ofInstitution(Institution? institution) =>
      institution == null ? null : institutions[institution.nameKey];
}

/// De quem é o CNPJ pedido pela ficha Bens e Direitos para o código.
enum CnpjOwner {
  /// Empresa emissora das ações, do BDR ou do título.
  issuer('CNPJ da emissora'),

  /// O fundo (FII, ETF).
  fund('CNPJ do fundo'),

  /// Instituição onde está a conta ou a custódia (poupança, cripto em
  /// exchange).
  custodian('CNPJ da custodiante'),

  /// Não se aplica (bem no exterior, autocustódia).
  none('Sem CNPJ');

  const CnpjOwner(this.label);

  final String label;
}

/// Uma linha da ficha Bens e Direitos: a situação em 31/12 do ano anterior
/// e do ano escolhido, pelo custo de aquisição (`docs/FORMULAS.md` §19.1).
class AssetDeclaration {
  AssetDeclaration({
    required this.code,
    required this.assetId,
    required this.accountId,
    required this.currency,
    required this.abroad,
    required this.quantityBefore,
    required this.quantity,
    required this.costBefore,
    required this.cost,
    required this.cnpjOwner,
    required this.cnpj,
    required this.ticker,
    required this.description,
    required this.warnings,
    required this.belowThreshold,
    this.original,
    this.fxMissing = false,
  });

  /// Grupo e código; nulo quando a classe não tem código conhecido.
  final AssetCode? code;
  final String assetId;

  /// Conta, nas linhas apuradas por conta (renda fixa, Tesouro, produtos
  /// bancários); nulo nas somadas por CPF.
  final String? accountId;
  final String currency;

  /// Bem localizado fora do Brasil.
  final bool abroad;
  final Decimal quantityBefore;
  final Decimal quantity;

  /// Situação em 31/12 do ano anterior.
  final Decimal costBefore;

  /// Situação em 31/12 do ano escolhido.
  final Decimal cost;
  final CnpjOwner cnpjOwner;

  /// CNPJ informado; nulo se falta (e [cnpjOwner] pede).
  final String? cnpj;

  /// Código de negociação, para os bens negociados em bolsa.
  final String? ticker;

  /// Texto pronto para o campo "Discriminação".
  final String description;

  /// Pontos a conferir (moeda estrangeira, código incerto, CNPJ faltando).
  final List<String> warnings;

  /// Abaixo do valor a partir do qual a declaração é obrigatória.
  final bool belowThreshold;

  /// Custo na moeda original, quando o ativo é em moeda estrangeira e foi
  /// convertido para reais pela PTAX (D-75).
  final ForeignCost? original;

  /// Falta a PTAX de alguma data: os valores ficam na moeda original.
  final bool fxMissing;

  bool get cnpjMissing => cnpjOwner != CnpjOwner.none && cnpj == null;

  /// Preço médio no fim do ano; nulo sem quantidade.
  Decimal? get averagePrice =>
      quantity > Decimal.zero ? DecimalMath.divide(cost, quantity) : null;
}

/// Custo de um bem em moeda estrangeira, na moeda original.
class ForeignCost {
  const ForeignCost(this.currency, this.costBefore, this.cost);

  final String currency;
  final Decimal costBefore;
  final Decimal cost;
}

/// Como um provento entra na declaração.
enum IncomeTreatment {
  /// Isento, lucros e dividendos.
  dividends,

  /// Isento, outros: rendimentos de FII.
  fiiIncome,

  /// Tributação exclusiva: juros sobre capital próprio.
  jcp,

  /// Rendimento de aplicação no exterior (Lei 14.754/2023): informado no
  /// bem, tributado no ajuste anual.
  foreign,

  /// Sem classificação automática (BDR, ETF, exterior, juros, outra
  /// moeda): conferir no informe de rendimentos.
  unclassified,
}

/// Proventos de uma fonte pagadora no ano, somados por tratamento.
class IncomeLine {
  IncomeLine({
    required this.treatment,
    required this.code,
    required this.assetId,
    required this.cnpj,
    required this.currency,
    required this.gross,
    required this.withheld,
    required this.net,
    required this.count,
  });

  final IncomeTreatment treatment;

  /// Linha da ficha; nula em [IncomeTreatment.unclassified].
  final IncomeCode? code;
  final String assetId;

  /// CNPJ da fonte pagadora (o do ativo); nulo se não informado.
  final String? cnpj;
  final String currency;

  /// Valor bruto lançado.
  final Decimal gross;

  /// Imposto retido lançado no provento.
  final Decimal withheld;

  /// Valor recebido (bruto menos impostos e custos).
  final Decimal net;
  final int count;
}

/// Categorias do resumo mensal da renda variável. Cada uma tem a sua regra
/// (apuração mensal e DARF ficam para a parte B).
enum VariableCategory {
  stocks('Ações (comum)'),
  dayTrade('Day trade'),
  fii('FII'),
  etf('ETF'),
  bdr('BDR'),
  foreign('Exterior'),
  crypto('Cripto');

  const VariableCategory(this.label);

  final String label;
}

/// Total de uma categoria num mês.
class VariableMonthRow {
  VariableMonthRow({
    required this.month,
    required this.category,
    required this.currency,
    required this.sales,
    required this.result,
    required this.count,
  });

  /// 1 a 12.
  final int month;
  final VariableCategory category;
  final String currency;

  /// Valor das vendas (alienações), bruto de custos.
  final Decimal sales;

  /// Resultado (lucro ou prejuízo) pelo custo médio.
  final Decimal result;
  final int count;
}

/// Ações num mês: o teste do limite de isenção.
class StockMonth {
  StockMonth({
    required this.month,
    required this.sales,
    required this.result,
    required this.exempt,
  });

  final int month;

  /// Vendas de ações do mês (operações comuns e day trade, em R$).
  final Decimal sales;

  /// Resultado das operações comuns com ações.
  final Decimal result;

  /// As vendas ficaram dentro do limite de isenção.
  final bool exempt;

  /// Lucro isento do mês (só quando [exempt] e positivo).
  Decimal get exemptGain =>
      exempt && result > Decimal.zero ? result : Decimal.zero;
}

/// Ficha a ficha, o que o app sabe para a declaração anual do ano
/// [year] (`docs/FORMULAS.md` §19). Função pura sobre as operações;
/// auxílio ao preenchimento, não orientação fiscal.
class IrpfAnnualReport {
  IrpfAnnualReport._({
    required this.year,
    required this.rules,
    required this.assets,
    required this.income,
    required this.months,
    required this.stockMonths,
    required this.missingFx,
    required this.dayTradeInLimit,
    required this.realized,
    required this.allRealized,
    required this.operations,
    required this.convertedAssets,
  });

  final int year;

  /// Critério usado no limite de isenção das ações (D-77).
  final bool dayTradeInLimit;

  /// Moeda → data mais antiga sem PTAX guardada (D-75).
  final Map<String, LocalDate> missingFx;

  /// Resultados realizados do ano, por CPF, em reais quando convertidos.
  final List<Realization> realized;

  /// Todos os resultados realizados até 31/12 do ano (para a apuração
  /// mensal, que leva prejuízos de anos anteriores).
  final List<Realization> allRealized;

  /// Operações usadas (as de moeda estrangeira convertidas).
  final List<Operation> operations;

  /// Catálogo usado (ativos convertidos em reais).
  final Map<String, Asset> convertedAssets;
  final IrpfRules rules;

  /// Ficha Bens e Direitos, na ordem de grupo, código e ativo.
  final List<AssetDeclaration> assets;

  /// Proventos por fonte pagadora.
  final List<IncomeLine> income;

  /// Renda variável por mês e categoria.
  final List<VariableMonthRow> months;

  /// Ações por mês (só meses com venda de ações em R$).
  final List<StockMonth> stockMonths;

  /// Total para a linha "ganhos líquidos em ações até o limite".
  Decimal get exemptStockGains =>
      stockMonths.fold(Decimal.zero, (s, m) => s + m.exemptGain);

  static const _stablecoins = {
    'USDT',
    'USDC',
    'BRZ',
    'BUSD',
    'DAI',
    'TUSD',
    'GUSD',
    'PAX',
    'PAXG',
    'USDP',
  };

  static IrpfAnnualReport compute({
    required int year,
    required IrpfRules rules,
    required Iterable<Operation> operations,
    Iterable<ManualValuation> valuations = const [],
    required Map<String, Asset> assets,
    required Map<String, Account> accounts,
    required Map<String, Institution> institutions,
    Map<String, FixedIncomeTerms> fixedIncome = const {},
    TaxIds taxIds = const TaxIds(),
    FxTable? fx,
    TaxSettings settings = const TaxSettings(),
  }) {
    final original = operations.toList();
    final endBefore = LocalDate(year - 1, 12, 31);
    final end = LocalDate(year, 12, 31);
    // Ativos em moeda estrangeira em reais, pela PTAX de cada data (D-75).
    final conv = BrlConversion.of(
      operations: original,
      assets: assets,
      fx: fx ?? FxTable.empty,
    );
    final ops = conv.operations;
    final taxpayer = PortfolioCalculator.statesAt(
      operations: ops,
      dates: [endBefore, end],
      valuations: valuations,
      assets: conv.assets,
      scope: PositionScope.taxpayer,
      withHistory: true,
    );
    final byAccount = PortfolioCalculator.statesAt(
      operations: ops,
      dates: [endBefore, end],
      valuations: valuations,
      assets: conv.assets,
    );
    final originalCosts = <String, ForeignCost>{};
    if (conv.converted.isNotEmpty) {
      final states = PortfolioCalculator.statesAt(
        operations: original.where(
          (o) => conv.converted.containsKey(o.assetId),
        ),
        dates: [endBefore, end],
        assets: assets,
        scope: PositionScope.taxpayer,
      );
      Decimal costAt(LocalDate d, String id) => states[d]!.positions
          .where((p) => p.assetId == id)
          .fold(Decimal.zero, (s, p) => s + p.totalCost);
      for (final MapEntry(key: id, value: currency) in conv.converted.entries) {
        originalCosts[id] = ForeignCost(
          currency,
          costAt(endBefore, id),
          costAt(end, id),
        );
      }
    }
    final builder = _Builder(
      rules: rules,
      assets: conv.assets,
      accounts: accounts,
      institutions: institutions,
      fixedIncome: fixedIncome,
      taxIds: taxIds,
      foreignCurrency: {
        for (final a in assets.values)
          if (a.currency != 'BRL') a.id: a.currency,
      },
      originalCosts: originalCosts,
      purchases: conv.purchases,
      settings: settings,
    );
    final declared = builder.declarations(
      before: taxpayer[endBefore]!,
      after: taxpayer[end]!,
      custody: byAccount[end]!,
    );
    final opsById = {for (final o in ops) o.id: o};
    final realized = taxpayer[end]!.realizations
        .where((r) => r.date.year == year)
        .toList();
    final (months, stockMonths) = builder.variableIncome(realized, opsById);
    return IrpfAnnualReport._(
      year: year,
      rules: rules,
      assets: declared,
      income: builder.income(ops.where((o) => o.tradeDate.year == year)),
      months: months,
      stockMonths: stockMonths,
      missingFx: conv.missing,
      dayTradeInLimit: settings.dayTradeInLimit,
      realized: realized,
      allRealized: taxpayer[end]!.realizations,
      operations: ops,
      convertedAssets: conv.assets,
    );
  }
}

class _Builder {
  _Builder({
    required this.rules,
    required this.assets,
    required this.accounts,
    required this.institutions,
    required this.fixedIncome,
    required this.taxIds,
    required this.foreignCurrency,
    required this.originalCosts,
    required this.purchases,
    required this.settings,
  });

  final TaxSettings settings;

  /// Ativo em moeda estrangeira → moeda original.
  final Map<String, String> foreignCurrency;
  final Map<String, ForeignCost> originalCosts;
  final Map<String, List<ConvertedPurchase>> purchases;

  final IrpfRules rules;
  final Map<String, Asset> assets;
  final Map<String, Account> accounts;
  final Map<String, Institution> institutions;
  final Map<String, FixedIncomeTerms> fixedIncome;
  final TaxIds taxIds;

  Institution? _institution(String accountId) {
    final account = accounts[accountId];
    return account == null ? null : institutions[account.institutionId];
  }

  String _accountName(String accountId) =>
      _institution(accountId)?.name ?? accounts[accountId]?.name ?? '—';

  // -- Bens e Direitos --------------------------------------------------------

  List<AssetDeclaration> declarations({
    required PortfolioState before,
    required PortfolioState after,
    required PortfolioState custody,
  }) {
    final keys = <(String, String)>{};
    final beforeBy = <(String, String), Position>{};
    final afterBy = <(String, String), Position>{};
    for (final p in before.positions) {
      if (!p.isOpen) continue;
      beforeBy[(p.accountId, p.assetId)] = p;
      keys.add((p.accountId, p.assetId));
    }
    for (final p in after.positions) {
      if (!p.isOpen) continue;
      afterBy[(p.accountId, p.assetId)] = p;
      keys.add((p.accountId, p.assetId));
    }
    final out = <AssetDeclaration>[];
    for (final key in keys) {
      final asset = assets[key.$2];
      if (asset == null || asset.assetClass == AssetClass.cash) continue;
      final b = beforeBy[key];
      final a = afterBy[key];
      out.add(
        _declaration(
          asset: asset,
          accountId: key.$1 == PositionScope.pooledAccount ? null : key.$1,
          quantityBefore: b?.quantity ?? Decimal.zero,
          quantity: a?.quantity ?? Decimal.zero,
          costBefore: b?.totalCost ?? Decimal.zero,
          cost: a?.totalCost ?? Decimal.zero,
          currency: a?.currency ?? b?.currency ?? asset.currency,
          custody: [
            for (final p in custody.positions)
              if (p.assetId == asset.id && p.quantity > Decimal.zero) p,
          ],
        ),
      );
    }
    out.sort((x, y) {
      final gx = x.code == null ? '99.99' : '${x.code!.group}.${x.code!.code}';
      final gy = y.code == null ? '99.99' : '${y.code!.group}.${y.code!.code}';
      final byCode = gx.compareTo(gy);
      if (byCode != 0) return byCode;
      final bySymbol = assets[x.assetId]!.symbol.compareTo(
        assets[y.assetId]!.symbol,
      );
      if (bySymbol != 0) return bySymbol;
      return (x.accountId ?? '').compareTo(y.accountId ?? '');
    });
    return out;
  }

  (AssetCode?, CnpjOwner, bool abroad, List<String> notes) _classify(
    Asset asset,
    String? accountId,
  ) {
    final r = rules;
    final symbol = asset.symbol.trim().toUpperCase();
    return switch (asset.assetClass) {
      AssetClass.stockBr => (r.stocks, CnpjOwner.issuer, false, const []),
      AssetClass.bdr => (r.listedOther, CnpjOwner.issuer, false, const []),
      AssetClass.fii => (r.fii, CnpjOwner.fund, false, const []),
      AssetClass.etfBr => switch (taxIds.etfKindOf(asset)) {
        EtfKind.fixedIncome => (
          r.fixedIncomeEtf,
          CnpjOwner.fund,
          false,
          const <String>[],
        ),
        EtfKind.equity => (r.etf, CnpjOwner.fund, false, const <String>[]),
        null => (
          r.etf,
          CnpjOwner.fund,
          false,
          [
            'Tipo de ETF não informado no cadastro do ativo: considerado de '
                'renda variável.',
          ],
        ),
      },
      AssetClass.stockIntl => (r.foreignStocks, CnpjOwner.none, true, const []),
      AssetClass.etfIntl || AssetClass.reit => (
        r.foreignFunds,
        CnpjOwner.none,
        true,
        ['Ativo no exterior: confira o código com o informe da corretora.'],
      ),
      AssetClass.treasury => (
        r.taxableFixedIncome,
        CnpjOwner.issuer,
        false,
        const [],
      ),
      AssetClass.fixedIncome => _fixedIncome(asset),
      AssetClass.bankProduct => (
        r.taxableFixedIncome,
        CnpjOwner.issuer,
        false,
        [
          'Produto bancário: poupança usa o código ${r.savings.group}.'
              '${r.savings.code}; título isento, ${r.exemptFixedIncome.group}.'
              '${r.exemptFixedIncome.code}.',
        ],
      ),
      AssetClass.crypto => (
        symbol == 'BTC'
            ? r.bitcoin
            : IrpfAnnualReport._stablecoins.contains(symbol)
            ? r.stablecoins
            : r.altcoins,
        _selfCustody(accountId) ? CnpjOwner.none : CnpjOwner.custodian,
        false,
        const [],
      ),
      AssetClass.cash => (null, CnpjOwner.none, false, const []),
    };
  }

  (AssetCode?, CnpjOwner, bool, List<String>) _fixedIncome(Asset asset) {
    final terms = fixedIncome[asset.id];
    final exempt =
        terms != null &&
        (terms.taxRegime == TaxRegime.exempt ||
            const {
              FixedIncomeProduct.lci,
              FixedIncomeProduct.lca,
              FixedIncomeProduct.cri,
              FixedIncomeProduct.cra,
            }.contains(terms.product));
    return (
      exempt ? rules.exemptFixedIncome : rules.taxableFixedIncome,
      CnpjOwner.issuer,
      false,
      terms == null
          ? const ['Sem as características do título: confira se é isento.']
          : const [],
    );
  }

  bool _selfCustody(String? accountId) =>
      accountId != null &&
      accounts[accountId]?.kind == AccountKind.cryptoWallet;

  AssetDeclaration _declaration({
    required Asset asset,
    required String? accountId,
    required Decimal quantityBefore,
    required Decimal quantity,
    required Decimal costBefore,
    required Decimal cost,
    required String currency,
    required List<Position> custody,
  }) {
    // Cripto somada por CPF: a custódia vem das contas.
    final holders = accountId != null
        ? [accountId]
        : [for (final p in custody) p.accountId];
    final selfCustody = holders.isNotEmpty && holders.every(_selfCustody);
    final (code, owner0, abroad0, notes) = _classify(
      asset,
      selfCustody ? holders.first : accountId,
    );
    // Cripto em exchange no exterior é aplicação no exterior (P&R 473).
    final cryptoAbroad =
        asset.assetClass == AssetClass.crypto &&
        holders.isNotEmpty &&
        holders.every(
          (h) =>
              !_selfCustody(h) &&
              (_institution(h)?.country.toUpperCase() ?? 'BR') != 'BR',
        );
    final abroad = abroad0 || cryptoAbroad;
    final owner = abroad ? CnpjOwner.none : owner0;
    final original = originalCosts[asset.id];
    final fxMissing = currency != 'BRL';
    final cnpj = switch (owner) {
      CnpjOwner.issuer || CnpjOwner.fund => taxIds.ofAsset(asset),
      CnpjOwner.custodian => _custodianCnpj(holders),
      CnpjOwner.none => null,
    };
    final warnings = [
      ...notes,
      if (code == null) 'Classe sem código na tabela do ano.',
      if (fxMissing)
        'Falta a PTAX de alguma data: valores em $currency. Baixe as '
            'cotações para converter em reais.',
      if (owner == CnpjOwner.custodian && holders.length > 1 && cnpj == null)
        'Mais de uma custodiante: informe cada uma na discriminação.',
    ];
    final threshold = switch (code?.group) {
      '03' || '04' when code != rules.savings => rules.minDeclareStocks,
      '08' => rules.minDeclareCrypto,
      _ => null,
    };
    final below =
        threshold != null &&
        currency == 'BRL' &&
        cost < threshold &&
        costBefore < threshold;
    return AssetDeclaration(
      code: code,
      assetId: asset.id,
      accountId: accountId,
      currency: currency,
      abroad: abroad,
      quantityBefore: quantityBefore,
      quantity: quantity,
      costBefore: costBefore,
      cost: cost,
      cnpjOwner: owner,
      cnpj: cnpj,
      ticker: _listed(asset) ? asset.symbol.trim().toUpperCase() : null,
      description: _description(
        asset: asset,
        accountId: accountId,
        quantity: quantity,
        cost: cost,
        currency: currency,
        custody: custody,
        selfCustody: selfCustody,
      ),
      warnings: warnings,
      belowThreshold: below,
      original: original,
      fxMissing: fxMissing,
    );
  }

  String? _custodianCnpj(List<String> holders) {
    // Um só CNPJ quando todas as contas são da mesma custodiante (ou da
    // mesma empresa); com custodiantes diferentes, a discriminação lista
    // cada uma.
    final cnpjs = {
      for (final h in holders) taxIds.ofInstitution(_institution(h)),
    };
    return cnpjs.length == 1 ? cnpjs.single : null;
  }

  static bool _listed(Asset asset) =>
      asset.market == Market.b3 &&
      const {
        AssetClass.stockBr,
        AssetClass.bdr,
        AssetClass.fii,
        AssetClass.etfBr,
      }.contains(asset.assetClass);

  static String _unit(AssetClass c, Decimal q) {
    final one = q == Decimal.one;
    return switch (c) {
      AssetClass.stockBr || AssetClass.stockIntl => one ? 'ação' : 'ações',
      AssetClass.bdr => one ? 'BDR' : 'BDRs',
      AssetClass.fii ||
      AssetClass.etfBr ||
      AssetClass.etfIntl => one ? 'cota' : 'cotas',
      _ => one ? 'unidade' : 'unidades',
    };
  }

  String _description({
    required Asset asset,
    required String? accountId,
    required Decimal quantity,
    required Decimal cost,
    required String currency,
    required List<Position> custody,
    required bool selfCustody,
  }) {
    final symbol = asset.symbol.trim().toUpperCase();
    final name = asset.name.trim();
    final title = name.isEmpty || name.toUpperCase() == symbol
        ? symbol
        : '$symbol ($name)';
    final money = TaxText.money(cost, currency);
    final buffer = StringBuffer();
    if (quantity <= Decimal.zero) {
      buffer.write('$title. Posição encerrada em 31/12/${rules.calendarYear}');
      if (accountId != null) {
        buffer.write(', na ${_accountName(accountId)}');
      }
      buffer.write('.');
      return buffer.toString();
    }
    if (asset.assetClass == AssetClass.crypto) {
      buffer.write('${TaxText.number(quantity)} $title');
    } else if (asset.assetClass.valuedByBalance ||
        asset.assetClass == AssetClass.treasury) {
      buffer.write(title);
      if (asset.assetClass == AssetClass.treasury) {
        buffer.write(', ${TaxText.number(quantity)} títulos');
      }
    } else {
      buffer.write(
        '${TaxText.number(quantity)} ${_unit(asset.assetClass, quantity)} '
        '$title',
      );
    }
    final where = accountId != null
        ? [(accountId, null as Decimal?)]
        : [for (final p in custody) (p.accountId, p.quantity)];
    if (selfCustody) {
      buffer.write(', em custódia própria');
    } else if (where.isNotEmpty) {
      final parts = [
        for (final (id, q) in where)
          q == null || where.length == 1
              ? _withCnpj(id)
              : '${_withCnpj(id)} (${TaxText.number(q)})',
      ];
      final verb = asset.assetClass == AssetClass.crypto
          ? 'custodiado'
          : 'custodiadas';
      buffer.write(', $verb em ${_join(parts)}');
    }
    final average = quantity > Decimal.zero && !asset.assetClass.valuedByBalance
        ? DecimalMath.divide(cost, quantity)
        : null;
    if (average != null) {
      buffer.write(
        '. Custo médio de ${TaxText.unitPrice(average, currency)} por '
        '${_unit(asset.assetClass, Decimal.one)}',
      );
    }
    final original = originalCosts[asset.id];
    if (original == null) {
      buffer.write('. Custo total de aquisição: $money.');
      return buffer.toString();
    }
    buffer.write(
      '. Custo total de aquisição: '
      '${TaxText.money(original.cost, original.currency)}, convertido pela '
      'PTAX de venda da data de cada compra: $money.',
    );
    final list = purchases[asset.id] ?? const [];
    if (list.isNotEmpty) {
      const shown = 12;
      final parts = [
        for (final p in list.take(shown))
          '${_date(p.date)}: ${TaxText.money(p.amount, original.currency)} '
              'a ${TaxText.number(p.rate.sell!)}'
              '${p.rate.date == p.date ? '' : ' (PTAX de ${_date(p.rate.date)})'}',
      ];
      buffer.write(' Compras (data, valor e PTAX): ${parts.join('; ')}');
      if (list.length > shown) {
        buffer.write('; e mais ${list.length - shown}');
      }
      buffer.write('.');
    }
    return buffer.toString();
  }

  static String _date(LocalDate d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _withCnpj(String accountId) {
    final name = _accountName(accountId);
    final cnpj = taxIds.ofInstitution(_institution(accountId));
    return cnpj == null ? name : '$name, CNPJ ${Cnpj.format(cnpj)}';
  }

  static String _join(List<String> parts) => parts.length <= 1
      ? parts.join()
      : '${parts.sublist(0, parts.length - 1).join(', ')} e ${parts.last}';

  // -- Rendimentos ------------------------------------------------------------

  List<IncomeLine> income(Iterable<Operation> ops) {
    final acc = <(IncomeTreatment, String, String), List<Operation>>{};
    for (final o in ops) {
      if (!o.type.isIncome || o.assetId == null) continue;
      final asset = assets[o.assetId];
      if (asset == null) continue;
      final t = _treatment(o, asset);
      acc.putIfAbsent((t, asset.id, o.currency), () => []).add(o);
    }
    final out = [
      for (final MapEntry(key: (t, assetId, currency), value: list)
          in acc.entries)
        IncomeLine(
          treatment: t,
          code: switch (t) {
            IncomeTreatment.dividends => rules.dividends,
            IncomeTreatment.fiiIncome => rules.otherExempt,
            IncomeTreatment.jcp => rules.jcp,
            IncomeTreatment.foreign || IncomeTreatment.unclassified => null,
          },
          assetId: assetId,
          cnpj: taxIds.ofAsset(assets[assetId]),
          currency: currency,
          gross: list.fold(Decimal.zero, (s, o) => s + o.amount),
          withheld: list.fold(Decimal.zero, (s, o) => s + o.taxes),
          net: list.fold(Decimal.zero, (s, o) => s + o.amount - o.charges),
          count: list.length,
        ),
    ];
    out.sort((a, b) {
      final byKind = a.treatment.index.compareTo(b.treatment.index);
      if (byKind != 0) return byKind;
      return assets[a.assetId]!.symbol.compareTo(assets[b.assetId]!.symbol);
    });
    return out;
  }

  bool _isForeign(Asset asset) =>
      foreignCurrency.containsKey(asset.id) ||
      const {
        AssetClass.stockIntl,
        AssetClass.etfIntl,
        AssetClass.reit,
      }.contains(asset.assetClass);

  IncomeTreatment _treatment(Operation o, Asset asset) {
    if (_isForeign(asset)) return IncomeTreatment.foreign;
    if (o.currency != 'BRL') return IncomeTreatment.unclassified;
    return switch ((o.type, asset.assetClass)) {
      (OperationType.jcp, AssetClass.stockBr) => IncomeTreatment.jcp,
      (OperationType.dividend, AssetClass.stockBr) => IncomeTreatment.dividends,
      (OperationType.fiiIncome || OperationType.dividend, AssetClass.fii) =>
        IncomeTreatment.fiiIncome,
      _ => IncomeTreatment.unclassified,
    };
  }

  // -- Renda variável por mês -------------------------------------------------

  (List<VariableMonthRow>, List<StockMonth>) variableIncome(
    List<Realization> realized,
    Map<String, Operation> opsById,
  ) {
    final rows = <(int, VariableCategory, String), _Sum>{};
    final stockSales = <int, Decimal>{};
    final stockResult = <int, Decimal>{};
    for (final r in realized) {
      final asset = assets[r.assetId];
      if (asset == null) continue;
      final category = _category(r, asset);
      if (category == null) continue;
      final sales = _grossSale(r, opsById[r.operationId]);
      final key = (r.date.month, category, r.currency);
      (rows[key] ??= _Sum()).add(sales, r.result);
      if (asset.assetClass == AssetClass.stockBr &&
          r.currency == 'BRL' &&
          !_isForeign(asset)) {
        // Day trade conta no limite só com a opção ligada (D-77).
        if (!r.dayTrade || settings.dayTradeInLimit) {
          stockSales[r.date.month] =
              (stockSales[r.date.month] ?? Decimal.zero) + sales;
        }
        if (!r.dayTrade) {
          stockResult[r.date.month] =
              (stockResult[r.date.month] ?? Decimal.zero) + r.result;
        }
      }
    }
    final keys = rows.keys.toList()
      ..sort((a, b) {
        final byMonth = a.$1.compareTo(b.$1);
        if (byMonth != 0) return byMonth;
        final byCat = a.$2.index.compareTo(b.$2.index);
        return byCat != 0 ? byCat : a.$3.compareTo(b.$3);
      });
    final months = [
      for (final k in keys)
        VariableMonthRow(
          month: k.$1,
          category: k.$2,
          currency: k.$3,
          sales: rows[k]!.sales,
          result: rows[k]!.result,
          count: rows[k]!.count,
        ),
    ];
    final stockMonths = [
      for (final m in stockSales.keys.toList()..sort())
        StockMonth(
          month: m,
          sales: stockSales[m]!,
          result: stockResult[m] ?? Decimal.zero,
          exempt: stockSales[m]! <= rules.stockExemptionLimit,
        ),
    ];
    return (months, stockMonths);
  }

  VariableCategory? _category(Realization r, Asset asset) {
    final c = asset.assetClass;
    if (c == AssetClass.crypto) return VariableCategory.crypto;
    if (_isForeign(asset)) return VariableCategory.foreign;
    // ETF de renda fixa é tributado na fonte, como renda fixa (D-76).
    if (c == AssetClass.etfBr &&
        taxIds.etfKindOf(asset) == EtfKind.fixedIncome) {
      return null;
    }
    if (r.dayTrade) return VariableCategory.dayTrade;
    return switch (c) {
      AssetClass.stockBr => VariableCategory.stocks,
      AssetClass.fii => VariableCategory.fii,
      AssetClass.etfBr => VariableCategory.etf,
      AssetClass.bdr => VariableCategory.bdr,
      _ => null,
    };
  }

  /// Valor de alienação (bruto de custos) da parte vendida em [r]: o valor
  /// da operação na proporção da quantidade; sem quantidade, o recebido
  /// mais os custos.
  static Decimal _grossSale(Realization r, Operation? op) {
    if (op == null) return r.proceeds;
    final q = r.quantity;
    final total = op.quantity;
    if (q != null && total != null && total > Decimal.zero && q != total) {
      return DecimalMath.divide(op.amount * q, total);
    }
    return op.amount;
  }
}

class _Sum {
  Decimal sales = Decimal.zero;
  Decimal result = Decimal.zero;
  int count = 0;

  void add(Decimal s, Decimal r) {
    sales += s;
    result += r;
    count++;
  }
}

/// Números e valores para textos copiados para o programa da Receita:
/// pt-BR, 2 casas para dinheiro (meio para cima, DECISIONS D-03), sem o
/// "olho" de ocultar valores (o texto é para colar na declaração).
abstract final class TaxText {
  static const _symbols = {'BRL': r'R$', 'USD': r'US$', 'EUR': '€'};

  static String money(Decimal value, String currency) {
    final symbol = _symbols[currency] ?? currency;
    return '$symbol ${amount(value)}';
  }

  /// `1.234,56` (2 casas, meio para cima), sem símbolo.
  static String amount(Decimal value) {
    final rounded = DecimalMath.roundHalfUp(value);
    final sign = rounded < Decimal.zero ? '-' : '';
    return '$sign${_group(rounded.abs(), 2)}';
  }

  /// Preço unitário: 2 casas; abaixo de 1, até 8.
  static String unitPrice(Decimal value, String currency) {
    if (value.abs() >= Decimal.one) return money(value, currency);
    return '${_symbols[currency] ?? currency} ${number(value)}';
  }

  /// Até 8 casas, sem zeros à direita: `1.234,5`.
  static String number(Decimal value) {
    final rounded = DecimalMath.roundHalfUp(value, scale: 8);
    final sign = rounded < Decimal.zero ? '-' : '';
    final abs = rounded.abs();
    return '$sign${_group(abs, abs.scale)}';
  }

  static String _group(Decimal value, int decimals) {
    final fixed = value.toStringAsFixed(decimals);
    final parts = fixed.split('.');
    final integer = parts[0];
    final buffer = StringBuffer();
    for (var i = 0; i < integer.length; i++) {
      if (i > 0 && (integer.length - i) % 3 == 0) buffer.write('.');
      buffer.write(integer[i]);
    }
    if (parts.length > 1 && decimals > 0) buffer.write(',${parts[1]}');
    return buffer.toString();
  }
}
