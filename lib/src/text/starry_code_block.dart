import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui show BoxHeightStyle;
import 'package:flutter/services.dart';

import '../components/starry_surface.dart';
import '../feedback/editor_action_button.dart';
import '../theme/starry_application_tokens.dart';
import '../theme/starry_tokens.dart';

part 'starry_code_diff_markers.dart';

/// Use the platform's existing fixed-width families, not a font file bundled
/// for the replica or an accidental proportional generic fallback.
const starryFixedWidthFamily = 'Consolas';
const starryFixedWidthFallbacks = [
  'Menlo',
  'DejaVu Sans Mono',
  'monospace',
  StarryTypography.fontFamilyCjk,
];

/// Paints a host-owned shell around the fully padded code card content.
typedef StarryCodeBlockShellBuilder =
    Widget Function(BuildContext context, Widget paddedContent);

/// The sole code display for Markdown and source editors' previews.
class StarryCodeBlock extends StatefulWidget {
  const StarryCodeBlock({
    required this.code,
    this.title,
    this.language,
    this.maxHeight,
    this.copyLabel,
    this.copyingLabel,
    this.copiedLabel,
    this.copyErrorLabel,
    this.onCopy,
    this.onCopyError,
    this.embedded = false,
    this.shellBuilder,
    this.softWrap = true,
    this.omitFinalLineEndingInView = false,
    this.dense = false,
    this.showWrapToggle = false,
    this.wrapLabel = 'Wrap lines',
    this.unwrapLabel = 'Turn off line wrapping',
    super.key,
  }) : assert(
         maxHeight == null || (maxHeight > 0 && maxHeight < double.infinity),
       ),
       assert(
         copyLabel == null ||
             (copyingLabel != null &&
                 copiedLabel != null &&
                 copyErrorLabel != null),
       );

  final String code;
  final String? title, language;
  final double? maxHeight;
  final String? copyLabel, copyingLabel, copiedLabel, copyErrorLabel;
  final Future<void> Function(String code)? onCopy;
  final void Function(Object error, StackTrace stackTrace)? onCopyError;
  final bool embedded, softWrap, showWrapToggle;

  /// Overrides only the outer shell when [embedded] is false. Content,
  /// insets, natural width, controls, and interactions remain owned here.
  final StarryCodeBlockShellBuilder? shellBuilder;
  final bool omitFinalLineEndingInView;
  final bool dense;
  final String wrapLabel, unwrapLabel;

  @override
  State<StarryCodeBlock> createState() => _StarryCodeBlockState();
}

