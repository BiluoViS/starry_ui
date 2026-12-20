import 'package:flutter/material.dart';

import '../theme/starry_application_tokens.dart';
import '../theme/starry_tokens.dart';

/// Opts a settings page or dialog into compact form controls without changing
/// the ambient Material density, search capsules or composer layout.
class StarryFormScope extends InheritedWidget {
  const StarryFormScope({required super.child, super.key});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StarryFormScope>() != null;

  @override
  bool updateShouldNotify(StarryFormScope oldWidget) => false;
}

/// Settings roles derive their fonts, colors and geometry from the active
/// theme. The two intermediate type sizes are specific to settings; keep the
/// reading ramp untouched. Flutter applies the user's text scaler at layout.
@immutable
class StarrySettingsStyle {
  const StarrySettingsStyle._(this._t, this._touch);
  final StarryTokens _t;
  final bool _touch;

  static const _heading = StarryTextStyleToken(
    20,
    28,
    fontFamily: StarryTypography.fontFamilyDisplay,
  );
  static const _item = StarryTextStyleToken(
    13,
    20,
    fontFamily: StarryTypography.fontFamilyBody,
  );
  static const _hint = StarryTextStyleToken(
    12,
    18,
    fontFamily: StarryTypography.fontFamilyBody,
  );

  TextStyle get title => _heading.textStyle.copyWith(
    color: _t.semantic.textPrimary,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  TextStyle get sectionTitle => _t.typography.titleMedium.textStyle.copyWith(
    color: _t.semantic.textPrimary,
    fontWeight: FontWeight.w600,
  );
  TextStyle get itemLabel => (_touch ? _t.typography.bodyMedium : _item)
      .textStyle
      .copyWith(color: _t.semantic.textPrimary, fontWeight: FontWeight.w400);
  TextStyle get fieldLabel => itemLabel.copyWith(
    color: _t.semantic.textSecondary,
    fontWeight: FontWeight.w500,
  );
  TextStyle get fieldValue =>
      (_touch ? _t.typography.bodyLarge : _t.typography.bodyMedium).textStyle
          .copyWith(fontWeight: FontWeight.w400);
  TextStyle get modelName => _t.typography.bodyMedium.textStyle.copyWith(
    color: _t.semantic.textPrimary,
    fontWeight: FontWeight.w500,
  );
  TextStyle get helper => _hint.textStyle.copyWith(
    color: _t.semantic.textSecondary,
    fontWeight: FontWeight.w400,
  );
  TextStyle get columnLabel => helper.copyWith(fontWeight: FontWeight.w500);
  TextStyle get actionLabel => (_touch ? _t.typography.bodyMedium : _item)
      .textStyle
      .copyWith(fontWeight: FontWeight.w500);

  /// Shared leading inset for grouped options, leaving room for hover ink.
  EdgeInsetsDirectional get groupedRowPadding =>
      EdgeInsetsDirectional.only(start: _t.spacing.s2);
  double get rowMinHeight => _t.controlMetrics.minTouchTarget;
  double get sectionGap => _t.spacing.s6;
  double get fieldGap => _t.spacing.s4;
  double get labelGap => _t.spacing.s2;
}

extension StarrySettingsStyleContext on BuildContext {
  StarrySettingsStyle get starrySettings =>
      StarrySettingsStyle._(starryTokens, switch (Theme.of(this).platform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.fuchsia => true,
        _ => false,
      });
}
