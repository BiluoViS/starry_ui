import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../buttons/starry_icon_button.dart';
import '../feedback/starry_dialog.dart';
import '../theme/starry_application_tokens.dart';
import 'starry_action_item.dart';
import 'starry_action_surface.dart';

/// One action in an ordered strip. Ownership, availability, localization and
/// any destructive-operation preview are decided by the application.
@immutable
class StarryMessageActionItem {
  const StarryMessageActionItem({
    required this.id,
    required this.icon,
    required this.label,
    this.onPressed,
    this.inlineLabel,
    this.confirmationLabel,
    this.confirmationHint,
    this.prepareConfirmation,
    this.detailsBuilder,
    this.selected = false,
    this.overflowOnly = false,
  });

  final String id;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  /// Optional brief visible text (for example, a formatted usage summary).
  final String? inlineLabel;

  /// When supplied, activation first arms a labeled, cancellable inline
  /// confirmation. Use an application-owned preview instead for range actions.
  final String? confirmationLabel;

  /// Optional callable-owned explanation, only shown while armed. This is
  /// visible and announced without hover, including when opened via overflow.
  final String? confirmationHint;

  /// Builds the inline confirmation after loading any application preview.
  final Future<StarryMessageActionConfirmation?> Function()?
  prepareConfirmation;

  /// Content of the strip's anchored details panel. Supply this on one item.
  /// When that item is in overflow, the panel anchors to the More button.
  final WidgetBuilder? detailsBuilder;
  final bool selected;
  final bool overflowOnly;

  bool get enabled =>
      onPressed != null ||
      prepareConfirmation != null ||
      detailsBuilder != null;
}

@immutable
class StarryMessageActionConfirmation {
  const StarryMessageActionConfirmation({
    this.title,
    this.hint,
    required this.choices,
  });

  final String? title;
  final String? hint;
  final List<StarryMessageActionChoice> choices;
}

@immutable
class StarryMessageActionChoice {
  const StarryMessageActionChoice({
    required this.label,
    required this.onPressed,
    this.destructive = false,
  });

  final String label;

  /// Returns the next confirmation step, or null to close the confirmation.
  final FutureOr<StarryMessageActionConfirmation?> Function() onPressed;
  final bool destructive;
}

/// A token-based action strip outside a message's content. Inline rows and
/// overflow share descriptors: moving an action never creates a new command.
///
/// Supply a stable key that identifies the rendered answer and its revision.
/// Set [revealed] from the parent message's hover or focus state.
/// Focusing the strip itself also reveals it; touch platforms need no hover.
class StarryMessageActionBar extends StatefulWidget {
  const StarryMessageActionBar({
    super.key,
    required this.items,
    required this.moreLabel,
    this.contextMenuLabel,
    this.timestamp,
    this.alignEnd = false,
    this.revealed = true,
    this.floating = false,
    this.menuOnly = false,
  });

  final List<StarryMessageActionItem> items;
  final String moreLabel;
  final String? contextMenuLabel;
  final String? timestamp;
  final bool alignEnd;
  final bool revealed;

  /// A bounded, out-of-flow strip must not expand into other content.
  /// Give it a full target-sized lane. If the lane cannot fit a complete
  /// interactive target, use [showContextMenu] on the enclosing message;
  /// no clipped controls are exposed.
  final bool floating;

  /// A compact surface can retain a keyboard/context menu anchor only.
  final bool menuOnly;

  @override
  State<StarryMessageActionBar> createState() => _StarryMessageActionBarState();

  /// Routes a gesture on the enclosing message to its mounted action strip.
  static Future<void> showContextMenu(
    BuildContext message, {
    required Key barKey,
    Offset? at,
  }) async {
    _StarryMessageActionBarState? bar;
    void find(Element element) {
      if (bar != null) return;
      if (element is StatefulElement &&
          element.widget.key == barKey &&
          element.state is _StarryMessageActionBarState) {
        bar = element.state as _StarryMessageActionBarState;
        return;
      }
      element.visitChildren(find);
    }

    message.visitChildElements(find);
    if (bar != null) await bar!._openMenu(bar!.context, at: at, all: true);
  }
}

