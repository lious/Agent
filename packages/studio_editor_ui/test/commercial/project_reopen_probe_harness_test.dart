import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Invoked as a **separate Flutter test process** by ADR 0574 strict batch.
/// Skips when env is unset so `flutter test test/commercial` stays green.
/// Not a cold desktop-app / OS relaunch; not 真机.
void main() {
  final path = Platform.environment['P40_REOPEN_JSON'];
  final expectRaw = Platform.environment['P40_REOPEN_EXPECT'];
  test(
    'reopen probe once from P40_REOPEN_JSON',
    () {
      expect(path, isNotNull);
      expect(expectRaw, isNotNull);
      final map = jsonDecode(File(path!).readAsStringSync());
      expect(map, isA<Map>());
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      expect(
        s.restoreProjectJson(Map<String, dynamic>.from(map as Map)),
        isTrue,
      );
      final expected = jsonDecode(expectRaw!) as Map<String, dynamic>;
      final clipIds = s.clips.map((c) => c.id).toList()..sort();
      final mediaIds = s.media.map((e) => e.source.assetId).toList()..sort();
      expect(clipIds, expected['clipIds']);
      expect(mediaIds, expected['mediaIds']);
    },
    skip: path == null || expectRaw == null
        ? 'driven only by commercial_ui_strict_batch_linux_test Process.run'
        : false,
  );
}
