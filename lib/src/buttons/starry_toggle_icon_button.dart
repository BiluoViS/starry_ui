import '../interactions/compact_action.dart';
import 'package:flutter/material.dart';

import '../theme/starry_tokens.dart';

/// A borderless toggle icon button whose *glyph and tint both swap* on select.
///
/// Unselected shows [icon] (typically outline); [selected] swaps to
/// [selectedIcon] (typically filled) without painting a background disc.
/// Set [onMedia] to true when overlaid on imagery so the glyph switches to
/// `semantic.onMedia` with a subtle `semantic.scrim` shadow for legibility.
class StarryToggleIconButton extends StatelessWidget {
  const StarryToggleIconButton({
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.tooltip,
    super.key,
    this.onChanged,
    this.size,
    this.enabled = true,
    this.onMedia = false,
  });

  /// Glyph shown in the unselected (off) state.
  final IconData icon;

  /// Glyph shown in the selected (on) state.
  final IconData selectedIcon;

  /// Current on/off state.
  final bool selected;

  /// Localized accessible label + hover/long-press tooltip.
  final String tooltip;

  /// Called with the *next* state when tapped. Null (or [enabled] false)
  /// disables the control.
  final ValueChanged<bool>? onChanged;

  /// Visual glyph size. Defaults to `controlMetrics.iconLg`.
  final double? size;

  /// Whether the control is interactive.
  final bool enabled;

  /// Whether the icon sits directly over photographic/media content.
  final bool onMedia;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final s = t.semantic;
    final bool interactive = enabled && onChanged != null;
    final double iconSize = size ?? t.controlMetrics.iconLg;

    final Color foreground;
    if (!interactive) {
      foreground = onMedia
          ? s.onMedia.withValues(alpha: t.opacity.disabledContent)
          : s.textDisabled;
    } else if (selected) {
      foreground = s.brand;
    } else {
      foreground = onMedia ? s.onMedia : s.textTertiary;
    }

    final Widget glyph = Icon(
      selected ? selectedIcon : icon,
      size: iconSize,
      color: foreground,
      shadows: onMedia && selected
          ? <Shadow>[
              Shadow(
                color: s.scrim,
                blurRadius: t.spacing.s1,
                offset: const Offset(0, 1),
              ),
            ]
          : null,
    );

    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: CompactAction(
        label: tooltip,
        selected: selected,
        minWidth: 0,
        minHeight: 0,
        onTap: interactive ? () => onChanged!(!selected) : null,
        child: glyph,
      ),
    );
  }
}
