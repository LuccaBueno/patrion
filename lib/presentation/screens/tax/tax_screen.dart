import 'package:clock/clock.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/portfolio/portfolio_query.dart';
import '../../../application/tax/irpf_export.dart';
import '../../../application/tax/irpf_service.dart';
import '../../../core/time/local_date.dart';
import '../../../domain/portfolio/entities.dart';
import '../../../domain/tax/brl_conversion.dart';
import '../../../domain/tax/cnpj.dart';
import '../../../domain/tax/irpf_report.dart';
import '../../../domain/tax/monthly_tax.dart';
import '../../../domain/tax/tax_settings.dart';
import '../../../infrastructure/reports/irpf_pdf.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import 'tax_monthly_tab.dart';

/// Imposto de Renda (IR parte A; `docs/FORMULAS.md` §19; DECISIONS D-74):
/// auxílio ao preenchimento da declaração anual a partir da apuração por
/// CPF. Bens e Direitos em 31/12, proventos por fonte pagadora, lucro
/// isento de ações e a renda variável por mês, com "Copiar" em cada linha e
/// exportação em CSV e PDF. Não substitui o contador nem o programa da
/// Receita.
class TaxScreen extends ConsumerStatefulWidget {
  const TaxScreen({super.key});

  @override
  ConsumerState<TaxScreen> createState() => _TaxScreenState();
}

class _TaxScreenState extends ConsumerState<TaxScreen> {
  late int _year = _defaultYear();

  /// O ano mais recente da tabela que já terminou; senão, o mais recente.
  int _defaultYear() {
    final now = ref.read(wallClockProvider).now().year;
    final years = IrpfService.years;
    return years.where((y) => y < now).firstOrNull ?? years.first;
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(irpfReportProvider(_year));
    final snap = ref.watch(portfolioSnapshotProvider).value;
    final ready = report.value != null && snap != null;
    return PageScaffold(
      title: 'Imposto de Renda',
      subtitle:
          'Auxílio ao preenchimento da declaração anual, pela apuração '
          'por CPF',
      actions: [
        IconButton(
          key: const Key('tax-settings'),
          tooltip: 'Configurações do IR',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const TaxSettingsDialog(),
          ),
        ),
        DropdownButton<int>(
          key: const Key('tax-year'),
          value: _year,
          // Fechado, só o ano: o título da tela precisa de espaço.
          selectedItemBuilder: (_) => [
            for (final y in IrpfService.years) Center(child: Text('Ano $y')),
          ],
          items: [
            for (final y in IrpfService.years)
              DropdownMenuItem(
                value: y,
                child: Text('Ano-calendário $y (declaração ${y + 1})'),
              ),
          ],
          onChanged: (y) => setState(() => _year = y ?? _year),
        ),
        PopupMenuButton<bool>(
          key: const Key('tax-export'),
          enabled: ready,
          tooltip: 'Exportar',
          onSelected: (pdf) => _export(context, report.value!, snap!, pdf: pdf),
          itemBuilder: (_) => const [
            PopupMenuItem(
              key: Key('tax-export-csv'),
              value: false,
              child: Text('Exportar CSV'),
            ),
            PopupMenuItem(
              key: Key('tax-export-pdf'),
              value: true,
              child: Text('Exportar PDF'),
            ),
          ],
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.download_outlined),
                SizedBox(width: 6),
                Text('Exportar'),
              ],
            ),
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Disclaimer(),
          const SizedBox(height: 8),
          Expanded(
            child: AsyncBody(
              value: report,
              builder: (r) => r == null || snap == null
                  ? const Center(child: CircularProgressIndicator())
                  : _Body(report: r, snap: snap),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _export(
    BuildContext context,
    IrpfAnnualReport report,
    PortfolioSnapshot snap, {
    required bool pdf,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final ledger = await ref.read(taxMonthlyProvider(report.year).future);
    final export = exportOf(report, snap, ledger: ledger);
    try {
      final bytes = pdf
          ? await IrpfPdf.build(
              export,
              generatedAt: Fmt.date(LocalDate.fromDateTime(clock.now())),
            )
          : export.csv();
      final path = await ref
          .read(fileDialogsProvider)
          .saveBytes(
            dialogTitle: pdf ? 'Salvar PDF' : 'Salvar CSV',
            suggestedName:
                'patrion-imposto-de-renda-${report.year}.${pdf ? 'pdf' : 'csv'}',
            extension: pdf ? 'pdf' : 'csv',
            bytes: bytes,
          );
      if (path != null) {
        messenger.showSnackBar(SnackBar(content: Text('Salvo em $path')));
      }
    } on Exception catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Não foi possível exportar: $e')),
      );
    }
  }
}

/// Textos e tabelas do relatório com os nomes do retrato.
IrpfExport exportOf(
  IrpfAnnualReport report,
  PortfolioSnapshot snap, {
  TaxLedgerMonthly? ledger,
}) => IrpfExport(
  report,
  ledger: ledger,
  assets: snap.assets,
  accountName: (id) =>
      snap.institutionOfAccount(id)?.name ?? snap.accountLabel(id),
);

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const Key('tax-disclaimer'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.gavel_outlined, color: scheme.onTertiaryContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              irpfDisclaimer,
              style: TextStyle(color: scheme.onTertiaryContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.report, required this.snap});

