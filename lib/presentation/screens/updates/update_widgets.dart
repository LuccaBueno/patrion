import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';

import '../../../application/updates/update_checker.dart';
import '../../../application/updates/update_installer.dart';
import '../../../core/config/app_info.dart';
import '../../../core/time/instant_format.dart';
import '../../format/sync_labels.dart';
import '../../providers.dart';
import '../../router/app_router.dart';
import '../../services/update_task.dart';
import '../../widgets/markdown_text.dart';

final _log = Logger('updates');

/// Consulta automática de atualizações, um pouco depois de abrir (SPEC §19).
/// Sem internet, falha em silêncio; nunca atrapalha o uso.
class UpdateAutoCheck extends ConsumerStatefulWidget {
  const UpdateAutoCheck({
    required this.child,
    this.delay = const Duration(seconds: 10),
    super.key,
  });

  final Widget child;
  final Duration delay;

  @override
  ConsumerState<UpdateAutoCheck> createState() => _UpdateAutoCheckState();
}

class _UpdateAutoCheckState extends ConsumerState<UpdateAutoCheck> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.delay, () => unawaited(_check()));
  }

  Future<void> _check() async {
    if (!mounted) return;
    try {
      await ref.read(updateCheckerProvider).checkIfDue();
    } on Object catch (error) {
      _log.fine('Verificação automática falhou', error);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Aviso no Início: o resultado da última atualização ("Atualizado para a
/// versão X", com as novidades) e a versão nova não ignorada, com
/// "Atualizar agora".
class UpdateReminder extends ConsumerWidget {
  const UpdateReminder({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outcome = ref.watch(updateOutcomeProvider).value;
    final release = ref.watch(updateSnapshotProvider).value?.available;
    final task = ref.watch(updateTaskProvider);
    final theme = Theme.of(context);
    if (outcome == null && release == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (outcome != null) _OutcomeCard(outcome),
        if (release != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              key: const Key('update-reminder'),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(
                      Icons.system_update_alt,
                      color: theme.colorScheme.primary,
                      semanticLabel: 'Atualização disponível',
                    ),
                    title: Text(
                      'Nova versão disponível: ${release.version}'
                      '${release.prerelease ? ' (versão de teste)' : ''}.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    trailing: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (ref.watch(selfUpdateAvailableProvider))
                          _UpdateNowButton(release),
                        TextButton(
                          onPressed: () =>
                              GoRouter.of(context).go(Routes.about),
                          child: const Text('Ver detalhes'),
                        ),
                      ],
                    ),
                  ),
                  if (task.phase != UpdatePhase.idle)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _UpdateProgress(release),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Resultado da atualização: versão nova com as novidades, ou o que fazer.
class _OutcomeCard extends ConsumerWidget {
  const _OutcomeCard(this.outcome);

  final UpdateOutcome outcome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final notes = Markdown.releaseHighlights(outcome.notes);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        key: const Key('update-outcome'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    outcome.updated ? Icons.check_circle : Icons.error_outline,
                    color: outcome.updated
                        ? theme.colorScheme.primary
                        : theme.colorScheme.error,
                    semanticLabel: outcome.updated
                        ? 'Atualizado'
                        : 'Atualização não concluída',
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      outcome.updated
                          ? 'Atualizado para a versão ${outcome.to}'
                          : 'A atualização para a versão ${outcome.to} não '
                                'foi concluída',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar',
                    icon: const Icon(Icons.close),
                    onPressed: () =>
                        ref.read(updateOutcomeProvider.notifier).dismiss(),
                  ),
                ],
              ),
              if (!outcome.updated) ...[
                SelectableText(
                  'Sua versão (${outcome.from}) continua funcionando, com os '
                  'dados como estavam. O backup feito antes de atualizar '
                  'está em Backup. Detalhes: ${outcome.log ?? 'sem log'}.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () =>
                      _openLink(context, ref, Uri.parse(AppInfo.releasesPage)),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Abrir página de download'),
                ),
              ] else if (notes.isNotEmpty) ...[
                Text('Novidades', style: theme.textTheme.labelLarge),
                const SizedBox(height: 4),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: SingleChildScrollView(
                    child: MarkdownText(notes, key: const Key('update-notes')),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _openLink(BuildContext context, WidgetRef ref, Uri uri) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await ref.read(linkOpenerProvider)(uri);
  if (!ok) {
    messenger.showSnackBar(
      SnackBar(content: Text('Não foi possível abrir o navegador: $uri')),
    );
  }
}

/// "Atualizar agora": desabilitado enquanto a atualização anda.
class _UpdateNowButton extends ConsumerWidget {
  const _UpdateNowButton(this.release);

  final ReleaseInfo release;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(updateTaskProvider).busy;
    return FilledButton.icon(
      key: const Key('update-now'),
      onPressed: busy
          ? null
          : () => ref.read(updateTaskProvider.notifier).updateNow(release),
      icon: const Icon(Icons.system_update_alt),
      label: const Text('Atualizar agora'),
    );
  }
}

/// Progresso do download, com "Cancelar", e a falha com a alternativa de
/// abrir a página de download.
class _UpdateProgress extends ConsumerWidget {
  const _UpdateProgress(this.release);

  final ReleaseInfo release;

  static String _megabytes(int bytes) =>
      (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(updateTaskProvider);
    final theme = Theme.of(context);
    switch (task.phase) {
      case UpdatePhase.idle:
        return const SizedBox.shrink();
      case UpdatePhase.failed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              task.message ?? 'Não foi possível atualizar.',
              key: const Key('update-error'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Sua versão continua funcionando. Você pode tentar de novo ou '
              'baixar o instalador pela página da versão.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('update-open-page'),
              onPressed: () => _openLink(context, ref, release.page),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Abrir página de download'),
            ),
          ],
        );
      case UpdatePhase.backingUp ||
          UpdatePhase.startingInstaller ||
          UpdatePhase.closing:
        final (step, text) = switch (task.phase) {
          UpdatePhase.backingUp => (1, 'Fazendo o backup dos dados'),
          UpdatePhase.startingInstaller => (2, 'Abrindo o instalador'),
          _ => (
            3,
            'Fechando o Patrion para instalar. A janela do instalador '
                'aparece e o Patrion reabre sozinho na versão '
                '${release.version} em alguns segundos; não é preciso fazer '
                'nada',
          ),
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LinearProgressIndicator(key: Key('update-installing')),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Etapa $step de 3: $text.',
                    key: const Key('update-step'),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                _CancelButton(enabled: task.canCancel),
              ],
            ),
          ],
        );
      case UpdatePhase.downloading:
        final total = task.total;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(
              key: const Key('update-progress'),
              value: task.fraction,
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    total == null
                        ? 'Baixando: ${_megabytes(task.received)} MB'
                        : 'Baixando: ${_megabytes(task.received)} de '
                              '${_megabytes(total)} MB '
                              '(${(task.fraction! * 100).floor()}%)',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                _CancelButton(enabled: task.canCancel),
              ],
            ),
          ],
        );
    }
  }
}

