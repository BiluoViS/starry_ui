import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/src/markdown/rich_blocks.dart';
import 'package:starry_ui/src/theme/app_theme.dart';
import 'package:starry_ui/starry_ui.dart'
    show StarryMarkdown, StarryMarkdownDocument;

const formula = r'\sum_{k=1}^{n} k = \frac{n(n+1)}{2}';
const diagram = 'flowchart LR\nA[读取 Markdown] --> B[排版]\nB --> C[显示与复制]';

// Test delegates keep the framework chrome usable without adding a runtime intl dependency.
class _TestStrings<T> extends LocalizationsDelegate<T> {
  const _TestStrings(this.value);
  final T value;
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<T> load(Locale locale) => SynchronousFuture(value);
  @override
  bool shouldReload(_TestStrings<T> old) => false;
}

Future<void> mount(
  WidgetTester t,
  Widget body, {
  double width = 620,
  bool dark = false,
  Locale locale = const Locale('zh'),
}) async {
  await t.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('zh'), Locale('en')],
      localizationsDelegates: const [
        _TestStrings<MaterialLocalizations>(DefaultMaterialLocalizations()),
        _TestStrings<CupertinoLocalizations>(DefaultCupertinoLocalizations()),
      ],
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: Scaffold(
        body: Center(
          child: SizedBox(width: width, child: body),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('English action menu and fallback follow the active locale', (
    t,
  ) async {
    await mount(
      t,
      StarryMermaidBlock(
        source: 'sequenceDiagram',
        onAction: (a, s, b) async {},
      ),
      locale: const Locale('en'),
    );
    expect(
      find.text('This Mermaid syntax is not supported. Showing source.'),
      findsOneWidget,
    );
    await t.tap(find.byTooltip('More diagram actions'));
    await t.pumpAndSettle();
    expect(find.text('Copy as code'), findsOneWidget);
    expect(find.text('Copy as image'), findsOneWidget);
    expect(find.text('Download image'), findsOneWidget);
  });
  for (final (dark, width) in [(false, 620.0), (true, 260.0)]) {
    testWidgets('display math and LR reference / dark=$dark width=$width', (
      t,
    ) async {
      await mount(
        t,
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StarryFormulaBlock(source: formula),
            StarryMermaidBlock(source: diagram),
          ],
        ),
        width: width,
        dark: dark,
      );
      final f = find.bySemanticsLabel('公式：$formula');
      expect(f, findsOneWidget);
      final formulaPaint = find.descendant(
        of: find.byType(StarryFormulaBlock),
        matching: find.byType(CustomPaint),
      );
      // A stacked sigma and fraction must be taller than an inline baseline.
      expect(t.getSize(formulaPaint.last).height, greaterThan(40));
      expect(
        find.bySemanticsLabel(RegExp('流程图：.*读取 Markdown → 排版；排版 → 显示与复制')),
        findsOneWidget,
      );
      expect(find.byType(SelectableText), findsNothing);
      await t.tap(find.byTooltip('放大图表'));
      await t.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await t.tap(find.byTooltip('关闭放大图'));
      await t.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'local grammar includes branches, rounded decisions, labels, roots and scripts',
    (t) async {
      const branch = 'graph LR; A(起点) --> B{选择}; B -->|是| C[甲]; B -->|否| D[乙]';
      const math = r'y_i^2 = \sqrt{x} + \alpha';
      await mount(
        t,
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StarryFormulaBlock(source: math),
            StarryMermaidBlock(source: branch),
          ],
        ),
      );
      expect(find.bySemanticsLabel('公式：$math'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('选择 → 甲（是）；选择 → 乙（否）')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'unknown commands, malformed groups and depth limit show literal formula',
    (t) async {
      for (final s in [
        r'\notImplemented{x}',
        r'\frac{x}{y',
        r'\includegraphics{image}',
        '${'{' * 20}x${'}' * 20}',
        'a' * 1030,
      ]) {
        await mount(t, StarryFormulaBlock(source: s));
        expect(find.byType(SelectableText), findsOneWidget);
        expect(find.bySemanticsLabel('公式：$s'), findsNothing);
        expect(t.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'unsupported diagram types, malformed/cyclic input and directives never render',
    (t) async {
      for (final s in [
        'sequenceDiagram\nA->>B:OK',
        'flowchart LR; A --> B; B --> A',
        'flowchart LR; A[<b>raw</b>] --> B',
        'flowchart LR; A --> B; click A "link"',
        '%%{init: {}}%%\nflowchart LR; A --> B',
        'flowchart LR; A[bad --> B',
        'flowchart LR\n${List.generate(26, (i) => 'N$i').join(' --> ')}',
      ]) {
        await mount(t, StarryMermaidBlock(source: s));
        expect(find.byType(SelectableText), findsOneWidget);
        expect(
          t.widget<IconButton>(find.byType(IconButton).last).onPressed,
          isNull,
        );
        expect(t.takeException(), isNull);
      }
      final big = 'a' * 4097;
      await mount(t, StarryMermaidBlock(source: big));
      expect(
        t.widget<SelectableText>(find.byType(SelectableText)).data,
        endsWith('（源码预览已截断）'),
      );
    },
  );

  testWidgets(
    'three menu entries in order, copy passes original without bytes',
    (t) async {
      final calls = <(StarryMermaidAction, String, Uint8List?)>[];
      await mount(
        t,
        StarryMermaidBlock(
          source: diagram,
          onAction: (a, s, b) async {
            calls.add((a, s, b));
          },
        ),
      );
      await t.tap(find.byTooltip('更多图表操作'));
      await t.pumpAndSettle();
      final entries = t.widgetList<PopupMenuItem<StarryMermaidAction>>(
        find.byType(PopupMenuItem<StarryMermaidAction>),
      );
      expect(entries.map((e) => e.value), [
        StarryMermaidAction.copyCode,
        StarryMermaidAction.copyImage,
        StarryMermaidAction.downloadImage,
      ]);
      final code = t.getTopLeft(find.text('复制为代码')).dy;
      final image = t.getTopLeft(find.text('复制为图像')).dy;
      final download = t.getTopLeft(find.text('下载图像')).dy;
      expect(code, lessThan(image));
      expect(image, lessThan(download));
      await t.tap(find.text('复制为代码'));
      await t.pumpAndSettle();
      expect(calls, [(StarryMermaidAction.copyCode, diagram, null)]);
    },
  );

  testWidgets(
    'both image intents receive full decodable PNG, independent of viewport',
    (t) async {
      final results = <(StarryMermaidAction, String, Uint8List?)>[];
      for (final (index, action) in [
        StarryMermaidAction.copyImage,
        StarryMermaidAction.downloadImage,
      ].indexed) {
        await mount(
          t,
          StarryMermaidBlock(
            source: diagram,
            onAction: (a, s, b) async {
              results.add((a, s, b));
            },
          ),
          width: index == 0 ? 240 : 600,
        );
        // Drive the actual menu callback in real async, as engine raster
        // encoding is not a fake-clock operation in Flutter widget tests.
        final menu = t.widget<PopupMenuButton<StarryMermaidAction>>(
          find.byType(PopupMenuButton<StarryMermaidAction>),
        );
        await t.runAsync(() async {
          menu.onSelected!(action);
          for (var n = 0; n < 300 && results.length <= index; n++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        await t.pumpAndSettle();
        expect(results.length, index + 1);
        expect(results.last.$1, action);
        expect(results.last.$2, diagram);
        final bytes = results.last.$3!;
        expect(bytes.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
        await t.runAsync(() async {
          final codec = await ui.instantiateImageCodec(bytes);
          final image = (await codec.getNextFrame()).image;
          expect(image.width, greaterThan(240));
          expect(image.height, greaterThan(50));
          expect(image.width, lessThanOrEqualTo(2048));
          expect(image.height, lessThanOrEqualTo(2048));
          image.dispose();
          codec.dispose();
        });
      }
      expect(results.first.$3, orderedEquals(results.last.$3!));
    },
  );

  testWidgets(
    'unsupported state still copies source; export disabled; host errors are visible',
    (t) async {
      const s = 'sequenceDiagram\nA->>B: Hi';
      await mount(
        t,
        StarryMermaidBlock(
          source: s,
          onAction: (a, s, b) async => throw StateError('private host detail'),
        ),
      );
      await t.tap(find.byTooltip('更多图表操作'));
      await t.pumpAndSettle();
      final items = t.widgetList<PopupMenuItem<StarryMermaidAction>>(
        find.byType(PopupMenuItem<StarryMermaidAction>),
      );
      expect(items.map((x) => x.enabled), [true, false, false]);
      await t.tap(find.text('复制为代码'));
      await t.pumpAndSettle();
      expect(find.text('操作未完成，请重试'), findsOneWidget);
      expect(find.textContaining('private host detail'), findsNothing);
    },
  );
  testWidgets(
    'Markdown diagram menu keeps full hit targets and keyboard intent',
    (t) async {
      final calls = <(StarryMermaidAction, String, Uint8List?)>[];
      final semantics = t.ensureSemantics();
      try {
        final sources = [diagram, 'sequenceDiagram\nA->>B: Hi'];
        for (final (index, source) in sources.indexed) {
          await mount(
            t,
            StarryMarkdown(
              document: StarryMarkdownDocument.parse(
                '\x60\x60\x60mermaid\n$source\n\x60\x60\x60',
              ),
              onDiagramAction: (action, text, bytes) async =>
                  calls.add((action, text, bytes)),
            ),
            width: 260,
            dark: index == 1,
            locale: const Locale('en'),
          );
          await t.tap(find.byTooltip('More diagram actions'));
          await t.pumpAndSettle();
          final items = t
              .widgetList<PopupMenuItem<StarryMermaidAction>>(
                find.byType(PopupMenuItem<StarryMermaidAction>),
              )
              .toList();
          expect(items.map((item) => item.value), StarryMermaidAction.values);
          expect(items.map((item) => item.enabled), [
            true,
            index == 0,
            index == 0,
          ]);
          for (final item in items) {
            final finder = find.byWidget(item);
            final ink = find.descendant(
              of: finder,
              matching: find.byType(InkWell),
            );
            final size = t.getSize(ink);
            final rowSize = t.getSize(finder);
            final action = item.value;
            debugPrint('MERMAID-MENU $action: row=$rowSize hit=$size');
            expect(rowSize.shortestSide, greaterThanOrEqualTo(48));
            expect(size.shortestSide, greaterThanOrEqualTo(48));
            final glyph = t.widget<Icon>(
              find.descendant(of: finder, matching: find.byType(Icon)),
            );
            expect(glyph.size, 15);
          }
          final copy = find.text('Copy as code');
          expect(find.bySemanticsLabel(RegExp('Copy as code')), findsWidgets);
          if (index == 1) {
            await t.tap(find.text('Download image'));
            await t.pumpAndSettle();
            expect(calls, hasLength(1));
            expect(find.text('Copy as code'), findsOneWidget);
          }
          // Focus the first enabled entry by traversing the actual popup route.
          for (
            var attempt = 0;
            attempt < 4 && !Focus.of(t.element(copy)).hasPrimaryFocus;
            attempt++
          ) {
            await t.sendKeyEvent(LogicalKeyboardKey.tab);
            await t.pumpAndSettle();
          }
          expect(Focus.of(t.element(copy)).hasPrimaryFocus, isTrue);
          await t.sendKeyEvent(LogicalKeyboardKey.enter);
          await t.pumpAndSettle();
          expect(calls, hasLength(index + 1));
          expect(calls.last, (StarryMermaidAction.copyCode, '$source\n', null));
          expect(find.byType(PopupMenuItem<StarryMermaidAction>), findsNothing);
          expect(t.takeException(), isNull);
        }
      } finally {
        semantics.dispose();
      }
    },
  );
}
