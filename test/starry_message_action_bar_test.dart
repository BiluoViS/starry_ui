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
    bool floating = false,
    double? floatingHeight,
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
                      key: const ValueKey('message-parent'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: floatingHeight,
                          child: StarryMessageActionBar(
                            key: const ValueKey('action-bar'),
                            items: items,
                            moreLabel: 'More',
                            timestamp: timestamp,
                            alignEnd: alignEnd,
                            revealed: revealed,
                            floating: floating,
                          ),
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
      expect(
        tester.getSize(find.byTooltip('Copy Markdown')),
        const Size(48, 48),
      );
      expect(tester.getSize(find.byTooltip('More')), const Size(48, 48));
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
    'floating desktop cells are real 48dp pointer and keyboard targets',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        host(
          [
            StarryMessageActionItem(
              id: 'copy',
              icon: Icons.copy,
              label: 'Copy',
              onPressed: () => calls++,
            ),
          ],
          floating: true,
          floatingHeight: 48,
          revealed: false,
        ),
      );
      final nextY = tester.getTopLeft(find.text('next message')).dy;
      final tooltip = find.byTooltip('Copy');
      final ink = find.descendant(of: tooltip, matching: find.byType(InkWell));
      expect(tester.getSize(ink), const Size(48, 48));
      expect(tester.widget<Icon>(find.byIcon(Icons.copy)).size, 12);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(calls, 1);
      // Check real points outside the former 32dp cell on both axes.
      // The shared flat button has rounded visual corners.
      for (final offset in [const Offset(20, 0), const Offset(0, 20)]) {
        await tester.tapAt(
          tester.getCenter(ink) + offset,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
      }
      expect(calls, 3);
      expect(tester.getTopLeft(find.text('next message')).dy, nextY);
    },
  );

  for (final height in [12.0, 32.0]) {
    testWidgets(
      'constrained floating height $height keeps context menu without a clipped target',
      (tester) async {
        var calls = 0;
        await tester.pumpWidget(
          host(
            [
              StarryMessageActionItem(
                id: 'copy',
                icon: Icons.copy,
                label: 'Copy',
                onPressed: () => calls++,
              ),
            ],
            floating: true,
            floatingHeight: height,
          ),
        );
        final nextY = tester.getTopLeft(find.text('next message')).dy;
        expect(find.byTooltip('Copy'), findsNothing);
        expect(find.byTooltip('More'), findsNothing);
        unawaited(
          StarryMessageActionBar.showContextMenu(
            tester.element(find.byKey(const ValueKey('message-parent'))),
            barKey: const ValueKey('action-bar'),
            at: const Offset(10, 10),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Copy'), findsOneWidget);
        await tester.tap(find.text('Copy'));
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(tester.getTopLeft(find.text('next message')).dy, nextY);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'narrow strip with room for one 48dp cell confirms outside the row',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        host([
          StarryMessageActionItem(
            id: 'delete',
            icon: Icons.delete,
            label: 'Delete',
            confirmationLabel: 'Confirm narrow',
            onPressed: () => calls++,
          ),
        ], width: 80),
      );
      expect(tester.getSize(find.byTooltip('Delete')), const Size(48, 48));
      final nextY = tester.getTopLeft(find.text('next message')).dy;
      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect(find.byType(StarryDialog), findsOneWidget);
      expect(calls, 0);
      await tester.tap(find.text('Confirm narrow'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(tester.getTopLeft(find.text('next message')).dy, nextY);
    },
  );

  testWidgets(
    'tight lane context menu opens details without a missing inline anchor',
    (tester) async {
      await tester.pumpWidget(
        host(
          [
            StarryMessageActionItem(
              id: 'usage',
              icon: Icons.info_outline,
              label: 'Usage details',
              detailsBuilder: (_) => const Text('Usage body'),
            ),
          ],
          width: 32,
          floating: true,
          floatingHeight: 48,
        ),
      );
      expect(find.byTooltip('Usage details'), findsNothing);
      unawaited(
        StarryMessageActionBar.showContextMenu(
          tester.element(find.byKey(const ValueKey('message-parent'))),
          barKey: const ValueKey('action-bar'),
          at: const Offset(10, 10),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Usage details'));
      await tester.pumpAndSettle();
      expect(find.text('Usage body'), findsOneWidget);
      expect(find.byType(StarryDialog), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'resize revokes an inline stage instead of shrinking confirmation targets',
    (tester) async {
      var calls = 0;
      final items = [
        StarryMessageActionItem(
          id: 'delete',
          icon: Icons.delete,
          label: 'Delete',
          confirmationLabel: 'Confirm resized',
          onPressed: () => calls++,
        ),
      ];
      await tester.pumpWidget(host(items));
      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Confirm resized'), findsOneWidget);
      await tester.pumpWidget(host(items, width: 80));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Confirm resized'), findsNothing);
      expect(find.byTooltip('Cancel'), findsNothing);
      expect(tester.getSize(find.byTooltip('Delete')), const Size(48, 48));
      expect(calls, 0);
      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect(find.byType(StarryDialog), findsOneWidget);
      await tester.tap(find.text('Confirm resized'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(tester.takeException(), isNull);
    },
  );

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
  StarryMessageActionConfirmation stage(String label, VoidCallback execute) =>
      StarryMessageActionConfirmation(
        title: label,
        choices: [
          StarryMessageActionChoice(
            label: 'Confirm $label',
            onPressed: () {
              execute();
              return null;
            },
          ),
        ],
      );

  List<StarryMessageActionItem> prepareAction(
    Future<StarryMessageActionConfirmation?> Function() prepare,
  ) => [
    StarryMessageActionItem(
      id: 'truncate',
      icon: Icons.content_cut,
      label: 'Truncate',
      prepareConfirmation: prepare,
    ),
  ];

  testWidgets(
    'floating preview cannot survive same-id revocation and reactivation',
    (tester) async {
      final old = Completer<StarryMessageActionConfirmation?>();
      final current = Completer<StarryMessageActionConfirmation?>();
      var oldCalls = 0;
      var currentCalls = 0;
      await tester.pumpWidget(
        host(prepareAction(() => old.future), floating: true),
      );
      await tester.tap(find.byTooltip('Truncate'));
      await tester.pump();
      await tester.pumpWidget(host([], floating: true));
      await tester.pumpWidget(
        host(prepareAction(() => current.future), floating: true),
      );
      await tester.tap(find.byTooltip('Truncate'));
      await tester.pump();

      old.complete(stage('Old preview', () => oldCalls++));
      await tester.pumpAndSettle();
      expect(find.text('Confirm Old preview'), findsNothing);

      current.complete(stage('Current preview', () => currentCalls++));
      await tester.pumpAndSettle();
      expect(find.text('Confirm Current preview'), findsOneWidget);
      await tester.tap(find.text('Confirm Current preview'));
      await tester.pumpAndSettle();
      expect(oldCalls, 0);
      expect(currentCalls, 1);
    },
  );

  testWidgets(
    'revocation does not dismiss another modal above its confirmation',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        host(
          prepareAction(() async => stage('Old dialog', () => calls++)),
          floating: true,
        ),
      );
      await tester.tap(find.byTooltip('Truncate'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm Old dialog'), findsOneWidget);
      final context = tester.element(find.byType(StarryDialog));
      unawaited(
        StarryDialog.show<void>(
          context: context,
          builder: (dialog) => StarryDialog(
            title: 'Independent dialog',
            actions: [
              StarryDialogAction(
                label: 'Close independent dialog',
                onPressed: () => Navigator.of(dialog).pop(),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pumpWidget(host([], floating: true));
      await tester.pumpAndSettle();
      expect(find.text('Independent dialog'), findsOneWidget);
      await tester.tap(find.text('Close independent dialog'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm Old dialog'), findsNothing);
      expect(find.text('next message'), findsOneWidget);
      expect(calls, 0);
    },
  );

  testWidgets('floating revoke dismisses only its own open confirmation', (
    tester,
  ) async {
    var oldCalls = 0;
    var currentCalls = 0;
    await tester.pumpWidget(
      host(
        prepareAction(() async => stage('Old dialog', () => oldCalls++)),
        floating: true,
      ),
    );
    await tester.tap(find.byTooltip('Truncate'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Old dialog'), findsOneWidget);
    await tester.pumpWidget(host([], floating: true));
    await tester.pumpAndSettle();
    expect(find.text('Confirm Old dialog'), findsNothing);
    expect(find.text('next message'), findsOneWidget);

    await tester.pumpWidget(
      host(
        prepareAction(
          () async => stage('Current dialog', () => currentCalls++),
        ),
        floating: true,
      ),
    );
    await tester.tap(find.byTooltip('Truncate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm Current dialog'));
    await tester.pumpAndSettle();
    expect(oldCalls, 0);
    expect(currentCalls, 1);
  });

  testWidgets(
    'late floating choice result cannot replace or clear a new activation',
    (tester) async {
      final oldChoice = Completer<StarryMessageActionConfirmation?>();
      final current = Completer<StarryMessageActionConfirmation?>();
      var oldStarts = 0;
      var staleNextCalls = 0;
      var currentCalls = 0;
      await tester.pumpWidget(
        host(
          prepareAction(
            () async => StarryMessageActionConfirmation(
              choices: [
                StarryMessageActionChoice(
                  label: 'Start preview action',
                  onPressed: () {
                    oldStarts++;
                    return oldChoice.future;
                  },
                ),
              ],
            ),
          ),
          floating: true,
        ),
      );
      await tester.tap(find.byTooltip('Truncate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start preview action'));
      await tester.pumpAndSettle();
      expect(oldStarts, 1);
      await tester.pumpWidget(host([], floating: true));
      await tester.pumpWidget(
        host(prepareAction(() => current.future), floating: true),
      );
      await tester.tap(find.byTooltip('Truncate'));
      await tester.pump();

      oldChoice.complete(stage('Stale next stage', () => staleNextCalls++));
      await tester.pumpAndSettle();
      expect(find.text('Confirm Stale next stage'), findsNothing);
      current.complete(stage('Current preview', () => currentCalls++));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm Current preview'));
      await tester.pumpAndSettle();
      expect(oldStarts, 1);
      expect(staleNextCalls, 0);
      expect(currentCalls, 1);
    },
  );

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
