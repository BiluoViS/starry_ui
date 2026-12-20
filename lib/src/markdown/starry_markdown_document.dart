part of 'starry_markdown.dart';

/// Half-open UTF-16 offsets in the unchanged Markdown (Flutter coordinates).
@immutable
class StarryMarkdownRange {
  const StarryMarkdownRange(this.start, this.end);
  final int start;
  final int end;
}

/// One safe interpretation of the source for both inference and presentation.
class StarryMarkdownDocument {
  StarryMarkdownDocument._(this.source, this._nodes, this._ranges);
  final String source;
  final List<md.Node> _nodes;
  final Expando<StarryMarkdownRange> _ranges;

  factory StarryMarkdownDocument.parse(String source) {
    final lines = <_SourceLine>[];
    var start = 0;
    for (final end in _lineBreak.allMatches(source)) {
      lines.add(
        _SourceLine(source.substring(start, end.start), start, end.group(0)!),
      );
      start = end.end;
    }
    if (start < source.length) {
      lines.add(_SourceLine(source.substring(start), start, ''));
    }
    final ranges = Expando<StarryMarkdownRange>();
    final map = _SourceMap(source.length, ranges);
    final doc = md.Document(
      encodeHtml: false,
      withDefaultBlockSyntaxes: false,
      extensionSet: md.ExtensionSet.none,
      blockSyntaxes: [
        const md.EmptyBlockSyntax(),
        _Located(_DetailsLiteral(), map),
        _Located(_FootnoteLiteral(), map),
        _Located(_DisplayMath(), map),
        _Located(_ExactFence(), map),
        _Located(const md.TableSyntax(), map),
        _Setext(map),
        _Located(const md.HeaderSyntax(), map),
        _Indented(map),
        _Located(const md.BlockquoteSyntax(), map),
        _Located(const md.HorizontalRuleSyntax(), map),
        _Located(const md.UnorderedListWithCheckboxSyntax(), map),
        _Located(const md.OrderedListWithCheckboxSyntax(), map),
        const md.LinkReferenceDefinitionSyntax(),
        _Paragraph(map),
      ],
      inlineSyntaxes: [
        _LiteralInline(r'\[\^[^\]\n]+\]'),
        _LiteralInline(r'\$(?!\$)[^\n$]+\$(?!\$)'),
        md.CodeSyntax(),
        md.StrikethroughSyntax(),
        md.AutolinkExtensionSyntax(),
        // Avoid retrying token rules for every character of a long plain word.
        md.TextSyntax(r'[A-Za-z0-9]+(?=$|\s)'),
      ],
    );
    return StarryMarkdownDocument._(
      source,
      List.unmodifiable(doc.parseLineList(lines)),
      ranges,
    );
  }

  static final _lineBreak = RegExp(r'\r\n|\r|\n');
  static const _block = {
    'pre',
    'math',
    'blockquote',
    'hr',
    'ol',
    'ul',
    'table',
    'img',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
    'literal',
  };
  static const _markup = {'a', 'code', 'del', 'em', 'strong', 'br'};
  static const _allMarkup = {..._block, ..._markup};

  bool get hasMarkdown => _nodes.any((node) => _has(node, _allMarkup));
  bool get hasBlockLayout => _nodes.any((node) => _has(node, _block));
  List<StarryMarkdownRange> get sourceBlocks =>
      List.unmodifiable(_nodes.map((node) => _ranges[node]).nonNulls);

  static bool _has(md.Node node, Set<String> tags) =>
      node is md.Element &&
      (tags.contains(node.tag) ||
          (node.children?.any((child) => _has(child, tags)) ?? false));
}

class _SourceLine extends md.Line {
  _SourceLine(super.content, this.start, this.ending);
  final int start;
  final String ending;
}

class _SourceMap {
  const _SourceMap(this.length, this.ranges);
  final int length;
  final Expando<StarryMarkdownRange> ranges;

  md.Node? record(md.Line first, md.BlockParser parser, md.Node? result) {
    if (result != null && first is _SourceLine) {
      final next = parser.isDone ? null : parser.current;
      ranges[result] = StarryMarkdownRange(
        first.start,
        next is _SourceLine ? next.start : length,
      );
    }
    return result;
  }
}

class _Located extends md.BlockSyntax {
  const _Located(this.rule, this.map);
  final md.BlockSyntax rule;
  final _SourceMap map;
  @override
  RegExp get pattern => rule.pattern;
  @override
  bool canParse(md.BlockParser parser) => rule.canParse(parser);
  @override
  bool canEndBlock(md.BlockParser parser) => rule.canEndBlock(parser);
  @override
  md.Node? parse(md.BlockParser parser) =>
      map.record(parser.current, parser, rule.parse(parser));
}

// The upstream parser uses type checks for these block interruptions.
class _Paragraph extends md.ParagraphSyntax {
  const _Paragraph(this.map);
  final _SourceMap map;
  @override
  md.Node? parse(md.BlockParser parser) =>
      map.record(parser.current, parser, super.parse(parser));
}

class _Setext extends md.SetextHeaderSyntax {
  const _Setext(this.map);
  final _SourceMap map;
  @override
  md.Node parse(md.BlockParser parser) =>
      map.record(parser.linesToConsume.first, parser, super.parse(parser))!;
}

class _Indented extends md.CodeBlockSyntax {
  const _Indented(this.map);
  final _SourceMap map;