/// "Cancelar" em todas as etapas. Só fica desabilitado nos segundos em que
/// o app já está fechando o banco (não há mais como voltar atrás).
class _CancelButton extends ConsumerWidget {
  const _CancelButton({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Tooltip(
    message: enabled
        ? 'Desistir: nada é instalado e o Patrion continua nesta versão'
        : 'O Patrion já está fechando para instalar',
    child: TextButton(
      key: const Key('update-cancel'),
      onPressed: enabled
          ? () => ref.read(updateTaskProvider.notifier).cancel()
          : null,
      child: const Text('Cancelar'),
    ),
  );
}

/// Seção "Atualizações" das Configurações.
class UpdateSettingsSection extends ConsumerStatefulWidget {
  const UpdateSettingsSection({super.key});

  @override
  ConsumerState<UpdateSettingsSection> createState() =>
      _UpdateSettingsSectionState();
}

class _UpdateSettingsSectionState extends ConsumerState<UpdateSettingsSection> {
  bool _checking = false;
  String? _error;

  Future<void> _checkNow() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      await ref.read(updateCheckerProvider).checkNow();
    } on UpdateCheckFailure catch (e) {
      _error = e.message;
    } on Object catch (e) {
      _log.warning('Falha ao verificar atualizações', e);
      _error = 'Não foi possível verificar agora. Detalhes no log.';
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final snapshot = ref.watch(updateSnapshotProvider).value;
    final checker = ref.read(updateCheckerProvider);
    final newer = snapshot?.newer;
    final skipped = newer != null && snapshot?.skipped == newer.version;

    final String status;
    if (snapshot?.checkedAt == null) {
      status = 'Ainda não verificado neste computador.';
    } else {
      final when = SyncLabels.instant(formatInstant(snapshot!.checkedAt!));
      status = newer == null
          ? 'Você está na versão mais recente (verificado em $when).'
          : 'Verificado em $when.';
    }

    final selfUpdate = ref.watch(selfUpdateAvailableProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Versão instalada: ${snapshot?.current ?? AppInfo.version}'
          '${snapshot?.latest == null ? '' : ' · Mais recente publicada: '
                    '${snapshot!.latest!.version}'}',
          key: const Key('updates-versions'),
          style: theme.textTheme.bodyMedium,
        ),
        if (!selfUpdate)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Esta cópia não veio do instalador (versão portátil ou de '
              'desenvolvimento), então não se atualiza sozinha: baixe a versão '
              'nova na página de download.',
              key: const Key('updates-portable'),
              style: muted,
            ),
          ),
        SwitchListTile(
          key: const Key('updates-automatic'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Verificar ao abrir o app'),
          subtitle: const Text(
            'No máximo uma vez por dia, nas Releases do GitHub. A consulta '
            'leva só o nome e a versão do app; sem internet, nada acontece.',
          ),
          value: snapshot?.automatic ?? true,
          onChanged: (v) => checker.setAutomatic(v),
        ),
        SwitchListTile(
          key: const Key('updates-prerelease'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Incluir versões de teste (beta e rc)'),
          value: snapshot?.includePrerelease ?? false,
          onChanged: (v) => checker.setIncludePrerelease(v),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('updates-check-now'),
              onPressed: _checking ? null : _checkNow,
              icon: _checking
                  ? const SizedBox.square(
                      dimension: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              label: const Text('Verificar agora'),
            ),
            Text(status, style: muted),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
        if (newer != null) ...[
          const SizedBox(height: 16),
          _ReleaseCard(
            release: newer,
            skipped: skipped,
            selfUpdate: selfUpdate,
            onSkip: () => checker.skip(skipped ? null : newer.version),
          ),
        ],
      ],
    );
  }
}

