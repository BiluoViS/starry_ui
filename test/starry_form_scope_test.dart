import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/src/inputs/input_shell.dart';
import 'package:starry_ui/starry_ui.dart';

Widget _host(Widget child, {bool form = true}) => MaterialApp(
  theme: AppTheme.light(),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 360,
        child: form ? StarryFormScope(child: child) : child,
      ),
    ),
  ),
);

void main() {
  final t = StarryTokens.light;

  testWidgets('form fields keep a shared minimum, focus border and no shadow', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const StarryTextField(showClearButton: true, clearTooltip: 'Clear'),
            StarryNumberField(
              value: 1,
              min: 1,
              onChanged: (_) {},
              errorTextBuilder: (_) => 'Invalid',
            ),
          ],
        ),
      ),
    );
    final shells = find.byType(StarryInputShell);
    final inputs = find.byType(TextField);
    for (final finder in [shells.first, shells.last]) {
      expect(tester.getSize(finder).height, t.controlMetrics.heightMd);
      final decoration = tester
          .widgetList<AnimatedContainer>(
            find.descendant(
              of: finder,
              matching: find.byType(AnimatedContainer),
            ),
          )
          .map((widget) => widget.decoration)
          .whereType<ShapeDecoration>()
          .single;
      expect(decoration.shadows, isEmpty);
      expect(
        (decoration.shape as RoundedRectangleBorder).borderRadius,
        BorderRadius.circular(t.radius.xl),
      );
    }
    await tester.enterText(inputs.first, '123');
    await tester.pumpAndSettle();
    expect(tester.getSize(shells.first).height, t.controlMetrics.heightMd);
    expect(
      tester.getSize(find.byType(IconButton)).height,
      greaterThanOrEqualTo(t.controlMetrics.heightMd),
    );
    await tester.tap(find.byTooltip('Clear'));
    await tester.pump();
    expect(find.text('123'), findsNothing);
    await tester.enterText(inputs.last, '0');
    await tester.pumpAndSettle();
    expect(find.text('Invalid'), findsOneWidget);
    expect(tester.getSize(shells.last).height, t.controlMetrics.heightMd);
    final border =
        tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: shells.last,
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    expect(border.borderRadius, BorderRadius.circular(t.radius.xl));
    expect(border.border!.top.color, t.semantic.error);
    expect(border.border!.top.width, t.controlMetrics.focusBorderWidth);
  });

  testWidgets('dropdown and field align and multiline content can grow', (
    tester,
  ) async {
    String? selected;
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const StarryTextField(),
            StarryDropdown<String>(
              hint: 'Type',
              items: const [StarryDropdownItem(value: 'a', label: 'A')],
              onSelected: (v) => selected = v,
            ),
            const StarryTextField(maxLines: 3),
          ],
        ),
      ),
    );
    final fields = find.byType(TextField);
    expect(
      tester.getTopLeft(fields.first).dx,
      tester.getTopLeft(find.text('Type')).dx,
    );
    expect(
      tester.getSize(find.byType(StarryDropdown<String>)).height,
      t.controlMetrics.heightMd,
    );
    expect(
      tester.getSize(fields.last).height,
      greaterThan(t.controlMetrics.heightMd),
    );
    final trigger = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(StarryDropdown<String>),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect(
      (trigger.decoration as BoxDecoration).borderRadius,
      BorderRadius.circular(t.radius.xl),
    );
    await tester.tap(find.text('Type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A'));
    await tester.pumpAndSettle();
    expect(selected, 'a');
  });

  testWidgets('compact actions retain padded targets and search geometry', (
    tester,
  ) async {
    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        StarryButton(label: 'Save', onPressed: () {}),
        StarrySearchInput(onSearch: () {}, searchButtonText: 'Go'),
      ],
    );
    for (final form in [false, true]) {
      await tester.pumpWidget(_host(child, form: form));
      final buttons = find.byType(TextButton);
      final style = tester.widget<TextButton>(buttons.first).style!;
      expect(
        style.minimumSize!.resolve({})!.height,
        form ? t.controlMetrics.heightMd : t.controlMetrics.controlHeight,
      );
      expect(style.shape!.resolve({}), isA<StadiumBorder>());
      expect(
        tester.getSize(buttons.first).height,
        greaterThanOrEqualTo(t.controlMetrics.minTouchTarget),
      );
      expect(
        tester.getSize(find.byType(StarryInputShell)).height,
        t.controlMetrics.controlHeight,
      );
      expect(
        tester.getSize(buttons.last).height,
        StarryInputShell.concentricInnerHeight(t),
      );
      expect(
        tester.widget<TextButton>(buttons.last).style!.shape!.resolve({}),
        isA<StadiumBorder>(),
      );
    }
  });
}
