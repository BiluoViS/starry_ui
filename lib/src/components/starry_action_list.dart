import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../foundations/ui_strings.dart';
import 'package:flutter/services.dart';

import '../interactions/starry_selected_highlight.dart';
import '../inputs/input_shell.dart';
import '../inputs/starry_switch.dart';
import '../theme/starry_tokens.dart';
import 'starry_action_item.dart';

// All row extents are already known, including section headers. Supplying their
// exact sum prevents the framework's average-of-mounted-rows estimate from
// clamping keyboard reveal to an earlier row in a mixed-height lazy menu.
class _ActionRowsDelegate extends SliverChildBuilderDelegate {
  const _ActionRowsDelegate(
    super.builder, {
    required super.childCount,
    required this.extent,
  });

  final double extent;

  @override
  double estimateMaxScrollOffset(
    int firstIndex,
    int lastIndex,
    double leadingScrollOffset,
    double trailingScrollOffset,
  ) => extent;
}

/// External keyboard driver for a [StarryActionList] that renders without its
/// own focus (external-filter mode, e.g. the chat composer drives navigation).
///
/// While unattached every method is a no-op, so a caller may hold one long-lived
/// and hand it to a panel for its open lifetime. Attach happens when the list
/// builds; detach on dispose releases the references so the callbacks cannot
/// outlive the panel.
class StarryActionListController {
  VoidCallback? _moveUp;
  VoidCallback? _moveDown;
  VoidCallback? _activate;
  VoidCallback? _close;
  Object? _attachment;

  /// True once a live list has registered its navigation callbacks.
  bool get isAttached => _activate != null;

  /// Replaces the attached delegate and returns its ownership-bound cleanup.
  VoidCallback attach({
    required VoidCallback moveUp,
    required VoidCallback moveDown,
    required VoidCallback activate,
    required VoidCallback close,
  }) {
    final attachment = Object();
    _attachment = attachment;
    _moveUp = moveUp;
    _moveDown = moveDown;
    _activate = activate;
    _close = close;
    return () {
      if (identical(_attachment, attachment)) detach();
    };
  }

  /// Detaches the current delegate unconditionally.
  void detach() {
    _attachment = null;
    _moveUp = null;
    _moveDown = null;
    _activate = null;
    _close = null;
  }

  void moveUp() => _moveUp?.call();
  void moveDown() => _moveDown?.call();
  void activate() => _activate?.call();
  void close() => _close?.call();
}

/// A keyboard-navigable, filterable, grouped list of [StarryActionItem]s.
///
/// Shared by the anchored overlay and the bottom-sheet action surfaces:
/// - Up/down move the active row (wrapping), skipping disabled rows.
/// - Enter activates the current row; Escape invokes [onClose].
/// - Typing in the built-in filter field narrows the list by
///   `title + subtitle + keywords`; empty groups disappear.
/// - Group headers are non-activating visual separators.
///
/// The widget owns no surface chrome: callers wrap it with the surface
/// container and constrain its height.
class StarryActionList extends StatefulWidget {
  const StarryActionList({
    required this.items,
    required this.onItemSelected,
    this.onClose,
    this.showFilter = true,
    this.autofocus = true,
    this.controller,
    this.filterPlaceholder,
    this.emptyLabel,
    super.key,
  });

  /// Items rendered at the current panel level.
  final List<StarryActionItem> items;

  /// Called when a non-disabled row is activated (tap or Enter).
  final ValueChanged<StarryActionItem> onItemSelected;

  /// Called on Escape. The surface closes itself; the list never decides
  /// that on its own.
  final VoidCallback? onClose;

  /// Whether the built-in filter field is shown.
  final bool showFilter;

  /// Whether the list shell requests focus on first build.
  final bool autofocus;

  /// Optional external driver: lets a focus-holding caller (the composer) move
  /// the highlight, activate the current row and close the panel when the
  /// list itself has no focus (external-filter mode). Ignored when null, so
  /// the internal autofocus/Plus path keeps its default behavior.
  final StarryActionListController? controller;

  /// Placeholder for the built-in filter field. Callers supply localized
  /// text; when null the localized fallback is used so the component
  /// never hardcodes a language a business assembly cannot override.
  final String? filterPlaceholder;

