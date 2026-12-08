import 'dart:isolate';

import '../../data/repositories/market_repository.dart';
import '../../domain/tax/brl_conversion.dart';
import '../../domain/tax/irpf_report.dart';
import '../../domain/portfolio/codes.dart';
import '../../domain/tax/irpf_rules.dart';
import '../../domain/tax/monthly_tax.dart';
import '../../domain/tax/tax_settings.dart';
import '../portfolio/portfolio_query.dart';

/// Monta o relatório para a declaração anual a partir do retrato da
/// carteira (IR parte A). O cálculo roda fora da tela (I-7) quando
/// [useIsolate].
class IrpfService {
  const IrpfService(this._market, {this.useIsolate = true});

  final MarketRepository _market;
  final bool useIsolate;

  /// PTAX guardadas das moedas dos ativos em moeda estrangeira (D-75).
  Future<FxTable> fxFor(PortfolioSnapshot snap) async {
    final currencies = {
      for (final a in snap.assets.values)
        if (a.currency != 'BRL') a.currency,
    };
    return FxTable({for (final c in currencies) c: await _market.ptaxRates(c)});
  }

  /// Ativos do exterior (Lei 14.754/2023): em moeda estrangeira ou de
  /// classe internacional.
  static Set<String> foreignAssetIds(PortfolioSnapshot snap) => {
    for (final a in snap.assets.values)
      if (a.currency != 'BRL' ||
          const {
            AssetClass.stockIntl,
            AssetClass.etfIntl,
            AssetClass.reit,
          }.contains(a.assetClass))
        a.id,
  };

  /// Apuração mensal e do exterior até dezembro do ano do [report] (D-78).
  static TaxLedgerMonthly monthly(
    IrpfAnnualReport report,
    PortfolioSnapshot snap, {
    required TaxIds taxIds,
    required TaxSettings settings,
  }) => TaxLedgerMonthly.compute(
    report: report,
    accounts: snap.accounts,
    institutions: snap.institutions,
    foreignAssetIds: foreignAssetIds(snap),
    taxIds: taxIds,
    settings: settings,
  );

  /// Anos que a tela oferece: os da tabela de regras.
  static List<int> get years => IrpfRules.years;

  /// Relatório do ano-calendário [year]; nulo se a tabela não tem o ano.
  Future<IrpfAnnualReport?> load(
    PortfolioSnapshot snap,
    int year,
    TaxIds taxIds, {
    TaxSettings settings = const TaxSettings(),
  }) async {
    final rules = IrpfRules.forYear(year);
    if (rules == null) return null;
    final fx = await fxFor(snap);
    final operations = snap.operations;
    final valuations = snap.valuations;
    final assets = snap.assets;
    final accounts = snap.accounts;
    final institutions = snap.institutions;
    final fixedIncome = snap.fixedIncome;
    IrpfAnnualReport run() => IrpfAnnualReport.compute(
      year: year,
      rules: rules,
      operations: operations,
      valuations: valuations,
      assets: assets,
      accounts: accounts,
      institutions: institutions,
      fixedIncome: fixedIncome,
      taxIds: taxIds,
      fx: fx,
      settings: settings,
    );
    return useIsolate ? Isolate.run(run) : run();
  }
}
