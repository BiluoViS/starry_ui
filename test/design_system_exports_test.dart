@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:flutter_test/flutter_test.dart';

import 'design_system_widgets.dart';

void main() {
  test(
    'every exported Widget is registered for catalog verification',
    () async {
      // Under flutter test the running executable is flutter_tester, not dart.
      // Resolve the matching SDK from this package's Flutter installation.
      final config =
          jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
              as Map<String, dynamic>;
      final flutter = Directory.fromUri(
        Uri.parse(config['flutterRoot'] as String),
      );
      final entry = Uri.base.resolve('lib/starry_ui.dart').toFilePath();
      final collection = AnalysisContextCollection(
        includedPaths: [entry],
        sdkPath: Directory.fromUri(
          flutter.uri.resolve('bin/cache/dart-sdk'),
        ).path,
      );
      addTearDown(collection.dispose);
      final session = collection.contextFor(entry).currentSession;
      final result =
          await session.getResolvedLibrary(entry) as ResolvedLibraryResult;
      final exports = result.element.exportNamespace.definedNames2;
      final widgets = exports.entries.where((entry) {
        final type = entry.value;
        return type is ClassElement &&
            type.allSupertypes.any(
              (base) =>
                  base.element.name == 'Widget' &&
                  base.element.library.uri.scheme == 'package' &&
                  base.element.library.uri.pathSegments.first == 'flutter',
            );
      });
      expect(
        publicWidgets.map((type) => type.toString().split('<').first),
        unorderedEquals(widgets.map((entry) => entry.key)),
        reason:
            'Keep design_system_widgets.dart and Widgetbook in sync with '
            'the public API in lib/starry_ui.dart.',
      );
    },
  );
}
