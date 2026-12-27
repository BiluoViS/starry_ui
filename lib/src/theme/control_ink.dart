import 'package:flutter/material.dart';
import 'starry_tokens.dart';

/// Pairs existing semantic roles with their actual painted backgrounds.
extension ControlInk on StarrySemanticColors {
  /// Preserve as much of the status hue as possible while meeting contrast
  /// on the actual painted background. An inverse surface supplies its own
  /// foreground rather than the regular theme text role.
  Color readableOn(
    Color ink,
    Color background, {
    Color? toward,
    double minimumContrast = 4.5,
  }) {
    final bg = background.computeLuminance();
    double contrast(Color candidate) {
      final fg = candidate.computeLuminance();
      return fg > bg ? (fg + .05) / (bg + .05) : (bg + .05) / (fg + .05);
    }

    final initial = contrast(ink);
    if (initial >= minimumContrast) return ink;
    final target = toward ?? textPrimary;
    final targetContrast = contrast(target);
    if (targetContrast < minimumContrast) {
      return targetContrast > initial ? target : ink;
    }
    // The upper bound always meets contrast. Keep the smallest blend to the
    // target to retain the original status distinction where possible.
    var low = 0.0;
    var high = 1.0;
    for (var i = 0; i < 12; i++) {
      final fraction = (low + high) / 2;
      final blended = Color.lerp(ink, target, fraction)!;
      if (contrast(blended) >= minimumContrast) {
        high = fraction;
      } else {
        low = fraction;
      }
    }
    return Color.lerp(ink, target, high)!;
  }

  Color get onDanger =>
      errorBg.computeLuminance() < errorStrong.computeLuminance()
      ? errorBg
      : onError;
  Color get accentText =>
      surface.computeLuminance() > brandStrong.computeLuminance()
      ? Color.lerp(brandStrong, onBrand, 1 / 2)!
      : brandStrong;
}
