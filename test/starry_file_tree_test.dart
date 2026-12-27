import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

void main() {
  testWidgets('folders collapse without changing the controlled selection', (
    tester,
  ) async {
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [StarryTokens.light]),
        home: Scaffold(
          body: StarryFileTree(
            paths: const ['SKILL.md', 'references/core.md'],
            selectedPath: 'SKILL.md',
            label: 'Files',
            onSelected: (path) => selected = path,
          ),
        ),
      ),
    );
    await tester.tap(find.text('references'));
    await tester.pump();
    expect(find.text('core.md'), findsNothing);
    expect(selected, isNull);
    await tester.tap(find.text('references'));
    await tester.pump();
    await tester.tap(find.text('core.md'));
    expect(selected, 'references/core.md');
  });

  testWidgets('file buttons can be reached and activated by keyboard', (
    tester,
  ) async {
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [StarryTokens.light]),
        home: Scaffold(
          body: StarryFileTree(
            paths: const ['SKILL.md'],
            selectedPath: null,
            label: 'Files',
            onSelected: (path) => selected = path,
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, 'SKILL.md');
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'deep paths keep a readable label and one full path on narrow screens',
    (tester) async {
      final prefix = List.generate(12, (i) => 'folder$i').join('/');
      final path = '$prefix/readme.md';
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: SizedBox(
              width: 180,
              child: SingleChildScrollView(
                child: MediaQuery(
                  data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                  child: StarryFileTree(
                    paths: [path, path],
                    selectedPath: path,
                    label: 'Files',
                    onSelected: (p) => selected = p,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final leaf = find.text('readme.md');
      await tester.ensureVisible(leaf);
      await tester.pumpAndSettle();
      expect(tester.getSize(leaf).width, greaterThanOrEqualTo(96));
      expect(find.bySemanticsLabel(path), findsOneWidget);
      await tester.tap(leaf);
      expect(selected, path);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'files precede sorted folders and a matching basename is preserved',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: StarryFileTree(
              paths: const ['z/b', 'a/d', 'z', 'a/c', 'z/b', 'b'],
              selectedPath: null,
              label: 'Files',
              onSelected: (_) {},
            ),
          ),
        ),
      );
      Iterable<String?> labels() =>
          tester.widgetList<Text>(find.byType(Text)).map((t) => t.data);
      expect(labels(), ['b', 'z', 'a', 'c', 'd', 'z', 'b']);
      await tester.tap(find.byKey(const ValueKey('z/')));
      await tester.pump();
      expect(labels(), ['b', 'z', 'a', 'c', 'd', 'z']);
    },
  );

  testWidgets(
    'a bounded picker builds only nearby rows and can select the last file',
    (tester) async {
      String? selected;
      final paths = List.generate(
        1000,
        (i) => 'dir${i.toString().padLeft(3, '0')}/item$i',
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SizedBox(
              width: 240,
              height: 260,
              child: StarryFileTree.viewport(
                paths: paths,
                selectedPath: null,
                label: 'Files',
                onSelected: (p) => selected = p,
              ),
            ),
          ),
        ),
      );
      expect(
        find.byType(InkWell, skipOffstage: false).evaluate().length,
        lessThan(24),
      );
      expect(find.text('item999', skipOffstage: false), findsNothing);
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();
      await tester.tap(find.text('item999'));
      expect(selected, paths.last);
      expect(tester.takeException(), isNull);
    },
  );
}
