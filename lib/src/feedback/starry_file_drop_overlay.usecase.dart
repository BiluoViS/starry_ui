import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';
import '../../starry_ui.dart';

Widget _preview(bool reject) => SizedBox(
  height: 95,
  width: 270,
  child: StarryFileDropOverlay(
    bounds: const Rect.fromLTWH(4, 4, 260, 86),
    label: reject ? 'This field is unavailable' : 'Drop to preview',
    reject: reject,
    child: const Center(child: Text('Draft')),
  ),
);
@UseCase(name: 'All Variants', type: StarryFileDropOverlay)
Widget dropOverlayVariants(BuildContext context) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [_preview(false), _preview(true)],
);
@UseCase(name: 'Playground', type: StarryFileDropOverlay)
Widget dropOverlayPlayground(BuildContext context) =>
    _preview(context.knobs.boolean(label: 'Unavailable'));
