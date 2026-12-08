import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../application/updates/update_checker.dart';
import '../../application/updates/update_installer.dart';
import '../providers.dart';

final _log = Logger('updates');

enum UpdatePhase { idle, downloading, installing, failed }

/// Andamento de "Atualizar agora", para a interface.
class UpdateTaskState {
  const UpdateTaskState({
    this.phase = UpdatePhase.idle,
    this.received = 0,
    this.total,
    this.message,
  });

  final UpdatePhase phase;
  final int received;
  final int? total;

  /// Motivo da falha.
  final String? message;

  bool get busy =>
      phase == UpdatePhase.downloading || phase == UpdatePhase.installing;

  /// Fração baixada; nula sem o tamanho.
  double? get fraction {
    final t = total;
    return t == null || t <= 0 ? null : (received / t).clamp(0, 1);
  }
}

/// Baixa, confere e instala uma versão nova (M-14; D-80). Uma falha nunca
/// derruba o app: a versão atual continua aberta, com a mensagem e o link
/// da página de download.
class UpdateTask extends Notifier<UpdateTaskState> {
  UpdateCancel? _cancel;

  @override
  UpdateTaskState build() => const UpdateTaskState();

  Future<void> updateNow(ReleaseInfo release) async {
    if (state.busy) return;
    final installer = ref.read(updateInstallerProvider);
    final cancel = _cancel = UpdateCancel();
    state = const UpdateTaskState(phase: UpdatePhase.downloading);
    try {
      final update = await installer.prepare(
        release,
        cancel: cancel,
        onProgress: (received, total) {
          if (cancel.cancelled) return;
          state = UpdateTaskState(
            phase: UpdatePhase.downloading,
            received: received,
            total: total,
          );
        },
      );
      if (cancel.cancelled) {
        state = const UpdateTaskState();
        return;
      }
      _cancel = null;
      state = const UpdateTaskState(phase: UpdatePhase.installing);
      await installer.install(update);
      _log.info('Instalador da versão ${release.version} iniciado; fechando');
      await ref.read(appQuitProvider)();
    } on UpdateFailure catch (e) {
      _log.info('Atualização não concluída: ${e.kind.name}');
      state = e.kind == UpdateFailureKind.cancelled
          ? const UpdateTaskState()
          : UpdateTaskState(phase: UpdatePhase.failed, message: e.message);
    } on Object catch (e, stack) {
      _log.warning('Falha ao atualizar', e, stack);
      state = const UpdateTaskState(
        phase: UpdatePhase.failed,
        message:
            'Não foi possível atualizar. Sua versão continua funcionando; '
            'detalhes no log.',
      );
    } finally {
      _cancel = null;
    }
  }

  /// Cancela o download (antes de instalar). O arquivo parcial é apagado e
  /// a tela volta ao estado inicial quando o download para.
  void cancel() {
    if (state.phase != UpdatePhase.downloading) return;
    _cancel?.cancel();
  }
}

/// Lê uma vez o resultado da atualização anterior.
class UpdateOutcomeNotifier extends AsyncNotifier<UpdateOutcome?> {
  @override
  Future<UpdateOutcome?> build() =>
      ref.read(updateInstallerProvider).takeOutcome();

  void dismiss() => state = const AsyncData(null);
}
