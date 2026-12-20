import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

enum _Choice { inherit, allow, deny }

void main() {
  const options = {
    _Choice.inherit: 'Inherit',
    _Choice.allow: 'Allow',
    _Choice.deny: 'Deny',
  };
  Widget host({
    double width = 540,
    double scale = 1,
    required ValueChanged<_Choice> change,
    bool controlled = false,
  }) {
    var selected = _Choice.inherit;
    return MaterialApp(
      theme: ThemeData(extensions: [StarryTokens.light]),
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
            width: width,
            child: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: StatefulBuilder(
                builder: (context, setState) => StarryChoiceMatrix<_Choice>(
                  rowHeader: 'Feature',
                  options: options,
                  subduedValue: _Choice.inherit,
                  rows: [
                    StarryChoiceMatrixRow(
                      label: 'Tools',
                      value: selected,
                      onChanged: (value) {
                        change(value);
                        if (controlled) setState(() => selected = value);
                      },
                    ),
                    const StarryChoiceMatrixRow(
                      label: 'Locked',
                      value: _Choice.deny,
                      onChanged: null,
                    ),
                    StarryChoiceMatrixRow(
                      label: 'Reasoning',
                      value: _Choice.allow,
                      onChanged: change,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  final radios = find.byType(Radio<_Choice>);
  testWidgets(
    'one aligned header, accessible radios, hit targets and neutral default',
    (tester) async {
      final updates = <_Choice>[];
      await tester.pumpWidget(host(change: updates.add));
      for (final (i, label) in options.values.indexed) {
        expect(find.text(label), findsOneWidget);
        for (var j = i; j < 9; j += 3) {
          expect(
            tester.getCenter(radios.at(j)).dx,
            tester.getCenter(find.text(label)).dx,
          );
          expect(
            tester.getSize(radios.at(j)),
            Size.square(StarryTokens.light.controlMetrics.minTouchTarget),
          );
        }
      }
      Color? ink(int i) => tester
          .widget<Radio<_Choice>>(radios.at(i))
          .fillColor!
          .resolve({WidgetState.selected});
      expect(ink(0), StarryTokens.light.semantic.textSecondary);
      expect(ink(1), StarryTokens.light.semantic.brandStrong);
      await tester.tap(radios.at(3));
      await tester.tapAt(tester.getTopLeft(radios.at(1)) + const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(updates, [_Choice.allow]);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Tools, Inherit')),
        matchesSemantics(
          label: 'Tools, Inherit',
          hasCheckedState: true,
          isChecked: true,
          isInMutuallyExclusiveGroup: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
    },
  );

  testWidgets('tab skips disabled rows; arrows stay within the focused group', (
    tester,
  ) async {
    final updates = <_Choice>[];
    await tester.pumpWidget(host(change: updates.add, controlled: true));
    for (final key in [
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.tab,
      LogicalKeyboardKey.arrowLeft,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(updates, [
      _Choice.allow,
      _Choice.deny,
      _Choice.inherit,
      _Choice.inherit,
    ]);
  });

  testWidgets(
    'keyboard reaches narrow radios without stopping on their labels',
    (tester) async {
      final updates = <_Choice>[];
      await tester.pumpWidget(
        host(width: 220, change: updates.add, controlled: true),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final ring = find.ancestor(
        of: radios.first,
        matching: find.byType(DecoratedBox),
      );
      final decoration =
          tester.widget<DecoratedBox>(ring.first).decoration as BoxDecoration;
      expect(decoration.border, isNotNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(updates, [_Choice.allow]);
    },
  );

  testWidgets(
    'narrow and enlarged labels wrap, remain tappable and keep radio semantics',
    (tester) async {
      final updates = <_Choice>[];
      await tester.pumpWidget(
        host(width: 190, scale: 2, change: updates.add, controlled: true),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Allow'), findsNWidgets(3));
      await tester.tap(find.text('Allow').first);
      await tester.pumpAndSettle();
      expect(updates, [_Choice.allow]);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Tools, Allow'))
            .flagsCollection
            .isChecked
            .name,
        'isTrue',
      );
      expect(tester.takeException(), isNull);
    },
  );
}
