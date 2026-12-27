import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';
import 'package:starry_ui/src/text/starry_emoji_text.dart';

Widget _host(
  Widget child, {
  double width = 350,
  double height = 540,
  double scale = 1,
  bool dark = false,
  String language = 'en',
  bool materialFallback = false,
}) => MaterialApp(
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  home: Scaffold(
    body: Builder(
      builder: (context) => Localizations.override(
        context: context,
        locale: Locale(language),
        delegates: materialFallback ? const [_TestMaterialFallback()] : null,
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: Center(
            child: SizedBox(
              width: width,
              height: height,
              child: Center(child: child),
            ),
          ),
        ),
      ),
    ),
  ),
);

/// Tests localized component-owned chrome without requiring an additional
/// flutter_localizations dependency solely for the test fixture.
class _TestMaterialFallback
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _TestMaterialFallback();
  @override
  bool isSupported(Locale locale) => true;
  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const DefaultMaterialLocalizations());
  @override
  bool shouldReload(_TestMaterialFallback old) => false;
}

void main() {
  testWidgets('Markdown and code share the ambient text selection color', (
    tester,
  ) async {
    final highlight = StarryTokens.dark.semantic.infoBg;
    await tester.pumpWidget(
      _host(
        DefaultSelectionStyle(
          selectionColor: highlight,
          child: Column(
            children: [
              StarryMarkdown(
                document: StarryMarkdownDocument.parse('**paragraph**'),
              ),
              const StarryCodeBlock(code: 'statement'),
            ],
          ),
        ),
      ),
    );
    for (final text in ['paragraph', 'statement']) {
      final rich = tester
          .widgetList<RichText>(find.byType(RichText))
          .singleWhere((w) => w.text.toPlainText() == text);
      expect(rich.selectionColor, highlight);
    }
  });

  test('Chinese and English keep a fallback chain on either side of emoji', () {
    for (final custom in [
      null,
      const ['CustomCjk'],
    ]) {
      final span =
          buildStarryEmojiAwareSpan(
                '中文🌙English',
                baseStyle: TextStyle(fontFamilyFallback: custom),
                textFontFamily: 'Inter',
                emojiFontFamily: 'Twemoji',
              )
              as TextSpan;
      expect(span.toPlainText(), '中文🌙English');
      expect(span.children, hasLength(3));
      for (final run in span.children!.cast<TextSpan>()) {
        final emoji = run.text == '🌙';
        expect(run.style!.fontFamily, emoji ? 'Twemoji' : 'Inter');
        expect(
          run.style!.fontFamilyFallback,
          emoji
              ? isEmpty
              : equals(custom ?? StarryTypography.fontFamilyFallback),
        );
      }
    }
  });
  testWidgets('a link recognizer survives text and emoji run splitting', (
    tester,
  ) async {
    var taps = 0;
    final recognition = TapGestureRecognizer()..onTap = () => taps++;
    addTearDown(recognition.dispose);
    const source = '中🌙A';
    await tester.pumpWidget(
      _host(
        Text.rich(
          buildStarryEmojiAwareSpan(
            source,
            baseStyle: const TextStyle(fontSize: 18),
            textFontFamily: 'Inter',
            emojiFontFamily: 'Twemoji',
            recognizer: recognition,
          ),
        ),
      ),
    );
    final region = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText() == source,
    );
    final paragraph = tester.renderObject<RenderParagraph>(region);
    for (final (start, end) in [(0, 1), (1, 3), (3, 4)]) {
      final box = paragraph
          .getBoxesForSelection(
            TextSelection(baseOffset: start, extentOffset: end),
          )
          .single
          .toRect();
      await tester.tapAt(paragraph.localToGlobal(box.center));
      await tester.pump();
    }
    expect(taps, 3);
  });

  testWidgets('one activation and one tab stop per checkbox row', (
    tester,
  ) async {
    final events = <String>[];
    await tester.pumpWidget(
      _host(
        Column(
          children: [
            StarrySettingsTile.checkbox(
              title: 'Include',
              subtitle: 'Applies on save',
              value: false,
              onChanged: (v) => events.add('row:$v'),
            ),
            StarrySettingsTile.checkbox(
              title: 'Locked',
              value: true,
              enabled: false,
              onChanged: (_) => events.add('locked'),
            ),
            StarryCheckbox(
              value: false,
              onChanged: (_) => events.add('standalone'),
              semanticLabel: 'Next',
            ),
          ],
        ),
      ),
    );
    final row = find.bySemanticsLabel('Include');
    expect(row, findsOneWidget);
    expect(
      tester.getSemantics(row).flagsCollection.isChecked,
      ui.CheckedState.isFalse,
    );
    expect(
      tester
          .getSemantics(find.bySemanticsLabel('Locked'))
          .flagsCollection
          .isEnabled,
      ui.Tristate.isFalse,
    );
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
    }
    expect(events, ['row:true', 'standalone']);
    await tester.tap(find.text('Include'));
    await tester.tapAt(tester.getCenter(find.byType(Checkbox).first));
    await tester.tap(find.text('Locked'));
    expect(events, ['row:true', 'standalone', 'row:true', 'row:true']);
  });
  for (final tone in StarryNoticeTone.values) {
    testWidgets(
      'notice $tone wraps below the message and only announces on request',
      (tester) async {
        var taps = 0;
        for (final announce in [false, true]) {
          await tester.pumpWidget(
            _host(
              StarryInlineNotice(
                title: 'Status',
                message: 'Check the connection and retry.',
                tone: tone,
                announce: announce,
                action: StarryTextButton(
                  label: 'Retry',
                  onPressed: () => taps++,
                ),
              ),
              width: 240,
              scale: 1.5,
            ),
          );
          final title = find.text('Status');
          expect(
            tester.getSemantics(title).flagsCollection.isLiveRegion,
            announce,
          );
          expect(
            tester.getTopLeft(find.text('Retry')).dy,
            greaterThan(
              tester
                  .getBottomLeft(find.text('Check the connection and retry.'))
                  .dy,
            ),
          );
          await tester.tap(find.text('Retry'));
          await tester.pumpAndSettle();
        }
        expect(taps, 2);
      },
    );
  }
  for (final size in [const Size(292, 240), const Size(720, 520)]) {
    testWidgets(
      'picker $size keeps search, selection and actions while results scroll',
      (tester) async {
        var builds = 0;
        await tester.pumpWidget(
          _host(
            StarrySelectionPanel(
              header: const Text(
                'Choose\nFilter by category\nSelected entries',
              ),
              search: const StarrySearchInput(hint: 'Search'),
              feedback: const StarryInlineNotice(message: 'Local only'),
              results: ListView.builder(
                itemCount: 1000,
                itemBuilder: (_, i) {
                  builds++;
                  return SizedBox(height: 48, child: Text('Entry $i'));
                },
              ),
              footer: StarryActionBar(
                actions: [
                  StarryDialogAction(
                    label: 'Apply',
                    primary: true,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
            width: size.width,
            height: size.height,
            scale: 1.4,
          ),
        );
        expect(builds, lessThan(35));
        final search = find.byType(EditableText);
        final shell = find.byType(StarrySearchInput);
        final pos = tester.getRect(shell);
        final action = tester.getCenter(find.text('Apply'));
        expect(search.hitTestable(), findsOneWidget);
        expect(find.text('Apply').hitTestable(), findsOneWidget);
        await tester.enterText(search, 'foo');
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -390));
        await tester.pumpAndSettle();
        expect(tester.getRect(shell), pos);
        expect(tester.getCenter(find.text('Apply')), action);
        expect(tester.widget<EditableText>(search).controller.text, 'foo');
        expect(find.text('Entry 0').hitTestable(), findsNothing);
        expect(builds, lessThan(60));
      },
    );
  }
  testWidgets('settings viewport limits width and owns no extra scrollable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        StarrySettingsLayout.viewport(
          builder: (context, insets) {
            expect(StarryFormScope.of(context), isTrue);
            return ListView.builder(
              padding: insets,
              itemCount: 200,
              itemBuilder: (_, i) => StarrySettingsTile(title: 'Row $i'),
            );
          },
        ),
        width: 1200,
      ),
    );
    expect(find.byType(Scrollable), findsOneWidget);
    expect(tester.getSize(find.byType(StarrySettingsTile).first).width, 840);
    expect(find.text('Row 199'), findsNothing);
  });
  testWidgets('wide form keeps footer out of the scrolling body', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 460);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final wide in [false, true]) {
      await tester.pumpWidget(
        _host(
          StarryDialog.form(
            wide: wide,
            title: 'Editor',
            content: Column(
              children: [
                for (int i = 0; i < 40; i++)
                  StarrySettingsTile(title: 'Option $i'),
              ],
            ),
            actions: [
              StarryDialogAction(
                label: 'Save',
                primary: true,
                onPressed: () {},
              ),
            ],
          ),
          width: 1100,
        ),
      );
      expect(tester.getSize(find.byType(Divider)).width, wide ? 840 : 600);
      final save = tester.getCenter(find.text('Save'));
      await tester.drag(find.text('Option 2'), const Offset(0, -160));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.text('Save')), save);
      expect(find.text('Editor').hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
  testWidgets('segmented minimum cannot shrink the real interactive target', (
    tester,
  ) async {
    final changes = <int>[];
    Widget view(bool enabled) => _host(
      StarrySegmentedControl(
        labels: const ['A', 'B'],
        selectedIndex: 0,
        height: 32,
        enabled: enabled,
        onChanged: changes.add,
      ),
    );
    await tester.pumpWidget(view(true));
    final targets = find.descendant(
      of: find.byType(StarrySegmentedControl),
      matching: find.byType(InkWell),
    );
    expect(targets, findsNWidgets(2));
    for (final target in targets.evaluate()) {
      final size = tester.getSize(find.byWidget(target.widget));
      expect(size.height, greaterThanOrEqualTo(44));
      expect(size.width, greaterThanOrEqualTo(44));
    }
    await tester.tap(find.text('B'));
    expect(changes, [1]);
    await tester.pumpWidget(view(false));
    await tester.tap(find.text('A'));
    expect(changes, [1]);
  });

  testWidgets('unselected end of a segment keeps its curved outline', (
    tester,
  ) async {
    const key = ValueKey('segment-outline');
    for (final dark in [false, true]) {
      final t = dark ? StarryTokens.dark : StarryTokens.light;
      await tester.pumpWidget(
        _host(
          RepaintBoundary(
            key: key,
            child: StarrySegmentedControl(
              labels: const ['My AI', 'Access & keys'],
              selectedIndex: 0,
              onChanged: (_) {},
            ),
          ),
          dark: dark,
          scale: 2,
        ),
      );
      await tester.pumpAndSettle();
      final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
      // Sample the middle of the stroke on the upper-right arc, where
      // a rectangular Material fill can hide a background border.
      final radius = box.size.height / 2;
      final diagonal =
          (radius - t.controlMetrics.focusBorderWidth / 2) / math.sqrt2;
      const ratio = 4.0;
      final x = ((box.size.width - radius + diagonal) * ratio).floor();
      final y = ((radius - diagonal) * ratio).floor();
      final pixel = await tester.runAsync(() async {
        final image = await box.toImage(pixelRatio: ratio);
        try {
          final data = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          return data!.getUint32(4 * (image.width * y + x)) >> 8;
        } finally {
          image.dispose();
        }
      });
      expect(pixel, t.semantic.brand.toARGB32() & 0x00ffffff);
    }
  });

  testWidgets(
    'keyboard skips disabled segments and a deleted menu entry cannot execute its neighbour',
    (tester) async {
      final selected = <int>[];
      await tester.pumpWidget(
        _host(
          StarrySegmentedControl(
            labels: const ['A', 'B', 'C'],
            selectedIndex: 0,
            disabledIndices: const {1},
            onChanged: selected.add,
          ),
          scale: 2,
        ),
      );
      for (var i = 0; i < 2; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
      }
      expect(selected, [0, 2]);
      final calls = <String>[];
      Widget menu(int step) => _host(
        StarryActionList(
          showFilter: false,
          items: [
            if (step < 2)
              StarryActionItem(id: 'a', title: 'A', disabled: step == 1),
            const StarryActionItem(id: 'b', title: 'B'),
          ],
          onItemSelected: (item) => calls.add(item.id),
        ),
      );
      await tester.pumpWidget(menu(0));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      for (final step in [1, 2]) {
        await tester.pumpWidget(menu(step));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        expect(calls, isEmpty);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(calls, ['b']);
    },
  );

  testWidgets(
    'grouped keyboard reveal reaches lazy offscreen subtitle row at large scale',
    (tester) async {
      final selection = <String>[];
      var built = 0;
      await tester.pumpWidget(
        _host(
          SizedBox(
            height: 220,
            child: StarryActionList(
              showFilter: false,
              items: List.generate(
                80,
                (i) => StarryActionItem(
                  id: 'i$i',
                  title: 'Entry $i',
                  subtitle: 'Details $i',
                  group: i < 40 ? 'First' : 'Second',
                  leadingBuilder: (_) {
                    built++;
                    return const Icon(Icons.star);
                  },
                ),
              ),
              onItemSelected: (item) => selection.add(item.id),
            ),
          ),
          scale: 2,
          width: 292,
        ),
      );
      await tester.pumpAndSettle();
      expect(built, lessThan(80));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(find.text('Entry 79').hitTestable(), findsOneWidget);
      expect(find.text('Details 79'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(selection, ['i79']);
      expect(tester.takeException(), isNull);
      expect(built, lessThan(80));
    },
  );
  testWidgets(
    'short loads skip skeleton, refresh retains data, errors can retry',
    (tester) async {
      var retries = 0;
      Widget view(bool loading, bool empty, {String? error}) => _host(
        StarrySkeletonOrContent(
          isLoading: loading,
          isEmpty: empty,
          error: error,
          errorAction: StarryFeedbackAction(
            label: 'Retry',
            role: StarryFeedbackActionRole.inline,
            onPressed: () => retries++,
          ),
          skeletonBuilder: (_) => const Text('Skeleton'),
          contentBuilder: (_) => const Text('Content'),
          emptyBuilder: (_) => const Text('Empty'),
        ),
      );
      await tester.pumpWidget(view(true, true));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.pumpWidget(view(false, false));
      await tester.pumpWidget(view(true, false));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Skeleton'), findsNothing);
      expect(find.text('Content'), findsOneWidget);
      await tester.pumpWidget(view(false, false, error: 'Offline'));
      await tester.tap(find.text('Retry'));
      expect(retries, 1);
    },
  );
  testWidgets('determinate progress is exposed in all supported locales', (
    tester,
  ) async {
    for (final (locale, label) in [
      ('zh', '加载中'),
      ('ja', '読み込み中'),
      ('en', 'Loading'),
    ]) {
      await tester.pumpWidget(
        _host(
          const StarryLoadingIndicator(inline: true, value: 0.6),
          language: locale,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getSemantics(find.bySemanticsLabel(label)).value, '60%');
    }
  });
  for (final dark in [true, false]) {
    testWidgets(
      'badge has readable ink and a scaled chip leaves room for its text $dark',
      (tester) async {
        await tester.pumpWidget(
          _host(
            Column(
              children: [
                const StarryBadge(count: 17, child: Icon(Icons.mail)),
                StarryChip(label: 'Chip', onTap: () {}),
              ],
            ),
            dark: dark,
            scale: 2,
          ),
        );
        final chip = tester.renderObject<RenderParagraph>(find.text('Chip'));
        expect(
          chip.size.height,
          greaterThanOrEqualTo(chip.getMaxIntrinsicHeight(chip.size.width)),
        );
        expect(
          tester.getSize(find.byType(StarryChip)).height,
          greaterThanOrEqualTo(48),
        );
        final badge = find.text('17');
        final ink = tester.widget<Text>(badge).style!.color!;
        final box = tester.widget<Container>(
          find.ancestor(of: badge, matching: find.byType(Container)).first,
        );
        final bg = (box.decoration! as BoxDecoration).color!;
        final values = [ink.computeLuminance(), bg.computeLuminance()]..sort();
        expect(
          (values.last + 0.05) / (values.first + 0.05),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  }

  testWidgets(
    'notification badges and row actions expose one localized label',
    (tester) async {
      final semantics = tester.ensureSemantics();
      for (final (locale, notification, capped, unread, menu) in [
        ('en', 'New notification', 'More than 99', 'Unread', 'Actions'),
        ('zh', '新通知', '超过 99 条', '未读', '操作'),
        ('ja', '新しい通知', '99 件超', '未読', '操作'),
      ]) {
        await tester.pumpWidget(
          _host(
            Column(
              children: [
                const StarryBadge(showDot: true, child: Icon(Icons.mail)),
                const StarryBadge(count: 123, child: Icon(Icons.notifications)),
                StarryMessageList(
                  emptyLabel: 'Empty',
                  items: [
                    StarryMessageListItemData(
                      id: 'message',
                      title: 'Title',
                      subtitle: 'Subtitle',
                      timeLabel: 'Now',
                      unread: true,
                      actions: [
                        StarrySwipeAction(
                          label: 'Read',
                          icon: Icons.done,
                          onTap: () {},
                          backgroundColor: Colors.black,
                          foregroundColor: Colors.white,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            language: locale,
            materialFallback: true,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(notification), findsOneWidget);
        expect(find.bySemanticsLabel(capped), findsOneWidget);
        expect(find.bySemanticsLabel('99+'), findsNothing);
        expect(find.bySemanticsLabel(RegExp(unread)), findsWidgets);
        expect(find.byTooltip(menu), findsOneWidget);
      }
      semantics.dispose();
    },
  );

  testWidgets('tap chip has a full host and delete remains a separate action', (
    tester,
  ) async {
    var tapped = 0;
    var removed = 0;
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StarryChip(label: 'Short', onTap: () => tapped++),
            StarryChip(
              label: 'Delete chip',
              onTap: () => tapped++,
              onDelete: () => removed++,
              deleteTooltip: 'Remove chip',
            ),
          ],
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(StarryChip).first).shortestSide,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(find.text('Short'));
    expect(tapped, 1);
    await tester.tap(find.byTooltip('Remove chip'));
    expect(removed, 1);
    expect(tapped, 1);
    await tester.tap(find.text('Delete chip'));
    expect(tapped, 2);
  });
}
