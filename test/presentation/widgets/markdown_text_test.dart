import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrion/presentation/widgets/markdown_text.dart';

/// Notas no formato do `release_notes.ps1` (CHANGELOG + modelo da Release).
const _notes = '''
# Patrion 1.9.0

Lançada em 2026-12-08.

Correções da revisão (`docs/REVISAO.md`).

## Adicionado

- Tela **Imposto (IR)**, um auxílio:
  - **Bens e Direitos** em 31/12, com o
    código do programa.
  - Exportação em *CSV* e [PDF](https://exemplo.com).
1. Primeiro passo
2. Segundo passo

---

## Requisitos do sistema

- Windows 10 ou 11.

| Arquivo | Para quê |
|---|---|
| `Patrion-instalador.exe` | Instalador |
''';

void main() {
  test('blocos: títulos, parágrafos, listas com recuo, numeradas, tabela', () {
    final blocks = Markdown.parse(_notes);
    final headings = blocks.whereType<MdHeading>().toList();
    expect(headings.map((h) => (h.level, h.text)), [
      (1, 'Patrion 1.9.0'),
      (2, 'Adicionado'),
      (2, 'Requisitos do sistema'),
    ]);
    final items = blocks.whereType<MdListItem>().toList();
    expect(items[0].depth, 0);
    expect(items[1].depth, 1);
    // Linha quebrada no arquivo continua o mesmo item.
    expect(
      items[1].text,
      '**Bens e Direitos** em 31/12, com o código do '
      'programa.',
    );
    expect(items[3].marker, '1.');
    expect(blocks.whereType<MdRule>(), hasLength(1));
    final table = blocks.whereType<MdTable>().single;
    expect(table.rows, [
      ['Arquivo', 'Para quê'],
      ['`Patrion-instalador.exe`', 'Instalador'],
    ]);
  });

  test('texto puro: nenhum sinal do Markdown aparece', () {
    final plain = Markdown.plain(_notes);
    for (final mark in ['#', '**', '`', '](', '|---']) {
      expect(plain, isNot(contains(mark)), reason: mark);
    }
    expect(plain, contains('• Tela Imposto (IR), um auxílio:'));
    expect(plain, contains('Exportação em CSV e PDF.'));
  });

  test('estilos dentro do texto', () {
    final spans = Markdown.inline(r'a **b** `c` *d* [e](f) 2 * 3 dev_x \*');
    expect(spans.map((s) => s.text).join(), 'a b c d e 2 * 3 dev_x *');
    expect(spans.firstWhere((s) => s.text == 'b').bold, isTrue);
    expect(spans.firstWhere((s) => s.text == 'c').code, isTrue);
    expect(spans.firstWhere((s) => s.text == 'd').italic, isTrue);
  });

  test('novidades: sem o título da versão nem as seções fixas do modelo', () {
    final h = Markdown.releaseHighlights(_notes);
    expect(h, startsWith('Correções da revisão'));
    expect(h, contains('## Adicionado'));
    expect(h, isNot(contains('Patrion 1.9.0')));
    expect(h, isNot(contains('Lançada em')));
    expect(h, isNot(contains('Requisitos')));
    expect(h, isNot(contains('Arquivo')));
  });

  testWidgets('MarkdownText desenha sem "##" nem "**"', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: MarkdownText(_notes)),
        ),
      ),
    );
    expect(find.text('Adicionado'), findsOneWidget);
    expect(find.textContaining('##'), findsNothing);
    expect(find.textContaining('**'), findsNothing);
    expect(find.textContaining('Tela Imposto (IR)'), findsOneWidget);
    expect(find.byType(Table), findsOneWidget);
  });
}
