import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import '../professional/project_fixture.dart';

// Group B: professional linked Slip / Roll / Slide (T6) and desktop
// slideSelected right sourceInUs fix (T7). No dart:io.

var _ids = 0;

doc.ProjectDocument applyDoc(doc.ProjectDocument p, doc.EditOperation op) =>
    doc.applyEdit(p, op, nextVersion: (_) => '2', newId: () => 'gap-${_ids++}');

const v0 = '01a21091-0dd8-7f7c-8f4a-51eef9fa5ccd';
const a0 = 'gap-1';
const a1 = 'gap-3';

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

Map clipOf(doc.ProjectDocument p, String id) {
  for (final t in p.toJson()['sequences'][0]['tracks'] as List) {
    for (final c in t['items'] as List) {
      if (c['id'] == id) return c as Map;
    }
  }
  throw StateError(id);
}

doc.Q q(Object? v) => doc.Q.fromJson(Map<String, dynamic>.from(v as Map));

doc.Q srcStart(doc.ProjectDocument p, String id) =>
    q(clipOf(p, id)['sourceRange']['start']);

doc.Q tlStart(doc.ProjectDocument p, String id) =>
    q(clipOf(p, id)['timelineRange']['start']);

doc.Q tlDur(doc.ProjectDocument p, String id) =>
    q(clipOf(p, id)['timelineRange']['duration']);

