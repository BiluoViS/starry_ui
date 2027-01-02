import 'package:flutter/material.dart';
import '../theme/starry_tokens.dart';
import 'starry_state_layer.dart';

/// The ink and semantics cover the hit target, even for a small glyph.
class CompactAction extends StatelessWidget {
  const CompactAction({
    super.key,
    required this.child,
    required this.label,
    required this.onTap,
    this.value,
    this.selected,
    this.minWidth,
    this.minHeight,
  });
  final Widget child;
  final String label;
  final String? value;
  final bool? selected;
  final VoidCallback? onTap;
  final double? minWidth;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final target = t.controlMetrics.minTouchTarget;
    return Semantics(
      container: true,
      button: true,
      label: label,
      value: value,
      selected: selected,
      enabled: onTap != null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(t.radius.full),
          overlayColor: StarryStateLayer.overlayColor(t),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: minWidth ?? target,
              minHeight: minHeight ?? target,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: ExcludeSemantics(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
