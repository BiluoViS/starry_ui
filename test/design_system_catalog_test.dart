import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/main.directories.g.dart' as book;
import 'package:starry_ui/starry_ui.dart';
import 'package:widgetbook/widgetbook.dart';

import 'design_system_widgets.dart';

Iterable<WidgetbookComponent> _walk(Iterable<WidgetbookNode> nodes) sync* {
  for (final node in nodes) {
    if (node is WidgetbookComponent) {
      yield node;
    } else if (node.children != null) {
      yield* _walk(node.children!);
    }
  }
}

void main() {
  final entries = {
    for (final c in _walk(book.directories.where((n) => n.name != 'Internal')))
      c.name.split('<').first: c,
  };
  test('internal demos are isolated from the public catalog', () {
    final internal = book.directories.singleWhere((n) => n.name == 'Internal');
    final names = _walk([internal]).map((c) => c.name.split('<').first);
    expect(
      names,
      unorderedEquals([
        'StarryAiButton',
        'StarryPulsingWidget',
        'StarryRotatingWidget',
        'StarryScalingWidget',
        'StarryStateLayer',
        'StarryPageWrapper',
        'StarryAssetCard',
        'StarryIdentityRow',
        'StarryEmojiText',
      ]),
    );
    expect(names.where(entries.containsKey), isEmpty);
  });
  test('all stable widget entry points have generated catalog entries', () {
    for (final type in publicWidgets) {
      final name = type.toString().split('<').first;
      expect(entries[name]?.useCases, isNotEmpty, reason: name);
    }
  });
  for (final type in <Type>[
    StarryCheckbox,
    StarryInlineNotice,
    StarrySelectionPanel,
    StarrySettingsLayout,
    StarryActionBar,
    StarryDialog,
    StarryLoadingIndicator,
    StarrySurface,
    StarryMasonryCard,
    SliverMasonryFeed,
    StarryAmbientBackground,
    StarryContentSectionTheme,
    StarryGroupAction,
    StarryGroupDivider,
    StarryPaneDivider,
    StarryResponsiveBuilder,
    StarryPageTopBarScope,
    StarryWorkflowSummary,
    StarryMarkdown,
    StarryUnverifiedImage,
    StarrySelectableSlidableCard,
  ]) {
    testWidgets(
      '$type has an interactive playground and renders in narrow and wide hosts',
      (tester) async {
        final cases = entries[type.toString()]!.useCases;
        expect(cases.where((c) => c.name == 'Playground'), hasLength(1));
        final example = cases.singleWhere((c) => c.name == 'All Variants');
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final dark in [false, true]) {
          tester.view.physicalSize = dark
              ? const Size(320, 568)
              : const Size(1200, 800);
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.dark() : AppTheme.light(),
              home: Scaffold(body: Builder(builder: example.builder)),
            ),
          );
          await tester.pump(const Duration(milliseconds: 350));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        }
      },
    );
  }
}
