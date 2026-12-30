import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import '../professional/project_fixture.dart';

// Group B: desktop linked Slip / Slide & locked-track hint calibration
// (R2, T1-T4). No dart:io.

var _ids = 0;

doc.ProjectDocument applyDoc(doc.ProjectDocument p, doc.EditOperation op) =>
    doc.applyEdit(p, op, nextVersion: (_) => '2', newId: () => 'gap-${_ids++}');

const v0 = '01a21091-0dd8-7f7c-8f4a-51eef9fa5ccd';
const a0 = 'gap-1';
const a1 = 'gap-3';
const a2 = 'gap-5';
const audioTrack = 'gap-0';

/// Three linked A/V pairs: video [v0 | vb | vc], audio [a0 | a1 | a2].
doc.ProjectDocument linkedThree() {
  _ids = 0;
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final st = Map<String, dynamic>.from(raw['assets'][0]['streams'][0] as Map)
    ..addAll({
      'id': 'audio-stream',
      'type': 'audio',
      'codec': 'aac',
      'profile': 'LC',
      'width': null,
      'height': null,
      'pixelFormat': null,
      'color': null,
      'nominalFrameRate': null,
      'sampleRate': 48000,
      'channels': 2,
      'channelLayout': 'stereo',
      'timeBase': doc.Q.of(1, 48000).toJson(),
    });
  (raw['assets'][0]['streams'] as List).add(st);
  var p = applyDoc(
    doc.ProjectDocument.fromJson(raw),
    doc.ExtractAudioClip(v0, 'audio-stream'),
  );
  p = applyDoc(p, doc.SplitClip(v0, doc.Q.of(1), 'vb'));
  return applyDoc(p, doc.SplitClip('vb', doc.Q.of(2), 'vc'));
}

DesktopWorkbenchSession linked() {
  final s = DesktopWorkbenchSession();
  s.professional.bindNleDocument(linkedThree());
  return s;
}

WorkbenchClip clip(DesktopWorkbenchSession s, String id) =>
    s.clips.firstWhere((c) => c.id == id);

String videoTrack(DesktopWorkbenchSession s) => clip(s, v0).trackId;

Map<String, dynamic> projectCopy(DesktopWorkbenchSession s) =>
    jsonDecode(jsonEncode(s.toProjectJson())) as Map<String, dynamic>;

String snapshot(DesktopWorkbenchSession s) => jsonEncode(s.toProjectJson());

Map<String, dynamic> clipJson(Map<String, dynamic> j, String id) =>
    (j['clips'] as List).cast<Map<String, dynamic>>().firstWhere(
      (c) => c['id'] == id,
    );

/// Rewrites session clip fields through the project JSON round trip.
void patchClips(
  DesktopWorkbenchSession s,
  Map<String, Map<String, Object?>> patches,
) {
  final j = projectCopy(s);
  patches.forEach((id, fields) => clipJson(j, id).addAll(fields));
  expect(s.restoreProjectJson(j), isTrue);
}

Map<String, dynamic> storedNle(DesktopWorkbenchSession s) =>
    s.professionalPanelPreview['nleDocument'] as Map<String, dynamic>;

List<Map<String, dynamic>> storedGroups(DesktopWorkbenchSession s) =>
    (storedNle(s)['linkGroups'] as List).cast<Map<String, dynamic>>();

void selectBoth(DesktopWorkbenchSession s, String a, String b) {
  s.selectClip(a);
  s.selectClip(b, additive: true);
}

String geom(DesktopWorkbenchSession s) => s.clips
    .map((c) => '${c.id}:${c.startUs}:${c.durationUs}:${c.sourceInUs}')
    .toList()
    .join('|');

