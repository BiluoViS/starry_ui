import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';
// StarrySwipeable is an internal primitive; only StarrySwipeAction is public.
import 'package:starry_ui/src/interactions/starry_swipeable.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: Center(child: child)),
  );
}

List<StarrySwipeAction> _actions(
  StarryTokens tokens, {
  VoidCallback? onDelete,
}) {
  final s = tokens.semantic;
  return <StarrySwipeAction>[
    StarrySwipeAction(
      label: '删除',
      icon: Icons.delete_outline,
      backgroundColor: s.error,
      foregroundColor: s.onError,
      onTap: onDelete ?? () {},
    ),
  ];
}

void main() {
  final tokens = StarryTokens.light;

  group('StarrySwipeable', () {
    testWidgets('renders child content', (tester) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 320,
            child: StarrySwipeable(
              actions: _actions(tokens),
              child: const SizedBox(height: 60, child: Text('row body')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('row body'), findsOneWidget);
    });

    testWidgets(
      'swiping left reveals the action, tapping it fires and closes',
      (tester) async {
        var deleted = false;
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 320,
              child: StarrySwipeable(
                actions: _actions(tokens, onDelete: () => deleted = true),
                child: const SizedBox(height: 60, child: Text('row body')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Drag the content left far enough to open the action row.
        await tester.drag(find.text('row body'), const Offset(-120, 0));
        await tester.pumpAndSettle();

        expect(find.text('删除'), findsOneWidget);
        await tester.tap(find.text('删除'));
        await tester.pumpAndSettle();
        expect(deleted, isTrue);
      },
    );

    testWidgets(
      'compact drawer keeps the full action hit target at large text scale',
      (tester) async {
        var calls = 0;
        await tester.pumpWidget(
          _host(
            MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: SizedBox(
                width: 68,
                height: 48,
                child: StarrySlidableDrawer(
                  actions: _actions(tokens, onDelete: () => calls++),
                  child: const ColoredBox(
                    color: Colors.transparent,
                    key: Key('body'),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.bySemanticsLabel('删除'), findsNothing);
        await tester.drag(find.byKey(const Key('body')), const Offset(-100, 0));
        await tester.pumpAndSettle();
        final action = find.bySemanticsLabel('删除');
        expect(tester.getSize(action), const Size(64, 48));
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(find.bySemanticsLabel('删除'), findsNothing);
      },
    );

    testWidgets(
      'revoking actions while open restores the whole row without dispatch',
      (tester) async {
        var calls = 0;
        late StateSetter rebuild;
        var enabled = true;
        final body = find.byKey(const Key('live-body'));
        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (context, update) {
                rebuild = update;
                return SizedBox(
                  width: 260,
                  height: 52,
                  child: StarrySlidableDrawer(
                    actions: enabled
                        ? _actions(tokens, onDelete: () => calls++)
                        : [],
                    child: const ColoredBox(
                      color: Colors.transparent,
                      key: Key('live-body'),
                      child: SizedBox.expand(),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        final closed = tester.getRect(body);
        await tester.drag(body, const Offset(-120, 0));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('删除'), findsOneWidget);
        rebuild(() => enabled = false);
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('删除'), findsNothing);
        expect(tester.getRect(body), closed);
        expect(calls, 0);
      },
    );
    testWidgets(
      'revoking a closing action cannot dispatch its stale callback',
      (tester) async {
        var calls = 0;
        late StateSetter rebuild;
        var enabled = true;
        final body = find.byKey(const Key('pending-body'));
        final initial = _actions(tokens, onDelete: () => calls++);
        await tester.pumpWidget(
          _host(
            StatefulBuilder(
              builder: (context, update) {
                rebuild = update;
                return SizedBox(
                  width: 260,
                  height: 52,
                  child: StarrySlidableDrawer(
                    actions: enabled ? initial : _actions(tokens),
                    child: const ColoredBox(
                      color: Colors.transparent,
                      key: Key('pending-body'),
                      child: SizedBox.expand(),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        final closed = tester.getRect(body);
        await tester.drag(body, const Offset(-120, 0));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('删除'));
        rebuild(() => enabled = false);
        await tester.pumpAndSettle();
        expect(calls, 0);
        expect(tester.getRect(body), closed);
        expect(find.bySemanticsLabel('删除'), findsNothing);
      },
    );
    testWidgets('no actions disables swipe (action never appears)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 320,
            child: StarrySwipeable(
              actions: const <StarrySwipeAction>[],
              child: const SizedBox(height: 60, child: Text('row body')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.text('row body'), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(find.text('删除'), findsNothing);
    });
  });

  group('StarrySlidableDrawer', () {
    testWidgets('delegates to StarrySwipeable and reveals inset action chips', (
      tester,
    ) async {
      var deleted = false;
      await tester.pumpWidget(
        _host(
          SizedBox(
            width: 360,
            child: StarrySlidableDrawer(
              actions: _actions(tokens, onDelete: () => deleted = true),
              child: const SizedBox(height: 60, child: Text('drawer body')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(StarrySwipeable), findsOneWidget);
      expect(find.text('drawer body'), findsOneWidget);

      await tester.drag(find.text('drawer body'), const Offset(-120, 0));
      await tester.pumpAndSettle();

      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      expect(deleted, isTrue);
    });
  });
}
