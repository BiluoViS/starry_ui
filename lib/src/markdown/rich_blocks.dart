import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/starry_tokens.dart';

/// Rendered entirely in-process: neither renderer interprets HTML, invokes
/// scripts, operates a clipboard, nor resolves any user-supplied resource.
enum StarryMermaidAction { copyCode, copyImage, downloadImage }

typedef StarryMermaidActionHandler =
    Future<void> Function(
      StarryMermaidAction action,
      String source,
      Uint8List? pngBytes,
    );

StarryTokens _tokens(BuildContext context) {
  final theme = Theme.of(context);
  return theme.extension<StarryTokens>() ??
      (theme.brightness == Brightness.dark
          ? StarryTokens.dark
          : StarryTokens.light);
}

enum _Message {
  formula('公式：', 'Formula: '),
  flow('流程图：', 'Flowchart: '),
  more('更多图表操作', 'More diagram actions'),
  expand('放大图表', 'Expand diagram'),
  close('关闭放大图', 'Close expanded diagram'),
  code('复制为代码', 'Copy as code'),
  copy('复制为图像', 'Copy as image'),
  download('下载图像', 'Download image'),
  failed('操作未完成，请重试', 'Action not completed. Please try again.'),
  truncated('…（源码预览已截断）', '… (Source preview truncated)'),
  mathUnsupported(
    '暂不支持此公式，显示源码',
    'This formula is not supported. Showing source.',
  ),
  mathLength(
    '公式超过 1024 字符，显示源码',
    'Formula exceeds 1024 characters. Showing source.',
  ),
  mathComplexity(
    '公式超过本地排版复杂度，显示源码',
    'Formula exceeds layout limits. Showing source.',
  ),
  mathDepth('公式嵌套过深，显示源码', 'Formula nesting is too deep. Showing source.'),
  flowUnsupported(
    '本地暂不支持此 Mermaid 语法，显示源码',
    'This Mermaid syntax is not supported. Showing source.',
  ),
  flowLimit(
    '图表超过限制（最多 4096 字符、24 个节点、32 条连线），显示源码',
    'Diagram exceeds the limits (4096 characters, 24 nodes, 32 edges). Showing source.',
  );

  const _Message(this.zh, this.en);
  final String zh, en;
  String at(BuildContext context) =>
      Localizations.maybeLocaleOf(context)?.languageCode == 'zh' ? zh : en;
}

class _Unsupported implements Exception {
  const _Unsupported(this.reason);
  final _Message reason;
}

