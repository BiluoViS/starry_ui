import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryUnverifiedImage)
Widget starryUnverifiedImageVariants(BuildContext context) =>
    Column(children: [_image(false), _image(true)]);

@UseCase(name: 'Playground', type: StarryUnverifiedImage)
Widget starryUnverifiedImagePlayground(BuildContext context) =>
    _image(context.knobs.boolean(label: 'Allow explicit load'));

Widget _image(bool allowed) => StarryUnverifiedImage(
  image: const StarryMarkdownImage(
    source: 'https://example.invalid/example.png',
    alt: '图片示例',
  ),
  load: allowed ? (context, image) async => const Icon(Icons.image) : null,
);
