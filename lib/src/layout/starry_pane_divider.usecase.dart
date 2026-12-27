import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryPaneDivider)
Widget starryPaneDividerVariants(BuildContext context) => Column(
  children: [
    for (final style in StarryPaneDividerStyle.values)
      Expanded(child: _panes(style)),
  ],
);

@UseCase(name: 'Playground', type: StarryPaneDivider)
Widget starryPaneDividerPlayground(BuildContext context) => _panes(
  context.knobs.object.dropdown(
    label: 'Divider',
    options: StarryPaneDividerStyle.values,
  ),
);

Widget _panes(StarryPaneDividerStyle style) {
  double share = 0.4;
  return StatefulBuilder(
    builder: (context, update) => LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - StarryPaneDivider.hitWidth;
        if (width <= 0) return const SizedBox.shrink();
        return Row(
          children: [
            SizedBox(
              width: width * share,
              child: const Center(child: Text('目录')),
            ),
            StarryPaneDivider(
              label: '调整目录宽度',
              style: style,
              onResize: (delta) =>
                  update(() => share = (share + delta / width).clamp(0.1, 0.9)),
              onEnd: () {},
            ),
            const Expanded(child: Center(child: Text('正文'))),
          ],
        );
      },
    ),
  );
}
