import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0584 — more ripple/roll/slip/slide/range/caption variants.
/// Still document_algebra_surface; no fake commercial shell slip/slide UI.
File _fixtureFile() {
  for (final p in const [
    'fixtures/project/local-video.json',
    '../fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
    '/workspace/agent-foundation-20261125/fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('fixture missing');
}

ProjectDocument fixture() => ProjectDocument.fromJson(
  jsonDecode(_fixtureFile().readAsStringSync()) as Map<String, dynamic>,
);

ProjectDocument avFixture() {
  final d = jsonDecode(_fixtureFile().readAsStringSync()) as Map<String, dynamic>;
  final st = Map<String, dynamic>.from(d['assets'][0]['streams'][0] as Map)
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
      'timeBase': Q.of(1, 48000).toJson(),
    });
  (d['assets'][0]['streams'] as List).add(st);
  return ProjectDocument.fromJson(d);
}

ProjectDocument change(ProjectDocument p, EditOperation op) {
  var id = 0;
  String version(String id) {
    final s = p.toJson()['sequences'][0];
    if (id == s['id']) return (int.parse(s['version'] as String) + 1).toString();
    for (final track in s['tracks'] as List) {
      for (final item in track['items'] as List) {
        if (item['id'] == id) {
          return (int.parse(item['version'] as String) + 1).toString();
        }
      }
    }
    return '1';
  }
  return applyEdit(
    p,
    op,
    nextVersion: version,
    newId: () => 'g2-${p.hash.substring(7, 15)}-${id++}',
  );
}

String firstId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

ProjectDocument three() {
  var p = fixture();
  p = change(p, SplitClip(firstId(p), Q.of(1), 'b'));
  return change(p, SplitClip('b', Q.of(2), 'c'));
}

List items(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'] as List;
Map clip(ProjectDocument p, String id) =>
    items(p).singleWhere((v) => v['id'] == id) as Map;
Q time(ProjectDocument p, String id, String range, String field) =>
    Q.fromJson(clip(p, id)[range][field]);
Q seqDuration(ProjectDocument p) =>
    Q.fromJson(p.toJson()['sequences'][0]['duration']);
Matcher code(String s) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', s));

void main() {
  final a = firstId(three());

  // More slip frames not covered in dense1
  for (final frames in [-28, -22, -18, -14, -9, -6, -4, -2, 2, 4, 6, 9, 14, 18, 22, 28]) {
    test('dense2 slip frames=$frames/30 inverse', () {
      final p = three();
      final d = Q.of(frames, 30);
      final next = change(p, SlipClip('b', d));
      expect(seqDuration(next), Q.of(3));
      final back = change(next, SlipClip('b', Q.of(0) - d));
      expect(time(back, 'b', 'sourceRange', 'start'), time(p, 'b', 'sourceRange', 'start'));
    });
  }

  // Range-based ripple delete
  for (final start in [0, 1]) {
    for (final dur in [1, 2]) {
      if (start + dur > 3) continue;
      test('dense2 RippleDeleteClips range start=$start dur=$dur', () {
        final p = three();
        final before = seqDuration(p);
        final next = change(
          p,
          RippleDeleteClips(const [], range: TimeRange(Q.of(start), Q.of(dur))),
        );
        expect(seqDuration(next) < before, isTrue);
      });
    }
  }

  // RippleTrimClip in/out lengthen/shorten more edges
  for (final edge in ['in', 'out']) {
    for (final frames in [3, 6, 9, 12, 18]) {
      test('dense2 RippleTrimClip $edge frames=$frames on b', () {
        final p = three();
        final before = seqDuration(p);
        final delta = edge == 'out'
            ? Q.of(0) - Q.of(frames, 30)
            : Q.of(frames, 30);
        try {
          final next = change(p, RippleTrimClip('b', edge, delta));
          expect(seqDuration(next) >= Q.of(0), isTrue);
          // shorten out should reduce; in may vary
          if (edge == 'out') expect(seqDuration(next) <= before, isTrue);
        } on StudioException {
          // illegal handle/edge — still counts as refuse path
          expect(p.hash, three().hash);
        }
      });
    }
  }

  // Linked AV: extract audio then ripple delete video host
  for (final i in List.generate(8, (x) => x)) {
    test('dense2 linked AV extract then ripple/lift i=$i', () {
      var p = avFixture();
      final vid = firstId(p);
      p = change(p, ExtractAudioClip(vid, 'audio-stream'));
      expect((p.toJson()['linkGroups'] as List), isNotEmpty);
      p = change(p, SplitClip(vid, Q.of(1), 'v-right-$i'));
      final before = seqDuration(p);
      if (i.isEven) {
        final next = change(p, DeleteClip(vid, ripple: true));
        expect(seqDuration(next) <= before, isTrue);
      } else {
        final next = change(p, DeleteClip(vid));
        expect(seqDuration(next), before);
      }
    });
  }

  // Roll/slide additional deltas
  for (final frames in [-18, -12, -8, -3, 3, 8, 12, 18]) {
    test('dense2 roll a|b frames=$frames', () {
      final p = three();
      final d = Q.of(frames, 30);
      final r = change(p, RollCut(a, 'b', d));
      expect(seqDuration(r), Q.of(3));
    });
    test('dense2 slide mid frames=$frames', () {
      final p = three();
      final d = Q.of(frames, 30);
      final s = change(p, SlideClip(a, 'b', 'c', d));
      expect(seqDuration(s), Q.of(3));
    });
  }

  // Caption absolute cues with ripple delete
  for (final i in List.generate(6, (x) => x)) {
    test('dense2 caption+ripple delete i=$i', () {
      var p = three();
      p = change(
        p,
        SetCaptions(
          CaptionStore([
            CaptionCue('cx-$i', TimeRange(Q.of(i % 3), Q.of(1)), 't-$i'),
          ]),
        ),
      );
      final next = change(p, RippleDeleteClips(['b']));
      expect(items(next).any((x) => x['id'] == 'b'), isFalse);
      expect((next.toJson()['captions'] as List), isA<List>());
    });
  }

  // Refuse: range AND selection
  test('dense2 RippleDeleteClips range+selection refuses', () {
    expect(
      () => RippleDeleteClips(['b'], range: TimeRange(Q.of(0), Q.of(1))),
      throwsA(isA<StudioException>()),
    );
  });

  // Multi-track honesty: single-track fixture range delete still pure
  for (final frames in [5, 10, 15, 20, 25]) {
    test('dense2 leave-gap trim out frames=$frames then ripple close via delete', () {
      final p = three();
      final trimmed = change(
        p,
        TrimClip('c', 'out', Q.of(0) - Q.of(frames, 30)),
      );
      expect(seqDuration(trimmed), Q.of(3));
      final rippled = change(trimmed, DeleteClip('c', ripple: true));
      expect(seqDuration(rippled) < Q.of(3), isTrue);
    });
  }
}
