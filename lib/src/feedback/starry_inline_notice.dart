import 'package:flutter/material.dart';
import '../theme/starry_tokens.dart';
import '../layout/starry_form_scope.dart';

enum StarryNoticeTone { info, success, warning, error }

/// Persistent local feedback. Set [announce] only for a status update.
class StarryInlineNotice extends StatelessWidget {
  const StarryInlineNotice({
    super.key,
    this.title,
    this.message,
    this.icon,
    this.action,
    this.announce = false,
    this.tone = StarryNoticeTone.info,
  }) : assert(title != null || message != null);
  final String? title;
  final String? message;
  final Widget? icon;
  final Widget? action;
  final bool announce;
  final StarryNoticeTone tone;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final s = t.semantic;
    final (background, ink, glyph) = switch (tone) {
      StarryNoticeTone.info => (s.infoBg, s.infoStrong, Icons.info_outline),
      StarryNoticeTone.success => (
        s.successBg,
        s.successStrong,
        Icons.check_circle_outline,
      ),
      StarryNoticeTone.warning => (
        s.warningBg,
        s.warningStrong,
        Icons.warning_amber_rounded,
      ),
      StarryNoticeTone.error => (s.errorBg, s.errorStrong, Icons.error_outline),
    };
    final description = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconTheme(
          data: IconThemeData(color: ink, size: t.controlMetrics.iconLg),
          child: icon ?? Icon(glyph),
        ),
        SizedBox(width: t.spacing.s2),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title ?? message!,
                style: context.starrySettings.itemLabel.copyWith(
                  color: s.textPrimary,
                ),
              ),
              if (title != null && message != null) ...[
                SizedBox(height: t.spacing.s1),
                Text(
                  message!,
                  style: t.typography.bodySmall.textStyle.copyWith(
                    color: t.semantic.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(t.radius.md),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: t.spacing.s3,
          vertical: action == null ? t.spacing.s3 : t.spacing.s1,
        ),
        child: OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          spacing: t.spacing.s2,
          overflowSpacing: t.spacing.s1,
          overflowAlignment: OverflowBarAlignment.start,
          children: [
            Semantics(liveRegion: announce, child: description),
            ?action,
          ],
        ),
      ),
    );
  }
}
