import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  testWidgets('only form groups adopt the larger card corners', (tester) async {
    final t = StarryTokens.light;
    const card = StarryGroupCard(children: [Text('Group')]);
    for (final form in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: form ? const StarryFormScope(child: card) : card,
          ),
        ),
      );
      final clip = tester.widget<ClipRRect>(
        find
            .descendant(
              of: find.byType(StarryGroupCard),
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      expect(
        clip.borderRadius,
        BorderRadius.circular(form ? t.radius.xl : t.radius.lg),
      );
    }
  });

  testWidgets('settings constrain a wide pane and align toggle with fields', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var toggled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: StarrySettingsLayout(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const StarryTextField(label: 'Endpoint'),
                StarrySettingsTile.toggle(
                  title: 'Toggle',
                  value: false,
                  onChanged: (v) => toggled = v,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final field = tester.getRect(find.byType(StarryTextField));
    expect(field.width, StarryTokens.dark.breakpoints.medium);
    expect(field.center.dx, 720);
    expect(tester.getTopLeft(find.text('Toggle')).dx, field.left);
    final ink = tester.widget<InkWell>(
      find
          .descendant(
            of: find.byType(StarrySettingsTile),
            matching: find.byType(InkWell),
          )
          .first,
    );
    expect(
      ink.overlayColor!.resolve({WidgetState.hovered}),
      isNot(Colors.transparent),
    );
    expect(
      ink.borderRadius,
      BorderRadius.circular(StarryTokens.dark.radius.lg),
    );
    await tester.tap(find.text('Toggle'));
    expect(toggled, isTrue);
  });
  testWidgets('editor pins title and actions while scrolling long content', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StarryDialog.form(
            title: 'Editor',
            content: Column(
              children: List.generate(80, (i) => Text('Field $i')),
            ),
            actions: [
              StarryDialogAction(
                label: 'Save',
                primary: true,
                onPressed: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final shape =
        tester.widget<Dialog>(find.byType(Dialog)).shape
            as RoundedRectangleBorder;
    expect(
      shape.borderRadius,
      BorderRadius.circular(StarryTokens.light.radius.xxl),
    );
    final button = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Save'),
    );
    expect(button.style!.shape!.resolve({}), isA<StadiumBorder>());
    final title = tester.getCenter(find.text('Editor'));
    final save = tester.getCenter(find.text('Save'));
    await tester.drag(find.text('Field 2'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Editor')), title);
    expect(tester.getCenter(find.text('Save')), save);
    expect(tester.getCenter(find.text('Field 2')).dy, lessThan(title.dy));
  });
}
