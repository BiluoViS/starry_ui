import 'package:flutter/material.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart';

import '../../starry_ui.dart';

@UseCase(name: 'All Variants', type: StarrySelectionPanel)
Widget selectionVariants(BuildContext context) =>
    const _Picker(feedback: true, multiple: true);

@UseCase(name: 'Playground', type: StarrySelectionPanel)
Widget selectionPlayground(BuildContext context) => _Picker(
  feedback: context.knobs.boolean(label: 'Offline'),
  multiple: context.knobs.boolean(label: 'Multi-select'),
);

class _Picker extends StatefulWidget {
  const _Picker({required this.feedback, required this.multiple});
  final bool feedback, multiple;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final selected = <int>{};
  String query = '';
  @override
  void didUpdateWidget(_Picker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.multiple && oldWidget.multiple) selected.clear();
  }

  @override
  Widget build(BuildContext context) {
    final matches = [
      for (var i = 1; i <= 500; i++)
        if ('条目 $i'.contains(query)) i,
    ];
    return Padding(
      padding: EdgeInsets.all(context.starryTokens.spacing.s4),
      child: StarrySelectionPanel(
        header: Text(
          '已选择 ${selected.length} 项',
          style: context.starrySettings.sectionTitle,
        ),
        search: StarrySearchInput(
          hint: '按名称查找',
          onChanged: (value) => setState(() => query = value.trim()),
        ),
        feedback: widget.feedback
            ? const StarryInlineNotice(message: '离线模式，仅显示本地条目。')
            : null,
        results: matches.isEmpty
            ? const Center(child: Text('没有匹配的条目'))
            : ListView.builder(
                itemCount: matches.length,
                itemBuilder: (context, index) {
                  final id = matches[index];
                  void toggle(bool value) => setState(() {
                    if (!widget.multiple) selected.clear();
                    if (value) {
                      selected.add(id);
                    } else {
                      selected.remove(id);
                    }
                  });
                  if (!widget.multiple)
                    return StarrySettingsTile(
                      key: ValueKey(id),
                      title: '条目 $id',
                      selected: selected.contains(id),
                      onTap: () => toggle(true),
                    );
                  return StarrySettingsTile.checkbox(
                    key: ValueKey(id),
                    title: '条目 $id',
                    value: selected.contains(id),
                    onChanged: toggle,
                  );
                },
              ),
        footer: StarryActionBar(
          actions: [
            StarryDialogAction(
              label: '清空选择',
              onPressed: selected.isEmpty
                  ? null
                  : () => setState(selected.clear),
            ),
          ],
        ),
      ),
    );
  }
}
