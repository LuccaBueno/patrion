import 'package:decimal/decimal.dart';

import '../../core/time/local_date.dart';
import '../portfolio/entities.dart';

/// Linhas de uma planilha: o texto de cada célula (nulo se vazia).
class SheetRows {
  const SheetRows(this.name, this.rows);

  final String name;
  final List<List<String?>> rows;
}

/// Extratos da Área do Investidor da B3 (SPEC §17.1).
enum B3StatementKind {
  trades('Negociação'),
  movements('Movimentação'),
  position('Posição');

  const B3StatementKind(this.label);

  final String label;
}

/// Origem de um lançamento no arquivo, para a prévia.
class B3Source {
  const B3Source(this.file, this.fileIndex, this.sheet, this.row);

  final String file;
  final int fileIndex;
  final String sheet;

  /// Linha na planilha, a partir de 1 (como no Excel).
  final int row;

  @override
  String toString() => '$file, linha $row';
}

/// Linha do extrato de Negociação.
class B3Trade {
  const B3Trade({
    required this.source,
    required this.date,
    required this.isBuy,
    required this.market,
    required this.institution,
    required this.code,
    required this.quantity,
    required this.price,
    required this.value,
  });

  final B3Source source;
  final LocalDate date;
  final bool isBuy;
  final String market;
  final String institution;

  /// Código como veio (com o "F" do fracionário).
  final String code;
  final Decimal quantity;
  final Decimal price;
  final Decimal? value;
}

/// Linha do extrato de Movimentação.
class B3Movement {
  const B3Movement({
    required this.source,
    required this.date,
    required this.isCredit,
    required this.kind,
    required this.product,
    required this.institution,
    this.quantity,
    this.unitPrice,
    this.value,
  });

  final B3Source source;
  final LocalDate date;
  final bool isCredit;

  /// Texto da coluna "Movimentação", como veio.
  final String kind;
  final String product;
  final String institution;
  final Decimal? quantity;
  final Decimal? unitPrice;
  final Decimal? value;
}

/// Linha do extrato de Posição.
class B3PositionLine {
  const B3PositionLine({
    required this.source,
    required this.code,
    required this.product,
    required this.institution,
    required this.quantity,
  });

  final B3Source source;
  final String code;
  final String product;
  final String institution;
  final Decimal quantity;

  /// Aba da planilha ("Acoes", "Fundo de Investimento", "ETF", "BDR"…).
  String get sheet => source.sheet;
}

/// Um arquivo lido.
class B3Statement {
  B3Statement({
    required this.file,
    required this.kind,
    this.trades = const [],
    this.movements = const [],
    this.positions = const [],
    this.rowErrors = const [],
    this.referenceDate,
  });

  final String file;
  final B3StatementKind kind;
  final List<B3Trade> trades;
  final List<B3Movement> movements;
  final List<B3PositionLine> positions;

  /// Linhas que não puderam ser lidas (data ou número inválido).
  final List<B3RowError> rowErrors;

  /// Data da Posição, tirada do nome do arquivo (`posicao-2026-11-13.xlsx`).
  final LocalDate? referenceDate;
}

/// Linha que não pôde ser lida.
class B3RowError {
  const B3RowError(this.source, this.reason);

  final B3Source source;
  final String reason;
}

/// Lê as planilhas dos extratos da B3: reconhece o tipo pelo cabeçalho e
/// converte as células (datas, números com vírgula ou do Excel).
///
/// Não guarda nem registra nenhum valor: só devolve os lançamentos.
abstract final class B3StatementParser {
  static const _trades = {
    'date': 'data do negocio',
    'side': 'tipo de movimentacao',
    'market': 'mercado',
    'institution': 'instituicao',
    'code': 'codigo de negociacao',
    'quantity': 'quantidade',
    'price': 'preco',
    'value': 'valor',
  };

  static const _movements = {
    'io': 'entrada saida',
    'date': 'data',
    'kind': 'movimentacao',
    'product': 'produto',
    'institution': 'instituicao',
    'quantity': 'quantidade',
    'price': 'preco unitario',
    'value': 'valor da operacao',
  };

  static const _position = {
    'product': 'produto',
    'institution': 'instituicao',
    'code': 'codigo de negociacao',
    'quantity': 'quantidade',
  };

