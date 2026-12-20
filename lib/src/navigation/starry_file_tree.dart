import 'package:flutter/material.dart';

import '../theme/starry_tokens.dart';

/// A controlled file selection, with expandable folders derived from paths.
/// Reading and validating files belongs to the caller.
class StarryFileTree extends StatefulWidget {
  const StarryFileTree({
    required this.paths,
    required this.selectedPath,
    required this.onSelected,
    required this.label,
    super.key,
  }) : _viewport = false;

  /// Scrolls and builds rows on demand in a host with bounded height.
  /// Use the default constructor inside an existing scroll view.
  const StarryFileTree.viewport({
    required this.paths,
    required this.selectedPath,
    required this.onSelected,
    required this.label,
    super.key,
  }) : _viewport = true;

  final bool _viewport;

  final List<String> paths;
  final String? selectedPath;
  final ValueChanged<String> onSelected;
  final String label;

  @override
  State<StarryFileTree> createState() => _StarryFileTreeState();
}

class _StarryFileTreeState extends State<StarryFileTree> {
  final _collapsed = <String>{};

  // Index each directory once. Keep distinct keys for "a" and "a/".
  List<_TreeRow> _rows() {
    final children = <String, Map<String, _TreeRow>>{};
    for (final path in widget.paths) {
      var start = 0;
      var depth = 0;
      var parent = '';
      while (start < path.length) {
        final slash = path.indexOf('/', start);
        final folder = slash >= 0;
        final end = folder ? slash + 1 : path.length;
        final key = path.substring(0, end);
        (children[parent] ??= {}).putIfAbsent(
          key,
          () => (
            path: key,
            label: path.substring(start, folder ? slash : end),
            depth: depth,
            folder: folder,
          ),
        );
        start = end;
        parent = key;
        depth++;
      }
    }
    final rows = <_TreeRow>[];
    void visit(String parent) {
      final items = children[parent]?.values.toList();
      if (items == null) return;
      items.sort((a, b) {
        if (a.folder != b.folder) return a.folder ? 1 : -1;
        return a.label.compareTo(b.label);
      });
      for (final item in items) {
        rows.add(item);
        if (item.folder && !_collapsed.contains(item.path)) visit(item.path);
      }
    }

    visit('');
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final rows = _rows();
    return Semantics(
      container: true,
      label: widget.label,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Reserve the icon, side padding and room for a readable filename.
          final maxIndent =
              (constraints.maxWidth -
                      t.spacing.s3 * 2 -
                      t.controlMetrics.iconMd -
                      t.spacing.s2 -
                      t.controlMetrics.minTouchTarget * 2)
                  .clamp(0.0, double.infinity);
          Widget buildRow(_TreeRow row) => Padding(
            key: ValueKey(row.path),
            padding: EdgeInsets.only(bottom: t.spacing.s1),
            child: Semantics(
              button: true,
              label: row.path,
              selected: !row.folder && row.path == widget.selectedPath,
              expanded: row.folder ? !_collapsed.contains(row.path) : null,
              child: Material(
                color: row.path == widget.selectedPath
                    ? t.semantic.surfaceVariant
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(t.radius.sm),
                child: InkWell(
                  borderRadius: BorderRadius.circular(t.radius.sm),
                  onTap: () {
                    if (row.folder) {
                      setState(() {
                        if (!_collapsed.remove(row.path)) {
                          _collapsed.add(row.path);
                        }
                      });
                    } else {
                      widget.onSelected(row.path);
                    }
                  },
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: t.controlMetrics.minTouchTarget,
                    ),
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(
                        start:
                            t.spacing.s3 +
                            (row.depth * t.spacing.s4).clamp(0.0, maxIndent),
                        end: t.spacing.s3,
                        top: t.spacing.s2,
                        bottom: t.spacing.s2,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            row.folder
                                ? (_collapsed.contains(row.path)
                                      ? Icons.chevron_right
                                      : Icons.expand_more)
                                : Icons.description_outlined,
                            size: t.controlMetrics.iconMd,
                            color: row.path == widget.selectedPath
                                ? t.semantic.brandStrong
                                : t.semantic.textSecondary,
                          ),
                          SizedBox(width: t.spacing.s2),
                          Expanded(
                            child: ExcludeSemantics(
                              child: Text(
                                row.label,
                                overflow: TextOverflow.ellipsis,
                                style: t.typography.bodyMedium.textStyle
                                    .copyWith(
                                      color: row.path == widget.selectedPath
                                          ? t.semantic.brandStrong
                                          : t.semantic.textPrimary,
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          if (widget._viewport) {
            assert(
              constraints.hasBoundedHeight,
              'StarryFileTree.viewport requires a bounded height.',
            );
            return ListView.builder(
              primary: false,
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              itemCount: rows.length,
              itemBuilder: (context, index) => buildRow(rows[index]),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final row in rows) buildRow(row)],
          );
        },
      ),
    );
  }
}

typedef _TreeRow = ({String path, String label, int depth, bool folder});
