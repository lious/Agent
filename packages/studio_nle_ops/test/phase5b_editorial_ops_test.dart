import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

final engine = const NleEngine();

String _fixturePath() {
  const candidates = [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) return file.path;
  }
  throw StateError('local-video.json fixture not found');
}

ProjectDocument fixture() => ProjectDocument.fromJson(
  jsonDecode(File(_fixturePath()).readAsStringSync()) as Map<String, dynamic>,
);

ProjectDocument applyExisting(ProjectDocument p, EditOperation op) {
  var id = 0;
  String version(String id) {
    final sequence = p.toJson()['sequences'][0];
    if (id == sequence['id']) {
      return (int.parse(sequence['version'] as String) + 1).toString();
    }
    return '2';
  }

  return applyEdit(
    p,
    op,
    nextVersion: version,
    newId: () => 'gap-${id++}',
  );
}

ProjectDocument three() {
  var p = fixture();
  final first =
      p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
  p = applyExisting(p, SplitClip(first, Q.of(1), 'b'));
  return applyExisting(p, SplitClip('b', Q.of(2), 'c'));
}

ProjectDocument avFixture() {
  final d = jsonDecode(File(_fixturePath()).readAsStringSync())
      as Map<String, dynamic>;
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

ProjectDocument linkedPair() {
  var p = avFixture();
  final videoId =
      p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
  return applyExisting(p, ExtractAudioClip(videoId, 'audio-stream'));
}

Map clip(ProjectDocument p, String id) {
  for (final seq in p.toJson()['sequences'] as List) {
    for (final track in seq['tracks'] as List) {
      for (final item in track['items'] as List) {
        if (item['id'] == id) return item as Map;
      }
    }
  }
  throw StateError(id);
}

Q startOf(ProjectDocument p, String id) =>
    Q.fromJson(Map<String, dynamic>.from(clip(p, id)['timelineRange']['start'] as Map));

Q durOf(ProjectDocument p, String id) =>
    Q.fromJson(Map<String, dynamic>.from(clip(p, id)['timelineRange']['duration'] as Map));

Q sourceStartOf(ProjectDocument p, String id) =>
    Q.fromJson(Map<String, dynamic>.from(clip(p, id)['sourceRange']['start'] as Map));

Q sourceDurOf(ProjectDocument p, String id) =>
    Q.fromJson(Map<String, dynamic>.from(clip(p, id)['sourceRange']['duration'] as Map));

Q seqDur(ProjectDocument p, [int index = 0]) =>
    Q.fromJson(Map<String, dynamic>.from(p.toJson()['sequences'][index]['duration'] as Map));

String firstVideoId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'].firstWhere(
          (x) => x['source'] != null,
        )['id'] as String;

String firstAudioId(ProjectDocument p) {
  for (final track in p.toJson()['sequences'][0]['tracks'] as List) {
    if (track['kind'] != 'audio') continue;
    for (final item in track['items'] as List) {
      if (item['source'] != null) return item['id'] as String;
    }
  }
  throw StateError('no audio clip');
}

String? linkGroupId(ProjectDocument p, String clipId) =>
    clip(p, clipId)['linkGroupId'] as String?;

void roundTrip(ProjectDocument before, NleOp op) {
  final result = engine.apply(before, op);
  final restored = engine.apply(result.document, result.inverse);
  expect(restored.document.hash, before.hash);
}

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void expectUnchanged(ProjectDocument p, void Function() body) {
  final before = p.hash;
  body();
  expect(p.hash, before);
}

