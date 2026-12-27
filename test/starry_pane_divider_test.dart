import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/src/layout/starry_pane_divider.usecase.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  testWidgets('Widgetbook preview gives both seams a draggable hit width', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [StarryTokens.light]),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              height: 400,
              child: Builder(builder: starryPaneDividerVariants),
            ),
          ),
        ),
      ),
    );
    final dividers = find.byType(StarryPaneDivider);
    expect(dividers, findsNWidgets(2));
    for (var i = 0; i < 2; i++) {
      final divider = dividers.at(i);
      expect(tester.getSize(divider).width, StarryPaneDivider.hitWidth);
      final left = tester.getTopLeft(divider).dx;
      final target = tester.getTopLeft(divider) + const Offset(1, 40);
      final gesture = await tester.startGesture(target);
      await gesture.moveBy(const Offset(24, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(16, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      final dragged = tester.getTopLeft(divider).dx;
      expect(dragged, greaterThan(left));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(divider).dx, closeTo(dragged + 16, 0.5));
    }
    expect(tester.takeException(), isNull);
  });
  testWidgets('handle preserves hit area, hover, focus and keyboard steps', (
    tester,
  ) async {
    final delta = <double>[];
    var ended = 0;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [StarryTokens.dark]),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: StarryPaneDivider.hitWidth,
              height: 200,
              child: StarryPaneDivider(
                label: 'Resize conversation list',
                onResize: delta.add,
                onEnd: () => ended++,
              ),
            ),
          ),
        ),
      ),
    );
    final divider = find.byType(StarryPaneDivider);
    final handle = find.descendant(
      of: divider,
      matching: find.byType(DecoratedBox),
    );
    expect(find.bySemanticsLabel('Resize conversation list'), findsOneWidget);
    expect(tester.getSize(handle), const Size(2, 16));
    final edge = tester.getTopLeft(divider) + const Offset(1, 15);
    await mouse.moveTo(edge);
    await tester.pump();
    expect(tester.getSize(handle), const Size(2, 24));
    await tester.tapAt(edge);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    expect(tester.getSize(handle), const Size(2, 40));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(delta, [16, -16]);
    expect(ended, 2);
  });

  testWidgets('high-contrast resting handle is clear in either theme', (
    tester,
  ) async {
    for (final tokens in [StarryTokens.light, StarryTokens.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(extensions: [tokens]),
          home: MediaQuery(
            data: const MediaQueryData(highContrast: true),
            child: Center(
              child: SizedBox(
                width: StarryPaneDivider.hitWidth,
                height: 200,
                child: StarryPaneDivider(
                  label: 'Resize',
                  onResize: (_) {},
                  onEnd: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final handle = find.descendant(
        of: find.byType(StarryPaneDivider),
        matching: find.byType(DecoratedBox),
      );
      final style =
          tester.widget<DecoratedBox>(handle).decoration as BoxDecoration;
      expect(style.color, tokens.semantic.textPrimary);
      expect(tester.getSize(handle), const Size(2, 24));
    }
  });
}
