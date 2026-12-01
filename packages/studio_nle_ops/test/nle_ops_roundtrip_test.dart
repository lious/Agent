import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

final engine = const NleEngine();

String _fixturePath() {
  final candidates = [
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

Map clip(ProjectDocument p, String id) {
  for (final track in p.toJson()['sequences'][0]['tracks'] as List) {
    for (final item in track['items'] as List) {
      if (item['id'] == id) return item as Map;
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

Q seqDur(ProjectDocument p) =>
    Q.fromJson(Map<String, dynamic>.from(p.toJson()['sequences'][0]['duration'] as Map));

String trackId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['id'] as String;

String assetId(ProjectDocument p) => p.toJson()['assets'][0]['id'] as String;

String streamId(ProjectDocument p) =>
    p.toJson()['assets'][0]['streams'][0]['id'] as String;

void roundTrip(ProjectDocument before, NleOp op) {
  final result = engine.apply(before, op);
  final restored = engine.apply(result.document, result.inverse);
  expect(restored.document.hash, before.hash);
}

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test('honesty flags stay false', () {
    expect(engine.i005Claimed, isFalse);
    expect(engine.i004AttachOpened, isFalse);
    expect(engine.i007Claimed, isFalse);
    expect(engine.trimPlannerInvented, isFalse);
    expect(engine.planGraphInvented, isFalse);
  });

  test('insert at a cut ripples later clips and inverts exactly', () {
    final p = three();
    final op = InsertClip(
      assetId: assetId(p),
      streamId: streamId(p),
      sourceStart: Q.of(0),
      sourceDuration: Q.of(1),
      at: Q.of(1),
      targetTrackId: trackId(p),
      newClipId: 'ins-1',
    );
    final next = engine.apply(p, op).document;
    expect(startOf(next, 'ins-1'), Q.of(1));
    expect(durOf(next, 'ins-1'), Q.of(1));
    expect(startOf(next, 'b'), Q.of(2));
    expect(startOf(next, 'c'), Q.of(3));
    expect(seqDur(next), Q.of(4));
    roundTrip(p, op);
  });

  test('overwrite carves the target range and does not move later clips', () {
    final p = three();
    final op = OverwriteClip(
      assetId: assetId(p),
      streamId: streamId(p),
      sourceStart: Q.of(0),
      sourceDuration: Q.of(1),
      at: Q.of(1),
      targetTrackId: trackId(p),
      newClipId: 'ow-1',
    );
    final next = engine.apply(p, op).document;
    expect(startOf(next, 'ow-1'), Q.of(1));
    expect(startOf(next, 'c'), Q.of(2));
    expect(
      () => clip(next, 'b'),
      throwsA(isA<StateError>()),
    );
    expect(seqDur(next), Q.of(3));
    roundTrip(p, op);
  });

  test('three-point insert and replace resolve duration from three marks', () {
    final p = three();
    final insert = ThreePointEdit(
      assetId: assetId(p),
      streamId: streamId(p),
      targetTrackId: trackId(p),
      newClipId: 'tp-ins',
      mode: ThreePointMode.insert,
      sourceIn: Q.of(0),
      sourceOut: Q.of(1),
      timelineIn: Q.of(1),
    );
    final inserted = engine.apply(p, insert).document;
    expect(startOf(inserted, 'tp-ins'), Q.of(1));
    expect(startOf(inserted, 'b'), Q.of(2));
    roundTrip(p, insert);

    final replace = ThreePointEdit(
      assetId: assetId(p),
      streamId: streamId(p),
      targetTrackId: trackId(p),
      newClipId: 'tp-rep',
      mode: ThreePointMode.replace,
      sourceIn: Q.of(0),
      timelineIn: Q.of(1),
      timelineOut: Q.of(2),
    );
    final replaced = engine.apply(p, replace).document;
    expect(sourceStartOf(replaced, 'tp-rep'), Q.of(0));
    expect(durOf(replaced, 'tp-rep'), Q.of(1));
    expect(startOf(replaced, 'c'), Q.of(2));
    roundTrip(p, replace);
  });

  test('lift leaves a hole; extract ripple-closes the hole', () {
    final p = three();
    final range = TimeRange(Q.of(1), Q.of(1));
    final lifted = engine.apply(p, LiftRange(range: range)).document;
    expect(() => clip(lifted, 'b'), throwsA(isA<StateError>()));
    expect(startOf(lifted, 'c'), Q.of(2));
    expect(seqDur(lifted), Q.of(3));
    roundTrip(p, LiftRange(range: range));

    final extracted = engine.apply(p, ExtractRange(range: range)).document;
    expect(() => clip(extracted, 'b'), throwsA(isA<StateError>()));
    expect(startOf(extracted, 'c'), Q.of(1));
    expect(seqDur(extracted), Q.of(2));
    roundTrip(p, ExtractRange(range: range));
  });

  test('rate stretch ripples or fits without floating-point drift', () {
    final p = three();
    final ripple = RateStretch(clipId: 'b', rate: Q.of(2));
    final faster = engine.apply(p, ripple).document;
    expect(durOf(faster, 'b'), Q.of(1, 2));
    expect(startOf(faster, 'c'), Q.of(3, 2));
    expect(seqDur(faster), Q.of(5, 2));
    expect(
      Q.fromJson(
        Map<String, dynamic>.from(clip(faster, 'b')['timeMap']['rate'] as Map),
      ),
      Q.of(2),
    );
    roundTrip(p, ripple);

    final fit = RateStretch(
      clipId: 'b',
      rate: Q.of(2),
      policy: NleLengthPolicy.fit,
    );
    final fitted = engine.apply(p, fit).document;
    expect(durOf(fitted, 'b'), Q.of(1));
    expect(startOf(fitted, 'c'), Q.of(2));
    expect(
      Q.fromJson(
        Map<String, dynamic>.from(
          clip(fitted, 'b')['sourceRange']['duration'] as Map,
        ),
      ),
      Q.of(2),
    );
    roundTrip(p, fit);
  });

  test('refusals: media bounds, three-point, pitch preserve, locks', () {
    final p = three();
    expect(
      () => engine.apply(
        p,
        InsertClip(
          assetId: assetId(p),
          streamId: streamId(p),
          sourceStart: Q.of(0),
          sourceDuration: Q.of(4),
          at: Q.of(1),
          targetTrackId: trackId(p),
          newClipId: 'bad',
        ),
      ),
      code(clipMediaBoundsExceeded),
    );
    expect(
      () => engine.apply(
        p,
        ThreePointEdit(
          assetId: assetId(p),
          streamId: streamId(p),
          targetTrackId: trackId(p),
          newClipId: 'bad',
          mode: ThreePointMode.insert,
          sourceIn: Q.of(0),
          timelineIn: Q.of(1),
        ),
      ),
      code(threePointUnderdetermined),
    );
    expect(
      () => engine.apply(
        p,
        RateStretch(clipId: 'b', rate: Q.of(2), preservePitch: true),
      ),
      code(pitchPreserveRuntimeClosed),
    );

    final locked = applyExisting(
      p,
      SetTrackState(trackId(p), locked: true),
    );
    expect(
      () => engine.apply(
        locked,
        InsertClip(
          assetId: assetId(p),
          streamId: streamId(p),
          sourceStart: Q.of(0),
          sourceDuration: Q.of(1),
          at: Q.of(1),
          targetTrackId: trackId(p),
          newClipId: 'bad',
        ),
      ),
      code(syncLockViolation),
    );
  });

  test('a mid-batch error rolls back atomically', () {
    final p = three();
    final before = p.hash;
    expect(
      () => engine.apply(
        p,
        NleBatch([
          InsertClip(
            assetId: assetId(p),
            streamId: streamId(p),
            sourceStart: Q.of(0),
            sourceDuration: Q.of(1),
            at: Q.of(1),
            targetTrackId: trackId(p),
            newClipId: 'batch-ins',
          ),
          InsertClip(
            assetId: assetId(p),
            streamId: streamId(p),
            sourceStart: Q.of(0),
            sourceDuration: Q.of(9),
            at: Q.of(0),
            targetTrackId: trackId(p),
            newClipId: 'batch-bad',
          ),
        ]),
      ),
      code(nleBatchAborted),
    );
    expect(p.hash, before);
    expect(() => clip(p, 'batch-ins'), throwsA(isA<StateError>()));
  });

  test('successful batch still inverts to the original document', () {
    final p = three();
    final op = NleBatch([
      InsertClip(
        assetId: assetId(p),
        streamId: streamId(p),
        sourceStart: Q.of(0),
        sourceDuration: Q.of(1),
        at: Q.of(3),
        targetTrackId: trackId(p),
        newClipId: 'tail',
      ),
      LiftRange(range: TimeRange(Q.of(2), Q.of(1))),
    ]);
    final next = engine.apply(p, op).document;
    expect(startOf(next, 'tail'), Q.of(3));
    expect(() => clip(next, 'c'), throwsA(isA<StateError>()));
    roundTrip(p, op);
  });
}
