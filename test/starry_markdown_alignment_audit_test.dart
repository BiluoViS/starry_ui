import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

import 'starry_markdown_contract_test.dart' show host, richText;

void main() {
  const prefix = '- old glyph 與 ';
  const addition = '+ new glyph 與 ';
  const continuation = '  context';
  final long = List.filled(5, '0123456789abcdefghijklmnopqrstuvwxyz_').join();
  final exact = '$prefix$long  \n$addition$long\n$continuation\n';

  for (final width in [260.0, 570.0]) {
    testWidgets('long diff genuinely toggles scrolling/soft wrap at $width', (
      tester,
    ) async {
      final copied = <String>[];
      await tester.pumpWidget(
        host(
          SingleChildScrollView(
            child: StarryCodeBlock(
              code: exact,
              language: 'diff',
              softWrap: false,
              showWrapToggle: true,
              copyLabel: 'Copy exact',
              copyingLabel: 'Copying exact',
              copiedLabel: 'Copied exact',
              copyErrorLabel: 'Copy failed',
              onCopy: (text) async => copied.add(text),
            ),
          ),
          width: width,
        ),
      );

      RenderParagraph paragraph() =>
          tester.renderObject<RenderParagraph>(richText(exact));
      int linesForFirst(RenderParagraph p) => p
          .getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: exact.indexOf('\n')),
            boxHeightStyle: BoxHeightStyle.max,
          )
          .where((box) => box.left < box.right)
          .map((box) => (box.top, box.bottom))
          .toSet()
          .length;
      List<(Offset, Offset)> signedStrokes(RenderParagraph p) {
        final marks = <(Offset, Offset)>[];
        expect(
          p.parent as RenderBox,
          paints..everything((method, args) {
            if (method == #drawLine) {
              marks.add((args[0] as Offset, args[1] as Offset));
            }
            return true;
          }),
        );
        expect(marks, hasLength(3));
        return marks;
      }

      void checkSlots() {
        final p = paragraph();
        final marks = signedStrokes(p);
        final oldX = (marks[0].$1.dx + marks[0].$2.dx) / 2;
        final newX = (marks[1].$1.dx + marks[1].$2.dx) / 2;
        expect(oldX, closeTo(newX, .01));
        expect(
          marks[1].$1.dy,
          closeTo((marks[2].$1.dy + marks[2].$2.dy) / 2, .01),
        );
        final oldBody = p
            .getBoxesForSelection(
              const TextSelection(baseOffset: 2, extentOffset: 3),
            )
            .first;
        final newStart = exact.indexOf('\n') + 3;
        final newBody = p
            .getBoxesForSelection(
              TextSelection(baseOffset: newStart, extentOffset: newStart + 1),
            )
            .first;
        expect(oldBody.left, closeTo(newBody.left, .01));
        final em = p.textScaler.scale(p.text.style?.fontSize ?? 14);
        final line = p.getFullHeightForCaret(const TextPosition(offset: 0));
        final correction = line > em ? (line - em) / 6 : 0;
        expect(
          marks[0].$1.dy,
          closeTo((oldBody.top + oldBody.bottom) / 2 + correction, .2),
        );
        expect(
          marks[1].$1.dy,
          closeTo((newBody.top + newBody.bottom) / 2 + correction, .2),
        );
      }

      expect(linesForFirst(paragraph()), 1);
      final scroll = find.byWidgetPredicate(
        (w) =>
            w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
      );
      expect(scroll, findsOneWidget);
      final s0 = tester.widget<SingleChildScrollView>(scroll);
      expect(s0.controller!.position.maxScrollExtent, greaterThan(300));
      final viewport = tester.getRect(scroll);
      final textBottom = paragraph()
          .localToGlobal(Offset(0, paragraph().size.height))
          .dy;
      expect(viewport.bottom - textBottom, greaterThanOrEqualTo(8));
      final beforeLayout = tester.getRect(find.byType(StarryCodeBlock));
      final leading = s0.controller!.position.maxScrollExtent;
      s0.controller!.jumpTo(leading / 2);
      await tester.pump();
      expect(s0.controller!.position.pixels, greaterThan(100));
      s0.controller!.jumpTo(0);
      await tester.pump();
      checkSlots();
      await tester.tap(find.byTooltip('Wrap lines'));
      await tester.pumpAndSettle();
      expect(scroll, findsNothing);
      expect(linesForFirst(paragraph()), greaterThan(2));
      expect(
        tester.getRect(find.byType(StarryCodeBlock)).width,
        beforeLayout.width,
      );
      expect(
        tester.getRect(find.byType(StarryCodeBlock)).height,
        greaterThan(beforeLayout.height),
      );
      expect(find.byTooltip('Turn off line wrapping'), findsOneWidget);
      checkSlots();
      await tester.tap(find.byTooltip('Copy exact'));
      await tester.pumpAndSettle();
      expect(copied, [exact]);
      await tester.tap(find.byTooltip('Turn off line wrapping'));
      await tester.pumpAndSettle();
      expect(linesForFirst(paragraph()), 1);
      expect(find.byTooltip('Wrap lines'), findsOneWidget);
      expect(scroll, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'loose mixed lists keep checked and unchecked controls, not dots',
    (tester) async {
      final doc = StarryMarkdownDocument.parse(
        '- ordinary\n  - nested\n\n'
        '- [x] 完成 glyph with enough text to wrap to a second line\n'
        '- [ ] 待完成 與 glyph',
      );
      await tester.pumpWidget(
        host(
          StarryMarkdown(document: doc, profile: StarryMarkdownProfile.chat),
          width: 240,
        ),
      );
      final toggles = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.checked != null,
      );
      expect(toggles, findsNWidgets(2));
      expect(tester.widget<Semantics>(toggles.first).properties.checked, true);
      expect(tester.widget<Semantics>(toggles.last).properties.checked, false);
      expect(
        tester.getCenter(toggles.first).dx,
        tester.getCenter(toggles.last).dx,
      );
      final label = '完成 glyph with enough text to wrap to a second line';
      final para = tester.renderObject<RenderParagraph>(richText(label));
      final glyphs = para
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: 2),
          )
          .first;
      final em = para.textScaler.scale(para.text.style?.fontSize ?? 14);
      final row = para.getFullHeightForCaret(const TextPosition(offset: 0));
      final optical =
          (glyphs.top + glyphs.bottom) / 2 + (row > em ? (row - em) / 6 : 0);
      expect(
        tester.getCenter(toggles.first).dy,
        closeTo(para.localToGlobal(Offset(0, optical)).dy, .2),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('short code without wrap has no spare scrollbar lane', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const StarryCodeBlock(
          code: 'short',
          language: 'python',
          softWrap: false,
          showWrapToggle: true,
        ),
        width: 480,
      ),
    );
    expect(find.byType(Scrollbar), findsNothing);
    expect(find.byTooltip('Wrap lines'), findsOneWidget);
  });

  testWidgets(
    'reference and nested or note quotes paint continuous rounded ends',
    (tester) async {
      final d = StarryMarkdownDocument.parse(
        '> 一级引用\n>\n> > 二级引用\n>\n> - 列表\n\n> [!NOTE]\n> 提示引用',
      );
      await tester.pumpWidget(
        host(
          StarryMarkdown(document: d, profile: StarryMarkdownProfile.chat),
          width: 430,
        ),
      );
      final bars = find.byWidgetPredicate(
        (w) =>
            w is PositionedDirectional &&
            w.top == 0 &&
            w.bottom == 0 &&
            w.width == 3,
      );
      expect(bars, findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        final decor = find.descendant(
          of: bars.at(i),
          matching: find.byType(DecoratedBox),
        );
        final box =
            tester.widget<DecoratedBox>(decor).decoration as BoxDecoration;
        expect(box.borderRadius, BorderRadius.circular(1.5));
        expect(tester.getSize(decor).width, 3);
        expect(tester.getSize(decor).height, greaterThan(10));
        expect(
          tester.renderObject<RenderBox>(decor),
          paintsExactlyCountTimes(#drawRRect, 1),
        );
      }
    },
  );

  testWidgets('table cells retain semantic left, center, and right alignment', (
    tester,
  ) async {
    const marker = 'glyph';
    final d = StarryMarkdownDocument.parse(
      '| first | second | third |\n| :--- | :---: | ---: |\n| glyph | glyph | glyph |',
    );
    await tester.pumpWidget(
      host(
        StarryMarkdown(document: d, profile: StarryMarkdownProfile.chat),
        width: 510,
      ),
    );
    final found = richText(marker);
    expect(found, findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      final p = tester.renderObject<RenderParagraph>(found.at(i));
      final box = p
          .getBoxesForSelection(
            const TextSelection(baseOffset: 0, extentOffset: marker.length),
          )
          .first
          .toRect();
      expect(switch (i) {
        0 => box.left,
        1 => box.center.dx - p.size.width / 2,
        _ => box.right - p.size.width,
      }, closeTo(0, .6));
    }
  });

  testWidgets('prose escapes and fenced Codex transfer remain distinct', (
    tester,
  ) async {
    const prose = r'字面转义：&amp;、&lt;、&gt;，以及被转义的 \[方括号\]。';
    await tester.pumpWidget(
      host(StarryMarkdown(document: StarryMarkdownDocument.parse(prose))),
    );
    expect(richText('字面转义：&、<、>，以及被转义的 [方括号]。'), findsOneWidget);
    const transferred = r'字面转义：&、<、>，以及被转义的 \(方括号\)。';
    final copied = <String>[];
    await tester.pumpWidget(
      host(
        StarryMarkdown(
          document: StarryMarkdownDocument.parse(
            '我把Codex的源文给你复制过来了\n\x60\x60\x60\x60python\n$transferred\n\x60\x60\x60\x60',
          ),
          onCopyCode: (source) async => copied.add(source),
        ),
      ),
    );
    final source = tester
        .widget<StarryCodeBlock>(find.byType(StarryCodeBlock))
        .code;
    expect(source, '$transferred\n');
    await tester.tap(find.byTooltip('Copy code'));
    await tester.pumpAndSettle();
    expect(copied, ['$transferred\n']);
  });
}