class _Source extends StatelessWidget {
  const _Source(this.source, this.reason);
  final String source;
  final _Message reason;
  @override
  Widget build(BuildContext context) {
    final t = _tokens(context);
    final preview = source.length <= 2048
        ? source
        : '${source.substring(0, 2048)}\n${_Message.truncated.at(context)}';
    return Padding(
      padding: EdgeInsets.all(t.spacing.s3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            reason.at(context),
            style: t.typography.labelMedium.textStyle.copyWith(
              color: t.semantic.textSecondary,
            ),
          ),
          SizedBox(height: t.spacing.s2),
          SelectableText(
            preview,
            maxLines: 8,
            style: t.typography.bodySmall.textStyle.copyWith(
              color: t.semantic.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

TextPainter _text(
  String text,
  TextStyle style, {
  double width = double.infinity,
}) {
  return TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: width);
}

/// A local, bounded display-math subset, not a TeX interpreter. The Markdown
/// owner supplies the content *inside* the block delimiters. Inline dollar
/// signs are deliberately not handled here. Unknown input stays selectable.
class StarryFormulaBlock extends StatelessWidget {
  const StarryFormulaBlock({super.key, required this.source, this.foreground});
  final Color? foreground;
  final String source;
  @override
  Widget build(BuildContext context) {
    final t = _tokens(context);
    try {
      final style = t.typography.bodyLarge.textStyle.copyWith(
        color: foreground ?? t.semantic.textPrimary,
        height: 1,
      );
      final size = MediaQuery.textScalerOf(
        context,
      ).scale((style.fontSize ?? 16) * 1.12);
      final box = _MathReader(source, style).parse(size);
      return Semantics(
        image: true,
        label: '${_Message.formula.at(context)}$source',
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: t.spacing.s3,
            vertical: t.spacing.s3,
          ),
          child: Align(
            widthFactor: 1,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: CustomPaint(
                size: Size(box.w + 4, box.h + 4),
                painter: _MathPainter(box),
              ),
            ),
          ),
        ),
      );
    } on _Unsupported catch (e) {
      return _Source(source, e.reason);
    }
  }
}

typedef _Draw = void Function(Canvas canvas, Offset origin);

/// All offsets are relative to the top-left; axis is the typographic math
/// axis, not the baseline, so a fraction bar aligns with an equals sign.
class _Box {
  _Box(this.w, this.h, this.axis, this.draw, {this.largeOp = false});
  final double w, h, axis;
  final _Draw draw;
  final bool largeOp;
}

_Box _group(List<_Box> boxes) {
  final axis = boxes.fold(0.0, (a, b) => math.max(a, b.axis));
  final below = boxes.fold(0.0, (a, b) => math.max(a, b.h - b.axis));
  final width = boxes.fold(0.0, (a, b) => a + b.w);
  return _Box(width, axis + below, axis, (c, p) {
    var x = 0.0;
    for (final b in boxes) {
      b.draw(c, p + Offset(x, axis - b.axis));
      x += b.w;
    }
  });
}

class _MathPainter extends CustomPainter {
  const _MathPainter(this.box);
  final _Box box;
  @override
  void paint(Canvas c, Size size) => box.draw(c, const Offset(2, 2));
  @override
  bool shouldRepaint(_MathPainter old) => old.box != box;
}

class _MathReader {
  _MathReader(this.s, this.style);
  final String s;
  final TextStyle style;
  int i = 0, atoms = 0;
  static final _letter = RegExp('[A-Za-z]');
  static final _spaces = RegExp(r'\s');
  static const _symbols = {
    'sum': '∑',
    'prod': '∏',
    'int': '∫',
    'infty': '∞',
    'times': '×',
    'cdot': '·',
    'pm': '±',
    'le': '≤',
    'leq': '≤',
    'ge': '≥',
    'geq': '≥',
    'neq': '≠',
    'approx': '≈',
    'to': '→',
    'rightarrow': '→',
    'leftarrow': '←',
    'partial': '∂',
    'nabla': '∇',
    'alpha': 'α',
    'beta': 'β',
    'gamma': 'γ',
    'delta': 'δ',
    'epsilon': 'ε',
    'theta': 'θ',
    'lambda': 'λ',
    'mu': 'μ',
    'nu': 'ν',
    'pi': 'π',
    'rho': 'ρ',
    'sigma': 'σ',
    'tau': 'τ',
    'phi': 'φ',
    'omega': 'ω',
    'Delta': 'Δ',
    'Sigma': 'Σ',
    'Omega': 'Ω',
    'Gamma': 'Γ',
    'sin': 'sin',
    'cos': 'cos',
    'tan': 'tan',
    'log': 'log',
    'ln': 'ln',
    'lim': 'lim',
    'ldots': '…',
    'cdots': '⋯',
    'colon': ':',
    'div': '÷',
  };
  Never fail() => throw const _Unsupported(_Message.mathUnsupported);
  void skip() {
    while (i < s.length && _spaces.hasMatch(s[i])) {
      i++;
    }
  }

  _Box parse(double size) {
    if (s.length > 1024) throw const _Unsupported(_Message.mathLength);
    final box = expr(size, 0);
    if (i != s.length || atoms == 0) fail();
    return box;
  }

  _Box glyph(
    String value,
    double size, {
    bool italic = false,
    bool large = false,
  }) {
    final st = style.copyWith(
      fontSize: size,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    );
    final tp = _text(value, st);
    final wh = tp.size;
    // Use the actual font baseline; this respects Starry's local fallbacks.
    final axis =
        (tp.computeDistanceToActualBaseline(TextBaseline.alphabetic) -
                size * .27)
            .clamp(0.0, wh.height)
            .toDouble();
    tp.dispose();
    return _Box(wh.width, wh.height, axis, (c, p) {
      final t = _text(value, st);
      t.paint(c, p);
      t.dispose();
    }, largeOp: large);
  }

  void bound(int depth) {
    if (depth > 12 || ++atoms > 192) {
      throw const _Unsupported(_Message.mathComplexity);
    }
  }

