import 'package:flutter/material.dart';

import '../buttons/starry_button.dart';
import '../buttons/starry_text_button.dart';

/// Visual intent of a feedback action, independent of its business effect.
enum StarryFeedbackActionRole { primary, neutral, destructive, inline }

/// Localized action shown alongside a feedback message.
///
/// The caller owns the operation and its lifecycle. A disabled or busy action
/// cannot invoke the callback.
@immutable
class StarryFeedbackAction {
  const StarryFeedbackAction({
    required this.label,
    this.key,
    this.onPressed,
    this.role = StarryFeedbackActionRole.primary,
    this.enabled = true,
    this.busy = false,
    this.icon,
  });

  final Key? key;
  final String label;
  final VoidCallback? onPressed;
  final StarryFeedbackActionRole role;
  final bool enabled;
  final bool busy;
  final IconData? icon;

  /// Renders the action using the shared button's focus and loading semantics.
  Widget buildButton() {
    final handler = enabled && !busy ? onPressed : null;
    if (role == StarryFeedbackActionRole.inline) {
      return StarryTextButton(
        key: key,
        label: label,
        onPressed: handler,
        loading: busy,
        icon: icon,
      );
    }
    return StarryButton(
      key: key,
      label: label,
      onPressed: handler,
      loading: busy,
      icon: icon,
      // Full primary feedback actions share the existing press micro-interaction.
      // Disabled/loading handling stays in the shared button.
      pressScale: role == StarryFeedbackActionRole.primary,
      variant: switch (role) {
        StarryFeedbackActionRole.primary => StarryButtonVariant.filled,
        StarryFeedbackActionRole.destructive => StarryButtonVariant.destructive,
        _ => StarryButtonVariant.neutral,
      },
    );
  }
}
