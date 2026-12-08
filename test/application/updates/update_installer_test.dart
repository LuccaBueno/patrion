import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/updates/update_checker.dart';
import 'package:patrion/application/updates/update_installer.dart';
import 'package:patrion/data/repositories/device_settings_repository.dart';
import 'package:path/path.dart' as p;
import 'package:pub_semver/pub_semver.dart';

import '../../helpers/test_database.dart';

const _base = 'https://github.com/dono/patrion/releases/download/v2.0.0';
const _fixed = 'Patrion-instalador.exe';
const _versioned = 'Patrion-2.0.0-instalador.exe';

/// Release de mentira, sem rede: o que estiver em [files], por URL.
class _Release implements UpdateDownloads {
  final files = <String, List<int>>{};
  final requested = <String>[];
  UpdateFailure? downloadError;

  /// Grava parte do arquivo antes de falhar, como uma conexão que cai.
  List<int> partial = const [];

  @override
  Future<Uint8List?> fetch(Uri uri) async {
    requested.add(uri.toString());
    final f = files[uri.toString()];
    return f == null ? null : Uint8List.fromList(f);
  }

  @override
  Future<void> download(
    Uri uri,
    String target, {
    void Function(int received, int? total)? onProgress,
    UpdateCancel? cancel,
  }) async {
    requested.add(uri.toString());
    final error = downloadError;
    if (error != null) {
      File(target).writeAsBytesSync(partial);
      throw error;
    }
    final f = files[uri.toString()];
    if (f == null) {
      throw const UpdateFailure(UpdateFailureKind.unavailable, '404');
    }
    File(target).writeAsBytesSync(f);
    onProgress?.call(f.length, f.length);
  }
}

ReleaseInfo _info(String version, {String? tag}) => ReleaseInfo(
  version: Version.parse(version),
  tag: tag ?? 'v$version',
  name: 'Patrion $version',
  notes: '## Adicionado\n\n- Novidades da $version',
  page: Uri.parse('https://github.com/dono/patrion/releases/tag/v$version'),
  prerelease: false,
);

