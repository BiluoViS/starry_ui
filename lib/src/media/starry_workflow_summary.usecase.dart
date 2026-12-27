import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryWorkflowSummary)
Widget starryWorkflowSummaryVariants(BuildContext context) => Column(
  children: [
    for (final running in [true, false]) _workflow(running, !running),
  ],
);

@UseCase(name: 'Playground', type: StarryWorkflowSummary)
Widget starryWorkflowSummaryPlayground(BuildContext context) => _workflow(
  context.knobs.boolean(label: 'Running'),
  context.knobs.boolean(label: 'Expanded'),
);

Widget _workflow(bool running, bool expanded) => StarryWorkflowSummary(
  name: '整理附件',
  isRunning: running,
  initiallyExpanded: expanded,
  elapsedText: '3 s',
  steps: const [
    StarryWorkflowStep(label: '读取文件'),
    StarryWorkflowStep(label: '整理目录'),
  ],
);
