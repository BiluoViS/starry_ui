<p align="center">
  <img src=".github/assets/starry-logo.png" alt="Starry 标志" width="120" height="120">
</p>
<h1 align="center">Starry UI</h1>
<p align="center"><a href="README.md">English</a> · <strong>简体中文</strong></p>

Starry 的 Flutter 组件与设计令牌，用于构建风格一致的界面。组件库包含按钮、表单、表格、空状态和媒体选择器。

主从双栏布局支持常驻导航、键盘操作和屏幕阅读器，详情区域可使用独立导航器。

[设计系统使用指南](DESIGN_SYSTEM.md)说明如何选择控件、组织页面、处理键盘与读屏交互，以及验证设计变化。

Widgetbook 的 **Internal** 目录单独收录内部示例。公开组件会与包的实际导出逐项核对。安装依赖后运行 `dart run tool/check_design_system_web.dart` 即可在 Chrome 中复测。

## 快速开始

当前锁定的开发依赖要求 Dart 3.12.0 及 Flutter 3.44.0 或更高版本。

在 Flutter 应用的 `pubspec.yaml` 中加入依赖：

```yaml
dependencies:
  starry_ui:
    git: https://github.com/BiluoViS/starry_ui.git
```

运行 `flutter pub get`，然后从公共入口导入组件：

```dart
import 'package:flutter/widgets.dart';
import 'package:starry_ui/starry_ui.dart';

Widget saveButton(VoidCallback onSave) =>
    StarryButton(label: 'Save', onPressed: onSave);
```

在 `MaterialApp` 设置 `theme: AppTheme.light()` 和 `darkTheme: AppTheme.dark()`。两套主题均已装配 `StarryTokens` 与 `StarryApplicationTokens`。自定义主题时请保留这两项扩展。

[NOTICE](NOTICE) 单独登记项目品牌素材及许可边界。Widgetbook 预览为开发用途，不是产品发行包。

## 许可证

Starry UI 的代码使用 [Apache 2.0](LICENSE)。随包提供的字体遵循 [`fonts/`](fonts/) 中各自的许可条款。原生中日韩字体为未经修改的 [Adobe 思源黑体 SC 可变字体 2.005R](https://github.com/adobe-fonts/source-han-sans/releases/tag/2.005R)，按 [SIL 开放字体许可证 1.1](fonts/SourceHanSans-LICENSE.txt) 分发。
