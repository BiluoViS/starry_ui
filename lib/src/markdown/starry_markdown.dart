import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:markdown/markdown.dart' as md;

import '../feedback/starry_loading_indicator.dart';
import '../text/starry_code_block.dart';
import '../text/starry_emoji_text.dart';
import '../theme/starry_application_tokens.dart';
import '../theme/starry_tokens.dart';
import 'rich_blocks.dart';

export 'rich_blocks.dart' show StarryMermaidAction, StarryMermaidActionHandler;

part 'starry_markdown_document.dart';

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

  factory StarryMarkdownLabels.of(BuildContext context) =>
      switch (Localizations.localeOf(context).languageCode) {
        'zh' => const StarryMarkdownLabels(
          copy: '复制代码',
          copying: '正在复制',
          copied: '已复制',
          copyError: '复制失败',
          wrap: '开启自动换行',
          unwrap: '关闭自动换行',
          unverifiedImage: '未经验证的图像',
          loadImage: '加载图像',
          imageUnavailable: '图像无法加载',
        ),
        'ja' => const StarryMarkdownLabels(
          copy: 'コードをコピー',
          copying: 'コピー中',
          copied: 'コピーしました',
          copyError: 'コピーできませんでした',
          wrap: '折り返す',
          unwrap: '折り返しを解除',
          unverifiedImage: '未確認の画像',
          loadImage: '画像を読み込む',
          imageUnavailable: '画像を読み込めません',
        ),
        _ => const StarryMarkdownLabels(),
      };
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
    this.labels,
    this.onLink,
    this.imageBuilder,
    this.onLoadExternalImage,
    this.canLoadExternalImage,
    this.onDiagramAction,
    this.onCopyCode,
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
  final StarryMarkdownLabels? labels;
  final void Function(String label, String href)? onLink;
  final StarryMarkdownImageBuilder? imageBuilder;
  final StarryMarkdownLoadImage? onLoadExternalImage;

  /// Classify display-only intent. This predicate must not perform a read.
  final bool Function(StarryMarkdownImage image)? canLoadExternalImage;
  final StarryMermaidActionHandler? onDiagramAction;
  final Future<void> Function(String source)? onCopyCode;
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
    );
  }

  @override
  Widget build(BuildContext context) {
    _disposeLinks();
    final document = widget.document;
    final sections = <StarryMarkdownSection>[];
    final prose = <Widget>[];
    StarryMarkdownRange? proseRange;
    void flush() {
      if (prose.isEmpty) return;
      sections.add(
        StarryMarkdownSection(
          child: _column(List.of(prose)),
          independent: false,
          source: proseRange,
        ),
      );
      prose.clear();
      proseRange = null;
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
        prose.add(rendered);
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

  Widget _block(md.Node node, TextStyle style, int depth, {Key? key}) {
    if (node is! md.Element || depth >= 32) {
      return _text([md.Text(node.textContent)], style);
    }
    final children = node.children ?? const <md.Node>[];
    switch (node.tag) {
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
        final labels = widget.labels ?? StarryMarkdownLabels.of(context);
        return StarryCodeBlock(
          key: key,
          code: node.textContent,
          language: language,
          showWrapToggle: widget.showCodeActions,
          copyLabel: widget.showCodeActions ? labels.copy : null,
          copyingLabel: labels.copying,
          copiedLabel: labels.copied,
          copyErrorLabel: labels.copyError,
          wrapLabel: labels.wrap,
          unwrapLabel: labels.unwrap,
          onCopy: widget.onCopyCode,
        );
      case 'math':
        return StarryFormulaBlock(key: key, source: node.textContent);
      case 'literal':
        return _text([md.Text(node.textContent)], style);
      case 'blockquote':
        return DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: _t.semantic.borderStrong, width: 2),
            ),
          ),
          child: Padding(
            padding: EdgeInsetsDirectional.only(start: _t.spacing.s3),
            child: _column([
              for (final child in children) _block(child, style, depth + 1),
            ]),
          ),
        );
      case 'ul':
      case 'ol':
        var index = int.tryParse(node.attributes['start'] ?? '') ?? 1;
        final ordered = node.tag == 'ol';
        return _column([
          for (final item in children.whereType<md.Element>())
            _listItem(
              item,
              style,
              depth + 1,
              ordered ? (index++).toString() : null,
            ),
        ], spacing: _t.spacing.s1);
      case 'hr':
        return Divider(height: 1, color: _t.semantic.border);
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
            fontSize: size * factor,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        );
      default:
        return _text(children, style);
    }
  }

  Widget _listItem(md.Element item, TextStyle style, int depth, String? index) {
    final children = List<md.Node>.of(item.children ?? const []);
    final first = children.firstOrNull;
    final task = first is md.Element && first.tag == 'input';
    Widget marker;
    if (task) {
      final value = first.attributes.containsKey('checked');
      children.removeAt(0);
      marker = Semantics(
        checked: value,
        child: Icon(
          value ? Icons.check_box_outlined : Icons.check_box_outline_blank,
          size: 17,
          color: _t.semantic.textSecondary,
        ),
      );
    } else {
      marker = Text(
        index == null ? (depth.isOdd ? '•' : '◦') : '$index.',
        textAlign: TextAlign.end,
        style: style,
      );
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
        blocks.add(_block(child, style, depth + 1));
      } else {
        inline.add(child);
      }
    }
    flush();
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: _t.spacing.s6,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: marker,
          ),
        ),
        SizedBox(width: _t.spacing.s2),
        Flexible(child: _column(blocks, spacing: _t.spacing.s2)),
      ],
    );
  }

  Widget _table(md.Element table, TextStyle style) {
    final rows = <md.Element>[];
    for (final group
        in table.children?.whereType<md.Element>() ?? const <md.Element>[]) {
      rows.addAll(group.children?.whereType<md.Element>() ?? const []);
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    final n = rows.first.children?.length ?? 0;
    if (n == 0) return const SizedBox.shrink();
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
      padding: EdgeInsets.symmetric(
        horizontal: _t.spacing.s2,
        vertical: _t.spacing.s2,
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
      key: ValueKey(image.source),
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
          if (recognizer == null) {
            result.add(
              buildStarryEmojiAwareSpan(
                text,
                baseStyle: style,
                textFontFamily:
                    style.fontFamily ?? StarryTypography.fontFamilyBody,
                emojiFontFamily: StarryTypography.fontFamilyEmoji,
              ),
            );
          } else {
            result.add(
              TextSpan(text: text, style: style, recognizer: recognizer),
            );
          }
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
                  fontFamily: 'monospace',
                  fontSize: (style.fontSize ?? 14) * .94,
                  color: context.starryApplicationTokens.code.codeText,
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
          'a' => style.copyWith(
            color: _t.semantic.brandStrong,
            decoration: TextDecoration.underline,
          ),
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
        result.addAll(
          collect(
            node.children ?? const [],
            nextStyle,
            recognizer: link,
            depth: depth + 1,
          ),
        );
      }
      return result;
    }

    return Builder(
      builder: (context) {
        final paragraph = RichText(
          text: TextSpan(style: base, children: collect(nodes, base)),
          textScaler: MediaQuery.textScalerOf(context),
          textAlign: align,
          selectionRegistrar: widget.selectable
              ? SelectionContainer.maybeOf(context)
              : null,
          selectionColor:
              DefaultSelectionStyle.of(context).selectionColor ??
              DefaultSelectionStyle.defaultColor,
        );
        // Rebuilds below the markdown state (e.g. selection theme) get fresh ranges.
        final ranges = code.toList(growable: false);
        code.clear();
        offset = 0;
        return ranges.isEmpty
            ? paragraph
            : _InlineCodeSurface(
                ranges: ranges,
                color: context.starryApplicationTokens.code.inlineCode,
                child: paragraph,
              );
      },
    );
  }
}

