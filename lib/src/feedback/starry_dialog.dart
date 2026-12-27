import 'package:flutter/material.dart';

import '../layout/starry_form_scope.dart';
import '../theme/starry_tokens.dart';
import 'editor_action_button.dart';

enum StarryDialogTone { neutral, info, warning, destructive }

/// A controlled dialog action. The caller owns submission and navigation.
@immutable
class StarryDialogAction {
  const StarryDialogAction({
    required this.label,
    this.key,
    this.icon,
    this.onPressed,
    this.primary = false,
    this.destructive = false,
    this.loading = false,
    this.loadingLabel,
  }) : assert(!loading || loadingLabel != null);

  final String label;
  final Key? key;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool destructive;
  final bool loading;
  final String? loadingLabel;
}

/// Token-driven dialog shell with scrollable content and wrapping actions.
/// Supports custom form/selection content without owning business state.
class StarryDialog extends StatelessWidget {
  const StarryDialog({
    required this.title,
    required this.actions,
    this.message,
    this.content,
    this.tone = StarryDialogTone.neutral,
    super.key,
  }) : _form = false,
       wide = false,
       scrollable = true,
       leadingAction = null,
       assert(message == null || content == null),
       assert(actions.length > 0, 'Provide an explicit closing action.');

  /// Form editors pin their heading and actions. Set [scrollable] to false
  /// when the content owns a bounded viewport (e.g. a lazy picker).
  const StarryDialog.form({
    required this.title,
    required Widget this.content,
    required this.actions,
    this.leadingAction,
    this.wide = false,
    this.scrollable = true,
    super.key,
  }) : _form = true,
       message = null,
       tone = StarryDialogTone.neutral,
       assert(actions.length > 0);

  final bool _form;

  /// Multi-column forms can use the medium (840) pane instead of compact.
  final bool wide;
  final bool scrollable;
  final StarryDialogAction? leadingAction;

  final String title;
  final String? message;
  final Widget? content;
  final StarryDialogTone tone;
  final List<StarryDialogAction> actions;

