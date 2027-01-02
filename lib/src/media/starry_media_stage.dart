import 'package:flutter/material.dart';

import '../theme/starry_tokens.dart';

/// A media stage: the standard way to present an image/video in a
/// feed card with an optional bottom scrim + overlay content on top.
///
/// Layout:
///   * The stage is sized by [aspectRatio] (values `<= 0` are normalized to 1).
///     When omitted, [child] determines the height at the available width.
///   * [child] fills the stage (the media itself).
///   * When [overlay] is non-null it is pinned to the bottom over a downward
///     scrim gradient (`Colors.transparent` → `semantic.mediaOverlayEnd`) so
///     light overlay content stays legible over bright imagery.
///   * When [brightnessAnimation] is non-null the media brightness is driven by
///     the animation value (`1 + value * 0.06`), e.g. a subtle breathing pulse.
class StarryMediaStage extends StatelessWidget {
  const StarryMediaStage({
    required this.child,
    super.key,
    this.aspectRatio,
    this.overlay,
    this.foreground,
    this.brightnessAnimation,
    this.overlayPadding,
  });

  /// Aspect ratio of the stage. Null preserves the child's intrinsic height.
  /// Values `<= 0` are normalized to `1`.
  final double? aspectRatio;

  /// The media content, laid out to fill the stage.
  final Widget child;

  /// Optional content pinned to the bottom over a scrim gradient.
  final Widget? overlay;

  /// Content covering the media, without participating in its sizing.
  /// Used for positioned controls such as a top action menu.
  final Widget? foreground;

  /// Optional brightness driver — the media brightness follows
  /// `1 + brightnessAnimation.value * 0.06`.
  final Animation<double>? brightnessAnimation;

  /// Padding around [overlay]. Defaults to `fromLTRB(s3, s6, s3, s3)` (12, 24, 12, 12).
  final EdgeInsetsGeometry? overlayPadding;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final resolvedOverlayPadding =
        overlayPadding ??
        EdgeInsets.fromLTRB(
          t.spacing.s3,
          t.spacing.s6,
          t.spacing.s3,
          t.spacing.s3,
        );
    final animation = brightnessAnimation;
    final media = animation == null
        ? child
        : AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              return ColorFiltered(
                colorFilter: ColorFilter.matrix(
                  _brightnessMatrix(1 + animation.value * 0.06),
                ),
                child: child,
              );
            },
            child: child,
          );

    final stage = Stack(
      fit: aspectRatio == null ? StackFit.passthrough : StackFit.expand,
      children: <Widget>[
        media,
        if (foreground != null) Positioned.fill(child: foreground!),
        if (overlay != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: resolvedOverlayPadding,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Colors.transparent,
                    t.semantic.mediaOverlayEnd,
                  ],
                ),
              ),
              child: overlay,
            ),
          ),
      ],
    );
    final ratio = aspectRatio;
    return ratio == null
        ? SizedBox(width: double.infinity, child: stage)
        : AspectRatio(aspectRatio: ratio <= 0 ? 1 : ratio, child: stage);
  }

  static List<double> _brightnessMatrix(double value) {
    return <double>[
      value, 0, 0, 0, 0, //
      0, value, 0, 0, 0, //
      0, 0, value, 0, 0, //
      0, 0, 0, 1, 0, //
    ];
  }
}
