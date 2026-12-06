import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:logging/logging.dart';

final _log = Logger('MachineFingerprint');

/// Impressão deste computador (REVISAO I-5): o SHA-256 do `MachineGuid` do
/// Windows e do nome do computador. Fica só no banco local
/// (`dev_settings`), nunca no save nem em requisições. Serve para perceber
/// que a pasta de dados foi copiada de outro PC.
abstract interface class MachineFingerprint {
  /// Nulo se não foi possível ler (então nada é comparado).
  Future<String?> read();
}

/// Lê o `MachineGuid` em `HKLM\SOFTWARE\Microsoft\Cryptography` (visão de
/// 64 bits) pelo `reg.exe`, que existe em todo Windows 10 e 11.
class WindowsMachineFingerprint implements MachineFingerprint {
  const WindowsMachineFingerprint();

  @override
  Future<String?> read() async {
    if (!Platform.isWindows) return null;
    try {
      final result = await Process.run('reg', [
        'query',
        r'HKLM\SOFTWARE\Microsoft\Cryptography',
        '/v',
        'MachineGuid',
        '/reg:64',
      ]);
      if (result.exitCode != 0) return null;
      final guid = parseRegOutput(result.stdout as String);
      if (guid == null) return null;
      return of(guid, Platform.localHostname);
    } on Object catch (e) {
      _log.warning('Impressão do computador indisponível (${e.runtimeType})');
      return null;
    }
  }

  /// O valor de `MachineGuid` na saída do `reg query`.
  static String? parseRegOutput(String output) {
    final match = RegExp(r'MachineGuid\s+REG_SZ\s+([0-9A-Fa-f-]{36})')
        .firstMatch(output);
    return match?.group(1)?.toLowerCase();
  }

  /// SHA-256 de `guid|nome` (o nome em minúsculas).
  static String of(String guid, String hostname) => sha256
      .convert(utf8.encode('${guid.toLowerCase()}|${hostname.toLowerCase()}'))
      .toString();
}
