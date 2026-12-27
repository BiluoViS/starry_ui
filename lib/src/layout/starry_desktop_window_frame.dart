import 'package:flutter/material.dart';

import '../theme/starry_tokens.dart';

/// Desktop visual language supported by [StarryDesktopWindowFrame].
enum StarryDesktopPlatform { windows, macOS, linux }

/// Visual state of the host desktop window.
enum StarryWindowVisualState { normal, maximized, fullscreen }

/// Localized labels used by the desktop window controls.
@immutable
class StarryWindowControlLabels {
  const StarryWindowControlLabels({
    required this.minimize,
    required this.maximize,
    required this.restore,
    required this.close,
  });

  final String minimize;
  final String maximize;
  final String restore;
  final String close;
}

/// Wraps a title-bar region with the host application's native drag behavior.
typedef StarryWindowDragAreaBuilder =
    Widget Function(BuildContext context, Widget child);

/// A complete token-driven desktop window surface.
///
/// The frame owns only presentation and interaction affordances. Native window
/// state, dragging, resizing, and system side effects stay in the host app and
/// are injected through callbacks and [dragAreaBuilder].
class StarryDesktopWindowFrame extends StatelessWidget {
  const StarryDesktopWindowFrame({
    required this.platform,
    required this.visualState,
    required this.isFocused,
    required this.labels,
    required this.onMinimize,
    required this.onToggleMaximize,
    required this.onClose,
    required this.dragAreaBuilder,
    required this.child,
    super.key,
    this.title,
    this.leading,
    this.actions,
  });

  static const ValueKey<String> frameKey = ValueKey<String>(
    'starry-desktop-window-frame',
  );
  static const ValueKey<String> contentKey = ValueKey<String>(
    'starry-desktop-window-content',
  );
  static const ValueKey<String> titleBarKey = ValueKey<String>(
    'starry-desktop-window-title-bar',
  );
  static const ValueKey<String> minimizeKey = ValueKey<String>(
    'starry-window-minimize',
  );
  static const ValueKey<String> maximizeKey = ValueKey<String>(
    'starry-window-maximize',
  );
  static const ValueKey<String> closeKey = ValueKey<String>(
    'starry-window-close',
  );

  /// Logical points shared with the native host's window-button layout.
  static double titleBarHeight(StarryTokens tokens) =>
      tokens.controlMetrics.heightLg;

  /// DWM blends the outer corners against this same caption surface.
  static Color windowsCaptionColor(
    StarryTokens tokens,
    StarryWindowVisualState state,
  ) => state == StarryWindowVisualState.normal
      ? tokens.semantic.backgroundTertiary
      : tokens.semantic.background;

  final StarryDesktopPlatform platform;
  final StarryWindowVisualState visualState;
  final bool isFocused;
  final StarryWindowControlLabels labels;
  final VoidCallback onMinimize;
  final VoidCallback onToggleMaximize;
  final VoidCallback onClose;
  final StarryWindowDragAreaBuilder dragAreaBuilder;
  final Widget child;
  final Widget? title;

  /// Application-provided content anchored to the title bar's leading edge.
  /// The frame owns only placement; the host owns semantics and behavior.
  final Widget? leading;

  /// Application-provided actions placed immediately before the native window
  /// controls on Windows, or after them on macOS.
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    if (visualState == StarryWindowVisualState.fullscreen) {
      return child;
    }

