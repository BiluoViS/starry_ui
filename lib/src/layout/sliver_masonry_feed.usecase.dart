import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: SliverMasonryFeed)
Widget sliverMasonryFeedVariants(BuildContext context) => _stream(context, 60);

@UseCase(name: 'Playground', type: SliverMasonryFeed)
Widget sliverMasonryFeedPlayground(BuildContext context) => _stream(
  context,
  context.knobs.int.slider(label: 'Items', min: 0, max: 200, initialValue: 40),
);

Widget _stream(BuildContext context, int count) => CustomScrollView(
  slivers: [
    SliverToBoxAdapter(child: StarrySectionHeader(title: '已加载 $count 项')),
    SliverMasonryFeed(
      itemCount: count,
      itemBuilder: (context, i) => StarryMasonryCard(
        child: Padding(
          padding: EdgeInsets.all(context.starryTokens.spacing.s4),
          child: Text('笔记 $i${"\n段落" * (i % 4)}'),
        ),
      ),
    ),
  ],
);
