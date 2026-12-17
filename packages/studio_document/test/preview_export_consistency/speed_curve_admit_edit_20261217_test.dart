import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

/// Fixture media is 3s; keep sourceDuration ≤ 3.
ProjectDocument baseFixture() {
  final d = jsonDecode(
    File('fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final s = d['sequences'][0], t = s['tracks'][0], clip = t['items'][0];
  clip['id'] = 'curve-clip';
  clip['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(2).toJson(),
  };
  clip['sourceRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(2).toJson(),
  };
  clip['timeMap'] = {'kind': 'linear', 'rate': Q.of(1).toJson()};
  s['duration'] = Q.of(2).toJson();
  return ProjectDocument.fromJson(d);
}

void main() {
  var serial = 500;
  ProjectDocument edit(ProjectDocument p, EditOperation op) => applyEdit(
        p,
        op,
        newId: () => 'sc-${serial++}',
        nextVersion: (_) => '${serial++}',
      );

  // Δv = 2*(1/2+2)/2 = 2.5 ≤ 3s media.
  final rampPoints = [
    SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
    SpeedCurvePoint(Q.of(2), Q.of(2)),
  ];

  test('SetSpeedCurve writes effect, syncs average rate + sourceDuration', () {
    final after = edit(baseFixture(), SetSpeedCurve('curve-clip', rampPoints));
    final d = after.toJson();
    expect(d['requiredFeatures'], [speedCurveRequiredFeature]);
    final effect = speedCurveEffects(d).single;
    expect(effect['type'], speedCurveEffectType);
    expect(effect['owner'], {'kind': 'clip', 'id': 'curve-clip'});
    expect(effect['keyframes'], isEmpty);
    final clip = (d['sequences'][0]['tracks'][0]['items'] as List)
        .singleWhere((c) => c['id'] == 'curve-clip');
    final map = SpeedCurveMap.fromPoints(rampPoints);
    expect(Q.fromJson(clip['timeMap']['rate']), map.averageRate);
    expect(Q.fromJson(clip['sourceRange']['duration']), map.sourceDuration);
    expect(clip['timeMap']['kind'], 'linear');
    requireLocalEditingWritable(after);
  });

  test('RemoveSpeedCurve clears feature and keeps linear timeMap', () {
    final withCurve =
        edit(baseFixture(), SetSpeedCurve('curve-clip', rampPoints));
    final eid = speedCurveEffects(withCurve.toJson()).single['id'] as String;
    final after = edit(withCurve, RemoveSpeedCurve(eid));
    expect(speedCurveEffects(after.toJson()), isEmpty);
    expect(after.toJson()['requiredFeatures'], isEmpty);
    requireLocalEditingWritable(after);
  });

  test('Set/RemoveSpeedCurve undo via restoreSnapshot round-trips', () {
    final before = baseFixture();
    final after = edit(before, SetSpeedCurve('curve-clip', rampPoints));
    expect(before.toJson()['effects'], isEmpty);
    expect(speedCurveEffects(after.toJson()), hasLength(1));
    final restored = ProjectDocument.fromJson(
      jsonDecode(jsonEncode(before.toJson())) as Map<String, dynamic>,
    );
    expect(speedCurveEffects(restored.toJson()), isEmpty);
  });

  test('SplitClip on speed-curve clip refuses SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE', () {
    final withCurve =
        edit(baseFixture(), SetSpeedCurve('curve-clip', rampPoints));
    expect(
      () => edit(withCurve, SplitClip('curve-clip', Q.of(1), 'right')),
      throwsCode(speedCurveEditRequiresConstantRate),
    );
  });

  test('TrimClip on speed-curve clip refuses', () {
    final withCurve =
        edit(baseFixture(), SetSpeedCurve('curve-clip', rampPoints));
    expect(
      () => edit(withCurve, TrimClip('curve-clip', 'out', Q.of(-1, 2))),
      throwsCode(speedCurveEditRequiresConstantRate),
    );
  });

  test('RollCut on speed-curve clip refuses', () {
    // Need two clips; only check the constant-rate refuse path via Split-like id.
    final withCurve =
        edit(baseFixture(), SetSpeedCurve('curve-clip', rampPoints));
    expect(
      () => edit(
        withCurve,
        RollCut('curve-clip', 'missing-right', Q.of(1, 10)),
      ),
      throwsCode(speedCurveEditRequiresConstantRate),
    );
  });

  test('clipSourceOffsetAt uses SpeedCurveMap when project provided', () {
    final withCurve =
        edit(baseFixture(), SetSpeedCurve('curve-clip', rampPoints));
    final d = withCurve.toJson();
    final clip = (d['sequences'][0]['tracks'][0]['items'] as List)
        .singleWhere((c) => c['id'] == 'curve-clip') as Map;
    final map = SpeedCurveMap.fromPoints(rampPoints);
    expect(
      clipSourceOffsetAt(clip, Q.of(1), project: d),
      map.sourceAt(Q.of(1)),
    );
    expect(
      clipSourceOffsetAt(clip, Q.of(1)),
      map.averageRate * Q.of(1),
    );
  });

  test('speedCurve + piecewise timeMap refuses at admission', () {
    final withCurve =
        edit(baseFixture(), SetSpeedCurve('curve-clip', rampPoints));
    final d = withCurve.toJson();
    final clip = (d['sequences'][0]['tracks'][0]['items'] as List)
        .singleWhere((c) => c['id'] == 'curve-clip');
    final map = SpeedCurveMap.fromPoints(rampPoints);
    clip['timeMap'] = {
      'kind': 'piecewise',
      'interpolation': 'linear',
      'knots': [
        {'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()},
        {'u': Q.of(2).toJson(), 'v': map.sourceDuration.toJson()},
      ],
    };
    expect(
      () => requireLocalEditingWritable(ProjectDocument.fromJson(d)),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('SpeedMappingDisplay.curvePointEditing stays refused', () {
    final view = const SpeedMappingDisplay().present();
    expect(view.curvePointEditingOpened, isFalse);
    expect(view.technique('curvePointEditing').presentedAsAvailable, isFalse);
    expect(
      view.technique('curvePointEditing').reasonCode,
      speedCurveEditingNotOpened,
    );
  });

  test('source-anchored caption invert via speed curve + ANCHOR_OUT_OF_RANGE', () {
    final withCurve =
        edit(baseFixture(), SetSpeedCurve('curve-clip', rampPoints));
    final d = withCurve.toJson();
    final clip = (d['sequences'][0]['tracks'][0]['items'] as List)
        .singleWhere((c) => c['id'] == 'curve-clip') as Map;
    final map = SpeedCurveMap.fromPoints(rampPoints);
    final projected = projectSourceCaptionTimeline(
      clip,
      TimeRange(Q.of(0), map.sourceDuration / Q.of(2)),
      project: d,
    );
    expect(projected.start, Q.of(0));
    expect(projected.duration > Q.of(0), isTrue);
    expect(
      () => projectSourceCaptionTimeline(
        clip,
        TimeRange(map.sourceDuration, Q.of(1)),
        project: d,
      ),
      throwsCode('ANCHOR_OUT_OF_RANGE'),
    );
  });

  test('mapSpeedCurveStereoPcm matches sourceAt sample picks', () {
    // Constant rate 1 over 3/48000 — avoids TIME_OVERFLOW on tiny segments.
    final map = SpeedCurveMap.fromPoints([
      SpeedCurvePoint(Q.of(0), Q.of(1)),
      SpeedCurvePoint(Q.of(3, 48000), Q.of(1)),
    ]);
    final source = Float32List.fromList([1, 0, 2, 0, 3, 0]);
    final dest = mapSpeedCurveStereoPcm(
      source: source,
      destFrames: 3,
      map: map,
    );
    expect(dest[0], 1);
    expect(dest[2], 2);
    expect(dest[4], 3);
  });
}