  final IrpfAnnualReport report;
  final PortfolioSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final rules = report.rules;
    final export = exportOf(report, snap);
    return DefaultTabController(
      length: 5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!rules.confirmed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _Notes(key: const Key('tax-notes'), notes: rules.notes),
            ),
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(key: Key('tax-tab-assets'), text: 'Bens e Direitos'),
              Tab(key: Key('tax-tab-income'), text: 'Rendimentos'),
              Tab(key: Key('tax-tab-variable'), text: 'Renda variável'),
              Tab(key: Key('tax-tab-monthly'), text: 'Apuração mensal e DARF'),
              Tab(key: Key('tax-tab-foreign'), text: 'Exterior'),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TabBarView(
              children: [
                _AssetsTab(report: report, snap: snap, export: export),
                _IncomeTab(report: report, snap: snap, export: export),
                _VariableTab(report: report, export: export),
                TaxMonthlyTab(year: report.year),
                TaxForeignTab(year: report.year),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({required this.notes, super.key});

  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final n in notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(n, style: theme.textTheme.bodySmall)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Copia [text] e avisa.
void copyText(BuildContext context, String text) {
  Clipboard.setData(ClipboardData(text: text));
  ScaffoldMessenger.of(context)
      .showSnackBar(const SnackBar(content: Text('Copiado.')));
}

class _CopyButton extends StatelessWidget {
  const _CopyButton({required this.text, super.key});

  final String text;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Copiar',
    icon: const Icon(Icons.copy_outlined, size: 18),
    onPressed: () => copyText(context, text),
  );
}

// -- Bens e Direitos ----------------------------------------------------------

class _AssetsTab extends ConsumerWidget {
  const _AssetsTab({
    required this.report,
    required this.snap,
    required this.export,
  });

  final IrpfAnnualReport report;
  final PortfolioSnapshot snap;
  final IrpfExport export;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (report.assets.isEmpty) {
      return const Align(
        alignment: Alignment.topLeft,
        child: MessageCard(
          key: Key('tax-assets-empty'),
          icon: Icons.info_outline,
          title: 'Nenhum bem no fim do ano',
          message:
              'Aparecem aqui os ativos com posição em 31/12 do ano escolhido '
              'ou do ano anterior.',
        ),
      );
    }
    final ids = ref.watch(taxIdsProvider).value ?? const TaxIds();
    final usedIds = {
      for (final p in snap.state.positions)
        ?snap.accounts[p.accountId]?.institutionId,
    };
    final used = [for (final id in usedIds) ?snap.institutions[id]]
      ..sort((a, b) => a.name.compareTo(b.name));
    return ListView(
      key: const Key('tax-assets'),
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Text(
          'Pelo custo de aquisição (preço médio único por CPF nas ações, FIIs, '
          'ETFs, BDRs e cripto; renda fixa por conta). O programa da Receita '
          'pede o valor em reais: os bens em moeda estrangeira são '
          'convertidos pela PTAX de venda da data de cada compra.',
          style: muted,
        ),
        const SizedBox(height: 8),
        for (final MapEntry(key: currency, value: from)
            in report.missingFx.entries)
          _MissingPtaxCard(currency: currency, from: from),
        ExpansionTile(
          key: const Key('tax-institutions'),
          tilePadding: EdgeInsets.zero,
          title: const Text('CNPJs das corretoras e bancos'),
          subtitle: Text(
            'Entram na discriminação e nas criptos custodiadas',
            style: muted,
          ),
          children: [
            for (final i in used)
              ListTile(
                key: Key('tax-inst-${i.id}'),
                dense: true,
                title: Text(i.name),
                subtitle: Text(
                  ids.ofInstitution(i) == null
                      ? 'CNPJ não informado'
                      : Cnpj.format(ids.ofInstitution(i)!),
                ),
                trailing: IconButton(
                  tooltip: 'Editar CNPJ',
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  onPressed: () => _editCnpj(
                    context,
                    ref,
                    title: 'CNPJ de ${i.name}',
                    current: ids.ofInstitution(i),
                    save: (v) => ref
                        .read(taxIdsPreferencesProvider)
                        .setForInstitution(i, v),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final b in report.assets)
          _AssetCard(
            key: Key(
              'tax-asset-${b.assetId}${b.accountId == null ? '' : '-${b.accountId}'}',
            ),
            item: b,
            snap: snap,
            export: export,
            year: report.year,
          ),
      ],
    );
  }
}

class _AssetCard extends ConsumerWidget {
  const _AssetCard({
    required this.item,
    required this.snap,
    required this.export,
    required this.year,
    super.key,
  });

  final AssetDeclaration item;
  final PortfolioSnapshot snap;
  final IrpfExport export;
  final int year;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final asset = snap.assets[item.assetId];
    final code = item.code;
    final editable =
        asset != null &&
        (item.cnpjOwner == CnpjOwner.issuer ||
            item.cnpjOwner == CnpjOwner.fund);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Chip(
                  label: Text(
                    code == null ? 'Sem código' : '${code.group}.${code.code}',
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        export.symbolOf(item.assetId),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        [
                          ?code?.name,
                          if (item.accountId != null)
                            snap.accountLabel(item.accountId!),
                          if (item.abroad) 'Exterior',
                        ].join(' · '),
                        style: muted,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                _CopyButton(
                  key: Key('tax-copy-${item.assetId}'),
                  text: export.assetText(item),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(item.description),
            const SizedBox(height: 8),
            Wrap(
              spacing: 32,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Figure(
                  label: 'Situação em 31/12/${year - 1}',
                  value: Fmt.money(item.costBefore, item.currency),
                ),
                _Figure(
                  label: 'Situação em 31/12/$year',
                  value: Fmt.money(item.cost, item.currency),
                ),
                if (item.original case final o?)
                  _Figure(
                    key: Key('tax-original-${item.assetId}'),
                    label: 'Em ${o.currency} (31/12/${year - 1} → $year)',
                    value:
                        '${Fmt.money(o.costBefore, o.currency)} → '
                        '${Fmt.money(o.cost, o.currency)}',
                  ),
                if (item.ticker != null)
                  _Figure(label: 'Código de negociação', value: item.ticker!),
                if (item.cnpjOwner != CnpjOwner.none)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _Figure(
                        label: item.cnpjOwner.label,
                        value: item.cnpj == null
                            ? 'Não informado'
                            : Cnpj.format(item.cnpj!),
                      ),
                      if (editable)
                        IconButton(
                          key: Key('tax-cnpj-${item.assetId}'),
                          tooltip: 'Editar CNPJ',
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _editCnpj(
                            context,
                            ref,
                            title:
                                '${item.cnpjOwner.label} de '
                                '${export.symbolOf(item.assetId)}',
                            current: item.cnpj,
                            save: (v) => ref
                                .read(taxIdsPreferencesProvider)
                                .setForAsset(asset, v),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
            for (final w in [
              ...item.warnings,
              if (item.cnpjOwner == CnpjOwner.custodian && item.cnpj == null)
                'Informe o CNPJ da custodiante em "CNPJs das corretoras e '
                    'bancos".',
              if (item.belowThreshold)
                'Custo abaixo do valor a partir do qual a declaração é '
                    'obrigatória: pode ficar de fora.',
            ])
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_outlined,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: Text(w, style: muted)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(value, style: theme.textTheme.titleSmall),
      ],
    );
  }
}

Future<void> _editCnpj(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required String? current,
  required Future<void> Function(String?) save,
}) => showDialog<void>(
  context: context,
  builder: (_) => _CnpjDialog(title: title, current: current, save: save),
);

class _CnpjDialog extends StatefulWidget {
  const _CnpjDialog({
    required this.title,
    required this.current,
    required this.save,
  });

  final String title;
  final String? current;
  final Future<void> Function(String?) save;

  @override
  State<_CnpjDialog> createState() => _CnpjDialogState();
}

class _CnpjDialogState extends State<_CnpjDialog> {
  late final _controller = TextEditingController(
    text: widget.current == null ? '' : Cnpj.format(widget.current!),
  );
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final text = _controller.text.trim();
    await widget.save(text.isEmpty ? null : text);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => FormDialog(
    title: widget.title,
    formKey: _formKey,
    width: 420,
    saving: _saving,
    onSave: _save,
    children: [
      TextFormField(
        key: const Key('tax-cnpj-field'),
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'CNPJ',
          helperText: 'Deixe em branco para apagar. Aceita o CNPJ com letras.',
        ),
        validator: (v) {
          final text = v?.trim() ?? '';
          if (text.isEmpty || Cnpj.isValid(text)) return null;
          return 'CNPJ inválido: confira os dígitos.';
        },
      ),
    ],
  );
}

/// Falta PTAX para converter compras em [currency] a partir de [from].
class _MissingPtaxCard extends ConsumerStatefulWidget {
  const _MissingPtaxCard({required this.currency, required this.from});

  final String currency;
  final LocalDate from;

  @override
  ConsumerState<_MissingPtaxCard> createState() => _MissingPtaxCardState();
}

class _MissingPtaxCardState extends ConsumerState<_MissingPtaxCard> {
  bool _busy = false;

  Future<void> _download() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final today = LocalDate.fromDateTime(ref.read(wallClockProvider).now());
    final result = await ref
        .read(marketDataServiceProvider)
        .downloadPtax(
          widget.currency,
          from: widget.from.addDays(-FxTable.lookbackDays),
          to: today,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          result.updated > 0
              ? 'PTAX baixada: ${result.updated} dias.'
              : 'Não foi possível baixar a PTAX agora.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: MessageCard(
      key: Key('tax-missing-ptax-${widget.currency}'),
      icon: Icons.currency_exchange,
      title: 'Falta a PTAX de ${widget.currency}',
      message:
          'Há operações desde ${Fmt.date(widget.from)} sem a cotação do '
          'Banco Central guardada. Esses ativos ficam na moeda original até '
          'a cotação ser baixada (vão ao Banco Central só a moeda e as '
          'datas).',
      action: FilledButton.tonalIcon(
        key: Key('tax-download-ptax-${widget.currency}'),
        onPressed: _busy ? null : _download,
        icon: const Icon(Icons.download_outlined),
        label: Text(_busy ? 'Baixando...' : 'Baixar PTAX'),
      ),
    ),
  );
}

/// Configurações do IR (D-77): o critério do limite de isenção e os
/// prejuízos de antes do app (parte B).
class TaxSettingsDialog extends ConsumerStatefulWidget {
  const TaxSettingsDialog({super.key});

  @override
  ConsumerState<TaxSettingsDialog> createState() => _TaxSettingsDialogState();
}

class _TaxSettingsDialogState extends ConsumerState<TaxSettingsDialog> {
  late TaxSettings _settings =
      ref.read(taxSettingsProvider).value ?? const TaxSettings();
  bool _saving = false;
  late final Set<String> _countries = {..._settings.creditCountries};

  /// Países mais comuns para quem investe lá fora; os já marcados também
  /// aparecem.
  static const _knownCountries = {
    'US': 'Estados Unidos',
    'IE': 'Irlanda',
    'GB': 'Reino Unido',
    'CA': 'Canadá',
    'DE': 'Alemanha',
    'FR': 'França',
    'NL': 'Países Baixos',
    'LU': 'Luxemburgo',
    'CH': 'Suíça',
    'ES': 'Espanha',
    'PT': 'Portugal',
    'JP': 'Japão',
  };
  late final _losses = {
    for (final b in TaxBucket.values)
      b: TextEditingController(
        text: _settings.priorLoss(b.code) > Decimal.zero
            ? Fmt.number(_settings.priorLoss(b.code))
            : '',
      ),
  };

  @override
  void dispose() {
    for (final c in _losses.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final losses = <String, Decimal>{};
    for (final MapEntry(key: b, value: c) in _losses.entries) {
      final text = c.text.trim();
      if (text.isEmpty) continue;
      final v = Fmt.parseDecimal(text);
      if (v == null || v < Decimal.zero) return;
      if (v > Decimal.zero) losses[b.code] = v;
    }
    setState(() => _saving = true);
    await ref
        .read(taxSettingsPreferencesProvider)
        .save(
          _settings.copyWith(priorLosses: losses, creditCountries: _countries),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return AlertDialog(
      title: const Text('Configurações do IR'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile(
                key: const Key('tax-daytrade-in-limit'),
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Vendas de day trade contam no limite de R\$ 20 mil',
                ),
                subtitle: Text(
                  'A Receita diz que o day trade não tem a isenção, mas não '
                  'deixa claro se as vendas dele contam para o limite mensal '
                  'das ações. Ligado (padrão), o app soma essas vendas e '
                  'nunca mostra como isento um mês que pode não ser. Na '
                  'dúvida, confirme com o contador.',
                  style: muted,
                ),
                value: _settings.dayTradeInLimit,
                onChanged: (v) => setState(
                  () => _settings = _settings.copyWith(dayTradeInLimit: v),
                ),
              ),
              const Divider(),
              Text(
                'Prejuízos a compensar de antes das operações lançadas',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                'Valores do último demonstrativo da declaração (ou do '
                'contador), em reais. Entram antes do primeiro mês com '
                'operações no app.',
                style: muted,
              ),
              for (final b in TaxBucket.values)
                TextField(
                  key: Key('tax-prior-loss-${b.code}'),
                  controller: _losses[b],
                  decoration: InputDecoration(labelText: b.label),
                ),
              const Divider(height: 32),
              Text(
                'Exterior: países com acordo ou reciprocidade',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                'O imposto pago lá fora só é deduzido no ajuste anual se o '
                'país tiver acordo para evitar a dupla tributação com o '
                'Brasil ou reciprocidade (Lei 14.754/2023, art. 4º). Os EUA '
                'vêm marcados (reciprocidade, Ato Declaratório SRF nº '
                '28/2000). Marque outros só depois de conferir na Receita.',
                style: muted,
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final MapEntry(key: code, value: name) in {
                    ..._knownCountries,
                    for (final c in _countries)
                      if (!_knownCountries.containsKey(c)) c: c,
                  }.entries)
                    FilterChip(
                      key: Key('tax-credit-country-$code'),
                      label: Text('$name ($code)'),
                      selected: _countries.contains(code),
                      onSelected: (v) => setState(
                        () =>
                            v ? _countries.add(code) : _countries.remove(code),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('tax-settings-save'),
          onPressed: _saving ? null : _save,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

// -- Rendimentos --------------------------------------------------------------

class _IncomeTab extends ConsumerWidget {
  const _IncomeTab({
    required this.report,
    required this.snap,
    required this.export,
  });

  final IrpfAnnualReport report;
  final PortfolioSnapshot snap;
  final IrpfExport export;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = report.rules;
    if (report.income.isEmpty) {
      return const Align(
        alignment: Alignment.topLeft,
        child: MessageCard(
          key: Key('tax-income-empty'),
          icon: Icons.info_outline,
          title: 'Nenhum provento lançado no ano',
          message:
              'Dividendos, JCP e rendimentos de FII lançados em Operações '
              'aparecem aqui, por fonte pagadora.',
        ),
      );
    }
    List<IncomeLine> of(IncomeTreatment t) =>
        report.income.where((l) => l.treatment == t).toList();
    return ListView(
      key: const Key('tax-income'),
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        _IncomeSection(
          key: const Key('tax-income-dividends'),
          title:
              'Rendimentos Isentos e Não Tributáveis — '
              '${rules.dividends.label}',
          lines: of(IncomeTreatment.dividends),
          snap: snap,
          export: export,
        ),
        _IncomeSection(
          key: const Key('tax-income-fii'),
          title:
              'Rendimentos Isentos e Não Tributáveis — '
              '${rules.otherExempt.label} (rendimentos de FII)',
          lines: of(IncomeTreatment.fiiIncome),
          snap: snap,
          export: export,
        ),
        _IncomeSection(
          key: const Key('tax-income-jcp'),
          title:
              'Rendimentos Sujeitos à Tributação Exclusiva — '
              '${rules.jcp.label}',
          note:
              'IRRF de JCP em ${report.year}: '
              '${Fmt.percent(rules.jcpWithholdingRate, signed: false)}.',
          lines: of(IncomeTreatment.jcp),
          snap: snap,
          export: export,
        ),
        _IncomeSection(
          key: const Key('tax-income-foreign'),
          title: 'Exterior (Lei 14.754/2023)',
          note:
              'Dividendos e outros rendimentos de aplicações no exterior, em '
              'reais pela PTAX de venda do dia do recebimento; o imposto pago '
              'lá fora, pela PTAX de compra. Vão no quadro "Aplicação '
              'Financeira" do bem e são tributados a 15% no ajuste anual '
              '(aba Exterior).',
          lines: of(IncomeTreatment.foreign),
          snap: snap,
          export: export,
        ),
        _IncomeSection(
          key: const Key('tax-income-other'),
          title: 'Sem classificação automática',
          note:
              'BDRs, ETFs, juros e outras moedas têm regras '
              'próprias: confira no informe de rendimentos.',
          lines: of(IncomeTreatment.unclassified),
          snap: snap,
          export: export,
        ),
      ],
    );
  }
}

class _IncomeSection extends ConsumerWidget {
  const _IncomeSection({
    required this.title,
    required this.lines,
    required this.snap,
    required this.export,
    this.note,
    super.key,
  });

  final String title;
  final String? note;
  final List<IncomeLine> lines;
  final PortfolioSnapshot snap;
  final IrpfExport export;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (lines.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final byCurrency = <String, (Decimal, Decimal, Decimal)>{};
    for (final l in lines) {
      final (g, w, n) =
          byCurrency[l.currency] ?? (Decimal.zero, Decimal.zero, Decimal.zero);
      byCurrency[l.currency] = (g + l.gross, w + l.withheld, n + l.net);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          if (note != null)
            Text(
              note!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 4),
          TableCard(
            child: DataTable(
              columns: const [
                DataColumn(label: Text('Fonte pagadora')),
                DataColumn(label: Text('CNPJ')),
                DataColumn(label: Text('Bruto'), numeric: true),
                DataColumn(label: Text('Imposto retido'), numeric: true),
                DataColumn(label: Text('Líquido'), numeric: true),
                DataColumn(label: Text('')),
              ],
              rows: [
                for (final l in lines)
                  DataRow(
                    cells: [
                      DataCell(Text(export.symbolOf(l.assetId))),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l.cnpj == null
                                  ? 'Não informado'
                                  : Cnpj.format(l.cnpj!),
                            ),
                            if (snap.assets[l.assetId] case final Asset a)
                              IconButton(
                                tooltip: 'Editar CNPJ',
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                onPressed: () => _editCnpj(
                                  context,
                                  ref,
                                  title:
                                      'CNPJ da fonte pagadora de ${a.symbol}',
                                  current: l.cnpj,
                                  save: (v) => ref
                                      .read(taxIdsPreferencesProvider)
                                      .setForAsset(a, v),
                                ),
                              ),
                          ],
                        ),
                      ),
                      DataCell(Text(Fmt.money(l.gross, l.currency))),
                      DataCell(Text(Fmt.money(l.withheld, l.currency))),
                      DataCell(Text(Fmt.money(l.net, l.currency))),
                      DataCell(
                        _CopyButton(
                          key: Key('tax-copy-income-${l.assetId}'),
                          text: export.incomeText(l),
                        ),
                      ),
                    ],
                  ),
                for (final MapEntry(key: c, value: (g, w, n))
                    in byCurrency.entries)
                  DataRow(
                    cells: [
                      DataCell(
                        Text(
                          'Total ($c)',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const DataCell(Text('')),
                      DataCell(Text(Fmt.money(g, c))),
                      DataCell(Text(Fmt.money(w, c))),
                      DataCell(Text(Fmt.money(n, c))),
                      const DataCell(Text('')),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// -- Renda variável -----------------------------------------------------------

/// IRRF ("dedo-duro") do ano para a declaração: o de cada mês e o saldo
/// não compensado até dezembro (D-82).
class _IrrfCard extends StatelessWidget {
  const _IrrfCard({required this.ledger, required this.year});

  final TaxLedgerMonthly ledger;
  final int year;

  @override
  Widget build(BuildContext context) {
    final summary = IrrfYear.of(ledger, year);
    if (summary.total == Decimal.zero) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        key: const Key('tax-irrf-annual'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'IRRF ("dedo-duro") não compensado até dezembro',
                          style: muted,
                        ),
                        Text(
                          Fmt.money(summary.leftover, 'BRL'),
                          key: const Key('tax-irrf-annual-leftover'),
                          style: theme.textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                  _CopyButton(
                    key: const Key('tax-copy-irrf'),
                    text: IrpfExport.irrfText(summary),
                  ),
                ],
              ),
              Text(
                'IRRF de $year: ${Fmt.money(summary.total, 'BRL')}; '
                'descontado dos DARFs no ano: '
                '${Fmt.money(summary.used, 'BRL')}. Na ficha Renda Variável, '
                'informe o IRRF de cada mês (tabela abaixo) no campo do '
                'imposto retido na fonte (Lei 11.033/2004) de operações '
                'comuns, day trade ou FII. O programa da Receita leva o '
                'saldo não compensado para o imposto pago, que reduz o '
                'imposto a pagar ou aumenta a restituição. Ele não passa '
                'para o ano seguinte. Confira com o informe da corretora.',
                style: muted,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 16,
                children: [
                  for (final (month, v, estimate) in summary.months)
                    Text(
                      '${IrpfExport.monthLabel(month, year)}: '
                      '${Fmt.money(v, 'BRL')}${estimate ? ' *' : ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
              if (summary.months.any((m) => m.$3))
                Text(
                  '* Calculado pelas regras (sem retenção lançada no mês).',
                  style: muted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VariableTab extends ConsumerWidget {
  const _VariableTab({required this.report, required this.export});

  final IrpfAnnualReport report;
  final IrpfExport export;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(taxMonthlyProvider(report.year)).value;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final rules = report.rules;
    final limit = Fmt.money(rules.stockExemptionLimit, 'BRL');
    return ListView(
      key: const Key('tax-variable'),
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lucro isento de ações (linha '
                        '${rules.stockGainsExempt.code} dos Rendimentos '
                        'Isentos)',
                        style: muted,
                      ),
                      Text(
                        Fmt.money(report.exemptStockGains, 'BRL'),
                        key: const Key('tax-exempt-total'),
                        style: theme.textTheme.headlineSmall,
                      ),
                      Text(
                        'Soma do lucro das operações comuns com ações nos '
                        'meses em que as vendas de ações ficaram até $limit. '
                        '${report.dayTradeInLimit ? 'Para o limite, contam todas as vendas de ações do mês, inclusive as de day trade (critério conservador).' : 'Para o limite, contam só as vendas de operações comuns (as de day trade ficam de fora).'} '
                        'Day trade, FII, ETF e BDR não têm essa isenção. '
                        'Mude o critério em Configurações do IR.',
                        style: muted,
                      ),
                    ],
                  ),
                ),
                _CopyButton(
                  key: const Key('tax-copy-exempt'),
                  text: export.exemptStocksText(),
                ),
              ],
            ),
          ),
        ),
        if (ledger != null) _IrrfCard(ledger: ledger, year: report.year),
        const SizedBox(height: 12),
        Text('Ações por mês', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        if (report.stockMonths.isEmpty)
          Text('Nenhuma venda de ações em reais no ano.', style: muted)
        else
          TableCard(
            child: DataTable(
              key: const Key('tax-stock-months'),
              columns: const [
                DataColumn(label: Text('Mês')),
                DataColumn(label: Text('Vendas de ações'), numeric: true),
                DataColumn(label: Text('Resultado (comum)'), numeric: true),
                DataColumn(label: Text('Isento')),
                DataColumn(label: Text('Lucro isento'), numeric: true),
                DataColumn(label: Text('')),
              ],
              rows: [
                for (final m in report.stockMonths)
                  DataRow(
                    cells: [
                      DataCell(
                        Text(IrpfExport.monthLabel(m.month, report.year)),
                      ),
                      DataCell(Text(Fmt.money(m.sales, 'BRL'))),
                      DataCell(
                        PnlText(
                          value: m.result,
                          text: Fmt.signedMoney(m.result, 'BRL'),
                          singleLine: true,
                        ),
                      ),
                      DataCell(Text(m.exempt ? 'Sim' : 'Não')),
                      DataCell(Text(Fmt.money(m.exemptGain, 'BRL'))),
                      DataCell(
                        _CopyButton(
                          text:
                              '${IrpfExport.monthLabel(m.month, report.year)}: '
                              'vendas ${TaxText.money(m.sales, 'BRL')}, '
                              'resultado ${TaxText.money(m.result, 'BRL')}, '
                              '${m.exempt ? 'isento' : 'tributável'}',
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Text('Renda variável por mês', style: theme.textTheme.titleMedium),
        Text(
          'Vendas pelo valor bruto e resultado pelo custo médio por CPF. '
          'Cada categoria tem a sua regra; a apuração mensal, a compensação '
          'de prejuízos e o DARF estão na aba "Apuração mensal e DARF".',
          style: muted,
        ),
        const SizedBox(height: 4),
        if (report.months.isEmpty)
          Text('Nenhuma venda de renda variável no ano.', style: muted)
        else
          TableCard(
            child: DataTable(
              key: const Key('tax-months'),
              columns: const [
                DataColumn(label: Text('Mês')),
                DataColumn(label: Text('Categoria')),
                DataColumn(label: Text('Vendas'), numeric: true),
                DataColumn(label: Text('Resultado'), numeric: true),
                DataColumn(label: Text('')),
              ],
              rows: [
                for (final r in report.months)
                  DataRow(
                    cells: [
                      DataCell(
                        Text(IrpfExport.monthLabel(r.month, report.year)),
                      ),
                      DataCell(Text(r.category.label)),
                      DataCell(Text(Fmt.money(r.sales, r.currency))),
                      DataCell(
                        PnlText(
                          value: r.result,
                          text: Fmt.signedMoney(r.result, r.currency),
                          singleLine: true,
                        ),
                      ),
                      DataCell(
                        _CopyButton(
                          text:
                              '${IrpfExport.monthLabel(r.month, report.year)} '
                              '${r.category.label}: vendas '
                              '${TaxText.money(r.sales, r.currency)}, '
                              'resultado ${TaxText.money(r.result, r.currency)}',
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Fontes das regras deste ano'),
          children: [
            for (final s in rules.sources)
              ListTile(dense: true, title: Text(s, style: muted)),
          ],
        ),
      ],
    );
  }
}