void main() {
  group('T6 professional stepProfessional on linked pairs', () {
    test('slip moves linked audio source with video; one undo restores', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      c.bindNleDocument(linkedThree());
      final before = c.nleDocument.canonicalJson;
      s.selectClip(v0);
      c.setMode(ProfessionalEditMode.slip);
      c.stepProfessional(1);
      expect(s.editMessage, contains('已执行'));
      final after = c.nleDocument;
      final frame = c.sequenceFrameDelta(1);
      expect(srcStart(after, v0), frame);
      expect(srcStart(after, a0), frame);
      s.undo();
      expect(c.nleDocument.canonicalJson, before);
    });

    test('roll moves linked audio cut with video; one undo restores', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      c.bindNleDocument(linkedThree());
      final before = c.nleDocument.canonicalJson;
      s.selectClip(v0);
      c.setMode(ProfessionalEditMode.roll);
      c.stepProfessional(1);
      expect(s.editMessage, contains('已执行'));
      final after = c.nleDocument;
      final frame = c.sequenceFrameDelta(1);
      expect(tlDur(after, v0), doc.Q.of(1) + frame);
      expect(tlDur(after, a0), doc.Q.of(1) + frame);
      expect(tlStart(after, 'vb'), doc.Q.of(1) + frame);
      expect(tlStart(after, a1), doc.Q.of(1) + frame);
      s.undo();
      expect(c.nleDocument.canonicalJson, before);
    });

    test('slide moves linked audio with video; one undo restores', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      c.bindNleDocument(linkedThree());
      final before = c.nleDocument.canonicalJson;
      s.selectClip('vb');
      c.setMode(ProfessionalEditMode.slide);
      c.stepProfessional(1);
      expect(s.editMessage, contains('已执行'));
      final after = c.nleDocument;
      final frame = c.sequenceFrameDelta(1);
      expect(tlStart(after, 'vb'), doc.Q.of(1) + frame);
      expect(tlStart(after, a1), doc.Q.of(1) + frame);
      expect(tlDur(after, a0), doc.Q.of(1) + frame);
      s.undo();
      expect(c.nleDocument.canonicalJson, before);
    });

    test('allowDesyncForTrim passes includeLinks false: roll refused under preserve', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      c.bindNleDocument(linkedThree());
      final before = c.nleDocument.canonicalJson;
      c.setAllowDesyncForTrim(true);
      s.selectClip(v0);
      c.setMode(ProfessionalEditMode.roll);
      c.stepProfessional(1);
      expect(s.editMessage, contains('LINK_OFFSET_MISMATCH'));
      expect(c.nleDocument.canonicalJson, before);
      c.setAllowDesyncForTrim(false);
      c.stepProfessional(1);
      expect(s.editMessage, contains('已执行'));
      expect(tlDur(c.nleDocument, a0), doc.Q.of(1) + c.sequenceFrameDelta(1));
    });

    test('allowDesyncForTrim slip edits only the video clip', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      final raw = linkedThree().toJson();
      for (final g in raw['linkGroups'] as List) {
        g['syncPolicy'] = 'allowOutOfSync';
      }
      c.bindNleDocument(doc.ProjectDocument.fromJson(raw));
      c.setAllowDesyncForTrim(true);
      s.selectClip(v0);
      c.setMode(ProfessionalEditMode.slip);
      c.stepProfessional(1);
      expect(s.editMessage, contains('已执行'));
      final frame = c.sequenceFrameDelta(1);
      expect(srcStart(c.nleDocument, v0), frame);
      expect(srcStart(c.nleDocument, a0), doc.Q.of(0));
    });
  });

  group('T6 commitProfessionalEdgeDrag on linked pairs', () {
    test('slip drag moves linked audio source; one undo restores', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      c.bindNleDocument(linkedThree());
      final before = c.nleDocument.canonicalJson;
      s.selectClip(v0);
      c.setMode(ProfessionalEditMode.slip);
      expect(
        c.commitProfessionalEdgeDrag(
          clipId: v0,
          side: 'right',
          deltaUs: 100000,
        ),
        isTrue,
      );
      expect(s.editMessage, contains('已执行'));
      expect(srcStart(c.nleDocument, v0), doc.Q.of(1, 10));
      expect(srcStart(c.nleDocument, a0), doc.Q.of(1, 10));
      s.undo();
      expect(c.nleDocument.canonicalJson, before);
    });

    test('roll drag on out and in edges moves linked audio cut', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final c = s.professional;
      c.bindNleDocument(linkedThree());
      final before = c.nleDocument.canonicalJson;
      s.selectClip(v0);
      c.setMode(ProfessionalEditMode.roll);
      c.commitProfessionalEdgeDrag(clipId: v0, side: 'right', deltaUs: 100000);
      expect(s.editMessage, contains('已执行'));
      expect(tlDur(c.nleDocument, a0), doc.Q.of(11, 10));
      expect(tlStart(c.nleDocument, a1), doc.Q.of(11, 10));
      s.undo();
      expect(c.nleDocument.canonicalJson, before);

      s.selectClip('vb');
      c.commitProfessionalEdgeDrag(clipId: 'vb', side: 'left', deltaUs: 100000);
      expect(s.editMessage, contains('已执行'));
      expect(tlDur(c.nleDocument, a0), doc.Q.of(11, 10));
      expect(srcStart(c.nleDocument, a1), doc.Q.of(11, 10));
      s.undo();
      expect(c.nleDocument.canonicalJson, before);
    });

    test(
      'slide drag moves linked audio; desync toggle refuses preserve roll',
      () {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        final c = s.professional;
        c.bindNleDocument(linkedThree());
        final before = c.nleDocument.canonicalJson;
        s.selectClip('vb');
        c.setMode(ProfessionalEditMode.slide);
        c.commitProfessionalEdgeDrag(
          clipId: 'vb',
          side: 'right',
          deltaUs: 100000,
        );
        expect(s.editMessage, contains('已执行'));
        expect(tlStart(c.nleDocument, 'vb'), doc.Q.of(11, 10));
        expect(tlStart(c.nleDocument, a1), doc.Q.of(11, 10));
        s.undo();
        expect(c.nleDocument.canonicalJson, before);

        c.setAllowDesyncForTrim(true);
        s.selectClip(v0);
        c.setMode(ProfessionalEditMode.roll);
        c.commitProfessionalEdgeDrag(
          clipId: v0,
          side: 'right',
          deltaUs: 100000,
        );
        expect(s.editMessage, contains('LINK_OFFSET_MISMATCH'));
        expect(c.nleDocument.canonicalJson, before);
      },
    );
  });

  group('T7 desktop slideSelected right sourceInUs', () {
    DesktopWorkbenchSession triple() {
      final s = DesktopWorkbenchSession();
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'gbls-slide',
            sourceHash: 'c' * 64,
            uri: 'slide.mp4',
            durationUs: 20000000,
          ),
          name: 'slide.mp4',
          type: MediaBinType.video,
        ),
      );
      s.selectAll();
      s.deleteSelected();
      for (final (label, at) in [('A', 0), ('B', 2000000), ('C', 4000000)]) {
        s.scrubTo(at);
        s.insertClip(
          assetId: 'gbls-slide',
          label: label,
          trackId: 'V1',
          durationUs: 2000000,
        );
      }
      return s;
    }

    WorkbenchClip byLabel(DesktopWorkbenchSession s, String label) =>
        s.clips.firstWhere((c) => c.label == label);

    test('forward slide advances right sourceInUs and rebuilt sourceRange', () {
      final s = triple();
      addTearDown(s.dispose);
      final right = byLabel(s, 'C');
      s.selectClip(byLabel(s, 'B').id);
      s.slideSelected(timelineDeltaUs: 500000);
      expect(s.editMessage, contains('滑动 Slide'));
      final moved = byLabel(s, 'C');
      expect(moved.startUs, right.startUs + 500000);
      expect(moved.sourceInUs, right.sourceInUs + 500000);
      expect(
        srcStart(s.professional.nleDocument, moved.id),
        doc.Q.of(moved.sourceInUs, 1000000),
      );
      s.undo();
      expect(byLabel(s, 'C').sourceInUs, right.sourceInUs);
    });

    test('non-1x right rate scales source delta; backward beyond 0 refused without undo', () {
      final s = triple();
      addTearDown(s.dispose);
      s.selectClip(byLabel(s, 'C').id);
      s.rateStretchSelected(2.0);
      final right = byLabel(s, 'C');
      expect(right.rate, 2.0);
      expect(right.sourceInUs, 0);
      // Keep adjacency: rate stretch shrinks C in place.
      expect(right.startUs, byLabel(s, 'B').endUs);

      s.selectClip(byLabel(s, 'B').id);
      s.slideSelected(timelineDeltaUs: 200000);
      expect(s.editMessage, contains('滑动 Slide'));
      expect(byLabel(s, 'C').sourceInUs, 400000);
      expect(
        srcStart(s.professional.nleDocument, right.id),
        doc.Q.of(400000, 1000000),
      );

      s.slideSelected(timelineDeltaUs: -200000);
      expect(byLabel(s, 'C').sourceInUs, 0);

      final snapshot = jsonEncode(s.toProjectJson());
      s.slideSelected(timelineDeltaUs: -100000);
      expect(s.editMessage, '滑动拒绝：右侧片段源入点不足');
      expect(jsonEncode(s.toProjectJson()), snapshot);
      s.undo();
      // The refused slide did not push undo: one undo returns to pre-backward.
      expect(byLabel(s, 'C').sourceInUs, 400000);
    });
  });
}