  /// Lê o arquivo [file] (nome, para a prévia), o [fileIndex]-ésimo da
  /// importação. Nulo se nenhuma aba tiver o cabeçalho de um extrato.
  static B3Statement? parse(
    String file,
    int fileIndex,
    List<SheetRows> sheets,
  ) {
    final trades = <B3Trade>[];
    final movements = <B3Movement>[];
    final positions = <B3PositionLine>[];
    final errors = <B3RowError>[];
    B3StatementKind? kind;
    for (final sheet in sheets) {
      final found = _header(sheet.rows);
      if (found == null) continue;
      final (headerRow, sheetKind, cols) = found;
      if (kind != null && kind != sheetKind) continue;
      kind = sheetKind;
      for (var r = headerRow + 1; r < sheet.rows.length; r++) {
        final row = sheet.rows[r];
        String? cell(String key) {
          final i = cols[key];
          if (i == null || i >= row.length) return null;
          final v = row[i]?.trim();
          return v == null || v.isEmpty ? null : v;
        }

        if (row.every((c) => c == null || c.trim().isEmpty)) continue;
        final source = B3Source(file, fileIndex, sheet.name, r + 1);
        try {
          switch (sheetKind) {
            case B3StatementKind.trades:
              final t = _trade(source, cell);
              if (t != null) trades.add(t);
            case B3StatementKind.movements:
              final m = _movement(source, cell);
              if (m != null) movements.add(m);
            case B3StatementKind.position:
              final p = _positionLine(source, cell);
              if (p != null) positions.add(p);
          }
        } on FormatException catch (e) {
          errors.add(B3RowError(source, e.message));
        }
      }
    }
    if (kind == null) return null;
    return B3Statement(
      file: file,
      kind: kind,
      trades: trades,
      movements: movements,
      positions: positions,
      rowErrors: errors,
      referenceDate: kind == B3StatementKind.position
          ? dateInFileName(file)
          : null,
    );
  }

  static (int, B3StatementKind, Map<String, int>)? _header(
    List<List<String?>> rows,
  ) {
    for (var r = 0; r < rows.length && r < 20; r++) {
      final names = <String, int>{};
      for (var c = 0; c < rows[r].length; c++) {
        final v = rows[r][c];
        if (v != null) names.putIfAbsent(headerKey(v), () => c);
      }
      Map<String, int>? match(Map<String, String> spec, Set<String> needed) {
        final cols = <String, int>{
          for (final e in spec.entries)
            if (names.containsKey(e.value)) e.key: names[e.value]!,
        };
        return cols.keys.toSet().containsAll(needed) ? cols : null;
      }

      final t = match(_trades, {'date', 'side', 'code', 'quantity', 'price'});
      if (t != null) return (r, B3StatementKind.trades, t);
      final m = match(_movements, {'io', 'date', 'kind', 'product'});
      if (m != null) return (r, B3StatementKind.movements, m);
      final p = match(_position, {'code', 'quantity', 'institution'});
      if (p != null) return (r, B3StatementKind.position, p);
    }
    return null;
  }

  static B3Trade? _trade(B3Source source, String? Function(String) cell) {
    final dateText = cell('date');
    final code = cell('code');
    // Linhas de total ou rodapé: sem data e sem código.
    if (dateText == null && code == null) return null;
    final side = headerKey(cell('side') ?? '');
    final isBuy = side.contains('compra');
    if (!isBuy && !side.contains('venda')) {
      throw FormatException(
        'tipo de movimentação desconhecido: "${cell('side') ?? ''}"',
      );
    }
    return B3Trade(
      source: source,
      date: _required(parseDate(dateText), 'data inválida'),
      isBuy: isBuy,
      market: cell('market') ?? '',
      institution: cell('institution') ?? '',
      code: (code ?? '').toUpperCase(),
      quantity: _required(parseDecimal(cell('quantity')), 'quantidade'),
      price: _required(parseDecimal(cell('price')), 'preço'),
      value: parseDecimal(cell('value')),
    );
  }

  static B3Movement? _movement(B3Source source, String? Function(String) cell) {
    final dateText = cell('date');
    final kind = cell('kind');
    if (dateText == null && kind == null) return null;
    final io = headerKey(cell('io') ?? '');
    final isCredit = io.startsWith('credito') || io.startsWith('entrada');
    if (!isCredit && !io.startsWith('debito') && !io.startsWith('saida')) {
      throw FormatException('entrada/saída desconhecida: "${cell('io')}"');
    }
    return B3Movement(
      source: source,
      date: _required(parseDate(dateText), 'data inválida'),
      isCredit: isCredit,
      kind: kind ?? '',
      product: cell('product') ?? '',
      institution: cell('institution') ?? '',
      quantity: parseDecimal(cell('quantity')),
      unitPrice: parseDecimal(cell('price')),
      value: parseDecimal(cell('value')),
    );
  }

