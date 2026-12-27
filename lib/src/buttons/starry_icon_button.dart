import 'package:flutter/material.dart';

import '../theme/control_ink.dart';
import '../theme/starry_tokens.dart';

/// Visual variants supported by [StarryIconButton].
enum StarryIconButtonVariant { standard, filled, filledTonal, outlined, flat }

/// Token-driven icon-only button with an accessible label and a 48 dp target.
class StarryIconButton extends StatelessWidget {
  const StarryIconButton({
    required IconData this.icon,
    required this.tooltip,
    super.key,
    this.onPressed,
    this.variant = StarryIconButtonVariant.standard,
    this.size = kMinInteractiveDimension,
    this.enabled = true,
    this.selected = false,
  }) : customIcon = null,
       _radio = false;

  const StarryIconButton.custom({
    required Widget this.customIcon,
    required this.tooltip,
    super.key,
    this.onPressed,
    this.variant = StarryIconButtonVariant.standard,
    this.size = kMinInteractiveDimension,
    this.enabled = true,
    this.selected = false,
  }) : icon = null,
       _radio = false;

  /// A compact radio glyph with a full hit area and single-choice semantics.
  const StarryIconButton.radio({
    required this.tooltip,
    required this.selected,
    super.key,
    this.onPressed,
    this.size = kMinInteractiveDimension,
    this.enabled = true,
  }) : icon = selected
           ? Icons.radio_button_checked_rounded
           : Icons.radio_button_unchecked_rounded,
       customIcon = null,
       variant = StarryIconButtonVariant.flat,
       _radio = true;

  final IconData? icon;
  final Widget? customIcon;
  final VoidCallback? onPressed;

  /// Localized accessible label and hover/long-press tooltip.
  final String tooltip;

  final StarryIconButtonVariant variant;
  final double size;
  final bool enabled;

  /// Whether the button renders its active look. Filled variants use the
  /// on-brand/brand pair; the flat variant only tints the icon. Radio controls
  /// additionally expose the checked and mutually exclusive states.
  final bool selected;
  final bool _radio;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final effectiveSize = size < kMinInteractiveDimension
        ? kMinInteractiveDimension
        : size;
    final iconSize = _radio ? t.controlMetrics.iconMd : t.controlMetrics.iconLg;
    final isFlat = variant == StarryIconButtonVariant.flat;
    final effectiveOnPressed = enabled ? onPressed : null;
    final radius = BorderRadius.circular(t.radius.full);
    final (foreground, background, border) = _resolveColors(t);

    final iconWidget = icon != null
        ? Icon(icon, size: iconSize, color: foreground)
        : IconTheme(
            data: IconThemeData(size: iconSize, color: foreground),
            child: SizedBox.square(dimension: iconSize, child: customIcon),
          );

    Widget button = SizedBox.square(
      dimension: effectiveSize,
      child: Material(
        color: isFlat ? Colors.transparent : (background ?? t.semantic.surface),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: effectiveOnPressed,
          borderRadius: radius,
          splashFactory: MediaQuery.disableAnimationsOf(context)
              ? NoSplash.splashFactory
              : isFlat
              ? InkRipple.splashFactory
              : null,
          overlayColor: MediaQuery.disableAnimationsOf(context)
              ? WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.focused)
                      ? foreground.withValues(alpha: t.opacity.stateFocus)
                      : Colors.transparent,
                )
              : isFlat
              ? WidgetStateProperty.resolveWith((states) {
                  if (states.contains(WidgetState.pressed)) {
                    return foreground.withValues(alpha: t.opacity.statePressed);
                  }
                  if (states.contains(WidgetState.focused)) {
                    return t.semantic.brand.withValues(
                      alpha: t.opacity.stateFocus,
                    );
                  }
                  if (states.contains(WidgetState.hovered)) {
                    return foreground.withValues(alpha: t.opacity.stateHover);
                  }
                  return Colors.transparent;
                })
              : null,
          child: Center(child: iconWidget),
        ),
      ),
    );

    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        onTap: effectiveOnPressed,
        button: !_radio,
        enabled: effectiveOnPressed != null,
        selected: selected,
        checked: _radio ? selected : null,
        inMutuallyExclusiveGroup: _radio,
        label: tooltip,
        child: ExcludeSemantics(child: button),
      ),
    );
  }

  (Color, Color?, Color?) _resolveColors(StarryTokens t) {
    final s = t.semantic;

    if (!enabled || onPressed == null) {
      return variant == StarryIconButtonVariant.flat
          ? (s.textDisabled, null, null)
          : (s.textDisabled, s.backgroundSecondary, s.border);
    }

    // Filled active chrome remains unchanged; flat conveys state in the glyph.
    if (selected && variant != StarryIconButtonVariant.flat) {
      return (s.onBrand, s.brand, null);
    }

    switch (variant) {
      case StarryIconButtonVariant.standard:
        return (s.textSecondary, s.surface, null);
      case StarryIconButtonVariant.filled:
        return (s.onBrand, s.brand, null);
      case StarryIconButtonVariant.filledTonal:
        return (s.brandStrong, s.surfaceVariant, null);
      case StarryIconButtonVariant.outlined:
        return (s.textSecondary, s.surface, s.borderStrong);
      case StarryIconButtonVariant.flat:
        return (
          selected
              ? s.readableOn(s.brand, s.surface, minimumContrast: 3)
              : s.textSecondary,
          null,
          null,
        );
    }
  }
}
