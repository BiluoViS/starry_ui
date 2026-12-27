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
      actionBarExamples(context),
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

@UseCase(name: 'All Variants', type: StarryActionBar)
Widget actionBarExamples(BuildContext context) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  mainAxisSize: MainAxisSize.min,
  spacing: context.starryTokens.spacing.s4,
  children: [
    OverflowBar(
      alignment: MainAxisAlignment.spaceBetween,
      spacing: context.starryTokens.spacing.s3,
      children: [
        Text('服务列表', style: context.starrySettings.sectionTitle),
        StarryActionBar.inline(
          actions: [
            StarryDialogAction(
              label: '添加',
              icon: Icons.add_rounded,
              onPressed: () {},
            ),
            StarryDialogAction(
              label: '刷新',
              icon: Icons.refresh_rounded,
              onPressed: () {},
            ),
          ],
        ),
      ],
    ),
    for (final busy in [false, true])
      StarryActionBar(
        leading: StarryDialogAction(
          label: '恢复默认',
          onPressed: busy ? null : () {},
        ),
        actions: [
          StarryDialogAction(label: '取消', onPressed: () {}),
          StarryDialogAction(
            label: '保存',
            primary: true,
            loading: busy,
            loadingLabel: '正在保存',
            onPressed: () {},
          ),
        ],
      ),
  ],
);

@UseCase(name: 'Playground', type: StarryActionBar)
Widget actionBarPlayground(BuildContext context) => StarryActionBar(
  actions: [
    StarryDialogAction(label: '取消', onPressed: () {}),
    StarryDialogAction(
      label: context.knobs.string(label: 'Action', initialValue: '保存'),
      primary: true,
      destructive: context.knobs.boolean(label: 'Destructive'),
      onPressed: () {},
    ),
  ],
);
