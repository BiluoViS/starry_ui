import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  for (final brightness in Brightness.values) {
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