/// Unlinked contiguous triple A|B|C on V1 plus one clip on a new audio track.
DesktopWorkbenchSession unlinked() {
  final s = DesktopWorkbenchSession();
  s.putMedia(
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'gbdls-plain',
        sourceHash: 'd' * 64,
        uri: 'plain.mp4',
        durationUs: 20000000,
      ),
      name: 'plain.mp4',
      type: MediaBinType.video,
    ),
  );
  s.selectAll();
  s.deleteSelected();
  for (final (label, at) in [('A', 0), ('B', 2000000), ('C', 4000000)]) {
    s.scrubTo(at);
    s.insertClip(
      assetId: 'gbdls-plain',
      label: label,
      trackId: 'V1',
      durationUs: 2000000,
    );
  }
  s.addTrack('A');
  final audio = s.tracks.firstWhere((t) => t.id.startsWith('A')).id;
  s.scrubTo(0);
  s.insertClip(
    assetId: 'gbdls-plain',
    label: 'X',
    trackId: audio,
    durationUs: 2000000,
  );
  return s;
}

WorkbenchClip byLabel(DesktopWorkbenchSession s, String label) =>
    s.clips.firstWhere((c) => c.label == label);

String audioTrackOf(DesktopWorkbenchSession s) => byLabel(s, 'X').trackId;

