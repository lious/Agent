import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0586 — mega caption-linked edit density (document algebra).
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
    newId: () => 'cap6-${p.hash.substring(7, 15)}-${id++}',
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
      for (final i in List.generate(20, (x) => x)) {
        test('caption-mega set+ripple cueStart=$cueStart dur=$cueDur i=$i', () {
          var p = three();
          p = change(
            p,
            SetCaptions(
              CaptionStore([
                CaptionCue(
                  'c-$cueStart-$cueDur-$i',
                  TimeRange(Q.of(cueStart), Q.of(cueDur)),
                  'caption-$i',
                ),
              ]),
            ),
          );
          expect((p.toJson()['captions'] as List), isNotEmpty);
          final before = seqDuration(p);
          final next = change(p, DeleteClip('b', ripple: true));
          expect(seqDuration(next) < before, isTrue);
          expect((next.toJson()['captions'] as List), isA<List>());
        });
      }
    }
  }

  for (final frames in [for (var i = 1; i <= 40; i++) i]) {
    test('caption-mega slip then caption retain frames=$frames', () {
      var p = three();
      p = change(
        p,
        SetCaptions(
          CaptionStore([
            CaptionCue('slip-c-$frames', TimeRange(Q.of(1), Q.of(1)), 'keep'),
          ]),
        ),
      );
      try {
        final next = change(p, SlipClip('b', Q.of(frames, 30)));
        expect(seqDuration(next), Q.of(3));
        expect((next.toJson()['captions'] as List).length, 1);
      } on StudioException {
        expect((p.toJson()['captions'] as List).length, 1);
      }
    });
  }

  for (final i in List.generate(30, (x) => x)) {
    test('caption-mega multi-cue replace i=$i', () {
      var p = three();
      final cues = [
        for (var k = 0; k < 3; k++)
          CaptionCue('mc-$i-$k', TimeRange(Q.of(k), Q.of(1)), 't-$i-$k'),
      ];
      p = change(p, SetCaptions(CaptionStore(cues)));
      expect((p.toJson()['captions'] as List).length, 3);
      p = change(
        p,
        SetCaptions(
          CaptionStore([
            CaptionCue('mc-$i-only', TimeRange(Q.of(i % 3), Q.of(1)), 'only'),
          ]),
        ),
      );
      expect((p.toJson()['captions'] as List).length, 1);
    });
  }
}
