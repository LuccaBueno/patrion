import 'package:decimal/decimal.dart';

import '../../core/money/decimal_math.dart';
import '../../core/time/local_date.dart';
import '../finance/business_calendar.dart';
import '../portfolio/codes.dart';
import '../portfolio/entities.dart';
import '../portfolio/operation_type.dart';
import '../portfolio/portfolio_calculator.dart';
import 'irpf_report.dart';
import 'irpf_rules.dart';
import 'tax_settings.dart';

/// Grupo de apuração com o seu estoque de prejuízos (D-78;
/// `docs/FORMULAS.md` §20).
enum TaxBucket {
  /// Operações comuns: ações (fora dos meses isentos), ETF e BDR.
  common('common', 'Operações comuns'),

  /// Day trade de ações, ETF e BDR.
  dayTrade('day_trade', 'Day trade'),

  /// Cotas de FII e Fiagro (comum e day trade), em demonstrativo próprio.
  fii('fii', 'FII e Fiagro'),

  /// Aplicações no exterior (Lei 14.754/2023), no ajuste anual.
  foreign('foreign', 'Exterior');

  const TaxBucket(this.code, this.label);

  final String code;
  final String label;

  /// Grupos da bolsa, apurados por mês (DARF 6015).
  static const monthly = [common, dayTrade, fii];
}

/// Um grupo num mês.
class BucketMonth {
  BucketMonth({
    required this.bucket,
    required this.result,
    required this.lossBefore,
    required this.base,
    required this.lossAfter,
    required this.rate,
  });

  final TaxBucket bucket;

  /// Resultado líquido do mês (ganhos menos perdas).
  final Decimal result;

  /// Prejuízo a compensar até o mês anterior.
  final Decimal lossBefore;

  /// Base de cálculo: o resultado positivo menos o prejuízo compensado.
  final Decimal base;

  /// Prejuízo a compensar depois do mês.
  final Decimal lossAfter;
  final Decimal rate;

  Decimal get tax => base * rate;
}

/// DARF de um período de apuração.
class Darf {
  const Darf({
    required this.code,
    required this.year,
    required this.month,
    required this.due,
    required this.amount,
  });

  /// Código de receita (6015 bolsa, 4600 cripto).
  final String code;
  final int year;
  final int month;

  /// Vencimento: último dia útil do mês seguinte.
  final LocalDate due;

  /// Valor principal, em reais com 2 casas.
  final Decimal amount;

  /// Chave do histórico de pagamento (`6015-2025-03`).
  String get key => '$code-$year-${month.toString().padLeft(2, '0')}';
}

/// Cripto custodiada no Brasil num mês (ganho de capital).
class CryptoMonth {
  CryptoMonth({
    required this.sales,
    required this.gain,
    required this.exempt,
    required this.tax,
  });

  /// Alienações de cripto do mês, no Brasil e no exterior (P&R 653).
  final Decimal sales;

  /// Soma dos ganhos por ativo no mês (as perdas não compensam).
  final Decimal gain;
  final bool exempt;
  final Decimal tax;
}

/// Um mês da apuração.
class MonthTax {
  MonthTax({
    required this.year,
    required this.month,
    required this.buckets,
    required this.stockSales,
    required this.stockExempt,
    required this.exemptGain,
    required this.irrfRegistered,
    required this.irrfEstimated,
    required this.irrfAvailable,
    required this.irrfUsed,
    required this.pendingBefore,
    required this.darf,
    required this.pendingAfter,
    required this.crypto,
    required this.cryptoDarf,
    required this.rulesConfirmed,
  });

  final int year;
  final int month;
  final Map<TaxBucket, BucketMonth> buckets;

  /// Vendas de ações para o limite de isenção.
  final Decimal stockSales;
  final bool stockExempt;

  /// Lucro das operações comuns com ações num mês isento.
  final Decimal exemptGain;

  /// IRRF ("dedo-duro") lançado no mês (operações de retenção).
  final Decimal irrfRegistered;

  /// IRRF calculado pelas regras (0,005% das vendas comuns e 1% do lucro
  /// de day trade por dia e corretora), usado quando nada foi lançado.
  final Decimal irrfEstimated;

  /// IRRF do mês mais o saldo de meses anteriores do mesmo ano.
  final Decimal irrfAvailable;

  /// IRRF descontado do imposto do mês.
  final Decimal irrfUsed;

  /// Imposto abaixo do DARF mínimo vindo de meses anteriores.
  final Decimal pendingBefore;

  /// DARF 6015 do mês; nulo sem imposto ou abaixo do mínimo.
  final Darf? darf;

