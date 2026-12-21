import 'package:flutter/material.dart';
import '../theme/starry_tokens.dart';
import 'starry_inline_notice.dart';

/// Presentation only: [bounds] is the one winning field in this overlay's
/// local coordinates. The host owns focus, permissions, file reads and routing.
class StarryFileDropOverlay extends StatelessWidget {
  const StarryFileDropOverlay({
    super.key,
    required this.child,
    this.bounds,
    this.label,
    this.reject = false,
  });
  final Widget child;
  final Rect? bounds;
  final String? label;
  final bool reject;
  @override
  Widget build(BuildContext context) {
    final rect = bounds, message = label;
    final theme = Theme.of(context);
    final inherited = theme.extension<StarryTokens>();
    final t =
        inherited ??
        (Theme.of(context).brightness == Brightness.dark
            ? StarryTokens.dark
            : StarryTokens.light);
    final notice = StarryInlineNotice(
      tone: reject ? StarryNoticeTone.warning : StarryNoticeTone.info,
      message: message ?? '',
      icon: Icon(reject ? Icons.block_outlined : Icons.file_download_outlined),
    );
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        if (rect != null && !rect.isEmpty && message != null)
          Positioned.fromRect(
            rect: rect,
            child: IgnorePointer(
              child: Semantics(
                liveRegion: true,
                label: message,
                child: ExcludeSemantics(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: reject
                            ? t.semantic.warningStrong
                            : t.semantic.brand,
                      ),
                      borderRadius: BorderRadius.circular(t.radius.md),
                    ),
                    child: ClipRect(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: EdgeInsets.all(t.spacing.s1),
                          child: inherited != null
                              ? notice
                              : Theme(
                                  data: theme.copyWith(
                                    extensions: [...theme.extensions.values, t],
                                  ),
                                  child: notice,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
