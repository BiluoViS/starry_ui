import 'package:flutter/material.dart';

import '../theme/starry_tokens.dart';

/// One real runtime step rendered in the expanded timeline. The component never
/// invents a step: [icon] and [label] are supplied by the caller's real event
/// stream; [icon] may be null and falls back to a neutral dot marker.
class StarryWorkflowStep {
  const StarryWorkflowStep({
    this.icon,
    required this.label,
    this.onTap,
    this.id,
    this.content,
    this.detailsBuilder,
    this.children = const [],
    this.keepVisible = false,
    this.isActive = false,
  });

  /// Stable identity within a summary, including across tool group changes.
  final Object? id;
  final Widget? content;
  final WidgetBuilder? detailsBuilder;
  final List<StarryWorkflowStep> children;
  final bool keepVisible;
  final bool isActive;

  final IconData? icon;
  final String label;
  final VoidCallback? onTap;
}

/// Collapsible single-row assistant summary: an optional avatar slot, the author
/// name, a smaller gray already-formatted [elapsedText], and a chevron that
/// expands the caller-provided [steps] timeline.
///
/// The component owns no clock and synthesizes no content: [elapsedText] is
/// already formatted by the caller (wording semantics — "思考 N 秒" only when a
/// real reasoning duration exists; otherwise a generic elapsed label) and
/// [steps] are real events. When [steps] is empty the row is non-interactive and
/// shows no chevron.
class StarryWorkflowSummary extends StatefulWidget {
  const StarryWorkflowSummary({
    required this.name,
    this.elapsedText,
    this.steps = const <StarryWorkflowStep>[],
    this.avatar,
    this.initiallyExpanded = false,
    this.isRunning = false,
    super.key,
  });

  /// Display / author name shown next to the avatar slot.
  final String name;

  /// Caller-formatted elapsed label; omitted or blank hides the gray suffix.
  final String? elapsedText;

  /// Real runtime steps; empty hides the chevron and collapse affordance.
  final List<StarryWorkflowStep> steps;

  /// Shared avatar slot supplied by the caller; this component never loads an
  /// image itself.
  final Widget? avatar;

  final bool initiallyExpanded;

  /// True during activity, false once the answer starts.
  final bool isRunning;

  @override
  State<StarryWorkflowSummary> createState() => _StarryWorkflowSummaryState();
}

/// A shared leading column for the author avatar and each step at this level.
/// Only nested content advances to the next column.
class _TimelineTrack {
  const _TimelineTrack(this.tokens);

  final StarryTokens tokens;

  double get width => tokens.controlMetrics.iconXl;
  double get gap => tokens.spacing.s2;
  double get contentStart => width + gap;
  double get marker => tokens.controlMetrics.iconXs;
  double get stroke => tokens.controlMetrics.borderThin;
  double get strokeStart => (width - stroke) / 2;

  Widget atCenter(Widget child) => SizedBox(
    width: width,
    child: Center(heightFactor: 1, child: child),
  );
}

class _StarryWorkflowSummaryState extends State<StarryWorkflowSummary> {
  late bool _expanded = widget.initiallyExpanded || widget.isRunning;
  bool _hovered = false;
  // Preserve the mounted detail reader when a leaf moves into a new group.
  final _rowKeys = <Object, GlobalKey<_TimelineRowState>>{};
  final _groupsToOpen = <Object>{};
  bool get _hasSteps => widget.steps.isNotEmpty;

  Iterable<StarryWorkflowStep> _rows(List<StarryWorkflowStep> steps) sync* {
    for (final step in steps) {
      yield step;
      yield* _rows(step.children);
    }
  }