  _Box expr(double size, int depth) {
    final values = <_Box>[];
    skip();
    while (i < s.length && s[i] != '}') {
      final base = atom(size, depth);
      _Box? sup, sub;
      skip();
      while (i < s.length && (s[i] == '^' || s[i] == '_')) {
        final marker = s[i++];
        final arg = atom(math.max(size * .70, 7), depth + 1);
        if (marker == '^') {
          if (sup != null) fail();
          sup = arg;
        } else {
          if (sub != null) fail();
          sub = arg;
        }
        skip();
      }
      values.add(withScripts(base, sup, sub, size));
    }
    return _group(values);
  }

  _Box group(double size, int depth) {
    skip();
    if (i >= s.length || s[i++] != '{') fail();
    if (depth > 12) throw const _Unsupported(_Message.mathDepth);
    final result = expr(size, depth);
    if (i >= s.length || s[i++] != '}') fail();
    return result;
  }

  _Box atom(double size, int depth) {
    bound(depth);
    skip();
    if (i >= s.length) fail();
    final ch = s[i];
    if (ch == '{') return group(size, depth + 1);
    i++;
    if (ch == '}' ||
        ch == '^' ||
        ch == '_' ||
        ch == '#' ||
        ch == '&' ||
        ch == '%') {
      fail();
    }
    if (ch != '\\') {
      if ('=+-×÷<>'.contains(ch)) {
        return glyph(' ${ch == '-' ? '−' : ch} ', size);
      }
      // Read astral characters intact (do not split a surrogate pair).
      final n = ch.codeUnitAt(0);
      final value =
          n >= 0xd800 &&
              n <= 0xdbff &&
              i < s.length &&
              (s.codeUnitAt(i) & 0xfc00) == 0xdc00
          ? ch + s[i++]
          : ch;
      return glyph(value, size, italic: _letter.hasMatch(value));
    }
    if (i >= s.length) fail();
    final start = i;
    while (i < s.length && _letter.hasMatch(s[i])) {
      i++;
    }
    if (i == start) {
      final esc = s[i++];
      if ('{},;! %_#&\$\\'.contains(esc)) {
        return glyph(switch (esc) {
          ',' => ' ',
          ';' => ' ',
          '!' => '',
          _ => esc,
        }, size);
      }
      fail();
    }
    final cmd = s.substring(start, i);
    if (cmd == 'frac' || cmd == 'dfrac' || cmd == 'tfrac') {
      final sz = cmd == 'tfrac' ? size * .78 : size * .92;
      final a = group(sz, depth + 1), b = group(sz, depth + 1);
      final gap = size * .16,
          w = math.max(a.w, b.w) + size * .4,
          axis = a.h + gap;
      return _Box(w, axis + gap + b.h, axis, (c, p) {
        a.draw(c, p + Offset((w - a.w) / 2, 0));
        b.draw(c, p + Offset((w - b.w) / 2, axis + gap));
        c.drawLine(
          p + Offset(0, axis),
          p + Offset(w, axis),
          Paint()
            ..color = style.color!
            ..strokeWidth = math.max(1, size * .06),
        );
      });
    }
    if (cmd == 'sqrt') {
      final a = group(size, depth + 1), left = size * .65, top = size * .16;
      return _Box(left + a.w + 2, top + a.h, top + a.axis, (c, p) {
        a.draw(c, p + Offset(left, top));
        final path = Path()
          ..moveTo(p.dx, p.dy + top + a.h * .55)
          ..lineTo(p.dx + left * .22, p.dy + top + a.h * .48)
          ..lineTo(p.dx + left * .47, p.dy + top + a.h * .88)
          ..lineTo(p.dx + left, p.dy + 1)
          ..lineTo(p.dx + left + a.w + 2, p.dy + 1);
        c.drawPath(
          path,
          Paint()
            ..color = style.color!
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, size * .06),
        );
      });
    }
    if (cmd == 'text' || cmd == 'mathrm' || cmd == 'operatorname') {
      skip();
      if (i >= s.length || s[i++] != '{') fail();
      final start = i;
      while (i < s.length && s[i] != '}') {
        if (s[i] == '{' || s[i] == '\\') fail();
        i++;
      }
      if (i >= s.length) fail();
      final result = glyph(s.substring(start, i), size);
      i++;
      return result;
    }
    if (cmd == 'quad' || cmd == 'qquad') {
      return glyph(cmd == 'quad' ? ' ' : '  ', size);
    }
    final sym = _symbols[cmd];
    if (sym == null) fail();
    final large = cmd == 'sum' || cmd == 'prod' || cmd == 'lim';
    return glyph(sym, size * (large && cmd != 'lim' ? 1.55 : 1), large: large);
  }

