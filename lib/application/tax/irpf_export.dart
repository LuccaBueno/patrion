import 'dart:convert';
import 'dart:typed_data';

import 'package:decimal/decimal.dart';

import '../../domain/portfolio/entities.dart';
import '../../domain/tax/monthly_tax.dart';
import '../../domain/tax/cnpj.dart';
import '../../domain/tax/irpf_report.dart';

/// Aviso fixo da tela, do texto copiado e das exportações.
const irpfDisclaimer =
    'Confira com o informe da corretora e com a Receita. Auxílio ao '
    'preenchimento: não substitui o contador nem o programa da Receita.';

/// Uma tabela exportada (CSV e PDF usam as mesmas linhas).
class ExportTable {
  const ExportTable(this.title, this.headers, this.rows);

  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

/// Textos e tabelas do relatório do IR (parte A), prontos para copiar e
/// exportar. Os nomes vêm do retrato da carteira; os valores, de
/// [TaxText] (sem o "olho" de ocultar valores).
class IrpfExport {
  IrpfExport(
    this.report, {
    required this.assets,
    required this.accountName,
    this.ledger,
  });

  final IrpfAnnualReport report;

  /// Apuração mensal (parte B), para o IRRF do ano; nula sem ela.
  final TaxLedgerMonthly? ledger;
  final Map<String, Asset> assets;

  /// Nome da instituição da conta.
  final String Function(String accountId) accountName;

  int get _year => report.year;

  String symbolOf(String assetId) =>
      assets[assetId]?.symbol.trim().toUpperCase() ?? '—';

  String _payer(String assetId) {
    final a = assets[assetId];
    if (a == null) return '—';
    final name = a.name.trim();
    return name.isEmpty || name.toUpperCase() == symbolOf(assetId)
        ? symbolOf(assetId)
        : '$name (${symbolOf(assetId)})';
  }

  static String _cnpj(String? cnpj) => cnpj == null ? '' : Cnpj.format(cnpj);

  static String _amount(Decimal v, String currency) =>
      currency == 'BRL' ? TaxText.amount(v) : TaxText.money(v, currency);

  // -- Texto de uma linha (botão "Copiar") -----------------------------------

  String assetText(AssetDeclaration b) {
    final c = b.code;
    return [
      if (c != null) ...[
        'Grupo: ${c.group} - ${c.groupName}',
        'Código: ${c.code} - ${c.name}',
      ],
      'Localização: ${b.abroad ? 'exterior (informe o país)' : '105 - Brasil'}',
      if (b.cnpjOwner != CnpjOwner.none)
        '${b.cnpjOwner.label}: ${b.cnpj == null ? '(informe)' : _cnpj(b.cnpj)}',
      if (b.ticker != null) 'Negociado em bolsa: sim. Código: ${b.ticker}',
      'Discriminação: ${b.description}',
      'Situação em 31/12/${_year - 1}: ${_amount(b.costBefore, b.currency)}',
      'Situação em 31/12/$_year: ${_amount(b.cost, b.currency)}',
      if (b.original case final o?)
        'Em ${o.currency}: ${TaxText.money(o.costBefore, o.currency)} em '
            '31/12/${_year - 1} e ${TaxText.money(o.cost, o.currency)} em '
            '31/12/$_year (convertido pela PTAX de venda de cada compra)',
    ].join('\n');
  }

  String incomeText(IncomeLine l) => [
    if (l.code != null) 'Linha: ${l.code!.code} - ${l.code!.name}',
    'CNPJ da fonte pagadora: ${l.cnpj == null ? '(informe)' : _cnpj(l.cnpj)}',
    'Nome da fonte pagadora: ${_payer(l.assetId)}',
    if (l.treatment == IncomeTreatment.fiiIncome)
      'Descrição: Rendimentos de FII',
    'Valor bruto: ${_amount(l.gross, l.currency)}',
    if (l.withheld > Decimal.zero)
      'Imposto retido: ${_amount(l.withheld, l.currency)}',
    'Valor líquido: ${_amount(l.net, l.currency)}',
  ].join('\n');

  String exemptStocksText() {
    final code = report.rules.stockGainsExempt;
    return 'Rendimentos Isentos e Não Tributáveis\n'
        'Linha: ${code.code} - ${code.name}\n'
        'Valor: ${TaxText.amount(report.exemptStockGains)}';
  }

  // -- Tabelas ----------------------------------------------------------------

  static String treatmentLabel(IncomeTreatment t) => switch (t) {
    IncomeTreatment.dividends => 'Isento',
    IncomeTreatment.fiiIncome => 'Isento',
    IncomeTreatment.jcp => 'Tributação exclusiva',
    IncomeTreatment.foreign => 'Exterior (Lei 14.754/2023)',
    IncomeTreatment.unclassified => 'Conferir no informe',
  };

  static String monthLabel(int month, int year) =>
      '${month.toString().padLeft(2, '0')}/$year';

