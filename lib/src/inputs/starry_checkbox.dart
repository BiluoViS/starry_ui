import 'package:flutter/material.dart';
import '../theme/starry_tokens.dart';

/// A pending choice. Use a switch for immediately applied settings.
class StarryCheckbox extends StatelessWidget {
  const StarryCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    required String this.semanticLabel,
  }) : _indicatorEnabled = null;
  const StarryCheckbox.indicator({
    super.key,
    required this.value,
    required bool enabled,
  }) : _indicatorEnabled = enabled,
       onChanged = null,
       semanticLabel = null;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;
  final bool? _indicatorEnabled;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final s = t.semantic;
    final enabled = _indicatorEnabled ?? onChanged != null;
    final box = SizedBox.square(
      dimension: t.controlMetrics.minTouchTarget,
      child: Checkbox(
        value: value,
        semanticLabel: semanticLabel,
        onChanged: enabled ? (next) => onChanged?.call(next!) : null,
        visualDensity: VisualDensity.standard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(t.radius.xs),
        ),
        activeColor: s.brand,
        checkColor: s.onBrand,
        side: BorderSide(
          color: enabled ? s.textSecondary : s.textDisabled,
          width: t.controlMetrics.borderThick,
        ),
      ),
    );
    if (_indicatorEnabled == null) return box;
    return ExcludeFocus(
      child: ExcludeSemantics(child: IgnorePointer(child: box)),
    );
  }
}