void main() {
  final exe = utf8.encode('instalador verdadeiro');
  late TestDb t;
  late Directory dir;
  late _Release release;
  late DeviceSettingsRepository settings;
  late List<String> events;
  late List<List<String>> started;
  Object? startError;
  Object? backupError;
  late List<int> stopped;

  /// Seguram o backup e o início do instalador (tempo-limite e cancelar).
  Completer<void>? backupGate;
  Completer<void>? startGate;

  String cache() => p.join(dir.path, 'cache');
  String updates() => p.join(cache(), 'updates');

  UpdateInstaller installer({
    String current = '1.0.0',
    Duration backupTimeout = const Duration(minutes: 3),
    Duration startTimeout = const Duration(seconds: 30),
  }) => UpdateInstaller(
    downloads: release,
    settings: settings,
    current: Version.parse(current),
    startInstaller: (path, arguments) async {
      await startGate?.future;
      if (startError != null) throw startError!;
      events.add('instalador');
      started.add([path, ...arguments]);
      return 4242;
    },
    stopInstaller: (pid) async => stopped.add(pid),
    backup: () async {
      await backupGate?.future;
      if (backupError != null) throw backupError!;
      events.add('backup');
    },
    backupTimeout: backupTimeout,
    startTimeout: startTimeout,
    repository: 'dono/patrion',
    cacheDir: cache(),
    logsDir: p.join(dir.path, 'logs'),
    relaunchArguments: const [r'/RELAUNCH=C:\app\patrion.exe'],
    clock: Clock.fixed(DateTime.utc(2026, 12, 8, 12)),
  );

  /// Publica a Release de mentira: somas no formato do `build_release.ps1`.
  void publish({String? sums, List<int>? installerBytes}) {
    release.files['$_base/SHA256SUMS.txt'] = utf8.encode(
      sums ??
          '${sha256.convert(exe)}  $_versioned\r\n'
              '${sha256.convert(exe)}  $_fixed\r\n'
              '${sha256.convert([1])}  Patrion-2.0.0-portatil.zip\r\n',
    );
    release.files['$_base/$_fixed'] = installerBytes ?? exe;
  }

  setUp(() async {
    t = await TestDb.open();
    dir = Directory.systemTemp.createTempSync('patrion_up');
    release = _Release();
    settings = DeviceSettingsRepository(t.db);
    events = [];
    started = [];
    startError = null;
    backupError = null;
    stopped = [];
    backupGate = null;
    startGate = null;
  });

  tearDown(() async {
    await t.close();
    dir.deleteSync(recursive: true);
  });

  Matcher failsWith(UpdateFailureKind kind) =>
      throwsA(isA<UpdateFailure>().having((e) => e.kind, 'kind', kind));

  void expectNothingLeft() {
    final d = Directory(updates());
    expect(d.existsSync() ? d.listSync() : const <FileSystemEntity>[], isEmpty);
  }

  group('prepare', () {
    test('baixa as somas e o Patrion-instalador.exe da Release, só do '
        'repositório, e confere o SHA-256', () async {
      publish();
      final u = await installer().prepare(_info('2.0.0'));
      expect(p.basename(u.installer), _fixed);
      expect(File(u.installer).readAsBytesSync(), exe);
      expect(u.sha256, sha256.convert(exe).toString());
      expect(release.requested, ['$_base/SHA256SUMS.txt', '$_base/$_fixed']);
      expect(
        installer().assetUri(_info('2.0.0'), _fixed).toString(),
        startsWith('https://github.com/dono/patrion/releases/download/'),
      );
    });

    test('hash errado: apaga o arquivo e não instala', () async {
      publish(installerBytes: [...exe]..[0] ^= 1);
      await expectLater(
        installer().prepare(_info('2.0.0')),
        failsWith(UpdateFailureKind.badHash),
      );
      expectNothingLeft();
      expect(started, isEmpty);
      expect(await settings.get(UpdateInstaller.pendingKey), isNull);
    });

    test('somas sem a linha do nome fixo usam a do nome com versão (cópia '
        'idêntica)', () async {
      publish(sums: '${sha256.convert(exe)} *$_versioned\n');
      final u = await installer().prepare(_info('2.0.0'));
      expect(u.sha256, sha256.convert(exe).toString());
    });

    test(
      'Release sem SHA256SUMS.txt ou sem a soma do instalador: nem baixa',
      () async {
        publish();
        release.files.remove('$_base/SHA256SUMS.txt');
        await expectLater(
          installer().prepare(_info('2.0.0')),
          failsWith(UpdateFailureKind.unavailable),
        );
        publish(sums: '${sha256.convert(exe)}  Patrion-1.9.0-instalador.exe\n');
        await expectLater(
          installer().prepare(_info('2.0.0')),
          failsWith(UpdateFailureKind.unavailable),
        );
        expect(release.requested, isNot(contains('$_base/$_fixed')));
        expectNothingLeft();
      },
    );

    test('versão igual ou menor que a instalada é recusada', () async {
      publish();
      for (final current in ['2.0.0', '2.0.1']) {
        await expectLater(
          installer(current: current).prepare(_info('2.0.0')),
          failsWith(UpdateFailureKind.unavailable),
        );
      }
      expect(release.requested, isEmpty);
    });

    test('tag que não bate com a versão é recusada', () async {
      publish();
      await expectLater(
        installer().prepare(_info('2.0.0', tag: 'v1.0.0-x')),
        failsWith(UpdateFailureKind.unavailable),
      );
      expect(release.requested, isEmpty);
    });

    test('download incompleto não deixa arquivo nenhum', () async {
      publish();
      release
        ..partial = [1, 2, 3]
        ..downloadError = const UpdateFailure(
          UpdateFailureKind.interrupted,
          'interrompido',
        );
      await expectLater(
        installer().prepare(_info('2.0.0')),
        failsWith(UpdateFailureKind.interrupted),
      );
      expectNothingLeft();
    });

    test('cancelado: apaga o parcial', () async {
      publish();
      release
        ..partial = [1]
        ..downloadError = const UpdateFailure(
          UpdateFailureKind.cancelled,
          'cancelado',
        );
      await expectLater(
        installer().prepare(_info('2.0.0'), cancel: UpdateCancel()),
        failsWith(UpdateFailureKind.cancelled),
      );
      expectNothingLeft();
    });

    test('sem internet: nada muda e a próxima tentativa funciona', () async {
      publish();
      release.downloadError = const UpdateFailure(
        UpdateFailureKind.offline,
        'sem internet',
      );
      await expectLater(
        installer().prepare(_info('2.0.0')),
        failsWith(UpdateFailureKind.offline),
      );
      expect(await settings.get(UpdateInstaller.pendingKey), isNull);
      release.downloadError = null;
      await installer().prepare(_info('2.0.0'));
    });

    test('sobras de um download antigo são apagadas', () async {
      publish();
      Directory(updates()).createSync(recursive: true);
      final old = File(p.join(updates(), 'Patrion-instalador.exe.part'))
        ..writeAsStringSync('velho');
      await installer().prepare(_info('2.0.0'));
      expect(old.existsSync(), isFalse);
    });
  });

  group('install', () {
    test(
      'backup antes do instalador silencioso, com o pedido gravado',
      () async {
        publish();
        final i = installer();
        final u = await i.prepare(_info('2.0.0'));
        final steps = <UpdateStep>[];
        final run = await i.install(u, onStep: steps.add);
        expect(steps, [UpdateStep.backup, UpdateStep.starting]);
        expect(events, ['backup', 'instalador']);
        expect(run.pid, 4242);
        // Nome com o instante: uma tentativa não apaga o log da anterior.
        final log = p.join(
          dir.path,
          'logs',
          'atualizacao-2.0.0-2026-12-08_12-00-00Z.log',
        );
        expect(run.log, log);
        expect(started.single, [
          u.installer,
          '/VERYSILENT',
          '/SUPPRESSMSGBOXES',
          '/NORESTART',
          '/CLOSEAPPLICATIONS',
          '/WAITAPP',
          '/LOG=$log',
          r'/RELAUNCH=C:\app\patrion.exe',
        ]);
        final pending = jsonDecode(
          (await settings.get(UpdateInstaller.pendingKey))!,
        ) as Map<String, Object?>;
        expect(pending['from'], '1.0.0');
        expect(pending['to'], '2.0.0');
        expect(pending['notes'], contains('Novidades da 2.0.0'));
        expect(pending['at'], '2026-12-08T12:00:00.000Z');
      },
    );

    test('arquivo trocado depois da conferência não roda', () async {
      publish();
      final i = installer();
      final u = await i.prepare(_info('2.0.0'));
      File(u.installer).writeAsStringSync('trocado');
      await expectLater(i.install(u), failsWith(UpdateFailureKind.badHash));
      expect(events, isEmpty);
      expect(await settings.get(UpdateInstaller.pendingKey), isNull);
    });

    test('sem backup, não instala', () async {
      publish();
      backupError = Exception('disco cheio');
      final i = installer();
      final u = await i.prepare(_info('2.0.0'));
      await expectLater(i.install(u), failsWith(UpdateFailureKind.install));
      expect(started, isEmpty);
      expect(await settings.get(UpdateInstaller.pendingKey), isNull);
    });

    test('backup que não termina: para no tempo-limite, com a mensagem, e '
        'não abre o instalador', () async {
      publish();
      backupGate = Completer<void>();
      final i = installer(backupTimeout: const Duration(milliseconds: 50));
      final u = await i.prepare(_info('2.0.0'));
      await expectLater(
        i.install(u),
        throwsA(
          isA<UpdateFailure>().having(
            (e) => e.message,
            'message',
            contains('O backup não terminou'),
          ),
        ),
      );
      backupGate!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(started, isEmpty);
      expect(await settings.get(UpdateInstaller.pendingKey), isNull);
    });

    test('cancelar durante o backup: nada abre nem fica pendente', () async {
      publish();
      backupGate = Completer<void>();
      final cancel = UpdateCancel();
      final i = installer();
      final u = await i.prepare(_info('2.0.0'));
      final run = i.install(u, cancel: cancel);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      cancel.cancel();
      await expectLater(run, failsWith(UpdateFailureKind.cancelled));
      backupGate!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(started, isEmpty);
      expect(await settings.get(UpdateInstaller.pendingKey), isNull);
    });

    test('instalador que demora a abrir: tempo-limite, desfaz o pedido e o '
        'encerra se ele abrir depois', () async {
      publish();
      startGate = Completer<void>();
      final i = installer(startTimeout: const Duration(milliseconds: 50));
      final u = await i.prepare(_info('2.0.0'));
      await expectLater(
        i.install(u),
        throwsA(
          isA<UpdateFailure>().having(
            (e) => e.message,
            'message',
            contains('O instalador não abriu'),
          ),
        ),
      );
      expect(await i.takeOutcome(), isNull);
      startGate!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(stopped, [4242]);
    });

    test('abort encerra o instalador aberto e apaga o pedido', () async {
      publish();
      final i = installer();
      final run = await i.install(await i.prepare(_info('2.0.0')));
      await i.abort(run);
      expect(stopped, [4242]);
      expect(await i.takeOutcome(), isNull);
    });

    test('instalador que não inicia desfaz o pedido', () async {
      publish();
      startError = const ProcessException('x', []);
      final i = installer();
      final u = await i.prepare(_info('2.0.0'));
      await expectLater(i.install(u), failsWith(UpdateFailureKind.install));
      expect(await i.takeOutcome(), isNull);
    });
  });

  group('na abertura seguinte', () {
    Future<void> installed() async {
      publish();
      final before = installer();
      await before.install(await before.prepare(_info('2.0.0')));
    }

    test('versão nova: atualizado, com as notas, uma vez só', () async {
      await installed();
      final i = installer(current: '2.0.0');
      final o = await i.takeOutcome();
      expect(o!.updated, isTrue);
      expect(o.to, Version.parse('2.0.0'));
      expect(o.notes, contains('Novidades da 2.0.0'));
      expect(await i.takeOutcome(), isNull);
      expectNothingLeft();
    });

    test('mesma versão: instalação não concluída, com o log', () async {
      await installed();
      final o = await installer().takeOutcome();
      expect(o!.updated, isFalse);
      expect(o.from, Version.parse('1.0.0'));
      expect(o.log, endsWith('atualizacao-2.0.0-2026-12-08_12-00-00Z.log'));
    });

    test('sem pedido, nada a mostrar', () async {
      expect(await installer().takeOutcome(), isNull);
    });
  });

  test('hashLine lê o formato do sha256sum e ignora o resto', () {
    final h = 'A' * 64;
    expect(UpdateInstaller.hashLine('$h  x.exe\n', 'x.exe'), 'a' * 64);
    expect(UpdateInstaller.hashLine('$h *x.exe', 'x.exe'), 'a' * 64);
    expect(UpdateInstaller.hashLine('$h  y.exe', 'x.exe'), isNull);
    expect(UpdateInstaller.hashLine('abc  x.exe', 'x.exe'), isNull);
  });
}