    final tokens = Theme.of(context).extension<StarryTokens>()!;
    final titleBar = _DesktopTitleBar(
      platform: platform,
      visualState: visualState,
      isFocused: isFocused,
      labels: labels,
      onMinimize: onMinimize,
      onToggleMaximize: onToggleMaximize,
      onClose: onClose,
      dragAreaBuilder: dragAreaBuilder,
      title: title,
      leading: leading,
      actions: actions,
    );
    final isNormal = visualState == StarryWindowVisualState.normal;
    final inset = tokens.spacing.s2;
    final contentRadius = BorderRadius.circular(tokens.radius.xs);
    final contentBorder = Border.all(
      color: tokens.semantic.border,
      width: tokens.controlMetrics.borderThin,
    );
    if (platform == StarryDesktopPlatform.windows) {
      // DWM owns the outer edge and corners. Inset only the page so the native
      // caption hit rectangles stay aligned in both window states.
      final gutter = isNormal ? inset : tokens.spacing.s0;
      return Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          key: frameKey,
          color: windowsCaptionColor(tokens, visualState),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              titleBar,
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: gutter,
                    right: gutter,
                    bottom: gutter,
                  ),
                  child: DecoratedBox(
                    key: contentKey,
                    position: DecorationPosition.foreground,
                    decoration: isNormal
                        ? BoxDecoration(
                            borderRadius: contentRadius,
                            border: contentBorder,
                          )
                        : const BoxDecoration(),
                    child: ClipRRect(
                      borderRadius: isNormal
                          ? contentRadius
                          : BorderRadius.zero,
                      clipBehavior: isNormal ? Clip.antiAlias : Clip.hardEdge,
                      child: child,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Kept close to the OS corner rounding. The compositor rounds the window
    // itself, so a larger radius here would cut a second, tighter arc inside
    // that one and expose the transparent window background as a nick at each
    // corner; matching it keeps the two arcs coincident.
    final radius = isNormal ? tokens.radius.sm : tokens.radius.none;
    final borderWidth = isNormal
        ? tokens.controlMetrics.borderThin
        : tokens.spacing.s0;

    // The chrome is one continuous surround: the title bar is part of the
    // frame, not the first row of the app. The app is inset on all four sides
    // and clipped to its own smaller radius, so it reads as a picture inside a
    // mat rather than a pane bolted under a strip.
    final content = DecoratedBox(
      key: contentKey,
      decoration: BoxDecoration(
        color: tokens.semantic.surface,
        borderRadius: contentRadius,
        border: contentBorder,
      ),
      child: ClipRRect(borderRadius: contentRadius, child: child),
    );

    // `foregroundDecoration` carries the border deliberately: the clipped
    // `ColoredBox` below fills the whole box and would paint straight over a
    // hairline drawn by the background `decoration`, leaving the frame with no
    // visible edge of its own. Painting it in the foreground keeps the border
    // on top of the subtree.
    //
    // No `boxShadow` here either. The window background is transparent and the
    // frame now sits flush against the window bounds, so any shadow would fall
    // outside the window and be clipped away by the compositor.
    final frame = Container(
      key: frameKey,
      decoration: BoxDecoration(
        // The surround carries its own tone so the inset app surface reads as
        // recessed into it. Uses the tertiary step rather than the secondary
        // one: against a white app surface the secondary step is too close to
        // read as a frame at all.
        color: tokens.semantic.backgroundTertiary,
        borderRadius: BorderRadius.circular(radius),
      ),
      foregroundDecoration: isNormal
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: isFocused
                    ? tokens.semantic.borderStrong
                    : tokens.semantic.border,
                width: borderWidth,
              ),
            )
          : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(
          color: tokens.semantic.backgroundTertiary,
          child: Column(
            children: <Widget>[
              titleBar,
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: inset,
                    right: inset,
                    bottom: inset,
                  ),
                  child: content,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // Deliberately unpadded. An outer gutter over a transparent window
    // background is not empty space, it is a hole: the desktop shows straight
    // through it, which reads as a detached ring around the app.
    return Directionality(textDirection: TextDirection.ltr, child: frame);
  }
}

class _DesktopTitleBar extends StatelessWidget {
  const _DesktopTitleBar({
    required this.platform,
    required this.visualState,
    required this.isFocused,
    required this.labels,
    required this.onMinimize,
    required this.onToggleMaximize,
    required this.onClose,
    required this.dragAreaBuilder,
    required this.title,
    required this.leading,
    required this.actions,
  });

  final StarryDesktopPlatform platform;
  final StarryWindowVisualState visualState;
  final bool isFocused;
  final StarryWindowControlLabels labels;
  final VoidCallback onMinimize;
  final VoidCallback onToggleMaximize;
  final VoidCallback onClose;
  final StarryWindowDragAreaBuilder dragAreaBuilder;
  final Widget? title;
  final Widget? leading;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<StarryTokens>()!;
    final isMaximized = visualState == StarryWindowVisualState.maximized;
    final controls = switch (platform) {
      StarryDesktopPlatform.windows => <Widget>[
        _WindowsControlButton(
          key: StarryDesktopWindowFrame.minimizeKey,
          kind: _WindowControlKind.minimize,
          tooltip: labels.minimize,
          onPressed: onMinimize,
        ),
        _WindowsControlButton(
          key: StarryDesktopWindowFrame.maximizeKey,
          kind: isMaximized
              ? _WindowControlKind.restore
              : _WindowControlKind.maximize,
          tooltip: isMaximized ? labels.restore : labels.maximize,
          onPressed: onToggleMaximize,
        ),
        _WindowsControlButton(
          key: StarryDesktopWindowFrame.closeKey,
          kind: _WindowControlKind.close,
          tooltip: labels.close,
          onPressed: onClose,
        ),
      ],
      StarryDesktopPlatform.macOS => const <Widget>[],
      StarryDesktopPlatform.linux => const <Widget>[],
    };

    final nativeControls = Padding(
      // The Windows runner uses this edge inset for its native hit test.
      padding: EdgeInsets.symmetric(horizontal: tokens.spacing.s1),
      child: Row(mainAxisSize: MainAxisSize.min, children: controls),
    );
    final applicationActions = actions ?? const SizedBox.shrink();
    final trailingControls = Row(
      mainAxisSize: MainAxisSize.min,
      children: platform == StarryDesktopPlatform.macOS
          ? <Widget>[
              SizedBox(
                key: const ValueKey('starry-macos-native-controls-space'),
                width:
                    tokens.controlMetrics.heightLg +
                    tokens.controlMetrics.heightXs +
                    tokens.spacing.s4,
              ),
              applicationActions,
            ]
          : <Widget>[applicationActions, nativeControls],
    );
    final titleStyle = tokens.typography.labelMedium.textStyle.copyWith(
      color: isFocused
          ? tokens.semantic.textSecondary
          : tokens.semantic.textTertiary,
      fontWeight: FontWeight.w600,
    );

    return SizedBox(
      key: StarryDesktopWindowFrame.titleBarKey,
      height: StarryDesktopWindowFrame.titleBarHeight(tokens),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // The frame supplies the background across the entire title bar.
          dragAreaBuilder(
            context,
            Center(
              child: DefaultTextStyle(
                style: titleStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                child: title ?? const SizedBox.shrink(),
              ),
            ),
          ),
          if (leading != null)
            Align(
              alignment: platform == StarryDesktopPlatform.macOS
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: leading,
            ),
          Align(
            alignment: platform == StarryDesktopPlatform.macOS
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: trailingControls,
          ),
        ],
      ),
    );
  }
}