class _StarryCodeBlockState extends State<StarryCodeBlock> {
  bool _copying = false, _copied = false, _failed = false;
  late bool _wrap = widget.softWrap;
  final _horizontal = ScrollController();
  int _revision = 0;

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(StarryCodeBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code) {
      _revision++;
      _copied = false;
      _failed = false;
    }
    if (oldWidget.softWrap != widget.softWrap) _wrap = widget.softWrap;
  }

  Future<void> _copy() async {
    if (_copying) return;
    final revision = _revision;
    final source = widget.code;
    final writer = widget.onCopy;
    final errorHandler = widget.onCopyError;
    setState(() {
      _copying = true;
      _copied = false;
      _failed = false;
    });
    try {
      if (writer == null) {
        await Clipboard.setData(ClipboardData(text: source));
      } else {
        await writer(source);
      }
      if (!mounted) return;
      setState(() {
        _copying = false;
        _copied = revision == _revision;
      });
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _copying = false;
          _failed = revision == _revision;
        });
      }
      errorHandler?.call(error, stackTrace);
    }
  }

  void _toggleWrap() => setState(() => _wrap = !_wrap);

  @override
  Widget build(BuildContext context) {
    final t = context.starryTokens;
    final colors = context.starryApplicationTokens.code;
    final language = widget.language?.trim();
    final languageTitle = switch (language?.toLowerCase()) {
      'python' || 'py' => 'Python',
      'diff' || 'patch' => 'Diff',
      _ => (language?.isEmpty ?? true) ? null : language,
    };
    final label = widget.title ?? languageTitle;
    final displayed = widget.omitFinalLineEndingInView
        ? widget.code.replaceFirst(RegExp(r'(?:\r\n|\r|\n)$'), '')
        : widget.code;
    final copyStatus = widget.copyLabel == null
        ? null
        : _copying
        ? widget.copyingLabel
        : _copied
        ? widget.copiedLabel
        : widget.copyLabel;
    final copyIcon = _copied ? Icons.check : Icons.copy_outlined;
    final styles =
        (widget.dense ? t.typography.bodySmall : t.typography.bodyMedium)
            .textStyle
            .copyWith(
              color: colors.codeText,
              fontFamily: starryFixedWidthFamily,
              fontFamilyFallback: starryFixedWidthFallbacks,
              height: widget.dense ? 1.64 : null,
            );
    final signs = <_DiffSign>[];
    final spans = _highlight(displayed, language, t, signs);
    final textScaler = MediaQuery.textScalerOf(context);
    final sourceSpan = TextSpan(style: styles, children: spans);
    double measureLineWidth() {
      final painter = TextPainter(
        text: sourceSpan,
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout(maxWidth: 1600);
      final width = painter.maxIntrinsicWidth;
      painter.dispose();
      return width;
    }

    late final intrinsicLineWidth = measureLineWidth();
    Widget selection = Builder(
      builder: (context) {
        final rich = RichText(
          text: sourceSpan,
          textDirection: TextDirection.ltr,
          textScaler: textScaler,
          softWrap: _wrap,
          selectionRegistrar: SelectionContainer.maybeOf(context),
          selectionColor:
              DefaultSelectionStyle.of(context).selectionColor ??
              DefaultSelectionStyle.defaultColor,
        );
        return signs.isEmpty ? rich : _DiffSignLayer(signs: signs, child: rich);
      },
    );
    if (SelectionContainer.maybeOf(context) == null) {
      selection = SelectionArea(child: selection);
    }
    if (!_wrap) {
      final textPane = selection;
      selection = LayoutBuilder(
        builder: (context, constraints) {
          const thumbThickness = 6.0;
          final needsRail =
              constraints.hasBoundedWidth &&
              intrinsicLineWidth > constraints.maxWidth + .5;
          final viewport = SingleChildScrollView(
            controller: _horizontal,
            primary: false,
            scrollDirection: Axis.horizontal,
            // The shown rail stays below the ink, even on the final code row.
            // Short code does not get a blank gutter or a useless thumb.
            child: needsRail
                ? Padding(
                    padding: const EdgeInsets.only(bottom: thumbThickness + 3),
                    child: textPane,
                  )
                : textPane,
          );
          return ScrollConfiguration(
            behavior: ScrollConfiguration.of(
              context,
            ).copyWith(scrollbars: false),
            child: needsRail
                ? Scrollbar(
                    controller: _horizontal,
                    thickness: thumbThickness,
                    thumbVisibility: true,
                    notificationPredicate: (note) =>
                        note.metrics.axis == Axis.horizontal,
                    child: viewport,
                  )
                : viewport,
          );
        },
      );
    }
    if (widget.maxHeight != null) {
      selection = ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxHeight!),
        child: SingleChildScrollView(primary: false, child: selection),
      );
    }
    final toolBar = Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, room) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (label != null &&
                    !widget.embedded &&
                    room.maxWidth >= 35) ...[
                  Icon(Icons.code_rounded, size: 18, color: colors.copyIdle),
                  SizedBox(width: t.spacing.s2),
                ],
                if (label != null)
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.typography.labelMedium.textStyle.copyWith(
                        color: colors.copyIdle,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (widget.showWrapToggle)
          Semantics(
            toggled: _wrap,
            child: IconButton(
              tooltip: _wrap ? widget.unwrapLabel : widget.wrapLabel,
              iconSize: 17,
              isSelected: _wrap,
              onPressed: _toggleWrap,
              icon: Icon(
                Icons.wrap_text,
                color: _wrap ? colors.copySuccess : colors.copyIdle,
              ),
            ),
          ),
        if (copyStatus != null)
          Semantics(
            liveRegion: true,
            child: widget.embedded
                ? StarryEditorActionButton(
                    label: copyStatus,
                    icon: copyIcon,
                    loading: _copying,
                    onPressed: _copy,
                  )
                : IconButton(
                    tooltip: copyStatus,
                    iconSize: 17,
                    onPressed: _copying ? null : _copy,
                    icon: Icon(
                      copyIcon,
                      color: _copied ? colors.copySuccess : colors.copyIdle,
                    ),
                  ),
          ),
      ],
    );
    final pad = t.spacing.s5;
    final denseCard = widget.dense && !widget.embedded;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null || copyStatus != null || widget.showWrapToggle)
          SelectionContainer.disabled(
            child: denseCard
                ? Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: pad,
                      end: t.spacing.s2,
                    ),
                    child: toolBar,
                  )
                : toolBar,
          ),
        if (!widget.embedded)
          SizedBox(height: denseCard ? t.spacing.s1 : t.spacing.s2),
        if (denseCard)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: pad),
            child: selection,
          )
        else
          selection,
        if (_failed && widget.copyErrorLabel != null)
          Padding(
            padding: EdgeInsets.fromLTRB(
              denseCard ? pad : 0,
              t.spacing.s2,
              denseCard ? pad : 0,
              0,
            ),
            child: Semantics(
              liveRegion: true,
              child: Text(
                widget.copyErrorLabel!,
                style: t.typography.bodyMedium.textStyle.copyWith(
                  color: t.semantic.errorStrong,
                ),
              ),
            ),
          ),
      ],
    );
    if (widget.embedded) return content;
    final longest = math.min(1200.0, intrinsicLineWidth);
    final titleWidth = label == null
        ? 0.0
        : (label.length * 8.0 + 26).clamp(36.0, 240.0);
    final controls =
        (widget.showWrapToggle ? 48 : 0) + (copyStatus != null ? 48 : 0);
    final natural = math.max(longest + 2, titleWidth + controls + 4) + pad * 2;
    final padding = EdgeInsets.fromLTRB(
      denseCard ? 0 : pad,
      t.spacing.s1,
      denseCard ? 0 : pad,
      t.spacing.s4,
    );
    final shellBuilder = widget.shellBuilder;
    return SizedBox(
      width: natural,
      child: shellBuilder != null
          ? shellBuilder(
              context,
              Padding(
                // StarrySurface's Container accounts for the default border
                // inside its layout. Keep those insets for paint-only shells.
                padding: padding.add(Border.all().dimensions),
                child: content,
              ),
            )
          : StarrySurface(
              elevated: false,
              color: colors.codeSurface,
              borderRadius: BorderRadius.circular(t.radius.xl),
              padding: padding,
              child: content,
            ),
    );
  }
}

