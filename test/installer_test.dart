import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/config/launch_options.dart';

/// Regras do instalador (SPEC §19; DECISIONS D-38) que não podem regredir.
void main() {
  final iss = File('installer/patrion.iss').readAsStringSync();
  final runner = File('windows/runner/main.cpp').readAsStringSync();
  final testScript = File('tool/release/test_install.ps1').readAsStringSync();

  /// Linhas de uma seção do .iss, sem comentários.
  List<String> section(String name) {
    final lines = iss.split(RegExp(r'\r?\n'));
    final start = lines.indexWhere((l) => l.trim() == '[$name]');
    if (start < 0) return const [];
    return [
      for (final l
          in lines
              .skip(start + 1)
              .takeWhile((l) => !l.trimLeft().startsWith('[')))
        if (l.trim().isNotEmpty && !l.trimLeft().startsWith(';')) l,
    ];
  }

  test('a desinstalação não apaga nada além do app', () {
    expect(section('UninstallDelete'), isEmpty);
    expect(iss, isNot(contains('{userappdata}\\Patrion"; Flags')));
  });

  test('a atualização só limpa a pasta "data" do próprio app', () {
    final deletes = section('InstallDelete');
    expect(deletes, hasLength(1));
    expect(deletes.single, contains('Name: "{app}\\data"'));
  });

  test('o AppId é fixo e o mesmo do teste de instalação', () {
    const appId = '5A345516-F4A3-4E8D-B057-50475B9F06F9';
    expect(iss, contains('AppId={{$appId}'));
    expect(testScript, contains('{$appId}_is1'));
  });

  test('o instalador espera o app fechar pelo mutex que o runner cria', () {
    final mutex = RegExp(
      r'^AppMutex=(.+)$',
      multiLine: true,
    ).firstMatch(iss)!.group(1)!.split(',');
    for (final name in mutex) {
      final cpp = name.trim().replaceAll(r'\', r'\\');
      expect(runner, contains('L"$cpp"'), reason: name);
    }
  });

  test('instala por usuário e associa o .invsave', () {
    expect(iss, contains('PrivilegesRequired=lowest'));
    expect(iss, contains(r'DefaultDirName={autopf}\{#AppName}'));
    expect(iss, contains(r'Subkey: "Software\Classes\.invsave"'));
    expect(iss, contains('ChangesAssociations=yes'));
    expect(iss, contains('"%1"'));
  });

  group('atualização pelo app (D-80)', () {
    test('o marcador de instalação vai no instalador, não no ZIP', () {
      expect(
        section('Files').join(' '),
        contains('Source: "patrion.instalado"; DestDir: "{app}"'),
      );
      expect(File('installer/patrion.instalado').existsSync(), isTrue);
      final build = File('tool/release/build_release.ps1').readAsStringSync();
      expect(build, isNot(contains('patrion.instalado')));
    });

    test('em modo silencioso, espera o app fechar e reabre no fim', () {
      expect(iss, contains("HasParam('/WAITAPP')"));
      expect(iss, contains('CheckForMutexes(AppMutexes)'));
      expect(iss, contains('{param:RELAUNCH|}'));
      expect(iss, contains('procedure DeinitializeSetup()'));
      expect(iss, contains('ExecAsOriginalUser(Exe'));
      // Janela para a frente ao reabrir (D-84).
      expect(iss, contains("Args := ' --apos-atualizacao';"));
      expect(LaunchOptions.parse(['--apos-atualizacao']).afterUpdate, isTrue);
      // O [Run] do assistente normal não roda em modo silencioso: quem
      // reabre é o DeinitializeSetup, uma vez só.
      expect(section('Run').join(' '), contains('skipifsilent'));
      // Reabre ao terminar de instalar, com a janela do instalador ainda
      // aberta, e libera o foco para o app; sem instalar, no fim.
      expect(iss, contains('if CurStep = ssDone then'));
      expect(iss, contains('AllowSetForegroundWindow(ASFW_ANY);'));
      expect(iss, contains("if (Exe = '') or Relaunched then"));
      // Mesmo mutex do AppMutex.
      final declared = RegExp(
        r'^AppMutex=(.+)$',
        multiLine: true,
      ).firstMatch(iss)!.group(1)!;
      expect(iss, contains("AppMutexes = '$declared';"));
    });

    test('se o app não fechar, encerra só o processo dele e, se nem assim, '
        'sai sem instalar e sem "reabrir" (D-83)', () {
      expect(iss, contains('{param:APPPID|}'));
      expect(iss, contains('if IsNumber(Pid) then'));
      // Só o patrion.exe com aquele PID, nunca a árvore (o instalador é
      // filho do app).
      expect(iss, contains(r'''{sys}\taskkill.exe'''));
      expect(
        iss,
        contains('''/F /PID ' + Pid + ' /FI "IMAGENAME eq {#AppExe}"'''),
      );
      expect(iss, isNot(contains('/T /PID')));
      // Sem /APPPID (app da 1.9.1 e anteriores): só o patrion.exe que roda
      // do caminho que vai ser substituído.
      expect(iss, contains(r'Where-Object { $_.Path -eq '));
      expect(iss, contains("StringChangeEx(Exe, '''', '''''', True);"));
      expect(iss, contains('AppStillOpen := True;'));
      expect(iss, contains('if AppStillOpen then'));
      // 30 s de espera: o app desiste de fechar em 15 s e avisa.
      expect(iss, contains('WaitAppTries = 150;'));
    });

    test('o app passa o próprio PID ao instalador', () {
      final providers = File('lib/presentation/providers.dart')
          .readAsStringSync();
      expect(providers, contains(r"'/APPPID=$pid'"));
    });

    test('a instalação continua por usuário, sem pedir administrador', () {
      expect(iss, contains('PrivilegesRequired=lowest'));
      expect(iss, isNot(contains('PrivilegesRequired=admin')));
    });

    test('o nome fixo do instalador entra no SHA256SUMS.txt', () {
      final build = File('tool/release/build_release.ps1').readAsStringSync();
      expect(build, contains("'Patrion-instalador.exe'"));
      expect(build, contains(r'@($installer, $fixed, $zip)'));
    });
  });
}
