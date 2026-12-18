import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Directory _repoRoot() {
  var dir = Directory.current;
  while (true) {
    final pubspec = File('${dir.path}/pubspec.yaml');
    if (pubspec.existsSync() &&
        pubspec.readAsStringSync().contains('studio_workspace')) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('workspace root not found from ${Directory.current.path}');
    }
    dir = parent;
  }
}

void main() {
  test(
    'apps/studio_demo includes macos, windows, ios, android host scaffolds alongside linux',
    () {
      final root = _repoRoot();
      final demo = '${root.path}/apps/studio_demo';
      final requiredFiles = <String>[
        '$demo/linux/CMakeLists.txt',
        '$demo/macos/Runner.xcodeproj/project.pbxproj',
        '$demo/macos/Runner/Info.plist',
        '$demo/windows/CMakeLists.txt',
        '$demo/windows/runner/main.cpp',
        '$demo/ios/Runner.xcodeproj/project.pbxproj',
        '$demo/ios/Runner/Info.plist',
        '$demo/android/app/src/main/AndroidManifest.xml',
        '$demo/android/app/build.gradle.kts',
      ];
      for (final path in requiredFiles) {
        expect(
          File(path).existsSync(),
          isTrue,
          reason: 'Missing expected host scaffold file: $path',
        );
      }
    },
  );

  test(
    'I-016..I-019 roadmap document exists and honestly keeps all four ports planned',
    () {
      final root = _repoRoot();
      final roadmap = File(
        '${root.path}/docs/studio/plan/platform-ports-i016-i019-roadmap-20261218.md',
      );
      expect(roadmap.existsSync(), isTrue);
      final text = roadmap.readAsStringSync();
      expect(text, contains('I-016'));
      expect(text, contains('I-017'));
      expect(text, contains('I-018'));
      expect(text, contains('I-019'));
      expect(text, contains('`planned`'));
      expect(text, contains('directRtcAvailable == false'));
    },
  );
}
