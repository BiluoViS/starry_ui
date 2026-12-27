import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../buttons/starry_button.dart';
import '../layout/starry_form_scope.dart';
import '../theme/starry_tokens.dart';
import 'starry_dropdown.dart';
import 'starry_number_field.dart';
import 'starry_text_field.dart';

@UseCase(name: 'All Variants', type: StarryFormScope)
Widget allVariantsStarryFormScope(BuildContext context) {
  final t = Theme.of(context).extension<StarryTokens>()!;
  return SingleChildScrollView(
    padding: EdgeInsets.all(t.spacing.s4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: t.spacing.s4,
      children: const [
        StarryTextField(label: '默认外观'),
        StarryFormScope(child: _FormExample()),
      ],
    ),
  );
}

@UseCase(name: 'Playground', type: StarryFormScope)
Widget playgroundStarryFormScope(BuildContext context) {
  final t = Theme.of(context).extension<StarryTokens>()!;
  final example = _FormExample(
    enabled: context.knobs.boolean(label: 'Enabled', initialValue: true),
  );
  return SingleChildScrollView(
    padding: EdgeInsets.all(t.spacing.s4),
    child: context.knobs.boolean(label: 'Form scope', initialValue: true)
        ? StarryFormScope(child: example)
        : example,
  );
}

class _FormExample extends StatelessWidget {
  const _FormExample({this.enabled = true});
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: t.spacing.s3,
      children: [
        StarryTextField(label: '名称', enabled: enabled),
        StarryNumberField(
          label: '数量',
          value: 1,
          min: 1,
          enabled: enabled,
          errorTextBuilder: (_) => '请输入正整数',
          onChanged: (_) {},
        ),
        StarryDropdown<String>(
          hint: '选择类型',
          enabled: enabled,
          items: const [
            StarryDropdownItem(value: 'text', label: '文本'),
            StarryDropdownItem(value: 'number', label: '数字'),
          ],
          onSelected: (_) {},
        ),
        StarryButton(label: '保存', onPressed: enabled ? () {} : null),
      ],
    );
  }
}