final _diffLine = RegExp(r'[^\r\n]*(?:\r\n|\r|\n|$)');
final _pythonToken = RegExp(
  r'''#[^\r\n]*|"(?:\\.|[^"\\\r\n])*"|'(?:\\.|[^'\\\r\n])*'|\b(?:\d+(?:\.\d+)?|and|as|assert|async|await|break|class|continue|def|del|elif|else|except|False|finally|for|from|global|if|import|in|is|lambda|None|nonlocal|not|or|pass|raise|return|True|try|with|while|yield|print|range|len)\b''',
);
final _javascriptToken = RegExp(
  r'''//[^\r\n]*|"(?:\\.|[^"\\\r\n])*"|'(?:\\.|[^'\\\r\n])*'|\b(?:\d+(?:\.\d+)?|async|await|class|const|else|export|false|for|from|function|if|import|let|new|null|return|true|try|undefined|var|while)\b''',
);

List<InlineSpan> _highlight(
  String source,
  String? language,
  StarryTokens t,
  List<_DiffSign> signs,
) {
  final lang = language?.toLowerCase();
  // Keep editing and copying possible even for very long messages.
  if (source.length > 40000) return [TextSpan(text: source)];
  if (lang == 'diff' || lang == 'patch') {
    final spans = <InlineSpan>[];
    for (final found in _diffLine.allMatches(source)) {
      if (found.end <= found.start) continue;
      final line = found[0]!;
      final tone = switch (line[0]) {
        '+' => t.semantic.successStrong,
        '-' => t.semantic.errorStrong,
        '@' => t.semantic.brandStrong,
        _ => null,
      };
      final addition = line.startsWith('+') && !line.startsWith('+++ ');
      final deletion = line.startsWith('-') && !line.startsWith('--- ');
      if (addition || deletion) {
        var body = 1;
        while (body < line.length &&
            (line[body] == ' ' || line[body] == '\t')) {
          body++;
        }
        final first = body < line.length ? line.codeUnitAt(body) : 0;
        final bodyEnd = first == 0x0a || first == 0x0d || first == 0
            ? body
            : body +
                  (first >= 0xd800 && first <= 0xdbff && body + 1 < line.length
                      ? 2
                      : 1);
        signs.add(
          _DiffSign(
            found.start,
            found.start + body,
            found.start + bodyEnd,
            addition,
            tone!,
          ),
        );
        // Keep the literal ASCII sign in layout, semantics and selection.
        // The overlaid shape uses the same fixed-width cell in both states.
        spans.add(
          TextSpan(
            text: line[0],
            style: const TextStyle(color: Colors.transparent),
          ),
        );
        spans.add(
          TextSpan(
            text: line.substring(1),
            style: TextStyle(color: tone),
          ),
        );
      } else {
        spans.add(
          TextSpan(
            text: line,
            style: tone == null ? null : TextStyle(color: tone),
          ),
        );
      }
    }
    return spans;
  }
  final grammar = switch (lang) {
    'python' || 'py' => _pythonToken,
    'javascript' || 'js' || 'json' => _javascriptToken,
    _ => null,
  };
  if (grammar == null) return [TextSpan(text: source)];
  final spans = <InlineSpan>[];
  var start = 0;
  for (final found in grammar.allMatches(source)) {
    if (found.start > start) {
      spans.add(TextSpan(text: source.substring(start, found.start)));
    }
    final token = found[0]!;
    final initial = token.codeUnitAt(0);
    final color = switch (initial) {
      35 || 47 => t.semantic.textSecondary,
      34 || 39 => t.semantic.successStrong,
      >= 48 && <= 57 => t.semantic.warningStrong,
      _ => t.semantic.brandStrong,
    };
    spans.add(
      TextSpan(
        text: token,
        style: TextStyle(color: color),
      ),
    );
    start = found.end;
  }
  if (start < source.length) spans.add(TextSpan(text: source.substring(start)));
  return spans;
}