  /// Imposto abaixo do mínimo que passa para o mês seguinte.
  final Decimal pendingAfter;
  final CryptoMonth? crypto;
  final Darf? cryptoDarf;

  /// As regras do ano foram conferidas na tabela (senão, usadas as do ano
  /// conferido mais próximo).
  final bool rulesConfirmed;

  /// IRRF usado: o lançado ou, sem lançamento, o calculado.
  bool get irrfIsEstimate => irrfRegistered == Decimal.zero;

  Decimal get irrfOfMonth =>
      irrfRegistered > Decimal.zero ? irrfRegistered : irrfEstimated;

  /// Imposto da bolsa no mês, antes do IRRF.
  Decimal get tax => buckets.values.fold(Decimal.zero, (s, b) => s + b.tax);

  LocalDate get first => LocalDate(year, month, 1);
}

/// Exterior (Lei 14.754/2023) num ano: ajuste anual a 15%.
class ForeignYear {
  ForeignYear({
    required this.year,
    required this.gains,
    required this.losses,
    required this.income,
    required this.foreignTax,
    this.foreignTaxByCountry = const {},
    this.creditCountries = TaxSettings.defaultCreditCountries,
    required this.lossBefore,
    required this.base,
    required this.lossAfter,
    required this.rate,
  });

  final int year;

  /// Ganhos nas vendas e resgates (com a variação cambial), em reais.
  final Decimal gains;

  /// Perdas nas vendas e resgates, em reais (positivo).
  final Decimal losses;

  /// Dividendos e outros rendimentos, em reais.
  final Decimal income;

  /// Imposto pago no exterior, em reais (PTAX de compra).
  final Decimal foreignTax;

  /// O mesmo imposto por país da fonte (ISO 3166 alfa-2; `??` sem país).
  final Map<String, Decimal> foreignTaxByCountry;

  /// Países com acordo ou reciprocidade marcados nas Configurações do IR.
  final Set<String> creditCountries;

  /// Imposto pago em países marcados: o único que pode ser deduzido.
  Decimal get creditableTax => foreignTaxByCountry.entries
      .where((e) => creditCountries.contains(e.key))
      .fold(Decimal.zero, (s, e) => s + e.value);

  /// Imposto pago em países sem acordo nem reciprocidade marcados.
  Decimal get nonCreditableTax => foreignTax - creditableTax;

  /// Perdas de anos anteriores a compensar.
  final Decimal lossBefore;
  final Decimal base;
  final Decimal lossAfter;
  final Decimal rate;

  Decimal get net => gains - losses + income;

  /// Imposto antes da dedução do pago no exterior.
  Decimal get tax => base * rate;

  /// Dedução do imposto pago no exterior: só o dos países com acordo ou
  /// reciprocidade marcados, limitada ao imposto (art. 4º; D-82).
  Decimal get credit => DecimalMath.min(creditableTax, tax);

  Decimal get due => tax - credit;
}

/// IRRF ("dedo-duro") de um ano para a declaração anual (D-82).
class IrrfYear {
  const IrrfYear({
    required this.year,
    required this.months,
    required this.used,
    required this.leftover,
  });

  factory IrrfYear.of(TaxLedgerMonthly ledger, int year) {
    final months = [
      for (final m in ledger.ofYear(year))
        if (m.irrfOfMonth > Decimal.zero)
          (m.month, m.irrfOfMonth, m.irrfIsEstimate),
    ];
    return IrrfYear(
      year: year,
      months: months,
      used: ledger.ofYear(year).fold(Decimal.zero, (s, m) => s + m.irrfUsed),
      leftover: ledger.irrfLeftover[year] ?? Decimal.zero,
    );
  }

  final int year;

  /// Mês, IRRF do mês e se foi calculado (sem retenção lançada).
  final List<(int, Decimal, bool)> months;

  /// Descontado dos DARFs do ano.
  final Decimal used;

  /// Não compensado até dezembro: o do 0,005% pode ser compensado na
  /// declaração (Lei 11.033/2004, art. 2º, § 7º, III); o do day trade pode
  /// ser pedido em restituição (P&R IRPF 2026, 715).
  final Decimal leftover;

  Decimal get total => months.fold(Decimal.zero, (s, m) => s + m.$2);
}

/// Apuração mensal da renda variável e anual do exterior até 31/12 de
/// [untilYear] (D-78). Função pura; auxílio, não orientação fiscal.
class TaxLedgerMonthly {
  TaxLedgerMonthly._(this.months, this.foreign, this.irrfLeftover);

  /// Meses desde o primeiro resultado até dezembro de `untilYear`.
  final List<MonthTax> months;