void main() {
  group('T1 desktop slip moves linked partners', () {
    test('single video slip shifts linked audio forward then backward', () {
      final s = linked();
      addTearDown(s.dispose);
      s.selectClip(v0);
      final depth = s.undoDepth;
      s.slipSelected(sourceDeltaUs: 100000);
      expect(s.editMessage, '滑移 Slip：源窗口偏移 100000µs（时间线位置不变）');
      expect(clip(s, v0).sourceInUs, 100000);
      expect(clip(s, a0).sourceInUs, 100000);
      expect(clip(s, 'vb').sourceInUs, 1000000);
      expect(clip(s, a1).sourceInUs, 1000000);
      expect(clip(s, 'vc').sourceInUs, 2000000);
      expect(clip(s, a2).sourceInUs, 2000000);
      expect(s.undoDepth, depth + 1);

      s.slipSelected(sourceDeltaUs: -100000);
      expect(clip(s, v0).sourceInUs, 0);
      expect(clip(s, a0).sourceInUs, 0);
    });

    test('selecting both members shifts once; undo/redo is one step', () {
      final s = linked();
      addTearDown(s.dispose);
      selectBoth(s, v0, a0);
      final depth = s.undoDepth;
      s.slipSelected(sourceDeltaUs: 100000);
      expect(clip(s, v0).sourceInUs, 100000);
      expect(clip(s, a0).sourceInUs, 100000);
      expect(s.undoDepth, depth + 1);
      final after = geom(s);
      s.undo();
      expect(clip(s, v0).sourceInUs, 0);
      expect(clip(s, a0).sourceInUs, 0);
      expect(s.undoDepth, depth);
      s.redo();
      expect(geom(s), after);
    });

    test('non-1x partner keeps the same source offset', () {
      final s = linked();
      addTearDown(s.dispose);
      patchClips(s, {
        a0: {'rate': 2.0},
      });
      expect(clip(s, a0).rate, 2.0);
      s.selectClip(v0);
      s.slipSelected(sourceDeltaUs: 100000);
      expect(s.editMessage, contains('滑移 Slip'));
      expect(clip(s, v0).sourceInUs, 100000);
      expect(clip(s, a0).sourceInUs, 100000);
    });
  });

  group('T2 desktop slide moves linked partner triplets', () {
    test('forward and backward slide move audio triplet; nle stays readable', () {
      final s = linked();
      addTearDown(s.dispose);
      s.selectClip('vb');
      final depth = s.undoDepth;
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动 Slide：中段时间线偏移 100000µs（源窗口不变）');
      expect(clip(s, v0).durationUs, 1100000);
      expect(clip(s, 'vb').startUs, 1100000);
      expect(clip(s, 'vc').startUs, 2100000);
      expect(clip(s, 'vc').sourceInUs, 2100000);
      expect(clip(s, a0).durationUs, 1100000);
      expect(clip(s, a1).startUs, 1100000);
      expect(clip(s, a2).startUs, 2100000);
      expect(clip(s, a2).durationUs, 900000);
      expect(clip(s, a2).sourceInUs, 2100000);
      expect(s.undoDepth, depth + 1);
      expect(() => s.professional.nleDocument, returnsNormally);
      s.professional.setMode(ProfessionalEditMode.slip);
      s.professional.stepProfessional(1);
      expect(s.editMessage, isNot(contains('LINK_OFFSET_MISMATCH')));

      s.undo(); // undo the professional step
      s.undo(); // undo the desktop slide
      expect(clip(s, a1).startUs, 1000000);
      expect(clip(s, 'vb').startUs, 1000000);
      s.redo();
      expect(clip(s, a1).startUs, 1100000);
      expect(clip(s, 'vb').startUs, 1100000);

      s.selectClip('vb');
      s.slideSelected(timelineDeltaUs: -200000);
      expect(s.editMessage, contains('滑动 Slide'));
      expect(clip(s, 'vb').startUs, 900000);
      expect(clip(s, a1).startUs, 900000);
      expect(clip(s, a0).durationUs, 900000);
      expect(clip(s, a2).startUs, 1900000);
      expect(clip(s, a2).sourceInUs, 1900000);
      expect(() => s.professional.nleDocument, returnsNormally);
    });

    test('right partner sourceIn follows its own rate', () {
      final s = linked();
      addTearDown(s.dispose);
      patchClips(s, {
        a2: {'rate': 0.5},
      });
      s.selectClip('vb');
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, contains('滑动 Slide'));
      expect(clip(s, 'vc').sourceInUs, 2100000);
      expect(clip(s, a2).sourceInUs, 2050000);
      expect(() => s.professional.nleDocument, returnsNormally);
    });

    test('undo after linked slide restores every clip in one step', () {
      final s = linked();
      addTearDown(s.dispose);
      final before = geom(s);
      s.selectClip('vb');
      s.slideSelected(timelineDeltaUs: 100000);
      expect(geom(s), isNot(before));
      s.undo();
      expect(geom(s), before);
    });
  });

  group('T3 atomic refusals', () {
    void expectUnchanged(DesktopWorkbenchSession s, String before, int depth) {
      expect(snapshot(s), before);
      expect(s.undoDepth, depth);
    }

    test('slip: partner track locked', () {
      final s = linked();
      addTearDown(s.dispose);
      s.setTrack(audioTrack, locked: true);
      s.selectClip(v0);
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slipSelected(sourceDeltaUs: 100000);
      expect(s.editMessage, '滑移拒绝：链接伙伴所在轨道已锁定');
      expectUnchanged(s, before, depth);
    });

    test('slip: mixed selection of video and its locked linked audio', () {
      final s = linked();
      addTearDown(s.dispose);
      s.setTrack(audioTrack, locked: true);
      selectBoth(s, v0, a0);
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slipSelected(sourceDeltaUs: 100000);
      expect(s.editMessage, '滑移拒绝：链接伙伴所在轨道已锁定');
      expectUnchanged(s, before, depth);
    });

    test('slip: partner source in point out of bounds', () {
      final s = linked();
      addTearDown(s.dispose);
      s.selectClip(v0);
      s.slipSelected(sourceDeltaUs: 100000);
      patchClips(s, {
        a0: {'sourceInUs': 0},
      });
      s.selectClip(v0);
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slipSelected(sourceDeltaUs: -100000);
      expect(s.editMessage, '滑移拒绝：链接伙伴源入点越界');
      expectUnchanged(s, before, depth);
    });

    test('slip: missing partner', () {
      final s = linked();
      addTearDown(s.dispose);
      s.selectClip(a0);
      s.deleteSelected();
      expect(s.clips.any((c) => c.id == a0), isFalse);
      s.selectClip(v0);
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slipSelected(sourceDeltaUs: 100000);
      expect(s.editMessage, '滑移拒绝：链接伙伴缺失');
      expectUnchanged(s, before, depth);
    });

    test('slide: partner track locked', () {
      final s = linked();
      addTearDown(s.dispose);
      s.setTrack(audioTrack, locked: true);
      s.selectClip('vb');
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动拒绝：链接伙伴所在轨道已锁定');
      expectUnchanged(s, before, depth);
    });

    test('slide: mixed selection of video and its locked linked audio', () {
      final s = linked();
      addTearDown(s.dispose);
      s.setTrack(audioTrack, locked: true);
      selectBoth(s, 'vb', a1);
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动拒绝：链接伙伴所在轨道已锁定');
      expectUnchanged(s, before, depth);
    });

    test('slide: J/L offset leaves partner neighbours non-adjacent', () {
      final s = linked();
      addTearDown(s.dispose);
      expect(s.editClip(a1, startUs: 1100000, endUs: 2000000), isTrue);
      s.selectClip('vb');
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slideSelected(timelineDeltaUs: 50000);
      expect(s.editMessage, '滑动拒绝：链接伙伴左右片段必须与其紧邻');
      expectUnchanged(s, before, depth);
    });

    test('slide: mid unlinked but left/right neighbours linked', () {
      final s = linked();
      addTearDown(s.dispose);
      storedGroups(s).removeWhere((g) => g['id'] == 'gap-4');
      for (final t in (storedNle(s)['sequences'] as List)[0]['tracks'] as List) {
        for (final c in t['items'] as List) {
          if (c['id'] == 'vb' || c['id'] == a1) c['linkGroupId'] = null;
        }
      }
      s.selectClip('vb');
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动拒绝：链接伙伴左右片段必须与其紧邻');
      expectUnchanged(s, before, depth);
    });

    test('slide: partner right duration shortage', () {
      final s = linked();
      addTearDown(s.dispose);
      expect(s.editClip(a2, endUs: 2050000), isTrue);
      expect(clip(s, a2).durationUs, 50000);
      s.selectClip('vb');
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动拒绝：链接伙伴右侧片段不足以让出时间');
      expectUnchanged(s, before, depth);
    });

    test('slide: partner left duration shortage', () {
      final s = linked();
      addTearDown(s.dispose);
      patchClips(s, {
        a0: {'durationUs': 50000},
        a1: {'startUs': 50000, 'durationUs': 1000000},
        a2: {'startUs': 1050000},
      });
      s.selectClip('vb');
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slideSelected(timelineDeltaUs: -100000);
      expect(s.editMessage, '滑动拒绝：链接伙伴左侧片段不足以让出时间');
      expectUnchanged(s, before, depth);
    });

    test('slide: partner right source in point insufficient', () {
      final s = linked();
      addTearDown(s.dispose);
      patchClips(s, {
        a2: {'sourceInUs': 0},
      });
      s.selectClip('vb');
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slideSelected(timelineDeltaUs: -100000);
      expect(s.editMessage, '滑动拒绝：链接伙伴右侧源入点不足');
      expectUnchanged(s, before, depth);
    });

    test('slide: missing partner', () {
      final s = linked();
      addTearDown(s.dispose);
      s.selectClip(a2);
      s.deleteSelected();
      s.selectClip('vb');
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动拒绝：链接伙伴缺失');
      expectUnchanged(s, before, depth);
    });
  });

  group('T4 locked hints and unlinked zero regression', () {
    test('non-partner mixed locked selection slips and appends suffix', () {
      final s = unlinked();
      addTearDown(s.dispose);
      final b = byLabel(s, 'B');
      patchClips(s, {
        b.id: {'sourceInUs': 500000},
      });
      s.setTrack(audioTrackOf(s), locked: true);
      selectBoth(s, b.id, byLabel(s, 'X').id);
      final xBefore = byLabel(s, 'X').sourceInUs;
      s.slipSelected(sourceDeltaUs: 100000);
      expect(
        s.editMessage,
        '滑移 Slip：源窗口偏移 100000µs（时间线位置不变）（已跳过锁定轨道上的片段）',
      );
      expect(byLabel(s, 'B').sourceInUs, 600000);
      expect(byLabel(s, 'X').sourceInUs, xBefore);
    });

    test('non-partner mixed locked selection slides and appends suffix', () {
      final s = unlinked();
      addTearDown(s.dispose);
      final b = byLabel(s, 'B');
      s.setTrack(audioTrackOf(s), locked: true);
      selectBoth(s, b.id, byLabel(s, 'X').id);
      s.slideSelected(timelineDeltaUs: 100000);
      expect(
        s.editMessage,
        '滑动 Slide：中段时间线偏移 100000µs（源窗口不变）（已跳过锁定轨道上的片段）',
      );
      expect(byLabel(s, 'B').startUs, b.startUs + 100000);
      expect(byLabel(s, 'X').startUs, 0);
    });

    test('linked slip with non-partner locked clip appends suffix', () {
      final s = linked();
      addTearDown(s.dispose);
      s.addTrack('A');
      final extra = s.tracks
          .where((t) => t.id != audioTrack && t.id != videoTrack(s))
          .first
          .id;
      s.scrubTo(0);
      s.insertClip(label: 'L', trackId: extra, durationUs: 1000000);
      final l = byLabel(s, 'L');
      s.setTrack(extra, locked: true);
      selectBoth(s, v0, l.id);
      s.slipSelected(sourceDeltaUs: 100000);
      expect(
        s.editMessage,
        '滑移 Slip：源窗口偏移 100000µs（时间线位置不变）（已跳过锁定轨道上的片段）',
      );
      expect(clip(s, v0).sourceInUs, 100000);
      expect(clip(s, a0).sourceInUs, 100000);
      expect(clip(s, l.id).sourceInUs, 0);
    });

    test('all-locked selection reports locked reason', () {
      final s = unlinked();
      addTearDown(s.dispose);
      s.setTrack('V1', locked: true);
      s.selectClip(byLabel(s, 'B').id);
      final before = snapshot(s);
      final depth = s.undoDepth;
      s.slipSelected(sourceDeltaUs: 100000);
      expect(s.editMessage, '滑移拒绝：选中片段所在轨道已锁定');
      expect(snapshot(s), before);
      expect(s.undoDepth, depth);
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动拒绝：选中片段所在轨道已锁定');
      expect(snapshot(s), before);
      expect(s.undoDepth, depth);
    });

    test('unlinked slip/slide messages and edits are unchanged', () {
      final s = unlinked();
      addTearDown(s.dispose);
      final b = byLabel(s, 'B');
      s.selectClip(b.id);
      s.slipSelected(sourceDeltaUs: 100000);
      expect(s.editMessage, '滑移 Slip：源窗口偏移 100000µs（时间线位置不变）');
      expect(byLabel(s, 'B').sourceInUs, 100000);
      s.slipSelected(sourceDeltaUs: -200000);
      expect(s.editMessage, '滑移拒绝：无可用选中片段或源入点越界');
      expect(byLabel(s, 'B').sourceInUs, 100000);

      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动 Slide：中段时间线偏移 100000µs（源窗口不变）');
      expect(byLabel(s, 'B').startUs, b.startUs + 100000);
      expect(byLabel(s, 'A').durationUs, 2100000);
      expect(byLabel(s, 'C').sourceInUs, 100000);
      expect(byLabel(s, 'X').startUs, 0);
    });

    test('empty selection and multi-select slide keep original refusals', () {
      final s = unlinked();
      addTearDown(s.dispose);
      s.clearSelection();
      final depth = s.undoDepth;
      s.slipSelected(sourceDeltaUs: 100000);
      expect(s.editMessage, '滑移拒绝：无可用选中片段或源入点越界');
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动拒绝：请单选一个未锁定片段');
      selectBoth(s, byLabel(s, 'A').id, byLabel(s, 'B').id);
      s.slideSelected(timelineDeltaUs: 100000);
      expect(s.editMessage, '滑动拒绝：请单选一个未锁定片段');
      expect(s.undoDepth, depth);
    });
  });
}
