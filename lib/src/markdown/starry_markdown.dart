import 'dart:math' as math;
import 'dart:ui' as ui show BoxHeightStyle;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:markdown/markdown.dart' as md;

import '../text/starry_code_block.dart';
import '../text/starry_emoji_text.dart';
import '../theme/starry_application_tokens.dart';
import '../theme/starry_tokens.dart';
import 'rich_blocks.dart';

export 'rich_blocks.dart' show StarryMermaidAction, StarryMermaidActionHandler;

part 'starry_markdown_document.dart';
part 'starry_inline_code_layout.dart';
part 'starry_markdown_task_line.dart';

enum StarryMarkdownProfile { chat, compact, reading }

/// Untrusted presentation data only. A URL here is not a grant to read it.
@immutable
class StarryMarkdownImage {
  const StarryMarkdownImage({
    required this.source,
    this.alt,
    this.title,
    this.width,
    this.height,
  });

  final String source;
  final String? alt;
  final String? title;
  final double? width;
  final double? height;

  factory StarryMarkdownImage._from(md.Element node) {
    final original = node.attributes['src'] ?? '';
    final dimensions = _size.firstMatch(original);
    return StarryMarkdownImage(
      source: dimensions == null
          ? original
          : original.substring(0, dimensions.start),
      alt: node.attributes['alt'],
      title: node.attributes['title'],
      width: dimensions == null ? null : _dimension(dimensions[1]),
      height: dimensions == null ? null : _dimension(dimensions[2]),
    );
  }

  static final _size = RegExp(r'#(\d+(?:\.\d+)?)x(\d+(?:\.\d+)?)$');
  static double? _dimension(String? value) {
    final parsed = value == null ? null : double.tryParse(value);
    return parsed == null || !parsed.isFinite || parsed <= 0
        ? null
        : parsed.clamp(1.0, 2048.0);
  }
}

@immutable
class StarryMarkdownLabels {
  const StarryMarkdownLabels({
    this.copy = 'Copy code',
    this.copying = 'Copying',
    this.copied = 'Copied',
    this.copyError = 'Could not copy code',
    this.wrap = 'Wrap lines',
    this.unwrap = 'Turn off line wrapping',
    this.unverifiedImage = 'Unverified image',
    this.loadImage = 'Load image',
    this.imageUnavailable = 'Image unavailable',
  });

  final String copy, copying, copied, copyError, wrap, unwrap;
  final String unverifiedImage, loadImage, imageUnavailable;
}

@immutable
class StarryMarkdownSection {
  const StarryMarkdownSection({
    required this.child,
    required this.independent,
    required this.source,
  });
  final Widget child;
  final bool independent;
  final StarryMarkdownRange? source;
}

typedef StarryMarkdownImageBuilder =
    Widget? Function(BuildContext context, StarryMarkdownImage image);
typedef StarryMarkdownLoadImage =
    Future<Widget?> Function(BuildContext context, StarryMarkdownImage image);
typedef StarryMarkdownLayout =
    Widget Function(BuildContext context, List<StarryMarkdownSection> sections);

/// Read-only Markdown. There is no HTML renderer or implicit I/O in this
/// widget. Callers own link routing and any reads authorized out of band.
class StarryMarkdown extends StatefulWidget {
  const StarryMarkdown({
    required this.document,
    this.profile = StarryMarkdownProfile.reading,
    this.selectable = true,
    this.foreground,
    this.baseTextStyle,
    this.labels = const StarryMarkdownLabels(),
    this.onLink,
    this.imageBuilder,
    this.onLoadExternalImage,
    this.canLoadExternalImage,
    this.onDiagramAction,
    this.onCopyCode,
    this.independentCodeShellBuilder,
    this.layout,
    this.showCodeActions = true,
    this.externalImageAltOnly = false,
    super.key,
  });

  final StarryMarkdownDocument document;
  final StarryMarkdownProfile profile;
  final bool selectable;
  final Color? foreground;

