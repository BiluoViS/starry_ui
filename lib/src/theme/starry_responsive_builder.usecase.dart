import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryResponsiveBuilder)
Widget starryResponsiveBuilderVariants(
  BuildContext context,
) => StarryResponsiveBuilder(
  builder: (context, size, box) => Center(
    child: Text(
      '页面 ${context.starryWindowSizeClass.name} · 面板 ${size.name} · ${box.maxWidth.round()}',
    ),
  ),
);

@UseCase(name: 'Playground', type: StarryResponsiveBuilder)
Widget starryResponsiveBuilderPlayground(BuildContext context) => Center(
  child: SizedBox(
    width: context.knobs.double.slider(
      label: 'Pane width',
      min: 240,
      max: 1800,
      initialValue: 600,
    ),
    child: starryResponsiveBuilderVariants(context),
  ),
);
