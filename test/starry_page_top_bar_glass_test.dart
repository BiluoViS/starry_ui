import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('frosted bar can omit its hairline in $brightness', (
      tester,
    ) async {
      final tokens = brightness == Brightness.light
          ? StarryTokens.light
          : StarryTokens.dark;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness, extensions: [tokens]),
          home: const StarryPageTopBar(
            frosted: true,
            showFrostedBorder: false,
            titleText: 'Scene',
          ),
        ),
      );
      final glass = find.byType(StarryGlassPanel);
      expect(tester.widget<StarryGlassPanel>(glass).showBorder, isFalse);
      expect(find.byType(BackdropFilter), findsOneWidget);
      final decorations = tester
          .widgetList<DecoratedBox>(
            find.descendant(of: glass, matching: find.byType(DecoratedBox)),
          )
          .map((box) => box.decoration)
          .whereType<BoxDecoration>()
          .toList();
      expect(decorations, hasLength(1));
      expect(decorations.single.border, isNull);
      expect(
        decorations.single.color?.a,
        closeTo(tokens.glass.contentSurfaceOpacity, 0.01),
      );
    });
    testWidgets(
      'glass bar and buttons retain transparent fills in $brightness',
      (tester) async {
        final tokens = brightness == Brightness.light
            ? StarryTokens.light
            : StarryTokens.dark;
        var taps = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness, extensions: [tokens]),
            home: StarryPageTopBar(
              frosted: true,
              titleText: 'Scene',
              rightActions: [
                StarryTopBarActionItem(
                  icon: const Icon(Icons.settings),
                  tooltip: 'Settings',
                  style: StarryTopBarActionStyle.glass,
                  onPressed: () => taps++,
                ),
              ],
            ),
          ),
        );
        expect(find.byType(BackdropFilter), findsNWidgets(2));
        expect(find.byType(StarryRoundIconShell), findsNothing);
        final glasses = tester.widgetList<StarryGlassPanel>(
          find.byType(StarryGlassPanel),
        );
        expect(
          glasses.every(
            (glass) =>
                glass.surfaceOpacity == tokens.glass.contentSurfaceOpacity,
          ),
          isTrue,
        );
        await tester.tap(find.byIcon(Icons.settings));
        await tester.pumpAndSettle();
        expect(taps, 1);
        expect(find.bySemanticsLabel('Settings'), findsWidgets);
      },
    );
  }
}
