import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

Widget host(
  Widget child, {
  bool dark = false,
  bool form = false,
  bool reduce = false,
  double scale = 1,
  bool mobile = false,
  double width = 350,
}) {
  final base = dark ? AppTheme.dark() : AppTheme.light();
  return MaterialApp(
    theme: base.copyWith(
      platform: mobile ? TargetPlatform.android : TargetPlatform.windows,
    ),
    home: Scaffold(
      body: Center(
        child: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 700),
            disableAnimations: reduce,
            textScaler: TextScaler.linear(scale),
          ),
          child: SizedBox(
            width: width,
            child: Center(child: form ? StarryFormScope(child: child) : child),
          ),
        ),
      ),
    ),
  );
}

double ratio(Color fg, Color bg) {
  final a = fg.computeLuminance(), b = bg.computeLuminance();
  return ((a > b ? a : b) + 0.05) / ((a > b ? b : a) + 0.05);
}

Future<void> loadFonts() async {
  for (final family in ['SourceHanSansSC', 'Inter', 'Outfit']) {
    final f = File('fonts/$family-VF.ttf');
    await (FontLoader('packages/starry_ui/$family')..addFont(
          f.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
        ))
        .load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await loadFonts();
    final font = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    await (FontLoader('MaterialIcons')..addFont(
          font.readAsBytes().then((data) => ByteData.sublistView(data)),
        ))
        .load();
  });
  for (final kind in [
    'standard',
    'filled',
    'filledTonal',
    'outlined',
    'flat',
    'radio',
    'toggle',
    'metric',
  ]) {
    testWidgets('input $kind', (tester) async {
      final handle = tester.ensureSemantics();
      int count = 0;
      void fire() => count++;
      final control = switch (kind) {
        'radio' => StarryIconButton.radio(
          tooltip: 'Test',
          selected: false,
          onPressed: fire,
        ),
        'toggle' => StarryToggleIconButton(
          icon: Icons.add,
          selectedIcon: Icons.check,
          tooltip: 'Test',
          selected: false,
          onChanged: (_) => fire(),
        ),
        'metric' => StarryMetricButton(
          icon: Icons.add,
          count: 6,
          semanticLabel: 'Test',
          onTap: fire,
        ),
        _ => StarryIconButton(
          icon: Icons.edit,
          tooltip: 'Test',
          variant: StarryIconButtonVariant.values.byName(kind),
          onPressed: fire,
        ),
      };
      await tester.pumpWidget(host(control));
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.bySemanticsLabel('Test').first);
      final tap = node.getSemanticsData().hasAction(ui.SemanticsAction.tap);
      final sz = node.rect.size;
      node.owner!.performAction(node.id, ui.SemanticsAction.tap);
      await tester.pumpAndSettle();
      final s = count;
      count = 0;
      final tab = <String>[];
      {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        tab.add(
          FocusManager.instance.primaryFocus?.debugLabel ??
              FocusManager.instance.primaryFocus?.context?.widget.runtimeType
                  .toString() ??
              '?',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        tab.add('$count');
        count = 0;
      }
      await tester.tap(find.byWidget(control));
      await tester.pumpAndSettle();
      expect(tap, isTrue);
      expect(s, 1);
      expect(tab.last, '1');
      expect(count, 1);
      expect(sz.shortestSide, greaterThanOrEqualTo(44));
      handle.dispose();
    });
  }
  for (final dark in [false, true]) {
    testWidgets('palette $dark', (tester) async {
      final t = dark ? StarryTokens.dark : StarryTokens.light;
      final s = t.semantic;

      for (final v in StarryButtonVariant.values) {
        await tester.pumpWidget(
          host(
            StarryButton(label: 'A', variant: v, onPressed: () {}),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        final style = tester.widget<TextButton>(find.byType(TextButton)).style!;
        final fg = style.foregroundColor!.resolve({})!;
        final bg = style.backgroundColor!.resolve({})!;
        expect(
          ratio(fg, Color.alphaBlend(bg, s.surface)),
          greaterThanOrEqualTo(4.5),
          reason: v.name,
        );
      }
    });
    for (final form in [false, true]) {
      for (final mobile in [false, true]) {
        testWidgets('input fields $dark $form $mobile', (tester) async {
          final t = dark ? StarryTokens.dark : StarryTokens.light;
          await tester.pumpWidget(
            host(
              const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  StarryTextField(
                    label: 'Title',
                    hint: 'Text',
                    helperText: 'Help',
                  ),
                  StarryTextArea(
                    label: 'Details',
                    hint: 'Bio',
                    helperText: 'About',
                  ),
                ],
              ),
              dark: dark,
              form: form,
              mobile: mobile,
            ),
          );
          await tester.pumpAndSettle();
          final fields = <TextField>[];
          for (final f in [
            find.byType(TextField).first,
            find.byType(TextField).last,
          ]) {
            final field = tester.widget<TextField>(f);
            fields.add(field);
            expect(
              ratio(field.decoration!.hintStyle!.color!, t.semantic.surface),
              greaterThanOrEqualTo(4.5),
            );
          }
          expect(fields.first.style!.fontSize, fields.last.style!.fontSize);
          expect(
            tester.getTopLeft(find.byType(TextField).first).dx,
            tester.getTopLeft(find.byType(TextField).last).dx,
          );
        });
      }
    }
  }
  for (final count in [3, 100]) {
    testWidgets('keyboard list $count', (tester) async {
      var calls = 0;
      String? chosen;
      final items = List.generate(
        count,
        (i) => StarryActionItem(
          id: 'id$i',
          title: 'Item $i',
          leadingBuilder: (_) {
            calls++;
            return const SizedBox.shrink();
          },
        ),
      );
      await tester.pumpWidget(
        host(
          SizedBox(
            height: 156,
            child: StarryActionList(
              showFilter: false,
              items: items,
              onItemSelected: (v) => chosen = v.id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final init = calls;
      final scroll = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      final found = find
          .text('Item ${count - 1}')
          .hitTestable()
          .evaluate()
          .length;
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(found, 1);
      expect(chosen, 'id${count - 1}');
      if (count > 3) {
        expect(scroll.position.pixels, greaterThan(0));
        expect(init, lessThan(count));
        expect(calls, lessThan(count));
      }
    });
  }
  testWidgets('icon row visual and controls', (tester) async {
    final h = tester.ensureSemantics();
    for (final name in ['metric', 'toggle', 'icon']) {
      int hit = 0;
      final widget = switch (name) {
        'metric' => StarryMetricButton(
          icon: Icons.add,
          count: 6,
          semanticLabel: 'Test',
          onTap: () => hit++,
        ),
        'toggle' => StarryToggleIconButton(
          icon: Icons.add,
          selectedIcon: Icons.check,
          tooltip: 'Test',
          selected: false,
          onChanged: (_) => hit++,
        ),
        _ => StarryIconButton(
          icon: Icons.edit,
          tooltip: 'Test',
          onPressed: () => hit++,
        ),
      };
      await tester.pumpWidget(host(widget));
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.bySemanticsLabel('Test').first);
      final tap = node.getSemanticsData().hasAction(ui.SemanticsAction.tap);
      await tester.tapAt(
        tester.getCenter(find.byWidget(widget)) + const Offset(0, 18),
      );
      await tester.pumpAndSettle();
      expect(tap, isTrue);
      expect(hit, 1);
    }
    h.dispose();
  });
  for (final form in [false, true]) {
    testWidgets('button overlays $form', (tester) async {
      await tester.pumpWidget(
        host(
          StarryButton(label: 'Save', onPressed: () {}),
          form: form,
        ),
      );
      await tester.pumpAndSettle();
      final style = tester.widget<TextButton>(find.byType(TextButton)).style!;
      final c = style.overlayColor?.resolve({WidgetState.focused});
      final hover = style.overlayColor?.resolve({WidgetState.hovered});
      expect(c?.a, greaterThan(0));
      expect(hover?.a, greaterThan(0));
    });
  }
  for (final count in [1, 2]) {
    testWidgets('reduced motion $count', (tester) async {
      await tester.pumpWidget(
        host(
          count == 1
              ? const StarryLoadingIndicator()
              : const StarryButton(label: 'Save', loading: true),
          reduce: true,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      final ticks = tester.binding.transientCallbackCount;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(ticks, 0);
    });
  }
  for (final dark in [false, true]) {
    testWidgets(
      'flat and radio active glyphs remain readable and hit-testable',
      (tester) async {
        final t = dark ? StarryTokens.dark : StarryTokens.light;
        var taps = 0;
        for (final radio in [false, true]) {
          await tester.pumpWidget(
            host(
              radio
                  ? StarryIconButton.radio(
                      tooltip: 'Checked',
                      selected: true,
                      onPressed: () => taps++,
                    )
                  : StarryIconButton(
                      icon: Icons.check,
                      tooltip: 'Checked',
                      variant: StarryIconButtonVariant.flat,
                      selected: true,
                      onPressed: () => taps++,
                    ),
              dark: dark,
            ),
          );
          await tester.pumpAndSettle();
          final finder = find.byType(StarryIconButton);
          final glyph = tester.widget<Icon>(
            find.descendant(of: finder, matching: find.byType(Icon)),
          );
          expect(
            ratio(glyph.color!, t.semantic.surface),
            greaterThanOrEqualTo(3),
          );
          expect(tester.getSize(finder).shortestSide, greaterThanOrEqualTo(48));
          expect(find.bySemanticsLabel('Checked'), findsOneWidget);
          await tester.tap(finder);
        }
        expect(taps, 2);
      },
    );
  }
  for (final sliver in [false, true]) {
    testWidgets('time $sliver', (tester) async {
      Widget box(String label) =>
          sliver ? SliverToBoxAdapter(child: Text(label)) : Text(label);
      Widget show(bool loading, {bool error = false}) => host(
        sliver
            ? CustomScrollView(
                slivers: [
                  StarrySliverSkeletonOrContent(
                    isLoading: loading,
                    isEmpty: loading,
                    error: error ? 'error' : null,
                    skeletonSliverBuilder: (_) => box('skeleton'),
                    contentSliverBuilder: (_) => box('data'),
                    emptySliverBuilder: (_) => box('empty'),
                  ),
                ],
              )
            : StarrySkeletonOrContent(
                isLoading: loading,
                isEmpty: loading,
                error: error ? 'error' : null,
                skeletonBuilder: (_) => box('skeleton'),
                contentBuilder: (_) => box('data'),
                emptyBuilder: (_) => box('empty'),
              ),
      );
      String visible() => tester
          .widgetList<Text>(find.byType(Text))
          .map((x) => x.data)
          .join(' ');
      await tester.pumpWidget(show(true));
      final first = visible();
      await tester.pump(const Duration(milliseconds: 151));
      final loading = visible();
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pumpWidget(show(false));
      final loaded = visible();
      await tester.pump(const Duration(milliseconds: 520));
      final done = visible();
      await tester.pumpWidget(show(false, error: true));
      expect(first, isEmpty);
      expect(loading, 'skeleton');
      expect(loaded, 'skeleton');
      expect(done, 'data');
      expect(visible(), contains('error'));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  for (final dark in [false, true]) {
    testWidgets('base code theme $dark', (tester) async {
      final theme = dark ? AppTheme.dark() : AppTheme.light();
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: StarryCodeBlock(code: 'print(1)')),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(theme.extension<StarryApplicationTokens>(), isNotNull);
    });
  }
  for (final form in [false, true]) {
    testWidgets('toggle focus with next $form', (tester) async {
      final actions = <String>[];
      final tile = StarrySettingsTile.toggle(
        title: 'Switch',
        value: true,
        onChanged: (_) => actions.add('toggle'),
      );
      await tester.pumpWidget(
        host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tile,
              StarryButton(label: 'Next', onPressed: () => actions.add('next')),
            ],
          ),
          form: form,
        ),
      );
      for (int i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
      }
      expect(tester.getSize(find.byWidget(tile)).height, 48);
      expect(actions.take(2), ['toggle', 'next']);
    });
  }
  for (final scale in [1.0, 2.0]) {
    for (final width in [280.0, 358.0]) {
      testWidgets('segment $width $scale', (tester) async {
        final handle = tester.ensureSemantics();
        final labels = ['My AI', 'Access & keys'];
        await tester.pumpWidget(
          host(
            StarrySegmentedControl(
              labels: labels,
              selectedIndex: 0,
              onChanged: (_) {},
            ),
            width: width,
            scale: scale,
          ),
        );
        for (final label in labels) {
          final p = tester.renderObject<RenderParagraph>(find.text(label));
          final flags = tester.getSemantics(find.text(label)).flagsCollection;
          expect(
            p.size.height,
            greaterThanOrEqualTo(p.getMaxIntrinsicHeight(p.size.width)),
          );
          expect(
            flags.isSelected,
            label == labels.first ? ui.Tristate.isTrue : ui.Tristate.isFalse,
          );
        }
        handle.dispose();
      });
    }
  }
  testWidgets('dynamic list cursor', (tester) async {
    final commands = <String>[];
    Widget surface(List<String> ids) => host(
      StarryActionList(
        showFilter: false,
        items: [for (final id in ids) StarryActionItem(id: id, title: id)],
        onItemSelected: (item) => commands.add(item.id),
      ),
    );
    await tester.pumpWidget(surface(['a', 'b', 'c']));
    await tester.pumpAndSettle();
    for (int i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.pumpWidget(surface(['new', 'a', 'b', 'c']));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(commands, ['b', 'b']);
  });
}
