import 'package:flutter/material.dart';

/// Markdown simples das notas de versão (M-14; DECISIONS D-80).
///
/// Cobre o que o `CHANGELOG.md` e o modelo das Releases usam: títulos
/// (`#` a `####`), parágrafos, listas com `-`, `*` ou `1.` (com recuo),
/// tabelas, linha horizontal e, dentro do texto, `**negrito**`, `*itálico*`,
/// `` `código` `` e `[texto](link)` (mostra só o texto). Nenhum `#`, `**` ou
/// `|` aparece na tela. HTML e imagens não são interpretados.
sealed class MdBlock {
  const MdBlock();
}

class MdHeading extends MdBlock {
  const MdHeading(this.level, this.text);

  final int level;
  final String text;
}

class MdParagraph extends MdBlock {
  const MdParagraph(this.text);

  final String text;
}

class MdListItem extends MdBlock {
  const MdListItem(this.text, {this.depth = 0, this.marker = '•'});

  final String text;
  final int depth;

  /// `•` ou o número (`1.`).
  final String marker;
}

class MdTable extends MdBlock {
  const MdTable(this.rows);

  /// A primeira linha é o cabeçalho.
  final List<List<String>> rows;
}

class MdRule extends MdBlock {
  const MdRule();
}

/// Trecho de texto com o estilo.
class MdSpan {
  const MdSpan(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.code = false,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool code;
}

abstract final class Markdown {
  static final _heading = RegExp(r'^(#{1,6})\s+(.*?)\s*#*\s*$');
  static final _bullet = RegExp(r'^(\s*)[-*+]\s+(.*)$');
  static final _numbered = RegExp(r'^(\s*)(\d+)[.)]\s+(.*)$');
  static final _rule = RegExp(r'^\s*([-*_])(\s*\1){2,}\s*$');
  static final _tableSeparator = RegExp(r'^\s*\|?[\s:|-]+\|?\s*$');

  static List<MdBlock> parse(String source) {
    final blocks = <MdBlock>[];
    final paragraph = <String>[];
    List<List<String>>? table;
    MdListItem? item;

    void flush() {
      if (paragraph.isNotEmpty) {
        blocks.add(MdParagraph(paragraph.join(' ')));
        paragraph.clear();
      }
      if (item != null) {
        blocks.add(item!);
        item = null;
      }
      if (table != null) {
        blocks.add(MdTable(table!));
        table = null;
      }
    }

    final text = source.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
    for (final raw in text.split(RegExp(r'\r?\n'))) {
      final line = raw.replaceAll('\t', '    ');
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        flush();
        continue;
      }
      if (trimmed.startsWith('|')) {
        if (table == null) flush();
        if (_tableSeparator.hasMatch(trimmed) && trimmed.contains('-')) {
          continue;
        }
        (table ??= []).add(_cells(trimmed));
        continue;
      }
      if (table != null) flush();
      if (_rule.hasMatch(trimmed)) {
        flush();
        blocks.add(const MdRule());
        continue;
      }
      final h = _heading.firstMatch(trimmed);
      if (h != null && !line.startsWith('    ')) {
        flush();
        blocks.add(MdHeading(h.group(1)!.length, h.group(2)!));
        continue;
      }
      final b = _bullet.firstMatch(line);
      final n = b == null ? _numbered.firstMatch(line) : null;
      if (b != null || n != null) {
        flush();
        final indent = (b ?? n)!.group(1)!.length;
        item = MdListItem(
          b != null ? b.group(2)! : n!.group(3)!,
          depth: indent ~/ 2,
          marker: b != null ? '•' : '${n!.group(2)}.',
        );
        continue;
      }
      if (item != null) {
        // Continuação da linha do item (texto quebrado no arquivo).
        item = MdListItem(
          '${item!.text} $trimmed',
          depth: item!.depth,
          marker: item!.marker,
        );
        continue;
      }
      paragraph.add(trimmed);
    }
    flush();
    return blocks;
  }

  static List<String> _cells(String row) {
    var s = row.trim();
    if (s.startsWith('|')) s = s.substring(1);
    if (s.endsWith('|')) s = s.substring(0, s.length - 1);
    return [for (final c in s.split('|')) c.trim()];
  }

  static final _inline = RegExp(
    r'(\*\*(.+?)\*\*)|(__(.+?)__)|(`([^`]+)`)|(\[([^\]]+)\]\(([^)\s]+)\))'
    r'|((?<![\w*])\*(?!\s)([^*]+?)(?<!\s)\*(?![\w*]))',
  );

