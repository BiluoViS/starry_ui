# Starry UI 设计系统使用指南

做一个设置页时，先确定用户正在修改什么、哪一步会生效、哪里需要滚动。再选对应的行、字段和操作。这里的尺寸均为逻辑像素，数值用来验收，写代码时取当前主题的令牌。

## 接入主题

从 `package:starry_ui/starry_ui.dart` 引入公共 API。在 `MaterialApp` 上使用 `AppTheme.light()` 和 `AppTheme.dark()`。两者已经装配基础令牌和应用角色。自定义主题可以从它们 `copyWith`，替换 extensions 列表时要保留两项。组件用 `context.starryTokens` 取尺寸和语义色，用 `context.starryApplicationTokens` 取应用角色。

普通文本、可操作文字、只读值和禁用项要能分辨。危险操作同时提供文字或图标提示。底色、悬停、焦点和裁切沿用同一表面的轮廓。若需要多个独立操作，给每个操作单独的名称与焦点。

## 设置页怎么排

|层级|由谁负责|检查方式|
|---|---|---|
|页面|短内容用 `StarrySettingsLayout`，已有列表用 `.viewport`|按所在面板限宽，顶栏在内容之外，纵向正文只有一处主滚动|
|章节|标题与组间距由章节负责，连续行放进 `StarryGroupCard`|标题和组左沿一致，组与行只选一处画分隔线|
|行|使用 `StarrySettingsTile` 的语义构造器|状态靠近名称，操作靠右。整行悬停，文字按统一内距缩进，长内容允许增高|
|字段|字段负责标签、帮助、计数与错误，`StarryForm` 负责校验与定位|错误只出现一次，保留用户输入。编辑长文时保留阅读字号与滚动|
|标题旁操作|用 `OverflowBar` 并排放标题和 `StarryActionBar.inline`|宽屏时标题与操作垂直居中，空间不足时整组换行，组内也可换行|
|页尾|用 `StarryActionBar` 组织操作|保存等主操作放末尾，测试连接等次操作降低强调，长译文可换行|

设置页使用 `context.starrySettings` 的文字角色。页标题 20、组标题 16、行名桌面 13、手机 14，标准单行最小高度 48。设置布局和表单弹窗已提供 `StarryFormScope`。只有自建表单宿主才需手动包裹。不要让它覆盖聊天、Markdown 阅读或写作区。

在表单中，带行标题的 `StarryChoiceMatrix` 给选项文字留出 8 的起始内距。下方连续开关行给 `contentPadding` 传 `context.starrySettings.groupedRowPadding`，让两组文字对齐，同时为悬停底色留出空间。独立开关和输入框仍沿同一条左边线对齐。

### 即时生效的设置

```dart
Widget preferences({
  required String title,
  required bool value,
  required ValueChanged<bool> onChanged,
}) => StarrySettingsLayout(
  child: StarryGroupCard(
    children: [
      StarrySettingsTile.toggle(
        title: title,
        value: value,
        onChanged: onChanged,
      ),
    ],
  ),
);
```

### 保留页面已有的懒列表

```dart
Widget longSettings(int count, IndexedWidgetBuilder buildRow) =>
    StarrySettingsLayout.viewport(
      builder: (context, inset) => ListView.builder(
        padding: inset,
        itemCount: count,
        itemBuilder: buildRow,
      ),
    );
```

用 `CustomScrollView` 时把同一个 inset 交给正文的 `SliverPadding`。避免再次叠加页面左右留白。整体导航依据窗口选择形态，子面板依据可用宽度排列。断点取 `t.breakpoints`，分段与菜单还要考虑实际字宽。

## 交互选型

|用户意图|首选|业务侧职责|
|---|---|---|
|立即开启、关闭|`StarrySettingsTile.toggle` 或独立 `StarrySwitch`|处理失败和恢复上一次状态|
|先勾选，确认后应用|`StarrySettingsTile.checkbox` 或独立 `StarryCheckbox`|持有草稿，取消时丢弃。独立控件传语义名称|
|查看状态、进入子页|`.value`、`.navigation`|只读值保持可读，无跳转时不要显示箭头|
|在几个选项中选一个、多行声明同类能力|`StarrySegmentedControl`、`StarryChoiceMatrix`|保留选项身份和禁用原因。页面切换用 `StarryTabBar`|
|筛选、展示状态、附着数量|`StarryChip`、`StarryTag`、`StarryBadge`|说明筛选是否多选，提供完整的读屏含义|
|执行一条命令|`StarryActionSurface`、`StarryActionList`|提供跨刷新稳定且唯一的 ID，列表变动后不能把回车指向另一条命令|
|从大量对象中选择|`StarrySelectionPanel`|传入 `search` 和有界的 `results`，按需提供 `header`、`feedback`、`footer`。业务负责搜索请求、分页、选中集和上限|

