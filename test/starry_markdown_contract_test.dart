import 'dart:ui' show BoxHeightStyle, PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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
      r'D:\Starry-AI\starry_ui\lib\src\markdown\0123456789abcdef_0123456789abcdef0123456789.md';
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
    'preferred identifier wrap copies the unsplit source with Ctrl+A/C',
    (tester) async {
      const path =
          r'Z:\checkout\feature-boundary-0123456789abcdef\out\other_file_name_without_spaces_0123456789abcdef0123456789.txt';
      const body = 'Path: $path; end.';
      final doc = StarryMarkdownDocument.parse('Path: \x60$path\x60; end.');
      final copied = <String>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        host(
          StarryMarkdown(document: doc, profile: StarryMarkdownProfile.chat),
          width: 515,
        ),
      );
      final finder = richText(body);
      final render = tester.renderObject<RenderParagraph>(finder);
      final visual = render.text.toPlainText(includeSemanticsLabels: false);
      expect(
        visual.replaceAll(' ', ''),
        startsWith('Path: Z:\\checkout\\feature-boundary-\n'),
      );
      expect(visual, contains(' \n '));
      expect(visual, contains('.txt ; end.'));
      expect(render.text.toPlainText(), body);
      final start = visual.indexOf('boundary');
      final end = visual.indexOf('abcdef') + 3;
      Offset at(int offset) => render.localToGlobal(
        render.getOffsetForCaret(TextPosition(offset: offset), Rect.zero) +
            const Offset(0, 8),
      );

      Future<void> copyWithKeyboard({bool selectAll = false}) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        if (selectAll) await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pump();
      }

      await tester.tap(finder);
      await copyWithKeyboard(selectAll: true);
      expect(copied.single, body);
      await tester.dragFrom(
        at(start),
        at(end) - at(start),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await copyWithKeyboard();
      expect(copied.last, 'boundary-0123456789abc');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'chat list lanes center bullets and align checks to their first lines',
    (tester) async {
      final doc = StarryMarkdownDocument.parse(
        '- Alpha outer\n  - Beta child\n- Gamma outer\n\n'
        '1. Ordered outer\n2. Second outer\n   1. Numbered child\n\n'
        '- [x] Completed\n- [ ] Waiting',
      );
      await tester.pumpWidget(
        host(
          StarryMarkdown(document: doc, profile: StarryMarkdownProfile.chat),
          width: 380,
        ),
      );
      final bullets = find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).shape == BoxShape.circle,
      );
      expect(bullets, findsNWidgets(3));
      expect(
        tester.getCenter(bullets.first).dx,
        tester.getCenter(bullets.last).dx,
      );
      expect(
        tester.getCenter(bullets.at(1)).dx,
        greaterThan(tester.getCenter(bullets.first).dx),
      );
      final numbered = tester.getTopLeft(richText('Numbered child'));
      final ordered = tester.getTopLeft(richText('Ordered outer'));
      expect(numbered.dx - ordered.dx, greaterThan(24));
      final boxes = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.checked != null,
      );
      expect(boxes, findsNWidgets(2));
      expect(tester.getCenter(boxes.first).dx, tester.getCenter(boxes.last).dx);
      for (final (row, label) in [
        (boxes.first, 'Completed'),
        (boxes.last, 'Waiting'),
      ]) {
        final visibleBox = find
            .descendant(of: row, matching: find.byType(DecoratedBox))
            .first;
        final actual = tester.renderObject<RenderParagraph>(richText(label));
        final glyphs = actual
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: label.length),
            )
            .first;
        final fontSize = actual.textScaler.scale(
          actual.text.style?.fontSize ?? 14,
        );
        final leading =
            actual.getFullHeightForCaret(const TextPosition(offset: 0)) -
            fontSize;
        final line =
            glyphs.toRect().center.dy + (leading > 0 ? leading / 6 : 0);
        expect(
          tester.getCenter(visibleBox).dy,
          closeTo(actual.localToGlobal(Offset(0, line)).dy, .05),
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [230.0, 510.0]) {
    testWidgets('one chip per code line at width $width', (tester) async {
      const code =
          r'D:\projects\staging-0123456789abcdef\another_file_name_without_spaces_0123456789abcdef.extension';
      // Mix a font fallback, an English descender, and punctuation that
      // must remain outside each chip's paint range.
      final doc = StarryMarkdownDocument.parse(
        '短：\x60短代码\x60、\x60World\x60。\n\nPath: \x60$code\x60; end.',
      );
      await tester.pumpWidget(
        host(
          StarryMarkdown(document: doc, profile: StarryMarkdownProfile.chat),
          width: width,
        ),
      );
      final short = tester.renderObject<RenderParagraph>(
        richText('短：短代码、World。'),
      );
      expect(short.parent as RenderBox, paintsExactlyCountTimes(#drawRRect, 2));
      final painted = <Rect>[];
      expect(
        short.parent as RenderBox,
        paints..everything((method, args) {
          if (method == #drawRRect) {
            painted.add((args.first as RRect).outerRect);
          }
          return true;
        }),
      );
      final shortVisual = short.text.toPlainText(includeSemanticsLabels: false);
      for (final (n, word, mark) in [(0, '短代码', '、'), (1, 'World', '。')]) {
        final offset = shortVisual.indexOf(word);
        final punct = shortVisual.indexOf(mark);
        final content = short
            .getBoxesForSelection(
              TextSelection(
                baseOffset: offset,
                extentOffset: offset + word.length,
              ),
            )
            .map((box) => box.toRect())
            .reduce((a, b) => a.expandToInclude(b));
        final stamp = short
            .getBoxesForSelection(
              TextSelection(baseOffset: punct, extentOffset: punct + 1),
            )
            .first;
        expect(painted[n].right, lessThan(stamp.left - 1));
        final before = content.left - painted[n].left;
        final after = painted[n].right - content.right;
        expect(before, greaterThan(1));
        expect(after, closeTo(before, .6));
      }
      final path = tester.renderObject<RenderParagraph>(
        richText('Path: $code; end.'),
      );
      final pathLayout = path.text.toPlainText(includeSemanticsLabels: false);
      final range = TextSelection(
        baseOffset: 'Path: '.length,
        extentOffset: pathLayout.indexOf('; end.'),
      );
      final lineCount = path
          .getBoxesForSelection(range, boxHeightStyle: BoxHeightStyle.max)
          .where((r) => r.left < r.right)
          .map((r) => (r.top, r.bottom))
          .toSet()
          .length;
      expect(lineCount, greaterThan(1));
      expect(
        path.parent as RenderBox,
        paintsExactlyCountTimes(#drawRRect, lineCount),
      );
      expect(path.text.toPlainText(), 'Path: $code; end.');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('links share the prose face and retain explicit bold and italic', (
    tester,
  ) async {
    const label = '同字 glyph';
    final d = StarryMarkdownDocument.parse(
      '左 $label [$label](https://example.invalid/same) 右 '
      '[**粗字**](https://example.invalid/bold) [*italic*](https://example.invalid/em)',
    );
    await tester.pumpWidget(
      host(
        StarryMarkdown(
          document: d,
          profile: StarryMarkdownProfile.chat,
          onLink: (_, _) {},
        ),
        width: 650,
      ),
    );
    final r = tester.renderObject<RenderParagraph>(
      richText('左 $label $label 右 粗字 italic'),
    );
    final runs = <TextSpan>[];
    r.text.visitChildren((span) {
      if (span is TextSpan && span.text != null) runs.add(span);
      return true;
    });
    final plain = runs.firstWhere(
      (s) => s.text!.contains(label) && s.recognizer == null,
    );
    final link = runs.firstWhere(
      (s) => s.text == label && s.recognizer != null,
    );
    final sl = link.style!, sp = plain.style!;
    expect(sl.copyWith(color: sp.color), sp);
    expect(sl.color, isNot(sp.color));
    final v = r.text.toPlainText(includeSemanticsLabels: false);
    final first = v.indexOf(label),
        second = v.indexOf(label, first + label.length);
    Rect measure(int offset) => r
        .getBoxesForSelection(
          TextSelection(
            baseOffset: offset,
            extentOffset: offset + label.length,
          ),
        )
        .map((box) => box.toRect())
        .reduce((a, b) => a.expandToInclude(b));
    expect(measure(second).top, measure(first).top);
    expect(measure(second).bottom, measure(first).bottom);
    expect(measure(second).width, closeTo(measure(first).width, .6));
    expect(
      runs.firstWhere((s) => s.text == '粗字').style!.fontWeight,
      FontWeight.w700,
    );
    expect(
      runs.firstWhere((s) => s.text == 'italic').style!.fontStyle,
      FontStyle.italic,
    );
  });

  testWidgets(
    'inline and table links draw an offset rule only under link fragments',
    (tester) async {
      const label = 'glyph and typographic paragraph 链接中英文';
      final doc = StarryMarkdownDocument.parse(
        'Lead [$label](https://example.invalid/body) tail.\n\n'
        '| Column | Value |\n| --- | --- |\n'
        '| [链接](https://example.invalid/table) | plain |',
      );
      final opened = <String>[];
      await tester.pumpWidget(
        host(
          StarryMarkdown(
            document: doc,
            profile: StarryMarkdownProfile.chat,
            onLink: (_, href) => opened.add(href),
          ),
          width: 268,
        ),
      );
      final paragraph = tester.renderObject<RenderParagraph>(
        richText('Lead $label tail.'),
      );
      final lineRange = TextSelection(
        baseOffset: 5,
        extentOffset: 5 + label.length,
      );
      final boxes = paragraph.getBoxesForSelection(lineRange);
      final draw = <(Offset, Offset, double)>[];
      expect(
        paragraph.parent as RenderBox,
        paints..everything((method, args) {
          if (method == #drawLine) {
            draw.add((
              args[0] as Offset,
              args[1] as Offset,
              (args[2] as Paint).strokeWidth,
            ));
          }
          return true;
        }),
      );
      expect(draw.length, greaterThan(1));
      for (final (a, b, stroke) in draw) {
        expect(stroke, 1);
        expect(a.dy, b.dy);
        expect(
          boxes.any(
            (box) => (box.left - a.dx).abs() < 1 && box.bottom + 1.4 <= a.dy,
          ),
          true,
        );
        expect(boxes.any((box) => (box.right - b.dx).abs() < 1), true);
      }
      final table = tester.renderObject<RenderParagraph>(richText('链接'));
      expect(table.parent as RenderBox, paintsExactlyCountTimes(#drawLine, 1));
      final tableGlyphs = table.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 2),
      );
      await tester.tapAt(
        table.localToGlobal(tableGlyphs.first.toRect().center),
      );
      expect(opened, ['https://example.invalid/table']);
      final clipboard = <String>[];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.tapAt(paragraph.localToGlobal(const Offset(2, 4)));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(clipboard.single, contains('Lead $label tail.'));
      expect(tester.takeException(), isNull);
    },
  );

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
          '<details> <summary>One</summary>\n**literal**\n</details>';
      final doc = StarryMarkdownDocument.parse(source);
      await tester.pumpWidget(host(StarryMarkdown(document: doc)));
      expect(richText('[!NOTE] :sparkles: [^x] \$E=mc^2\$'), findsOneWidget);
      expect(richText('[^x]: footnote'), findsOneWidget);
      expect(
        richText('<details> <summary>One</summary>\n**literal**\n</details>'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'chat code cards follow their own content; footnote label but not prose is literal',
    (tester) async {
      const text =
          '[^probe]: note **bold data** and \x60literal 0123456789\x60.\n\n'
          '\x60\x60\x60python\npath = "This is a longer line sizes this card"\n\x60\x60\x60\n\n'
          '\x60\x60\x60diff\n- brief\n+ somewhat wider line in this diff\n\x60\x60\x60\n\n'
          '    plain';
      final doc = StarryMarkdownDocument.parse(text);
      await tester.pumpWidget(
        host(
          StarryMarkdown(document: doc, profile: StarryMarkdownProfile.chat),
          width: 680,
        ),
      );
      expect(
        richText('[^probe]: note bold data and literal 0123456789.'),
        findsOneWidget,
      );
      final cards = find.byType(StarryCodeBlock);
      expect(cards, findsNWidgets(3));
      final sizes = [
        for (var i = 0; i < 3; i++) tester.getSize(cards.at(i)).width,
      ];
      expect(sizes[0], greaterThan(sizes[1]));
      expect(sizes[1], greaterThan(sizes[2]));
      expect(sizes[0], lessThanOrEqualTo(680));
      expect(find.byTooltip('Wrap lines'), findsNWidgets(3));
      final python = tester.widget<StarryCodeBlock>(cards.first);
      expect(python.code.endsWith('\n'), true);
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
    final tile = find.byType(StarryUnverifiedImage);
    for (final image in tile.evaluate()) {
      final size = (image.findRenderObject()! as RenderBox).size;
      expect(size.height, size.width);
    }
    final action = find.widgetWithText(TextButton, 'Load image').first;
    expect(
      tester.getSize(action).height,
      greaterThanOrEqualTo(kMinInteractiveDimension),
    );
    final local = tester.element(action).starryTokens;
    final button = tester.widget<TextButton>(action);
    expect(
      button.style!.textStyle!.resolve({})!.fontSize,
      local.typography.labelSmall.textStyle.fontSize,
    );
    final icon = tester.getRect(find.byIcon(Icons.image_outlined).first);
    final label = tester.getRect(find.text('Unverified image').first);
    final hit = tester.getRect(action);
    final visibleTop = hit.center.dy - 12.5;
    final visibleBottom = hit.center.dy + 12.5;
    expect(visibleTop - label.bottom, inInclusiveRange(4, 17));
    expect(
      (icon.top + visibleBottom) / 2,
      closeTo(tester.getCenter(tile.first).dy, 1.5),
    );
    expect(loads, isEmpty);
    expect(find.text('Unverified image'), findsNWidgets(2));
    await tester.tap(find.text('Load image').first);
    await tester.pumpAndSettle();
    expect(loads, ['https://images.invalid/a.png']);
    expect(tester.getSize(tile.first), const Size(120, 80));
    expect(find.text('Unverified image'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
