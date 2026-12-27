import 'package:flutter/material.dart';

import '../theme/starry_tokens.dart';
import 'starry_form_scope.dart';

/// A single scrolling settings column. Width is relative to the host pane,
/// not the window (settings may be embedded beside a navigation rail).
class StarrySettingsLayout extends StatelessWidget {
  const StarrySettingsLayout({required this.child, super.key})
    : _builder = null;

  /// Keep the caller's ListView, CustomScrollView or sliver tree as the
  /// only scroll owner. Apply the inset to ListView.padding or SliverPadding.
  const StarrySettingsLayout.viewport({
    required Widget Function(BuildContext, EdgeInsets) builder,
    Key? key,
  }) : this._viewport(builder, key: key);

  const StarrySettingsLayout._viewport(this._builder, {super.key})
    : child = null;
  final Widget? child;
  final Widget Function(BuildContext, EdgeInsets)? _builder;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    return StarryFormScope(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final gap = t.spacing.s4;
          final horizontal = bounds.hasBoundedWidth
              ? ((bounds.maxWidth - t.breakpoints.medium) / 2).clamp(
                  gap,
                  double.infinity,
                )
              : gap;
          final padding = EdgeInsets.symmetric(
            vertical: gap,
            horizontal: horizontal,
          );
          if (_builder != null) return _builder(context, padding);
          return SingleChildScrollView(
            padding: padding,
            child: SizedBox(width: double.infinity, child: child),
          );
        },
      ),
    );
  }
}