  /// Exterior por ano, a partir de 2024.
  final List<ForeignYear> foreign;

  /// Ano → IRRF não compensado até dezembro (Lei 11.033/2004, art. 2º,
  /// § 7º, III; P&R IRPF 2026, 715).
  final Map<int, Decimal> irrfLeftover;

  Iterable<MonthTax> ofYear(int year) => months.where((m) => m.year == year);

  Iterable<Darf> darfs() => [
    for (final m in months) ...[?m.darf, ?m.cryptoDarf],
  ];

  /// Primeiro ano da Lei 14.754/2023.
  static const foreignFirstYear = 2024;

  /// Último dia útil do mês seguinte a [year]/[month] (P&R 730). O dia 31/12
  /// não conta: não há expediente bancário ao público.
  static LocalDate dueDate(int year, int month, BusinessCalendar calendar) {
    final next = LocalDate(year, month, 1).addMonths(1);
    var d = next.addMonths(1).addDays(-1);
    while (!calendar.isBusinessDay(d) || (d.month == 12 && d.day == 31)) {
      d = d.addDays(-1);
    }
    return d;
  }

  static TaxLedgerMonthly compute({
    required IrpfAnnualReport report,
    required Map<String, Account> accounts,
    required Map<String, Institution> institutions,
    required Set<String> foreignAssetIds,
    TaxIds taxIds = const TaxIds(),
    TaxSettings settings = const TaxSettings(),
    BusinessCalendar? calendar,
  }) {
    final cal = calendar ?? BusinessCalendar.brazil;
    final untilYear = report.year;
    final assets = report.convertedAssets;
    final opsById = {for (final o in report.operations) o.id: o};

    IrpfRules rulesOf(int year) =>
        IrpfRules.forYear(year) ??
        IrpfRules.forYear(
          IrpfRules.years.where((y) => IrpfRules.forYear(y)!.confirmed).first,
        )!;

    bool foreignCustody(String? accountId) {
      final account = accounts[accountId];
      if (account == null || account.kind == AccountKind.cryptoWallet) {
        return false;
      }
      final country = institutions[account.institutionId]?.country;
      return country != null && country.toUpperCase() != 'BR';
    }

    // Separa os resultados por mês.
    final byMonth = <(int, int), List<Realization>>{};
    for (final r in report.allRealized) {
      (byMonth[(r.date.year, r.date.month)] ??= []).add(r);
    }
    final withholdings = <(int, int), Decimal>{};
    final foreignIncome = <int, (Decimal, Decimal)>{};
    final foreignTaxByCountry = <int, Map<String, Decimal>>{};
    for (final o in report.operations) {
      final asset = assets[o.assetId];
      if (asset == null || o.tradeDate.year > untilYear) continue;
      if (foreignAssetIds.contains(asset.id)) {
        if (o.type.isIncome && o.currency == 'BRL') {
          final (g, t) =
              foreignIncome[o.tradeDate.year] ?? (Decimal.zero, Decimal.zero);
          foreignIncome[o.tradeDate.year] = (g + o.amount, t + o.taxes);
          if (o.taxes != Decimal.zero) {
            final country = asset.country.trim().isEmpty
                ? '??'
                : asset.country.trim().toUpperCase();
            final byCountry = foreignTaxByCountry[o.tradeDate.year] ??= {};
            byCountry[country] = (byCountry[country] ?? Decimal.zero) + o.taxes;
          }
        }
        continue;
      }
      if (o.type == OperationType.withholding &&
          o.currency == 'BRL' &&
          _bolsa.contains(asset.assetClass)) {
        final k = (o.tradeDate.year, o.tradeDate.month);
        withholdings[k] = (withholdings[k] ?? Decimal.zero) + o.amount;
      }
    }
    final first = [
      ...byMonth.keys,
      ...withholdings.keys,
    ].fold<(int, int)?>(null, (a, b) => a == null || _before(b, a) ? b : a);

    final months = <MonthTax>[];
    final irrfLeftover = <int, Decimal>{};
    final foreignByYear = <int, (Decimal, Decimal)>{};
    final loss = {
      for (final b in TaxBucket.values) b: settings.priorLoss(b.code),
    };
    var pending = Decimal.zero;
    var cryptoPending = Decimal.zero;
    var irrfCarry = Decimal.zero;

    if (first != null) {
      for (var (y, m) = first; y <= untilYear; (y, m) = _next(y, m)) {
        if (m == 1) irrfCarry = Decimal.zero;
        final rules = rulesOf(y);
        final list = byMonth[(y, m)] ?? const <Realization>[];
        final results = {for (final b in TaxBucket.monthly) b: Decimal.zero};
        var stockSales = Decimal.zero;
        var stockSwing = Decimal.zero;
        // Vendas comuns do mês por corretora: o mínimo de R\$ 1,00 vale
        // para a soma do mês (Lei 11.033/2004, art. 2º, §§ 4º e 5º), e quem
        // retém é a corretora que recebe a ordem (§ 6º) (D-82).
        final swingSalesForIrrf = <String, Decimal>{};
        final dayTradeByDay = <(String, LocalDate), Decimal>{};
        var cryptoSales = Decimal.zero;
        final cryptoByAsset = <String, Decimal>{};
        void addSwing(Realization r, Decimal sale) {
          final k = accounts[r.accountId]?.institutionId ?? r.accountId;
          swingSalesForIrrf[k] = (swingSalesForIrrf[k] ?? Decimal.zero) + sale;
        }

        for (final r in list) {
          final asset = assets[r.assetId];
          if (asset == null || r.currency != 'BRL') continue;
          final op = opsById[r.operationId];
          final sale = _grossSale(r, op);
          final c = asset.assetClass;
          if (c == AssetClass.crypto) {
            cryptoSales += sale;
            if (foreignCustody(op?.accountId)) {
              _addForeign(foreignByYear, y, r.result);
            } else {
              cryptoByAsset[asset.id] =
                  (cryptoByAsset[asset.id] ?? Decimal.zero) + r.result;
            }
            continue;
          }
          if (foreignAssetIds.contains(asset.id)) {
            _addForeign(foreignByYear, y, r.result);
            continue;
          }
          if (!_bolsa.contains(c)) continue;
          if (c == AssetClass.etfBr &&
              taxIds.etfKindOf(asset) == EtfKind.fixedIncome) {
            continue;
          }
          if (c == AssetClass.fii) {
            results[TaxBucket.fii] = results[TaxBucket.fii]! + r.result;
            if (!r.dayTrade) addSwing(r, sale);
          } else if (r.dayTrade) {
            results[TaxBucket.dayTrade] =
                results[TaxBucket.dayTrade]! + r.result;
            final k = (r.accountId, r.date);
            dayTradeByDay[k] = (dayTradeByDay[k] ?? Decimal.zero) + r.result;
          } else if (c == AssetClass.stockBr) {
            stockSwing += r.result;
            addSwing(r, sale);
          } else {
            results[TaxBucket.common] = results[TaxBucket.common]! + r.result;
            addSwing(r, sale);
          }
          if (c == AssetClass.stockBr &&
              (!r.dayTrade || settings.dayTradeInLimit)) {
            stockSales += sale;
          }
        }

        // Ações: mês isento até o limite; o prejuízo de mês isento
        // compensa (P&R 729).
        final stockExempt =
            stockSales > Decimal.zero &&
            stockSales <= rules.stockExemptionLimit;
        final exemptGain = stockExempt && stockSwing > Decimal.zero
            ? stockSwing
            : Decimal.zero;
        if (!stockExempt || stockSwing < Decimal.zero) {
          results[TaxBucket.common] = results[TaxBucket.common]! + stockSwing;
        }

        final buckets = <TaxBucket, BucketMonth>{};
        for (final b in TaxBucket.monthly) {
          final result = results[b]!;
          final before = loss[b]!;
          Decimal base;
          Decimal after;
          if (result > Decimal.zero) {
            final used = DecimalMath.min(before, result);
            base = result - used;
            after = before - used;
          } else {
            base = Decimal.zero;
            after = before - result;
          }
          loss[b] = after;
          if (result != Decimal.zero || before != Decimal.zero) {
            buckets[b] = BucketMonth(
              bucket: b,
              result: result,
              lossBefore: before,
              base: base,
              lossAfter: after,
              rate: switch (b) {
                TaxBucket.dayTrade => rules.dayTradeRate,
                TaxBucket.fii => rules.fiiRate,
                _ => rules.swingTradeRate,
              },
            );
          }
        }

        // IRRF: o lançado; sem lançamento, o calculado pelas regras.
        final registered = withholdings[(y, m)] ?? Decimal.zero;
        var estimated = Decimal.zero;
        for (final s in swingSalesForIrrf.values) {
          final w = s * rules.swingWithholdingRate;
          if (w > rules.withholdingMinimum) estimated += w;
        }
        for (final v in dayTradeByDay.values) {
          if (v > Decimal.zero) estimated += v * rules.dayTradeWithholdingRate;
        }
        estimated = DecimalMath.roundHalfUp(estimated);
        final irrfMonth = registered > Decimal.zero ? registered : estimated;
        final tax = buckets.values.fold(Decimal.zero, (s, b) => s + b.tax);
        final available = irrfCarry + irrfMonth;
        final used = DecimalMath.min(available, tax);
        irrfCarry = available - used;
        if (m == 12) irrfLeftover[y] = irrfCarry;

        final dueNow = DecimalMath.roundHalfUp(tax - used + pending);
        final pendingBefore = pending;
        Darf? darf;
        if (dueNow >= rules.darfMinimum) {
          darf = Darf(
            code: rules.darfCode,
            year: y,
            month: m,
            due: dueDate(y, m, cal),
            amount: dueNow,
          );
          pending = Decimal.zero;
        } else {
          pending = dueNow;
        }

        // Cripto no Brasil: ganho de capital acima de R$ 35 mil no mês.
        CryptoMonth? crypto;
        Darf? cryptoDarf;
        if (cryptoSales > Decimal.zero) {
          final gain = cryptoByAsset.values
              .where((g) => g > Decimal.zero)
              .fold(Decimal.zero, (s, g) => s + g);
          final exempt = cryptoSales <= rules.cryptoExemptionLimit;
          final cTax = exempt ? Decimal.zero : rules.capitalGainTax(gain);
          crypto = CryptoMonth(
            sales: cryptoSales,
            gain: gain,
            exempt: exempt,
            tax: cTax,
          );
          final cDue = DecimalMath.roundHalfUp(cTax + cryptoPending);
          if (cDue >= rules.darfMinimum) {
            cryptoDarf = Darf(
              code: rules.cryptoDarfCode,
              year: y,
              month: m,
              due: dueDate(y, m, cal),
              amount: cDue,
            );
            cryptoPending = Decimal.zero;
          } else {
            cryptoPending = cDue;
          }
        }

        months.add(
          MonthTax(
            year: y,
            month: m,
            buckets: buckets,
            stockSales: stockSales,
            stockExempt: stockExempt,
            exemptGain: exemptGain,
            irrfRegistered: registered,
            irrfEstimated: estimated,
            irrfAvailable: available,
            irrfUsed: used,
            pendingBefore: pendingBefore,
            darf: darf,
            pendingAfter: pending,
            crypto: crypto,
            cryptoDarf: cryptoDarf,
            rulesConfirmed: IrpfRules.forYear(y)?.confirmed ?? false,
          ),
        );
      }
    }

    // Exterior: ajuste anual a partir de 2024.
    final foreign = <ForeignYear>[];
    var foreignLoss = settings.priorLoss(TaxBucket.foreign.code);
    for (var y = foreignFirstYear; y <= untilYear; y++) {
      final (gains, losses) = foreignByYear[y] ?? (Decimal.zero, Decimal.zero);
      final (income, paid) = foreignIncome[y] ?? (Decimal.zero, Decimal.zero);
      if (gains == Decimal.zero &&
          losses == Decimal.zero &&
          income == Decimal.zero &&
          foreignLoss == Decimal.zero) {
        continue;
      }
      final net = gains - losses + income;
      final before = foreignLoss;
      Decimal base;
      if (net > Decimal.zero) {
        final used = DecimalMath.min(before, net);
        base = net - used;
        foreignLoss = before - used;
      } else {
        base = Decimal.zero;
        foreignLoss = before - net;
      }
      foreign.add(
        ForeignYear(
          year: y,
          gains: gains,
          losses: losses,
          income: income,
          foreignTax: paid,
          foreignTaxByCountry: foreignTaxByCountry[y] ?? const {},
          creditCountries: settings.creditCountries,
          lossBefore: before,
          base: base,
          lossAfter: foreignLoss,
          rate: rulesOf(y).foreignRate,
        ),
      );
    }
    return TaxLedgerMonthly._(months, foreign, irrfLeftover);
  }

  static const _bolsa = {
    AssetClass.stockBr,
    AssetClass.etfBr,
    AssetClass.bdr,
    AssetClass.fii,
  };

  static void _addForeign(
    Map<int, (Decimal, Decimal)> byYear,
    int year,
    Decimal result,
  ) {
    final (g, l) = byYear[year] ?? (Decimal.zero, Decimal.zero);
    byYear[year] = result >= Decimal.zero ? (g + result, l) : (g, l - result);
  }

  static bool _before((int, int) a, (int, int) b) =>
      a.$1 < b.$1 || (a.$1 == b.$1 && a.$2 < b.$2);

  static (int, int) _next(int y, int m) => m == 12 ? (y + 1, 1) : (y, m + 1);

  /// Valor de alienação da parte vendida (como no relatório anual).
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
