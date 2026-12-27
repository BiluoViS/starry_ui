import 'package:flutter/material.dart';

import '../theme/control_ink.dart';
import '../theme/starry_tokens.dart';
import 'starry_inline_notice.dart';

/// Visual content for transient feedback. The host owns positioning, duration,
/// queuing, and route lifetime. [message] must already be localized.
class StarryToastContent extends StatelessWidget {
  const StarryToastContent({
    required this.message,
    this.tone = StarryNoticeTone.info,
    super.key,
  });

  final String message;
  final StarryNoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = theme.extension<StarryTokens>()!;
    final colors = theme.colorScheme;
    final (icon, iconColor) = switch (tone) {
      StarryNoticeTone.success => (
        Icons.check_circle_rounded,
        t.semantic.success,
      ),
      StarryNoticeTone.error => (Icons.error_rounded, colors.error),
      StarryNoticeTone.warning => (
        Icons.warning_amber_rounded,
        t.semantic.warning,
      ),
      StarryNoticeTone.info => (Icons.info_rounded, t.semantic.info),
    };
    final fill = colors.inverseSurface.withValues(alpha: .9);
    // The toast is translucent and may be over media or any host surface.
    // Test contrast against the extreme backdrop toward the inverse text ink.
    final backdrop =
        colors.onInverseSurface.computeLuminance() >
            colors.inverseSurface.computeLuminance()
        ? Colors.white
        : Colors
              .black; // hardcode-allow: mathematical backdrop bound only, never painted
    final paintedBackground = Color.alphaBlend(fill, backdrop);
    final readableIcon = t.semantic.readableOn(
      iconColor,
      paintedBackground,
      toward: colors.onInverseSurface,
      minimumContrast: 3,
    );
    return Semantics(
      liveRegion: true,
      label: message,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(t.radius.full),
              boxShadow: t.elevation.level2,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: t.spacing.s6,
                vertical: t.spacing.s3,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: t.controlMetrics.iconMd,
                    color: readableIcon,
                  ),
                  SizedBox(width: t.spacing.s2),
                  Flexible(
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onInverseSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
