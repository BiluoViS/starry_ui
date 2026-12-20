import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryMasonryCard)
Widget starryMasonryCardVariants(BuildContext context) => _feed(context, 2);

@UseCase(name: 'Playground', type: StarryMasonryCard)
Widget starryMasonryCardPlayground(BuildContext context) => _feed(
  context,
  context.knobs.int.slider(label: 'Columns', min: 1, max: 5, initialValue: 3),
);

Widget _feed(BuildContext context, int columns) => CustomScrollView(
  slivers: [
    SliverMasonryFeed(
      minimumColumns: columns,
      maximumColumns: columns,
      itemCount: 40,
      itemBuilder: (context, index) {
        var selected = false;
        return StatefulBuilder(
          builder: (context, update) => StarryMasonryCard(
            onTap: () => update(() => selected = !selected),
            child: Padding(
              padding: EdgeInsets.all(context.starryTokens.spacing.s4),
              child: Text(
                '${selected ? "已选择" : "卡片"} $index${"\n内容" * (index % 3)}',
              ),
            ),
          ),
        );
      },
    ),
  ],
);
