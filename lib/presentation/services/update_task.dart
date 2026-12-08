import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;

import '../../application/updates/update_checker.dart';
import '../../application/updates/update_installer.dart';
import '../providers.dart';

final _log = Logger('updates');

/// Etapas de "Atualizar agora" (D-80, D-83).
enum UpdatePhase {
  idle,
  downloading,

  /// Backup dos dados antes de instalar.
  backingUp,

  /// O Windows abre o instalador.
  startingInstaller,

  /// O instalador espera; o app fecha o banco e encerra.
  closing,
  failed,
}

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

  bool get busy => phase != UpdatePhase.idle && phase != UpdatePhase.failed;

  /// Até o app começar a fechar, dá para desistir. Fechando, o banco já
  /// está sendo fechado; a etapa dura no máximo alguns segundos.
  bool get canCancel => busy && phase != UpdatePhase.closing;

  /// Fração baixada; nula sem o tamanho.
  double? get fraction {
    final t = total;
    return t == null || t <= 0 ? null : (received / t).clamp(0, 1);
  }
}

/// Baixa, confere e instala uma versão nova (M-14; D-80). Uma falha nunca
/// derruba o app: a versão atual continua aberta, com a mensagem e o link
/// da página de download. Toda etapa tem tempo-limite (D-83).
class UpdateTask extends Notifier<UpdateTaskState> {
  UpdateCancel? _cancel;

  /// Tempo máximo entre iniciar o fechamento e o processo acabar. O
  /// fechamento do banco tem 5 s (`AppDatabase.closeForExit`); passado
  /// isto, a tela diz o que fazer em vez de ficar parada.
  static const closeTimeout = Duration(seconds: 15);

  @override
  UpdateTaskState build() => const UpdateTaskState();

  Future<void> updateNow(ReleaseInfo release) async {
    if (state.busy) return;
    final installer = ref.read(updateInstallerProvider);
    final cancel = _cancel = UpdateCancel();
    state = const UpdateTaskState(phase: UpdatePhase.downloading);
    StartedInstaller? started;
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
      started = await installer.install(
        update,
        cancel: cancel,
        onStep: (step) {
          _log.info('Atualização para ${release.version}: ${step.name}');
          state = UpdateTaskState(
            phase: switch (step) {
              UpdateStep.backup => UpdatePhase.backingUp,
              UpdateStep.starting => UpdatePhase.startingInstaller,
            },
          );
        },
      );
      if (cancel.cancelled) {
        await installer.abort(started);
        _log.info('Atualização cancelada; instalador encerrado');
        state = const UpdateTaskState();
        return;
      }
      _cancel = null;
      state = const UpdateTaskState(phase: UpdatePhase.closing);
      _log.info(
        'Instalador da versão ${release.version} iniciado (PID '
        '${started.pid}, log ${p.basename(started.log)}); fechando',
      );
      // No app de verdade, isto encerra o processo e não volta.
      await ref.read(appQuitProvider)().timeout(closeTimeout);
    } on TimeoutException {
      _log.warning('O app não fechou em ${closeTimeout.inSeconds} s');
      state = UpdateTaskState(
        phase: UpdatePhase.failed,
        message:
            'O Patrion não conseguiu fechar sozinho para instalar. Feche a '
            'janela: o instalador espera até 30 segundos, instala e reabre o '
            'app. Se não reabrir, abra o Patrion de novo; o log do '
            'instalador fica em ${started?.log}.',
      );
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

  /// Desiste da atualização antes de o app começar a fechar: interrompe o
  /// download (o arquivo parcial é apagado), abandona o backup ou encerra o
  /// instalador já aberto. A tela volta ao estado inicial.
  void cancel() {
    if (!state.canCancel) return;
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
