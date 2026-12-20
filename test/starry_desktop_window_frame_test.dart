import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

const _labels = StarryWindowControlLabels(
  minimize: 'Minimize',
  maximize: 'Maximize',
  restore: 'Restore',
  close: 'Close window',
);

Widget _host({
  required StarryDesktopPlatform platform,
  StarryWindowVisualState visualState = StarryWindowVisualState.normal,
  bool isFocused = true,
  bool disableAnimations = false,
  VoidCallback? onMinimize,
  VoidCallback? onToggleMaximize,
  VoidCallback? onClose,
  Widget? leading,
  Widget? actions,
}) {
  final Widget body = StarryDesktopWindowFrame(
    platform: platform,
    visualState: visualState,
    isFocused: isFocused,
    labels: _labels,
    onMinimize: onMinimize ?? () {},
    onToggleMaximize: onToggleMaximize ?? () {},
    onClose: onClose ?? () {},
    dragAreaBuilder: (context, child) => child,
    title: const Text('Starry'),
    leading: leading,
    actions: actions,
    child: const SizedBox.expand(key: ValueKey<String>('content')),
  );
  final Widget frame;
  if (disableAnimations) {
    frame = Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: body,
      ),
    );
  } else {
    frame = body;
  }
  return MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: frame),
  );
}

/// Mirrors production wiring: the frame is installed through
/// `MaterialApp.builder`, which mounts it *above* the navigator, so the frame
/// cannot borrow the navigator's overlay.
Widget _appLevelHost({required StarryDesktopPlatform platform, Widget? body}) {
  return MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) => StarryDesktopWindowFrame(
      platform: platform,
      visualState: StarryWindowVisualState.normal,
      isFocused: true,
      labels: _labels,
      onMinimize: () {},
      onToggleMaximize: () {},
      onClose: () {},
      dragAreaBuilder: (context, child) => child,
      title: const Text('Starry'),
      child: child ?? const SizedBox.shrink(),
    ),
    home: Scaffold(body: body ?? const SizedBox.shrink()),
  );
}

