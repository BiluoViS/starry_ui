<p align="center">
  <img src=".github/assets/starry-logo.png" alt="Starry logo" width="120" height="120">
</p>
<h1 align="center">Starry UI</h1>
<p align="center"><strong>English</strong> · <a href="README.zh-CN.md">简体中文</a></p>

Flutter widgets and design tokens for building interfaces with Starry’s visual style. The library includes buttons, forms, tables, empty states, and media pickers.

Master/detail layouts support persistent navigation, keyboard controls and screen readers alongside a nested detail navigator.

Start with [the design system guide (Chinese)](DESIGN_SYSTEM.md) for control selection, layout, interaction and regression checks.

Widgetbook groups internal examples under **Internal**. Public widgets are checked against the package exports. Run `dart run tool/check_design_system_web.dart` for the Chrome checks after fetching dependencies.

## Quick start

The locked development inputs require Dart 3.12.0 or later and Flutter 3.44.0 or later.

Add the package to your Flutter app’s `pubspec.yaml`:

```yaml
dependencies:
  starry_ui:
    git: https://github.com/BiluoViS/starry_ui.git
```

Run `flutter pub get`, then use the widgets from the public library:

```dart
import 'package:flutter/widgets.dart';
import 'package:starry_ui/starry_ui.dart';

Widget saveButton(VoidCallback onSave) =>
    StarryButton(label: 'Save', onPressed: onSave);
```

Set `theme: AppTheme.light()` and `darkTheme: AppTheme.dark()` on `MaterialApp`. Both include `StarryTokens` and `StarryApplicationTokens`. If you supply your own theme, keep both extensions.

The [NOTICE](NOTICE) records project assets separately from code licensing. The Widgetbook preview uses the Starry brand and is development-only, not a product distribution.

## License

The Starry UI code is licensed under [Apache 2.0](LICENSE). Bundled fonts follow the terms in [`fonts/`](fonts/). The native CJK font is [Adobe Source Han Sans SC Variable 2.005R](https://github.com/adobe-fonts/source-han-sans/releases/tag/2.005R), distributed unmodified under the [SIL Open Font License 1.1](fonts/SourceHanSans-LICENSE.txt).