class _ReleaseCard extends ConsumerWidget {
  const _ReleaseCard({
    required this.release,
    required this.skipped,
    required this.selfUpdate,
    required this.onSkip,
  });

  final ReleaseInfo release;
  final bool skipped;
  final bool selfUpdate;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final task = ref.watch(updateTaskProvider);
    final published = release.publishedAt == null
        ? ''
        : ', publicada em '
              '${SyncLabels.instant(formatInstant(release.publishedAt!))}';
    final notes = Markdown.releaseHighlights(release.notes);
    return Container(
      key: const Key('update-release'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Versão ${release.version} disponível$published'
            '${release.prerelease ? ' (versão de teste)' : ''}',
            style: theme.textTheme.titleSmall,
          ),
          if (skipped)
            Text(
              'Você pediu para ignorar esta versão: o Início não avisa.',
              style: theme.textTheme.bodySmall,
            ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: SingleChildScrollView(
              child: notes.isEmpty
                  ? Text(
                      'Sem notas publicadas.',
                      style: theme.textTheme.bodySmall,
                    )
                  : MarkdownText(notes, key: const Key('release-notes')),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            selfUpdate
                ? 'O app baixa o instalador da página de Releases do '
                      'Patrion, confere o SHA-256, faz um backup dos dados, '
                      'fecha e reabre atualizado. Os dados ficam onde estão.'
                : 'Para atualizar, baixe a versão nova na página de '
                      'download. Os dados ficam onde estão.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          if (selfUpdate && task.phase != UpdatePhase.idle) ...[
            _UpdateProgress(release),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (selfUpdate)
                _UpdateNowButton(release)
              else
                FilledButton.icon(
                  key: const Key('update-open-page'),
                  onPressed: () => _openLink(context, ref, release.page),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Abrir página de download'),
                ),
              TextButton(
                onPressed: onSkip,
                child: Text(
                  skipped ? 'Voltar a avisar' : 'Ignorar esta versão',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
