import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  const timestamp = '06:33';
  void noop() {}
  List<StarryMessageActionItem> actions(VoidCallback remove) => [
    StarryMessageActionItem(
      id: 'copy',
      icon: Icons.copy,
      label: 'Copy Markdown',
      onPressed: noop,
    ),
    StarryMessageActionItem(
      id: 'regen',
      icon: Icons.refresh,
      label: 'Regenerate',
      onPressed: noop,
    ),
    StarryMessageActionItem(
      id: 'usage',
      icon: Icons.data_usage,
      label: 'Generation usage',
      inlineLabel: 'Usage 12.4K',
      onPressed: noop,
    ),
    StarryMessageActionItem(
      id: 'delete',
      icon: Icons.delete_outline,
      label: 'Delete this item',
      confirmationLabel: 'Confirm deletion',
      onPressed: remove,
    ),
    StarryMessageActionItem(
      id: 'share',
      icon: Icons.share,
      label: 'System share',
      overflowOnly: true,
      onPressed: noop,
    ),
  ];
  Widget host(
    List<StarryMessageActionItem> items, {
    double width = 790,
    bool alignEnd = false,
    bool dark = false,
    double scale = 1,
    bool rtl = false,
    bool revealed = true,
    TargetPlatform platform = TargetPlatform.windows,
  }) {
    return MaterialApp(
      theme: (dark ? AppTheme.dark() : AppTheme.light()).copyWith(
        platform: platform,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: Align(
                alignment: Alignment.topLeft,
                child: SingleChildScrollView(
                  child: SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        StarryMessageActionBar(
                          items: items,
                          moreLabel: 'More',
                          timestamp: timestamp,
                          alignEnd: alignEnd,
                          revealed: revealed,
                        ),
                        const Text('next message'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  for (final dark in [false, true]) {
    testWidgets('outline order, natural timestamp and hit targets dark=$dark', (
      tester,
    ) async {
      await tester.pumpWidget(host(actions(noop), dark: dark, alignEnd: true));
      expect(
        tester.getRect(find.text(timestamp)).right,
        lessThan(tester.getRect(find.byTooltip('Copy Markdown')).left),
      );
      expect(tester.getSize(find.byTooltip('Copy Markdown')).width, 32);
      expect(tester.getSize(find.byTooltip('More')).height, 32);
      final compact = tester
          .element(find.byTooltip('More'))
          .starryTokens
          .controlMetrics
          .compactMessageActionGlyph;
      expect(compact, 12);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.more_horiz_rounded)).size,
        compact,
      );
      expect(find.bySemanticsLabel('Generation usage'), findsOneWidget);
      await tester.pumpWidget(host(actions(noop), dark: dark));
      expect(
        tester.getRect(find.text(timestamp)).left,
        greaterThan(tester.getRect(find.byTooltip('Delete this item')).right),
      );
      expect(
        tester.getRect(find.text(timestamp)).right,
        lessThan(tester.getRect(find.byTooltip('More')).left),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'compact, large text and RTL: all suffix actions reachable, destructive overflow requires confirmation',
    (tester) async {
      int deleted = 0;
      await tester.pumpWidget(
        host(
          actions(() => deleted++),
          width: 162,
          rtl: true,
          scale: 2,
          platform: TargetPlatform.android,
          revealed: false,
        ),
      );
      expect(find.byTooltip('More'), findsOneWidget);
      expect(
        tester.getRect(find.byTooltip('More')).left,
        greaterThanOrEqualTo(0),
      );
      final y = tester.getTopLeft(find.text('next message')).dy;
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.text('Generation usage'), findsOneWidget);
      expect(find.text('System share'), findsOneWidget);
      await tester.tap(find.text('Delete this item'));
      await tester.pumpAndSettle();
      expect(deleted, 0);
      expect(find.byTooltip('Confirm deletion'), findsOneWidget);
      expect(tester.getTopLeft(find.text('next message')).dy, y);
      await tester.tap(find.byTooltip('Confirm deletion'));
      await tester.pumpAndSettle();
      expect(deleted, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'inline confirmation supports cancellation and invokes only on the second click',
    (tester) async {
      int deleted = 0;
      await tester.pumpWidget(host(actions(() => deleted++)));
      await tester.tap(find.byTooltip('Delete this item'));
      await tester.pumpAndSettle();
      expect(deleted, 0);
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(deleted, 0);
      await tester.tap(find.byTooltip('Delete this item'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Confirm deletion'));
      await tester.pumpAndSettle();
      expect(deleted, 1);
    },
  );

  testWidgets('cancelling a pending preview discards its late confirmation', (
    tester,
  ) async {
    var calls = 0;
    final preview = Completer<StarryMessageActionConfirmation?>();
    await tester.pumpWidget(
      host([
        StarryMessageActionItem(
          id: 'truncate',
          icon: Icons.content_cut,
          label: 'Truncate',
          prepareConfirmation: () => preview.future,
        ),
      ]),
    );
    await tester.tap(find.byTooltip('Truncate'));
    await tester.pump();
    expect(find.byTooltip('Cancel'), findsOneWidget);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pump();
    preview.complete(
      StarryMessageActionConfirmation(
        choices: [
          StarryMessageActionChoice(
            label: 'Confirm truncate',
            onPressed: () {
              calls++;
              return null;
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Confirm truncate'), findsNothing);
    expect(find.byTooltip('Truncate'), findsOneWidget);
    expect(calls, 0);
  });
  testWidgets(
    'historical row reveals on hover and keyboard focus without moving the next message',
    (tester) async {
      await tester.pumpWidget(host(actions(noop), revealed: false));
      await tester.pumpAndSettle();
      final y = tester.getTopLeft(find.text('next message')).dy;
      AnimatedOpacity opacity() => tester.widget<AnimatedOpacity>(
        find.descendant(
          of: find.byType(StarryMessageActionBar),
          matching: find.byType(AnimatedOpacity),
        ),
      );
      expect(opacity().opacity, 0);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(750, 400));
      await mouse.moveTo(tester.getCenter(find.byTooltip('Copy Markdown')));
      await tester.pumpAndSettle();
      expect(opacity().opacity, 1);
      await mouse.moveTo(const Offset(750, 400));
      await tester.pumpAndSettle();
      expect(opacity().opacity, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(opacity().opacity, 1);
      expect(tester.getTopLeft(find.text('next message')).dy, y);
      await mouse.removePointer();
    },
  );

  testWidgets(
    'open menu rechecks live capability if selected action is disabled',
    (tester) async {
      int calls = 0;
      List<StarryMessageActionItem> build(bool enabled) => [
        StarryMessageActionItem(
          id: 'key',
          icon: Icons.save,
          label: 'Write',
          onPressed: enabled ? () => calls++ : null,
          overflowOnly: true,
        ),
      ];
      await tester.pumpWidget(host(build(true)));
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(host(build(false)));
      await tester.pumpAndSettle();
      final row = find.text('Write');
      expect(row, findsOneWidget);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(calls, 0);
    },
  );
  testWidgets('first keyboard activation arms delete without dispatching it', (
    tester,
  ) async {
    int deletes = 0;
    await tester.pumpWidget(
      host([
        StarryMessageActionItem(
          id: 'remove',
          icon: Icons.delete_outline,
          label: 'Remove',
          confirmationLabel: 'Really remove?',
          onPressed: () => deletes++,
        ),
      ]),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(deletes, 0);
    expect(find.byTooltip('Really remove?'), findsOneWidget);
  });
  testWidgets(
    'confirm hint is visible, announced and wraps on narrow RTL after overflow',
    (tester) async {
      const hint =
          'Changing chat history does not undo commands, file changes or other external actions.';
      final semantics = tester.ensureSemantics();

      int calls = 0;
      await tester.pumpWidget(
        host(
          [
            StarryMessageActionItem(
              id: 'remove',
              icon: Icons.delete_outline,
              label: 'Remove',
              confirmationLabel: 'Really remove?',
              confirmationHint: hint,
              onPressed: () => calls++,
              overflowOnly: true,
            ),
          ],
          width: 162,
          rtl: true,
          scale: 2,
          platform: TargetPlatform.android,
        ),
      );
      expect(find.text(hint), findsNothing);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.bySemanticsLabel(hint), findsOneWidget);
      expect(tester.getSize(find.text(hint)).height, greaterThan(48));
      expect(tester.getSize(find.text(hint)).width, lessThanOrEqualTo(162));
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.text(hint), findsNothing);
      semantics.dispose();
    },
  );
  testWidgets(
    '390dp touch viewport uses a bottom sheet with no hover prerequisite',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 700);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var selected = 0;
      await tester.pumpWidget(
        host(
          [
            StarryMessageActionItem(
              id: 'details',
              icon: Icons.info_outline,
              label: 'Show details',
              inlineLabel: 'Usage 12.4K',
              overflowOnly: true,
              onPressed: () => selected++,
            ),
          ],
          width: 390,
          platform: TargetPlatform.android,
          revealed: false,
        ),
      );
      expect(tester.getSize(find.byTooltip('More')).height, greaterThan(48));
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('Usage 12.4K'), findsOneWidget);
      await tester.tap(find.text('Show details'));
      await tester.pumpAndSettle();
      expect(selected, 1);
      expect(find.byType(BottomSheet), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
