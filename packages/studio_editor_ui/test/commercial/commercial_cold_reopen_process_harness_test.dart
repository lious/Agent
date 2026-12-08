import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

/// ADR 0590 — cloud process-boundary reopen harness.
///
/// Label: `covered_cloud_process_reopen`.
/// Simulates a process boundary by writing project JSON to disk, disposing the
/// in-memory [DesktopWorkbenchSession], and restoring it in a **new OS process**
/// (`flutter test` child running `process_reopen_probe_child_test.dart`).
///
/// Honesty: this is NOT an OS-level cold start / desktop app relaunch and NOT
/// 真机. reviewClaimed=false; acceptancePolicy.markColdReopenComplete=false.
/// GAP-reopen-not-cold stays open.
const coldReopenLabel = 'covered_cloud_process_reopen';
const reviewClaimed = false;
const osColdStartClaimed = false;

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

void putMedia(DesktopWorkbenchSession s, String id, MediaBinType type) {
  final ext = switch (type) {
    MediaBinType.video => 'mp4',
    MediaBinType.audio => 'wav',
    MediaBinType.image => 'png',
    MediaBinType.prefab => 'json',
  };
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: id,
        sourceHash: '7' * 64,
        uri: 'fixture-$id.$ext',
        durationUs: 4000000,
      ),
      name: 'fixture-$id.$ext',
      type: type,
    ),
  );
}

/// Build a project with slip/slide edits, marks, markers, keyframes,
/// selection, and multi-type media. Returns the source-in of the slipped clip.
DesktopWorkbenchSession buildEditedProject() {
  final s = DesktopWorkbenchSession();
  putMedia(s, 'p40-0590-video', MediaBinType.video);
  putMedia(s, 'p40-0590-audio', MediaBinType.audio);
  putMedia(s, 'p40-0590-image', MediaBinType.image);
  putMedia(s, 'p40-0590-prefab', MediaBinType.prefab);

  // Two splits on V1 clip-v1 (0..4s) → three abutting clips for slide.
  s.selectClip('clip-v1');
  s.scrubTo(1000000);
  s.splitAtPlayhead();
  final right1 = s.clips
      .where((c) => c.trackId == 'V1' && c.startUs == 1000000)
      .single;
  s.selectClip(right1.id);
  s.scrubTo(2500000);
  s.splitAtPlayhead();
  final mid = s.clips
      .where((c) => c.trackId == 'V1' && c.startUs == 1000000)
      .single;

  // Slide middle +0.2s (extends left, shortens right).
  s.selectClip(mid.id);
  s.slideSelected(timelineDeltaUs: 200000);
  expect(s.editMessage, contains('滑动 Slide'), reason: s.editMessage);
  // Slip middle source window +0.3s.
  s.selectClip(mid.id);
  s.slipSelected(sourceDeltaUs: 300000);
  expect(s.editMessage, contains('滑移 Slip'), reason: s.editMessage);

  // In/out marks via official shortcut path.
  s.scrubTo(500000);
  s.handleShortcut(DesktopShortcutId.markIn);
  s.scrubTo(3000000);
  s.handleShortcut(DesktopShortcutId.markOut);

  // Markers at two playheads.
  s.scrubTo(1500000);
  s.toggleMarker();
  s.scrubTo(2700000);
  s.toggleMarker();

  // Keyframes.
  s.scrubTo(1000000);
  s.setKeyframe(AdmittedKeyframeChannel.opacity, 0.5);
  s.scrubTo(2000000);
  s.setKeyframe(AdmittedKeyframeChannel.gain, -3.0);

  // Selection: single mid clip.
  s.selectClip(mid.id);
  // Track state.
  s.setTrack('A1', muted: true);
  s.scrubTo(1800000);
  return s;
}

List<Map<String, dynamic>> corruptVariants(Map<String, dynamic> good) {
  Map<String, dynamic> clone() =>
      jsonDecode(jsonEncode(good)) as Map<String, dynamic>;
  final out = <Map<String, dynamic>>[];
  out.add(clone()..remove('clips'));
  out.add(clone()..['clips'] = 'not-a-list');
  out.add(clone()..remove('tracks'));
  out.add(clone()..remove('playheadUs'));
  out.add(clone()..remove('prefabSeq'));
  {
    final m = clone();
    (m['clips'] as List).first['startUs'] = -1;
    out.add(m);
  }
  {
    final m = clone();
    (m['clips'] as List).first['durationUs'] = 0;
    out.add(m);
  }
  {
    final m = clone();
    (m['clips'] as List).first['sourceInUs'] = -5;
    out.add(m);
  }
  {
    final m = clone();
    final clips = m['clips'] as List;
    clips.add(jsonDecode(jsonEncode(clips.first)));
    out.add(m); // duplicate clip id
  }
  out.add(clone()..['inPointUs'] = -1);
  out.add(clone()..['markers'] = [-10]);
  out.add(clone()..['previewStrength'] = 5);
  out.add(clone()..['proxyMode'] = 'no-such-mode');
  {
    final m = clone();
    m['keyframes'] = [
      {'channel': 'opacity', 'time': 0, 'value': 1, 'interpolation': 'bogus'},
    ];
    out.add(m);
  }
  return out;
}

