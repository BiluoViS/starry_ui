import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

Widget _host(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: Center(child: child)),
  );
}

BoxDecoration _surfaceDecoration(WidgetTester tester, Finder root) {
  final container = tester
      .widgetList<Container>(
        find.descendant(of: root, matching: find.byType(Container)),
      )
      .firstWhere(
        (c) =>
            c.decoration is BoxDecoration &&
            (c.decoration! as BoxDecoration).border != null,
      );
  return container.decoration! as BoxDecoration;
}

void main() {
  final tokens = StarryTokens.light;

  testWidgets(
    'interactive surface paints actual hover and keyboard focus ink',
    (tester) async {
      const key = ValueKey('surface-probe');
      var calls = 0;
      await tester.pumpWidget(
        _host(
          RepaintBoundary(
            key: key,
            child: StarrySurface(
              elevated: false,
              onTap: () => calls++,
              child: const SizedBox(width: 100, height: 100),
            ),
          ),
        ),
      );
      final root = find.byKey(key);
      Future<int?> pixel() => tester.runAsync(() async {
        final box = tester.renderObject<RenderRepaintBoundary>(root);
        final image = await box.toImage();
        try {
          final data = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          final center = (image.height ~/ 2) * image.width + image.width ~/ 2;
          return data!.getUint32(center * 4);
        } finally {
          image.dispose();
        }
      });
      final rest = await pixel();
      expect(rest, isNotNull);
      final mouse = await tester.createGesture(
        kind: ui.PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: const Offset(0, 0));
      await mouse.moveTo(tester.getCenter(root));
      await tester.pumpAndSettle();
      expect(await pixel(), isNot(rest));
      await mouse.moveTo(const Offset(0, 0));
      await tester.pumpAndSettle();
      expect(await pixel(), rest);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(await pixel(), isNot(rest));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(calls, 1);
      await mouse.removePointer();
    },
  );

  testWidgets('small interactive surface keeps actual full-size hit host', (
    tester,
  ) async {
    var calls = 0;
    const childKey = ValueKey('visible-small-child');
    await tester.pumpWidget(
      _host(
        StarrySurface(
          onTap: () => calls++,
          child: const SizedBox(key: childKey, width: 32, height: 32),
        ),
      ),
    );
    final ink = find.byType(InkWell);
    expect(tester.getSize(ink).shortestSide, greaterThanOrEqualTo(48));
    expect(tester.getSize(find.byKey(childKey)), const Size(32, 32));
    await tester.tapAt(tester.getCenter(ink) + const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  group('StarrySurface primitive', () {
    testWidgets('paints radius.lg + solid border + level2 by default', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const StarrySurface(child: SizedBox(width: 40, height: 40))),
      );
      await tester.pumpAndSettle();

      final deco = _surfaceDecoration(tester, find.byType(StarrySurface));
      expect(deco.color, tokens.semantic.surface);
      expect(deco.borderRadius, BorderRadius.circular(tokens.radius.lg));
      expect((deco.border! as Border).top.color, tokens.semantic.border);
      expect(deco.boxShadow, tokens.elevation.level2);
    });

    testWidgets('omits the drop shadow when elevated is false', (tester) async {
      await tester.pumpWidget(
        _host(
          const StarrySurface(
            elevated: false,
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final deco = _surfaceDecoration(tester, find.byType(StarrySurface));
      expect(deco.boxShadow, isNull);
    });

    testWidgets('treats a transparent border as no border, without insetting', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const StarrySurface(
            borderColor: Colors.transparent,
            child: SizedBox(width: 40, height: 40),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(StarrySurface),
              matching: find.byType(Container),
            )
            .first,
      );
      final deco = container.decoration! as BoxDecoration;
      expect(deco.border, isNull);
      expect(
        tester.getSize(find.byType(StarrySurface)),
        const Size(40, 40),
        reason: 'transparent border must not reserve layout padding',
      );
    });

    testWidgets('wraps in a button-semantic InkWell when onTap is set', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          StarrySurface(
            onTap: () => taps++,
            child: const SizedBox(width: 40, height: 40),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(StarrySurface),
          matching: find.byType(InkWell),
        ),
        findsOneWidget,
      );
      final semantics = tester.widget<Semantics>(
        find
            .descendant(
              of: find.byType(StarrySurface),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(semantics.properties.button, isTrue);

      await tester.tap(find.byType(InkWell));
      expect(taps, 1);
    });
  });
}
