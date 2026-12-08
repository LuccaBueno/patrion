import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/application/updates/update_checker.dart';
import 'package:patrion/application/updates/update_installer.dart';
import 'package:patrion/data/repositories/device_settings_repository.dart';
import 'package:patrion/presentation/app.dart';
import 'package:patrion/presentation/providers.dart';
import 'package:patrion/presentation/router/app_router.dart';
import 'package:path/path.dart' as p;
import 'package:pub_semver/pub_semver.dart';

import '../helpers/app_harness.dart';
import '../helpers/test_database.dart';

const _exe = [1, 2, 3, 4];
const _notes =
    '# Patrion 9.1.0\n\nLançada em 2026-12-08.\n\n'
    '## Adicionado\n\n- **Relatórios** em PDF\n\n'
    '## Requisitos do sistema\n\n- Windows 10 ou 11';

ReleaseInfo _release() => ReleaseInfo(
  version: Version.parse('9.1.0'),
  tag: 'v9.1.0',
  name: 'Patrion 9.1.0',
  notes: _notes,
  page: Uri.parse('https://github.com/dono/patrion/releases/tag/v9.1.0'),
  prerelease: false,
);

class _Feed implements ReleaseFeed {
  @override
  Future<ReleaseInfo?> latest({required bool includePrerelease}) async =>
      _release();
}

/// Release de mentira, sem rede.
class _Downloads implements UpdateDownloads {
  UpdateFailure? error;

  /// Bytes entregues no lugar do instalador verdadeiro (hash errado).
  List<int> bytes = _exe;

  /// Segura o download até ser completado (para ver a barra e cancelar).
  Completer<void>? gate;

  final urls = <String>[];

  @override
  Future<Uint8List?> fetch(Uri uri) async {
    urls.add(uri.toString());
    return Uint8List.fromList(
      utf8.encode('${sha256.convert(_exe)}  Patrion-instalador.exe\n'),
    );
  }

  @override
  Future<void> download(
    Uri uri,
    String target, {
    void Function(int received, int? total)? onProgress,
    UpdateCancel? cancel,
  }) async {
    urls.add(uri.toString());
    onProgress?.call(2 * 1024 * 1024, 4 * 1024 * 1024);
    cancel?.onCancel = () => gate?.complete();
    await gate?.future;
    if (cancel?.cancelled ?? false) {
      File(target).writeAsBytesSync([9]);
      throw const UpdateFailure(UpdateFailureKind.cancelled, 'cancelado');
    }
    if (error != null) throw error!;
    File(target).writeAsBytesSync(bytes);
  }
}