  List<Widget> _level(
    List<StarryWorkflowStep> steps,
    _TimelineTrack track, {
    bool? expanded,
  }) {
    final visibleIndices = [
      for (var i = 0; i < steps.length; i++)
        if (expanded != false || steps[i].keepVisible) i,
    ];
    final positions = {
      for (var i = 0; i < visibleIndices.length; i++) visibleIndices[i]: i,
    };
    Widget buildRow(int i) {
      final position = positions[i];
      final previous = position == null
          ? i - 1
          : position > 0
          ? visibleIndices[position - 1]
          : -1;
      final next = position == null
          ? i + 1
          : position + 1 < visibleIndices.length
          ? visibleIndices[position + 1]
          : steps.length;
      final step = steps[i];
      Widget child() => _row(
        step,
        track: track,
        before: previous >= 0 && steps[previous].content == null,
        after: next < steps.length && steps[next].content == null,
      );
      if (expanded == null) return child();
      final visible = position != null;
      return _StepDetailReveal(
        key: step.id == null ? null : ValueKey(step.id),
        expanded: visible,
        // Rows arriving in an already-open group mount immediately. In
        // particular, the leaf's GlobalKey must be available in the same frame
        // when it moves from the original timeline into a new group.
        initiallyExpanded: visible,
        detailsBuilder: (_) => child(),
      );
    }

    return [for (var i = 0; i < steps.length; i++) buildRow(i)];
  }

  Widget _row(
    StarryWorkflowStep step, {
    required _TimelineTrack track,
    required bool before,
    required bool after,
  }) {
    final id = step.id;
    return _TimelineRow(
      step,
      key: id == null ? null : _rowKeys.putIfAbsent(id, GlobalKey.new),
      track: track,
      buildLevel: (children, expanded) =>
          _level(children, track, expanded: expanded),
      linkBefore: before,
      linkAfter: after,
      openOnRegroup: _groupsToOpen.remove(id),
    );
  }