  @override
  md.Node parse(md.BlockParser parser) {
    final first = parser.current;
    final startIndex = parser.lines.indexOf(first);
    final lines = parseChildLines(parser);
    final body = StringBuffer();
    for (var i = 0; i < lines.length; i++) {
      final from = parser.lines[startIndex + i];
      final ending = from is _SourceLine
          ? from.ending
          : (i + 1 < lines.length || !parser.isDone ? '\n' : '');
      final line = lines[i];
      body.write(' ' * (line.tabRemaining ?? 0));
      body.write(line.content);
      body.write(ending);
    }
    final node = md.Element('pre', [md.Element.text('code', body.toString())]);
    return map.record(first, parser, node)!;
  }
}

class _ExactFence extends md.BlockSyntax {
  static final _opening = RegExp(r'^( {0,3})(\x60{3,}|~{3,})([^\r\n]*)$');
  @override
  RegExp get pattern => _opening;
  @override
  bool canParse(md.BlockParser parser) {
    final match = pattern.firstMatch(parser.current.content);
    return match != null &&
        (!match[2]!.startsWith('\x60') || !match[3]!.contains('\x60'));
  }

  @override
  md.Node parse(md.BlockParser parser) {
    final opening = pattern.firstMatch(parser.current.content)!;
    final indent = opening[1]!.length;
    final fence = opening[2]!;
    final info = opening[3]!.trim();
    final language = info.isEmpty ? '' : info.split(RegExp(r'\s+')).first;
    final close = RegExp(
      '^ {0,3}' +
          RegExp.escape(fence[0]) +
          '{' +
          fence.length.toString() +
          r',}[ \t]*$',
    );
    final body = StringBuffer();
    parser.advance();
    while (!parser.isDone && !close.hasMatch(parser.current.content)) {
      final line = parser.current;
      var strip = 0;
      while (strip < indent &&
          strip < line.content.length &&
          line.content.codeUnitAt(strip) == 32) {
        strip++;
      }
      body.write(line.content.substring(strip));
      parser.advance();
      body.write(line is _SourceLine ? line.ending : '\n');
    }
    if (!parser.isDone) parser.advance();
    final code = md.Element.text('code', body.toString());
    if (language.isNotEmpty) code.attributes['language'] = language;
    return md.Element('pre', [code]);
  }
}

class _LiteralInline extends md.InlineSyntax {
  _LiteralInline(super.pattern);
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    parser.addNode(md.Text(match[0]!));
    return true;
  }
}

class _FootnoteLiteral extends md.BlockSyntax {
  @override
  final pattern = RegExp(r'^ {0,3}\[\^[^\]\n]+\]:');
  @override
  md.Node parse(md.BlockParser parser) {
    final first = parser.current.content;
    final markerEnd = pattern.firstMatch(first)!.end;
    final label = first.substring(0, markerEnd);
    final lines = [first.substring(markerEnd)];
    parser.advance();
    while (!parser.isDone &&
        (parser.current.content.startsWith('    ') ||
            parser.current.content.startsWith('\t'))) {
      lines.add(parser.current.content);
      parser.advance();
    }
    return md.Element('p', [
      md.Text(label),
      md.UnparsedContent(lines.join('\n')),
    ]);
  }
}

class _DetailsLiteral extends md.BlockSyntax {
  @override
  final pattern = RegExp(r'^ {0,3}<details(?:[ >]|$)', caseSensitive: false);
  static final _closing = RegExp(r'</details[ \t]*>', caseSensitive: false);
  @override
  md.Node parse(md.BlockParser parser) {
    final lines = <String>[];
    while (!parser.isDone) {
      final line = parser.current.content;
      lines.add(line);
      parser.advance();
      if (_closing.hasMatch(line)) break;
    }
    final visible = lines.where((line) => line.trim().isNotEmpty).toList();
    if (visible.length > 1 &&
        RegExp(
          r'^<details(?:[ >]|$)',
          caseSensitive: false,
        ).hasMatch(visible[0]) &&
        RegExp(
          r'^<summary(?:[ >]|$)',
          caseSensitive: false,
        ).hasMatch(visible[1])) {
      visible[0] = visible[0] + ' ' + visible.removeAt(1);
    }
    return md.Element.text('literal', visible.join('\n'));
  }
}

class _DisplayMath extends md.BlockSyntax {
  @override
  final pattern = RegExp(r'^ {0,3}\$\$(?!\$)');
  static final _single = RegExp(r'^ {0,3}\$\$([^$]+)\$\$[ \t]*$');
  static final _delimiter = RegExp(r'^ {0,3}\$\$[ \t]*$');
  @override
  bool canParse(md.BlockParser parser) =>
      _single.hasMatch(parser.current.content) ||
      _delimiter.hasMatch(parser.current.content);

  @override
  md.Node parse(md.BlockParser parser) {
    final opening = parser.current.content;
    final match = _single.firstMatch(opening);
    parser.advance();
    if (match != null) return md.Element.text('math', match[1]!);
    final lines = <String>[];
    while (!parser.isDone && !_delimiter.hasMatch(parser.current.content)) {
      lines.add(parser.current.content);
      parser.advance();
    }
    if (parser.isDone) {
      return md.Element.text('literal', [opening, ...lines].join('\n'));
    }
    parser.advance();
    return md.Element.text('math', lines.join('\n'));
  }
}
