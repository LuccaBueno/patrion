import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:pub_semver/pub_semver.dart';

import '../../core/time/instant_format.dart';
import '../../data/repositories/device_settings_repository.dart';
import 'update_checker.dart';

/// Por que uma atualização não foi adiante.
enum UpdateFailureKind {
  offline,
  interrupted,
  cancelled,
  unavailable,
  badHash,
  install,
}

/// Falha na atualização: a versão instalada continua funcionando.
class UpdateFailure implements Exception {
  const UpdateFailure(this.kind, this.message);

  final UpdateFailureKind kind;
  final String message;

  @override
  String toString() => message;
}

/// Pedido de cancelamento de um download.
class UpdateCancel {
  bool cancelled = false;

  /// Definido por quem baixa, para interromper a conexão.
  void Function()? onCancel;

  void cancel() {
    cancelled = true;
    onCancel?.call();
  }
}

/// Download dos arquivos da Release (GitHub, na infraestrutura).
abstract interface class UpdateDownloads {
  /// Arquivo pequeno; nulo se não existir. Lança [UpdateFailure].
  Future<Uint8List?> fetch(Uri uri);

  /// Grava em [target]. Lança [UpdateFailure].
  Future<void> download(
    Uri uri,
    String target, {
    void Function(int received, int? total)? onProgress,
    UpdateCancel? cancel,
  });
}

/// Inicia o instalador sem esperar por ele.
typedef InstallerStart = Future<void> Function(
  String installer,
  List<String> arguments,
);

/// Instalador baixado e conferido, pronto para rodar.
class PreparedUpdate {
  const PreparedUpdate({
    required this.release,
    required this.installer,
    required this.sha256,
  });

  final ReleaseInfo release;
  final String installer;

  /// Soma do `SHA256SUMS.txt` da Release, em hexadecimal.
  final String sha256;
}

/// O que aconteceu com a atualização pedida antes da última abertura.
class UpdateOutcome {
  const UpdateOutcome({
    required this.updated,
    required this.from,
    required this.to,
    this.notes = '',
    this.log,
  });

  final bool updated;
  final Version from;
  final Version to;

  /// Notas da versão nova (Markdown).
  final String notes;

  /// Log do instalador (mostrado quando a atualização não aconteceu).
  final String? log;
}

/// Atualização pelo próprio app, com um clique (M-14; DECISIONS D-80).
///
/// 1. [prepare] baixa o `SHA256SUMS.txt` da Release, exige a linha do
///    instalador, baixa o `Patrion-instalador.exe` e confere o SHA-256. Se
///    algo falhar, apaga o que baixou e nada é instalado.
/// 2. [install] confere o arquivo de novo, faz o backup, grava o pedido e
///    inicia o instalador em modo silencioso; ele espera o app fechar,
///    instala e reabre o app.
/// 3. Na abertura seguinte, [takeOutcome] diz se a versão mudou.
///
/// Só baixa de `https://github.com/<repositório>/releases/download/…`.
class UpdateInstaller {
  UpdateInstaller({
    required this._downloads,
    required this._settings,
    required this._current,
    required this._startInstaller,
    required this._backup,
    required this.repository,
    required this.cacheDir,
    required this.logsDir,
    required this.relaunchArguments,
    this._clock = const Clock(),
  });

  static const pendingKey = 'updates.pending';
  static const sumsFile = 'SHA256SUMS.txt';

  /// Instalador com nome fixo, publicado em toda Release (D-64).
  static const installerFile = 'Patrion-instalador.exe';

  /// Parâmetros do Inno Setup: silencioso, sem mensagens nem reinício.
  /// `/WAITAPP` faz o instalador esperar este app fechar (`patrion.iss`).
  static const silentArguments = [
    '/VERYSILENT',
    '/SUPPRESSMSGBOXES',
    '/NORESTART',
    '/CLOSEAPPLICATIONS',
    '/WAITAPP',
  ];

  final UpdateDownloads _downloads;
  final DeviceSettingsRepository _settings;
  final Version _current;
  final InstallerStart _startInstaller;
  final Future<void> Function() _backup;
  final Clock _clock;

  /// Repositório no formato `dono/nome`: o único lugar de onde baixa.
  final String repository;
  final String cacheDir;
  final String logsDir;

  /// Parâmetros do instalador para reabrir este app (`/RELAUNCH=…`).
  final List<String> relaunchArguments;

  String get _updatesDir => p.join(cacheDir, 'updates');

  /// Nome do instalador com a versão (a mesma soma do de nome fixo).
  static String versionedInstallerName(Version version) =>
      'Patrion-$version-instalador.exe';

  Uri assetUri(ReleaseInfo release, String name) => Uri(
    scheme: 'https',
    host: 'github.com',
    pathSegments: [
      ...repository.split('/'),
      'releases',
      'download',
      release.tag,
      name,
    ],
  );