  void _save() {
    if (widget.key is PageStorageKey) {
      PageStorage.maybeOf(context)?.writeState(
        context,
        (widget.isRunning, _expanded),
        identifier: (StarryWorkflowSummary, widget.key),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.key is! PageStorageKey) return;
    final saved = PageStorage.maybeOf(
      context,
    )?.readState(context, identifier: (StarryWorkflowSummary, widget.key));
    if (saved is (bool, bool) && saved.$1 == widget.isRunning) {
      _expanded = saved.$2;
    }
  }

  @override
  void didUpdateWidget(covariant StarryWorkflowSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    _groupsToOpen.clear();
    if (oldWidget.isRunning != widget.isRunning) {
      _expanded = widget.isRunning;
      _save();
    } else {
      final oldParents = {
        for (final group in _rows(oldWidget.steps))
          for (final child in group.children) child.id: group.id,
      };
      for (final group in _rows(widget.steps)) {
        final id = group.id;
        if (id != null &&
            group.children.any(
              (child) =>
                  child.id != null &&
                  oldParents[child.id] != id &&
                  _rowKeys[child.id]?.currentState?._open == true,
            )) {
          _groupsToOpen.add(id);
        }
      }
    }
    final ids = _rows(widget.steps).map((step) => step.id).toSet();
    _rowKeys.removeWhere((id, _) => !ids.contains(id));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final s = t.semantic;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : t.motion.durationMedium;

    final track = _TimelineTrack(t);
    final pinned = widget.steps.where((step) => step.keepVisible).toList();
    final shown = _expanded || pinned.isEmpty ? widget.steps : pinned;
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        if (widget.avatar != null) ...<Widget>[
          track.atCenter(widget.avatar!),
          SizedBox(width: track.gap),
        ],
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Flexible(
                child: _Title(
                  widget.name,
                  hovered: _hovered,
                  style: t.typography.labelSmall.textStyle.copyWith(
                    color: _hovered ? s.textPrimary : s.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (widget.elapsedText != null &&
                  widget.elapsedText!.trim().isNotEmpty) ...<Widget>[
                SizedBox(width: t.spacing.s1),
                Flexible(
                  flex: 3,
                  child: _Title(
                    widget.elapsedText!.trim(),
                    hovered: _hovered,
                    style: t.typography.bodySmall.textStyle.copyWith(
                      color: _hovered ? s.textPrimary : s.textSecondary,
                      fontWeight: FontWeight.w300,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_hasSteps) ...<Widget>[
          SizedBox(width: t.spacing.s1),
          AnimatedRotation(
            turns: _expanded
                ? (Directionality.of(context) == TextDirection.rtl
                      ? -0.25
                      : 0.25)
                : 0,
            duration: duration,
            curve: t.motion.easingStandard,
            child: Icon(
              Icons.keyboard_arrow_right_rounded,
              size: t.controlMetrics.iconSm,
              color: _hovered ? s.textPrimary : s.textSecondary,
            ),
          ),
        ],
      ],
    );

    final row = _hasSteps
        ? Semantics(
            container: true,
            button: true,
            expanded: _expanded,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => setState(() {
                  _expanded = !_expanded;
                  _save();
                }),
                onHover: (value) => setState(() => _hovered = value),
                hoverColor: Colors.transparent,
                highlightColor: Colors.transparent,
                splashFactory: NoSplash.splashFactory,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: t.controlMetrics.minTouchTarget,
                  ),
                  child: header,
                ),
              ),
            ),
          )
        : header;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        row,
        TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: 0,
            end: _hasSteps && (_expanded || pinned.isNotEmpty) ? 1 : 0,
          ),
          duration: duration,
          curve: t.motion.easingStandard,
          builder: (context, value, child) {
            if (value == 0) return const SizedBox.shrink();
            return ClipRect(
              child: Align(
                alignment: AlignmentDirectional.topStart,
                heightFactor: value,
                child: Opacity(opacity: value, child: child),
              ),
            );
          },
          child: Padding(
            padding: EdgeInsets.only(top: t.spacing.s1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: _level(shown, track),
            ),
          ),
        ),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.label, {required this.style, required this.hovered});
  final String label;
  final TextStyle style;
  final bool hovered;
  @override
  Widget build(BuildContext context) {
    final bold = style.copyWith(
      fontWeight: style.fontWeight == FontWeight.w500
          ? FontWeight.w600
          : FontWeight.w400,
    );
    // Reserve the heavier title width without a second selectable label.
    return Stack(
      alignment: AlignmentDirectional.centerStart,
      children: [
        ExcludeSemantics(
          child: SelectionContainer.disabled(
            child: Opacity(
              opacity: 0,
              child: RichText(
                textScaler: MediaQuery.textScalerOf(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                text: TextSpan(text: label, style: bold),
              ),
            ),
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: hovered ? bold : style,
        ),
      ],
    );
  }
}

class _TimelineRow extends StatefulWidget {
  const _TimelineRow(
    this.step, {
    required this.track,
    required this.buildLevel,
    required this.linkBefore,
    required this.linkAfter,
    required this.openOnRegroup,
    super.key,
  });
  final StarryWorkflowStep step;
  final _TimelineTrack track;
  final List<Widget> Function(List<StarryWorkflowStep>, bool expanded)
  buildLevel;
  final bool linkBefore, linkAfter;
  final bool openOnRegroup;
  @override
  State<_TimelineRow> createState() => _TimelineRowState();
}

class _TimelineRowState extends State<_TimelineRow> {
  late bool _open = widget.openOnRegroup;
  bool _hover = false;
  @override
  void didUpdateWidget(_TimelineRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.step.isActive && !widget.step.isActive ||
        oldWidget.step.detailsBuilder != null &&
            widget.step.detailsBuilder == null) {
      _open = false;
    }
    if (widget.openOnRegroup) _open = true;
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.step;
    final t = Theme.of(context).extension<StarryTokens>()!;
    final s = t.semantic;
    final expandable = step.children.isNotEmpty || step.detailsBuilder != null;
    final clickable = expandable || step.onTap != null;
    final color = _hover ? s.textPrimary : s.textSecondary;
    final style = t.typography.bodySmall.textStyle.copyWith(
      color: color,
      fontWeight: FontWeight.w300,
    );
    final title = Row(
      children: [
        widget.track.atCenter(
          Icon(
            step.icon ?? Icons.circle_outlined,
            size: widget.track.marker,
            color: color,
          ),
        ),
        SizedBox(width: widget.track.gap),
        Flexible(
          child: clickable
              ? _Title(step.label, style: style, hovered: _hover)
              : Semantics(
                  container: true,
                  child: Text(step.label, style: style),
                ),
        ),
        if (clickable)
          Icon(
            _open ? Icons.expand_more : Icons.chevron_right,
            size: t.controlMetrics.iconSm,
            color: color,
          ),
      ],
    );
    final needsLargeTargets = switch (Theme.of(context).platform) {
      TargetPlatform.android ||
      TargetPlatform.iOS ||
      TargetPlatform.fuchsia => true,
      _ => MediaQuery.accessibleNavigationOf(context),
    };
    final rowHeight = needsLargeTargets
        ? t.controlMetrics.minTouchTarget
        : t.controlMetrics.heightXs;
    final iconSize = widget.track.marker;
    final headerHeight =
        rowHeight >
            MediaQuery.textScalerOf(context).scale(style.fontSize ?? iconSize) *
                (style.height ?? 1)
        ? rowHeight
        : MediaQuery.textScalerOf(context).scale(style.fontSize ?? iconSize) *
              (style.height ?? 1);
    final header = ConstrainedBox(
      constraints: BoxConstraints(minHeight: headerHeight),
      child: Align(alignment: AlignmentDirectional.centerStart, child: title),
    );
    final descendants = widget.buildLevel(step.children, _open);
    final body = Padding(
      padding: EdgeInsets.only(bottom: t.spacing.s1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (step.content != null)
            step.content!
          else if (!clickable)
            header
          else
            Semantics(
              button: true,
              expanded: expandable ? _open : null,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  hoverColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  splashFactory: NoSplash.splashFactory,
                  onHover: (value) => setState(() => _hover = value),
                  onTap: expandable
                      ? () => setState(() => _open = !_open)
                      : step.onTap,
                  child: header,
                ),
              ),
            ),
          if (step.detailsBuilder != null || descendants.isNotEmpty)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: widget.track.contentStart,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (step.detailsBuilder != null)
                    _StepDetailReveal(
                      expanded: _open,
                      detailsBuilder: step.detailsBuilder!,
                    ),
                  ...descendants,
                ],
              ),
            ),
        ],
      ),
    );
    final track = widget.track;
    Widget rail(String key) => IgnorePointer(
      key: ValueKey(key),
      child: ColoredBox(color: s.border),
    );
    return Stack(
      children: [
        if (step.content == null && widget.linkBefore)
          PositionedDirectional(
            start: track.strokeStart,
            width: track.stroke,
            top: 0,
            height: (headerHeight - iconSize) / 2,
            child: rail('starry-timeline-previous'),
          ),
        if (step.content == null && widget.linkAfter)
          PositionedDirectional(
            start: track.strokeStart,
            width: track.stroke,
            top: (headerHeight + iconSize) / 2,
            bottom: 0,
            child: rail('starry-timeline-next'),
          ),
        body,
      ],
    );
  }
}

