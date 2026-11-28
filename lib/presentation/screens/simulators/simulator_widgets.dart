import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../application/simulators/reference_rates.dart';
import '../../../application/simulators/simulator_presets.dart';
import '../../../core/money/decimal_math.dart';
import '../../../domain/market/provider_catalog.dart';
import '../../format/formatters.dart';
import '../../providers.dart';
import '../../router/app_router.dart';
import '../../widgets/common.dart';
import '../hypothetical/hypo_widgets.dart';

/// Peças comuns dos simuladores (SPEC §14; F10).

/// Página de um simulador: faixa de simulação, premissas guardadas, campos e
/// resultado.
class SimulatorPage extends StatelessWidget {
  const SimulatorPage({
    required this.kind,
    required this.values,
    required this.onLoad,
    required this.inputs,
    required this.results,
    super.key,
  });

  final SimulatorKind kind;

  /// Valores atuais dos campos, para guardar.
  final Map<String, Object?> Function() values;
  final void Function(Map<String, Object?>) onLoad;
  final Widget inputs;
  final Widget results;

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      title: kind.label,
      subtitle: 'Simulador hipotético: premissas suas, sem alterar dados reais',
      actions: [
        TextButton.icon(
          key: const Key('sim-back'),
          onPressed: () => context.go(Routes.simulators),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Simuladores'),
        ),
        PresetsButton(kind: kind, values: values, onLoad: onLoad),
      ],
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const HypoBanner(text: HypoBanner.projectionText),
          const SizedBox(height: 12),
          inputs,
          results,
        ],
      ),
    );
  }
}

/// Menu das premissas guardadas: abrir, guardar com um nome e excluir.
class PresetsButton extends ConsumerWidget {
  const PresetsButton({
    required this.kind,
    required this.values,
    required this.onLoad,
    super.key,
  });

  final SimulatorKind kind;
  final Map<String, Object?> Function() values;
  final void Function(Map<String, Object?>) onLoad;

  Future<void> _save(BuildContext context, WidgetRef ref) async {
    final name = await askName(
      context,
      title: 'Guardar premissas',
      label: 'Nome',
      hint: 'ex.: Aposentadoria aos 60',
    );
    if (name == null || !context.mounted) return;
    try {
      await ref
          .read(simulatorPresetServiceProvider)
          .save(SimulatorPreset(name: name, kind: kind, values: values()));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Premissas "$name" guardadas.')));
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presets = ref.watch(simulatorPresetsProvider(kind)).value ?? const [];
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          key: const Key('preset-save'),
          leadingIcon: const Icon(Icons.save_outlined),
          onPressed: () => _save(context, ref),
          child: const Text('Guardar premissas…'),
        ),
        if (presets.isNotEmpty) const Divider(),
        for (final p in presets)
          SubmenuButton(
            menuChildren: [
              MenuItemButton(
                key: Key('preset-open-${p.name}'),
                onPressed: () => onLoad(p.values),
                child: const Text('Abrir'),
              ),
              MenuItemButton(
                onPressed: () async {
                  final ok = await confirm(
                    context,
                    title: 'Excluir "${p.name}"?',
                    message: 'As premissas guardadas saem do app.',
                  );
                  if (ok) {
                    await ref
                        .read(simulatorPresetServiceProvider)
                        .delete(p.id!);
                  }
                },
                child: const Text('Excluir'),
              ),
            ],
            child: Text(p.name),
          ),
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        key: const Key('sim-presets'),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.bookmarks_outlined),
        label: Text(
          presets.isEmpty
              ? 'Premissas guardadas'
              : 'Premissas guardadas (${presets.length})',
        ),
      ),
    );
  }
}

/// Pede um texto curto (nome) numa caixa de diálogo.
Future<String?> askName(
  BuildContext context, {
  required String title,
  required String label,
  String? hint,
  String initial = '',
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (_) =>
        _NameDialog(title: title, label: label, hint: hint, initial: initial),
  );
  final name = result?.trim();
  return name == null || name.isEmpty ? null : name;
}

/// O diálogo é dono do controlador: ele só é descartado depois da animação
/// de saída.
class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.label,
    required this.hint,
    required this.initial,
  });

  final String title;
  final String label;
  final String? hint;
  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SizedBox(
      width: 360,
      child: TextField(
        key: const Key('ask-name'),
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const Key('ask-name-ok'),
        onPressed: () => Navigator.pop(context, _controller.text),
        child: const Text('OK'),
      ),
    ],
  );
}

/// Um indicador guardado como referência para uma premissa, com a fonte e
/// a data (regra 2), e o botão para usá-lo. Sem dado, diz que está
/// indisponível.
class ReferenceHint extends ConsumerWidget {
  const ReferenceHint({
    required this.label,
    required this.pick,
    required this.onUse,
    super.key,
  });

