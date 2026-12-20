import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarrySurface)
Widget starrySurfaceVariants(BuildContext context) => StarrySettingsLayout(
  child: Column(
    spacing: context.starryTokens.spacing.s4,
    children: [
      for (final elevated in [true, false]) _surface(context, elevated, true),
    ],
  ),
);

@UseCase(name: 'Playground', type: StarrySurface)
Widget starrySurfacePlayground(BuildContext context) => _surface(
  context,
  context.knobs.boolean(label: 'Elevated'),
  context.knobs.boolean(label: 'Interactive'),
);

Widget _surface(BuildContext context, bool elevated, bool active) {
  var count = 0;
  return StatefulBuilder(
    builder: (context, update) => StarrySurface(
      elevated: elevated,
      padding: EdgeInsets.all(context.starryTokens.spacing.s4),
      onTap: active ? () => update(() => count++) : null,
      child: Text('${elevated ? "浮起" : "平面"} · $count'),
    ),
  );
}
