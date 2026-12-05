import 'package:uuid/data.dart';
import 'package:uuid/uuid.dart';

/// Gera identificadores dos registros sincronizáveis: UUID v7 em texto
/// minúsculo com hífens (DECISIONS D-10).
///
/// O UUID v7 começa pelo instante em milissegundos, então ids criados depois
/// ordenam depois, o que ajuda os índices do SQLite. A identidade não
/// depende dessa ordem: quem ordena alterações é o HLC.
///
/// Os ids são monotônicos neste processo (DECISIONS D-65): dois ids no mesmo
/// milissegundo recebem instantes crescentes. Operações do mesmo dia e do
/// mesmo grupo de tipo são processadas na ordem dos ids
/// (`Operation.chronological`), e a importação grava muitas de uma vez.
class IdGenerator {
  const IdGenerator();

  static const _uuid = Uuid();
  static int _lastMs = 0;

  String newId() {
    final now = DateTime.timestamp().millisecondsSinceEpoch;
    _lastMs = now > _lastMs ? now : _lastMs + 1;
    return _uuid.v7(config: V7Options(_lastMs, null));
  }

  static final _v7Pattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  /// Indica se [id] é um UUID v7 no formato canônico do app.
  static bool isValid(String id) => _v7Pattern.hasMatch(id);
}
