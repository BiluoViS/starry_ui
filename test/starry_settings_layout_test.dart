import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  testWidgets('group rules align with labels and preserve row spacing', (
    tester,
  ) async {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      for (final full in [false, true]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: StarryGroupCard(
                padding: EdgeInsets.zero,
                fullWidthDividers: full,
                children: const [
                  StarrySettingsTile(title: 'First', dense: true),
                  StarrySettingsTile(title: 'Second', dense: true),
                ],
              ),
            ),
          ),
        );
        final tiles = find.byType(StarrySettingsTile);
        final first = tester.getRect(tiles.first);
        final line = tester.getRect(find.byType(Divider));
        final inset = full
            ? 0.0
            : tester.getTopLeft(find.text('First')).dx - first.left;
        expect(line.left, first.left + inset);
        expect(line.right, first.right - inset);
        final t = tester.element(tiles.first).starryTokens;
        expect(
          tester.getRect(tiles.last).top - first.bottom,
          t.controlMetrics.borderThin,
        );
        expect(
          tester.widget<Divider>(find.byType(Divider)).color!.a,
          lessThan(t.semantic.border.a),
        );
      }
    }
  });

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
  testWidgets('viewport owns no extra scrollable and exposes form scope', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: StarrySettingsLayout.viewport(
            key: const ValueKey('viewport'),
            builder: (context, insets) {
              expect(StarryFormScope.of(context), isTrue);
              return ListView.builder(
                padding: insets,
                itemCount: 200,
                itemBuilder: (_, i) => StarrySettingsTile(title: 'Row $i'),
              );
            },
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('viewport')), findsOneWidget);
    expect(find.byType(Scrollable), findsOneWidget);
    expect(
      tester.getSize(find.byType(StarrySettingsTile).first).width,
      StarryTokens.light.breakpoints.medium,
    );
    expect(find.text('Row 199'), findsNothing);
    await tester.fling(find.byType(ListView), const Offset(0, -600), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Row 0').hitTestable(), findsNothing);
  });

  testWidgets('checkbox indicator delegates one tap and one tab stop to row', (
    tester,
  ) async {
    final events = <String>[];
    final before = FocusNode();
    final after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              TextButton(
                focusNode: before,
                onPressed: () {},
                child: const Text('Before'),
              ),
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
              TextButton(
                focusNode: after,
                onPressed: () {},
                child: const Text('After'),
              ),
              StarryCheckbox(
                semanticLabel: 'Standalone',
                value: false,
                onChanged: (_) => events.add('standalone'),
              ),
            ],
          ),
        ),
      ),
    );
    before.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(after.hasFocus, isTrue);
    expect(events, ['row:true']);
    await tester.tap(find.text('Include'));
    await tester.tapAt(tester.getCenter(find.byType(Checkbox).first));
    await tester.tapAt(tester.getCenter(find.byType(Checkbox).at(1)));
    await tester.tapAt(tester.getCenter(find.byType(Checkbox).last));
    expect(events, ['row:true', 'row:true', 'row:true', 'standalone']);
    expect(find.bySemanticsLabel('Include'), findsOneWidget);
    expect(find.bySemanticsLabel('Standalone'), findsOneWidget);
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
  testWidgets(
    'form keyboard resize retains field focus and text with reachable footer',
    (tester) async {
      tester.view.physicalSize = const Size(620, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final controller = TextEditingController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      var saves = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: StarryDialog.form(
              title: 'Editor',
              content: Column(
                children: [
                  StarryTextField(controller: controller, focusNode: focus),
                  for (var i = 0; i < 30; i++) Text('Field: $i'),
                ],
              ),
              actions: [
                StarryDialogAction(
                  label: 'Save',
                  primary: true,
                  onPressed: () => saves++,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'Unfinished text');
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(controller.text, 'Unfinished text');
      expect(focus.hasFocus, isTrue);
      expect(find.text('Save').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Save'));
      expect(saves, 1);
    },
  );
}
