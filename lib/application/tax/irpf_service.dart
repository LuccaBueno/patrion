import 'dart:isolate';

import '../../domain/tax/irpf_report.dart';
import '../../domain/tax/irpf_rules.dart';
import '../portfolio/portfolio_query.dart';

/// Monta o relatório para a declaração anual a partir do retrato da
/// carteira (IR parte A). O cálculo roda fora da tela (I-7) quando
/// [useIsolate].
class IrpfService {
  const IrpfService({this.useIsolate = true});

  final bool useIsolate;

  /// Anos que a tela oferece: os da tabela de regras.
  static List<int> get years => IrpfRules.years;

  /// Relatório do ano-calendário [year]; nulo se a tabela não tem o ano.
  Future<IrpfAnnualReport?> load(
    PortfolioSnapshot snap,
    int year,
    TaxIds taxIds,
  ) {
    final rules = IrpfRules.forYear(year);
    if (rules == null) return Future.value();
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
    );
    return useIsolate ? Isolate.run(run) : Future.value(run());
  }
}
