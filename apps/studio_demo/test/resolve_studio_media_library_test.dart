import 'dart:io';

import 'package:test/test.dart';

import '../lib/main.dart' as demo;

void main() {
  test('demo falls back to this worktree rebuilt libstudio_media.so, not the Dec 8 peer library', () {
    final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
    if (env != null && env.isNotEmpty && File(env).existsSync()) {
      expect(demo.resolveStudioMediaLibrary(), env);
      return;
    }
    final resolved = demo.resolveStudioMediaLibrary();
    expect(resolved, isNot('/workspace/agent-media-native-peer/libstudio_media.so'));
    expect(resolved, endsWith('/native/studio_media/build/libstudio_media.so'));
    expect(File(resolved!).existsSync(), isTrue);
  });
}
