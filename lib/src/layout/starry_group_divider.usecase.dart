import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryGroupDivider)
Widget starryGroupDividerVariants(BuildContext context) =>
    const StarryGroupCard(
      showDividers: false,
      children: [
        StarrySettingsTile(title: '默认缩进'),
        StarryGroupDivider(),
        StarrySettingsTile(title: '通栏'),
        StarryGroupDivider(padding: EdgeInsets.zero),
      ],
    );

@UseCase(name: 'Playground', type: StarryGroupDivider)
Widget starryGroupDividerPlayground(BuildContext context) => StarryGroupDivider(
  padding: context.knobs.boolean(label: 'Full width') ? EdgeInsets.zero : null,
);
