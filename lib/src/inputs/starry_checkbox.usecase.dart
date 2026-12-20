import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarryCheckbox)
Widget checkboxVariants(BuildContext context) {
  var checked = true;
  return StatefulBuilder(
    builder: (context, update) {
      void change(bool value) => update(() => checked = value);
      return StarrySettingsLayout(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final value in [false, true])
              Row(
                children: [
                  StarryCheckbox(
                    semanticLabel: '允许导出',
                    value: value ? checked : !checked,
                    onChanged: (v) => change(value ? v : !v),
                  ),
                  StarryCheckbox(
                    semanticLabel: '已锁定',
                    value: value,
                    onChanged: null,
                  ),
                ],
              ),
            StarrySettingsTile.checkbox(
              title: '包含附件',
              subtitle: '保存后生效',
              value: checked,
              onChanged: change,
            ),
            const StarrySettingsTile.checkbox(
              title: '包含受限内容',
              value: false,
              onChanged: null,
            ),
          ],
        ),
      );
    },
  );
}

@UseCase(name: 'Playground', type: StarryCheckbox)
Widget checkboxPlayground(BuildContext context) {
  final disabled = context.knobs.boolean(label: 'Disabled');
  final name = context.knobs.string(label: 'Label', initialValue: '包含附件');
  var checked = context.knobs.boolean(label: 'Initially selected');
  return StatefulBuilder(
    builder: (context, update) => StarryCheckbox(
      semanticLabel: name,
      value: checked,
      onChanged: disabled ? null : (value) => update(() => checked = value),
    ),
  );
}
