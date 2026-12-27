import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

import 'starry_markdown_contract_test.dart' show host, richText;

void main() {
  testWidgets(
    'no override keeps the standalone reading code surface unchanged',
    (tester) async {
      await tester.pumpWidget(
        host(
          StarryMarkdown(
            document: StarryMarkdownDocument.parse('```python\nprint(42)\n```'),
          ),
        ),
      );
      final shell = tester.widget<StarrySurface>(find.byType(StarrySurface));
      final tokens = tester.element(find.byType(StarrySurface)).starryTokens;
      expect(shell.borderRadius, BorderRadius.circular(tokens.radius.xl));
      expect(shell.elevated, isFalse);
      expect(shell.clipBehavior, Clip.none);
      expect(
        tester
            .widget<StarryCodeBlock>(find.byType(StarryCodeBlock))
            .shellBuilder,
        isNull,
      );
    },
  );

  for (final width in [262.0, 610.0]) {
    testWidgets(
      'optional paint-only shell preserves code layout and text at $width',
      (tester) async {
        final code = 'print("${"words " * 45}")\n';
        Future<void> pump(StarryCodeBlockShellBuilder? shell) =>
            tester.pumpWidget(
              host(
                StarryCodeBlock(
                  code: code,
                  language: 'python',
                  softWrap: false,
                  showWrapToggle: true,
                  shellBuilder: shell,
                ),
                width: width,
              ),
            );
        await pump(null);
        final block = find.byType(StarryCodeBlock);
        final text = richText(code);
        Rect relative(Finder target) =>
            tester.getRect(target).shift(-tester.getTopLeft(block));
        final originalSize = tester.getSize(block);
        final originalText = relative(text);
        final originalTool = relative(find.byTooltip('Wrap lines'));
        final originalSpan = tester.widget<RichText>(text).text;

        await pump(
          (_, child) =>
              DecoratedBox(decoration: const BoxDecoration(), child: child),
        );

        expect(tester.getSize(block), originalSize);
        expect(relative(text), originalText);
        expect(relative(find.byTooltip('Wrap lines')), originalTool);
        expect(tester.widget<RichText>(text).text, originalSpan);
        expect(find.byType(StarrySurface), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'only a standalone code card requests the host shell, not nested code or Mermaid',
    (tester) async {
      const content =
          '```python\nprint(42)\n```\n\n'
          '> ```python\n> print(27)\n> ```\n\n'
          '```mermaid\nflowchart LR\nA --> B\n```';
      var invocations = 0;
      await tester.pumpWidget(
        host(
          StarryMarkdown(
            document: StarryMarkdownDocument.parse(content),
            independentCodeShellBuilder: (_, child) {
              invocations++;
              return KeyedSubtree(
                key: const ValueKey('pretend-chat-shell'),
                child: child,
              );
            },
          ),
        ),
      );
      expect(invocations, 1);
      expect(find.byKey(const ValueKey('pretend-chat-shell')), findsOneWidget);
      expect(find.byType(StarryCodeBlock), findsNWidgets(2));
      expect(find.byType(StarrySurface), findsOneWidget);
    },
  );
}