void main() {
  testWidgets('Windows controls are right aligned and ordered', (tester) async {
    await tester.pumpWidget(_host(platform: StarryDesktopPlatform.windows));

    final minimize = tester.getCenter(
      find.byKey(StarryDesktopWindowFrame.minimizeKey),
    );
    final maximize = tester.getCenter(
      find.byKey(StarryDesktopWindowFrame.maximizeKey),
    );
    final close = tester.getCenter(
      find.byKey(StarryDesktopWindowFrame.closeKey),
    );

    expect(minimize.dx, lessThan(maximize.dx));
    expect(maximize.dx, lessThan(close.dx));
    expect(minimize.dy, maximize.dy);
    expect(maximize.dy, close.dy);
    expect(close.dx, greaterThan(700));
    expect(
      find.descendant(
        of: find.byKey(StarryDesktopWindowFrame.minimizeKey),
        matching: find.byIcon(Icons.remove),
      ),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.minimize), findsNothing);
  });

  testWidgets('application slots flank the draggable title area', (
    tester,
  ) async {
    const leadingKey = ValueKey<String>('application-leading');
    const actionsKey = ValueKey<String>('application-actions');
    await tester.pumpWidget(
      _host(
        platform: StarryDesktopPlatform.windows,
        leading: const SizedBox(key: leadingKey, width: 120),
        actions: const SizedBox(key: actionsKey, width: 160),
      ),
    );

    final leading = tester.getRect(find.byKey(leadingKey));
    final actions = tester.getRect(find.byKey(actionsKey));
    final minimize = tester.getRect(
      find.byKey(StarryDesktopWindowFrame.minimizeKey),
    );

    expect(leading.left, 0);
    expect(actions.right, lessThanOrEqualTo(minimize.left));
    expect(leading.center.dy, actions.center.dy);
  });

  testWidgets('macOS reserves native controls without drawing duplicates', (
    tester,
  ) async {
    const actionsKey = ValueKey('macos-actions');
    await tester.pumpWidget(
      _host(
        platform: StarryDesktopPlatform.macOS,
        actions: const SizedBox(key: actionsKey, width: 160),
      ),
    );
    expect(find.byKey(StarryDesktopWindowFrame.closeKey), findsNothing);
    expect(find.byKey(StarryDesktopWindowFrame.minimizeKey), findsNothing);
    expect(find.byKey(StarryDesktopWindowFrame.maximizeKey), findsNothing);
    final reserved = tester.getRect(
      find.byKey(const ValueKey('starry-macos-native-controls-space')),
    );
    expect(reserved.width, 96);
    expect(tester.getRect(find.byKey(actionsKey)).left, reserved.right);
  });

  for (final state in [
    StarryWindowVisualState.normal,
    StarryWindowVisualState.maximized,
  ]) {
    testWidgets('Windows ${state.name} preserves caption hit areas at 150%', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.5;
      tester.view.physicalSize = const Size(1200, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        _host(
          platform: StarryDesktopPlatform.windows,
          visualState: state,
          leading: const SizedBox(width: 120),
          actions: const SizedBox(width: 160),
        ),
      );

      final frame = find.byKey(StarryDesktopWindowFrame.frameKey);
      final title = find.byKey(StarryDesktopWindowFrame.titleBarKey);
      final content = find.byKey(StarryDesktopWindowFrame.contentKey);
      final page = find.byKey(const ValueKey<String>('content'));
      final tokens = StarryTokens.light;
      final normal = state == StarryWindowVisualState.normal;
      expect(tester.getRect(frame), const Rect.fromLTWH(0, 0, 800, 600));
      expect(tester.getRect(title), const Rect.fromLTWH(0, 0, 800, 48));
      expect(
        tester.getRect(content),
        normal
            ? const Rect.fromLTRB(8, 48, 792, 592)
            : const Rect.fromLTWH(0, 48, 800, 552),
      );
      expect(tester.getRect(page), tester.getRect(content));
      expect(
        tester.widget<ColoredBox>(frame).color,
        normal
            ? tokens.semantic.backgroundTertiary
            : tokens.semantic.background,
      );
      final innerFrame = tester.widget<DecoratedBox>(content);
      final decoration = innerFrame.decoration as BoxDecoration;
      final clip = innerFrame.child! as ClipRRect;
      if (normal) {
        // Paint above the page so an opaque route cannot cover the outline.
        expect(innerFrame.position, DecorationPosition.foreground);
        expect(
          decoration.borderRadius,
          BorderRadius.circular(tokens.radius.xs),
        );
        expect(clip.borderRadius, decoration.borderRadius);
        expect(clip.clipBehavior, Clip.antiAlias);
        expect(
          decoration.border,
          Border.all(
            color: tokens.semantic.border,
            width: tokens.controlMetrics.borderThin,
          ),
        );
      } else {
        expect(decoration, const BoxDecoration());
        expect(clip.borderRadius, BorderRadius.zero);
        expect(clip.clipBehavior, Clip.hardEdge);
      }

      // Pin the physical hit rectangles used by the Windows runner. With a
      // 4 DIP trailing inset each 48 DIP control occupies 72 physical pixels.
      final keys = [
        StarryDesktopWindowFrame.closeKey,
        StarryDesktopWindowFrame.maximizeKey,
        StarryDesktopWindowFrame.minimizeKey,
      ];
      for (final (index, key) in keys.indexed) {
        final button = find.byKey(key);
        expect(button, findsOneWidget);
        final rect = tester.getRect(button);
        final dpr = tester.view.devicePixelRatio;
        expect(rect.topLeft * dpr, Offset(1122.0 - index * 72, 0));
        expect(rect.size * dpr, const Size.square(72));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('normal macOS frame keeps its visible border', (tester) async {
    await tester.pumpWidget(_host(platform: StarryDesktopPlatform.macOS));

    final frame = tester.widget<Container>(
      find.byKey(StarryDesktopWindowFrame.frameKey),
    );
    final decoration = frame.decoration! as BoxDecoration;
    final foreground = frame.foregroundDecoration! as BoxDecoration;

    expect(decoration.borderRadius, isNotNull);
    // The border must live in the foreground decoration. In the background it
    // is painted over by the frame's own clipped `ColoredBox` fill and never
    // reaches the screen.
    expect(decoration.border, isNull);
    expect(foreground.border, isNotNull);
    expect(foreground.borderRadius, decoration.borderRadius);

    // A shadow cannot render against a transparent window background once the
    // frame is flush with the window bounds, so it must not be requested.
    expect(decoration.boxShadow, isNull);

    // No outer gutter: any padding here would expose the transparent window
    // background as a ring of desktop around the app.
    expect(
      find.ancestor(
        of: find.byKey(StarryDesktopWindowFrame.frameKey),
        matching: find.byType(Padding),
      ),
      findsNothing,
    );
  });

  testWidgets('normal frame fills the whole window surface', (tester) async {
    await tester.pumpWidget(_host(platform: StarryDesktopPlatform.windows));

    final frameRect = tester.getRect(
      find.byKey(StarryDesktopWindowFrame.frameKey),
    );

    expect(frameRect.topLeft, Offset.zero);
    expect(
      frameRect.size,
      tester.view.physicalSize / tester.view.devicePixelRatio,
    );
  });

  testWidgets('normal macOS frame keeps its token corner radius', (
    tester,
  ) async {
    await tester.pumpWidget(_host(platform: StarryDesktopPlatform.macOS));

    final frame = tester.widget<Container>(
      find.byKey(StarryDesktopWindowFrame.frameKey),
    );
    final radius =
        (frame.decoration! as BoxDecoration).borderRadius! as BorderRadius;

    expect(radius.topLeft.x, StarryTokens.light.radius.sm);
  });

  testWidgets('macOS content keeps its surround on all four sides', (
    tester,
  ) async {
    await tester.pumpWidget(_host(platform: StarryDesktopPlatform.macOS));

    final frameRect = tester.getRect(
      find.byKey(StarryDesktopWindowFrame.frameKey),
    );
    final contentRect = tester.getRect(
      find.byKey(StarryDesktopWindowFrame.contentKey),
    );

    // Left / right / bottom share one inset; the top is deeper because the
    // control strip belongs to the surround, above the content.
    expect(contentRect.left - frameRect.left, 8);
    expect(frameRect.right - contentRect.right, 8);
    expect(frameRect.bottom - contentRect.bottom, 8);
    expect(contentRect.top - frameRect.top, greaterThan(8));
  });

  testWidgets('content sits below the window controls, never beside them', (
    tester,
  ) async {
    await tester.pumpWidget(_host(platform: StarryDesktopPlatform.windows));

    final contentTop = tester
        .getRect(find.byKey(StarryDesktopWindowFrame.contentKey))
        .top;

    for (final key in <Key>[
      StarryDesktopWindowFrame.minimizeKey,
      StarryDesktopWindowFrame.maximizeKey,
      StarryDesktopWindowFrame.closeKey,
    ]) {
      expect(
        tester.getRect(find.byKey(key)).bottom,
        lessThanOrEqualTo(contentTop),
      );
    }
  });

  testWidgets('macOS content keeps its smaller corner radius', (tester) async {
    await tester.pumpWidget(_host(platform: StarryDesktopPlatform.macOS));

    final content = tester.widget<DecoratedBox>(
      find.byKey(StarryDesktopWindowFrame.contentKey),
    );
    final frame = tester.widget<Container>(
      find.byKey(StarryDesktopWindowFrame.frameKey),
    );
    final contentRadius =
        (content.decoration as BoxDecoration).borderRadius! as BorderRadius;
    final frameRadius =
        (frame.decoration! as BoxDecoration).borderRadius! as BorderRadius;

    expect(contentRadius.topLeft.x, greaterThan(0));
    expect(contentRadius.topLeft.x, lessThan(frameRadius.topLeft.x));
  });

  testWidgets('title strip paints no fill or divider over the surround', (
    tester,
  ) async {
    await tester.pumpWidget(_host(platform: StarryDesktopPlatform.windows));

    // A filled strip or a bottom rule would visually split the continuous
    // surround, which is exactly what this frame must avoid.
    expect(
      find.descendant(
        of: find.byKey(StarryDesktopWindowFrame.titleBarKey),
        matching: find.byType(ColoredBox),
      ),
      findsNothing,
    );
  });

  testWidgets('maximized macOS frame keeps its title bar and no border', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        platform: StarryDesktopPlatform.macOS,
        visualState: StarryWindowVisualState.maximized,
      ),
    );

    final frame = tester.widget<Container>(
      find.byKey(StarryDesktopWindowFrame.frameKey),
    );
    final decoration = frame.decoration! as BoxDecoration;

    expect(decoration.border, isNull);
    expect(frame.foregroundDecoration, isNull);
    expect(decoration.boxShadow, isNull);
    expect(decoration.borderRadius, BorderRadius.zero);
    expect(
      find.ancestor(
        of: find.byKey(StarryDesktopWindowFrame.frameKey),
        matching: find.byType(Padding),
      ),
      findsNothing,
    );
    expect(find.byKey(StarryDesktopWindowFrame.titleBarKey), findsOneWidget);
  });

  testWidgets('fullscreen exposes content without frame or title bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        platform: StarryDesktopPlatform.windows,
        visualState: StarryWindowVisualState.fullscreen,
      ),
    );

    expect(find.byKey(const ValueKey<String>('content')), findsOneWidget);
    expect(find.byKey(StarryDesktopWindowFrame.frameKey), findsNothing);
    expect(find.byKey(StarryDesktopWindowFrame.titleBarKey), findsNothing);
  });

  testWidgets('controls provide 48dp targets and invoke callbacks once', (
    tester,
  ) async {
    var minimized = 0;
    var toggled = 0;
    var closed = 0;
    await tester.pumpWidget(
      _host(
        platform: StarryDesktopPlatform.windows,
        onMinimize: () => minimized++,
        onToggleMaximize: () => toggled++,
        onClose: () => closed++,
      ),
    );

    for (final key in <Key>[
      StarryDesktopWindowFrame.minimizeKey,
      StarryDesktopWindowFrame.maximizeKey,
      StarryDesktopWindowFrame.closeKey,
    ]) {
      expect(tester.getSize(find.byKey(key)), const Size.square(48));
      await tester.tap(find.byKey(key));
      await tester.pump();
    }

    expect(minimized, 1);
    expect(toggled, 1);
    expect(closed, 1);
  });

  testWidgets('maximized control announces restore', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        platform: StarryDesktopPlatform.windows,
        visualState: StarryWindowVisualState.maximized,
      ),
    );

    expect(find.bySemanticsLabel('Restore'), findsOneWidget);
    expect(find.bySemanticsLabel('Maximize'), findsNothing);
    expect(find.bySemanticsLabel('Minimize'), findsOneWidget);
    expect(find.bySemanticsLabel('Close window'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('controls expose semantics without hover tooltips', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _appLevelHost(platform: StarryDesktopPlatform.windows),
    );
    expect(tester.takeException(), isNull);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: Offset.zero);
    await gesture.moveTo(
      tester.getCenter(find.byKey(StarryDesktopWindowFrame.closeKey)),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(Tooltip), findsNothing);
    expect(find.text('Close window'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'Close window',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('app-level frame preserves text input inherited widgets', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _appLevelHost(
        platform: StarryDesktopPlatform.windows,
        body: TextField(
          key: const ValueKey<String>('frame-text-field'),
          controller: controller,
        ),
      ),
    );

    final field = find.byKey(const ValueKey<String>('frame-text-field'));
    await tester.tap(field);
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.enterText(field, 'starry');
    expect(controller.text, 'starry');
  });

  testWidgets('title bar reuses the application overlay', (tester) async {
    late OverlayState appRootOverlay;

    await tester.pumpWidget(
      _appLevelHost(
        platform: StarryDesktopPlatform.windows,
        body: Builder(
          builder: (context) {
            appRootOverlay = Overlay.of(context, rootOverlay: true);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(appRootOverlay.mounted, isTrue);
    expect(
      find.descendant(
        of: find.byKey(StarryDesktopWindowFrame.titleBarKey),
        matching: find.byType(Overlay),
      ),
      findsNothing,
    );
  });

  testWidgets('pressed windows control paints a token-driven feedback layer', (
    tester,
  ) async {
    await tester.pumpWidget(_host(platform: StarryDesktopPlatform.windows));
    final finder = find.byKey(StarryDesktopWindowFrame.closeKey);
    final inkWell = tester.widget<InkWell>(
      find.descendant(of: finder, matching: find.byType(InkWell)),
    );
    final tokens = Theme.of(tester.element(finder)).extension<StarryTokens>()!;

    // At rest the InkWell paints nothing of its own.
    expect(
      inkWell.overlayColor!.resolve(const <WidgetState>{}),
      Colors.transparent,
    );
    // Pressed stacks the MD3 pressed step over the semantic foreground.
    expect(
      inkWell.overlayColor!.resolve(const <WidgetState>{WidgetState.pressed}),
      tokens.semantic.textPrimary.withValues(
        alpha: tokens.opacity.statePressed,
      ),
    );
    // Hover/focus stay owned by the manual opaque fill, so they must not gain
    // an InkWell overlay of their own.
    expect(
      inkWell.overlayColor!.resolve(const <WidgetState>{WidgetState.hovered}),
      Colors.transparent,
    );

    // A real press must not throw while the feedback layer paints.
    final gesture = await tester.press(finder);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
