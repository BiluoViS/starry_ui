import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('StarryWorkflowSummary', () {
    testWidgets(
      'single row shows name and gray elapsed; no chevron without steps',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const SizedBox(
              width: 360,
              child: StarryWorkflowSummary(
                name: 'Ailore',
                elapsedText: '工作了 49 秒',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ailore'), findsOneWidget);
        expect(find.text('工作了 49 秒'), findsOneWidget);
        expect(find.byIcon(Icons.keyboard_arrow_right_rounded), findsNothing);
        expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('omitted elapsed renders no gray suffix', (tester) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(
            width: 360,
            child: StarryWorkflowSummary(name: 'Ailore'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ailore'), findsOneWidget);
      expect(find.byType(InkWell), findsNothing);
    });

    testWidgets('tap chevron expands only the caller-provided real steps', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(
            width: 360,
            child: StarryWorkflowSummary(
              name: 'Ailore',
              elapsedText: '工作了 49 秒',
              steps: <StarryWorkflowStep>[
                StarryWorkflowStep(
                  icon: Icons.lightbulb_outline,
                  label: '思考已完成',
                ),
                StarryWorkflowStep(
                  icon: Icons.menu_book_outlined,
                  label: '阅读 App.tsx',
                ),
                StarryWorkflowStep(
                  icon: Icons.edit_outlined,
                  label: '编辑 App.tsx',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Collapsed: chevron present, step labels removed from the tree.
      expect(find.byIcon(Icons.keyboard_arrow_right_rounded), findsOneWidget);
      expect(find.text('思考已完成'), findsNothing);
      expect(find.text('阅读 App.tsx'), findsNothing);

      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();

      expect(
        tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns,
        0.25,
      );
      expect(find.text('思考已完成'), findsOneWidget);
      expect(find.text('阅读 App.tsx'), findsOneWidget);
      expect(find.text('编辑 App.tsx'), findsOneWidget);

      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();
      expect(find.text('阅读 App.tsx'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'exposes disclosure state and each expanded step to semantics',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _host(
              const StarryWorkflowSummary(
                name: 'Ailore',
                steps: [StarryWorkflowStep(label: 'The request failed')],
              ),
            ),
          );
          await tester.pumpAndSettle();

          bool? expanded() => tester
              .getSemantics(find.text('Ailore'))
              .flagsCollection
              .isExpanded
              .toBoolOrNull();
          final detail = find.bySemanticsLabel('The request failed');
          expect(expanded(), isFalse);
          expect(detail, findsNothing);

          await tester.tap(find.text('Ailore'));
          await tester.pumpAndSettle();
          expect(expanded(), isTrue);
          expect(detail, findsOneWidget);

          await tester.tap(find.text('Ailore'));
          await tester.pumpAndSettle();
          expect(expanded(), isFalse);
          expect(detail, findsNothing);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets('live steps collapse once on completion and can reopen', (
      tester,
    ) async {
      Widget workflow(bool running) => _host(
        SizedBox(
          width: 360,
          child: StarryWorkflowSummary(
            name: 'Starry',
            elapsedText: '工作 49 秒',
            isRunning: running,
            steps: const [StarryWorkflowStep(label: '读取文件')],
          ),
        ),
      );
      await tester.pumpWidget(workflow(true));
      await tester.pumpAndSettle();
      expect(find.text('读取文件'), findsOneWidget);

      await tester.pumpWidget(workflow(false));
      await tester.pumpAndSettle();
      expect(find.text('读取文件'), findsNothing);
      await tester.tap(find.byType(InkWell));
      await tester.pumpAndSettle();
      await tester.pumpWidget(workflow(false));
      expect(find.text('读取文件'), findsOneWidget);
    });

    for (final manuallyExpanded in [false, true]) {
      testWidgets(
        'manual disclosure $manuallyExpanded survives an ancestor replacement',
        (tester) async {
          final bucket = PageStorageBucket();
          Widget workflow(String messageId, String runId, bool running) =>
              _host(
                PageStorage(
                  bucket: bucket,
                  child: SizedBox(
                    key: ValueKey(messageId),
                    child: StarryWorkflowSummary(
                      key: PageStorageKey('workflow:$runId'),
                      name: 'Starry',
                      isRunning: running,
                      steps: const [StarryWorkflowStep(label: 'read a.txt')],
                    ),
                  ),
                ),
              );
          await tester.pumpWidget(workflow('draft', 'run-1', true));
          await tester.pumpAndSettle();
          await tester.tap(find.byType(InkWell));
          await tester.pumpAndSettle();
          if (manuallyExpanded) {
            await tester.tap(find.byType(InkWell));
            await tester.pumpAndSettle();
          }
          await tester.pumpWidget(workflow('output', 'run-1', false));
          await tester.pumpAndSettle();
          expect(
            find.text('read a.txt'),
            manuallyExpanded ? findsOneWidget : findsNothing,
          );
          await tester.pumpWidget(workflow('other-draft', 'run-2', true));
          await tester.pumpAndSettle();
          expect(find.text('read a.txt'), findsOneWidget);
          await tester.pumpWidget(workflow('other-output', 'run-2', false));
          await tester.pumpAndSettle();
          expect(find.text('read a.txt'), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'F36 manual disclosure $manuallyExpanded survives live and terminal updates',
        (tester) async {
          Widget workflow(bool running) => _host(
            StarryWorkflowSummary(
              name: 'Starry',
              isRunning: running,
              steps: const [StarryWorkflowStep(label: 'read a.txt')],
            ),
          );
          await tester.pumpWidget(workflow(true));
          await tester.pumpAndSettle();
          await tester.tap(find.byType(InkWell));
          await tester.pumpAndSettle();
          if (manuallyExpanded) {
            await tester.tap(find.byType(InkWell));
            await tester.pumpAndSettle();
          }
          for (final running in [true, false, false]) {
            await tester.pumpWidget(workflow(running));
            await tester.pumpAndSettle();
            expect(
              find.text('read a.txt'),
              manuallyExpanded ? findsOneWidget : findsNothing,
            );
            expect(
              tester
                  .widget<AnimatedRotation>(find.byType(AnimatedRotation))
                  .turns,
              manuallyExpanded ? 0.25 : 0,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'chevron follows elapsed and expansion has intermediate sizes',
      (tester) async {
        await tester.pumpWidget(
          _host(
            const SizedBox(
              width: 640,
              child: StarryWorkflowSummary(
                name: 'Starry',
                elapsedText: '工作 49 秒',
                steps: [
                  StarryWorkflowStep(label: '读取文件'),
                  StarryWorkflowStep(label: '确认结果'),
                ],
              ),
            ),
          ),
        );
        final arrow = tester.getRect(
          find.byIcon(Icons.keyboard_arrow_right_rounded),
        );
        final elapsed = tester.getRect(find.text('工作 49 秒'));
        expect(arrow.left - elapsed.right, inInclusiveRange(0, 8));
        final collapsed = tester
            .getSize(find.byType(StarryWorkflowSummary))
            .height;
        await tester.tap(find.byType(InkWell));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 75));
        final intermediate = tester
            .getSize(find.byType(StarryWorkflowSummary))
            .height;
        await tester.pumpAndSettle();
        final expanded = tester
            .getSize(find.byType(StarryWorkflowSummary))
            .height;
        expect(intermediate, greaterThan(collapsed));
        expect(intermediate, lessThan(expanded));
        await tester.tap(find.byType(InkWell));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 75));
        expect(
          tester.getSize(find.byType(StarryWorkflowSummary)).height,
          inExclusiveRange(collapsed, expanded),
        );
        await tester.pumpAndSettle();
        expect(find.text('读取文件'), findsNothing);
      },
    );

    testWidgets(
      'narrow header keeps chevron visible and reduced motion settles',
      (tester) async {
        await tester.pumpWidget(
          _host(
            MediaQuery(
              data: const MediaQueryData(disableAnimations: true),
              child: const SizedBox(
                width: 160,
                child: StarryWorkflowSummary(
                  name: '一个很长的助手名称',
                  elapsedText: '工作 49 秒',
                  steps: [StarryWorkflowStep(label: '读取文件')],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byType(InkWell));
        await tester.pumpAndSettle();
        expect(find.text('读取文件'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
