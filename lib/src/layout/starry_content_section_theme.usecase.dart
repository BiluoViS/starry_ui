import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryContentSectionTheme)
Widget starryContentSectionThemeVariants(BuildContext context) =>
    StarryAmbientBackground(
      child: StarrySettingsLayout(
        child: Column(
          spacing: context.starryTokens.spacing.s4,
          children: [
            for (final variant in StarryContentSectionVariant.values)
              _section(variant),
          ],
        ),
      ),
    );

@UseCase(name: 'Playground', type: StarryContentSectionTheme)
Widget starryContentSectionThemePlayground(BuildContext context) => _section(
  context.knobs.object.dropdown(
    label: 'Material',
    options: StarryContentSectionVariant.values,
  ),
);

Widget _section(StarryContentSectionVariant variant) =>
    StarryContentSectionTheme(
      variant: variant,
      child: StarryContentSection(
        title: variant.name,
        child: const Text('子区块继承所在区域的材质。'),
      ),
    );
