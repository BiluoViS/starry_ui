import 'package:flutter/gestures.dart';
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
  Widget detailTrack({bool reduced = false}) => _host(
    MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: StarryWorkflowSummary(
        name: 'Details timeline',
        isRunning: true,
        steps: [
          for (final label in ['Thinking', 'Tool', 'Command'])
            StarryWorkflowStep(
              id: label,
              label: label,
              detailsBuilder: (_) => SizedBox(
                height: 88,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Text('$label detail'),
                ),
              ),
            ),
          const StarryWorkflowStep(id: 'tail', label: 'Following step'),
        ],
      ),
    ),
  );

  for (final label in ['Thinking', 'Tool', 'Command']) {
    testWidgets(
      '$label details animate their occupied content height in both directions',
      (tester) async {
        await tester.pumpWidget(detailTrack());
        await tester.pumpAndSettle();
        final row = find.text(label);
        final following = find.text('Following step');
        final details = find.text('$label detail');
        double distance() =>
            tester.getTopLeft(following).dy - tester.getTopLeft(row).dy;
        final closed = distance();
        expect(details, findsNothing);
        await tester.tap(row);
        await tester.pump();
        expect(distance(), closeTo(closed, 0.5));
        await tester.pump(const Duration(milliseconds: 70));
        expect(distance(), greaterThan(closed));
        expect(distance(), lessThan(closed + 88));
        expect(details, findsOneWidget);
        await tester.pumpAndSettle();
        expect(distance(), closeTo(closed + 88, 0.5));
        await tester.tap(row);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 70));
        expect(distance(), greaterThan(closed));
        expect(distance(), lessThan(closed + 88));
        expect(details, findsOneWidget);
        await tester.pumpAndSettle();
        expect(distance(), closeTo(closed, 0.5));
        expect(details, findsNothing);
      },
    );
  }

  testWidgets('reduced motion opens and closes details on the first frame', (
    tester,
  ) async {
    await tester.pumpWidget(detailTrack(reduced: true));
    await tester.pumpAndSettle();
    final details = find.text('Thinking detail');
    await tester.tap(find.text('Thinking'));
    await tester.pump();
    expect(details, findsOneWidget);
    await tester.tap(find.text('Thinking'));
    await tester.pump();
    expect(details, findsNothing);
  });
  Widget groupTrack({
    bool reduced = false,
    TextDirection direction = TextDirection.ltr,
    bool reversed = false,
  }) {
    final children = [
      StarryWorkflowStep(
        id: 'one',
        label: 'First grouped call',
        icon: Icons.terminal,
        detailsBuilder: (_) => const Text('Grouped call output'),
      ),
      const StarryWorkflowStep(
        id: 'failure',
        label: 'Pinned failure',
        keepVisible: true,
        icon: Icons.error_outline,
      ),
      const StarryWorkflowStep(
        id: 'two',
        label: 'Second grouped call',
        icon: Icons.folder,
      ),
    ];
    return _host(
      MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Directionality(
          textDirection: direction,
          child: SizedBox(
            width: 320,
            child: StarryWorkflowSummary(
              name: 'Grouped timeline',
              initiallyExpanded: true,
              steps: [
                StarryWorkflowStep(
                  id: 'group',
                  label: 'Two tools',
                  children: reversed ? children.reversed.toList() : children,
                ),
                const StarryWorkflowStep(id: 'tail', label: 'Tail'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  for (final direction in TextDirection.values) {
    testWidgets('group disclosure animates actual rows ($direction)', (
      tester,
    ) async {
      await tester.pumpWidget(groupTrack(direction: direction));
      await tester.pumpAndSettle();
      final group = find.text('Two tools');
      final first = find.text('First grouped call');
      final second = find.text('Second grouped call');
      final pinned = find.text('Pinned failure');
      double distance() =>
          tester.getTopLeft(find.text('Tail')).dy - tester.getTopLeft(group).dy;
      final closed = distance();
      expect(first, findsNothing);
      expect(second, findsNothing);
      expect(pinned, findsOneWidget);
      await tester.tap(group);
      await tester.pump();
      expect(distance(), closeTo(closed, 0.5));
      await tester.pump(const Duration(milliseconds: 70));
      final intermediate = distance();
      expect(intermediate, greaterThan(closed));
      expect(first, findsOneWidget);
      expect(second, findsOneWidget);
      await tester.pumpAndSettle();
      final opened = distance();
      expect(intermediate, lessThan(opened));
      expect(
        tester.getTopLeft(first).dy,
        lessThan(tester.getTopLeft(pinned).dy),
      );
      expect(
        tester.getTopLeft(pinned).dy,
        lessThan(tester.getTopLeft(second).dy),
      );
      await tester.tap(first);
      await tester.pumpAndSettle();
      final output = find.text('Grouped call output');
      final element = tester.element(output);
      await tester.pumpWidget(groupTrack(direction: direction, reversed: true));
      await tester.pumpAndSettle();
      expect(tester.element(output), same(element));
      expect(
        tester.getTopLeft(second).dy,
        lessThan(tester.getTopLeft(pinned).dy),
      );
      expect(
        tester.getTopLeft(pinned).dy,
        lessThan(tester.getTopLeft(first).dy),
      );
      final expanded = distance();
      await tester.tap(group);
      await tester.pump();
      expect(distance(), closeTo(expanded, 0.5));
      await tester.pump(const Duration(milliseconds: 70));
      expect(distance(), greaterThan(closed));
      expect(distance(), lessThan(expanded));
      expect(first, findsOneWidget);
      expect(pinned, findsOneWidget);
      await tester.pumpAndSettle();
      expect(distance(), closeTo(closed, 0.5));
      expect(first, findsNothing);
      expect(second, findsNothing);
      expect(pinned, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('group reduced motion changes actual rows on first frame', (
    tester,
  ) async {
    await tester.pumpWidget(groupTrack(reduced: true));
    await tester.pumpAndSettle();
    final group = find.text('Two tools');
    final first = find.text('First grouped call');
    final pinned = find.text('Pinned failure');
    expect(first, findsNothing);
    await tester.tap(group);
    await tester.pump();
    expect(first, findsOneWidget);
    await tester.tap(group);
    await tester.pump();
    expect(first, findsNothing);
    expect(pinned, findsOneWidget);
  });
  testWidgets('same-level visible icons share a rail and uniform row rhythm', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        StarryWorkflowSummary(
          name: 'Timeline',
          isRunning: true,
          steps: [
            const StarryWorkflowStep(
              id: 'read',
              label: 'Read fixture',
              icon: Icons.folder,
            ),
            StarryWorkflowStep(
              id: 'cmd',
              label: 'Run fixture',
              icon: Icons.terminal,
              detailsBuilder: (_) => const Text('Fixture details'),
            ),
            const StarryWorkflowStep(
              id: 'think',
              label: 'Think fixture',
              icon: Icons.lightbulb_outline,
            ),
            const StarryWorkflowStep(
              id: 'note',
              label: 'Note',
              content: Text('Inline report'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final a = tester.getCenter(find.byIcon(Icons.folder)).dy;
    final b = tester.getCenter(find.byIcon(Icons.terminal)).dy;
    final c = tester.getCenter(find.byIcon(Icons.lightbulb_outline)).dy;
    expect(b - a, closeTo(c - b, 0.1));
    expect(
      find.byKey(const ValueKey('starry-timeline-previous')),
      findsNWidgets(2),
    );
    expect(
      find.byKey(const ValueKey('starry-timeline-next')),
      findsNWidgets(2),
    );
    await tester.tap(find.text('Run fixture'));
    await tester.pumpAndSettle();
    expect(find.text('Fixture details'), findsOneWidget);
  });

  for (final (dpr, scale, direction) in [
    (1.0, 1.0, TextDirection.ltr),
    (1.25, 1.35, TextDirection.ltr),
    (1.5, 1.75, TextDirection.rtl),
  ]) {
    testWidgets(
      'avatar, first-level markers and rails share X ($dpr/$scale/$direction)',
      (tester) async {
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = Size(480 * dpr, 720 * dpr);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        const avatarKey = ValueKey('portrait');
        await tester.pumpWidget(
          _host(
            MediaQuery(
              data: MediaQueryData(
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: Directionality(
                textDirection: direction,
                child: const SizedBox(
                  width: 320,
                  child: StarryWorkflowSummary(
                    name: 'Timeline',
                    avatar: CircleAvatar(key: avatarKey, radius: 12),
                    initiallyExpanded: true,
                    steps: [
                      StarryWorkflowStep(label: 'Read', icon: Icons.folder),
                      StarryWorkflowStep(
                        label: 'Group',
                        icon: Icons.handyman_outlined,
                        children: [
                          StarryWorkflowStep(
                            label: 'Nested file',
                            icon: Icons.description_outlined,
                          ),
                          StarryWorkflowStep(
                            label: 'Nested command',
                            icon: Icons.terminal,
                          ),
                        ],
                      ),
                      StarryWorkflowStep(
                        label: 'Think',
                        icon: Icons.lightbulb_outline,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final avatarX = tester.getCenter(find.byKey(avatarKey)).dx;
        final topIcons = [
          Icons.folder,
          Icons.handyman_outlined,
          Icons.lightbulb_outline,
        ];
        for (final icon in topIcons) {
          expect(tester.getCenter(find.byIcon(icon)).dx, avatarX);
        }
        final nextRail = find.byKey(const ValueKey('starry-timeline-next'));
        final previousRail = find.byKey(
          const ValueKey('starry-timeline-previous'),
        );
        for (final rails in [nextRail, previousRail]) {
          expect(rails, findsNWidgets(2));
          for (var i = 0; i < 2; i++) {
            expect(tester.getCenter(rails.at(i)).dx, avatarX);
          }
        }
        await tester.tap(find.text('Group'));
        await tester.pumpAndSettle();
        final nestedX = tester.getCenter(find.byIcon(Icons.terminal)).dx;
        expect(
          tester.getCenter(find.byIcon(Icons.description_outlined)).dx,
          nestedX,
        );
        final gap =
            StarryTokens.light.controlMetrics.iconXl +
            StarryTokens.light.spacing.s2;
        expect(nestedX - avatarX, direction == TextDirection.ltr ? gap : -gap);
        for (final rails in [nextRail, previousRail]) {
          final centers = [
            for (var i = 0; i < 3; i++) tester.getCenter(rails.at(i)).dx,
          ];
          expect(centers, unorderedEquals([avatarX, avatarX, nestedX]));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('an open tool keeps its mounted details when it joins a group', (
    tester,
  ) async {
    final original = StarryWorkflowStep(
      id: 'first',
      label: 'First command',
      detailsBuilder: (_) => const Text('Command output'),
    );
    const following = StarryWorkflowStep(id: 'second', label: 'Second command');
    Widget workflow(List<StarryWorkflowStep> steps) => _host(
      StarryWorkflowSummary(name: 'Starry', isRunning: true, steps: steps),
    );
    await tester.pumpWidget(workflow([original]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('First command'));
    await tester.pumpAndSettle();
    final details = find.text('Command output');
    final element = tester.element(details);

    const note = StarryWorkflowStep(id: 'report', label: 'Report');
    await tester.pumpWidget(
      workflow([
        note,
        StarryWorkflowStep(
          id: 'group',
          label: 'Used 2 tools',
          children: [original, following],
        ),
      ]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Second command'), findsOneWidget);
    expect(tester.element(details), same(element));

    await tester.pumpWidget(workflow([note, original]));
    await tester.pumpAndSettle();
    expect(tester.element(details), same(element));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'hover across the row preserves width, reasoning closes when finished',
    (tester) async {
      Widget host(bool active) => _host(
        SizedBox(
          width: 390,
          child: StarryWorkflowSummary(
            name: 'Starry',
            isRunning: true,
            steps: [
              StarryWorkflowStep(
                id: 'r',
                label: 'Reason',
                isActive: active,
                detailsBuilder: (_) => const Text('segment'),
              ),
              const StarryWorkflowStep(label: 'problem', keepVisible: true),
            ],
          ),
        ),
      );
      await tester.pumpWidget(host(true));
      await tester.pumpAndSettle();
      final title = find.text('Reason');
      final arrow = find.byIcon(Icons.chevron_right);
      final before = tester.getTopLeft(arrow);
      final weight = tester.widget<Text>(title).style!.fontWeight!;
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer();
      await mouse.moveTo(tester.getCenter(title) + const Offset(240, 0));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(title).style!.fontWeight!.value,
        greaterThan(weight.value),
      );
      expect(tester.getTopLeft(arrow), before);
      await tester.tap(title);
      await tester.pumpAndSettle();
      expect(find.text('segment'), findsOneWidget);
      await tester.pumpWidget(host(false));
      await tester.pumpAndSettle();
      expect(find.text('segment'), findsNothing);
      await tester.tap(find.text('Starry'));
      await tester.pumpAndSettle();
      expect(title, findsNothing);
      expect(find.text('problem'), findsOneWidget);
    },
  );

  testWidgets(
    'only actionable steps open details without folding the timeline',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          StarryWorkflowSummary(
            name: 'Agent',
            isRunning: true,
            steps: [
              const StarryWorkflowStep(label: 'Note'),
              StarryWorkflowStep(label: 'Command', onTap: () => taps++),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.chevron_right), findsOneWidget);
      await tester.tap(find.text('Note'));
      expect(taps, 0);
      await tester.tap(find.text('Command'));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(find.text('Command'), findsOneWidget);
    },
  );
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
        'manual disclosure $manuallyExpanded resets across phases on ancestor replacement',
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
          await tester.pumpWidget(workflow('replacement', 'run-1', true));
          await tester.pumpAndSettle();
          expect(
            find.text('read a.txt'),
            manuallyExpanded ? findsOneWidget : findsNothing,
          );
          await tester.pumpWidget(workflow('output', 'run-1', false));
          await tester.pumpAndSettle();
          expect(find.text('read a.txt'), findsNothing);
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
        'F36 manual disclosure $manuallyExpanded survives only same phase updates',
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
              running && manuallyExpanded ? findsOneWidget : findsNothing,
            );
            expect(
              tester
                  .widget<AnimatedRotation>(find.byType(AnimatedRotation))
                  .turns,
              running && manuallyExpanded ? 0.25 : 0,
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
