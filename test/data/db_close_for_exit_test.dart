import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/data/db/app_database.dart';
import 'package:path/path.dart' as p;

/// O "Atualizar agora" da 1.9.0 ficou parado porque `close()` do Drift
/// espera os ouvintes das consultas observadas, e uma assinatura pausada
/// (tela invisível, no Riverpod) nunca recebe o fim (DECISIONS D-83).
void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('patrion_close'));
  tearDown(() => dir.deleteSync(recursive: true));

  Future<(AppDatabase, StreamSubscription<Object?>)> pausedWatcher() async {
    final db = AppDatabase.open(p.join(dir.path, 'patrion.db'));
    await db.customSelect('select 1').get();
    // Quem chama cancela no fim.
    // ignore: cancel_subscriptions
    final sub = db.select(db.devProviderState).watch().listen((_) {});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    sub.pause();
    return (db, sub);
  }

  test('close() do Drift não termina com uma consulta observada pausada '
      '(a causa do travamento)', () async {
    final (db, sub) = await pausedWatcher();
    final closed = await db
        .close()
        .then((_) => true)
        .timeout(const Duration(seconds: 2), onTimeout: () => false);
    expect(closed, isFalse);
    await db.executor.close();
    await sub.cancel();
  });

  test('closeForExit fecha o arquivo mesmo assim, e rápido', () async {
    final (db, sub) = await pausedWatcher();
    final watch = Stopwatch()..start();
    expect(await db.closeForExit(), isTrue);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    // O arquivo ficou livre: dá para renomear (no Windows, um arquivo aberto
    // não muda de nome).
    File(p.join(dir.path, 'patrion.db')).renameSync(p.join(dir.path, 'x.db'));
    await sub.cancel();
  });
}
