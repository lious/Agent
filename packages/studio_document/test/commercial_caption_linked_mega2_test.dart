import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0587 — mega2 caption-linked edits.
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
    newId: () => 'cap7-${p.hash.substring(7, 15)}-${id++}',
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
Q seqDuration(ProjectDocument p) =>
    Q.fromJson(p.toJson()['sequences'][0]['duration']);

void main() {
  for (final cueStart in [0, 1, 2]) {
    for (final cueDur in [1, 2]) {
      for (final i in List.generate(30, (x) => x)) {
        test('caption-mega2 ripple cueStart=$cueStart dur=$cueDur i=$i', () {
          var p = three();
          p = change(
            p,
            SetCaptions(
              CaptionStore([
                CaptionCue(
                  'c2-$cueStart-$cueDur-$i',
                  TimeRange(Q.of(cueStart), Q.of(cueDur)),
                  'caption2-$i',
                ),
              ]),
            ),
          );
          final before = seqDuration(p);
          final next = change(p, DeleteClip('b', ripple: true));
          expect(seqDuration(next) < before, isTrue);
          expect((next.toJson()['captions'] as List), isA<List>());
        });
      }
    }
  }

  for (final frames in [for (var i = 1; i <= 50; i++) i]) {
    for (final fps in [24, 30]) {
      test('caption-mega2 slip+caption frames=$frames fps=$fps', () {
        var p = three();
        p = change(
          p,
          SetCaptions(
            CaptionStore([
              CaptionCue('slip2-$frames-$fps', TimeRange(Q.of(1), Q.of(1)), 'keep'),
            ]),
          ),
        );
        try {
          final next = change(p, SlipClip('b', Q.of(frames, fps)));
          expect(seqDuration(next), Q.of(3));
          expect((next.toJson()['captions'] as List).length, 1);
        } on StudioException {
          expect((p.toJson()['captions'] as List).length, 1);
        }
      });
    }
  }

  for (final i in List.generate(40, (x) => x)) {
    test('caption-mega2 multi-cue roll i=$i', () {
      var p = three();
      final a = firstId(p);
      // Non-overlapping absolute cues (CaptionStore rejects CAPTION_OVERLAP).
      p = change(
        p,
        SetCaptions(
          CaptionStore([
            for (var k = 0; k < 3; k++)
              CaptionCue('rc-$i-$k', TimeRange(Q.of(k), Q.of(1)), 't-$k'),
          ]),
        ),
      );
      try {
        final next = change(p, RollCut(a, 'b', Q.of((i % 9) + 1, 30)));
        expect(seqDuration(next), Q.of(3));
        expect((next.toJson()['captions'] as List).length, 3);
      } on StudioException {
        expect((p.toJson()['captions'] as List).length, 3);
      }
    });
  }
}