enum _WindowControlKind { minimize, maximize, restore, close }

class _WindowsControlButton extends StatefulWidget {
  const _WindowsControlButton({
    required this.kind,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final _WindowControlKind kind;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  State<_WindowsControlButton> createState() => _WindowsControlButtonState();
}

class _WindowsControlButtonState extends State<_WindowsControlButton> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<StarryTokens>()!;
    final isClose = widget.kind == _WindowControlKind.close;
    final background = _hovered || _focused
        ? (isClose ? tokens.semantic.error : tokens.semantic.surfaceVariant)
        : Colors.transparent;
    final foreground = isClose && (_hovered || _focused)
        ? tokens.semantic.onError
        : tokens.semantic.textPrimary;

    return Semantics(
      button: true,
      label: widget.tooltip,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: tokens.controlMetrics.heightLg,
        child: Material(
          color: background,
          // Rounded so the hover fill sits inside the surround instead of
          // reading as a square notch cut out of it.
          borderRadius: BorderRadius.circular(tokens.radius.sm),
          child: InkWell(
            borderRadius: BorderRadius.circular(tokens.radius.sm),
            onTap: widget.onPressed,
            onHover: (value) => setState(() => _hovered = value),
            onFocusChange: (value) => setState(() => _focused = value),
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            splashColor: Colors.transparent,
            highlightColor: Colors.transparent,
            // Pressed feedback only: hover/focus already paint their own
            // opaque fill on the Material above. Scoping the overlay to the
            // pressed state keeps those layers untouched and stacks the MD3
            // pressed step (statePressed) over them instead.
            overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
              if (states.contains(WidgetState.pressed)) {
                return tokens.semantic.textPrimary.withValues(
                  alpha: tokens.opacity.statePressed,
                );
              }
              return Colors.transparent;
            }),
            child: Center(
              child: Icon(
                switch (widget.kind) {
                  _WindowControlKind.minimize => Icons.remove,
                  _WindowControlKind.maximize => Icons.crop_square,
                  _WindowControlKind.restore => Icons.filter_none,
                  _WindowControlKind.close => Icons.close,
                },
                color: foreground,
                size: tokens.controlMetrics.iconSm,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
