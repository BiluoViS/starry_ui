import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryAmbientBackground)
Widget starryAmbientBackgroundVariants(BuildContext context) => Column(
  children: [
    for (final variant in StarryAmbientBackgroundVariant.values)
      Expanded(child: _background(variant)),
  ],
);

@UseCase(name: 'Playground', type: StarryAmbientBackground)
Widget starryAmbientBackgroundPlayground(BuildContext context) => _background(
  context.knobs.object.dropdown(
    label: 'Style',
    options: StarryAmbientBackgroundVariant.values,
  ),
);

Widget _background(StarryAmbientBackgroundVariant variant) =>
    StarryAmbientBackground(
      variant: variant,
      child: Center(
        child: StarryContentSection(
          title: variant.name,
          variant: StarryContentSectionVariant.frosted,
          child: const Text('背景上的文字'),
        ),
      ),
    );