  /// Host font and accessibility size. Markdown owns relative hierarchy and layout.
  final TextStyle? baseTextStyle;
  final StarryMarkdownLabels labels;
  final void Function(String label, String href)? onLink;
  final StarryMarkdownImageBuilder? imageBuilder;
  final StarryMarkdownLoadImage? onLoadExternalImage;

  /// Classify display-only intent. This predicate must not perform a read.
  final bool Function(StarryMarkdownImage image)? canLoadExternalImage;
  final StarryMermaidActionHandler? onDiagramAction;
  final Future<void> Function(String source)? onCopyCode;

  /// Optional host shell for standalone code cards only. It is not used for
  /// nested code or rendered diagrams.
  final StarryCodeBlockShellBuilder? independentCodeShellBuilder;
  final StarryMarkdownLayout? layout;
  final bool showCodeActions;
  final bool externalImageAltOnly;

  @override
  State<StarryMarkdown> createState() => _StarryMarkdownState();
}

class _StarryMarkdownState extends State<StarryMarkdown> {
  final _links = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _disposeLinks();
    super.dispose();
  }

  void _disposeLinks() {
    for (final link in _links) {
      link.dispose();
    }
    _links.clear();
  }

  StarryTokens get _t => context.starryTokens;
  bool get _chat => widget.profile == StarryMarkdownProfile.chat;
  double get _gap => widget.profile == StarryMarkdownProfile.compact
      ? _t.spacing.s2
      : _t.spacing.s4;
  TextStyle get _body {
    final defaults =
        (widget.profile == StarryMarkdownProfile.compact
                ? _t.typography.bodySmall
                : _t.typography.bodyMedium)
            .textStyle;
    final style = defaults.merge(widget.baseTextStyle);
    return style.copyWith(
      color: widget.foreground ?? style.color ?? _t.semantic.textPrimary,
      height: 1.48,
      letterSpacing: widget.profile == StarryMarkdownProfile.chat
          ? .10
          : style.letterSpacing,
    );
  }

  @override
  Widget build(BuildContext context) {
    _disposeLinks();
    final document = widget.document;
    final sections = <StarryMarkdownSection>[];
    final prose = <Widget>[];
    StarryMarkdownRange? proseRange;
    String? previousTag;
    void flush() {
      if (prose.isEmpty) return;
      sections.add(
        StarryMarkdownSection(
          child: _column(List.of(prose), spacing: 0),
          independent: false,
          source: proseRange,
        ),
      );
      prose.clear();
      proseRange = null;
      previousTag = null;
    }

    for (final node in document._nodes) {
      final range = document._ranges[node];
      final rendered = _block(node, _body, 0, key: ValueKey(range?.start));
      if (node is md.Element && node.tag == 'pre') {
        flush();
        sections.add(
          StarryMarkdownSection(
            child: rendered,
            independent: true,
            source: range,
          ),
        );
      } else {
        final tag = node is md.Element ? node.tag : null;
        if (prose.isNotEmpty) {
          final tightHead = const {'h4', 'h5', 'h6'}.contains(previousTag);
          final tightNext = const {'h4', 'h5', 'h6'}.contains(tag);
          final listPair =
              const {'ol', 'ul'}.contains(previousTag) &&
              const {'ol', 'ul'}.contains(tag);
          final gap = widget.profile == StarryMarkdownProfile.chat
              ? (tightHead && tightNext || listPair
                    ? 0.0
                    : tightHead
                    ? _gap / 2
                    : _gap)
              : _gap;
          if (gap > 0) prose.add(SizedBox(height: gap));
        }
        prose.add(rendered);
        previousTag = tag;
        if (range != null) {
          proseRange = StarryMarkdownRange(
            proseRange?.start ?? range.start,
            range.end,
          );
        }
      }
    }
    flush();

    final body =
        widget.layout?.call(context, sections) ??
        _column([for (final section in sections) section.child]);
    if (widget.selectable && SelectionContainer.maybeOf(context) == null) {
      return SelectionArea(child: body);
    }
    return body;
  }

  Widget _column(List<Widget> children, {double? spacing}) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) SizedBox(height: spacing ?? _gap),
        children[i],
      ],
    ],
  );

  Widget _block(
    md.Node node,
    TextStyle style,
    int depth, {
    Key? key,
    int listNesting = 0,
  }) {
    if (node is! md.Element || depth >= 32) {
      return _text([md.Text(node.textContent)], style);
    }
    final children = node.children ?? const <md.Node>[];
    switch (node.tag) {
      case 'p'
          when children.length == 1 &&
              children.first is md.Element &&
              (children.first as md.Element).tag == 'img':
        // A true image block is laid out independently. It must not inherit
        // an inline placeholder's text-only constraints.
        return _image(children.first as md.Element);
      case 'pre':
        final code = children.firstOrNull;
        final language = code is md.Element
            ? code.attributes['language']
            : null;
        if (language?.toLowerCase() == 'mermaid') {
          return StarryMermaidBlock(
            key: key,
            source: node.textContent,
            onAction: widget.onDiagramAction,
          );
        }
        final labels = widget.labels;
        return StarryCodeBlock(
          key: key,
          code: node.textContent,
          language: language,
          shellBuilder: depth == 0 ? widget.independentCodeShellBuilder : null,
          showWrapToggle: widget.showCodeActions,
          softWrap: widget.profile != StarryMarkdownProfile.chat,
          dense: widget.profile == StarryMarkdownProfile.chat,
          omitFinalLineEndingInView:
              widget.profile == StarryMarkdownProfile.chat,
          copyLabel: widget.showCodeActions ? labels.copy : null,
          copyingLabel: labels.copying,
          copiedLabel: labels.copied,
          copyErrorLabel: labels.copyError,
          wrapLabel: labels.wrap,
          unwrapLabel: labels.unwrap,
          onCopy: widget.onCopyCode,
        );
      case 'math':
        return StarryFormulaBlock(
          key: key,
          source: node.textContent,
          foreground: style.color,
        );
      case 'literal':
        return _text([md.Text(node.textContent)], style);
      case 'blockquote':
        const ruleWidth = 3.0;
        return Stack(
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: _chat ? _t.spacing.s5 : _t.spacing.s4,
              ),
              child: _column([
                for (final child in children)
                  _block(child, style, depth + 1, listNesting: listNesting),
              ], spacing: _t.spacing.s2),
            ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: ruleWidth,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _t.semantic.borderStrong,
                    borderRadius: BorderRadius.circular(ruleWidth / 2),
                  ),
                ),
              ),
            ),
          ],
        );
      case 'ul':
      case 'ol':
        var index = int.tryParse(node.attributes['start'] ?? '') ?? 1;
        final ordered = node.tag == 'ol';
        final items = children.whereType<md.Element>().toList(growable: false);
        final digits = ordered
            ? math.max(
                index.toString().length,
                (index + items.length - 1).toString().length,
              )
            : 1;
        final baseMarkerWidth = ordered ? _t.spacing.s5 : _t.spacing.s4;
        final markerWidth = _chat
            ? math.max(
                baseMarkerWidth,
                digits > 2
                    ? (digits + 1) *
                          MediaQuery.textScalerOf(
                            context,
                          ).scale(style.fontSize ?? 14) *
                          .62
                    : baseMarkerWidth,
              )
            : _t.spacing.s5;
        return _column([
          for (final item in items)
            _listItem(
              item,
              style,
              depth + 1,
              ordered ? (index++).toString() : null,
              listNesting,
              markerWidth,
            ),
        ], spacing: _chat ? 0 : _t.spacing.s1);
      case 'hr':
        return Divider(
          height: 1,
          color: _t.semantic.border.withValues(alpha: .30),
        );
      case 'table':
        return _table(node, style);
      case 'img':
        return _image(node);
      case 'h1':
      case 'h2':
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        final level = int.parse(node.tag[1]);
        final size = style.fontSize ?? 14;
        final factor = switch (level) {
          1 => 1.42,
          2 => 1.28,
          3 => 1.14,
          _ => 1.0,
        };
        return _text(
          children,
          style.copyWith(
            fontSize:
                size *
                (widget.profile == StarryMarkdownProfile.chat ? 1 : factor),
            fontWeight:
                widget.profile == StarryMarkdownProfile.chat && level <= 3
                ? FontWeight.w500
                : FontWeight.w600,
            height: 1.3,
          ),
        );
      default:
        return _text(children, style);
    }
  }

  Widget _listItem(
    md.Element item,
    TextStyle style,
    int depth,
    String? index,
    int listNesting,
    double markerWidth,
  ) {
    final children = List<md.Node>.of(item.children ?? const []);
    final first = children.firstOrNull;
    // A loose GFM list puts the task input inside its first paragraph,
    // while a tight list exposes it directly as the first item child.
    final paragraph = first is md.Element && first.tag == 'p' ? first : null;
    final candidate = paragraph == null
        ? first
        : paragraph.children?.firstOrNull;
    final taskInput = candidate is md.Element && candidate.tag == 'input'
        ? candidate
        : null;
    final task = taskInput != null;
    final firstLineHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? 14) *
        (style.height ?? 1);
    Widget onFirstLine(Widget mark, double height) => Padding(
      padding: EdgeInsets.only(
        top: math.max(0.0, (firstLineHeight - height) / 2),
      ),
      child: mark,
    );
    Widget marker;
    if (taskInput != null) {
      final value = taskInput.attributes.containsKey('checked');
      if (paragraph == null) {
        children.removeAt(0);
      } else {
        children[0] = md.Element('p', paragraph.children!.skip(1).toList())
          ..attributes.addAll(paragraph.attributes);
      }
      marker = Semantics(
        checked: value,
        child: SizedBox.square(
          dimension: 13,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3.5),
              border: Border.all(color: _t.semantic.borderStrong),
            ),
            child: value
                ? Icon(Icons.check, size: 11, color: _t.semantic.textPrimary)
                : null,
          ),
        ),
      );
    } else if (_chat && index == null) {
      const diameter = 4.8;
      final ink = style.color ?? _t.semantic.textPrimary;
      final filled = listNesting.isEven;
      marker = onFirstLine(
        SizedBox.square(
          dimension: diameter,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled ? ink : null,
              border: filled ? null : Border.all(color: ink, width: .9),
            ),
          ),
        ),
        diameter,
      );
    } else {
      marker = Text(
        index == null ? (listNesting.isEven ? '•' : '◦') : '$index.',
        textAlign: _chat ? TextAlign.center : TextAlign.end,
        style: style,
      );
      if (_chat) {
        marker = Padding(
          padding: EdgeInsetsDirectional.only(start: _t.spacing.s1),
          child: marker,
        );
      }
    }
    final blocks = <Widget>[];
    final inline = <md.Node>[];
    void flush() {
      if (inline.isNotEmpty) blocks.add(_text(List.of(inline), style));
      inline.clear();
    }

    for (final child in children) {
      if (child is md.Element &&
          (child.tag == 'p' ||
              StarryMarkdownDocument._block.contains(child.tag))) {
        flush();
        blocks.add(
          _block(child, style, depth + 1, listNesting: listNesting + 1),
        );
      } else {
        inline.add(child);
      }
    }
    flush();
    final body = _column(blocks, spacing: _chat ? 0 : _t.spacing.s2);
    if (task) {
      return _MarkdownTaskLine(
        leading: _chat ? _t.spacing.s6 : _t.spacing.s4,
        markerWidth: markerWidth,
        gap: _t.spacing.s2,
        marker: marker,
        body: body,
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: markerWidth,
          child: Align(
            alignment: _chat
                ? Alignment.topCenter
                : AlignmentDirectional.centerEnd,
            child: marker,
          ),
        ),
        SizedBox(width: _t.spacing.s2),
        Flexible(child: body),
      ],
    );
  }

  Widget _table(md.Element table, TextStyle style) {
    final rows = <md.Element>[];
    for (final node in table.children ?? const <md.Node>[]) {
      if (node is! md.Element) continue;
      rows.addAll((node.children ?? const <md.Node>[]).whereType<md.Element>());
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    final n = rows.first.children?.length ?? 0;
    if (n == 0) return const SizedBox.shrink();
    // Natural columns: figure alignment comes from the source, size comes
    // from text, not three hard-coded equal slots.
    final columnWeights = List<double>.generate(n, (i) {
      var widest = 62.0;
      for (final row in rows.take(80)) {
        final cell = row.children?.elementAtOrNull(i);
        if (cell == null) continue;
        final raw = cell.textContent;
        final value = raw.length <= 96 ? raw : raw.substring(0, 96);
        final painter = TextPainter(
          text: TextSpan(text: value, style: style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout(maxWidth: 220);
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
      return widest + _t.spacing.s4;
    });
    return LayoutBuilder(
      builder: (context, constraints) {
        final minimum = n * 84.0;
        final width =
            constraints.hasBoundedWidth && constraints.maxWidth > minimum
            ? constraints.maxWidth
            : minimum;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Table(
              columnWidths: {
                for (var i = 0; i < n; i++)
                  i: FlexColumnWidth(columnWeights[i]),
              },
              border: TableBorder(
                horizontalInside: BorderSide(
                  color: _t.semantic.border,
                  width: 1,
                ),
                bottom: BorderSide(color: _t.semantic.border, width: 1),
              ),
              children: [
                for (final row in rows)
                  TableRow(
                    children: [
                      for (var i = 0; i < n; i++)
                        _cell(row.children?.elementAtOrNull(i), style),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _cell(md.Node? node, TextStyle style) {
    final cell = node is md.Element ? node : null;
    final align = switch (cell?.attributes['align']) {
      'right' => TextAlign.right,
      'center' => TextAlign.center,
      'left' => TextAlign.left,
      _ => TextAlign.start,
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(
        align == TextAlign.left ? 0 : _t.spacing.s2,
        _t.spacing.s2,
        align == TextAlign.right ? _t.spacing.s5 : _t.spacing.s2,
        _t.spacing.s2,
      ),
      child: _text(
        cell?.children ?? const [],
        cell?.tag == 'th' ? style.copyWith(fontWeight: FontWeight.w600) : style,
        align: align,
      ),
    );
  }

  Widget _image(md.Element node) {
    final image = StarryMarkdownImage._from(node);
    final resolved = widget.imageBuilder?.call(context, image);
    if (resolved != null) {
      return SizedBox(
        width: image.width,
        height: image.height,
        child: resolved,
      );
    }
    if (widget.externalImageAltOnly) {
      return Text(image.alt ?? image.title ?? '');
    }
    // Only the explicit user gesture reaches the app's callback.
    return StarryUnverifiedImage(
      key: ObjectKey(node),
      image: image,
      labels: widget.labels,
      load: widget.canLoadExternalImage?.call(image) == false
          ? null
          : widget.onLoadExternalImage,
    );
  }

  Widget _text(
    List<md.Node> nodes,
    TextStyle base, {
    TextAlign align = TextAlign.start,
  }) {
    var offset = 0;
    final code = <TextSelection>[];
    final links = <TextSelection>[];
    List<InlineSpan> collect(
      List<md.Node> nodes,
      TextStyle style, {
      GestureRecognizer? recognizer,
      int depth = 0,
    }) {
      final result = <InlineSpan>[];
      for (final node in nodes) {
        if (node is! md.Element || depth >= 32) {
          final text = node.textContent;
          offset += text.length;
          result.add(
            buildStarryEmojiAwareSpan(
              text,
              baseStyle: style,
              textFontFamily:
                  style.fontFamily ?? StarryTypography.fontFamilyBody,
              emojiFontFamily: StarryTypography.fontFamilyEmoji,
              recognizer: recognizer,
            ),
          );
          continue;
        }
        if (node.tag == 'img') {
          offset++;
          result.add(
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: recognizer is TapGestureRecognizer
                  ? GestureDetector(
                      onTap: recognizer.onTap,
                      child: _image(node),
                    )
                  : _image(node),
            ),
          );
          continue;
        }
        if (node.tag == 'br') {
          offset++;
          result.add(const TextSpan(text: '\n'));
          continue;
        }
        if (node.tag == 'code') {
          final text = node.textContent;
          if (text.isNotEmpty) {
            code.add(
              TextSelection(
                baseOffset: offset,
                extentOffset: offset + text.length,
              ),
            );
            offset += text.length;
            result.add(
              TextSpan(
                text: text,
                recognizer: recognizer,
                style: style.copyWith(
                  fontFamily: starryFixedWidthFamily,
                  fontFamilyFallback: starryFixedWidthFallbacks,
                  fontSize: math.max(10.0, (style.fontSize ?? 14) - 0.55),
                ),
              ),
            );
          }
          continue;
        }
        final nextStyle = switch (node.tag) {
          'strong' => style.copyWith(fontWeight: FontWeight.w700),
          'em' => style.copyWith(fontStyle: FontStyle.italic),
          'del' => style.copyWith(decoration: TextDecoration.lineThrough),
          'a' => style.copyWith(color: _t.semantic.brandStrong),
          _ => style,
        };
        var link = recognizer;
        if (node.tag == 'a' && widget.onLink != null) {
          final href = node.attributes['href'];
          if (href != null && href.isNotEmpty) {
            link = TapGestureRecognizer()
              ..onTap = () => widget.onLink?.call(node.textContent, href);
            _links.add(link as TapGestureRecognizer);
          }
        }
        final start = offset;
        result.addAll(
          collect(
            node.children ?? const [],
            nextStyle,
            recognizer: link,
            depth: depth + 1,
          ),
        );
        if (node.tag == 'a' && start < offset) {
          links.add(TextSelection(baseOffset: start, extentOffset: offset));
        }
      }
      return result;
    }

    return Builder(
      builder: (context) {
        final span = TextSpan(style: base, children: collect(nodes, base));
        // Rebuilds below the markdown state get fresh ranges.
        final ranges = code.toList(growable: false);
        final anchors = links.toList(growable: false);
        code.clear();
        links.clear();
        offset = 0;
        final textScaler = MediaQuery.textScalerOf(context);
        final direction = Directionality.of(context);
        final registrar = widget.selectable
            ? SelectionContainer.maybeOf(context)
            : null;

        Widget paragraph(_InlineCodeLayout layout) {
          final map = layout.copyMap;
          final rich = RichText(
            text: layout.span,
            textScaler: textScaler,
            textAlign: align,
            selectionRegistrar: map == null || registrar == null
                ? registrar
                : _InlineCodeSelectionRegistrar(registrar, map),
            selectionColor:
                DefaultSelectionStyle.of(context).selectionColor ??
                DefaultSelectionStyle.defaultColor,
          );
          if (ranges.isEmpty && anchors.isEmpty) return rich;
          return _MarkdownInlineDecorations(
            code: layout.ranges,
            hasCodeInsets: map != null,
            links: map == null
                ? anchors
                : [for (final a in anchors) map.displayRange(a)],
            codeColor: (base.color ?? _t.semantic.textPrimary).withValues(
              alpha: .13,
            ),
            linkColor: _t.semantic.brandStrong,
            child: rich,
          );
        }

        if (!_chat || ranges.isEmpty) {
          return paragraph(_InlineCodeLayout(span, ranges));
        }
        return LayoutBuilder(
          builder: (context, constraints) => paragraph(
            _InlineCodeLayout.resolve(
              span,
              ranges,
              width: constraints.maxWidth,
              insetSpacing: _t.spacing.s1,
              scaler: textScaler,
              direction: direction,
              align: align,
            ),
          ),
        );
      },
    );
  }
}

/// Groups the render paragraph's native boxes by physical line, not by font
/// run. The max-height metric is shared by every run on the same line; the
/// tight metric keeps our visible edge close to the glyphs.
Iterable<List<Rect>> _boxesByVisualLine(
  RenderParagraph paragraph,
  TextSelection range,
) {
  final metrics = paragraph.getBoxesForSelection(
    range,
    boxHeightStyle: ui.BoxHeightStyle.max,
  );
  final glyphs = paragraph.getBoxesForSelection(range);
  final lines = <(double, double), List<Rect>>{};
  for (var i = 0; i < metrics.length; i++) {
    final box = metrics[i];
    if (box.left >= box.right) continue;
    final rect = glyphs.length == metrics.length
        ? glyphs[i].toRect()
        : box.toRect();
    (lines[(box.top, box.bottom)] ??= []).add(rect);
  }
  return lines.values;
}

class _MarkdownInlineDecorations extends SingleChildRenderObjectWidget {
  const _MarkdownInlineDecorations({
    required this.code,
    required this.hasCodeInsets,
    required this.links,
    required this.codeColor,
    required this.linkColor,
    required super.child,
  });
  final List<TextSelection> code, links;
  final bool hasCodeInsets;
  final Color codeColor, linkColor;

  @override
  _RenderMarkdownInlineDecorations createRenderObject(BuildContext context) =>
      _RenderMarkdownInlineDecorations(
        code,
        links,
        codeColor,
        linkColor,
        hasCodeInsets,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMarkdownInlineDecorations renderObject,
  ) => renderObject.update(code, links, codeColor, linkColor, hasCodeInsets);
}

class _RenderMarkdownInlineDecorations extends RenderProxyBox {
  _RenderMarkdownInlineDecorations(
    this._code,
    this._links,
    this._fill,
    this._ink,
    this._hasCodeInsets,
  );

  List<TextSelection> _code, _links;
  Color _fill, _ink;
  bool _hasCodeInsets;

  void update(
    List<TextSelection> code,
    List<TextSelection> links,
    Color fill,
    Color ink,
    bool hasCodeInsets,
  ) {
    _code = code;
    _links = links;
    _fill = fill;
    _ink = ink;
    _hasCodeInsets = hasCodeInsets;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paragraph = child as RenderParagraph?;
    if (paragraph != null) {
      final fill = Paint()..color = _fill;
      for (final range in _code) {
        for (final line in _boxesByVisualLine(paragraph, range)) {
          // Once per code run per visual line, even when the text engine
          // reports separate boxes for insets or fallback fonts.
          final bounds = line.reduce((a, b) => a.expandToInclude(b));
          // Never paint in the reserved gap between the chip and adjacent
          // prose or punctuation. Vertical bleed is independent of x.
          final separation = _hasCodeInsets
              ? math.min(1.5, bounds.width / 8)
              : 0.0;
          final rect = Rect.fromLTRB(
            bounds.left + separation,
            bounds.top - 1.4,
            bounds.right - separation,
            bounds.bottom + 1.4,
          );
          context.canvas.drawRRect(
            RRect.fromRectAndRadius(
              rect.shift(offset),
              const Radius.circular(6),
            ),
            fill,
          );
        }
      }
    }
    super.paint(context, offset);
    if (paragraph == null) return;
    final ink = Paint()
      ..color = _ink
      ..strokeWidth = 1;
    for (final range in _links) {
      for (final line in _boxesByVisualLine(paragraph, range)) {
        line.sort((a, b) => a.left.compareTo(b.left));
        final y = line.map((r) => r.bottom).reduce(math.max) + 1.5;
        var left = line.first.left, right = line.first.right;
        void underline() => context.canvas.drawLine(
          offset + Offset(left, y),
          offset + Offset(right, y),
          ink,
        );
        // Visually separated bidi fragments cannot underline intervening
        // prose. Join only adjacent boxes belonging to this link.
        for (final box in line.skip(1)) {
          if (box.left > right + .1) {
            underline();
            left = box.left;
            right = box.right;
          } else {
            right = math.max(right, box.right);
          }
        }
        underline();
      }
    }
  }
}

/// The inert image placeholder is also suitable for explicitly typed legacy
/// HTML: both content surfaces require the same gesture before a read.
class StarryUnverifiedImage extends StatefulWidget {
  const StarryUnverifiedImage({
    required this.image,
    this.labels = const StarryMarkdownLabels(),
    this.load,
    super.key,
  });
  final StarryMarkdownImage image;
  final StarryMarkdownLabels labels;
  final StarryMarkdownLoadImage? load;
  @override
  State<StarryUnverifiedImage> createState() => _StarryUnverifiedImageState();
}

class _StarryUnverifiedImageState extends State<StarryUnverifiedImage> {
  // Use the established tile width as the square's nominal side.
  static const double _preferredImageTileSide = 115;
  Widget? _result;
  bool _pending = false, _error = false;
  int _generation = 0;

  @override
  void didUpdateWidget(StarryUnverifiedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.load != widget.load ||
        oldWidget.image.source != widget.image.source) {
      _generation++;
      _pending = false;
      _error = false;
      _result = null;
    }
  }

  Future<void> _load() async {
    final load = widget.load;
    if (load == null || _pending) return;
    final generation = _generation;
    setState(() {
      _pending = true;
      _error = false;
    });
    Widget? result;
    try {
      result = await load(context, widget.image);
    } catch (_) {
      /* The safe load failure state is shown below. */
    }
    if (!mounted || generation != _generation) return;
    setState(() {
      _result = result;
      _error = result == null;
      _pending = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    if (result != null) {
      return SizedBox(
        width: widget.image.width,
        height: widget.image.height,
        child: result,
      );
    }
    final t = context.starryTokens;
    final title = _error
        ? widget.labels.imageUnavailable
        : widget.labels.unverifiedImage;
    final titleStyle = t.typography.labelMedium.textStyle.copyWith(
      color: t.semantic.textSecondary,
    );
    final actionStyle = t.typography.labelSmall.textStyle;
    final alt = widget.image.alt;
    // The pre-load state is a square tile, not the future image's frame.
    // An incoming Markdown width/height is applied only to the loaded image.
    return Semantics(
      label: alt,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scaler = MediaQuery.textScalerOf(context);
          final squareSide = constraints.constrainWidth(
            _preferredImageTileSide + math.max(0.0, scaler.scale(16) - 16) * 2,
          );
          final hasAction = widget.load != null;
          const visibleActionHeight = 25.0;
          final hitHeight = math.min(squareSide, kMinInteractiveDimension);
          // Balance the invisible half of the hit area below the visible
          // capsule so the icon, status and button are centered as ink.
          final opticalBalance = hasAction
              ? math.max(0.0, (hitHeight - visibleActionHeight) / 2)
              : 0.0;
          return SizedBox.square(
            dimension: squareSide,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: t.semantic.backgroundSecondary,
                borderRadius: BorderRadius.circular(t.radius.md),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  t.spacing.s2,
                  opticalBalance,
                  t.spacing.s2,
                  0,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Flexible(
                        child: Center(
                          heightFactor: 1,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.image_outlined,
                                  size: 24,
                                  color: t.semantic.textSecondary,
                                ),
                                SizedBox(height: t.spacing.s1),
                                Text(title, maxLines: 1, style: titleStyle),
                                if (!hasAction && alt != null && alt.isNotEmpty)
                                  SizedBox(
                                    width: math.max(
                                      0,
                                      squareSide - t.spacing.s4,
                                    ),
                                    child: Text(
                                      alt,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (hasAction)
                        ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: hitHeight),
                          child: Center(
                            child: TextButton(
                              onPressed: _pending ? null : _load,
                              style: TextButton.styleFrom(
                                backgroundColor: t.semantic.surfaceVariant,
                                foregroundColor: t.semantic.textPrimary,
                                textStyle: actionStyle,
                                shape: const StadiumBorder(),
                                padding: EdgeInsets.symmetric(
                                  horizontal: t.spacing.s2,
                                ),
                                minimumSize: const Size(0, visibleActionHeight),
                                tapTargetSize: MaterialTapTargetSize.padded,
                                visualDensity: VisualDensity.standard,
                              ),
                              child: _pending
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        widget.labels.loadImage,
                                        maxLines: 1,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