class _StarryMessageActionBarState extends State<StarryMessageActionBar> {
  bool _hovered = false;
  bool _focused = false;
  bool _menuOpen = false;
  String? _pending;
  Object? _activation;
  ModalRoute<StarryMessageActionChoice>? _floatingDialog;
  StarryMessageActionConfirmation? _confirmation;
  Object? _confirmationRequest;
  bool _submitting = false;
  bool _targetsFit = true;
  bool _inlineConfirmationFits = true;
  bool _confirmationOutside = false;
  final _cancelFocus = FocusNode();
  final _details = MenuController();
  final _detailsKey = GlobalKey();
  bool _detailsOpen = false;
  bool _allActions = false;
  final _overflow = ValueNotifier<List<StarryActionItem>>([]);
  Set<String> _menuIds = const {};
  int _layoutEpoch = 0;

  StarryMessageActionItem? _find(String? id) =>
      widget.items.where((item) => item.id == id).firstOrNull;

  @override
  void didUpdateWidget(StarryMessageActionBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pending != null) {
      final item = _find(_pending);
      if (item == null ||
          !item.enabled ||
          (item.confirmationLabel == null &&
              item.prepareConfirmation == null)) {
        _clearConfirmation();
      }
    }
  }

  @override
  void dispose() {
    _clearConfirmation();
    _overflow.dispose();
    _cancelFocus.dispose();
    super.dispose();
  }

  Future<void> _activate(String id) async {
    if (!mounted || _pending != null) return;
    final item = _find(id);
    if (item == null || !item.enabled) return;
    if (item.detailsBuilder != null) {
      if (widget.menuOnly || !_targetsFit) {
        await StarryDialog.show<void>(
          context: context,
          builder: (dialog) => StarryDialog(
            title: item.label,
            content: Builder(builder: item.detailsBuilder!),
            actions: [
              StarryDialogAction(
                label: MaterialLocalizations.of(dialog).closeButtonLabel,
                onPressed: () => Navigator.of(dialog).pop(),
              ),
            ],
          ),
        );
        return;
      }
      if (_details.isOpen) {
        _details.close();
      } else {
        _details.open();
      }
    } else if (item.prepareConfirmation != null ||
        item.confirmationLabel != null) {
      _details.close();
      final activation = Object();
      final outside = widget.floating || !_inlineConfirmationFits;
      setState(() {
        _pending = id;
        _activation = activation;
        _confirmationOutside = outside;
      });
      final prepare =
          item.prepareConfirmation ??
          () async {
            return StarryMessageActionConfirmation(
              hint: item.confirmationHint,
              choices: [
                StarryMessageActionChoice(
                  label: item.confirmationLabel!,
                  destructive: true,
                  onPressed: () {
                    _find(id)?.onPressed?.call();
                    return null;
                  },
                ),
              ],
            );
          };
      if (outside) {
        try {
          await _confirmOutsideStrip(item, activation, prepare);
        } finally {
          if (_isCurrentActivation(activation)) setState(_clearConfirmation);
        }
      } else {
        await _loadConfirmation(prepare, activation);
      }
    } else {
      item.onPressed!();
    }
  }

  // An action ID can be removed and reintroduced while an older preview is
  // awaiting data or a dialog. Each activation owns its entire confirmation.
  bool _isCurrentActivation(Object activation) =>
      mounted && identical(_activation, activation);

  void _dismissFloatingDialog(ModalRoute<StarryMessageActionChoice> route) {
    // Revocation can arrive inside didUpdateWidget or dispose. Remove only the
    // owned route, after the frame, never whichever route is currently on top.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.isActive) route.navigator?.removeRoute(route);
    });
  }

  Future<void> _confirmOutsideStrip(
    StarryMessageActionItem item,
    Object activation,
    FutureOr<StarryMessageActionConfirmation?> Function() prepare,
  ) async {
    var stage = await prepare();
    while (stage != null) {
      if (!mounted || !_isCurrentActivation(activation)) return;
      final visible = stage;
      ModalRoute<StarryMessageActionChoice>? route;
      final choice = await StarryDialog.show<StarryMessageActionChoice>(
        context: context,
        builder: (dialog) {
          route = ModalRoute.of<StarryMessageActionChoice>(dialog);
          if (!_isCurrentActivation(activation)) {
            if (route != null) _dismissFloatingDialog(route!);
            return const SizedBox.shrink();
          }
          _floatingDialog = route;
          return StarryDialog(
            title: visible.title ?? item.label,
            message: visible.hint,
            actions: [
              StarryDialogAction(
                label: MaterialLocalizations.of(dialog).cancelButtonLabel,
                onPressed: () => Navigator.of(dialog).pop(),
              ),
              for (final choice in visible.choices)
                StarryDialogAction(
                  label: choice.label,
                  destructive: choice.destructive,
                  onPressed: () {
                    if (_isCurrentActivation(activation)) {
                      Navigator.of(dialog).pop(choice);
                    }
                  },
                ),
            ],
          );
        },
      );
      if (identical(_floatingDialog, route)) _floatingDialog = null;
      if (!_isCurrentActivation(activation) || choice == null) return;
      setState(() => _submitting = true);
      stage = await choice.onPressed();
      if (_isCurrentActivation(activation)) {
        setState(() => _submitting = false);
      }
    }
  }

  void _clearConfirmation() {
    final dialog = _floatingDialog;
    _floatingDialog = null;
    if (dialog != null) _dismissFloatingDialog(dialog);
    _activation = null;
    _pending = null;
    _confirmation = null;
    _confirmationRequest = null;
    _submitting = false;
    _confirmationOutside = false;
  }

  Future<void> _loadConfirmation(
    FutureOr<StarryMessageActionConfirmation?> Function() load,
    Object activation, {
    bool submitting = false,
  }) async {
    if (!_isCurrentActivation(activation) || _confirmationRequest != null) {
      return;
    }
    final request = Object();
    setState(() {
      _confirmation = null;
      _confirmationRequest = request;
      _submitting = submitting;
    });
    if (!submitting) _cancelFocus.requestFocus();
    StarryMessageActionConfirmation? next;
    try {
      next = await load();
    } finally {
      if (_isCurrentActivation(activation) &&
          identical(request, _confirmationRequest)) {
        setState(() {
          if (next == null) {
            _clearConfirmation();
          } else {
            _confirmation = next;
            _confirmationRequest = null;
            _submitting = false;
            _cancelFocus.requestFocus();
          }
        });
      }
    }
  }

  List<StarryActionItem> _surfaceItems() => [
    for (final action in widget.items)
      if (_allActions || _menuIds.contains(action.id))
        StarryActionItem(
          id: action.id,
          title: action.label,
          subtitle: action.inlineLabel == action.label
              ? null
              : action.inlineLabel,
          selected: action.selected,
          disabled: !action.enabled,
          leadingBuilder: (_) =>
              Icon(action.icon, key: ValueKey('msg_action_${action.id}')),
        ),
  ];

  void _setMenuIds(Set<String> ids) {
    _menuIds = ids;
    if (!_menuOpen) return;
    final epoch = ++_layoutEpoch;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _menuOpen && epoch == _layoutEpoch) {
        _overflow.value = _surfaceItems();
      }
    });
  }

  Future<void> _openMenu(
    BuildContext anchor, {
    Offset? at,
    bool all = false,
  }) async {
    if (_menuOpen || _pending != null || widget.items.isEmpty) return;
    final box = anchor.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    _details.close();
    _allActions = all;
    _overflow.value = _surfaceItems();
    setState(() => _menuOpen = true);
    try {
      await StarryActionSurface.show(
        context: anchor,
        anchorRect: at == null
            ? box.localToGlobal(Offset.zero) & box.size
            : at & const Size(1, 1),
        items: _overflow.value,
        itemsListenable: _overflow,
        title: all
            ? widget.contextMenuLabel ?? widget.moreLabel
            : widget.moreLabel,
        showFilter: false,
        onItemSelected: (item) => unawaited(_activate(item.id)),
      );
    } finally {
      if (mounted) setState(() => _menuOpen = false);
    }
  }

  Widget _icon(
    IconData icon,
    String label,
    VoidCallback? onPressed,
    double size,
  ) => StarryIconButton.custom(
    customIcon: Center(
      child: Icon(
        icon,
        size: size,
        color: onPressed == null
            ? context.starryTokens.semantic.textDisabled
            : context.starryTokens.semantic.textTertiary,
      ),
    ),
    tooltip: label,
    onPressed: onPressed,
    variant: StarryIconButtonVariant.flat,
  );

  double _textWidth(String value, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  Widget _labeled({
    required IconData icon,
    String? text,
    required String label,
    required TextStyle style,
    required VoidCallback? onPressed,
    FocusNode? focusNode,
    double? glyphSize,
  }) {
    final t = context.starryTokens;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        enabled: onPressed != null,
        label: label,
        onTap: onPressed,
        child: ExcludeSemantics(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(t.radius.sm),
              focusNode: focusNode,
              onTap: onPressed,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: t.spacing.s1),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      icon,
                      size: glyphSize ?? t.controlMetrics.iconSm,
                      color: style.color,
                    ),
                    if (text != null) ...[
                      SizedBox(width: t.spacing.s1),
                      Flexible(
                        child: Text(
                          text,
                          style: style,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailAnchor(Widget child, WidgetBuilder buildDetails) {
    final t = context.starryTokens;
    final viewport = MediaQuery.sizeOf(context);
    return MenuAnchor(
      key: _detailsKey,
      controller: _details,
      onOpen: () => setState(() => _detailsOpen = true),
      onClose: () {
        if (mounted) setState(() => _detailsOpen = false);
      },
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(t.semantic.surface),
        padding: WidgetStatePropertyAll(EdgeInsets.all(t.spacing.s3)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(t.radius.md),
          ),
        ),
      ),
      menuChildren: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: math.min(kStarryActionSurfaceWidth, viewport.width / 2),
            maxHeight: viewport.height / 2,
          ),
          child: SingleChildScrollView(
            primary: false,
            child: Builder(builder: buildDetails),
          ),
        ),
      ],
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.starryTokens;
    final style = DefaultTextStyle.of(context).style.merge(
      t.typography.labelSmall.textStyle.copyWith(
        color: t.semantic.textTertiary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final touchPlatform = switch (Theme.of(context).platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => false,
    };
    final visible =
        widget.revealed ||
        _hovered ||
        _focused ||
        _menuOpen ||
        _detailsOpen ||
        _pending != null ||
        touchPlatform ||
        MediaQuery.accessibleNavigationOf(context);
    final needsLargeTargets =
        touchPlatform || MediaQuery.accessibleNavigationOf(context);
    final target = needsLargeTargets
        ? t.controlMetrics.heightXl
        : t.controlMetrics.minTouchTarget;
    final compactGlyph = t.controlMetrics.compactMessageActionGlyph;
    final plainGlyph = needsLargeTargets
        ? t.controlMetrics.iconXs
        : compactGlyph;
    final labeledGlyph = needsLargeTargets
        ? t.controlMetrics.iconSm
        : compactGlyph;
    // Hover/focus never changes the reserved row. Only an explicitly opened
    // confirmation with a warning can add text below it.
    return MouseRegion(
      opaque: false,
      hitTestBehavior: HitTestBehavior.translucent,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Focus(
        canRequestFocus: false,
        onFocusChange: (value) => setState(() => _focused = value),
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.escape &&
              ((_pending != null && !_submitting) || _details.isOpen)) {
            if (_pending != null) setState(_clearConfirmation);
            _details.close();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: IgnorePointer(
          ignoring: !visible,
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : t.motion.durationShort,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.hasBoundedWidth
                    ? constraints.maxWidth
                    : MediaQuery.sizeOf(context).width;
                final gap = needsLargeTargets ? t.spacing.s2 : t.spacing.s0;
                _targetsFit =
                    width >= target &&
                    (!constraints.hasBoundedHeight ||
                        constraints.maxHeight >= target);
                _inlineConfirmationFits =
                    _targetsFit && width >= 2 * target + gap;
                final activation = _activation;
                if (!_inlineConfirmationFits &&
                    activation != null &&
                    !_confirmationOutside) {
                  // A resize must never clip an already armed confirmation.
                  // Invalidate the inline stage; the next activation can use
                  // the independent modal instead.
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!_inlineConfirmationFits &&
                        _isCurrentActivation(activation) &&
                        !_confirmationOutside) {
                      setState(_clearConfirmation);
                    }
                  });
                  return SizedBox(height: _targetsFit ? target : 0);
                }
                if (!_targetsFit) {
                  // The enclosing message remains the context-menu anchor.
                  // A small external lane must not expose a clipped button.
                  _setMenuIds(widget.items.map((item) => item.id).toSet());
                  return const SizedBox.shrink();
                }
                final cancel = MaterialLocalizations.of(
                  context,
                ).cancelButtonLabel;
                final stamp = widget.timestamp;
                final actions = <Widget>[];
                final choices =
                    _confirmation?.choices ??
                    const <StarryMessageActionChoice>[];
                final details = widget.items
                    .where((i) => i.detailsBuilder != null)
                    .firstOrNull;
                final cellHeight = target;
                Widget cell(double width, Widget child) =>
                    SizedBox(width: width, height: cellHeight, child: child);
                Widget choiceButton(
                  StarryMessageActionChoice choice,
                  double maxWidth,
                ) => cell(
                  math.min(
                    maxWidth,
                    math.max(
                      target,
                      _textWidth(choice.label, style) +
                          t.controlMetrics.iconSm +
                          3 * t.spacing.s1,
                    ),
                  ),
                  _labeled(
                    icon: Icons.check_rounded,
                    text: choice.label,
                    label: choice.label,
                    style: choice.destructive
                        ? style.copyWith(color: t.semantic.errorStrong)
                        : style,
                    onPressed: activation == null
                        ? null
                        : () => unawaited(
                            _loadConfirmation(
                              choice.onPressed,
                              activation,
                              submitting: true,
                            ),
                          ),
                  ),
                );
                if (_pending != null && !_confirmationOutside) {
                  final cancelWidth = target;
                  final okWidth = width - cancelWidth - gap;
                  if (choices.isNotEmpty) {
                    actions.add(choiceButton(choices.first, okWidth));
                  } else {
                    actions.add(
                      cell(
                        target,
                        Center(
                          child: SizedBox.square(
                            dimension: t.controlMetrics.iconSm,
                            child: const CircularProgressIndicator.adaptive(),
                          ),
                        ),
                      ),
                    );
                  }
                  actions.add(
                    cell(
                      cancelWidth,
                      _labeled(
                        icon: Icons.close_rounded,
                        label: cancel,
                        style: style,
                        focusNode: _cancelFocus,
                        onPressed: _submitting || activation == null
                            ? null
                            : () {
                                if (_isCurrentActivation(activation)) {
                                  setState(_clearConfirmation);
                                }
                              },
                      ),
                    ),
                  );
                } else {
                  final inline = widget.items
                      .where((item) => !item.overflowOnly)
                      .toList();
                  final hidden = widget.items
                      .where((item) => item.overflowOnly)
                      .map((item) => item.id)
                      .toSet();
                  final stampWidth = stamp == null
                      ? 0.0
                      : math.min(
                          _textWidth(stamp, style),
                          math.max(
                            0.0,
                            width - (widget.items.isEmpty ? 0 : target + gap),
                          ),
                        );
                  double itemWidth(StarryMessageActionItem i) =>
                      i.inlineLabel == null
                      ? target
                      : math.max(
                          target,
                          _textWidth(i.inlineLabel!, style) +
                              labeledGlyph +
                              3 * t.spacing.s1,
                        );
                  final widths = {
                    for (final item in inline) item.id: itemWidth(item),
                  };
                  double occupied =
                      widths.values.fold(0.0, (a, b) => a + b) +
                      stampWidth +
                      (hidden.isEmpty ? 0 : target);
                  int cells =
                      inline.length +
                      (hidden.isEmpty ? 0 : 1) +
                      (stampWidth == 0 ? 0 : 1);
                  while (inline.isNotEmpty &&
                      occupied + math.max(0, cells - 1) * gap > width) {
                    final last = inline.removeLast();
                    occupied -= widths[last.id]!;
                    cells--;
                    if (hidden.isEmpty) {
                      occupied += target;
                      cells++;
                    }
                    hidden.add(last.id);
                  }
                  _setMenuIds(hidden);
                  Widget? time;
                  if (stamp != null && stampWidth > 0) {
                    time = cell(
                      stampWidth,
                      Align(
                        alignment: Alignment.center,
                        child: Tooltip(
                          message: stamp,
                          excludeFromSemantics: true,
                          child: Text(
                            stamp,
                            style: style,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    );
                  }
                  if (widget.alignEnd && time != null) actions.add(time);
                  for (final i in inline) {
                    final fire = !i.enabled
                        ? null
                        : () => unawaited(_activate(i.id));
                    final button = i.inlineLabel == null
                        ? _icon(i.icon, i.label, fire, plainGlyph)
                        : _labeled(
                            icon: i.icon,
                            text: i.inlineLabel!,
                            glyphSize: labeledGlyph,
                            label: i.label,
                            style: !i.enabled
                                ? style.copyWith(color: t.semantic.textDisabled)
                                : style,
                            onPressed: fire,
                          );
                    actions.add(
                      KeyedSubtree(
                        key: ValueKey(i.id),
                        child: cell(
                          widths[i.id]!,
                          i == details
                              ? _detailAnchor(button, details!.detailsBuilder!)
                              : button,
                        ),
                      ),
                    );
                  }
                  if (!widget.alignEnd && time != null) actions.add(time);
                  if (hidden.isNotEmpty) {
                    final more = Builder(
                      builder: (anchor) => _icon(
                        Icons.more_horiz_rounded,
                        widget.moreLabel,
                        () => unawaited(_openMenu(anchor)),
                        plainGlyph,
                      ),
                    );
                    actions.add(
                      cell(
                        target,
                        details != null && hidden.contains(details.id)
                            ? _detailAnchor(more, details.detailsBuilder!)
                            : more,
                      ),
                    );
                  }
                }
                final confirmation = _confirmation;
                final title = confirmation?.title;
                final hint = confirmation?.hint;
                final hintBody =
                    title == null && hint == null && choices.length <= 1
                    ? null
                    : Padding(
                        padding: EdgeInsets.only(
                          top: t.spacing.s1,
                          bottom: t.spacing.s1,
                        ),
                        child: Semantics(
                          container: true,
                          liveRegion: true,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: widget.alignEnd
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                            children: [
                              if (title != null) Text(title, style: style),
                              if (hint != null) Text(hint, style: style),
                              if (choices.length > 1)
                                Wrap(
                                  spacing: gap,
                                  runSpacing: gap,
                                  children: [
                                    for (final choice in choices.skip(1))
                                      choiceButton(choice, width),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: widget.alignEnd
                      ? CrossAxisAlignment.end
                      : CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: cellHeight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: widget.alignEnd
                            ? MainAxisAlignment.end
                            : MainAxisAlignment.start,
                        children: [
                          for (var n = 0; n < actions.length; n++) ...[
                            if (n > 0) SizedBox(width: gap),
                            actions[n],
                          ],
                        ],
                      ),
                    ),
                    if (hintBody != null)
                      if (constraints.hasBoundedHeight)
                        Flexible(
                          child: SingleChildScrollView(
                            primary: false,
                            child: hintBody,
                          ),
                        )
                      else
                        hintBody,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
