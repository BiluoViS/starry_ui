import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  testWidgets('drop hint is a live region and never intercepts the field', (
    tester,
  ) async {
    var hits = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [StarryTokens.light]),
        home: Scaffold(
          body: SizedBox(
            width: 280,
            height: 90,
            child: StarryFileDropOverlay(
              bounds: const Rect.fromLTWH(0, 0, 280, 90),
              label: 'Drop to preview',
              child: GestureDetector(
                onTap: () => hits++,
                behavior: HitTestBehavior.opaque,
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Drop to preview'), findsOneWidget);
    await tester.tapAt(const Offset(30, 40));
    expect(hits, 1);
  });
  testWidgets('tiny winning field never overflows or blocks pointer input', (
    tester,
  ) async {
    const label = 'A very long label announcing where a file can be received';
    var taps = 0;
    for (final direction in TextDirection.values) {
      for (final size in [const Size(18, 20), const Size(70, 24)]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(),
            home: Scaffold(
              body: Directionality(
                textDirection: direction,
                child: SizedBox(
                  width: 280,
                  height: 90,
                  child: StarryFileDropOverlay(
                    bounds: Offset.zero & size,
                    label: label,
                    reject: true,
                    child: GestureDetector(
                      onTap: () => taps++,
                      behavior: HitTestBehavior.opaque,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.bySemanticsLabel(label), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
      }
    }
    expect(taps, 4);
  });

  testWidgets('inline notice announces text only, keeps action accessible', (
    tester,
  ) async {
    var count = 0;
    for (final tone in StarryNoticeTone.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: tone == StarryNoticeTone.error
              ? AppTheme.dark()
              : AppTheme.light(),
          home: Scaffold(
            body: SizedBox(
              width: 180,
              child: StarryInlineNotice(
                title: 'Status',
                message: 'A longer update for the active operation.',
                announce: true,
                tone: tone,
                action: StarryTextButton(
                  label: 'Retry',
                  onPressed: () => count++,
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final announcements = tester
          .widgetList<Semantics>(
            find.descendant(
              of: find.byType(StarryInlineNotice),
              matching: find.byType(Semantics),
            ),
          )
          .where((widget) => widget.properties.liveRegion == true);
      expect(announcements, hasLength(1));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
    }
    expect(count, StarryNoticeTone.values.length);
  });
  testWidgets(
    'toast is one live region with legible status and text on its actual fill',
    (tester) async {
      double contrast(Color x, Color y) {
        final a = x.computeLuminance();
        final b = y.computeLuminance();
        return a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05);
      }

      const message = 'A longer transient message, read once by accessibility';
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final brightness = theme.brightness;
        for (final tone in StarryNoticeTone.values) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 180,
                    child: StarryToastContent(message: message, tone: tone),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.bySemanticsLabel(message), findsOneWidget);
          final root = find.byType(StarryToastContent);
          final region = tester
              .widgetList<Semantics>(
                find.descendant(of: root, matching: find.byType(Semantics)),
              )
              .where((w) => w.properties.liveRegion == true);
          expect(region, hasLength(1));
          final painted = tester
              .widgetList<DecoratedBox>(
                find.descendant(of: root, matching: find.byType(DecoratedBox)),
              )
              .map((w) => w.decoration)
              .whereType<BoxDecoration>()
              .firstWhere((decoration) => decoration.color != null);
          final icon = tester.widget<Icon>(
            find.descendant(of: root, matching: find.byType(Icon)),
          );
          final text = tester.widget<Text>(find.text(message));
          for (final backdrop in [
            theme.scaffoldBackgroundColor,
            Colors.white,
            Colors.black,
          ]) {
            final background = Color.alphaBlend(painted.color!, backdrop);
            expect(
              contrast(text.style!.color!, background),
              greaterThanOrEqualTo(4.5),
              reason: '$tone in $brightness text on $backdrop',
            );
            expect(
              contrast(icon.color!, background),
              greaterThanOrEqualTo(3),
              reason: '$tone in $brightness status icon on $backdrop',
            );
          }
        }
      }
    },
  );
}
