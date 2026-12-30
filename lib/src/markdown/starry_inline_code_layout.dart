part of 'starry_markdown.dart';

/// Lays out the visible insets and preferred boundaries of a code chip. The
/// display runs share the ordinary paragraph and native selection machinery;
/// only their known synthetic positions are projected out of selected text.
class _InlineCodeLayout {
  const _InlineCodeLayout(this.span, this.ranges, [this.copyMap]);

  final TextSpan span;
  final List<TextSelection> ranges;
  final _InlineCodeCopyMap? copyMap;

  static const _inset = '\u202f';

  static _InlineCodeLayout resolve(
    TextSpan span,
    List<TextSelection> code, {
    required double width,
    required double insetSpacing,
    required TextScaler scaler,
    required TextDirection direction,
    required TextAlign align,
  }) {
    final original = _InlineCodeLayout(span, code);
    if (!width.isFinite || width <= 0 || direction == TextDirection.rtl) {
      return original;
    }
    final spans = span.children ?? const <InlineSpan>[];
    // The projected selectable belongs to one text fragment. Inline replaced
    // widgets keep Flutter's own cross-fragment behavior.
    if (spans.any((child) => child is PlaceholderSpan)) return original;
    final raw = span.toPlainText(includeSemanticsLabels: false);
    if (raw.length > 16000 || code.length > 32) return original;

    final plans = List.generate(code.length, (_) => <int>{});
    _InlineCodeLayout compose() {
      final content = <InlineSpan>[];
      final painted = <TextSelection>[];
      final added = <int>[];
      var sourceOffset = 0, visualOffset = 0, codeIndex = 0;
      for (final child in spans) {
        final length = child.toPlainText(includeSemanticsLabels: false).length;
        if (codeIndex >= code.length ||
            sourceOffset != code[codeIndex].start ||
            length != code[codeIndex].end - code[codeIndex].start ||
            child is! TextSpan ||
            child.text == null) {
          content.add(child);
          sourceOffset += length;
          visualOffset += length;
          continue;
        }
        final inline = child;
        final text = inline.text!;
        final segments = <InlineSpan>[];
        var displayLength = 0;
        // A gap uses a compact shaping run, not a full code glyph's advance.
        // The same run is used at both edges and at each displayed line break.
        final insetStyle = inline.style?.copyWith(
          fontSize: (inline.style?.fontSize ?? 14) * .65,
          // A narrow no-break space can be less than the paint separation
          // in fallback fonts. Reserve the same extra advance on both sides.
          letterSpacing: insetSpacing / 2,
        );
        void insert(String displayOnly, {TextStyle? style}) {
          for (var i = 0; i < displayOnly.length; i++) {
            added.add(visualOffset + displayLength + i);
          }
          segments.add(
            TextSpan(text: displayOnly, semanticsLabel: '', style: style),
          );
          displayLength += displayOnly.length;
        }

        void glyphs(String value) {
          segments.add(TextSpan(text: value, recognizer: inline.recognizer));
          displayLength += value.length;
        }

        insert(_inset, style: insetStyle);
        var cursor = 0;
        for (final preferred in plans[codeIndex].toList()..sort()) {
          final index = preferred - sourceOffset;
          glyphs(text.substring(cursor, index));
          insert(_inset, style: insetStyle);
          insert('\n');
          insert(_inset, style: insetStyle);
          cursor = index;
        }
        glyphs(text.substring(cursor));
        insert(_inset, style: insetStyle);
        content.add(TextSpan(style: inline.style, children: segments));
        painted.add(
          TextSelection(
            baseOffset: visualOffset,
            extentOffset: visualOffset + displayLength,
          ),
        );
        sourceOffset += text.length;
        visualOffset += displayLength;
        codeIndex++;
      }
      if (painted.length != code.length) return original;
      return _InlineCodeLayout(
        TextSpan(style: span.style, children: content),
        painted,
        _InlineCodeCopyMap(raw, added),
      );
    }

    var layout = compose();
    if (layout.copyMap == null) return original;
    if (width < 64 || code.every((range) => range.end - range.start < 18)) {
      return layout;
    }
    TextPainter painterFor(_InlineCodeLayout layout) => TextPainter(
      text: layout.span,
      textDirection: direction,
      textScaler: scaler,
      textAlign: align,
    )..layout(maxWidth: width);

    bool isHyphen(int i) {
      final n = raw.codeUnitAt(i);
      return n == 0x2d || n == 0x2010;
    }

    // Prefer a literal hyphen already present in the code, instead of splitting
    // within the next identifier on the first constrained visual line.
    var painter = painterFor(layout);
    for (var n = 0; n < code.length; n++) {
      final range = code[n];
      final visible = layout.ranges[n];
      final line = painter.getLineBoundary(
        TextPosition(offset: visible.start + 1),
      );
      final end = layout.copyMap!.sourceOffset(line.end);
      if (end >= range.end || end <= range.start + 2 || isHyphen(end - 1)) {
        continue;
      }
      for (var i = end - 2; i > range.start; i--) {
        if (!isHyphen(i) ||
            isHyphen(i - 1) ||
            isHyphen(i + 1) ||
            raw.codeUnitAt(i + 1) <= 0x20) {
          continue;
        }
        plans[n].add(i + 1);
        break;
      }
    }
    painter.dispose();

    if (plans.any((p) => p.isNotEmpty)) layout = compose();
    painter = painterFor(layout);
    var extra = 0;
    for (var n = 0; n < code.length && extra < 32; n++) {
      final range = code[n];
      final visible = layout.ranges[n];
      var at = visible.start + 1;
      while (at < visible.end - 1 && extra < 32) {
        final line = painter.getLineBoundary(TextPosition(offset: at));
        if (line.end >= visible.end - 1) break;
        final end = layout.copyMap!.sourceOffset(line.end);
        // Leave room for the trailing inset. Advance only across ordinary
        // ASCII glyphs; Flutter keeps its own complex/emoji grapheme breaks.
        final candidate = end - 1;
        if (candidate > range.start &&
            candidate < range.end - 1 &&
            !plans[n].contains(end) &&
            raw.codeUnitAt(candidate - 1) >= 0x21 &&
            raw.codeUnitAt(candidate - 1) <= 0x7e &&
            raw.codeUnitAt(candidate) >= 0x21 &&
            raw.codeUnitAt(candidate) <= 0x7e &&
            plans[n].add(candidate)) {
          extra++;
        }
        at = math.max(at + 1, line.end + 1);
      }
    }
    painter.dispose();
    return extra == 0 ? layout : compose();
  }
}

