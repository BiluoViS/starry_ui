import 'package:flutter/material.dart';

import '../theme/starry_tokens.dart';
import 'starry_swipe_action.dart';

/// Swipe-to-reveal container: drags [child] horizontally to expose a trailing
/// row of [actions].
///
/// The primitive hugs its [child]'s height (the child controls its own extent),
/// clips itself to [borderRadius], and paints the action row behind the content
/// so it is revealed as the content slides left. Releasing past the halfway
/// point — or with enough fling velocity — snaps the row fully open; otherwise
/// it settles closed. Tapping a revealed action closes the row and then fires
/// the action.
///
/// Action visuals adapt to the consumer:
/// * [actionPadding] / [actionBorderRadius] null → edge-to-edge blocks
///   (message-list style).
/// * both set → inset rounded chips (drawer style).
class StarrySwipeable extends StatefulWidget {
  const StarrySwipeable({
    required this.child,
    required this.actions,
    super.key,
    this.onTap,
    this.actionWidth = defaultActionWidth,
    this.borderRadius,
    this.backgroundColor,
    this.actionPadding,
    this.actionBorderRadius,
  });

  /// Default per-action reveal width.
  static const double defaultActionWidth = 72;

  /// Extra drag distance allowed past the fully-open position, producing a
  /// slight rubber-band overscroll. Interaction-feel constant (no design token).
  static const double overscrollSlack = 20;

  /// Fling velocity (logical px/s) above which a release snaps the row open
  /// regardless of drag distance. Interaction-feel constant (no design token).
  static const double swipeVelocityThreshold = 300;

  final Widget child;
  final List<StarrySwipeAction> actions;
  final VoidCallback? onTap;
  final double actionWidth;
  final BorderRadius? borderRadius;

  /// Opaque underlay painted behind the clipped content. Set it to the row's
  /// own surface color to avoid a one-pixel anti-alias fringe at the rounded
  /// corners (and to keep a row-level shadow from leaking past the clip). When
  /// null the clip has a transparent underlay.
  final Color? backgroundColor;
  final EdgeInsetsGeometry? actionPadding;
  final BorderRadius? actionBorderRadius;

  @override
  State<StarrySwipeable> createState() => _StarrySwipeableState();
}

class _StarrySwipeableState extends State<StarrySwipeable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _animation;
  double _dragExtent = 0;
  StarrySwipeAction? _pendingAction;

  double get _maxDrag => widget.actions.length * widget.actionWidth;
  bool get _isSwipeEnabled => widget.actions.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    _animation = const AlwaysStoppedAnimation<double>(0);
    _controller.addListener(() {
      setState(() {
        _dragExtent = _animation.value;
      });
    });
  }

  @override
  void didUpdateWidget(StarrySwipeable oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pending = _pendingAction;
    final revoked = pending != null && !widget.actions.contains(pending);
    final extentChanged =
        oldWidget.actions.length * oldWidget.actionWidth != _maxDrag;
    if (!revoked && !extentChanged) return;
    // A live action change invalidates an in-flight close and dispatch.
    _controller.stop();
    _pendingAction = null;
    _dragExtent = revoked ? 0 : _dragExtent.clamp(-_maxDrag, 0.0);
    _animation = AlwaysStoppedAnimation<double>(_dragExtent);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (!_isSwipeEnabled || _pendingAction != null) {
      return;
    }
    setState(() {
      _dragExtent += details.primaryDelta ?? 0;
      if (_dragExtent > 0) {
        _dragExtent = 0;
      }
      final overscrollLimit = -_maxDrag - StarrySwipeable.overscrollSlack;
      if (_dragExtent < overscrollLimit) {
        _dragExtent = overscrollLimit;
      }
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    if (!_isSwipeEnabled || _pendingAction != null) {
      return;
    }
    final shouldOpen =
        _dragExtent < -_maxDrag / 2 ||
        (details.primaryVelocity ?? 0) <
            -StarrySwipeable.swipeVelocityThreshold;
    _animateTo(shouldOpen ? -_maxDrag : 0);
  }

  void _animateTo(double target) {
    _animation = Tween<double>(
      begin: _dragExtent,
      end: target,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward(from: 0);
  }

  void _closeAndAction(StarrySwipeAction action) {
    if (_pendingAction != null || !widget.actions.contains(action)) return;
    _pendingAction = action;
    _animation = Tween<double>(
      begin: _dragExtent,
      end: 0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward(from: 0).then((_) {
      if (!mounted || !identical(_pendingAction, action)) return;
      _pendingAction = null;
      if (widget.actions.contains(action)) action.onTap();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;

    // Swipe settle animation uses the medium motion token. Set here (rather
    // than in initState) so it resolves from the active theme's tokens.
    _controller.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : t.motion.durationMedium;

    final resolvedRadius =
        widget.borderRadius ?? BorderRadius.circular(t.radius.lg);

    final content = Transform.translate(
      offset: Offset(_dragExtent, 0),
      child: GestureDetector(
        onHorizontalDragUpdate: _isSwipeEnabled
            ? _onHorizontalDragUpdate
            : null,
        onHorizontalDragEnd: _isSwipeEnabled ? _onHorizontalDragEnd : null,
        onTap: widget.onTap,
        child: widget.child,
      ),
    );

    final stack = Stack(
      children: <Widget>[
        if (_isSwipeEnabled && _dragExtent < 0)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: _maxDrag,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (final action in widget.actions)
                  _buildAction(context, action),
              ],
            ),
          ),
        content,
      ],
    );

    return ClipRRect(
      borderRadius: resolvedRadius,
      child: widget.backgroundColor == null
          ? stack
          : ColoredBox(color: widget.backgroundColor!, child: stack),
    );
  }

  Widget _buildAction(BuildContext context, StarrySwipeAction action) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final block = Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: action.backgroundColor,
        borderRadius: widget.actionBorderRadius,
      ),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final label = t.typography.labelSmall.textStyle;
          final lineHeight =
              MediaQuery.textScalerOf(context).scale(label.fontSize!) *
              (label.height ?? 1);
          final showLabel =
              bounds.maxHeight >=
              t.controlMetrics.iconLg + t.spacing.s1 + lineHeight;
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Icon(
                  action.icon,
                  color: action.foregroundColor,
                  size: t.controlMetrics.iconLg,
                ),
              ),
              if (showLabel) ...[
                SizedBox(height: t.spacing.s1),
                Text(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: label.copyWith(
                    color: action.foregroundColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
    return SizedBox(
      width: widget.actionWidth,
      child: Semantics(
        button: true,
        label: action.label,
        excludeSemantics: true,
        onTap: () => _closeAndAction(action),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => _closeAndAction(action),
            child: Padding(
              padding: widget.actionPadding ?? EdgeInsets.zero,
              child: block,
            ),
          ),
        ),
      ),
    );
  }
}
