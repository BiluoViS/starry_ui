import 'package:flutter/material.dart';
import 'starry_tokens.dart';

/// Pairs existing semantic roles with their actual painted backgrounds.
extension ControlInk on StarrySemanticColors {
  /// Preserve the status hue where it meets normal text contrast.
  Color readableOn(Color ink, Color background) {
    final a = ink.computeLuminance();
    final b = background.computeLuminance();
    final ratio = (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
    return ratio >= 4.5 ? ink : Color.lerp(ink, textPrimary, 1 / 2)!;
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
