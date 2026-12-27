import 'package:flutter/widgets.dart';

/// Default chrome only. Application-specific copy stays with the caller.
class UiStrings {
  const UiStrings._(this.language);
  factory UiStrings.of(BuildContext context) =>
      UiStrings._(Localizations.localeOf(context).languageCode);
  final String language;
  String _choose(String en, String zh, String ja) => switch (language) {
    'zh' => zh,
    'ja' => ja,
    _ => en,
  };
  String get loading => _choose('Loading', '加载中', '読み込み中');
  String get retry => _choose('Retry', '重试', '再試行');
  String get unread => _choose('Unread', '未读', '未読');
  String get actions => _choose('Actions', '操作', '操作');
  String get filter => _choose('Type to filter', '输入以筛选', '絞り込み');
  String get noResults => _choose('No matching items', '没有匹配项', '一致する項目なし');
  String get select => _choose('Select', '请选择', '選択してください');
  String get notification => _choose('New notification', '新通知', '新しい通知');
  String moreThan(int count) =>
      _choose('More than $count', '超过 $count 条', '$count 件超');
  String get failure => _choose('Could not load', '加载失败', '読み込みに失敗しました');
}
