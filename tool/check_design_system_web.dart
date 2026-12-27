// Run from the package root after flutter pub get.
import 'dart:convert';
import 'dart:io';

const _tests = [
  'test/design_system_composition_test.dart',
  'test/design_system_catalog_test.dart',
  'test/starry_file_tree_test.dart',
];

Future<int> _flutter(Directory root, List<String> arguments) async {
  final process = await Process.start(
    'flutter',
    arguments,
    workingDirectory: root.path,
    runInShell: Platform.isWindows,
    mode: ProcessStartMode.inheritStdio,
  );
  return process.exitCode;
}

void _copy(String source, String destination) {
  switch (FileSystemEntity.typeSync(source, followLinks: false)) {
    case FileSystemEntityType.directory:
      Directory(destination).createSync(recursive: true);
      for (final child in Directory(source).listSync(followLinks: false)) {
        final name = child.path.split(Platform.pathSeparator).last;
        _copy(child.path, '$destination/$name');
      }
    case FileSystemEntityType.file:
      File(source).copySync(destination);
    default:
      throw FileSystemException('Expected a regular file or directory', source);
  }
}

Future<void> main() async {
  final args = [
    'test',
    '--no-pub',
    '--platform',
    'chrome',
    '-r',
    'expanded',
    ..._tests,
  ];
  if (!Platform.isWindows) {
    exitCode = await _flutter(Directory.current, args);
    return;
  }

  // Flutter 3.44.4's web test server checks a forward-slash prefix after
  // converting the URL to a Windows path. Supply the same SDK files through
  // its test asset route, without changing the SDK or the working copy.
  final config =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
          as Map<String, dynamic>;
  final sdk = Directory.fromUri(Uri.parse(config['flutterRoot'] as String));
  final tempRoot = Directory(Directory.systemTemp.resolveSymbolicLinksSync());
  final temp = tempRoot.createTempSync('starry-ui-web-');
  final ownedPath = temp.resolveSymbolicLinksSync();
  if (Directory(ownedPath).parent.path != tempRoot.path) {
    throw StateError(
      'The web test scratch must be a direct child of system temp.',
    );
  }
  try {
    for (final entry in [
      'lib',
      'test',
      'pubspec.yaml',
      'pubspec.lock',
      'assets',
      'fonts',
      'analysis_options.yaml',
      'web',
    ]) {
      _copy(entry, '${temp.path}/$entry');
    }
    _copy(
      '${sdk.path}/bin/cache/flutter_web_sdk/canvaskit',
      '${temp.path}/test/canvaskit',
    );
    exitCode = await _flutter(temp, [
      'pub',
      'get',
      '--offline',
      '--enforce-lockfile',
    ]);
    if (exitCode == 0) exitCode = await _flutter(temp, args);
  } finally {
    // Only retire the exact regular directory this invocation created.
    if (FileSystemEntity.typeSync(temp.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        temp.resolveSymbolicLinksSync() != ownedPath ||
        Directory(ownedPath).parent.path != tempRoot.path) {
      throw StateError(
        'The web test scratch identity changed; not deleting it.',
      );
    }
    await Directory(ownedPath).delete(recursive: true);
  }
}