  _Box withScripts(_Box base, _Box? above, _Box? below, double size) {
    if (above == null && below == null) return base;
    final gap = size * .08;
    if (base.largeOp) {
      final w = math.max(base.w, math.max(above?.w ?? 0.0, below?.w ?? 0.0));
      final top = above == null ? 0.0 : above.h + gap;
      return _Box(
        w,
        top + base.h + (below == null ? 0.0 : gap + below.h),
        top + base.axis,
        (c, p) {
          above?.draw(c, p + Offset((w - above.w) / 2, 0));
          base.draw(c, p + Offset((w - base.w) / 2, top));
          below?.draw(c, p + Offset((w - below.w) / 2, top + base.h + gap));
        },
      );
    }
    final raise = above == null ? 0.0 : math.max(0.0, above.h - base.axis * .6);
    final low = raise + base.axis + gap;
    return _Box(
      base.w + math.max(above?.w ?? 0.0, below?.w ?? 0.0),
      math.max(raise + base.h, low + (below?.h ?? 0)),
      raise + base.axis,
      (c, p) {
        base.draw(c, p + Offset(0, raise));
        above?.draw(c, p + Offset(base.w, 0));
        below?.draw(c, p + Offset(base.w, low));
      },
    );
  }
}

enum _Shape { box, round, decision }

class _Node {
  _Node(this.id, this.label, this.shape);
  final String id, label;
  final _Shape shape;
}

class _Edge {
  _Edge(this.from, this.to, this.label);
  final String from, to, label;
}