/// Animate the actual inline content, not just the chevron. The same body
/// stays attached while closing; fully closed content exposes no semantics,
/// pointer targets or keyboard focus and is not built until it opens.
class _StepDetailReveal extends StatelessWidget {
  const _StepDetailReveal({
    super.key,
    required this.expanded,
    required this.detailsBuilder,
    this.initiallyExpanded = false,
  });

  final bool expanded;
  final WidgetBuilder detailsBuilder;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final motion = Theme.of(context).extension<StarryTokens>()!.motion;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      return expanded
          ? Builder(builder: detailsBuilder)
          : const SizedBox.shrink();
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(
        begin: initiallyExpanded ? 1 : 0,
        end: expanded ? 1 : 0,
      ),
      duration: motion.durationShort,
      curve: motion.easingStandard,
      builder: (context, progress, child) {
        if (progress <= 0) return const SizedBox.shrink();
        return ClipRect(
          child: Align(
            alignment: AlignmentDirectional.topStart,
            heightFactor: progress,
            child: Opacity(
              opacity: progress.clamp(0.0, 1.0).toDouble(),
              child: IgnorePointer(
                ignoring: !expanded,
                child: ExcludeFocus(
                  excluding: !expanded,
                  child: ExcludeSemantics(excluding: !expanded, child: child),
                ),
              ),
            ),
          ),
        );
      },
      child: Builder(builder: detailsBuilder),
    );
  }
}
