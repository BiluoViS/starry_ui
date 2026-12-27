import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/starry_tokens.dart';

enum StarryPaneDividerStyle { fullHeight, handle }

/// An adjustable boundary between panes. The host positions it on the seam
/// and owns the pane widths, direction of movement, and persistence.
class StarryPaneDivider extends StatefulWidget {
  const StarryPaneDivider({
    required this.label,
    required this.onResize,
    required this.onEnd,
    this.onDragStart,
    this.onDragResize,
    this.style = StarryPaneDividerStyle.handle,
    super.key,
  });

  /// The interaction width does not depend on the visible indicator.
  static const double hitWidth = StarrySpacingTokens.s3;

  /// Localized label for assistive technologies.
  final String label;

  /// Horizontal change in logical pixels, positive toward the right.
  final ValueChanged<double> onResize;

  /// Invoked after a drag or a keyboard step.
  final VoidCallback onEnd;

  /// Invoked once the horizontal drag is recognized.
  final VoidCallback? onDragStart;

  /// Total displacement from the recognized drag's global start, in logical
  /// pixels. When supplied, pointer updates use this instead of [onResize].
  /// Keyboard steps still use [onResize].
  final ValueChanged<double>? onDragResize;

  final StarryPaneDividerStyle style;

  @override
  State<StarryPaneDivider> createState() => _StarryPaneDividerState();
}

class _StarryPaneDividerState extends State<StarryPaneDivider> {
  bool _hovered = false;
  bool _focused = false;
  bool _dragging = false;
  double? _dragStartX;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<StarryTokens>()!;
    final highContrast = MediaQuery.highContrastOf(context);
    final active = _focused || _dragging;
    final emphasized = active || _hovered;
    final color = highContrast
        ? tokens.semantic.textPrimary
        : emphasized
        ? tokens.semantic.brandStrong
        : tokens.semantic.borderStrong.withValues(alpha: 0.6);
    return SizedBox(
      width: StarryPaneDivider.hitWidth,
      child: Semantics(
        label: widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Focus(
            onFocusChange: (value) => setState(() => _focused = value),
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent || event is KeyRepeatEvent) {
                final direction =
                    event.logicalKey == LogicalKeyboardKey.arrowLeft
                    ? -1
                    : event.logicalKey == LogicalKeyboardKey.arrowRight
                    ? 1
                    : 0;
                if (direction != 0) {
                  if (_dragging) return KeyEventResult.handled;
                  widget.onResize(tokens.spacing.s4 * direction);
                  widget.onEnd();
                  return KeyEventResult.handled;
                }
              }
              return KeyEventResult.ignored;
            },
            child: Builder(
              builder: (context) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Focus.of(context).requestFocus(),
                onHorizontalDragStart: (details) {
                  Focus.of(context).requestFocus();
                  // Use the recognized start (after gesture slop) so grabbing an
                  // off-center point on a moving divider never snaps the edge.
                  _dragStartX = details.globalPosition.dx;
                  setState(() => _dragging = true);
                  widget.onDragStart?.call();
                },
                onHorizontalDragUpdate: (details) {
                  final absoluteResize = widget.onDragResize;
                  final start = _dragStartX;
                  if (absoluteResize != null && start != null) {
                    absoluteResize(details.globalPosition.dx - start);
                  } else {
                    widget.onResize(details.delta.dx);
                  }
                },
                onHorizontalDragEnd: (_) => _finishDrag(),
                onHorizontalDragCancel: _finishDrag,
                child: widget.style == StarryPaneDividerStyle.fullHeight
                    ? VerticalDivider(
                        width: tokens.controlMetrics.borderThin,
                        thickness: emphasized
                            ? tokens.controlMetrics.borderThick
                            : tokens.controlMetrics.borderThin,
                        color: highContrast
                            ? color
                            : emphasized
                            ? tokens.semantic.brand
                            : tokens.semantic.border,
                      )
                    : Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(
                              tokens.radius.full,
                            ),
                          ),
                          child: SizedBox(
                            width: tokens.controlMetrics.borderThick,
                            height: active
                                ? tokens.spacing.s10
                                : _hovered || highContrast
                                ? tokens.spacing.s6
                                : tokens.spacing.s4,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _finishDrag() {
    if (!_dragging) return;
    _dragStartX = null;
    setState(() => _dragging = false);
    widget.onEnd();
  }
}