  /// Texto do IRRF do ano para copiar.
  static String irrfText(IrrfYear y) => [
    'IRRF (dedo-duro) de ${y.year}: ${TaxText.money(y.total, 'BRL')}',
    'Compensado nos DARFs do ano: ${TaxText.money(y.used, 'BRL')}',
    'Não compensado até dezembro: ${TaxText.money(y.leftover, 'BRL')}',
    for (final (m, v, _) in y.months)
      '${monthLabel(m, y.year)}: ${TaxText.money(v, 'BRL')}',
  ].join('\n');

  List<ExportTable> tables() => [
    ExportTable(
      'Bens e Direitos em 31/12/$_year (custo de aquisição)',
      [
        'Grupo',
        'Código',
        'Ativo',
        'Conta',
        'Localização',
        'CNPJ',
        'Código de negociação',
        'Discriminação',
        'Moeda',
        'Situação em 31/12/${_year - 1}',
        'Situação em 31/12/$_year',
        'Moeda original',
        'Original em 31/12/${_year - 1}',
        'Original em 31/12/$_year',
        'Observações',
      ],
      [
        for (final b in report.assets)
          [
            b.code?.group ?? '',
            b.code?.code ?? '',
            symbolOf(b.assetId),
            b.accountId == null ? 'Por CPF' : accountName(b.accountId!),
            b.abroad ? 'Exterior' : 'Brasil',
            _cnpj(b.cnpj),
            b.ticker ?? '',
            b.description,
            b.currency,
            TaxText.amount(b.costBefore),
            TaxText.amount(b.cost),
            b.original?.currency ?? '',
            b.original == null ? '' : TaxText.amount(b.original!.costBefore),
            b.original == null ? '' : TaxText.amount(b.original!.cost),
            [
              ...b.warnings,
              if (b.cnpjMissing) '${b.cnpjOwner.label} não informado.',
              if (b.belowThreshold) 'Abaixo do valor obrigatório.',
            ].join(' '),
          ],
      ],
    ),
    ExportTable(
      'Rendimentos de $_year por fonte pagadora',
      [
        'Ficha',
        'Linha',
        'Fonte pagadora',
        'CNPJ',
        'Moeda',
        'Bruto',
        'Imposto retido',
        'Líquido',
        'Lançamentos',
      ],
      [
        for (final l in report.income)
          [
            treatmentLabel(l.treatment),
            l.code?.code ?? '',
            _payer(l.assetId),
            _cnpj(l.cnpj),
            l.currency,
            TaxText.amount(l.gross),
            TaxText.amount(l.withheld),
            TaxText.amount(l.net),
            '${l.count}',
          ],
      ],
    ),
    ExportTable(
      'Ações: vendas e lucro isento por mês em $_year',
      ['Mês', 'Vendas de ações', 'Resultado (comum)', 'Isento', 'Lucro isento'],
      [
        for (final m in report.stockMonths)
          [
            monthLabel(m.month, _year),
            TaxText.amount(m.sales),
            TaxText.amount(m.result),
            m.exempt ? 'Sim' : 'Não',
            TaxText.amount(m.exemptGain),
          ],
        [
          'Total (linha ${report.rules.stockGainsExempt.code})',
          '',
          '',
          '',
          TaxText.amount(report.exemptStockGains),
        ],
      ],
    ),
    if (ledger case final l?)
      if (IrrfYear.of(l, _year) case final y when y.total > Decimal.zero)
        ExportTable(
          'IRRF (dedo-duro) de $_year para a declaração',
          ['Mês', 'IRRF', 'Origem'],
          [
            for (final (m, v, estimate) in y.months)
              [
                monthLabel(m, _year),
                TaxText.amount(v),
                estimate ? 'Calculado' : 'Lançado',
              ],
            ['Total do ano', TaxText.amount(y.total), ''],
            ['Compensado nos DARFs', TaxText.amount(y.used), ''],
            ['Não compensado até dezembro', TaxText.amount(y.leftover), ''],
          ],
        ),
    ExportTable(
      'Renda variável por mês em $_year',
      ['Mês', 'Categoria', 'Moeda', 'Vendas', 'Resultado', 'Resultados'],
      [
        for (final r in report.months)
          [
            monthLabel(r.month, _year),
            r.category.label,
            r.currency,
            TaxText.amount(r.sales),
            TaxText.amount(r.result),
            '${r.count}',
          ],
      ],
    ),
  ];

  /// CSV em UTF-8 com BOM, separado por ponto e vírgula (Excel em pt-BR),
  /// com uma seção por tabela.
  Uint8List csv() {
    final buffer = StringBuffer()
      ..write('Patrion - Imposto de Renda $_year;\r\n')
      ..write('${_csvCell(irpfDisclaimer)}\r\n');
    for (final t in tables()) {
      buffer
        ..write('\r\n')
        ..write('${_csvCell(t.title)}\r\n')
        ..write('${t.headers.map(_csvCell).join(';')}\r\n');
      for (final row in t.rows) {
        buffer.write('${row.map(_csvCell).join(';')}\r\n');
      }
    }
    return Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode('$buffer')]);
  }

  static String _csvCell(String value) {
    final needsQuote = value.contains(RegExp('[;"\r\n]'));
    final escaped = value.replaceAll('"', '""');
    return needsQuote ? '"$escaped"' : escaped;
  }
}