  /// Texto com o estilo de cada trecho, sem os sinais do Markdown.
  static List<MdSpan> inline(String text, {bool bold = false}) {
    final spans = <MdSpan>[];
    var at = 0;
    for (final m in _inline.allMatches(text)) {
      if (m.start > at) {
        spans.add(MdSpan(_unescape(text.substring(at, m.start)), bold: bold));
      }
      if (m.group(2) != null || m.group(4) != null) {
        spans.addAll(inline(m.group(2) ?? m.group(4)!, bold: true));
      } else if (m.group(6) != null) {
        spans.add(MdSpan(m.group(6)!, code: true, bold: bold));
      } else if (m.group(8) != null) {
        spans.addAll(inline(m.group(8)!, bold: bold));
      } else if (m.group(11) != null) {
        spans.add(MdSpan(_unescape(m.group(11)!), italic: true, bold: bold));
      }
      at = m.end;
    }
    if (at < text.length) {
      spans.add(MdSpan(_unescape(text.substring(at)), bold: bold));
    }
    return spans;
  }

  static String _unescape(String s) =>
      s.replaceAllMapped(RegExp(r'\\([\\`*_{}\[\]()#+\-.!|])'), (m) => m[1]!);

  /// Texto puro, sem formatação (para testes e leitores de tela).
  static String plain(String source) => [
    for (final block in parse(source))
      switch (block) {
        MdHeading(:final text) || MdParagraph(:final text) => _plain(text),
        MdListItem(:final text, :final marker) => '$marker ${_plain(text)}',
        MdTable(:final rows) => [
          for (final r in rows) r.map(_plain).join(' | '),
        ].join('\n'),
        MdRule() => '',
      },
  ].join('\n');

  static String _plain(String text) => inline(text).map((s) => s.text).join();

  /// As novidades de uma versão: tira o título com o nome da versão e as
  /// seções fixas do modelo das Releases (requisitos, arquivos, instalação…).
  static String releaseHighlights(String notes) {
    const fixed = [
      'requisitos do sistema',
      'arquivos',
      'instalação',
      'atualização',
      'verificação',
      'conferir o download',
    ];
    final out = <String>[];
    for (final line in notes.split(RegExp(r'\r?\n'))) {
      final h = _heading.firstMatch(line.trim());
      if (h != null) {
        final title = h.group(2)!.toLowerCase();
        if (h.group(1)!.length <= 2 && fixed.any(title.startsWith)) break;
        if (h.group(1)!.length == 1) continue;
      }
      if (line.trim().startsWith('Lançada em ')) continue;
      out.add(line);
    }
    return out.join('\n').trim();
  }
}

/// Mostra Markdown formatado (selecionável).
class MarkdownText extends StatelessWidget {
  const MarkdownText(this.source, {this.style, super.key});

  final String source;

  /// Estilo do texto comum (padrão: `bodySmall`).
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = style ?? theme.textTheme.bodySmall ?? const TextStyle();
    final blocks = Markdown.parse(source);
    return SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, block) in blocks.indexed)
            Padding(
              padding: EdgeInsets.only(
                top: i == 0
                    ? 0
                    : switch (block) {
                        MdHeading() => 12,
                        MdListItem() => 2,
                        _ => 8,
                      },
              ),
              child: _block(context, block, base),
            ),
        ],
      ),
    );
  }

  Widget _block(BuildContext context, MdBlock block, TextStyle base) {
    final theme = Theme.of(context);
    switch (block) {
      case MdHeading(:final level, :final text):
        final style = switch (level) {
          1 => theme.textTheme.titleMedium,
          2 => theme.textTheme.titleSmall,
          _ => base.copyWith(fontWeight: FontWeight.w600),
        };
        return Text.rich(_spans(text, style ?? base), style: style);
      case MdParagraph(:final text):
        return Text.rich(_spans(text, base), style: base);
      case MdListItem(:final text, :final depth, :final marker):
        return Padding(
          padding: EdgeInsets.only(left: 4.0 + depth * 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: marker == '•' ? 14 : 22,
                child: Text(depth > 0 && marker == '•' ? '◦' : marker),
              ),
              Expanded(child: Text.rich(_spans(text, base), style: base)),
            ],
          ),
        );
      case MdTable(:final rows):
        final columns = rows.fold(0, (n, r) => r.length > n ? r.length : n);
        return Table(
          defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
          border: TableBorder.all(color: theme.colorScheme.outlineVariant),
          children: [
            for (final (i, row) in rows.indexed)
              TableRow(
                children: [
                  for (var c = 0; c < columns; c++)
                    Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text.rich(
                        _spans(
                          c < row.length ? row[c] : '',
                          i == 0
                              ? base.copyWith(fontWeight: FontWeight.w600)
                              : base,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        );
      case MdRule():
        return const Divider(height: 8);
    }
  }

  TextSpan _spans(String text, TextStyle base) => TextSpan(
    children: [
      for (final s in Markdown.inline(text))
        TextSpan(
          text: s.text,
          style: base.copyWith(
            fontWeight: s.bold ? FontWeight.w600 : null,
            fontStyle: s.italic ? FontStyle.italic : null,
            fontFamily: s.code ? 'Consolas' : null,
            fontFamilyFallback: s.code ? const ['monospace'] : null,
          ),
        ),
    ],
  );
}