  /// Opens a modal in the selected navigator. The builder's context is inside
  /// that route; use it for Navigator.pop, including with nested navigators.
  ///
  /// [barrierDismissible] controls outside taps and Escape. System back/pop
  /// guards belong to the caller (use PopScope when editing must be protected).
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    bool useRootNavigator = true,
    RouteSettings? routeSettings,
  }) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return showDialog<T>(
      context: context,
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierColor: t.semantic.scrim,
      useRootNavigator: useRootNavigator,
      routeSettings: routeSettings,
      requestFocus: true,
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      animationStyle: AnimationStyle(
        duration: reducedMotion ? Duration.zero : t.motion.durationShort,
        reverseDuration: reducedMotion ? Duration.zero : t.motion.durationShort,
        curve: t.motion.easingStandard,
        reverseCurve: t.motion.easingStandard.flipped,
      ),
    );
  }

  /// Returns true on confirmation, false on the explicit cancel action and
  /// null on route dismissal. Labels are supplied by the application's i18n.
  static Future<bool?> confirm({
    required BuildContext context,
    required String title,
    required String confirmLabel,
    required String cancelLabel,
    String? message,
    StarryDialogTone tone = StarryDialogTone.neutral,
    bool barrierDismissible = true,
    bool useRootNavigator = true,
  }) => show<bool>(
    context: context,
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
    builder: (dialogContext) => StarryDialog(
      title: title,
      message: message,
      tone: tone,
      actions: [
        StarryDialogAction(
          label: cancelLabel,
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        StarryDialogAction(
          label: confirmLabel,
          primary: true,
          destructive: tone == StarryDialogTone.destructive,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    assert(
      actions.where((action) => action.primary).length <= 1,
      'A dialog has at most one primary action.',
    );
    final t = Theme.of(context).extension<StarryTokens>()!;
    final s = t.semantic;
    final (icon, color) = switch (tone) {
      StarryDialogTone.neutral => (null, s.textPrimary),
      StarryDialogTone.info => (Icons.info_outline, s.infoStrong),
      StarryDialogTone.warning => (
        Icons.warning_amber_rounded,
        s.warningStrong,
      ),
      StarryDialogTone.destructive => (
        Icons.warning_amber_rounded,
        s.errorStrong,
      ),
    };
    final body = message == null ? content : Text(message!);

    return Dialog(
      backgroundColor: s.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_form ? t.radius.xxl : t.radius.xl),
        side: BorderSide(
          color: s.border,
          width: t.controlMetrics.restBorderWidth,
        ),
      ),
      constraints: BoxConstraints(
        maxWidth: wide ? t.breakpoints.medium : t.breakpoints.compact,
      ),
      insetPadding: EdgeInsets.all(t.spacing.s4),
      insetAnimationDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : t.motion.durationShort,
      insetAnimationCurve: t.motion.easingStandard,
      child: _form
          ? StarryFormScope(child: _formBody(t))
          : Padding(
              padding: EdgeInsets.all(t.spacing.s6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The title and body scroll together on short screens, leaving
                  // closing actions visible even with an on-screen keyboard.
                  Flexible(
                    child: SingleChildScrollView(
                      primary: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (icon != null) ...[
                                ExcludeSemantics(
                                  child: Icon(
                                    icon,
                                    size: t.controlMetrics.iconXl,
                                    color: color,
                                  ),
                                ),
                                SizedBox(width: t.spacing.s2),
                              ],
                              Expanded(
                                child: Semantics(
                                  namesRoute: true,
                                  header: true,
                                  child: Text(
                                    title,
                                    style: t.typography.titleLarge.textStyle
                                        .copyWith(color: s.textPrimary),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (body != null) ...[
                            SizedBox(height: t.spacing.s4),
                            DefaultTextStyle.merge(
                              style: t.typography.bodyLarge.textStyle.copyWith(
                                color: s.textPrimary,
                              ),
                              child: body,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: t.spacing.s6),
                  Flexible(
                    child: SingleChildScrollView(
                      primary: false,
                      child: StarryActionBar(actions: actions),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _formBody(StarryTokens t) => LayoutBuilder(
    builder: (context, bounds) {
      final gap = bounds.maxWidth < t.breakpoints.compact
          ? t.spacing.s4
          : t.spacing.s6;
      final heading = Semantics(
        header: true,
        namesRoute: true,
        child: Text(title, style: context.starrySettings.title),
      );
      final footer = StarryActionBar(actions: actions, leading: leadingAction);
      final body = DefaultTextStyle.merge(
        style: context.starrySettings.itemLabel,
        child: content!,
      );
      // Cap chrome independently. Keep the same body subtree when the keyboard
      // changes the available height so focus and unfinished edits survive.
      final vertical = bounds.maxHeight < t.breakpoints.compact
          ? t.spacing.s2
          : gap;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: bounds.maxHeight / 4),
            child: SingleChildScrollView(
              primary: false,
              padding: EdgeInsets.symmetric(
                horizontal: gap,
                vertical: vertical,
              ),
              child: heading,
            ),
          ),
          // Keep the desktop scrollbar in the gutter, away from the last
          // choice column and the trailing edge of toggle rows.
          Flexible(
            child: scrollable
                ? SingleChildScrollView(
                    primary: false,
                    padding: EdgeInsets.symmetric(horizontal: gap),
                    child: body,
                  )
                : Padding(
                    padding: EdgeInsets.symmetric(horizontal: gap),
                    child: body,
                  ),
          ),
          Divider(
            height: t.controlMetrics.borderThin,
            color: t.semantic.border,
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: bounds.maxHeight / 2),
            child: SingleChildScrollView(
              primary: false,
              padding: EdgeInsets.symmetric(
                horizontal: gap,
                vertical: t.spacing.s3,
              ),
              child: footer,
            ),
          ),
        ],
      );
    },
  );
}

/// Content-sized actions shared by settings pages and editor footers.
class StarryActionBar extends StatelessWidget {
  const StarryActionBar({required this.actions, this.leading, super.key})
    : _inline = false;

  /// Fits alongside a heading in a Wrap or OverflowBar. The parent positions
  /// the group, and the actions wrap when the group itself runs out of room.
  const StarryActionBar.inline({required this.actions, super.key})
    : leading = null,
      _inline = true;

  final bool _inline;
  final List<StarryDialogAction> actions;
  final StarryDialogAction? leading;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    assert(
      actions.where((a) => a.primary).length <= 1 && leading?.primary != true,
    );
    Widget button(StarryDialogAction action) => Semantics(
      liveRegion: action.loading,
      child: StarryEditorActionButton(
        key: action.key,
        icon: action.icon,
        label: action.loading ? action.loadingLabel! : action.label,
        primary: action.primary,
        destructive: action.destructive,
        loading: action.loading,
        onPressed: action.onPressed,
      ),
    );
    final trailing = Wrap(
      alignment: WrapAlignment.end,
      spacing: t.spacing.s2,
      runSpacing: t.spacing.s2,
      children: [for (final action in actions) button(action)],
    );
    if (_inline) return trailing;
    if (leading == null) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        heightFactor: 1,
        child: trailing,
      );
    }
    return OverflowBar(
      alignment: MainAxisAlignment.spaceBetween,
      spacing: t.spacing.s2,
      overflowSpacing: t.spacing.s2,
      overflowAlignment: OverflowBarAlignment.end,
      children: [button(leading!), trailing],
    );
  }
}
