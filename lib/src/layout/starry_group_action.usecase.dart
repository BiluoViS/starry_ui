import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryGroupAction)
Widget starryGroupActionVariants(BuildContext context) =>
    _actions('添加成员', true);

@UseCase(name: 'Playground', type: StarryGroupAction)
Widget starryGroupActionPlayground(BuildContext context) => _actions(
  context.knobs.string(label: 'Action', initialValue: '添加成员'),
  context.knobs.boolean(label: 'Enabled', initialValue: true),
);

Widget _actions(String label, bool enabled) {
  var count = 1;
  return StatefulBuilder(
    builder: (context, update) => StarryGroupCard(
      children: [
        StarrySettingsTile(title: '成员', trailingText: '$count'),
        StarryGroupAction(
          label: label,
          onPressed: enabled ? () => update(() => count++) : null,
        ),
        const StarryGroupAction(label: '权限受限', onPressed: null),
      ],
    ),
  );
}
