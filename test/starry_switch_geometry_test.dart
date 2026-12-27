import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  testWidgets('standalone compact switch retains its native target and focus', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StarrySwitch(value: false, onChanged: (_) {}),
                StarrySwitch(
                  value: false,
                  size: StarrySwitchSize.compact,
                  focusNode: focus,
                  onChanged: (_) => taps++,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final switches = find.byType(StarrySwitch);
    final compact = switches.last;
    expect(tester.getSize(compact), tester.getSize(switches.first));
    expect(
      tester.getSize(compact).height,
      greaterThanOrEqualTo(StarryTokens.light.controlMetrics.minTouchTarget),
    );
    await tester.tap(compact);
    expect(taps, 1);
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
  });

  testWidgets(
    'indicator fits one matrix column without changing compact paint size',
    (tester) async {
      final t = StarryTokens.light;
      for (final target in MaterialTapTargetSize.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light().copyWith(materialTapTargetSize: target),
            home: Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StarrySwitch(
                      value: true,
                      size: StarrySwitchSize.compact,
                      onChanged: (_) {},
                    ),
                    const StarrySwitch.indicator(value: true, enabled: true),
                    const StarrySwitch.indicator(value: false, enabled: false),
                  ],
                ),
              ),
            ),
          ),
        );
        final controls = find.byType(Switch);
        final slots = find.byType(StarrySwitch);
        final diameter = t.controlMetrics.minTouchTarget;
        final nativeWidth =
            tester.getTopRight(controls.first).dx -
            tester.getTopLeft(controls.first).dx;
        for (final i in [1, 2]) {
          expect(tester.getSize(slots.at(i)), Size.square(diameter));
          expect(
            tester.getCenter(controls.at(i)),
            tester.getCenter(slots.at(i)),
          );
          final width =
              tester.getTopRight(controls.at(i)).dx -
              tester.getTopLeft(controls.at(i)).dx;
          expect(width, closeTo(nativeWidth, 0.001));
          expect(width, lessThanOrEqualTo(diameter));
        }
        expect(tester.widget<Switch>(controls.at(1)).onChanged, isNotNull);
        expect(tester.widget<Switch>(controls.at(2)).onChanged, isNull);
      }
    },
  );

  testWidgets('indicator delegates taps, keyboard and semantics to the owner', (
    tester,
  ) async {
    final before = FocusNode();
    final after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Column(
            children: [
              TextButton(
                focusNode: before,
                onPressed: () {},
                child: const Text('Before'),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const StarrySwitch.indicator(value: true, enabled: true),
              ),
              TextButton(
                focusNode: after,
                onPressed: () {},
                child: const Text('After'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(StarrySwitch)));
    await tester.pumpAndSettle();
    expect(taps, 1);
    before.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(after.hasFocus, isTrue);
    expect(find.semantics.byLabel('After'), findsOneWidget);
    expect(
      find.semantics.byPredicate(
        (node) =>
            node.getSemanticsData().flagsCollection.isToggled != Tristate.none,
      ),
      findsNothing,
    );
  });
}