void main() {
  test('ADR 0590 honesty labels', () {
    expect(coldReopenLabel, 'covered_cloud_process_reopen');
    expect(reviewClaimed, isFalse);
    expect(osColdStartClaimed, isFalse);
  });

  test('in-process disk round-trip: clips/marks/markers/keyframes/selection', () {
    final s = buildEditedProject();
    final dir = Directory.systemTemp.createTempSync('p40-0590-inproc-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    expect(s.canUndo, isTrue, reason: 'edits must have pushed undo');
    final before = jsonEncode(snapshot(s));
    final f = File('${dir.path}/project.json')
      ..writeAsStringSync(jsonEncode(s.toProjectJson()));
    s.dispose();

    final fresh = DesktopWorkbenchSession();
    addTearDown(fresh.dispose);
    expect(
      fresh.restoreProjectJson(
        Map<String, dynamic>.from(jsonDecode(f.readAsStringSync()) as Map),
      ),
      isTrue,
    );
    expect(jsonEncode(snapshot(fresh)), before);
    // Undo policy: history is not serialized; restore clears it (intentional).
    expect(fresh.canUndo, isFalse);
    expect(fresh.canRedo, isFalse);
    final mid = fresh.clips.singleWhere((c) => c.id == 'clip-v1-r');
    expect(mid.startUs, 1200000, reason: 'slide +0.2s from 1.0s');
    expect(mid.durationUs, 1500000);
    expect(mid.sourceInUs, 1300000, reason: 'split source 1.0s + slip 0.3s');
    expect(fresh.selected.single.id, 'clip-v1-r');
    expect(fresh.inPointUs, 500000);
    expect(fresh.outPointUs, 3000000);
    expect(fresh.markers, [1500000, 2700000]);
    expect(fresh.keyframes.length, 2);
    expect(fresh.tracks.singleWhere((t) => t.id == 'A1').muted, isTrue);
  });

  test('in-process corrupt project JSON refused; existing state kept', () {
    final s = buildEditedProject();
    addTearDown(s.dispose);
    final good = s.toProjectJson();
    final before = jsonEncode(snapshot(s));
    for (final bad in corruptVariants(good)) {
      expect(
        s.restoreProjectJson(bad),
        isFalse,
        reason: jsonEncode(bad).substring(0, 80),
      );
      expect(jsonEncode(snapshot(s)), before);
    }
    // Truncated / syntactically invalid file text.
    final dir = Directory.systemTemp.createTempSync('p40-0590-trunc-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final text = jsonEncode(good);
    final trunc = File('${dir.path}/trunc.json')
      ..writeAsStringSync(text.substring(0, text.length ~/ 2));
    expect(() => jsonDecode(trunc.readAsStringSync()), throwsFormatException);
    final notObj = File('${dir.path}/array.json')..writeAsStringSync('[1,2,3]');
    expect(jsonDecode(notObj.readAsStringSync()), isNot(isA<Map>()));
    // Missing file.
    expect(File('${dir.path}/missing.json').existsSync(), isFalse);
    expect(jsonEncode(snapshot(s)), before);
  });

  test(
    'separate OS process reopen from disk (covered_cloud_process_reopen ≠ cold OS)',
    () async {
      final s = buildEditedProject();
      final dir = Directory.systemTemp.createTempSync('p40-0590-proc-');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final projectPath = '${dir.path}/project.json';
      final expectPath = '${dir.path}/expected.json';
      File(projectPath).writeAsStringSync(jsonEncode(s.toProjectJson()));
      File(expectPath).writeAsStringSync(jsonEncode(snapshot(s)));
      expect(s.canUndo, isTrue);
      s.dispose();

      final corruptDir = Directory('${dir.path}/corrupt')..createSync();
      final good = jsonDecode(
        File(projectPath).readAsStringSync(),
      ) as Map<String, dynamic>;
      var i = 0;
      for (final bad in corruptVariants(good)) {
        File('${corruptDir.path}/bad-${i++}.json')
            .writeAsStringSync(jsonEncode(bad));
      }
      final text = jsonEncode(good);
      File('${corruptDir.path}/bad-truncated.json')
          .writeAsStringSync(text.substring(0, text.length ~/ 2));

      final flutterRoot = Platform.environment['FLUTTER_ROOT'];
      final flutterBin = flutterRoot != null
          ? '$flutterRoot/bin/flutter'
          : 'flutter';
      final proc = await Process.run(
        flutterBin,
        [
          'test',
          'test/commercial/process_reopen_probe_child_test.dart',
          '--reporter',
          'compact',
        ],
        workingDirectory: Directory.current.path,
        environment: {
          ...Platform.environment,
          'P40_PROCESS_REOPEN_JSON': projectPath,
          'P40_PROCESS_REOPEN_EXPECT': expectPath,
          'P40_PROCESS_REOPEN_CORRUPT_DIR': corruptDir.path,
        },
      );
      expect(
        proc.exitCode,
        0,
        reason: 'stderr=${proc.stderr}\nstdout=${proc.stdout}',
      );
      expect('${proc.stdout}', contains('+2'));
    },
    skip: !Platform.isLinux
        ? 'separate-process flutter harness is Linux-only'
        : false,
  );
}