void main() {
  late TestDb t;
  late Directory dir;
  late _Downloads downloads;
  late List<String> events;
  late List<Uri> opened;
  Completer<void>? backupGate;

  setUp(() async {
    t = await TestDb.open();
    dir = Directory.systemTemp.createTempSync('patrion_ui');
    downloads = _Downloads();
    events = [];
    opened = [];
    backupGate = null;
  });
  tearDown(() async {
    await t.close();
    dir.deleteSync(recursive: true);
  });

  UpdateInstaller installer(String current) => UpdateInstaller(
    downloads: downloads,
    settings: DeviceSettingsRepository(t.db),
    current: Version.parse(current),
    startInstaller: (_, arguments) async {
      events.add(
        'instalador ${arguments.where((a) => !a.startsWith('/LOG')).join(' ')}',
      );
      return 77;
    },
    stopInstaller: (pid) async => events.add('encerrou $pid'),
    backup: () async {
      await backupGate?.future;
      events.add('backup');
    },
    repository: 'dono/patrion',
    cacheDir: dir.path,
    logsDir: dir.path,
    relaunchArguments: const ['/RELAUNCH=patrion.exe'],
    clock: Clock.fixed(DateTime.utc(2026, 12, 8, 12)),
  );

  List<Override> installed({
    String current = '1.0.0',
    Future<void> Function()? quit,
  }) => [
    selfUpdateAvailableProvider.overrideWithValue(true),
    updateInstallerProvider.overrideWithValue(installer(current)),
    appQuitProvider.overrideWithValue(quit ?? () async => events.add('fechou')),
    linkOpenerProvider.overrideWithValue((uri) async {
      opened.add(uri);
      return true;
    }),
  ];

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(PatrionApp)));

  Future<void> check(WidgetTester tester, AppHarness app) async {
    await tester.runAsync(
      () => container(tester).read(updateCheckerProvider).checkNow(),
    );
    await app.settle();
  }

  /// Com [installs], a barra fica animando (no app real, o processo termina).
  Future<void> tapUpdate(
    WidgetTester tester,
    AppHarness app, {
    bool installs = false,
  }) async {
    await tester.tap(find.byKey(const Key('update-now')).first);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    if (installs) {
      for (var i = 0; i < 40 && !events.contains('fechou'); i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
      }
    } else {
      await app.settle();
    }
  }

  testWidgets('Atualizar agora no Início: baixa da Release, confere, faz '
      'backup, abre o instalador silencioso e fecha', (tester) async {
    final app = AppHarness(tester, t);
    await app.run(releaseFeed: _Feed(), overrides: installed(), () async {
      await check(tester, app);
      expect(find.text('Nova versão disponível: 9.1.0.'), findsOneWidget);
      await tapUpdate(tester, app, installs: true);
      expect(events, [
        'backup',
        'instalador /VERYSILENT /SUPPRESSMSGBOXES /NORESTART '
            '/CLOSEAPPLICATIONS /WAITAPP /RELAUNCH=patrion.exe',
        'fechou',
      ]);
      expect(
        downloads.urls,
        everyElement(
          startsWith('https://github.com/dono/patrion/releases/download/'),
        ),
      );
    });
  });

  testWidgets('Sobre: "Atualizar agora" no lugar do link, notas formatadas, '
      'barra de progresso e cancelar', (tester) async {
    downloads.gate = Completer<void>();
    final app = AppHarness(tester, t);
    await app.run(
      location: Routes.about,
      size: const Size(1280, 2400),
      releaseFeed: _Feed(),
      overrides: installed(),
      () async {
        await check(tester, app);
        expect(
          find.textContaining('Mais recente publicada: 9.1.0'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('update-now')), findsOneWidget);
        expect(find.text('Abrir página de download'), findsNothing);
        // Markdown formatado: sem "##" nem "**", e sem as seções fixas.
        expect(find.text('Adicionado'), findsOneWidget);
        expect(find.textContaining('##'), findsNothing);
        expect(find.textContaining('**'), findsNothing);
        expect(find.textContaining('Relatórios em PDF'), findsOneWidget);
        expect(find.textContaining('Requisitos do sistema'), findsNothing);

        await tapUpdate(tester, app);
        expect(find.byKey(const Key('update-progress')), findsOneWidget);
        expect(find.textContaining('2,0 de 4,0 MB (50%)'), findsOneWidget);
        await app.tap(find.byKey(const Key('update-cancel')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await app.settle();
        expect(find.byKey(const Key('update-progress')), findsNothing);
        expect(find.byKey(const Key('update-error')), findsNothing);
        expect(events, isEmpty);
        expect(Directory(p.join(dir.path, 'updates')).existsSync(), isFalse);
      },
    );
  });

  testWidgets('hash errado: apaga, mostra o erro, não instala e oferece a '
      'página de download; dá para tentar de novo', (tester) async {
    downloads.bytes = [6, 6, 6];
    final app = AppHarness(tester, t);
    await app.run(
      location: Routes.about,
      size: const Size(1280, 2400),
      releaseFeed: _Feed(),
      overrides: installed(),
      () async {
        await check(tester, app);
        await tapUpdate(tester, app);
        expect(
          find.textContaining('não confere com o SHA256SUMS.txt'),
          findsOneWidget,
        );
        expect(events, isEmpty);
        expect(Directory(p.join(dir.path, 'updates')).existsSync(), isFalse);

        await app.tap(find.text('Abrir página de download'));
        expect(opened.single.toString(), endsWith('/releases/tag/v9.1.0'));

        downloads.bytes = _exe;
        await tapUpdate(tester, app, installs: true);
        expect(events, contains('fechou'));
      },
    );
  });

  testWidgets('sem internet: diz isso, continua e oferece a página', (
    tester,
  ) async {
    downloads.error = const UpdateFailure(
      UpdateFailureKind.offline,
      'Sem conexão com a internet. Sua versão continua funcionando.',
    );
    final app = AppHarness(tester, t);
    await app.run(releaseFeed: _Feed(), overrides: installed(), () async {
      await check(tester, app);
      await tapUpdate(tester, app);
      expect(find.textContaining('Sem conexão com a internet'), findsOneWidget);
      expect(find.text('Abrir página de download'), findsOneWidget);
      expect(events, isEmpty);
    });
  });

  testWidgets('download incompleto: diz isso e não instala', (tester) async {
    downloads.error = const UpdateFailure(
      UpdateFailureKind.interrupted,
      'O download foi interrompido. Sua versão continua funcionando; tente de '
      'novo.',
    );
    final app = AppHarness(tester, t);
    await app.run(releaseFeed: _Feed(), overrides: installed(), () async {
      await check(tester, app);
      await tapUpdate(tester, app);
      expect(find.textContaining('download foi interrompido'), findsOneWidget);
      expect(events, isEmpty);
    });
  });

  testWidgets('backup: mostra a etapa e "Cancelar"; cancelar não abre o '
      'instalador e volta ao início', (tester) async {
    backupGate = Completer<void>();
    final app = AppHarness(tester, t);
    await app.run(releaseFeed: _Feed(), overrides: installed(), () async {
      await check(tester, app);
      await tester.tap(find.byKey(const Key('update-now')).first);
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (find.byKey(const Key('update-step')).evaluate().isNotEmpty) break;
      }
      expect(
        find.text('Etapa 1 de 3: Fazendo o backup dos dados.'),
        findsOneWidget,
      );
      final cancel = find.byKey(const Key('update-cancel'));
      expect(tester.widget<TextButton>(cancel).onPressed, isNotNull);
      await tester.tap(cancel);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(find.byKey(const Key('update-step')), findsNothing);
      expect(find.byKey(const Key('update-error')), findsNothing);
      backupGate!.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await app.settle();
      expect(events.where((e) => e.startsWith('instalador')), isEmpty);
      expect(
        await tester.runAsync(
          () => DeviceSettingsRepository(t.db).get(UpdateInstaller.pendingKey),
        ),
        isNull,
      );
      // Dá para tentar de novo.
      final button = find.byKey(const Key('update-now')).first;
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    });
  });

  testWidgets('o app não fecha: depois do tempo-limite, diz o que fazer e '
      'mostra o log do instalador', (tester) async {
    final never = Completer<void>();
    final app = AppHarness(tester, t);
    await app.run(
      releaseFeed: _Feed(),
      overrides: installed(
        quit: () {
          events.add('fechando');
          return never.future;
        },
      ),
      () async {
        await check(tester, app);
        await tester.tap(find.byKey(const Key('update-now')).first);
        for (var i = 0; i < 40 && !events.contains('fechando'); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump();
        }
        expect(find.textContaining('Etapa 3 de 3'), findsOneWidget);
        // Fechando, o banco já está sendo fechado: não dá para voltar atrás.
        final cancel = find.byKey(const Key('update-cancel'));
        expect(tester.widget<TextButton>(cancel).onPressed, isNull);
        await tester.pump(const Duration(seconds: 16));
        expect(
          find.textContaining('não conseguiu fechar sozinho'),
          findsOneWidget,
        );
        expect(
          find.textContaining('atualizacao-9.1.0-2026-12-08_12-00-00Z.log'),
          findsOneWidget,
        );
        expect(find.text('Abrir página de download'), findsOneWidget);
      },
    );
  });

  testWidgets('versão portátil: sem o botão, com a página de download', (
    tester,
  ) async {
    final app = AppHarness(tester, t);
    await app.run(
      location: Routes.about,
      size: const Size(1280, 2400),
      releaseFeed: _Feed(),
      () async {
        await check(tester, app);
        expect(find.byKey(const Key('updates-portable')), findsOneWidget);
        expect(find.byKey(const Key('update-now')), findsNothing);
        expect(find.text('Abrir página de download'), findsOneWidget);
      },
    );
  });

  group('na reabertura', () {
    Future<void> pending() async {
      final i = installer('1.0.0');
      final file = File(p.join(dir.path, 'x.exe'))..writeAsBytesSync(_exe);
      await i.install(
        PreparedUpdate(
          release: _release(),
          installer: file.path,
          sha256: sha256.convert(_exe).toString(),
        ),
      );
      events.clear();
    }

    testWidgets('mostra "Atualizado para a versão X" com as novidades '
        'formatadas, uma vez', (tester) async {
      await tester.runAsync(pending);
      final app = AppHarness(tester, t);
      await app.run(overrides: installed(current: '9.1.0'), () async {
        expect(find.text('Atualizado para a versão 9.1.0'), findsOneWidget);
        expect(find.text('Adicionado'), findsOneWidget);
        expect(find.textContaining('Relatórios em PDF'), findsOneWidget);
        expect(find.textContaining('##'), findsNothing);
        expect(find.textContaining('Requisitos'), findsNothing);
        await app.tap(find.byTooltip('Fechar'));
        expect(find.byKey(const Key('update-outcome')), findsNothing);
      });
      expect(
        await tester.runAsync(
          () => DeviceSettingsRepository(t.db).get(UpdateInstaller.pendingKey),
        ),
        'null',
      );
    });

    testWidgets('falhou: a versão continua, com o log e a página', (
      tester,
    ) async {
      await tester.runAsync(pending);
      final app = AppHarness(tester, t);
      await app.run(overrides: installed(), () async {
        expect(
          find.text('A atualização para a versão 9.1.0 não foi concluída'),
          findsOneWidget,
        );
        expect(
          find.textContaining('atualizacao-9.1.0-2026-12-08_12-00-00Z.log'),
          findsOneWidget,
        );
        await app.tap(find.text('Abrir página de download'));
        expect(opened.single.toString(), contains('/releases'));
      });
    });
  });
}
