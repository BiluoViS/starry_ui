import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarrySelectableSlidableCard)
Widget starrySelectableSlidableCardVariants(BuildContext context) =>
    StarrySettingsLayout(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.starryTokens.spacing.s3,
        children: [_row(false), _row(true)],
      ),
    );

@UseCase(name: 'Playground', type: StarrySelectableSlidableCard)
Widget starrySelectableSlidableCardPlayground(BuildContext context) =>
    _row(context.knobs.boolean(label: 'Selected'));

Widget _row(bool selected) => StatefulBuilder(
  builder: (context, update) {
    final colors = context.starryTokens.semantic;
    return StarrySelectableSlidableCard(
      selected: selected,
      onTap: () => update(() => selected = !selected),
      actions: [
        StarrySwipeAction(
          label: '取消选择',
          icon: Icons.clear,
          onTap: () => update(() => selected = false),
          backgroundColor: colors.brand,
          foregroundColor: colors.onBrand,
        ),
      ],
      child: Text(selected ? '已选择' : '点击选择，左滑查看操作'),
    );
  },
);