开关行、勾选行均只有一个焦点和一份状态语义。不要再给指示器绑第二套点击。独立的编辑、移除等操作则分别可达。验证 Tab、Shift+Tab、空格、回车、方向键、Escape 与输入法组合输入，菜单滚动后仍能看到当前项。

## 弹窗、加载与失败

- 只有一项决定用 `StarryDialog.confirm`。编辑单字段用 `StarryInputDialog.show`。多字段编辑用 `StarryDialog.form`，标题与操作区固定，正文滚动。普通宽度上限 600，多列确实需要时用 `wide: true`，上限 840。
- 选择面板需要有限高度。若正文含独立滚动的懒列表，用 `StarryDialog.form(scrollable: false, ...)`，让列表管理自己的滚动。恢复默认可放在 `leadingAction`，主操作只保留一个。业务决定保存、丢弃、返回拦截和提交期间的防重入。
- 初次加载用 `StarryLoadingIndicator` 或骨架。有进度时传入 `value`。刷新和翻页时尽量保留已有结果。无数据用 `StarryEmptyState`，整块失败用 `StarryErrorWidget`，部分失败用 `StarryInlineNotice`，让重试靠近受影响内容。
- 通知有信息、成功、警告和错误四种语义。只在动态变化需要播报时启用 `announce`。普通已配置状态跟随名称即可。应用持有错误分类、文案翻译、媒体授权、网络请求和重试回调。

## 文件树与社区卡片

- 文件树放进已有滚动区时使用 `StarryFileTree`。底部面板或分栏给定高度时使用 `StarryFileTree.viewport`，由它按需创建行。路径用斜杠分隔，完整路径用于读屏。折叠目录保留外部选择，文件名相同时按完整路径区分。
- 瀑布流卡片（星团/广场）统一采用 `spacing.s3`（12px）外边距基准：`StarryMediaStage` 底部遮罩默认 `fromLTRB(s3, s6, s3, s3)`，卡片内紧凑操作（`StarryMetricButton`、`StarryToggleIconButton`）贴合视觉尺寸渲染以避免 48px 隐形留白破坏边缘对齐。星团信息流操作行单行排布（左侧点赞与评论，右侧分类标签水平居中对齐）。操作名称用当前语言，数量由控件播报。
- Markdown 与代码块跟随 `DefaultSelectionStyle` 的选区色。上层需要特殊选区对比度时，围绕整块阅读区设置一次。

## 发布前检查

1. 检查亮暗主题、窄分栏、短屏软键盘、双倍字号和长译文。确认名称与关键操作可见，焦点清晰，关闭后焦点可恢复，减弱动画时仍能理解进度。
2. 在应用里验证成功、取消、返回、失败重试、权限变化和重复提交。新抽象应有实际调用方。只在单个业务出现的授权、路由和数据策略保留在该业务内。
3. 公开 Widget 时更新 [公共入口](lib/starry_ui.dart)、[类型清单](test/design_system_widgets.dart) 和对应 Widgetbook 示例。新示例提供 All Variants 与 Playground。执行 `dart run build_runner build` 重新生成目录。不要手改生成物。内部组件的示例用 `@UseCase(path: '[Internal]/分类', ...)`，不计入公开入口覆盖。
4. 运行下面的本地检查。导出测试通过 Dart 分析器比较真实公共 Widget 与清单，目录测试核对示例并渲染重点组合。行为和组合回归见 [contract](test/design_system_contract_test.dart) 与 [composition](test/design_system_composition_test.dart)。
5. 跨仓变更按 [仓库验证规则](AGENTS.md) 在应用复验。视觉变化在主应用固定 Linux 镜像里运行 `python3 tools/goldens.py check`。先看差异和真机尺寸下的内容，再决定是否更新相应基线。

```sh
flutter analyze
flutter test
dart run tool/check_design_system_web.dart
dart format --output=none --set-exit-if-changed .
```

Web 检查需要本机 Chrome 和 SDK 的 CanvasKit 缓存。脚本在 Chrome 上运行组合、目录和文件树用例。Windows 上，Flutter 3.44.4 测试服务处理本地路径时可能对 CanvasKit 返回 404。脚本从当前依赖配置定位 SDK，在临时副本使用相同版本的 CanvasKit 和锁定依赖，退出时清理该副本。其他平台直接运行。脚本不改 SDK、项目依赖或浏览器个人配置。
