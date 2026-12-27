import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../layout/starry_form_scope.dart';
import '../theme/starry_tokens.dart';

/// One controlled selection. A null [onChanged] makes this row read-only.
@immutable
class StarryChoiceMatrixRow<T extends Object> {
  const StarryChoiceMatrixRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final T value;
  final ValueChanged<T>? onChanged;
}

/// A small form of independent radio groups with the same ordered [options].
///
/// Pass the updated row values back after each change. [subduedValue] marks
/// a default selection that should use neutral rather than accent ink.
/// Give the matrix a bounded width and let its parent scroll vertically.
class StarryChoiceMatrix<T extends Object> extends StatelessWidget {
  const StarryChoiceMatrix({
    required this.options,
    required this.rows,
    this.subduedValue,
    this.rowHeader,
    super.key,
  });

  final Map<T, String> options;
  final List<StarryChoiceMatrixRow<T>> rows;
  final T? subduedValue;
  final String? rowHeader;

  @override
  Widget build(BuildContext context) {
    assert(options.length >= 2);
    assert(subduedValue == null || options.containsKey(subduedValue));
    assert(rows.every((row) => options.containsKey(row.value)));
    if (rows.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).extension<StarryTokens>()!;
    final settings = context.starrySettings;
    final gap = settings.labelGap;
    final target = settings.rowMinHeight;
    final labelStyle = settings.itemLabel;
    final inset = StarryFormScope.of(context) && rowHeader != null
        ? settings.groupedRowPadding
        : EdgeInsetsDirectional.zero;
    final headerStyle = DefaultTextStyle.of(
      context,
    ).style.merge(settings.columnLabel);
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: scaler,
      locale: Localizations.maybeLocaleOf(context),
    );
    var columnWidth = target;
    for (final label in options.values) {
      painter.text = TextSpan(text: label, style: headerStyle);
      painter.layout();
      columnWidth = math.max(columnWidth, painter.width.ceilToDouble());
    }
    painter.dispose();

    return LayoutBuilder(
      builder: (context, constraints) {
        // Leave space for at least a short row name; longer names wrap freely.
        final labelWidth = math.max(
          target * 2,
          scaler.scale(labelStyle.fontSize!) * 4,
        );
        final stacked =
            constraints.maxWidth <
            labelWidth +
                inset.horizontal +
                options.length * (columnWidth + gap);
        Widget line(StarryChoiceMatrixRow<T>? row) {
          final name = Padding(
            padding: row == null ? EdgeInsets.zero : inset,
            child: Text(
              row?.label ?? rowHeader ?? '',
              style: row == null ? settings.sectionTitle : labelStyle,
            ),
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: gap,
              children: [
                name,
                if (row != null)
                  for (final option in options.entries)
                    _choice(t, row, option, labelStyle),
              ],
            );
          }
          return Row(
            spacing: gap,
            children: [
              Expanded(child: name),
              for (final option in options.entries)
                SizedBox(
                  width: columnWidth,
                  child: row == null
                      ? Text(
                          option.value,
                          textAlign: TextAlign.center,
                          style: headerStyle,
                        )
                      : Center(child: _choice(t, row, option, null)),
                ),
            ],
          );
        }

        return Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!stacked || rowHeader != null) ...[
                Semantics(header: true, child: line(null)),
                SizedBox(height: gap - t.controlMetrics.restBorderWidth),
                Divider(
                  height: t.controlMetrics.restBorderWidth,
                  color: t.semantic.border,
                ),
              ],
              for (final row in rows) ...[
                if (stacked) SizedBox(height: settings.labelGap),
                RadioGroup<T>(
                  groupValue: row.value,
                  onChanged: (value) {
                    if (value != null && row.value != value) {
                      row.onChanged?.call(value);
                    }
                  },
                  child: line(row),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _choice(
    StarryTokens t,
    StarryChoiceMatrixRow<T> row,
    MapEntry<T, String> option,
    TextStyle? stackedLabel,
  ) {
    final enabled = row.onChanged != null;
    final s = t.semantic;
    final selectedInk = option.key == subduedValue
        ? s.textSecondary
        : s.brandStrong;
    final control = SizedBox.square(
      dimension: t.controlMetrics.minTouchTarget,
      child: Radio<T>(
        key: ValueKey(option.key),
        value: option.key,
        enabled: enabled,
        visualDensity: VisualDensity.standard,
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (!enabled) return s.textDisabled;
          return states.contains(WidgetState.selected)
              ? selectedInk
              : s.textSecondary;
        }),
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => s.brandStrong.withValues(
            alpha: states.contains(WidgetState.pressed)
                ? t.opacity.statePressed
                : states.contains(WidgetState.focused)
                ? t.opacity.stateFocus
                : t.opacity.stateHover,
          ),
        ),
      ),
    );
    final radio = Focus(
      canRequestFocus: false,
      includeSemantics: false,
      child: Builder(
        builder: (context) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Focus.of(context).hasFocus
                ? Border.all(
                    color: s.brandStrong,
                    width: t.controlMetrics.focusBorderWidth,
                  )
                : null,
          ),
          child: control,
        ),
      ),
    );
    return Semantics(
      container: true,
      label: '${row.label}, ${option.value}',
      child: stackedLabel != null
          ? InkWell(
              canRequestFocus: false,
              excludeFromSemantics: true,
              borderRadius: BorderRadius.circular(t.radius.sm),
              onTap: !enabled || row.value == option.key
                  ? null
                  : () => row.onChanged!(option.key),
              child: Row(
                children: [
                  radio,
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        option.value,
                        style: stackedLabel.copyWith(
                          color: enabled ? s.textPrimary : s.textDisabled,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : radio,
    );
  }
}
