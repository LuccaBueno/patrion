import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:drift/drift.dart';

import '../../core/ids/id_generator.dart';
import '../../core/sync/hlc.dart';
import '../../core/time/instant_format.dart';
import '../db/app_database.dart';
import '../repositories/device_settings_repository.dart';

/// Identidade deste PC: `device_id` e último HLC (`dev_identity`).
class DeviceIdentity {
  const DeviceIdentity({
    required this.deviceId,
    required this.deviceName,
    required this.lastHlc,
    this.regenerated = false,
  });

  final String deviceId;
  final String deviceName;
  final Hlc lastHlc;

  /// O `device_id` acabou de ser trocado porque o banco veio de outro
  /// computador (REVISAO I-5).
  final bool regenerated;
}

/// Lê ou cria a identidade do dispositivo.
///
/// O `device_id` é um UUID v7 gerado na primeira execução e fica só no banco
/// local (DECISIONS D-10).
class DeviceIdentityStore {
  const DeviceIdentityStore(this._db, {this._ids = const IdGenerator()});

  final AppDatabase _db;
  final IdGenerator _ids;

  /// Chave em `dev_settings` com a impressão do computador dono do banco.
  static const machineKey = 'device.machine';

  /// Lê a identidade ou cria uma.
  ///
  /// Com [machine] (a impressão deste computador, `MachineFingerprint`), o
  /// banco guarda de qual computador ele é. Se a impressão guardada for de
  /// outro, a pasta de dados foi copiada: este PC ganha um `device_id` novo,
  /// com o último HLC preservado, para os dois PCs não se confundirem na
  /// sincronização (REVISAO I-5). Sem impressão guardada (banco de uma
  /// versão anterior), a atual é gravada e o id fica. Sem [machine], nada é
  /// comparado.
  Future<DeviceIdentity> loadOrCreate({
    required String deviceName,
    required DateTime now,
    String? machine,
  }) {
    return _db.transaction(() async {
      final existing = await _db.select(_db.devIdentity).getSingleOrNull();
      final settings = DeviceSettingsRepository(
        _db,
        wallClock: Clock.fixed(now),
      );
      if (existing != null) {
        final stored = machine == null ? null : await settings.get(machineKey);
        final value = machine == null ? null : jsonEncode(machine);
        if (value != null && stored != value) {
          await settings.put(machineKey, value);
        }
        if (stored != null && value != null && stored != value) {
          final deviceId = _ids.newId();
          final last = Hlc.parse(existing.lastHlc);
          final lastHlc = Hlc(last.millis, last.counter, deviceId);
          await _db.delete(_db.devIdentity).go();
          await _db
              .into(_db.devIdentity)
              .insert(
                DevIdentityCompanion.insert(
                  deviceId: deviceId,
                  deviceName: deviceName,
                  createdAt: formatInstant(now),
                  lastHlc: lastHlc.toString(),
                ),
              );
          return DeviceIdentity(
            deviceId: deviceId,
            deviceName: deviceName,
            lastHlc: lastHlc,
            regenerated: true,
          );
        }
        return DeviceIdentity(
          deviceId: existing.deviceId,
          deviceName: existing.deviceName,
          lastHlc: Hlc.parse(existing.lastHlc),
        );
      }
      if (machine != null) await settings.put(machineKey, jsonEncode(machine));
      final deviceId = _ids.newId();
      final lastHlc = Hlc.zero(deviceId);
      await _db
          .into(_db.devIdentity)
          .insert(
            DevIdentityCompanion.insert(
              deviceId: deviceId,
              deviceName: deviceName,
              createdAt: formatInstant(now),
              lastHlc: lastHlc.toString(),
            ),
          );
      return DeviceIdentity(
        deviceId: deviceId,
        deviceName: deviceName,
        lastHlc: lastHlc,
      );
    });
  }

  /// Depois de restaurar um backup, mantém a identidade deste PC: o banco
  /// restaurado pode ser de outro PC ou de antes de alterações já exportadas.
  /// O último HLC fica no maior entre o atual, o restaurado e [atLeast] (o
  /// maior HLC dos registros), para o relógio nunca voltar (DECISIONS D-28).
  ///
  /// Com [machine], grava também a impressão deste computador: o banco
  /// restaurado pode trazer a de outro PC, e a próxima abertura trocaria o
  /// `device_id` sem motivo.
  Future<DeviceIdentity> adopt(
    DeviceIdentity identity, {
    required DateTime now,
    String? atLeast,
    String? machine,
  }) {
    return _db.transaction(() async {
      if (machine != null) {
        await DeviceSettingsRepository(
          _db,
          wallClock: Clock.fixed(now),
        ).put(machineKey, jsonEncode(machine));
      }
      final restored = await _db.select(_db.devIdentity).get();
      var last = identity.lastHlc;
      for (final candidate in [
        for (final r in restored) Hlc.parse(r.lastHlc),
        if (atLeast != null) Hlc.parse(atLeast),
      ]) {
        if (candidate.millis > last.millis ||
            (candidate.millis == last.millis &&
                candidate.counter > last.counter)) {
          last = Hlc(candidate.millis, candidate.counter, identity.deviceId);
        }
      }
      await _db.delete(_db.devIdentity).go();
      await _db
          .into(_db.devIdentity)
          .insert(
            DevIdentityCompanion.insert(
              deviceId: identity.deviceId,
              deviceName: identity.deviceName,
              createdAt: formatInstant(now),
              lastHlc: last.toString(),
            ),
          );
      return DeviceIdentity(
        deviceId: identity.deviceId,
        deviceName: identity.deviceName,
        lastHlc: last,
      );
    });
  }

  /// Grava o último HLC. Chamado dentro da transação de cada escrita.
  Future<void> saveLastHlc(Hlc hlc) async {
    await (_db.update(_db.devIdentity)
          ..where((t) => t.deviceId.equals(hlc.deviceId)))
        .write(DevIdentityCompanion(lastHlc: Value(hlc.toString())));
  }
}