  /// Empty-state copy shown when no item matches the filter. Callers supply
  /// localized text; falls back to the localized label when null.
  final String? emptyLabel;

  @override
  State<StarryActionList> createState() => _StarryActionListState();
}

class _StarryActionListState extends State<StarryActionList> {
  final _focusNode = FocusNode();
  final _filterController = TextEditingController();
  final _scrollController = ScrollController();
  String? _activeId;
  bool _reveal = false;
  var _query = '';
  VoidCallback? _detachController;

  void _attachController() {
    _detachController = widget.controller?.attach(
      moveUp: () => _move(-1),
      moveDown: () => _move(1),
      activate: _activateCurrent,
      close: () => widget.onClose?.call(),
    );
  }

  @override
  void initState() {
    super.initState();
    // The composer-driven external list keeps its historical "first row is
    // active" behavior; pointer-opened panels start with no active row so no
    // false selection frame is painted before the user navigates by keyboard.
    if (widget.controller != null) {
      _activeId = _activable.firstOrNull?.id;
      _reveal = true;
    }
    _filterController.addListener(_onFilterChanged);
    _attachController();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(StarryActionList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_activeId != null && !identical(widget.items, oldWidget.items)) {
      _reveal = true;
    }
    if (!identical(oldWidget.controller, widget.controller)) {
      _detachController?.call();
      _attachController();
    }
  }

