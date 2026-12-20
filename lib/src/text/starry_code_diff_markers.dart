part of 'starry_code_block.dart';

class _DiffSign {
  const _DiffSign(
    this.start,
    this.body,
    this.bodyEnd,
    this.addition,
    this.color,
  );
  final int start, body, bodyEnd;
  final bool addition;
  final Color color;
}

class _DiffSignLayer extends SingleChildRenderObjectWidget {
  const _DiffSignLayer({required this.signs, required super.child});
  final List<_DiffSign> signs;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderDiffSigns(signs);

  @override
  void updateRenderObject(BuildContext context, _RenderDiffSigns renderObject) {
    renderObject.signs = signs;
  }
}

/// Paint +/- on one optical center in the fixed-width slot. The selected text
/// is still the exact ASCII source; neither wrapping nor copy sees the paint.
class _RenderDiffSigns extends RenderProxyBox {
  _RenderDiffSigns(this._signs);
  List<_DiffSign> _signs;
  set signs(List<_DiffSign> value) {
    _signs = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    final p = child as RenderParagraph?;
    if (p == null) return;

    for (final sign in _signs) {
      final cell = p
          .getBoxesForSelection(
            TextSelection(baseOffset: sign.start, extentOffset: sign.start + 1),
          )
          .firstOrNull
          ?.toRect();
      if (cell == null || cell.isEmpty) continue;
      final body = sign.bodyEnd <= sign.body
          ? null
          : p
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: sign.body,
                    extentOffset: sign.bodyEnd,
                  ),
                )
                .firstOrNull
                ?.toRect();
      // With extreme widths, the following glyph can be on a different line.
      // Its metrics then cannot move the marker out of the first-line slot.
      final signLine = p
          .getBoxesForSelection(
            TextSelection(baseOffset: sign.start, extentOffset: sign.start + 1),
            boxHeightStyle: ui.BoxHeightStyle.max,
          )
          .firstOrNull;
      final bodyLine = body == null
          ? null
          : p
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: sign.body,
                    extentOffset: sign.bodyEnd,
                  ),
                  boxHeightStyle: ui.BoxHeightStyle.max,
                )
                .firstOrNull;
      final optical = body != null && signLine?.top == bodyLine?.top
          ? body
          : cell;
      final em = p.textScaler.scale(p.text.style?.fontSize ?? 14);
      final leading =
          p.getFullHeightForCaret(TextPosition(offset: sign.start)) - em;
      final y = optical.center.dy + math.max(0.0, leading) / 6;
      final center = offset + Offset(cell.center.dx, y);
      final reach = cell.width * .35;
      final ink = Paint()
        ..color = sign.color
        ..strokeWidth = (em / 11).clamp(1.0, 1.6).toDouble()
        ..strokeCap = StrokeCap.round;
      context.canvas.drawLine(
        center.translate(-reach, 0),
        center.translate(reach, 0),
        ink,
      );
      if (sign.addition) {
        context.canvas.drawLine(
          center.translate(0, -reach),
          center.translate(0, reach),
          ink,
        );
      }
    }
  }
}
