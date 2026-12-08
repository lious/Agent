import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0587 — mega2 ripple family (document applyEdit). shell_gap honesty.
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
    newId: () => 'm7-${p.hash.substring(7, 15)}-${id++}',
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
  final fpsList = [23, 24, 25, 29, 30, 48, 50, 60];
  final slipFrames = [for (var i = -20; i <= 20; i++) if (i != 0) i];
  final rollFrames = [for (var i = -18; i <= 18; i++) if (i != 0 && i.abs() % 3 == 0) i];

  for (final fps in fpsList) {
    for (final frames in slipFrames) {
      test('mega2 slip fps=$fps frames=$frames', () {
        final p = three();
        final d = Q.of(frames, fps);
        try {
          final next = change(p, SlipClip('b', d));
          expect(seqDuration(next), Q.of(3));
          final back = change(next, SlipClip('b', Q.of(0) - d));
          expect(
            time(back, 'b', 'sourceRange', 'start'),
            time(p, 'b', 'sourceRange', 'start'),
          );
        } on StudioException {
          expect(p.hash, three().hash);
        }
      });
    }
  }

  for (final fps in fpsList) {
    for (final frames in rollFrames) {
      test('mega2 roll b|c fps=$fps frames=$frames', () {
        final p = three();
        final d = Q.of(frames, fps);
        try {
          final rolled = change(p, RollCut('b', 'c', d));
          expect(seqDuration(rolled), Q.of(3));
          final back = change(rolled, RollCut('b', 'c', Q.of(0) - d));
          expect(
            time(back, 'b', 'timelineRange', 'duration'),
            time(p, 'b', 'timelineRange', 'duration'),
          );
        } on StudioException {
          expect(p.hash, three().hash);
        }
      });
    }
  }

  for (final edge in ['in', 'out']) {
    for (final id in ['b', 'c']) {
      for (final frames in [for (var i = 1; i <= 25; i++) i]) {
        test('mega2 RippleTrim $id $edge frames=$frames', () {
          final p = three();
          final before = seqDuration(p);
          final delta = edge == 'out' ? Q.of(0) - Q.of(frames, 30) : Q.of(frames, 30);
          try {
            final next = change(p, RippleTrimClip(id, edge, delta));
            expect(seqDuration(next) >= Q.of(0), isTrue);
            if (edge == 'out') expect(seqDuration(next) <= before, isTrue);
          } on StudioException {
            expect(p.hash, three().hash);
          }
        });
      }
    }
  }

  for (final i in List.generate(60, (x) => x)) {
    test('mega2 double slip then ripple delete i=$i', () {
      var p = three();
      try {
        p = change(p, SlipClip('b', Q.of((i % 9) + 1, 30)));
        p = change(p, SlipClip('b', Q.of(-((i % 5) + 1), 30)));
      } on StudioException {
        p = three();
      }
      final before = seqDuration(p);
      final next = change(p, DeleteClip('b', ripple: true));
      expect(seqDuration(next) < before, isTrue);
      expect(items(next).any((x) => x['id'] == 'b'), isFalse);
    });
  }

  test('mega2 honesty shell_gap_slip_slide_buttons', () {
    expect(SlipClip('b', Q.of(1, 30)).toJson()['kind'], 'slipClip');
    expect(SlideClip(a, 'b', 'c', Q.of(1, 30)).toJson()['kind'], 'slideClip');
  });
}
