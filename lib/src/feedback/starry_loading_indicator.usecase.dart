import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import 'starry_loading_indicator.dart';

@UseCase(name: 'All Variants', type: StarryLoadingIndicator)
Widget loadingVariants(BuildContext context) => const Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    StarryLoadingIndicator(),
    StarryLoadingIndicator(inline: true, value: 0.6, semanticLabel: '上传附件'),
    MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: StarryLoadingIndicator(inline: true),
    ),
  ],
);

@UseCase(name: 'Default', type: StarryLoadingIndicator)
Widget defaultStarryLoadingIndicator(BuildContext context) {
  return const StarryLoadingIndicator();
}

@UseCase(name: 'Playground', type: StarryLoadingIndicator)
Widget playgroundStarryLoadingIndicator(BuildContext context) {
  return StarryLoadingIndicator(
    inline: context.knobs.boolean(label: "Inline"),
    value: context.knobs.boolean(label: "Determinate")
        ? context.knobs.double.slider(
            label: "Progress",
            initialValue: 0.6,
            min: 0,
            max: 1,
          )
        : null,
    size: context.knobs.double.slider(
      label: 'Size',
      initialValue: 24,
      min: 12,
      max: 96,
    ),
    strokeWidth: context.knobs.double.slider(
      label: 'Stroke width',
      initialValue: 3,
      min: 1,
      max: 8,
    ),
  );
}

@UseCase(name: 'Full Screen', type: StarryFullScreenLoadingIndicator)
Widget fullScreenStarryLoadingIndicator(BuildContext context) {
  return StarryFullScreenLoadingIndicator(
    message: context.knobs.stringOrNull(label: 'Message', initialValue: '加载中…'),
  );
}
