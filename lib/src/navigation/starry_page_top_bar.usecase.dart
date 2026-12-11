import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../layout/starry_ambient_background.dart';
import 'starry_page_top_bar.dart';

@UseCase(name: 'Title Only', type: StarryPageTopBar)
Widget titleOnlyStarryPageTopBar(BuildContext context) {
  return const Scaffold(
    appBar: StarryPageTopBar(titleText: 'STARRY'),
    body: SizedBox.shrink(),
  );
}

@UseCase(name: 'With Actions', type: StarryPageTopBar)
Widget withActionsStarryPageTopBar(BuildContext context) {
  return Scaffold(
    appBar: StarryPageTopBar(
      titleText: '设置',
      showDivider: true,
      leftActions: <StarryTopBarActionItem>[
        StarryTopBarActionItem(
          icon: const Icon(Icons.arrow_back_ios_new),
          tooltip: '返回',
          motion: StarryTopBarIconMotion.backHoverShift,
          onPressed: () {},
        ),
      ],
      rightActions: <StarryTopBarActionItem>[
        StarryTopBarActionItem(
          icon: const Icon(Icons.add),
          tooltip: '新增',
          motion: StarryTopBarIconMotion.plusHoverRotate,
          onPressed: () {},
        ),
        StarryTopBarActionItem(
          icon: const Icon(Icons.more_horiz),
          tooltip: '更多',
          style: StarryTopBarActionStyle.flat,
          onPressed: () {},
        ),
      ],
    ),
    body: const SizedBox.shrink(),
  );
}

@UseCase(name: 'Playground', type: StarryPageTopBar)
Widget playgroundStarryPageTopBar(BuildContext context) {
  final title = context.knobs.string(label: 'Title', initialValue: '页面标题');
  final showDivider = context.knobs.boolean(
    label: 'Show Divider',
    initialValue: false,
  );
  final showBack = context.knobs.boolean(
    label: 'Show Back',
    initialValue: true,
  );
  final showAdd = context.knobs.boolean(
    label: 'Show Add Action',
    initialValue: true,
  );
  final frosted = context.knobs.boolean(label: 'Frosted', initialValue: false);
  final actionStyle = context.knobs.object.dropdown<StarryTopBarActionStyle>(
    label: 'Action Style',
    options: StarryTopBarActionStyle.values,
    labelBuilder: (value) => value.name,
  );
  return Scaffold(
    extendBodyBehindAppBar: frosted,
    appBar: StarryPageTopBar(
      titleText: title,
      showDivider: showDivider,
      frosted: frosted,
      leftActions: <StarryTopBarActionItem>[
        if (showBack)
          StarryTopBarActionItem(
            icon: const Icon(Icons.arrow_back_ios_new),
            tooltip: '返回',
            style: actionStyle,
            motion: StarryTopBarIconMotion.backHoverShift,
            onPressed: () {},
          ),
      ],
      rightActions: <StarryTopBarActionItem>[
        if (showAdd)
          StarryTopBarActionItem(
            icon: const Icon(Icons.add),
            tooltip: '新增',
            style: actionStyle,
            motion: StarryTopBarIconMotion.plusHoverRotate,
            onPressed: () {},
          ),
      ],
    ),
    body: frosted ? const StarryAmbientBackground() : const SizedBox.shrink(),
  );
}
