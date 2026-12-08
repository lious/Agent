import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// ADR 0590 — child side of the **separate OS process** reopen harness.
/// Driven only by `commercial_cold_reopen_process_harness_test.dart` through
/// Process.run; skips when env is unset so `flutter test test/commercial`
/// stays green.
///
/// Label: `covered_cloud_process_reopen`. NOT an OS-level cold start /
/// desktop-app relaunch; NOT 真机; reviewClaimed=false.
Map<String, dynamic> snapshot(DesktopWorkbenchSession s) => {
  'clips': [
    for (final c in s.clips)
      {
        'id': c.id,
        'trackId': c.trackId,
        'label': c.label,
        'startUs': c.startUs,
        'durationUs': c.durationUs,
        'sourceInUs': c.sourceInUs,
        'assetId': c.assetId,
        'rate': c.rate,
        'gainDb': c.gainDb,
        'muted': c.muted,
        'selected': c.selected,
      },
  ]..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String)),
  'selection': (s.selected.map((c) => c.id).toList()..sort()),
  'tracks': [
    for (final t in s.tracks)
      {
        'id': t.id,
        'locked': t.locked,
        'solo': t.solo,
        'visible': t.visible,
        'gainDb': t.gainDb,
        'muted': t.muted,
      },
  ]..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String)),
  'media': [
    for (final e in s.media)
      {'assetId': e.source.assetId, 'name': e.name, 'type': e.type.name},
  ]..sort((a, b) => (a['assetId'] as String).compareTo(b['assetId'] as String)),
  'markers': List<int>.of(s.markers),
  'keyframes': [
    for (final k in s.keyframes)
      {
        'channel': k.channel.name,
        'time': k.timeSeconds,
        'value': k.value,
        'interpolation': k.interpolation.name,
      },
  ],
  'playheadUs': s.playheadUs,
  'inPointUs': s.inPointUs,
  'outPointUs': s.outPointUs,
};

void main() {
  final projectPath = Platform.environment['P40_PROCESS_REOPEN_JSON'];
  final expectPath = Platform.environment['P40_PROCESS_REOPEN_EXPECT'];
  final corruptPath = Platform.environment['P40_PROCESS_REOPEN_CORRUPT_DIR'];
  final skip = projectPath == null || expectPath == null
      ? 'driven only by commercial_cold_reopen_process_harness_test Process.run'
      : false;

  test('process reopen child: fresh session restores disk project', () {
    // Fresh process: default session is the built-in demo, not the saved one.
    final fresh = DesktopWorkbenchSession();
    addTearDown(fresh.dispose);
    final expected = jsonDecode(
      File(expectPath!).readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(
      jsonEncode(snapshot(fresh)),
      isNot(jsonEncode(expected)),
      reason: 'fresh process must not already hold the saved project',
    );

    final raw = File(projectPath!).readAsStringSync();
    final map = jsonDecode(raw);
    expect(map, isA<Map>());
    expect(
      fresh.restoreProjectJson(Map<String, dynamic>.from(map as Map)),
      isTrue,
    );
    expect(jsonEncode(snapshot(fresh)), jsonEncode(expected));

    // Undo policy: project JSON carries no history; restore clears undo/redo.
    expect(fresh.canUndo, isFalse);
    expect(fresh.canRedo, isFalse);

    // Explicit content asserts (not only whole-snapshot equality).
    final mediaTypes = fresh.media.map((e) => e.type.name).toSet();
    expect(
      mediaTypes,
      containsAll(<String>['video', 'audio', 'image', 'prefab']),
    );
    expect(fresh.markers, isNotEmpty);
    expect(fresh.keyframes, isNotEmpty);
    expect(fresh.inPointUs, isNotNull);
    expect(fresh.outPointUs, isNotNull);
    expect(fresh.selected, isNotEmpty);
    expect(
      fresh.clips.any((c) => c.sourceInUs > 0),
      isTrue,
      reason: 'slip-relevant sourceInUs must survive reopen',
    );
  }, skip: skip);

  test('process reopen child: corrupt disk files are refused, state kept', () {
    if (corruptPath == null) {
      markTestSkipped('no P40_PROCESS_REOPEN_CORRUPT_DIR');
      return;
    }
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final good = jsonDecode(File(projectPath!).readAsStringSync()) as Map;
    expect(s.restoreProjectJson(Map<String, dynamic>.from(good)), isTrue);
    final before = jsonEncode(snapshot(s));

    final files =
        Directory(corruptPath)
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    expect(files.length, greaterThanOrEqualTo(5));
    for (final f in files) {
      Object? decoded;
      var parseFailed = false;
      try {
        decoded = jsonDecode(f.readAsStringSync());
      } on FormatException {
        parseFailed = true;
      }
      if (parseFailed) {
        // Caller-level contract: invalid JSON never reaches restore.
        expect(jsonEncode(snapshot(s)), before, reason: f.path);
        continue;
      }
      final ok = decoded is Map
          ? s.restoreProjectJson(Map<String, dynamic>.from(decoded))
          : false;
      expect(ok, isFalse, reason: 'corrupt accepted: ${f.path}');
      expect(
        jsonEncode(snapshot(s)),
        before,
        reason: 'state mutated: ${f.path}',
      );
    }
  }, skip: skip);
}
