import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryInlineNotice)
Widget noticeVariants(BuildContext context) {
  var failed = true;
  return StatefulBuilder(
    builder: (context, update) => StarrySettingsLayout(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.starryTokens.spacing.s3,
        children: [
          const StarryInlineNotice(message: '文件只保存在本机。'),
          const StarryInlineNotice(
            tone: StarryNoticeTone.success,
            message: '已连接到工作区。',
          ),
          const StarryInlineNotice(
            tone: StarryNoticeTone.warning,
            title: '即将达到容量上限',
            message: '清理旧附件可释放空间。',
          ),
          StarryInlineNotice(
            announce: true,
            tone: failed ? StarryNoticeTone.error : StarryNoticeTone.success,
            title: failed ? '未能刷新' : '刷新成功',
            message: failed ? '仍显示上次同步的内容。' : null,
            action: StarryTextButton(
              label: failed ? '重试' : '模拟失败',
              onPressed: () => update(() => failed = !failed),
            ),
          ),
        ],
      ),
    ),
  );
}

@UseCase(name: 'Playground', type: StarryInlineNotice)
Widget noticePlayground(BuildContext context) => StarryInlineNotice(
  tone: context.knobs.object.dropdown(
    label: 'Status',
    options: StarryNoticeTone.values,
  ),
  announce: context.knobs.boolean(label: 'Announce'),
  title: context.knobs.stringOrNull(label: 'Title', initialValue: '未同步'),
  message: context.knobs.string(label: 'Message', initialValue: '恢复连接后将自动重试。'),
);
