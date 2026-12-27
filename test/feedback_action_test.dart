import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

Widget host(Widget body) => MaterialApp(
  theme: ThemeData(extensions: [StarryTokens.light]),
  home: Scaffold(body: body),
);

void main() {
  testWidgets('full feedback announces once and does not imply retry', (
    tester,
  ) async {
    var count = 0;
    await tester.pumpWidget(
      host(
        StarryErrorWidget(
          title: 'Session ended',
          announce: true,
          action: StarryFeedbackAction(
            label: 'Sign in',
            onPressed: () => count++,
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.refresh), findsNothing);
    expect(
      tester
          .widgetList<Semantics>(
            find.descendant(
              of: find.byType(StarryErrorWidget),
              matching: find.byType(Semantics),
            ),
          )
          .where((widget) => widget.properties.liveRegion == true),
      hasLength(1),
    );
    await tester.tap(find.text('Sign in'));
    expect(count, 1);
  });

  testWidgets(
    'compact actions preserve explicit role and idle/disabled/busy contract',
    (tester) async {
      var count = 0;
      for (final (enabled, busy) in [
        (false, false),
        (true, true),
        (true, false),
      ]) {
        await tester.pumpWidget(
          host(
            StarryErrorWidget.compact(
              title: 'Outcome unknown',
              action: StarryFeedbackAction(
                label: 'Check original result',
                role: StarryFeedbackActionRole.neutral,
                enabled: enabled,
                busy: busy,
                onPressed: () => count++,
              ),
            ),
          ),
        );
        final button = tester.widget<StarryButton>(find.byType(StarryButton));
        expect(button.variant, StarryButtonVariant.neutral);
        expect(button.loading, busy);
        expect(button.onPressed != null, enabled && !busy);
        await tester.tap(find.byType(StarryButton));
        expect(count, enabled && !busy ? 1 : 0);
      }
    },
  );
  testWidgets('inline feedback keeps the compact text control', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        StarryErrorWidget.compact(
          title: 'Could not load the next page',
          action: StarryFeedbackAction(
            label: 'Retry',
            role: StarryFeedbackActionRole.inline,
            onPressed: () => taps++,
          ),
        ),
      ),
    );
    expect(find.byType(StarryTextButton), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(taps, 1);
  });

  testWidgets(
    'box and sliver wrappers project the same explicit error action',
    (tester) async {
      var taps = 0;
      for (final sliver in [false, true]) {
        for (final busy in [true, false]) {
          final action = StarryFeedbackAction(
            label: 'Check original result',
            role: StarryFeedbackActionRole.inline,
            busy: busy,
            onPressed: () => taps++,
          );
          await tester.pumpWidget(
            host(
              sliver
                  ? CustomScrollView(
                      slivers: [
                        StarrySliverSkeletonOrContent(
                          isLoading: false,
                          isEmpty: false,
                          error: 'Unknown result',
                          errorAction: action,
                          skeletonSliverBuilder: (_) =>
                              const SliverToBoxAdapter(),
                          contentSliverBuilder: (_) =>
                              const SliverToBoxAdapter(),
                        ),
                      ],
                    )
                  : StarrySkeletonOrContent(
                      isLoading: false,
                      isEmpty: false,
                      error: 'Unknown result',
                      errorAction: action,
                      skeletonBuilder: (_) => const SizedBox.shrink(),
                      contentBuilder: (_) => const SizedBox.shrink(),
                    ),
            ),
          );
          final button = tester.widget<StarryTextButton>(
            find.byType(StarryTextButton),
          );
          expect(button.loading, busy);
          expect(button.onPressed != null, !busy);
          await tester.tap(find.byType(StarryTextButton));
          expect(taps, busy ? (sliver ? 1 : 0) : (sliver ? 2 : 1));
        }
      }
    },
  );

  testWidgets('compact action remains reachable by keyboard in a narrow host', (
    tester,
  ) async {
    var count = 0;
    const actionKey = ValueKey('check-result');
    await tester.pumpWidget(
      host(
        Center(
          child: SizedBox(
            width: 280,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: StarryErrorWidget.compact(
                title: 'Pending result',
                announce: true,
                action: StarryFeedbackAction(
                  key: actionKey,
                  label: 'Check status',
                  onPressed: () => count++,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(actionKey), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(count, 1);
  });
  for (final sliver in [false, true]) {
    testWidgets('minimum skeleton time starts with its visible frame $sliver', (
      tester,
    ) async {
      Widget box(String text) =>
          sliver ? SliverToBoxAdapter(child: Text(text)) : Text(text);
      Widget show(bool loading) => host(
        sliver
            ? CustomScrollView(
                slivers: [
                  StarrySliverSkeletonOrContent(
                    isLoading: loading,
                    isEmpty: loading,
                    appearDelay: const Duration(milliseconds: 100),
                    minShowTime: const Duration(milliseconds: 500),
                    skeletonSliverBuilder: (_) => box('skeleton'),
                    contentSliverBuilder: (_) => box('data'),
                  ),
                ],
              )
            : StarrySkeletonOrContent(
                isLoading: loading,
                isEmpty: loading,
                appearDelay: const Duration(milliseconds: 100),
                minShowTime: const Duration(milliseconds: 500),
                skeletonBuilder: (_) => box('skeleton'),
                contentBuilder: (_) => box('data'),
              ),
      );
      await tester.pumpWidget(show(true));
      expect(find.text('skeleton'), findsNothing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('skeleton'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pumpWidget(show(false));
      await tester.pump(const Duration(milliseconds: 470));
      expect(find.text('skeleton'), findsOneWidget);
      expect(find.text('data'), findsNothing);
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('data'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
