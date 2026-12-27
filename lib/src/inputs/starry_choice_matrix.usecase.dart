import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../theme/starry_tokens.dart';
import 'starry_choice_matrix.dart';

enum _Mode { inherit, allow, deny }

@UseCase(name: 'All Variants', type: StarryChoiceMatrix)
Widget allVariantsStarryChoiceMatrix(BuildContext context) =>
    const _Demo(label: '工具调用', enabled: true, subdued: true);

@UseCase(name: 'Playground', type: StarryChoiceMatrix)
Widget playgroundStarryChoiceMatrix(BuildContext context) => _Demo(
  label: context.knobs.string(label: 'First row', initialValue: '工具调用'),
  enabled: context.knobs.boolean(label: 'Enabled', initialValue: true),
  subdued: context.knobs.boolean(label: 'Subdue default', initialValue: true),
);

class _Demo extends StatefulWidget {
  const _Demo({
    required this.label,
    required this.enabled,
    required this.subdued,
  });
  final String label;
  final bool enabled;
  final bool subdued;

  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> {
  final values = [..._Mode.values, _Mode.inherit];

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    final labels = [widget.label, '推理', '温度采样', '只读项'];
    return SingleChildScrollView(
      padding: EdgeInsets.all(t.spacing.s4),
      child: StarryChoiceMatrix<_Mode>(
        rowHeader: '能力',
        options: const {
          _Mode.inherit: '继承',
          _Mode.allow: '支持',
          _Mode.deny: '不支持',
        },
        subduedValue: widget.subdued ? _Mode.inherit : null,
        rows: [
          for (final (index, label) in labels.indexed)
            StarryChoiceMatrixRow(
              label: label,
              value: values[index],
              onChanged: widget.enabled && index < labels.length - 1
                  ? (value) => setState(() => values[index] = value)
                  : null,
            ),
        ],
      ),
    );
  }
}
