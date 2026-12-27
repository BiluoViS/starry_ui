import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarrySettingsLayout)
Widget settingsLayoutExamples(BuildContext context) => StarrySettingsLayout(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const StarryFormSection(
        title: '服务配置',
        children: [StarryTextField(label: '名称')],
      ),
      const StarryTextArea(label: '说明', hint: '补充可选说明'),
    ],
  ),
);

@UseCase(name: 'Playground', type: StarrySettingsLayout)
Widget settingsLayoutPlayground(BuildContext context) => StarrySettingsLayout(
  child: StarryFormSection(
    title: context.knobs.string(label: 'Title', initialValue: '服务配置'),
    compact: context.knobs.boolean(label: 'Compact'),
    children: const [
      StarryTextField(label: '名称'),
      StarryTextField(label: '地址'),
    ],
  ),
);