/// Grammar: flowchart/graph LR, rectangular/rounded/diamond nodes, directed
/// chains, branches, edges with optional |label|. Unsupported directives,
/// cycles and all other diagram types intentionally use the same source state.
class _Flow {
  _Flow(this.nodes, this.edges, this.levels);
  final Map<String, _Node> nodes;
  final List<_Edge> edges;
  final Map<String, int> levels;
  static final _header = RegExp(r'^(?:flowchart|graph)\s+LR$');
  static final _id = RegExp(r'[A-Za-z_][A-Za-z0-9_]{0,47}');
  static final _spaces = RegExp(r'\s');
  static Never unsupported() =>
      throw const _Unsupported(_Message.flowUnsupported);
  static Never limit() => throw const _Unsupported(_Message.flowLimit);
  static _Flow parse(String source) {
    if (source.length > 4096) limit();
    if (source.contains('%%{')) unsupported();
    final parts = source
        .replaceAll('\r', '\n')
        .split(RegExp('[;\n]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && !s.startsWith('%%'))
        .iterator;
    if (!parts.moveNext() || !_header.hasMatch(parts.current)) unsupported();
    final nodes = <String, _Node>{};
    final edges = <_Edge>[];
    final explicitlyDefined = <String>{};
    while (parts.moveNext()) {
      final s = parts.current;
      int i = 0;
      void skip() {
        while (i < s.length && _spaces.hasMatch(s[i])) {
          i++;
        }
      }

      String label(String text) {
        var v = text.trim();
        if (v.length >= 2 && v.startsWith('"') && v.endsWith('"')) {
          v = v.substring(1, v.length - 1);
        }
        if (v.isEmpty ||
            v.length > 80 ||
            RegExp(r'[<>{}\[\]"|\x00-\x1f]').hasMatch(v)) {
          unsupported();
        }
        return v;
      }

      String node() {
        skip();
        final m = _id.matchAsPrefix(s, i);
        if (m == null) unsupported();
        final id = m.group(0)!;
        if (const {
          'click',
          'style',
          'classDef',
          'class',
          'linkStyle',
          'subgraph',
          'end',
          'direction',
        }.contains(id)) {
          unsupported();
        }
        i = m.end;
        skip();
        if (i < s.length && '[({'.contains(s[i])) {
          final open = s[i++];
          final close = switch (open) {
            '[' => ']',
            '(' => ')',
            _ => '}',
          };
          final end = s.indexOf(close, i);
          if (end < i) unsupported();
          final value = label(s.substring(i, end));
          final shape = switch (open) {
            '[' => _Shape.box,
            '(' => _Shape.round,
            _ => _Shape.decision,
          };
          final old = nodes[id];
          if (explicitlyDefined.contains(id) &&
              (old!.label != value || old.shape != shape)) {
            unsupported();
          }
          explicitlyDefined.add(id);
          nodes[id] = _Node(id, value, shape);
          i = end + 1;
        } else {
          nodes.putIfAbsent(id, () => _Node(id, id, _Shape.box));
        }
        if (nodes.length > 24) limit();
        return id;
      }

      var from = node();
      skip();
      while (i < s.length) {
        if (!s.startsWith('-->', i)) unsupported();
        i += 3;
        skip();
        var edgeLabel = '';
        if (i < s.length && s[i] == '|') {
          final end = s.indexOf('|', ++i);
          if (end < i) unsupported();
          edgeLabel = label(s.substring(i, end));
          i = end + 1;
        }
        final to = node();
        edges.add(_Edge(from, to, edgeLabel));
        if (edges.length > 32) limit();
        from = to;
        skip();
      }
    }
    if (nodes.isEmpty) unsupported();
    final incoming = {for (final k in nodes.keys) k: 0};
    final levels = {for (final k in nodes.keys) k: 0};
    for (final e in edges) {
      incoming[e.to] = incoming[e.to]! + 1;
    }
    final queue = nodes.keys.where((k) => incoming[k] == 0).toList();
    for (var j = 0; j < queue.length; j++) {
      final cur = queue[j];
      for (final e in edges.where((e) => e.from == cur)) {
        levels[e.to] = math.max(levels[e.to]!, levels[cur]! + 1);
        incoming[e.to] = incoming[e.to]! - 1;
        if (incoming[e.to] == 0) queue.add(e.to);
      }
    }
    if (queue.length != nodes.length) unsupported();
    return _Flow(nodes, edges, levels);
  }
}

class _FlowScene {
  _FlowScene(this.graph, this.t, this.style) {
    final ranks = List.generate(
      graph.levels.values.reduce(math.max) + 1,
      (_) => <_Node>[],
    );
    for (final n in graph.nodes.values) {
      ranks[graph.levels[n.id]!].add(n);
    }
    final sizes = <String, Size>{};
    const pad = 6.0, vgap = 26.0;
    for (final n in graph.nodes.values) {
      final p = _text(n.label, style, width: 144);
      final decision = n.shape == _Shape.decision;
      sizes[n.id] = Size(
        math.max(76, (p.width + 34) * (decision ? 1.7 : 1)),
        math.max(46, (p.height + 28) * (decision ? 1.7 : 1)),
      );
      p.dispose();
    }
    final widths = [
      for (final rank in ranks)
        rank.map((n) => sizes[n.id]!.width).reduce(math.max),
    ];
    final heights = [
      for (final rank in ranks)
        rank.fold(0.0, (s, n) => s + sizes[n.id]!.height) +
            (rank.length - 1) * vgap,
    ];
    final gaps = List.filled(ranks.length, 30.0);
    for (final edge in graph.edges.where((e) => e.label.isNotEmpty)) {
      final p = _text(edge.label, edgeStyle, width: 110);
      final from = graph.levels[edge.from]!;
      gaps[from] = math.max(gaps[from], p.width + 20);
      p.dispose();
    }
    final totalH = heights.reduce(math.max);
    var x = pad;
    for (var i = 0; i < ranks.length; i++) {
      var y = pad + (totalH - heights[i]) / 2;
      for (final n in ranks[i]) {
        final size = sizes[n.id]!;
        rects[n.id] = Rect.fromLTWH(
          x + (widths[i] - size.width) / 2,
          y,
          size.width,
          size.height,
        );
        y += size.height + vgap;
      }
      x += widths[i] + (i < ranks.length - 1 ? gaps[i] : 0);
    }
    size = Size(x + pad, totalH + pad * 2);
  }
  final _Flow graph;
  final StarryTokens t;
  final TextStyle style;
  final rects = <String, Rect>{};
  late final Size size;
  TextStyle get edgeStyle => style.copyWith(
    fontSize: (style.fontSize ?? 14) * .84,
    color: t.semantic.textSecondary,
  );
  String get description => [
    graph.nodes.values.map((n) => n.label).join('、'),
    for (final e in graph.edges)
      '${graph.nodes[e.from]!.label} → ${graph.nodes[e.to]!.label}${e.label.isEmpty ? '' : '（${e.label}）'}',
  ].join('；');
  void draw(Canvas c) {
    final ink = Paint()
      ..color = t.semantic.textSecondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35;
    for (final e in graph.edges) {
      final a = rects[e.from]!.centerRight, b = rects[e.to]!.centerLeft;
      final mid = (a.dx + b.dx) / 2;
      c.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..cubicTo(mid, a.dy, mid, b.dy, b.dx - 1, b.dy),
        ink,
      );
      c.drawPath(
        Path()
          ..moveTo(b.dx - 7, b.dy - 3.2)
          ..lineTo(b.dx - 1, b.dy)
          ..lineTo(b.dx - 7, b.dy + 3.2),
        ink,
      );
      if (e.label.isNotEmpty) {
        final p = _text(e.label, edgeStyle, width: 110);
        final origin = Offset(
          mid - p.width / 2,
          (a.dy + b.dy) / 2 - p.height / 2,
        );
        c.drawRRect(
          RRect.fromRectAndRadius(
            (origin & p.size).inflate(2),
            const Radius.circular(3),
          ),
          Paint()..color = t.semantic.surface,
        );
        p.paint(c, origin);
        p.dispose();
      }
    }
    final fill = Paint()..color = t.semantic.surfaceVariant;
    final outline = Paint()
      ..color = t.semantic.borderStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final n in graph.nodes.values) {
      final r = rects[n.id]!;
      if (n.shape == _Shape.decision) {
        final path = Path()
          ..moveTo(r.left, r.center.dy)
          ..lineTo(r.center.dx, r.top)
          ..lineTo(r.right, r.center.dy)
          ..lineTo(r.center.dx, r.bottom)
          ..close();
        c.drawPath(path, fill);
        c.drawPath(path, outline);
      } else {
        final rr = RRect.fromRectAndRadius(
          r,
          Radius.circular(n.shape == _Shape.round ? r.height / 2 : t.radius.lg),
        );
        c.drawRRect(rr, fill);
        c.drawRRect(rr, outline);
      }
      // The flow layout keeps its original label envelope; a slightly smaller
      // visible label leaves comfortable space in compact nodes.
      final p = _text(
        n.label,
        style.copyWith(fontSize: (style.fontSize ?? 14) * .84),
        width: 144,
      );
      p.paint(c, r.center - Offset(p.width / 2, p.height / 2));
      p.dispose();
    }
  }

