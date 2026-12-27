import 'package:flutter/material.dart';

import '../theme/starry_tokens.dart';

/// A connected N-segment control with a shared outer border, rounded ends, and
/// a per-segment selected highlight.
///
/// Generalizes the app's former 3-segment control: [labels] may hold any number
/// of segments (>= 2). All visual dimensions and colors resolve from
/// [StarryTokens]; the selected segment is filled with [selectedColor]
/// (defaults to `semantic.brand`) rather than a gradient. Callers wanting a
/// gradient pass their own [selectedColor]-equivalent via composition — this
/// primitive keeps a single solid-fill contract.
class StarrySegmentedControl extends StatelessWidget {
  const StarrySegmentedControl({
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
    super.key,
    this.height,
    this.enabled = true,
    this.disabledIndices = const <int>{},
    this.borderColor,
    this.separatorColor,
    this.selectedColor,
    this.selectedTextColor,
    this.unselectedTextColor,
  }) : assert(labels.length >= 2, 'labels must have at least 2 segments'),
       assert(
         selectedIndex >= 0 && selectedIndex < labels.length,
         'selectedIndex must be within labels bounds',
       );

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final bool enabled;
  final Set<int> disabledIndices;

  /// Minimum control height. Defaults to `controlMetrics.controlHeight`.
  /// It cannot reduce the full target below the shared minimum.
  final double? height;

  /// Outer border color. Defaults to `semantic.brand`.
  final Color? borderColor;

  /// Inter-segment separator color. Defaults to a low-alpha `semantic.brand`.
  final Color? separatorColor;

  /// Fill color of the selected segment. Defaults to `semantic.brand`.
  final Color? selectedColor;

  /// Text color of the selected segment. Defaults to `semantic.onBrand`.
  final Color? selectedTextColor;

  /// Text color of unselected segments. Defaults to `semantic.textSecondary`.
  final Color? unselectedTextColor;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final s = t.semantic;

    final effectiveHeight = (height ?? t.controlMetrics.controlHeight).clamp(
      t.controlMetrics.minTouchTarget,
      double.infinity,
    );
    final effectiveBorderColor = borderColor ?? s.brand;
    final effectiveSeparatorColor =
        separatorColor ?? s.brand.withValues(alpha: t.opacity.accentSurface);
    final effectiveSelectedColor = selectedColor ?? s.brand;
    final effectiveSelectedTextColor = selectedTextColor ?? s.onBrand;
    final effectiveUnselectedTextColor = unselectedTextColor ?? s.textSecondary;
    final textStyle = t.typography.labelMedium.textStyle;

    Widget segment(int i) {
      final enabled = this.enabled && !disabledIndices.contains(i);
      final selected = i == selectedIndex;
      return Expanded(
        child: Semantics(
          container: true,
          selected: selected,
          button: true,
          enabled: enabled,
          child: Material(
            color: selected ? effectiveSelectedColor : s.surface,
            child: InkWell(
              onTap: enabled ? () => onChanged(i) : null,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: t.spacing.s2,
                  vertical: t.spacing.s1,
                ),
                child: Center(
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: textStyle.copyWith(
                      color: !enabled
                          ? s.textDisabled
                          : selected
                          ? effectiveSelectedTextColor
                          : effectiveUnselectedTextColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final outline = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(t.radius.full),
    );
    final stroke = BorderSide(
      color: effectiveBorderColor,
      width: t.controlMetrics.focusBorderWidth,
    );
    return Container(
      constraints: BoxConstraints(minHeight: effectiveHeight),
      padding: EdgeInsets.all(stroke.width),
      decoration: ShapeDecoration(color: s.surface, shape: outline),
      // The segment Materials fill rectangular bounds under the curved ends.
      // Paint the shared outline last, including during hover and press.
      foregroundDecoration: ShapeDecoration(
        shape: outline.copyWith(side: stroke),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              if (i > 0)
                SizedBox(
                  width: t.controlMetrics.restBorderWidth,
                  child: ColoredBox(color: effectiveSeparatorColor),
                ),
              segment(i),
            ],
          ],
        ),
      ),
    );
  }
}
