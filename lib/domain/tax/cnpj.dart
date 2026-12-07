/// CNPJ: limpeza, validação dos dígitos verificadores e formatação
/// (DECISIONS D-74).
///
/// Aceita o CNPJ alfanumérico (IN RFB 2.229/2024): as 12 primeiras posições
/// podem ter letras maiúsculas e os 2 dígitos verificadores são numéricos.
/// Cada caractere vale o seu código ASCII menos 48 (dígitos 0 a 9, letras
/// A = 17 a Z = 42), com os mesmos pesos do módulo 11 do CNPJ numérico.
abstract final class Cnpj {
  static final _allowed = RegExp(r'^[0-9A-Z]{12}[0-9]{2}$');

  /// Tira pontos, barras, hífens e espaços e passa para maiúsculas.
  static String clean(String text) =>
      text.toUpperCase().replaceAll(RegExp(r'[\s./-]'), '');

  /// O texto é um CNPJ válido (com ou sem máscara).
  static bool isValid(String text) {
    final c = clean(text);
    if (!_allowed.hasMatch(c)) return false;
    if (RegExp(r'^(\d)\1{13}$').hasMatch(c)) return false;
    final first = _digit(c.substring(0, 12));
    final second = _digit('${c.substring(0, 12)}$first');
    return c[12] == '$first' && c[13] == '$second';
  }

  /// `12.345.678/0001-95`; devolve o texto limpo se não tiver 14 posições.
  static String format(String text) {
    final c = clean(text);
    if (c.length != 14) return c;
    return '${c.substring(0, 2)}.${c.substring(2, 5)}.${c.substring(5, 8)}/'
        '${c.substring(8, 12)}-${c.substring(12)}';
  }

  static int _digit(String base) {
    var sum = 0;
    var weight = base.length - 7;
    for (final unit in base.codeUnits) {
      sum += (unit - 48) * weight;
      weight = weight == 2 ? 9 : weight - 1;
    }
    final rest = sum % 11;
    return rest < 2 ? 0 : 11 - rest;
  }
}
