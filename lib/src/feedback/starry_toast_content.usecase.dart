import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryToastContent)
Widget toastVariants(BuildContext context) => Wrap(
  spacing: context.starryTokens.spacing.s3,
  runSpacing: context.starryTokens.spacing.s3,
  children: const [
    StarryToastContent(message: 'Checking connection'),
    StarryToastContent(message: 'Saved', tone: StarryNoticeTone.success),
    StarryToastContent(
      message: 'Storage nearly full',
      tone: StarryNoticeTone.warning,
    ),
    StarryToastContent(message: 'Could not save', tone: StarryNoticeTone.error),
  ],
);

@UseCase(name: 'Playground', type: StarryToastContent)
Widget toastPlayground(BuildContext context) => StarryToastContent(
  message: context.knobs.string(label: 'Message', initialValue: 'Saved'),
  tone: context.knobs.object.dropdown(
    label: 'Tone',
    options: StarryNoticeTone.values,
  ),
);