/// Paint over the actual laid-out glyph boxes, rather than putting rectangles
/// into the text stream. No extra characters or hard line breaks are inserted.
class _InlineCodeSurface extends SingleChildRenderObjectWidget {
  const _InlineCodeSurface({
    required this.ranges,
    required this.color,
    required super.child,
  });
  final List<TextSelection> ranges;
  final Color color;
  @override
  _RenderInlineCode createRenderObject(BuildContext context) =>
      _RenderInlineCode(ranges, color);
  @override
  void updateRenderObject(
    BuildContext context,
    _RenderInlineCode renderObject,
  ) {
    renderObject.update(ranges, color);
  }
}

class _RenderInlineCode extends RenderProxyBox {
  _RenderInlineCode(this._ranges, this._color);
  List<TextSelection> _ranges;
  Color _color;
  void update(List<TextSelection> ranges, Color color) {
    _ranges = ranges;
    _color = color;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paragraph = child as RenderParagraph?;
    if (paragraph != null) {
      final paint = Paint()..color = _color;
      for (final range in _ranges) {
        for (final box in paragraph.getBoxesForSelection(range)) {
          final rect = box.toRect().inflate(1.3).shift(offset);
          context.canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(3)),
            paint,
          );
        }
      }
    }
    super.paint(context, offset);
  }
}

/// The inert image placeholder is also suitable for explicitly typed legacy
/// HTML: both content surfaces require the same gesture before a read.
class StarryUnverifiedImage extends StatefulWidget {
  const StarryUnverifiedImage({
    required this.image,
    this.labels,
    this.load,
    super.key,
  });
  final StarryMarkdownImage image;
  final StarryMarkdownLabels? labels;
  final StarryMarkdownLoadImage? load;
  @override
  State<StarryUnverifiedImage> createState() => _StarryUnverifiedImageState();
}

class _StarryUnverifiedImageState extends State<StarryUnverifiedImage> {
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.semantic.backgroundSecondary,
        border: Border.all(color: t.semantic.border),
        borderRadius: BorderRadius.circular(t.radius.md),
      ),
      child: Padding(
        padding: EdgeInsets.all(t.spacing.s3),
        child: Wrap(
          spacing: t.spacing.s2,
          runSpacing: t.spacing.s1,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(
              Icons.image_outlined,
              size: t.controlMetrics.iconSm,
              color: t.semantic.textSecondary,
            ),
            Text(
              _error
                  ? (widget.labels ?? StarryMarkdownLabels.of(context))
                        .imageUnavailable
                  : (widget.labels ?? StarryMarkdownLabels.of(context))
                        .unverifiedImage,
            ),
            if (widget.image.alt?.isNotEmpty ?? false) Text(widget.image.alt!),
            if (widget.load != null)
              TextButton(
                onPressed: _pending ? null : _load,
                child: _pending
                    ? StarryLoadingIndicator(
                        inline: true,
                        size: t.controlMetrics.iconXs,
                        strokeWidth: t.controlMetrics.borderThick,
                      )
                    : Text(
                        (widget.labels ?? StarryMarkdownLabels.of(context))
                            .loadImage,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}
