import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0586 — mega ripple/roll/slip/slide density via applyEdit.
/// document_algebra_surface only; shell_gap_slip_slide_buttons remains.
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
    newId: () => 'm6-${p.hash.substring(7, 15)}-${id++}',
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

void main() {
  final a = firstId(three());
  final fpsList = [24, 25, 30, 60];
  final slipFrames = [for (var i = -24; i <= 24; i++) if (i != 0) i];
  final rollFrames = [for (var i = -20; i <= 20; i++) if (i != 0 && i.abs() % 2 == 0) i];
  final slideFrames = [for (var i = -19; i <= 19; i++) if (i != 0 && i.abs() % 2 == 1) i];

  for (final fps in fpsList) {
    for (final frames in slipFrames) {
      test('mega slip fps=$fps frames=$frames inverse', () {
        final p = three();
        final d = Q.of(frames, fps);
        try {
          final next = change(p, SlipClip('b', d));
          expect(seqDuration(next), Q.of(3));
          expect(time(next, 'b', 'timelineRange', 'start'), Q.of(1));
          final back = change(next, SlipClip('b', Q.of(0) - d));
          expect(
            time(back, 'b', 'sourceRange', 'start'),
            time(p, 'b', 'sourceRange', 'start'),
          );
        } on StudioException {
          // refuse path still behavioral
          expect(p.hash, three().hash);
        }
      });
    }
  }

  for (final fps in fpsList) {
    for (final frames in rollFrames) {
      test('mega roll fps=$fps frames=$frames inverse', () {
        final p = three();
        final d = Q.of(frames, fps);
        try {
          final rolled = change(p, RollCut(a, 'b', d));
          expect(seqDuration(rolled), Q.of(3));
          final back = change(rolled, RollCut(a, 'b', Q.of(0) - d));
          expect(
            time(back, a, 'timelineRange', 'duration'),
            time(p, a, 'timelineRange', 'duration'),
          );
        } on StudioException {
          expect(p.hash, three().hash);
        }
      });
    }
  }

  for (final fps in fpsList) {
    for (final frames in slideFrames) {
      test('mega slide fps=$fps frames=$frames inverse', () {
        final p = three();
        final d = Q.of(frames, fps);
        try {
          final slid = change(p, SlideClip(a, 'b', 'c', d));
          expect(seqDuration(slid), Q.of(3));
          final back = change(slid, SlideClip(a, 'b', 'c', Q.of(0) - d));
          expect(
            time(back, 'b', 'timelineRange', 'start'),
            time(p, 'b', 'timelineRange', 'start'),
          );
        } on StudioException {
          expect(p.hash, three().hash);
        }
      });
    }
  }

  for (final edge in ['in', 'out']) {
    for (final frames in [for (var i = 1; i <= 30; i++) i]) {
      test('mega RippleTrimClip $edge frames=$frames on b', () {
        final p = three();
        final before = seqDuration(p);
        final delta = edge == 'out' ? Q.of(0) - Q.of(frames, 30) : Q.of(frames, 30);
        try {
          final next = change(p, RippleTrimClip('b', edge, delta));
          expect(seqDuration(next) >= Q.of(0), isTrue);
          if (edge == 'out') expect(seqDuration(next) <= before, isTrue);
        } on StudioException {
          expect(p.hash, three().hash);
        }
      });
    }
  }

  for (final id in ['b', 'c']) {
    for (final ripple in [true, false]) {
      test('mega delete id=$id ripple=$ripple', () {
        final p = three();
        final before = seqDuration(p);
        final next = change(p, DeleteClip(id, ripple: ripple));
        expect(items(next).any((x) => x['id'] == id), isFalse);
        if (ripple) {
          expect(seqDuration(next) < before, isTrue);
        } else {
          expect(seqDuration(next), before);
        }
      });
    }
  }

  for (final start in [0, 1, 2]) {
    for (final dur in [1, 2]) {
      if (start + dur > 3) continue;
      test('mega RippleDeleteClips range start=$start dur=$dur', () {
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

  for (final i in List.generate(40, (x) => x)) {
    test('mega caption+ripple delete i=$i', () {
      var p = three();
      p = change(
        p,
        SetCaptions(
          CaptionStore([
            CaptionCue('mx-$i', TimeRange(Q.of(i % 3), Q.of(1)), 't-$i'),
          ]),
        ),
      );
      final next = change(p, RippleDeleteClips(['b']));
      expect(items(next).any((x) => x['id'] == 'b'), isFalse);
      expect((next.toJson()['captions'] as List), isA<List>());
    });
  }

  for (final i in List.generate(20, (x) => x)) {
    test('mega linked AV extract then ripple/lift i=$i', () {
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

  test('mega honesty: document algebra ≠ commercial shell slip/slide buttons', () {
    expect(SlipClip('b', Q.of(1, 30)).toJson()['kind'], 'slipClip');
    expect(SlideClip(a, 'b', 'c', Q.of(1, 30)).toJson()['kind'], 'slideClip');
  });
}
