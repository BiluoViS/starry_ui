import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../layout/starry_form_scope.dart';
import '../theme/starry_tokens.dart';
import 'input_shell.dart';
import 'editable_state_mixin.dart';
import 'field_clear_button.dart';
import 'field_feedback.dart';

enum StarryTextFieldState { none, success, warning, error }

/// Token-driven text field with a brand focus-shell, validation, counter,
/// leading/trailing slots, accessible clearing and native multi-line growth.
///
/// Colors, sizes, motion and typography come from [StarryTokens].
class StarryTextField extends StatefulWidget {
  const StarryTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.label,
    this.hint,
    this.prefixIcon,
    this.leading,
    this.leadingGap,
    this.edgeButtonExtent,
    this.trailing,
    this.suffixIcon,
    this.obscureText = false,
    this.monospace = false,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.minLines,
    this.maxLines = 1,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.validationState = StarryTextFieldState.none,
    this.helperText,
    this.errorText,
    this.maxLength,
    this.showCounter = false,
    this.showClearButton = false,
    this.clearTooltip,
    this.onChanged,
    this.onSubmitted,
    this.onPaste,
    this.onClear,
  }) : _isComposerTitle = false,
       assert(
         !showClearButton || clearTooltip != null,
         'clearTooltip is required when showClearButton is true.',
       ),
       assert(
         leading == null || prefixIcon == null,
         'Provide either leading or prefixIcon, not both.',
       ),
       assert(
         maxLines == null || minLines == null || maxLines >= minLines,
         'maxLines must be >= minLines.',
       );

  /// A single-line title inside an existing writing panel's input shell.
  const StarryTextField.composerTitle({
    super.key,
    this.controller,
    this.focusNode,
    this.hint,
    this.enabled = true,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
  }) : _isComposerTitle = true,
       label = null,
       prefixIcon = null,
       leading = null,
       leadingGap = null,
       edgeButtonExtent = null,
       trailing = null,
       suffixIcon = null,
       obscureText = false,
       monospace = false,
       readOnly = false,
       autofocus = false,
       minLines = null,
       maxLines = 1,
       keyboardType = null,
       textInputAction = TextInputAction.next,
       validationState = StarryTextFieldState.none,
       helperText = null,
       errorText = null,
       maxLength = null,
       showCounter = false,
       showClearButton = false,
       clearTooltip = null,
       onPaste = null,
       onClear = null;

  final bool _isComposerTitle;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;
  final String? hint;

  /// Convenience leading icon; rendered with `semantic.textTertiary`.
  final IconData? prefixIcon;

  /// Custom leading widget slot (mutually exclusive with [prefixIcon]).
  final Widget? leading;

  /// Gap between [leading] and the text field. Defaults to `spacing.s3`.
  /// Pass 0 when the leading slot is collapsed to zero width so it leaves no
  /// phantom inset behind.
  final double? leadingGap;

  /// Side of the outer square buttons in [leading] and/or [trailing].
  /// Text-only ends retain the normal inset. Ignored in rectangular forms.
  final double? edgeButtonExtent;

  /// Custom trailing widget slot. Rendered after the clear/suffix affordances.
  final Widget? trailing;

  /// Convenience trailing icon; rendered with `semantic.textTertiary`.
  final IconData? suffixIcon;

  final bool obscureText;

  /// Uses the platform's fixed-width font for code and structured values
  /// without changing input, validation, or shell behavior.
  final bool monospace;

  final bool enabled;
  final bool readOnly;
  final bool autofocus;

  /// Multi-line growth bounds. The shell grows natively between [minLines] and
  /// [maxLines]; pass `maxLines: null` for unbounded growth.
  final int? minLines;
  final int? maxLines;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;

  final StarryTextFieldState validationState;
  final String? helperText;
  final String? errorText;
  final int? maxLength;

  /// Shows a `current/max` counter beneath the field (requires [maxLength]).
  final bool showCounter;

  final bool showClearButton;
  final String? clearTooltip;

  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Optional paste handler that replaces the context-menu paste action, so a
  /// host can accept files from the clipboard instead of only plain text.
  final VoidCallback? onPaste;

  final VoidCallback? onClear;

  @override
  State<StarryTextField> createState() => _StarryTextFieldState();
}

