import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/core/sync/hlc.dart';
import 'package:patrion/data/db/app_database.dart';
import 'package:patrion/data/repositories/device_settings_repository.dart';
import 'package:patrion/data/sync/device_identity_store.dart';
import 'package:patrion/infrastructure/system/machine_fingerprint.dart';
import 'package:path/path.dart' as p;

/// Pasta de dados copiada para outro PC (REVISAO I-5): a impressão do
/// computador muda e o `device_id` é trocado. Impressões fictícias; relógio
/// fixo.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime.utc(2026, 10, 17, 12);
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('patrion_identity_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<(DeviceIdentity, AppDatabase)> open(
    String file,
    String? machine,
  ) async {
    final db = AppDatabase.open(p.join(tmp.path, file));
    final identity = await DeviceIdentityStore(db)
        .loadOrCreate(deviceName: 'PC', now: now, machine: machine);
    return (identity, db);
  }

  test('mesma máquina: mesmo device_id; cópia em outra: device_id novo, '
      'com o relógio sem voltar', () async {
    final (first, db) = await open('a.sqlite', 'maquina-1');
    final store = DeviceIdentityStore(db);
    await store.saveLastHlc(
      Hlc(now.millisecondsSinceEpoch + 5000, 3, first.deviceId),
    );
    await db.close();

    final (again, db2) = await open('a.sqlite', 'maquina-1');
    expect(again.deviceId, first.deviceId);
    expect(again.regenerated, isFalse);
    await db2.close();

    File(p.join(tmp.path, 'a.sqlite')).copySync(p.join(tmp.path, 'b.sqlite'));
    final (copy, db3) = await open('b.sqlite', 'maquina-2');
    expect(copy.deviceId, isNot(first.deviceId));
    expect(copy.regenerated, isTrue);
    expect(copy.lastHlc.deviceId, copy.deviceId);
    expect(copy.lastHlc.millis, now.millisecondsSinceEpoch + 5000);
    expect(copy.lastHlc.counter, 3);
    // Reabrir a cópia na máquina 2 mantém o id novo.
    await db3.close();
    final (copyAgain, db4) = await open('b.sqlite', 'maquina-2');
    expect(copyAgain.deviceId, copy.deviceId);
    expect(copyAgain.regenerated, isFalse);
    await db4.close();

    // O original continua com o seu id na máquina 1.
    final (original, db5) = await open('a.sqlite', 'maquina-1');
    expect(original.deviceId, first.deviceId);
    await db5.close();
  });

  test('banco de uma versão anterior (sem impressão guardada): mantém o id '
      'e passa a guardar a impressão', () async {
    final (first, db) = await open('a.sqlite', null);
    expect(
      await DeviceSettingsRepository(db).get(DeviceIdentityStore.machineKey),
      isNull,
    );
    await db.close();
    final (later, db2) = await open('a.sqlite', 'maquina-1');
    expect(later.deviceId, first.deviceId);
    expect(later.regenerated, isFalse);
    expect(
      await DeviceSettingsRepository(db2).get(DeviceIdentityStore.machineKey),
      isNotNull,
    );
    await db2.close();
  });

  test('impressão ilegível não troca o id', () async {
    final (first, db) = await open('a.sqlite', 'maquina-1');
    await db.close();
    final (later, db2) = await open('a.sqlite', null);
    expect(later.deviceId, first.deviceId);
    await db2.close();
  });

  test('impressão do Windows: lê o MachineGuid da saída do reg', () {
    const output =
        '\r\n'
        r'HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Cryptography'
        '\r\n'
        '    MachineGuid    REG_SZ    0F1E2D3C-4B5A-6978-8796-A5B4C3D2E1F0\r\n';
    expect(
      WindowsMachineFingerprint.parseRegOutput(output),
      '0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0',
    );
    expect(WindowsMachineFingerprint.parseRegOutput('erro'), isNull);
    final a = WindowsMachineFingerprint.of('guid-1', 'PC-A');
    expect(a, WindowsMachineFingerprint.of('GUID-1', 'pc-a'));
    expect(a, isNot(WindowsMachineFingerprint.of('guid-1', 'PC-B')));
    expect(a, hasLength(64));
  });
}
