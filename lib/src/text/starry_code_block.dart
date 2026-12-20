import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../components/starry_surface.dart';
import '../feedback/editor_action_button.dart';
import '../theme/starry_application_tokens.dart';
import '../theme/starry_tokens.dart';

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
    this.softWrap = true,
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
  final String wrapLabel, unwrapLabel;

  @override
  State<StarryCodeBlock> createState() => _StarryCodeBlockState();
}

class _StarryCodeBlockState extends State<StarryCodeBlock> {
  bool _copying = false, _copied = false, _failed = false;
  late bool _wrap = widget.softWrap;
  int _revision = 0;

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
    final label = widget.title ?? (language?.isEmpty ?? true ? null : language);
    final copyStatus = widget.copyLabel == null
        ? null
        : _copying
        ? widget.copyingLabel
        : _copied
        ? widget.copiedLabel
        : widget.copyLabel;
    final copyIcon = _copied ? Icons.check : Icons.copy_outlined;
    final styles = t.typography.bodyMedium.textStyle.copyWith(
      color: colors.codeText,
      fontFamily: 'monospace',
    );
    Widget selection = Builder(
      builder: (context) => RichText(
        text: TextSpan(
          style: styles,
          children: _highlight(widget.code, language, t),
        ),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        softWrap: _wrap,
        selectionRegistrar: SelectionContainer.maybeOf(context),
        selectionColor:
            DefaultSelectionStyle.of(context).selectionColor ??
            DefaultSelectionStyle.defaultColor,
      ),
    );
    if (SelectionContainer.maybeOf(context) == null) {
      selection = SelectionArea(child: selection);
    }
    if (!_wrap) {
      selection = SingleChildScrollView(
        primary: false,
        scrollDirection: Axis.horizontal,
        child: selection,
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
          child: Text(
            label ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.typography.labelMedium.textStyle.copyWith(
              color: colors.copyIdle,
            ),
          ),
        ),
        if (widget.showWrapToggle)
          Semantics(
            toggled: _wrap,
            child: IconButton(
              tooltip: _wrap ? widget.unwrapLabel : widget.wrapLabel,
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
                    onPressed: _copying ? null : _copy,
                    icon: Icon(
                      copyIcon,
                      color: _copied ? colors.copySuccess : colors.copyIdle,
                    ),
                  ),
          ),
      ],
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null || copyStatus != null || widget.showWrapToggle)
          SelectionContainer.disabled(child: toolBar),
        if (!widget.embedded) SizedBox(height: t.spacing.s2),
        selection,
        if (_failed && widget.copyErrorLabel != null)
          Padding(
            padding: EdgeInsets.only(top: t.spacing.s2),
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
    return widget.embedded
        ? content
        : StarrySurface(
            elevated: false,
            color: colors.codeSurface,
            padding: EdgeInsets.all(t.spacing.s3),
            child: content,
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

List<InlineSpan> _highlight(String source, String? language, StarryTokens t) {
  final lang = language?.toLowerCase();
  // Keep editing and copying possible even for very long messages.
  if (source.length > 40000) return [TextSpan(text: source)];
  if (lang == 'diff' || lang == 'patch') {
    return [
      for (final found in _diffLine.allMatches(source))
        if (found.end > found.start)
          TextSpan(
            text: found[0],
            style: switch (found[0]![0]) {
              '+' => TextStyle(color: t.semantic.successStrong),
              '-' => TextStyle(color: t.semantic.errorStrong),
              '@' => TextStyle(color: t.semantic.brandStrong),
              _ => null,
            },
          ),
    ];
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