class _StarryTextFieldState extends State<StarryTextField>
    with StarryEditableStateMixin<StarryTextField> {
  @override
  TextEditingController? get configuredController => widget.controller;

  @override
  FocusNode? get configuredFocusNode => widget.focusNode;

  @override
  void didUpdateWidget(covariant StarryTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncEditableConfig();
  }

  void _handleClear() {
    controller.clear();
    widget.onClear?.call();
    widget.onChanged?.call('');
  }

  Widget _buildInput(StarryTokens t, {bool form = false}) {
    final isTitle = widget._isComposerTitle;
    final style = form && !isTitle
        ? context.starrySettings.fieldValue
        : (isTitle ? t.typography.titleLarge : t.typography.bodyMedium)
              .textStyle;
    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      obscureText: widget.obscureText,
      minLines: widget.obscureText ? null : widget.minLines,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      maxLength: widget.maxLength,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      inputFormatters: widget.inputFormatters,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      buildCounter: _noCounter,
      contextMenuBuilder: (context, editable) {
        if (widget.onPaste == null) {
          if (SystemContextMenu.isSupportedByField(editable)) {
            return SystemContextMenu.editableText(editableTextState: editable);
          }
          return AdaptiveTextSelectionToolbar.editableText(
            editableTextState: editable,
          );
        }
        return AdaptiveTextSelectionToolbar.buttonItems(
          anchors: editable.contextMenuAnchors,
          buttonItems: editable.contextMenuButtonItems.map((item) {
            if (item.type != ContextMenuButtonType.paste) return item;
            return ContextMenuButtonItem(
              type: item.type,
              onPressed: () {
                editable.hideToolbar();
                widget.onPaste!();
              },
            );
          }).toList(),
        );
      },
      textAlignVertical: TextAlignVertical.center,
      style: style.copyWith(
        color: t.semantic.textPrimary,
        fontFamily: widget.monospace ? 'monospace' : null,
      ),
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        hintText: widget.hint,
        hintStyle: style.copyWith(
          color: isTitle
              ? Color.lerp(
                  t.semantic.textSecondary,
                  t.semantic.textTertiary,
                  t.opacity.disabledContent,
                )
              : widget.enabled
              ? t.semantic.textSecondary
              : t.semantic.textDisabled,
        ),
        contentPadding: isTitle
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(
                vertical: form ? t.spacing.s2 : t.spacing.s3,
              ),
      ),
    );
    final label = widget.label;
    return label == null ? field : Semantics(label: label, child: field);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    if (widget._isComposerTitle) return _buildInput(t);
    final form = StarryFormScope.of(context);
    final s = t.semantic;
    final borderColor = switch (widget.validationState) {
      StarryTextFieldState.none => null,
      StarryTextFieldState.success => s.success,
      StarryTextFieldState.warning => s.warning,
      StarryTextFieldState.error => s.error,
    };
    final message = widget.validationState == StarryTextFieldState.error
        ? widget.errorText
        : widget.helperText;
    final leading =
        widget.leading ??
        (widget.prefixIcon == null
            ? null
            : Icon(
                widget.prefixIcon,
                size: t.controlMetrics.iconMd,
                color: form ? s.textSecondary : s.textTertiary,
              ));

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.label != null) ...<Widget>[
          ExcludeSemantics(
            child: Text(
              widget.label!,
              style: form
                  ? context.starrySettings.fieldLabel
                  : t.typography.labelLarge.textStyle.copyWith(
                      color: s.textSecondary,
                    ),
            ),
          ),
          SizedBox(
            height: form ? context.starrySettings.labelGap : t.spacing.s2,
          ),
        ],
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final canClear =
                widget.showClearButton &&
                widget.enabled &&
                !widget.readOnly &&
                value.text.isNotEmpty;
            // The clear button is the rightmost affordance only when no
            // `suffixIcon`/`trailing` follows it; that is the sole case that
            // needs an outward nudge to reach the shared end inset (below).
            final clearIsLast =
                canClear &&
                widget.suffixIcon == null &&
                widget.trailing == null;
            // Every trailing affordance shares one horizontal inset: the icon
            // sits flush to the shell's end padding, exactly where a bare
            // `suffixIcon` would. The clear button keeps a `minTouchTarget`-wide
            // tap zone with its glyph *centered* in the box, so the IconButton's
            // ink hover/splash circle stays centered on the "×" (an in-box
            // `alignment` would move only the glyph and leave the circle centered
            // on the box — an off-centre ripple). A centered glyph therefore
            // lands half a tap-slop `(minTouchTarget − iconMd)/2` further inside
            // than a bare `suffixIcon`; when the clear button is the rightmost
            // affordance we shift the *whole* button (glyph + ripple together)
            // outward by exactly that slop so it lines up on the shared inset.
            // No end-cap nudge onto the pill's round end — that iOS look is a
            // StarrySearchInput-only variant, not the general text field's rule.
            final clearEndNudge =
                (t.controlMetrics.minTouchTarget - t.controlMetrics.iconMd) / 2;
            final trailingChildren = <Widget>[
              if (canClear)
                StarryFieldClearButton(
                  onPressed: _handleClear,
                  tooltip: widget.clearTooltip!,
                  translateX: clearIsLast ? clearEndNudge : 0,
                ),
              if (widget.suffixIcon != null) ...<Widget>[
                if (canClear) SizedBox(width: t.spacing.s3),
                Icon(
                  widget.suffixIcon,
                  size: t.controlMetrics.iconMd,
                  color: s.textTertiary,
                ),
              ],
              if (widget.trailing != null) ...<Widget>[
                if (canClear || widget.suffixIcon != null)
                  SizedBox(width: t.spacing.s3),
                widget.trailing!,
              ],
            ];
            // Anchor to the single-line caps even as the field grows.
            final extent = form ? null : widget.edgeButtonExtent;
            final border = t.controlMetrics.focusBorderWidth;
            // A full touch target can set the shell's minimum height.
            final radius = math.max(
              t.controlMetrics.controlHeight / 2,
              (extent ?? 0) / 2 + border,
            );
            final opticalInset = extent == null
                ? null
                : radius + radius / 6 - border - extent / 2;
            final start = widget.leading != null ? opticalInset : null;
            return StarryInputShell(
              horizontalPadding: start,
              trailingPadding: widget.trailing != null
                  ? opticalInset
                  : start == null
                  ? null
                  : StarryInputShell.endPadding(t),
              form: form,
              focused: isFocused,
              enabled: widget.enabled,
              onTap: requestKeyboard,
              borderColor: borderColor,
              // Outside forms a single radius drives both shapes via Skia's clamp
              // (corner = min(radius, height / 2)):
              //   * single-line (height == controlHeight): half-height <= radius, so
              //     the corner clamps to a full pill;
              //   * multi-line (height grows): half-height > radius, so it settles
              //     into a fixed `radius.xxl` rounded rectangle.
              // Taking max(xxl, controlHeight / 2) makes "single line is always a
              // pill" an explicit invariant instead of relying on the incidental
              // fact that xxl (28) currently exceeds the half-height (24) — it stays
              // correct if controlHeight ever changes. No `pill` flag / no layout
              // measurement, and the shape transitions smoothly as the field grows.
              borderRadius: form
                  ? t.radius.xl
                  : math.max(t.radius.xxl, t.controlMetrics.controlHeight / 2),
              child: Row(
                children: <Widget>[
                  if (leading != null) ...<Widget>[
                    leading,
                    SizedBox(width: widget.leadingGap ?? t.spacing.s3),
                  ],
                  Expanded(child: _buildInput(t, form: form)),
                  if (trailingChildren.isNotEmpty) ...<Widget>[
                    // Mirror the leading gap (`s3`) so text-to-affordance
                    // spacing is symmetric on both ends.
                    SizedBox(width: t.spacing.s3),
                    ...trailingChildren,
                  ],
                ],
              ),
            );
          },
        ),
        StarryFieldFeedback(
          message: message,
          hasError: widget.validationState == StarryTextFieldState.error,
          counter: widget.showCounter && widget.maxLength != null
              ? StarryFieldCounter(
                  controller: controller,
                  maxLength: widget.maxLength!,
                )
              : null,
        ),
      ],
    );
  }

  static Widget? _noCounter(
    BuildContext context, {
    required int currentLength,
    required int? maxLength,
    required bool isFocused,
  }) => null;
}