  /// "CDI" ou "IPCA".
  final String label;
  final ReferenceRate? Function(ReferenceRates) pick;
  final void Function(Decimal annualPct) onUse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final rates = ref.watch(referenceRatesProvider).value;
    final rate = rates == null ? null : pick(rates);
    if (rate == null) {
      return Text('$label guardado: indisponível', style: style);
    }
    final source =
        ProviderCatalog.byCode(rate.source)?.shortName ?? rate.source;
    final when = rate.monthly
        ? 'até ${Fmt.monthYear(rate.refDate)}'
        : Fmt.date(rate.refDate);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Tooltip(
            message:
                '${rate.description}, $when, fonte $source (coletado em '
                '${rate.collectedAt.substring(0, 10)}). É um dado guardado, '
                'não uma previsão.',
            child: Text(
              '$label: ${pct(rate.annualPct)} a.a. ($when)',
              style: style,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        TextButton(
          key: Key('use-${label.toLowerCase()}'),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: const Size(0, 28),
          ),
          onPressed: () => onUse(DecimalMath.roundHalfUp(rate.annualPct)),
          child: const Text('Usar'),
        ),
      ],
    );
  }
}

/// Um percentual já em % (10 = "10,00%").
String pct(Decimal v, {bool signed = false}) =>
    Fmt.percent(DecimalMath.divide(v, Decimal.fromInt(100)), signed: signed);

/// Texto de um número para um campo (vírgula decimal, sem milhar).
String fieldText(Decimal v) => v.toString().replaceAll('.', ',');

/// Lê um campo numérico; nulo se vazio ou inválido.
Decimal? readDecimal(TextEditingController c) {
  try {
    return Fmt.parseDecimal(c.text);
  } on FormatException {
    return null;
  }
}

/// Lê um inteiro; nulo se vazio, inválido ou com casas.
int? readInt(TextEditingController c) {
  final v = readDecimal(c);
  if (v == null || !v.isInteger) return null;
  return v.toBigInt().toInt();
}

/// Prazo em anos ou meses.
enum PeriodUnit { years, months }

/// Campo de prazo com a unidade.
class PeriodField extends StatelessWidget {
  const PeriodField({
    required this.controller,
    required this.unit,
    required this.onUnit,
    this.fieldKey,
    super.key,
  });

  final TextEditingController controller;
  final PeriodUnit unit;
  final ValueChanged<PeriodUnit> onUnit;
  final Key? fieldKey;

  /// Meses do prazo; nulo se inválido.
  static int? monthsOf(TextEditingController c, PeriodUnit unit) {
    final n = readInt(c);
    if (n == null || n <= 0) return null;
    return unit == PeriodUnit.years ? n * 12 : n;
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: DecimalField(
            controller: controller,
            label: 'Prazo',
            required: true,
            maxDecimals: 0,
            fieldKey: fieldKey,
          ),
        ),
        const SizedBox(width: 8),
        SegmentedButton<PeriodUnit>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: PeriodUnit.years, label: Text('anos')),
            ButtonSegment(value: PeriodUnit.months, label: Text('meses')),
          ],
          selected: {unit},
          onSelectionChanged: (s) => onUnit(s.first),
        ),
      ],
    );
  }
}

/// Grade de campos de largura fixa.
Widget fieldGrid(List<Widget> children, {double width = 260}) => Wrap(
  spacing: 16,
  runSpacing: 12,
  children: [for (final c in children) SizedBox(width: width, child: c)],
);

/// Campo com a dica de referência embaixo.
Widget withHint(Widget field, Widget hint) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [field, const SizedBox(height: 2), hint],
);

/// Mensagem no lugar do resultado quando os campos não fecham.
class ResultMessage extends StatelessWidget {
  const ResultMessage(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: MessageCard(
      key: const Key('sim-invalid'),
      icon: Icons.edit_note,
      title: 'Complete as premissas',
      message: message,
    ),
  );
}

/// Título do resultado com o selo "HIPOTÉTICO".
class ResultTitle extends StatelessWidget {
  const ResultTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 12),
    child: Row(
      children: [
        const HypoTag(),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    ),
  );
}

/// "3 anos", "1 ano e 6 meses", "8 meses".
String monthsText(int months) {
  final y = months ~/ 12;
  final m = months % 12;
  final years = y == 0 ? '' : (y == 1 ? '1 ano' : '$y anos');
  final rest = m == 0 ? '' : (m == 1 ? '1 mês' : '$m meses');
  if (years.isEmpty) return rest.isEmpty ? '0 meses' : rest;
  if (rest.isEmpty) return years;
  return '$years e $rest';
}
