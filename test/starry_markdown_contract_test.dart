import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

Widget host(Widget child, {double width = 480, bool dark = false}) {
  final base = dark ? AppTheme.dark() : AppTheme.light();
  return MaterialApp(
    theme: base.copyWith(
      extensions: [
        ...base.extensions.values,
        StarryApplicationTokens.from(
          base.extension<StarryTokens>()!,
          base.brightness,
        ),
      ],
    ),
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

Finder richText(String value) => find.byWidgetPredicate(
  (widget) => widget is RichText && widget.text.toPlainText() == value,
);

void main() {
  test(
    'the shared interpretation retains exact top-level offsets and indent-only code',
    () {
      const source = '    file  \r\n\r\n**bold**';
      final doc = StarryMarkdownDocument.parse(source);
      expect(doc.source, source);
      expect(doc.hasBlockLayout, true);
      expect(doc.hasMarkdown, true);
      expect(doc.sourceBlocks.first.start, 0);
      expect(
        source.substring(
          doc.sourceBlocks.first.start,
          doc.sourceBlocks.first.end,
        ),
        '    file  \r\n',
      );
      expect(doc.sourceBlocks.last.start, source.indexOf('**'));
      expect(
        StarryMarkdownDocument.parse('a plain sentence').hasMarkdown,
        false,
      );
    },
  );

  const path =
      r'D:\Starry-AI\starry_ui\lib\src\markdown\a_very_long_filename.txt';
  for (final dark in [false, true]) {
    testWidgets(
      'inline code wraps by real line boxes without adding text, dark=$dark',
      (tester) async {
        const base = 'See $path.';
        final doc = StarryMarkdownDocument.parse('See \x60$path\x60.');
        await tester.pumpWidget(
          host(StarryMarkdown(document: doc), dark: dark, width: 155),
        );
        final paragraph = tester.renderObject<RenderParagraph>(richText(base));
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: 4, extentOffset: 4 + path.length),
        );
        expect(boxes.map((box) => box.top).toSet().length, greaterThan(1));
        expect(paragraph.text.toPlainText(), base);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'fenced and indented sections share a card; copy preserves LF, CRLF and terminal spaces',
    (tester) async {
      const fenced = 'def f():  \r\n    return "x"\r\n';
      final source =
          'Before\n\n\x60\x60\x60python\r\n$fenced\x60\x60\x60\r\n\nAfter\n\n    indented  ';
      final doc = StarryMarkdownDocument.parse(source);
      final copied = <String>[];
      final sections = <bool>[];
      await tester.pumpWidget(
        host(
          StarryMarkdown(
            document: doc,
            onCopyCode: (source) async => copied.add(source),
            layout: (context, parts) {
              sections.addAll(parts.map((e) => e.independent));
              return Column(children: parts.map((e) => e.child).toList());
            },
          ),
          width: 230,
        ),
      );
      expect(sections, [false, true, false, true]);
      final cards = find.byType(StarryCodeBlock);
      expect(cards, findsNWidgets(2));
      final first = tester.widget<StarryCodeBlock>(cards.first);
      final second = tester.widget<StarryCodeBlock>(cards.last);
      expect(first.language, 'python');
      expect(second.language, isNull);
      expect(second.code, 'indented  ');
      final wrap = find.byTooltip('Turn off line wrapping').first;
      await tester.tap(wrap);
      await tester.pump();
      expect(find.byTooltip('Wrap lines'), findsOneWidget);
      await tester.tap(find.byTooltip('Copy code').first);
      await tester.pumpAndSettle();
      expect(copied, [fenced]);
      expect(find.byTooltip('Copied'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HTML/details, shortcode, footnote and inline formula remain literal',
    (tester) async {
      const source =
          '> [!NOTE] :sparkles: [^x] \$E=mc^2\$\n\n[^x]: footnote\n\n'
          '<details>\n<summary>One</summary>\n**literal**\n</details>';
      final doc = StarryMarkdownDocument.parse(source);
      await tester.pumpWidget(host(StarryMarkdown(document: doc)));
      expect(richText('[!NOTE] :sparkles: [^x] \$E=mc^2\$'), findsOneWidget);
      expect(richText('[^x]: footnote'), findsOneWidget);
      expect(
        richText('<details>\n<summary>One</summary>\n**literal**\n</details>'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a Markdown image cannot ask for I/O before its own Load click', (
    tester,
  ) async {
    final doc = StarryMarkdownDocument.parse(
      '![one](https://images.invalid/a.png#120x80)\n\n'
      '![two](https://images.invalid/a.png#60x40)',
    );
    final loads = <String>[];
    await tester.pumpWidget(
      host(
        StarryMarkdown(
          document: doc,
          onLoadExternalImage: (context, image) async {
            loads.add(image.source);
            expect(image.width, 120);
            expect(image.height, 80);
            return const ColoredBox(
              color: Colors.black,
              child: SizedBox.expand(),
            );
          },
        ),
      ),
    );
    expect(loads, isEmpty);
    expect(find.text('Unverified image'), findsNWidgets(2));
    await tester.tap(find.text('Load image').first);
    await tester.pumpAndSettle();
    expect(loads, ['https://images.invalid/a.png']);
    expect(find.text('Unverified image'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
