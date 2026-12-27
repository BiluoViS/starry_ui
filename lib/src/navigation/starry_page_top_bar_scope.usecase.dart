import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryPageTopBarScope)
Widget starryPageTopBarScopeVariants(BuildContext context) =>
    _scopedBar('详情', true);

@UseCase(name: 'Playground', type: StarryPageTopBarScope)
Widget starryPageTopBarScopePlayground(BuildContext context) => _scopedBar(
  context.knobs.string(label: 'Title', initialValue: '详情'),
  context.knobs.boolean(label: 'Frosted'),
);

Widget _scopedBar(String title, bool frosted) {
  var detail = true;
  return StatefulBuilder(
    builder: (context, update) => StarryPageTopBarScope(
      onBack: () => update(() => detail = false),
      child: Scaffold(
        appBar: StarryPageTopBar(
          titleText: detail ? title : '目录',
          showDefaultBack: detail,
          frosted: frosted,
        ),
        body: Center(
          child: StarryButton(
            label: '查看详情',
            onPressed: () => update(() => detail = true),
          ),
        ),
      ),
    ),
  );
}
