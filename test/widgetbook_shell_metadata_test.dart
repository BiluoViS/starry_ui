import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:starry_ui/starry_ui.dart';

String rgb(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

void main() {
  test(
    'Widgetbook shell uses the actual design tokens and one branded icon',
    () {
      final manifest =
          jsonDecode(File('web/manifest.json').readAsStringSync())
              as Map<String, Object?>;
      expect(manifest['name'], 'Starry UI Widgetbook');
      expect(manifest['description'], contains('Development preview'));
      expect(
        manifest['background_color'],
        rgb(StarryTokens.light.semantic.background),
      );
      expect(manifest['theme_color'], rgb(StarryTokens.light.semantic.brand));
      expect(manifest['icons'], [
        {'src': 'favicon.png', 'sizes': '192x192', 'type': 'image/png'},
      ]);

      final html = File('web/index.html').readAsStringSync();
      expect(html, contains('<title>Starry UI Widgetbook</title>'));
      expect(html, contains('content="noindex,nofollow"'));
      expect(html, contains('href="favicon.png"'));
      expect(html, isNot(contains('A new Flutter project.')));
      expect(
        File('web/favicon.png').readAsBytesSync(),
        File('.github/assets/starry-logo.png').readAsBytesSync(),
      );
    },
  );
}