  /// Export the complete scene, not the scaled/clipped inline viewport or
  /// its controls. Limit both dimensions and total pixels before allocating.
  Future<Uint8List> png() async {
    final scale = math.min(
      2.0,
      math.min(
        2048 / math.max(size.width, size.height),
        math.sqrt(2000000 / (size.width * size.height)),
      ),
    );
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..scale(scale);
    c.drawRect(Offset.zero & size, Paint()..color = t.semantic.surface);
    draw(c);
    final picture = rec.endRecording();
    try {
      final image = await picture.toImage(
        math.max(1, (size.width * scale).ceil()),
        math.max(1, (size.height * scale).ceil()),
      );
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('未能编码图像');
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }
}

class _FlowPainter extends CustomPainter {
  const _FlowPainter(this.scene);
  final _FlowScene scene;
  @override
  void paint(Canvas canvas, Size size) => scene.draw(canvas);
  @override
  bool shouldRepaint(_FlowPainter old) => old.scene != scene;
}

class StarryMermaidBlock extends StatefulWidget {
  const StarryMermaidBlock({super.key, required this.source, this.onAction});
  final String source;

  /// The host owns clipboard/download permissions. No simulated success.
  final StarryMermaidActionHandler? onAction;
  @override
  State<StarryMermaidBlock> createState() => _MermaidState();
}

class _MermaidState extends State<StarryMermaidBlock> {
  _Message? _error;
  bool _busy = false;
  late _Flow? _graph;
  late _Message _reason;
  void _parse() {
    try {
      _graph = _Flow.parse(widget.source);
      // Source fallback reason only applies if parsing fails.
    } on _Unsupported catch (e) {
      _graph = null;
      _reason = e.reason;
    }
  }

  @override
  void initState() {
    super.initState();
    _parse();
  }