  @override
  void dispose() {
    _detachController?.call();
    _filterController
      ..removeListener(_onFilterChanged)
      ..dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onFilterChanged() {
    if (_filterController.text == _query) return;
    setState(() {
      _query = _filterController.text;
      _activeId = null;
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    });
  }

  List<StarryActionGroup> get _groups =>
      filterAndGroupStarryActionItems(widget.items, _query);

  /// All rows that can receive focus, in render order.
  List<StarryActionItem> get _activable {
    final result = <StarryActionItem>[];
    for (final group in _groups) {
      result.addAll(group.items.where((item) => !item.disabled));
    }
    return result;
  }

  void _move(int delta) {
    final items = _activable;
    if (items.isEmpty) return;
    final index = items.indexWhere((item) => item.id == _activeId);
    final next = index < 0
        ? (delta > 0 ? 0 : items.length - 1)
        : (index + delta) % items.length;
    setState(() {
      _activeId = items[next].id;
      _reveal = true;
    });
  }

  void _activateCurrent() {
    final items = _activable;
    // A removed or newly disabled row must never dispatch its replacement.
    final item = _activeId == null
        ? items.firstOrNull
        : items.where((e) => e.id == _activeId).firstOrNull;
    if (item == null) return;
    setState(() {
      _activeId = item.id;
      _reveal = true;
    });
    widget.onItemSelected(item);
  }

  void _clearKeyboardHighlight() {
    if (_activeId != null) setState(() => _activeId = null);
  }

  void _ensureVisible(String id, double top, double bottom) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _activeId != id || !_scrollController.hasClients) return;
      final p = _scrollController.position;
      final offset = top < p.pixels
          ? top
          : math.max(p.pixels, bottom - p.viewportDimension);
      if (offset != p.pixels) {
        _scrollController.jumpTo(
          offset.clamp(p.minScrollExtent, p.maxScrollExtent),
        );
      }
    });
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    // While the IME is composing (pinyin / kana / hanja), arrow and Enter
    // belong to the candidate window; never treat them as list navigation.
    final composing = _filterController.value.isComposingRangeValid;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        if (composing) return KeyEventResult.ignored;
        _move(1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        if (composing) return KeyEventResult.ignored;
        _move(-1);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter:
      case LogicalKeyboardKey.numpadEnter:
        if (composing) return KeyEventResult.ignored;
        _activateCurrent();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.escape:
        if (composing) return KeyEventResult.ignored;
        widget.onClose?.call();
        return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final groups = _groups;

    // Keep the extent used for keyboard reveal identical to the sliver's,
    // including section headers, subtitles and the user's text scale.
    final scaler = MediaQuery.textScalerOf(context);
    double line(StarryTextStyleToken style) =>
        (scaler.scale(style.size) * style.textStyle.height!).ceilToDouble();
    final headerHeight =
        line(t.typography.labelSmall) + t.spacing.s3 + t.spacing.s1;
    final body = line(t.typography.bodyMedium);
    final subtitle = line(t.typography.bodySmall) + t.spacing.s1;
    final rows = <({String? title, StarryActionItem? item, double height})>[];
    var offset = t.spacing.s1;
    for (final group in groups) {
      if (group.title != null) {
        rows.add((title: group.title, item: null, height: headerHeight));
        offset += headerHeight;
      }
      for (final item in group.items) {
        final height = math.max(
          t.controlMetrics.controlHeight,
          math.max(
                item.toggled == null ? 0.0 : t.controlMetrics.minTouchTarget,
                body + (item.subtitle == null ? 0 : subtitle),
              ) +
              2 * t.controlMetrics.focusBorderWidth,
        );
        rows.add((title: null, item: item, height: height));
        if (_reveal && item.id == _activeId && !item.disabled) {
          _ensureVisible(item.id, offset, offset + height);
        }
        offset += height;
      }
    }
    _reveal = false;
    return Focus(
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: _handleKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showFilter) _buildFilterField(context, t),
          Flexible(
            child: groups.isEmpty
                ? _buildEmpty(context, t)
                : Listener(
                    onPointerDown: (_) => _clearKeyboardHighlight(),
                    child: ListView.custom(
                      controller: _scrollController,
                      shrinkWrap: true,
                      padding: EdgeInsets.symmetric(vertical: t.spacing.s1),
                      itemExtentBuilder: (index, _) =>
                          index < rows.length ? rows[index].height : null,
                      childrenDelegate: _ActionRowsDelegate(
                        (context, index) {
                          final row = rows[index];
                          final item = row.item;
                          if (item == null) {
                            return _buildGroupHeader(context, t, row.title!);
                          }
                          return KeyedSubtree(
                            key: ValueKey(item.id),
                            child: _buildRow(
                              context,
                              t,
                              item,
                              focused: !item.disabled && item.id == _activeId,
                            ),
                          );
                        },
                        childCount: rows.length,
                        extent: offset - t.spacing.s1,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterField(BuildContext context, StarryTokens t) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        t.spacing.s3,
        t.spacing.s2,
        t.spacing.s3,
        t.spacing.s1,
      ),
      // Embedded filter on the panel's own corner language (radius.md — same
      // family as the row highlight) instead of the standalone pill search
      // bar, whose full-round ends clash with the rows. The soft system shell
      // owns rest/focus borders; no hand-rolled decoration.
      child: _StarryActionFilterField(
        controller: _filterController,
        hint: widget.filterPlaceholder ?? UiStrings.of(context).filter,
      ),
    );
  }

  Widget _buildEmpty(BuildContext context, StarryTokens t) {
    final s = t.semantic;
    return Padding(
      padding: EdgeInsets.all(t.spacing.s5),
      child: Text(
        widget.emptyLabel ?? UiStrings.of(context).noResults,
        style: t.typography.bodyMedium.textStyle.copyWith(
          color: s.textSecondary,
        ),
      ),
    );
  }

  Widget _buildGroupHeader(BuildContext context, StarryTokens t, String title) {
    final s = t.semantic;
    return Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          t.spacing.s4,
          t.spacing.s3,
          t.spacing.s4,
          t.spacing.s1,
        ),
        child: Text(
          title.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.typography.labelSmall.textStyle.copyWith(
            color: s.textTertiary,
            letterSpacing: t.letterSpacing.wide,
          ),
        ),
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    StarryTokens t,
    StarryActionItem item, {
    required bool focused,
  }) {
    final s = t.semantic;

    final rowContent = Row(
      children: [
        if (item.leadingBuilder != null) ...[
          IconTheme.merge(
            data: IconThemeData(
              size: t.controlMetrics.iconMd,
              color: s.textSecondary,
            ),
            child: item.leadingBuilder!(context),
          ),
          SizedBox(width: t.spacing.s3),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.typography.bodyMedium.textStyle.copyWith(
                  color: s.textPrimary,
                ),
              ),
              if (item.subtitle != null) ...[
                SizedBox(height: t.spacing.s1),
                Text(
                  item.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: t.typography.bodySmall.textStyle.copyWith(
                    color: s.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(width: t.spacing.s3),
        if (item.toggled != null)
          // Stateful toggle row: the switch IS the state affordance (the row
          // stays the single 48px activation target; the switch mirrors and
          // drives the same state so on/off is never left to guessing).
          StarrySwitch.indicator(value: item.toggled!, enabled: !item.disabled)
        else if (item.selected)
          Icon(Icons.check, size: t.controlMetrics.iconSm, color: s.brand)
        else if (item.hasChildren)
          Icon(
            Icons.chevron_right,
            size: t.controlMetrics.iconMd,
            color: s.textTertiary,
          ),
      ],
    );

    // Focus frame reuses the system selection language (StarrySelectedHighlight):
    // a rounded frame inset from the panel edge. With the panel surface at
    // radius.lg and this gap at spacing.s1, radius.md keeps the frame
    // concentric with the surface (innerRadius = outerRadius - gap).
    // Outer inset + inner padding = spacing.s4, so row content stays aligned
    // with the group headers. The emphasis glow is the t.focus halo, per the
    // action-surface design contract ("焦点行用 t.focus 描边 + focusBorderWidth").
    final row = Padding(
      padding: EdgeInsets.symmetric(horizontal: t.spacing.s1),
      child: InkWell(
        canRequestFocus: false,
        onTap: item.disabled ? null : () => widget.onItemSelected(item),
        borderRadius: BorderRadius.circular(t.radius.md),
        child: StarrySelectedHighlight(
          isSelected: focused,
          borderRadius: BorderRadius.circular(t.radius.md),
          selectedColor: s.brand.withValues(alpha: t.opacity.selectedSurface),
          selectedShadow: [
            BoxShadow(
              color: s.brand.withValues(alpha: t.focus.glowAlpha),
              blurRadius: t.focus.glowBlurRadius,
              spreadRadius: t.focus.glowSpreadRadius,
              offset: t.focus.glowOffset,
            ),
          ],
          padding: EdgeInsets.symmetric(horizontal: t.spacing.s3),
          child: Container(
            // The highlight reserves its focusBorderWidth frame in BOTH states
            // (rest border is transparent), so compensate with the concentric
            // interior height to keep the row at controlHeight in both.
            constraints: BoxConstraints(
              minHeight:
                  t.controlMetrics.controlHeight -
                  2 * t.controlMetrics.focusBorderWidth,
            ),
            alignment: Alignment.centerLeft,
            child: rowContent,
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: !item.disabled,
      selected: item.selected,
      checked: item.toggled,
      container: true,
      child: item.disabled
          ? Opacity(opacity: t.opacity.disabledContent, child: row)
          : row,
    );
  }
}

/// Embedded filter input for the action list, composed on the system
/// [StarryInputShell] (soft variant, radius.md) so every interactive child of
/// the panel shares one corner-radius family. The shell owns the rest/focus
/// border; this widget only wires focus state, the leading search glyph and
/// the borderless text field.
class _StarryActionFilterField extends StatefulWidget {
  const _StarryActionFilterField({
    required this.controller,
    required this.hint,
  });

  final TextEditingController controller;
  final String hint;

  @override
  State<_StarryActionFilterField> createState() =>
      _StarryActionFilterFieldState();
}

class _StarryActionFilterFieldState extends State<_StarryActionFilterField> {
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final s = t.semantic;
    return StarryInputShell(
      focused: _focusNode.hasFocus,
      soft: true,
      controlHeight: t.controlMetrics.heightMd,
      borderRadius: t.radius.md,
      child: Row(
        children: [
          Icon(
            Icons.search,
            size: t.controlMetrics.iconMd,
            color: s.textTertiary,
          ),
          SizedBox(width: t.spacing.s3),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              textAlignVertical: TextAlignVertical.center,
              style: t.typography.bodyMedium.textStyle.copyWith(
                color: s.textPrimary,
              ),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: widget.hint,
                hintStyle: t.typography.bodyMedium.textStyle.copyWith(
                  color: s.textTertiary,
                ),
                contentPadding: EdgeInsets.symmetric(vertical: t.spacing.s3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