class _InlineCodeCopyMap {
  const _InlineCodeCopyMap(this.source, this.syntheticOffsets);
  final String source;
  final List<int> syntheticOffsets;

  int sourceOffset(int position) =>
      position - syntheticOffsets.where((offset) => offset < position).length;

  TextSelection displayRange(TextSelection source) => TextSelection(
    baseOffset: _displayOffset(source.start, start: true),
    extentOffset: _displayOffset(source.end, start: false),
  );

  int _displayOffset(int position, {required bool start}) {
    var display = position;
    for (final inserted in syntheticOffsets) {
      if (inserted > display || (!start && inserted == display)) break;
      display++;
    }
    return display;
  }
}

/// Delegate Flutter's gesture, keyboard, handle and highlight behavior while
/// mapping selected ranges back to the original, unsplit text.
class _InlineCodeSelectionRegistrar implements SelectionRegistrar {
  _InlineCodeSelectionRegistrar(this.parent, this.copyMap);
  final SelectionRegistrar parent;
  final _InlineCodeCopyMap copyMap;
  final _fragments = <Selectable, _SourceMappedSelection>{};

  @override
  void add(Selectable selectable) {
    final mapped = _SourceMappedSelection(selectable, copyMap);
    _fragments[selectable] = mapped;
    parent.add(mapped);
  }

  @override
  void remove(Selectable selectable) {
    final mapped = _fragments.remove(selectable);
    if (mapped != null) parent.remove(mapped);
  }
}

class _SourceMappedSelection with Selectable {
  const _SourceMappedSelection(this.selection, this.copyMap);
  final Selectable selection;
  final _InlineCodeCopyMap copyMap;

  @override
  SelectedContentRange? getSelection() {
    final actual = selection.getSelection();
    if (actual == null) return null;
    return SelectedContentRange(
      startOffset: copyMap.sourceOffset(actual.startOffset),
      endOffset: copyMap.sourceOffset(actual.endOffset),
    );
  }

  @override
  SelectedContent? getSelectedContent() {
    final range = getSelection();
    if (range == null) return null;
    return SelectedContent(
      plainText: copyMap.source.substring(
        math.min(range.startOffset, range.endOffset),
        math.max(range.startOffset, range.endOffset),
      ),
    );
  }

  @override
  int get contentLength => copyMap.source.length;
  @override
  List<Rect> get boundingBoxes => selection.boundingBoxes;
  @override
  Size get size => selection.size;
  @override
  SelectionGeometry get value => selection.value;
  @override
  Matrix4 getTransformTo(RenderObject? ancestor) =>
      selection.getTransformTo(ancestor);
  @override
  void pushHandleLayers(LayerLink? startHandle, LayerLink? endHandle) =>
      selection.pushHandleLayers(startHandle, endHandle);
  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) =>
      selection.dispatchSelectionEvent(event);
  @override
  void addListener(VoidCallback listener) => selection.addListener(listener);
  @override
  void removeListener(VoidCallback listener) =>
      selection.removeListener(listener);
  @override
  void dispose() {} // RenderParagraph owns the actual fragment.
}