  @override
  void didUpdateWidget(StarryMermaidBlock old) {
    super.didUpdateWidget(old);
    if (widget.source != old.source) {
      _parse();
      _error = null;
    }
  }

  Future<void> _act(StarryMermaidAction action, _FlowScene? scene) async {
    final handler = widget.onAction, source = widget.source;
    if (handler == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = action == StarryMermaidAction.copyCode
          ? null
          : await scene!.png();
      if (!mounted || source != widget.source) return;
      await handler(action, source, bytes);
    } catch (_) {
      if (mounted && source == widget.source) {
        setState(() => _error = _Message.failed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _image(_FlowScene scene) => Semantics(
    image: true,
    label: '${_Message.flow.at(context)}${scene.description}',
    child: CustomPaint(size: scene.size, painter: _FlowPainter(scene)),
  );
  void _expand(_FlowScene scene) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: EdgeInsets.all(scene.t.spacing.s4),
        backgroundColor: scene.t.semantic.surface,
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: _Message.close.at(context),
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
            Expanded(
              child: ClipRect(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 32,
                  child: SizedBox.expand(
                    child: FittedBox(fit: BoxFit.contain, child: _image(scene)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = _tokens(context), g = _graph;
    final font = t.typography.bodyMedium.textStyle;
    final scene = g == null
        ? null
        : _FlowScene(
            g,
            t,
            font.copyWith(
              color: t.semantic.textPrimary,
              height: 1.25,
              fontSize: MediaQuery.textScalerOf(
                context,
              ).scale(font.fontSize ?? 14),
            ),
          );
    return LayoutBuilder(
      builder: (context, bounds) {
        final available = bounds.hasBoundedWidth ? bounds.maxWidth : 720.0;
        final natural = scene == null
            ? available
            : math.min(512.0, scene.size.width * 1.72);
        final width = math.min(available, natural);
        final frame = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                children: [
                  PopupMenuButton<StarryMermaidAction>(
                    tooltip: _Message.more.at(context),
                    position: PopupMenuPosition.under,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(t.radius.lg),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 160,
                      maxWidth: 220,
                    ),
                    enabled: widget.onAction != null && !_busy,
                    icon: Icon(Icons.more_horiz, size: t.controlMetrics.iconMd),
                    onSelected: (action) => _act(action, scene),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: StarryMermaidAction.copyCode,
                        height: t.controlMetrics.minTouchTarget,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.content_copy_rounded, size: 15),
                            SizedBox(width: t.spacing.s2),
                            Flexible(child: Text(_Message.code.at(context))),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: StarryMermaidAction.copyImage,
                        enabled: scene != null,
                        height: t.controlMetrics.minTouchTarget,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.content_copy_rounded, size: 15),
                            SizedBox(width: t.spacing.s2),
                            Flexible(child: Text(_Message.copy.at(context))),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: StarryMermaidAction.downloadImage,
                        enabled: scene != null,
                        height: t.controlMetrics.minTouchTarget,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.download_outlined, size: 15),
                            SizedBox(width: t.spacing.s2),
                            Flexible(
                              child: Text(_Message.download.at(context)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    tooltip: _Message.expand.at(context),
                    icon: Icon(
                      Icons.open_in_full,
                      size: t.controlMetrics.iconSm,
                    ),
                    onPressed: scene == null ? null : () => _expand(scene),
                  ),
                ],
              ),
            ),
            if (scene == null)
              _Source(widget.source, _reason)
            else
              SizedBox(
                height: math.max(150.0, math.min(172.0, width * .36)),
                child: Padding(
                  padding: EdgeInsets.zero,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: SizedBox.fromSize(
                        size: scene.size * 1.60,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: _image(scene),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: EdgeInsets.all(t.spacing.s2),
                  child: Text(
                    _error!.at(context),
                    style: t.typography.bodySmall.textStyle.copyWith(
                      color: t.semantic.error,
                    ),
                  ),
                ),
              ),
          ],
        );
        return SizedBox(
          width: width,
          child: scene == null
              ? DecoratedBox(
                  decoration: BoxDecoration(
                    color: t.semantic.surface,
                    border: Border.all(color: t.semantic.border),
                    borderRadius: BorderRadius.circular(t.radius.md),
                  ),
                  child: frame,
                )
              : frame,
        );
      },
    );
  }
}