  static B3PositionLine? _positionLine(
    B3Source source,
    String? Function(String) cell,
  ) {
    final code = cell('code');
    // Total da aba, renda fixa e Tesouro: sem código de negociação.
    if (code == null) return null;
    final quantity = parseDecimal(cell('quantity'));
    if (quantity == null) return null;
    return B3PositionLine(
      source: source,
      code: code.toUpperCase(),
      product: cell('product') ?? '',
      institution: cell('institution') ?? '',
      quantity: quantity,
    );
  }

  static T _required<T>(T? value, String what) {
    if (value == null) throw FormatException(what);
    return value;
  }

  /// Nome de coluna ou texto comparável: sem acentos, minúsculo e só com
  /// letras, dígitos e espaços simples.
  static String headerKey(String text) =>
      normalizeNameKey(text).replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

  /// Número da planilha: o texto do Excel ("1234.5", "1E-3") ou o formato
  /// brasileiro ("R$ 1.234,56"). "-" e vazio são nulos. Resíduos de ponto
  /// flutuante do Excel (25.629999999999999) são arredondados em 10 casas
  /// (DECISIONS D-65).
  static Decimal? parseDecimal(String? text) {
    if (text == null) return null;
    var t = text.replaceAll('R\$', '').replaceAll(RegExp(r'\s'), '');
    if (t.isEmpty || t == '-') return null;
    if (t.contains(',')) t = t.replaceAll('.', '').replaceAll(',', '.');
    final Decimal value;
    try {
      value = Decimal.parse(t);
    } on FormatException {
      throw FormatException('número inválido: "$text"');
    }
    return value.scale > 10 ? value.round(scale: 10) : value;
  }

  /// Data "dd/mm/aaaa", "aaaa-mm-dd" ou número de série do Excel.
  static LocalDate? parseDate(String? text) {
    if (text == null) return null;
    final t = text.trim();
    final br = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(t);
    if (br != null) {
      return _date(int.parse(br[3]!), int.parse(br[2]!), int.parse(br[1]!));
    }
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(t);
    if (iso != null) {
      return _date(int.parse(iso[1]!), int.parse(iso[2]!), int.parse(iso[3]!));
    }
    // A parte inteira é o dia; a fração, a hora (ignorada).
    final whole = RegExp(r'^(\d+)(\.\d+)?$').firstMatch(t);
    final serial = whole == null ? null : int.parse(whole[1]!);
    // Série do Excel (sistema 1900): 1 = 01/01/1900, com o falso 29/02/1900.
    if (serial != null && serial >= 1 && serial < 100000) {
      final d = DateTime.utc(1899, 12, 30).add(Duration(days: serial));
      return LocalDate(d.year, d.month, d.day);
    }
    return null;
  }

  static LocalDate? _date(int y, int m, int d) {
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final dt = DateTime.utc(y, m, d);
    if (dt.month != m) return null;
    return LocalDate(y, m, d);
  }

  /// Data no nome do arquivo (`posicao-2026-11-13.xlsx`).
  static LocalDate? dateInFileName(String file) {
    final m = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(file);
    if (m == null) return null;
    return _date(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }

  static final _b3Ticker = RegExp(r'^[A-Z]{4}\d{1,2}$');

  /// Código de negociação da B3 ("BBAS3"); nulo se não tiver a forma de
  /// ação, FII, ETF ou BDR. Tira o "F" do mercado fracionário.
  static String? ticker(String code) {
    var c = code.trim().toUpperCase();
    if (c.endsWith('F') && _b3Ticker.hasMatch(c.substring(0, c.length - 1))) {
      c = c.substring(0, c.length - 1);
    }
    return _b3Ticker.hasMatch(c) ? c : null;
  }

  /// Código no "Produto" da Movimentação ("BBAS3 - BANCO DO BRASIL S/A").
  static String? tickerOfProduct(String product) {
    final i = product.indexOf(' - ');
    return ticker(i < 0 ? product : product.substring(0, i));
  }

  /// Nome no "Produto" ("BANCO DO BRASIL S/A"); o próprio texto se não
  /// houver separador.
  static String nameOfProduct(String product) {
    final i = product.indexOf(' - ');
    return (i < 0 ? product : product.substring(i + 3)).trim();
  }
}