void main() {
  test('honesty flags stay false after Phase 5B ops are present', () {
    expect(engine.i005Claimed, isFalse);
    expect(engine.i004AttachOpened, isFalse);
    expect(engine.i007Claimed, isFalse);
    expect(engine.trimPlannerInvented, isFalse);
    expect(engine.planGraphInvented, isFalse);
  });

  group('RippleTrimOp', () {
    test('trims the out edge and ripples later clips; inverse restores hash', () {
      final p = three();
      final first = firstVideoId(p);
      final op = RippleTrimOp(clipId: first, edge: 'out', delta: Q.of(-1, 2));
      final next = engine.apply(p, op).document;
      expect(durOf(next, first), Q.of(1, 2));
      expect(startOf(next, 'b'), Q.of(1, 2));
      expect(startOf(next, 'c'), Q.of(3, 2));
      expect(seqDur(next), Q.of(5, 2));
      expect(sourceDurOf(next, first), Q.of(1, 2));
      roundTrip(p, op);
    });

    test('trims the in edge, pins timeline start, and ripples the tail', () {
      final p = three();
      final op = RippleTrimOp(clipId: 'b', edge: 'in', delta: Q.of(1, 2));
      final next = engine.apply(p, op).document;
      expect(startOf(next, 'b'), Q.of(1));
      expect(durOf(next, 'b'), Q.of(1, 2));
      expect(sourceStartOf(next, 'b'), Q.of(3, 2));
      expect(startOf(next, 'c'), Q.of(3, 2));
      expect(seqDur(next), Q.of(5, 2));
      roundTrip(p, op);
    });

    test('lengthening the out edge pushes later clips right', () {
      // Clip "b" source is 1..2; cannot lengthen. Use first clip? First source is 0..1.
      // After split, first has source 0..1, so out cannot lengthen.
      // Slip first isn't needed: use "c" which is last (no later clips) — not a push test.
      // Rebuild so the first clip has unused source tail: slip it first? first source 0-1, media 0-3.
      // We can ripple-trim first out by +0 after slipping? Easier: trim first out shorter then lengthen back.
      final p = three();
      final first = firstVideoId(p);
      final shortened = engine.apply(
        p,
        RippleTrimOp(clipId: first, edge: 'out', delta: Q.of(-1, 2)),
      ).document;
      final op = RippleTrimOp(clipId: first, edge: 'out', delta: Q.of(1, 2));
      final next = engine.apply(shortened, op).document;
      expect(durOf(next, first), Q.of(1));
      expect(startOf(next, 'b'), Q.of(1));
      expect(startOf(next, 'c'), Q.of(2));
      roundTrip(shortened, op);
    });

    test('refuses zero/negative duration, invalid edge, missing clip, source overflow', () {
      final p = three();
      final first = firstVideoId(p);
      expect(
        () => RippleTrimOp(clipId: first, edge: 'side', delta: Q.of(1)),
        code(invalidEdge),
      );
      expectUnchanged(p, () {
        expect(
          () => engine.apply(
            p,
            RippleTrimOp(clipId: first, edge: 'out', delta: Q.of(-1)),
          ),
          code(clipTooShort),
        );
        expect(
          () => engine.apply(
            p,
            RippleTrimOp(clipId: 'missing', edge: 'out', delta: Q.of(-1, 30)),
          ),
          code(clipNotFound),
        );
        // "c" source is 2..3; lengthening the tail overflows the 3s media.
        expect(
          () => engine.apply(
            p,
            RippleTrimOp(clipId: 'c', edge: 'out', delta: Q.of(1, 30)),
          ),
          code(clipMediaBoundsExceeded),
        );
      });
    });
  });

  group('RollEditOp', () {
    test('rolls a shared cut later and inverts exactly', () {
      final p = three();
      final first = firstVideoId(p);
      final op = RollEditOp(leftId: first, rightId: 'b', delta: Q.of(1, 2));
      final next = engine.apply(p, op).document;
      expect(durOf(next, first), Q.of(3, 2));
      expect(startOf(next, 'b'), Q.of(3, 2));
      expect(durOf(next, 'b'), Q.of(1, 2));
      expect(sourceStartOf(next, 'b'), Q.of(3, 2));
      expect(startOf(next, 'c'), Q.of(2));
      expect(seqDur(next), Q.of(3));
      roundTrip(p, op);
    });

    test('rolls a shared cut earlier and inverts exactly', () {
      final p = three();
      final first = firstVideoId(p);
      final op = RollEditOp(leftId: first, rightId: 'b', delta: Q.of(-1, 2));
      final next = engine.apply(p, op).document;
      expect(durOf(next, first), Q.of(1, 2));
      expect(startOf(next, 'b'), Q.of(1, 2));
      expect(durOf(next, 'b'), Q.of(3, 2));
      expect(sourceStartOf(next, 'b'), Q.of(1, 2));
      roundTrip(p, op);
    });

    test('refuses non-adjacent clips, missing clips, zero duration, source overflow', () {
      final p = three();
      final first = firstVideoId(p);
      expectUnchanged(p, () {
        expect(
          () => engine.apply(
            p,
            RollEditOp(leftId: first, rightId: 'c', delta: Q.of(1, 30)),
          ),
          code(clipsNotAdjacent),
        );
        expect(
          () => engine.apply(
            p,
            RollEditOp(leftId: first, rightId: 'missing', delta: Q.of(1, 30)),
          ),
          code(clipNotFound),
        );
        // Rolling the first/b cut later by 1s would zero "b".
        expect(
          () => engine.apply(
            p,
            RollEditOp(leftId: first, rightId: 'b', delta: Q.of(1)),
          ),
          code(clipTooShort),
        );
      });
      // Slip "b" so only 0.5s of source remains after the out-point; then a
      // roll later by 2/3s overflows media before the right clip goes to zero.
      final slipped = engine.apply(
        p,
        SlipClipOp(clipId: 'b', sourceDelta: Q.of(1, 2)),
      ).document;
      expectUnchanged(slipped, () {
        expect(
          () => engine.apply(
            slipped,
            RollEditOp(leftId: 'b', rightId: 'c', delta: Q.of(2, 3)),
          ),
          code(clipMediaBoundsExceeded),
        );
      });
    });
  });

  group('SlipClipOp', () {
    test('keeps timeline range and slides the source window', () {
      final p = three();
      // first clip source 0..1, media 0..3, can slip +1s.
      final first = firstVideoId(p);
      final op = SlipClipOp(clipId: first, sourceDelta: Q.of(1));
      final next = engine.apply(p, op).document;
      expect(startOf(next, first), Q.of(0));
      expect(durOf(next, first), Q.of(1));
      expect(sourceStartOf(next, first), Q.of(1));
      expect(sourceDurOf(next, first), Q.of(1));
      expect(startOf(next, 'b'), Q.of(1));
      roundTrip(p, op);
    });

    test('refuses source window past media start or end', () {
      final p = three();
      final first = firstVideoId(p);
      expectUnchanged(p, () {
        expect(
          () => engine.apply(
            p,
            SlipClipOp(clipId: first, sourceDelta: Q.of(-1, 30)),
          ),
          code(negativeDuration),
        );
        expect(
          () => engine.apply(
            p,
            SlipClipOp(clipId: first, sourceDelta: Q.of(3)),
          ),
          code(clipMediaBoundsExceeded),
        );
      });
    });
  });

  group('SlideClipOp', () {
    test('slides the middle clip later and adjusts neighbors', () {
      final p = three();
      final first = firstVideoId(p);
      final op = SlideClipOp(
        leftId: first,
        clipId: 'b',
        rightId: 'c',
        delta: Q.of(1, 2),
      );
      final next = engine.apply(p, op).document;
      expect(durOf(next, first), Q.of(3, 2));
      expect(startOf(next, 'b'), Q.of(3, 2));
      expect(durOf(next, 'b'), Q.of(1));
      expect(sourceStartOf(next, 'b'), Q.of(1));
      expect(startOf(next, 'c'), Q.of(5, 2));
      expect(durOf(next, 'c'), Q.of(1, 2));
      expect(sourceStartOf(next, 'c'), Q.of(5, 2));
      expect(seqDur(next), Q.of(3));
      roundTrip(p, op);
    });

    test('slides the middle clip earlier and inverts exactly', () {
      final p = three();
      final first = firstVideoId(p);
      final op = SlideClipOp(
        leftId: first,
        clipId: 'b',
        rightId: 'c',
        delta: Q.of(-1, 2),
      );
      final next = engine.apply(p, op).document;
      expect(durOf(next, first), Q.of(1, 2));
      expect(startOf(next, 'b'), Q.of(1, 2));
      expect(startOf(next, 'c'), Q.of(3, 2));
      expect(durOf(next, 'c'), Q.of(3, 2));
      roundTrip(p, op);
    });

    test('refuses non-adjacent neighbors and neighbor underflow', () {
      final p = three();
      final first = firstVideoId(p);
      expectUnchanged(p, () {
        expect(
          () => engine.apply(
            p,
            SlideClipOp(
              leftId: first,
              clipId: 'c',
              rightId: 'b',
              delta: Q.of(1, 30),
            ),
          ),
          code(clipsNotAdjacent),
        );
        expect(
          () => engine.apply(
            p,
            SlideClipOp(
              leftId: first,
              clipId: 'b',
              rightId: 'c',
              delta: Q.of(1),
            ),
          ),
          code(clipTooShort),
        );
      });
    });
  });

  group('DetachAudioOp / RelinkAudioOp / SplitEditJLCutOp', () {
    test('detach unlinks both clips; relink restores a group; both invert', () {
      final p = linkedPair();
      final videoId = firstVideoId(p);
      final audioId = firstAudioId(p);
      expect(linkGroupId(p, videoId), isNotNull);
      final detach = DetachAudioOp(clipId: videoId);
      final detached = engine.apply(p, detach).document;
      expect(detached.toJson()['linkGroups'], isEmpty);
      expect(linkGroupId(detached, videoId), isNull);
      expect(linkGroupId(detached, audioId), isNull);
      expect(clip(detached, audioId)['source']['streamId'], 'audio-stream');
      roundTrip(p, detach);

      final relink = RelinkAudioOp(
        videoClipId: videoId,
        audioClipId: audioId,
        newGroupId: 'relink-group',
      );
      final relinked = engine.apply(detached, relink).document;
      expect(relinked.toJson()['linkGroups'].length, 1);
      expect(linkGroupId(relinked, videoId), 'relink-group');
      expect(linkGroupId(relinked, audioId), 'relink-group');
      expect(
        Q.fromJson(Map<String, dynamic>.from(
          (relinked.toJson()['linkGroups'][0]['members'] as List)
              .firstWhere((m) => m['clipId'] == audioId)['offset'] as Map,
        )),
        Q.of(0),
      );
      roundTrip(detached, relink);
    });

    test('J-cut moves audio in earlier; L-cut extends audio out; offsets update', () {
      final p = linkedPair();
      final videoId = firstVideoId(p);
      final audioId = firstAudioId(p);
      // Media is 3s and the pair covers 0..3, so audio cannot start earlier.
      // Trim the audio in later first (a small split) then form a J-cut back,
      // and form an L-cut by first shortening the out.
      final intoHole = engine.apply(
        p,
        SplitEditJLCutOp(
          videoClipId: videoId,
          audioClipId: audioId,
          edge: 'in',
          delta: Q.of(1, 2),
        ),
      ).document;
      expect(startOf(intoHole, audioId), Q.of(1, 2));
      expect(durOf(intoHole, audioId), Q.of(5, 2));
      expect(startOf(intoHole, videoId), Q.of(0));
      expect(
        Q.fromJson(Map<String, dynamic>.from(
          (intoHole.toJson()['linkGroups'][0]['members'] as List)
              .firstWhere((m) => m['clipId'] == audioId)['offset'] as Map,
        )),
        Q.of(1, 2),
      );
      roundTrip(p, SplitEditJLCutOp(
        videoClipId: videoId,
        audioClipId: audioId,
        edge: 'in',
        delta: Q.of(1, 2),
      ));

      // J-cut: move audio in earlier from the holed state (offset toward 0).
      final jcut = SplitEditJLCutOp(
        videoClipId: videoId,
        audioClipId: audioId,
        edge: 'in',
        delta: Q.of(-1, 2),
      );
      final j = engine.apply(intoHole, jcut).document;
      expect(startOf(j, audioId), Q.of(0));
      expect(durOf(j, audioId), Q.of(3));
      expect(startOf(j, videoId), Q.of(0));
      roundTrip(intoHole, jcut);

      // L-cut: shorten audio out, then extend it again past the video? Audio
      // already ends with the video at 3s and source ends at 3s, so extend
      // would overflow. Shorten, then restore as an L-cut toward the original.
      final shortened = engine.apply(
        p,
        SplitEditJLCutOp(
          videoClipId: videoId,
          audioClipId: audioId,
          edge: 'out',
          delta: Q.of(-1, 2),
        ),
      ).document;
      expect(durOf(shortened, audioId), Q.of(5, 2));
      expect(durOf(shortened, videoId), Q.of(3));
      final lcut = SplitEditJLCutOp(
        videoClipId: videoId,
        audioClipId: audioId,
        edge: 'out',
        delta: Q.of(1, 2),
      );
      final l = engine.apply(shortened, lcut).document;
      expect(durOf(l, audioId), Q.of(3));
      expect(_endOf(l, audioId), Q.of(3));
      roundTrip(shortened, lcut);
    });

    test('JL-cut and detach refusals do not half-write', () {
      final p = linkedPair();
      final videoId = firstVideoId(p);
      final audioId = firstAudioId(p);
      expectUnchanged(p, () {
        expect(
          () => engine.apply(
            p,
            SplitEditJLCutOp(
              videoClipId: videoId,
              audioClipId: audioId,
              edge: 'in',
              delta: Q.of(-1, 30),
            ),
          ),
          code(negativeDuration),
        );
        expect(
          () => engine.apply(
            p,
            SplitEditJLCutOp(
              videoClipId: videoId,
              audioClipId: audioId,
              edge: 'out',
              delta: Q.of(1, 30),
            ),
          ),
          code(clipMediaBoundsExceeded),
        );
        expect(
          () => engine.apply(p, DetachAudioOp(groupId: 'missing-group')),
          code(linkGroupNotFound),
        );
      });

      final detached = engine.apply(p, DetachAudioOp(clipId: videoId)).document;
      expectUnchanged(detached, () {
        expect(
          () => engine.apply(
            detached,
            SplitEditJLCutOp(
              videoClipId: videoId,
              audioClipId: audioId,
              edge: 'in',
              delta: Q.of(1, 30),
            ),
          ),
          code(notLinked),
        );
        expect(
          () => engine.apply(detached, DetachAudioOp(clipId: videoId)),
          code(notLinked),
        );
      });

      final relinked = engine.apply(
        detached,
        RelinkAudioOp(videoClipId: videoId, audioClipId: audioId),
      ).document;
      expectUnchanged(relinked, () {
        expect(
          () => engine.apply(
            relinked,
            RelinkAudioOp(videoClipId: videoId, audioClipId: audioId),
          ),
          code(alreadyLinked),
        );
      });
    });
  });

  group('CreateCompoundClipOp / DecomposeCompoundClipOp', () {
    test('packs adjacent clips, expands them back, and inverts both ways', () {
      final p = three();
      final first = firstVideoId(p);
      final create = CreateCompoundClipOp(
        clipIds: [first, 'b'],
        newSequenceId: 'compound-seq',
        name: 'pair',
      );
      final packed = engine.apply(p, create).document;
      final sequences = packed.toJson()['sequences'] as List;
      expect(sequences.length, 2);
      expect(sequences[1]['id'], 'compound-seq');
      expect(seqDur(packed, 1), Q.of(2));
      // Parent track holds one nest clip covering 0..2, then "c" at 2.
      final parentItems = packed.toJson()['sequences'][0]['tracks'][0]['items'] as List;
      final nest = parentItems.firstWhere((c) => c['source'] != null && c['id'] != 'c');
      expect(nest['source']['kind'], 'sequence');
      expect(nest['source']['id'], 'compound-seq');
      expect(
        Q.fromJson(Map<String, dynamic>.from(nest['timelineRange']['start'] as Map)),
        Q.of(0),
      );
      expect(
        Q.fromJson(Map<String, dynamic>.from(nest['timelineRange']['duration'] as Map)),
        Q.of(2),
      );
      expect(startOf(packed, 'c'), Q.of(2));
      // Original media clips live on the child sequence, not the parent.
      expect(() => clip(packed, first), returnsNormally);
      expect(
        packed.toJson()['sequences'][1]['tracks'][0]['items'].any(
          (c) => c['id'] == first,
        ),
        isTrue,
      );
      expect(
        packed.toJson()['sequences'][0]['tracks'][0]['items'].any(
          (c) => c['id'] == first,
        ),
        isFalse,
      );
      roundTrip(p, create);

      final decompose = DecomposeCompoundClipOp(clipId: nest['id'] as String);
      final expanded = engine.apply(packed, decompose).document;
      expect(expanded.toJson()['sequences'].length, 1);
      expect(startOf(expanded, first), Q.of(0));
      expect(durOf(expanded, first), Q.of(1));
      expect(startOf(expanded, 'b'), Q.of(1));
      expect(startOf(expanded, 'c'), Q.of(2));
      expect(expanded.hash, p.hash);
      roundTrip(packed, decompose);
    });

    test('refuses an empty selection, a collision, a missing clip, and a non-nest decompose', () {
      expect(
        () => CreateCompoundClipOp(clipIds: const [], newSequenceId: 'x'),
        code(compoundEmpty),
      );
      final p = three();
      final first = firstVideoId(p);
      expectUnchanged(p, () {
        expect(
          () => engine.apply(
            p,
            CreateCompoundClipOp(clipIds: ['missing'], newSequenceId: 'x'),
          ),
          code(clipNotFound),
        );
        expect(
          () => engine.apply(
            p,
            const DecomposeCompoundClipOp(clipId: 'b'),
          ),
          code(compoundNotFound),
        );
      });
      // Collision: packing first and c would leave "b" inside the bound 0..3.
      expectUnchanged(p, () {
        expect(
          () => engine.apply(
            p,
            CreateCompoundClipOp(
              clipIds: [first, 'c'],
              newSequenceId: 'bad',
            ),
          ),
          code(compoundCollision),
        );
      });
    });
  });

  test('failed Phase 5B commands leave the input document untouched', () {
    final p = three();
    final before = p.hash;
    expect(
      () => engine.apply(
        p,
        RippleTrimOp(clipId: firstVideoId(p), edge: 'out', delta: Q.of(-2)),
      ),
      code(clipTooShort),
    );
    expect(p.hash, before);
    expect(startOf(p, 'b'), Q.of(1));
  });

  test('a mid-batch Phase 5B error still rolls back atomically', () {
    final p = three();
    final first = firstVideoId(p);
    final before = p.hash;
    expect(
      () => engine.apply(
        p,
        NleBatch([
          SlipClipOp(clipId: first, sourceDelta: Q.of(1)),
          RollEditOp(leftId: first, rightId: 'c', delta: Q.of(1, 30)),
        ]),
      ),
      code(nleBatchAborted),
    );
    expect(p.hash, before);
    expect(sourceStartOf(p, first), Q.of(0));
  });
}

Q _endOf(ProjectDocument p, String id) => startOf(p, id) + durOf(p, id);
