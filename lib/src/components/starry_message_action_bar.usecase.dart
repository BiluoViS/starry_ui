import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import 'starry_message_action_bar.dart';

List<StarryMessageActionItem> _items() => [
  StarryMessageActionItem(
    id: 'copy',
    icon: Icons.copy,
    label: 'Copy',
    onPressed: () {},
  ),
  StarryMessageActionItem(
    id: 'remove',
    icon: Icons.delete_outline,
    label: 'Remove',
    confirmationLabel: 'Confirm removal',
    onPressed: () {},
  ),
  StarryMessageActionItem(
    id: 'info',
    icon: Icons.info_outline,
    label: 'Details',
    inlineLabel: '12.4K',
    onPressed: () {},
  ),
  StarryMessageActionItem(
    id: 'share',
    icon: Icons.share_outlined,
    label: 'Share',
    overflowOnly: true,
    onPressed: () {},
  ),
];

@UseCase(name: 'Overview', type: StarryMessageActionBar)
Widget overviewMessageActionBar(BuildContext context) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    StarryMessageActionBar(
      items: _items(),
      moreLabel: 'More',
      timestamp: '06:33',
    ),
    StarryMessageActionBar(
      items: _items(),
      moreLabel: 'More',
      timestamp: '06:36',
      alignEnd: true,
    ),
  ],
);

@UseCase(name: 'Playground', type: StarryMessageActionBar)
Widget playgroundMessageActionBar(BuildContext context) =>
    StarryMessageActionBar(
      items: _items(),
      moreLabel: 'More',
      timestamp: '06:33',
      alignEnd: context.knobs.boolean(label: 'Align to end'),
      revealed: context.knobs.boolean(
        label: 'Always visible',
        initialValue: true,
      ),
    );
