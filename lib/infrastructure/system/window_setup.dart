import 'dart:ui';

import 'package:window_manager/window_manager.dart';

import '../../core/config/app_info.dart';

var _windowReady = false;

/// Configura a janela principal (só desktop). Chamadas repetidas não fazem
/// nada.
///
/// Com [toFront] (reaberto pelo instalador depois de "Atualizar agora"), a
/// janela passa um instante por "sempre visível": aberto por um processo em
/// segundo plano, o Windows não deixa o app tomar o foco e a janela ficaria
/// atrás das outras, parecendo que o app não reabriu (D-84).
Future<void> setupMainWindow({bool toFront = false}) async {
  if (_windowReady) return;
  _windowReady = true;
  await windowManager.ensureInitialized();
  const options = WindowOptions(
    title: AppInfo.name,
    minimumSize: Size(960, 640),
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.show();
    if (toFront) {
      await windowManager.setAlwaysOnTop(true);
      await windowManager.setAlwaysOnTop(false);
    }
    await windowManager.focus();
  });
}

/// Traz a janela para a frente (outra instância pediu para abrir um arquivo).
Future<void> bringMainWindowToFront() async {
  if (await windowManager.isMinimized()) await windowManager.restore();
  await windowManager.show();
  await windowManager.focus();
}
