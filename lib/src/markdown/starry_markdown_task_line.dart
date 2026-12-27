part of 'starry_markdown.dart';

/// Keep the checkbox centered in the marker lane and on the optical middle of
/// the label's first text line. Wrapped text keeps the same hanging indent.
class _MarkdownTaskLine extends Stack {
  _MarkdownTaskLine({
    required double leading,
    required double markerWidth,
    required double gap,
    required Widget marker,
    required Widget body,
  }) : super(
         clipBehavior: Clip.none,
         children: [
           Padding(
             padding: EdgeInsetsDirectional.only(
               start: leading + markerWidth + gap,
             ),
             child: ConstrainedBox(
               constraints: const BoxConstraints(minHeight: 13),
               child: body,
             ),
           ),
           PositionedDirectional(
             start: leading,
             top: 0,
             width: markerWidth,
             child: Align(alignment: Alignment.topCenter, child: marker),
           ),
         ],
       );

  @override
  RenderStack createRenderObject(BuildContext context) =>
      _RenderMarkdownTaskLine(textDirection ?? Directionality.of(context));
}

class _RenderMarkdownTaskLine extends RenderStack {
  _RenderMarkdownTaskLine(TextDirection direction)
    : super(textDirection: direction, clipBehavior: Clip.none);

  @override
  void performLayout() {
    super.performLayout();
    final body = firstChild!;
    final marker = childAfter(body)!;
    final firstText = _firstParagraph(body);
    var ordinate = marker.size.height / 2;
    if (firstText != null) {
      final text = firstText.text.toPlainText(includeSemanticsLabels: false);
      final boxes = _boxesByVisualLine(
        firstText,
        TextSelection(baseOffset: 0, extentOffset: math.min(128, text.length)),
      ).firstOrNull;
      if (boxes != null) {
        final glyphs = boxes.reduce((a, b) => a.expandToInclude(b));
        // Use the tight first-line bounds of the laid-out glyphs, not the
        // potentially much taller wrapping label or an estimated font height.
        final em = firstText.textScaler.scale(
          firstText.text.style?.fontSize ?? 14,
        );
        final lineHeight = firstText.getFullHeightForCaret(
          const TextPosition(offset: 0),
        );
        // Font bounds include leading even in the engine's tight box. Give a
        // small share of that measured leading back to the perceived ink
        // center. This is proportional to typography, not a per-state shift.
        final opticalLine =
            glyphs.center.dy + math.max(0.0, lineHeight - em) / 6;
        ordinate = MatrixUtils.transformPoint(
          firstText.getTransformTo(this),
          Offset(0, opticalLine),
        ).dy;
      }
    }
    final data = marker.parentData! as StackParentData;
    data.offset = Offset(
      data.offset.dx,
      math.max(0, ordinate - marker.size.height / 2),
    );
  }

  static RenderParagraph? _firstParagraph(RenderObject node, [int depth = 0]) {
    if (depth >= 20) return null;
    if (node is RenderParagraph && node.hasSize && node.textSize.height > 0) {
      return node;
    }
    RenderParagraph? result;
    node.visitChildren((child) => result ??= _firstParagraph(child, depth + 1));
    return result;
  }
}