  Future<PreparedUpdate> prepare(
    ReleaseInfo release, {
    void Function(int received, int? total)? onProgress,
    UpdateCancel? cancel,
  }) async {
    if (release.version <= _current || release.tag != 'v${release.version}') {
      throw const UpdateFailure(
        UpdateFailureKind.unavailable,
        'Esta versão não é mais nova que a instalada.',
      );
    }
    final expected = await _publishedHash(release);

    final dir = Directory(_updatesDir);
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final partial = p.join(dir.path, '$installerFile.part');
    try {
      await _downloads.download(
        assetUri(release, installerFile),
        partial,
        onProgress: onProgress,
        cancel: cancel,
      );
      if (cancel?.cancelled ?? false) throw _cancelled;
      if (await hashOf(partial) != expected) {
        throw const UpdateFailure(
          UpdateFailureKind.badHash,
          'O instalador baixado não confere com o SHA256SUMS.txt da versão e '
          'foi apagado. Nada foi instalado.',
        );
      }
      final installer = File(partial)
          .renameSync(p.join(dir.path, installerFile));
      return PreparedUpdate(
        release: release,
        installer: installer.path,
        sha256: expected,
      );
    } on Object {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      rethrow;
    }
  }

  static const _cancelled = UpdateFailure(
    UpdateFailureKind.cancelled,
    'Download cancelado.',
  );

  /// Soma do instalador no `SHA256SUMS.txt` da mesma Release.
  Future<String> _publishedHash(ReleaseInfo release) async {
    final sums = await _downloads.fetch(assetUri(release, sumsFile));
    if (sums == null) {
      throw const UpdateFailure(
        UpdateFailureKind.unavailable,
        'Esta versão não tem o arquivo SHA256SUMS.txt.',
      );
    }
    final String text;
    try {
      text = utf8.decode(sums);
    } on FormatException {
      throw _badSums;
    }
    final hash =
        hashLine(text, installerFile) ??
        // Releases sem a linha do nome fixo: a cópia é idêntica (D-64).
        hashLine(text, versionedInstallerName(release.version));
    if (hash == null) throw _badSums;
    return hash;
  }

  static const _badSums = UpdateFailure(
    UpdateFailureKind.unavailable,
    'O SHA256SUMS.txt desta versão não tem a soma do instalador.',
  );

  /// Soma de [name] num arquivo no formato do `sha256sum`.
  static String? hashLine(String sums, String name) {
    final line = RegExp(r'^([0-9a-fA-F]{64}) [ *](.+)$');
    for (final raw in const LineSplitter().convert(sums)) {
      final m = line.firstMatch(raw.trim());
      if (m != null && m.group(2)!.trim() == name) {
        return m.group(1)!.toLowerCase();
      }
    }
    return null;
  }

  static Future<String> hashOf(String path) async =>
      (await sha256.bind(File(path).openRead()).first).toString();

  /// Faz o backup e inicia o instalador, que reabre o app no fim (tenha
  /// instalado ou não). Depois disto, o app precisa fechar. Lança
  /// [UpdateFailure] com o app ainda inteiro.
  Future<void> install(PreparedUpdate update) async {
    final file = File(update.installer);
    if (!file.existsSync() || await hashOf(file.path) != update.sha256) {
      throw const UpdateFailure(
        UpdateFailureKind.badHash,
        'O instalador mudou depois do download. Nada foi instalado.',
      );
    }
    try {
      await _backup();
    } on Object {
      throw const UpdateFailure(
        UpdateFailureKind.install,
        'Não foi possível fazer o backup antes de atualizar. Nada foi '
        'instalado.',
      );
    }
    final version = update.release.version;
    final log = p.join(logsDir, 'atualizacao-$version.log');
    await _settings.put(
      pendingKey,
      jsonEncode({
        'from': _current.toString(),
        'to': version.toString(),
        'notes': update.release.notes,
        'log': log,
        'at': formatInstant(_clock.now()),
      }),
    );
    try {
      await _startInstaller(file.path, [
        ...silentArguments,
        '/LOG=$log',
        ...relaunchArguments,
      ]);
    } on Object {
      await _settings.put(pendingKey, 'null');
      throw const UpdateFailure(
        UpdateFailureKind.install,
        'Não foi possível iniciar o instalador. Sua versão continua '
        'funcionando.',
      );
    }
  }

  /// Resultado do pedido anterior, uma única vez.
  Future<UpdateOutcome?> takeOutcome() async {
    final json = await _settings.get(pendingKey);
    if (json == null || json == 'null') return null;
    await _settings.put(pendingKey, 'null');
    final dir = Directory(_updatesDir);
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } on FileSystemException {
      // O instalador ainda pode estar terminando; sai na próxima vez.
    }
    try {
      final m = jsonDecode(json) as Map<String, Object?>;
      final to = Version.parse(m['to']! as String);
      return UpdateOutcome(
        updated: _current == to,
        from: Version.parse(m['from']! as String),
        to: to,
        notes: m['notes'] as String? ?? '',
        log: m['log'] as String?,
      );
    } on Object {
      return null; // pedido ilegível: não há o que mostrar
    }
  }
}
