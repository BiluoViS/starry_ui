import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryMarkdown)
Widget starryMarkdownVariants(BuildContext context) => StarrySettingsLayout(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final profile in StarryMarkdownProfile.values)
        StarryMarkdown(
          document: StarryMarkdownDocument.parse(
            '## ${profile.name}\n\n中文与 **English** 🌙\n\n- 第一项\n- 第二项',
          ),
          profile: profile,
        ),
    ],
  ),
);

@UseCase(name: 'Playground', type: StarryMarkdown)
Widget starryMarkdownPlayground(BuildContext context) => SingleChildScrollView(
  child: StarryMarkdown(
    document: StarryMarkdownDocument.parse(
      context.knobs.string(
        label: 'Markdown',
        initialValue: '## 标题\n\n正文 **强调**',
      ),
    ),
    profile: context.knobs.object.dropdown(
      label: 'Profile',
      options: StarryMarkdownProfile.values,
    ),
    selectable: context.knobs.boolean(label: 'Selectable', initialValue: true),
  ),
);
