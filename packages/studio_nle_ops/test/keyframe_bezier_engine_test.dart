import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

void expectCode(KeyframeErrorCode code, void Function() body) {
  expect(
    body,
    throwsA(
      isA<KeyframeCurveException>().having((error) => error.code, 'code', code),
    ),
  );
}

KeyframePoint kf({
  required String id,
  required int timeUs,
  required double value,
  KeyframeEasingPreset easing = KeyframeEasingPreset.linear,
  KeyframeHandle? outHandle,
  KeyframeHandle? inHandle,
}) {
  return KeyframePoint(
    id: id,
    timeUs: timeUs,
    value: value,
    easing: easing,
    outHandle: outHandle,
    inHandle: inHandle,
  );
}

KeyframeCurveTrack singleTrack({
  String propertyId = 'transform.opacity',
  double defaultValue = 0.0,
  required List<KeyframePoint> keys,
}) {
  return KeyframeCurveTrack(
    propertyId: propertyId,
    defaultValue: defaultValue,
    keyframes: keys,
  );
}

double bezierAxis(double t, double a, double b) {
  final one = 1.0 - t;
  return (3.0 * one * one * t * a) + (3.0 * one * t * t * b) + (t * t * t);
}

void main() {
  const solver = CubicBezierSolver.standard;
  const evaluator = KeyframeCurveEvaluator();
  const eps = 1e-7;

  group('KeyframeHandle and KeyframeEasingPreset', () {
    test('clamps x into [0, 1], allows overshoot y, and folds -0.0', () {
      final clampedLow = KeyframeHandle(-0.25, -2.5);
      final clampedHigh = KeyframeHandle(1.5, 1.56);
      expect(clampedLow.x, 0.0);
      expect(clampedLow.y, -2.5);
      expect(clampedHigh.x, 1.0);
      expect(clampedHigh.y, 1.56);
      expect(KeyframeHandle.clamped(0.25, 0.5).x, 0.25);

      final zero = KeyframeHandle(-0.0, -0.0);
      expect(zero.x, 0.0);
      expect(zero.y, 0.0);
      expect(identical(zero.x, 0.0), isTrue);
      expect(identical(zero.y, 0.0), isTrue);
      expect(zero, KeyframeHandle.strict(0.0, 0.0));
    });

    test('rejects NaN and Infinity and offers a strict x constructor', () {
      expectCode(
        KeyframeErrorCode.invalidField,
        () => KeyframeHandle(double.nan, 0.0),
      );
      expectCode(
        KeyframeErrorCode.invalidField,
        () => KeyframeHandle(0.0, double.infinity),
      );
      expectCode(
        KeyframeErrorCode.invalidField,
        () => KeyframeHandle(0.0, double.negativeInfinity),
      );
      expectCode(
        KeyframeErrorCode.invalidHandle,
        () => KeyframeHandle.strict(-0.01, 0.0),
      );
      expectCode(
        KeyframeErrorCode.invalidHandle,
        () => KeyframeHandle.strict(1.01, 0.0),
      );
      expect(KeyframeHandle.strict(0.0, 1.56).y, 1.56);
    });

    test(
      'seven presets expose stable wire keys, default handles, and JSON',
      () {
        const expected =
            <KeyframeEasingPreset, (String, double, double, double, double)>{
              KeyframeEasingPreset.linear: ('linear', 0.0, 0.0, 1.0, 1.0),
              KeyframeEasingPreset.hold: ('hold', 0.0, 0.0, 1.0, 1.0),
              KeyframeEasingPreset.easeIn: ('easeIn', 0.42, 0.0, 1.0, 1.0),
              KeyframeEasingPreset.easeOut: ('easeOut', 0.0, 0.0, 0.58, 1.0),
              KeyframeEasingPreset.easeInOut: (
                'easeInOut',
                0.42,
                0.0,
                0.58,
                1.0,
              ),
              KeyframeEasingPreset.overshoot: (
                'overshoot',
                0.34,
                1.56,
                0.64,
                1.0,
              ),
              KeyframeEasingPreset.customCubicBezier: (
                'customCubicBezier',
                0.0,
                0.0,
                1.0,
                1.0,
              ),
            };
        expect(KeyframeEasingPreset.values, hasLength(7));
        for (final entry in expected.entries) {
          final preset = entry.key;
          final (wire, x1, y1, x2, y2) = entry.value;
          expect(preset.wireName, wire);
          expect(KeyframeEasingPreset.fromWire(wire), preset);
          expect(KeyframeEasingPreset.fromJson(wire), preset);
          expect(preset.defaultOutHandle, KeyframeHandle.strict(x1, y1));
          expect(preset.defaultInHandle, KeyframeHandle.strict(x2, y2));
          expect(preset.defaultOutHandle.x, inInclusiveRange(0.0, 1.0));
          expect(preset.defaultInHandle.x, inInclusiveRange(0.0, 1.0));
        }
        expect(
          KeyframeEasingPreset.overshoot.defaultOutHandle.y,
          greaterThan(1.0),
        );
        expectCode(
          KeyframeErrorCode.invalidField,
          () => KeyframeEasingPreset.fromWire('EaseIn'),
        );
        expectCode(
          KeyframeErrorCode.invalidField,
          () => KeyframeEasingPreset.fromWire(''),
        );
      },
    );

    test('handle JSON round-trips and clamps on parse', () {
      final handle = KeyframeHandle.strict(0.34, 1.56);
      final encoded = handle.toCanonicalJson();
      final decoded = KeyframeHandle.fromJson(jsonDecode(encoded));
      expect(decoded, handle);
      expect(decoded.toCanonicalJson(), encoded);
      expect(encoded.contains('-0'), isFalse);
      expect(
        KeyframeHandle.fromJson({'x': 1.5, 'y': -0.0}),
        KeyframeHandle.strict(1.0, 0.0),
      );
      expectCode(
        KeyframeErrorCode.invalidHandle,
        () => KeyframeHandle.fromJsonStrict({'x': 1.5, 'y': 0.0}),
      );
    });
  });

  group('CubicBezierSolver', () {
    void expectAccurate(
      KeyframeHandle outHandle,
      KeyframeHandle inHandle, {
      double Function(double u)? expectedY,
    }) {
      const steps = 200;
      double? previous;
      for (var i = 0; i <= steps; i++) {
        final u = i / steps;
        final t = solver.parameterAt(u, outHandle, inHandle);
        final x = bezierAxis(t, outHandle.x, inHandle.x);
        final y = solver.evaluate(u, outHandle, inHandle);
        expect(t.isFinite, isTrue, reason: 't at u=$u');
        expect(y.isFinite, isTrue, reason: 'y at u=$u');
        expect(t, inInclusiveRange(0.0, 1.0));
        expect((x - u).abs(), lessThanOrEqualTo(eps), reason: 'x(t) vs u=$u');
        if (expectedY != null) {
          expect(y, closeTo(expectedY(u), eps), reason: 'y at u=$u');
        }
        if (previous != null) {
          // The parameter t itself is monotone in u because x(t) is
          // monotone non-decreasing and we invert it.
          expect(t, greaterThanOrEqualTo(previous - 1e-12));
        }
        previous = t;
      }
      expect(solver.evaluate(-0.25, outHandle, inHandle), 0.0);
      expect(solver.evaluate(0.0, outHandle, inHandle), 0.0);
      expect(solver.evaluate(1.0, outHandle, inHandle), 1.0);
      expect(solver.evaluate(1.25, outHandle, inHandle), 1.0);
    }

    test('linear unit curve matches u and has exact endpoints', () {
      final preset = KeyframeEasingPreset.linear;
      expectAccurate(
        preset.defaultOutHandle,
        preset.defaultInHandle,
        expectedY: (u) => u.clamp(0.0, 1.0).toDouble(),
      );
    });

    test('easeIn / easeOut / easeInOut have the expected mid-curve bias', () {
      final midIn = solver.evaluate(
        0.5,
        KeyframeEasingPreset.easeIn.defaultOutHandle,
        KeyframeEasingPreset.easeIn.defaultInHandle,
      );
      final midOut = solver.evaluate(
        0.5,
        KeyframeEasingPreset.easeOut.defaultOutHandle,
        KeyframeEasingPreset.easeOut.defaultInHandle,
      );
      final midInOut = solver.evaluate(
        0.5,
        KeyframeEasingPreset.easeInOut.defaultOutHandle,
        KeyframeEasingPreset.easeInOut.defaultInHandle,
      );
      expect(midIn, lessThan(0.5));
      expect(midOut, greaterThan(0.5));
      expect(midInOut, closeTo(0.5, 1e-5));
      expectAccurate(
        KeyframeEasingPreset.easeIn.defaultOutHandle,
        KeyframeEasingPreset.easeIn.defaultInHandle,
      );
      expectAccurate(
        KeyframeEasingPreset.easeOut.defaultOutHandle,
        KeyframeEasingPreset.easeOut.defaultInHandle,
      );
      expectAccurate(
        KeyframeEasingPreset.easeInOut.defaultOutHandle,
        KeyframeEasingPreset.easeInOut.defaultInHandle,
      );
    });

    test('overshoot peaks strictly above 1.0 and still ends at 1.0', () {
      final outHandle = KeyframeEasingPreset.overshoot.defaultOutHandle;
      final inHandle = KeyframeEasingPreset.overshoot.defaultInHandle;
      expectAccurate(outHandle, inHandle);
      var peak = 0.0;
      for (var i = 0; i <= 2000; i++) {
        final y = solver.evaluate(i / 2000, outHandle, inHandle);
        if (y > peak) {
          peak = y;
        }
      }
      expect(peak, greaterThan(1.0));
      expect(solver.evaluate(1.0, outHandle, inHandle), 1.0);
    });

    test('customCubicBezier uses the supplied handle pair', () {
      final outHandle = KeyframeHandle.strict(0.2, 0.8);
      final inHandle = KeyframeHandle.strict(0.8, 0.2);
      expectAccurate(outHandle, inHandle);
      final track = singleTrack(
        keys: [
          kf(
            id: 'a',
            timeUs: 0,
            value: 0,
            easing: KeyframeEasingPreset.customCubicBezier,
            outHandle: outHandle,
            inHandle: inHandle,
          ),
          kf(id: 'b', timeUs: 1000000, value: 10),
        ],
      );
      final u = 0.5;
      final expected = 0 + 10 * solver.evaluate(u, outHandle, inHandle);
      expect(evaluator.evaluateTrack(track, 500000), closeTo(expected, 1e-9));
    });

    test('hold keeps the left value on [t0, t1) and jumps at t1', () {
      final track = singleTrack(
        defaultValue: -1,
        keys: [
          kf(id: 'a', timeUs: 0, value: 2, easing: KeyframeEasingPreset.hold),
          kf(id: 'b', timeUs: 1000000, value: 8),
        ],
      );
      expect(evaluator.evaluateTrack(track, 0), 2);
      expect(evaluator.evaluateTrack(track, 1), 2);
      expect(evaluator.evaluateTrack(track, 999999), 2);
      expect(evaluator.evaluateTrack(track, 1000000), 8);
      expect(evaluator.speedPerSecond(track, 0), 0.0);
      expect(evaluator.speedPerSecond(track, 500000), 0.0);
      expect(evaluator.speedPerSecond(track, 999999), 0.0);
    });

    test('pathological handles stay finite, stable, and accurate to 1e-7', () {
      final cases =
          <(String, KeyframeHandle, KeyframeHandle, double Function(double)?)>[
            (
              '(0,0)/(0,0)',
              KeyframeHandle.strict(0, 0),
              KeyframeHandle.strict(0, 0),
              (u) => u,
            ),
            (
              '(1,1)/(1,1)',
              KeyframeHandle.strict(1, 1),
              KeyframeHandle.strict(1, 1),
              (u) => u,
            ),
            (
              '(0,1)/(1,0)',
              KeyframeHandle.strict(0, 1),
              KeyframeHandle.strict(1, 0),
              null,
            ),
            (
              '(0.0, 0.5)/(1.0, 0.5)',
              KeyframeHandle.strict(0.0, 0.5),
              KeyframeHandle.strict(1.0, 0.5),
              null,
            ),
            (
              '(0,1)/(0,1)',
              KeyframeHandle.strict(0, 1),
              KeyframeHandle.strict(0, 1),
              (u) => 1 - math.pow(1 - math.pow(u, 1 / 3), 3).toDouble(),
            ),
            (
              '(1,0)/(1,0)',
              KeyframeHandle.strict(1, 0),
              KeyframeHandle.strict(1, 0),
              (u) {
                final t = 1 - math.pow(1 - u, 1 / 3);
                return (t * t * t).toDouble();
              },
            ),
          ];
      for (final item in cases) {
        final (label, outHandle, inHandle, expectedY) = item;
        expectAccurate(outHandle, inHandle, expectedY: expectedY);
        for (final u in [0.0, 1e-9, 0.5, 1 - 1e-9, 1.0]) {
          final y = solver.evaluate(u, outHandle, inHandle);
          final slope = solver.slope(u, outHandle, inHandle);
          expect(y.isFinite, isTrue, reason: '$label y at $u');
          expect(slope.isFinite, isTrue, reason: '$label slope at $u');
          expect(y.isNaN, isFalse);
          expect(slope.isNaN, isFalse);
        }
      }
    });
  });

  group('Speed curve sampling', () {
    test('linear speed is constantly deltaValue / durationSec', () {
      final track = singleTrack(
        keys: [
          kf(id: 'a', timeUs: 0, value: 2),
          kf(id: 'b', timeUs: 2000000, value: 12),
        ],
      );
      const expected = 5.0; // 10 units / 2 seconds
      for (final time in [0, 1, 500000, 1000000, 1999999]) {
        expect(evaluator.speedPerSecond(track, time), closeTo(expected, 1e-9));
      }
      expect(evaluator.speedPerSecond(track, 2000000), 0.0);
      expect(evaluator.speedPerSecond(track, 2500000), 0.0);
      expect(evaluator.evaluateTrack(track, -1 < 0 ? 0 : 0), 2);
      expect(evaluator.evaluateTrack(singleTrack(keys: const []), 0), 0.0);
    });

    test('hold speed is identically zero', () {
      final track = singleTrack(
        keys: [
          kf(id: 'a', timeUs: 0, value: 3, easing: KeyframeEasingPreset.hold),
          kf(id: 'b', timeUs: 1000000, value: 9),
        ],
      );
      final samples = evaluator.sampleSpeedCurve(track, 0, 1000000, 17);
      expect(samples, hasLength(17));
      for (final sample in samples) {
        expect(sample.speedPerSecond, 0.0);
        expect(sample.speedPerSecond.isFinite, isTrue);
      }
    });

    test('easeInOut is slow at the ends and faster than linear at mid', () {
      final track = singleTrack(
        keys: [
          kf(
            id: 'a',
            timeUs: 0,
            value: 0,
            easing: KeyframeEasingPreset.easeInOut,
          ),
          kf(id: 'b', timeUs: 1000000, value: 10),
        ],
      );
      const linear = 10.0;
      final start = evaluator.speedPerSecond(track, 0);
      final mid = evaluator.speedPerSecond(track, 500000);
      final almostEnd = evaluator.speedPerSecond(track, 999000);
      expect(start.abs(), lessThan(linear * 0.5));
      expect(almostEnd.abs(), lessThan(linear));
      expect(mid, greaterThan(linear));

      const halfUs = 200;
      for (final time in [200000, 500000, 800000]) {
        final before = evaluator.evaluateTrack(track, time - halfUs);
        final after = evaluator.evaluateTrack(track, time + halfUs);
        final finiteDiff = (after - before) / (2 * halfUs / 1000000.0);
        expect(
          evaluator.speedPerSecond(track, time),
          closeTo(finiteDiff, 5e-3),
          reason: 'analytical vs finite difference at $time',
        );
      }
    });

    test('sampleSpeedCurve is counted, monotone, and finite', () {
      final track = singleTrack(
        keys: [
          kf(
            id: 'a',
            timeUs: 0,
            value: 0,
            easing: KeyframeEasingPreset.easeOut,
          ),
          kf(id: 'b', timeUs: 3000000, value: 6),
        ],
      );
      const count = 33;
      final samples = evaluator.sampleSpeedCurve(track, 250000, 2750000, count);
      expect(samples, hasLength(count));
      expect(samples.first.timeUs, 250000);
      expect(samples.last.timeUs, 2750000);
      expect(samples.first.normalizedProgress, 0.0);
      expect(samples.last.normalizedProgress, 1.0);
      for (var i = 0; i < samples.length; i++) {
        final sample = samples[i];
        expect(sample.timeUs, greaterThanOrEqualTo(250000));
        expect(sample.timeUs, lessThanOrEqualTo(2750000));
        expect(sample.value.isFinite, isTrue);
        expect(sample.speedPerSecond.isFinite, isTrue);
        expect(sample.normalizedProgress.isFinite, isTrue);
        expect(sample.normalizedProgress, closeTo(i / (count - 1), 1e-12));
        if (i > 0) {
          expect(sample.timeUs, greaterThanOrEqualTo(samples[i - 1].timeUs));
          expect(
            sample.normalizedProgress,
            greaterThanOrEqualTo(samples[i - 1].normalizedProgress),
          );
        }
      }
    });
  });

  group('Multi-property evaluation and keyframe edits', () {
    test('evaluates position.x, scale, and opacity together', () {
      final set = KeyframeTrackSet([
        singleTrack(
          propertyId: 'transform.position.x',
          defaultValue: 0,
          keys: [
            kf(id: 'px0', timeUs: 0, value: 0),
            kf(id: 'px1', timeUs: 1000000, value: 100),
          ],
        ),
        singleTrack(
          propertyId: 'transform.scale',
          defaultValue: 1,
          keys: [
            kf(
              id: 's0',
              timeUs: 0,
              value: 1,
              easing: KeyframeEasingPreset.easeIn,
            ),
            kf(id: 's1', timeUs: 1000000, value: 2),
          ],
        ),
        singleTrack(
          propertyId: 'transform.opacity',
          defaultValue: 1,
          keys: [
            kf(
              id: 'o0',
              timeUs: 500000,
              value: 1,
              easing: KeyframeEasingPreset.easeOut,
            ),
            kf(id: 'o1', timeUs: 1500000, value: 0),
          ],
        ),
      ]);
      final atZero = evaluator.evaluateTracks(set.tracks, 0);
      expect(atZero.keys.toList(), [
        'transform.opacity',
        'transform.position.x',
        'transform.scale',
      ]);
      expect(atZero['transform.position.x'], 0);
      expect(atZero['transform.scale'], 1);
      expect(atZero['transform.opacity'], 1);

      final atHalf = evaluator.evaluateToSnapshot(set, 500000);
      expect(atHalf.values['transform.position.x'], closeTo(50, 1e-9));
      expect(
        atHalf.values['transform.scale'],
        closeTo(
          1 +
              solver.evaluate(
                0.5,
                KeyframeEasingPreset.easeIn.defaultOutHandle,
                KeyframeEasingPreset.easeIn.defaultInHandle,
              ),
          1e-9,
        ),
      );
      expect(atHalf.values['transform.opacity'], 1);

      final atLate = evaluator.evaluateTracks(set.tracks, 1500000);
      expect(atLate['transform.position.x'], 100);
      expect(atLate['transform.scale'], 2);
      expect(atLate['transform.opacity'], 0);
    });

    test('add, upsert, update, move, and remove enforce time conflicts', () {
      var track = singleTrack(
        keys: [
          kf(id: 'a', timeUs: 0, value: 0),
          kf(id: 'c', timeUs: 2000, value: 2),
        ],
      );
      track = track.addKeyframe(kf(id: 'b', timeUs: 1000, value: 1));
      expect(track.keyframes.map((k) => k.id).toList(), ['a', 'b', 'c']);

      expectCode(
        KeyframeErrorCode.duplicateId,
        () => track.addKeyframe(kf(id: 'b', timeUs: 1500, value: 3)),
      );
      expectCode(
        KeyframeErrorCode.duplicateTime,
        () => track.addKeyframe(kf(id: 'd', timeUs: 1000, value: 3)),
      );

      track = track.upsertKeyframe(kf(id: 'b', timeUs: 1000, value: 4));
      expect(track.keyframeById('b')!.value, 4);
      track = track.upsertKeyframe(kf(id: 'd', timeUs: 3000, value: 5));
      expect(track.keyframes.map((k) => k.id).toList(), ['a', 'b', 'c', 'd']);
      expectCode(
        KeyframeErrorCode.timeConflict,
        () => track.upsertKeyframe(kf(id: 'e', timeUs: 2000, value: 9)),
      );
      expectCode(
        KeyframeErrorCode.timeConflict,
        () => track.upsertKeyframe(kf(id: 'b', timeUs: 2000, value: 9)),
      );

      track = track.updateKeyframe(kf(id: 'd', timeUs: 3500, value: 6));
      expect(track.keyframeById('d')!.timeUs, 3500);
      expectCode(
        KeyframeErrorCode.timeConflict,
        () => track.moveKeyframe('d', 0),
      );
      expectCode(
        KeyframeErrorCode.keyframeNotFound,
        () => track.moveKeyframe('missing', 10),
      );
      track = track.moveKeyframe('d', 4000);
      expect(track.keyframeById('d')!.timeUs, 4000);

      track = track.removeKeyframeById('b');
      expect(track.keyframeById('b'), isNull);
      track = track.removeKeyframeAt(0);
      expect(track.keyframes.first.id, 'c');
      expectCode(
        KeyframeErrorCode.keyframeNotFound,
        () => track.removeKeyframeById('a'),
      );
      expectCode(
        KeyframeErrorCode.keyframeNotFound,
        () => track.removeKeyframeAt(4),
      );
      expectCode(
        KeyframeErrorCode.duplicateId,
        () => KeyframeCurveTrack(
          propertyId: 'x',
          defaultValue: 0,
          keyframes: [
            kf(id: 'a', timeUs: 0, value: 0),
            kf(id: 'a', timeUs: 1, value: 1),
          ],
        ),
      );
      expectCode(
        KeyframeErrorCode.duplicateTime,
        () => KeyframeCurveTrack(
          propertyId: 'x',
          defaultValue: 0,
          keyframes: [
            kf(id: 'a', timeUs: 5, value: 0),
            kf(id: 'b', timeUs: 5, value: 1),
          ],
        ),
      );
    });

    test('scaleTimeRange expands and shrinks with integer rounding', () {
      final track = singleTrack(
        keys: [
          kf(id: 'before', timeUs: 0, value: 0),
          kf(id: 'a', timeUs: 1000, value: 1),
          kf(id: 'b', timeUs: 2000, value: 2),
          kf(id: 'after', timeUs: 5000, value: 5),
        ],
      );
      final expanded = track.scaleTimeRange(
        rangeStartUs: 1000,
        rangeEndUs: 2000,
        scaleFactor: 2.0,
      );
      expect(expanded.keyframes.map((k) => (k.id, k.timeUs)).toList(), [
        ('before', 0),
        ('a', 1000),
        ('b', 3000),
        ('after', 5000),
      ]);

      final shrunk = track.scaleTimeRange(
        rangeStartUs: 1000,
        rangeEndUs: 2000,
        scaleFactor: 0.5,
      );
      expect(shrunk.keyframes.map((k) => (k.id, k.timeUs)).toList(), [
        ('before', 0),
        ('a', 1000),
        ('b', 1500),
        ('after', 5000),
      ]);

      final aroundAnchor =
          singleTrack(
            keys: [
              kf(id: 'before', timeUs: 50, value: 0),
              kf(id: 'a', timeUs: 1000, value: 1),
              kf(id: 'b', timeUs: 2000, value: 2),
              kf(id: 'after', timeUs: 5000, value: 5),
            ],
          ).scaleTimeRange(
            rangeStartUs: 1000,
            rangeEndUs: 2000,
            scaleFactor: 2.0,
            anchorUs: 2000,
          );
      expect(aroundAnchor.keyframeById('before')!.timeUs, 50);
      expect(aroundAnchor.keyframeById('a')!.timeUs, 0);
      expect(aroundAnchor.keyframeById('b')!.timeUs, 2000);
      expect(aroundAnchor.keyframeById('after')!.timeUs, 5000);
    });

    test('scaleTimeRange rejects collisions and can pack with a 1us step', () {
      final tight = singleTrack(
        keys: [
          kf(id: 'a', timeUs: 1000, value: 1),
          kf(id: 'b', timeUs: 1001, value: 2),
        ],
      );
      expectCode(
        KeyframeErrorCode.timeConflict,
        () => tight.scaleTimeRange(
          rangeStartUs: 1000,
          rangeEndUs: 1001,
          scaleFactor: 0.1,
        ),
      );
      final packed = tight.scaleTimeRange(
        rangeStartUs: 1000,
        rangeEndUs: 1001,
        scaleFactor: 0.1,
        policy: KeyframeScaleConflictPolicy.separateMinStep,
      );
      expect(packed.keyframeById('a')!.timeUs, 1000);
      expect(packed.keyframeById('b')!.timeUs, 1001);

      final withOutside = singleTrack(
        keys: [
          kf(id: 'a', timeUs: 0, value: 0),
          kf(id: 'b', timeUs: 1000, value: 1),
          kf(id: 'outside', timeUs: 1500, value: 5),
        ],
      );
      expectCode(
        KeyframeErrorCode.timeConflict,
        () => withOutside.scaleTimeRange(
          rangeStartUs: 0,
          rangeEndUs: 1000,
          scaleFactor: 1.5,
        ),
      );
      final packedAroundOutside = withOutside.scaleTimeRange(
        rangeStartUs: 0,
        rangeEndUs: 1000,
        scaleFactor: 1.5,
        policy: KeyframeScaleConflictPolicy.separateMinStep,
      );
      expect(packedAroundOutside.keyframeById('a')!.timeUs, 0);
      expect(packedAroundOutside.keyframeById('b')!.timeUs, 1501);
      expect(packedAroundOutside.keyframeById('outside')!.timeUs, 1500);

      expectCode(
        KeyframeErrorCode.invalidScale,
        () => tight.scaleTimeRange(
          rangeStartUs: 0,
          rangeEndUs: 1,
          scaleFactor: 0,
        ),
      );
      expectCode(
        KeyframeErrorCode.invalidTimeRange,
        () => tight.scaleTimeRange(
          rangeStartUs: 10,
          rangeEndUs: 0,
          scaleFactor: 2,
        ),
      );
    });
  });

  group('Canonical JSON round-trips', () {
    test('single track, track set, and samples are byte-identical', () {
      final track = singleTrack(
        propertyId: 'audio.gain',
        defaultValue: -0.0,
        keys: [
          kf(
            id: 'g0',
            timeUs: 0,
            value: -0.0,
            easing: KeyframeEasingPreset.overshoot,
          ),
          kf(
            id: 'g1',
            timeUs: 2500000,
            value: 6.5,
            easing: KeyframeEasingPreset.customCubicBezier,
            outHandle: KeyframeHandle.strict(0.2, 0.9),
            inHandle: KeyframeHandle.strict(0.8, 1.2),
          ),
        ],
      );
      final set = KeyframeTrackSet([
        track,
        singleTrack(
          propertyId: 'transform.opacity',
          defaultValue: 1,
          keys: [
            kf(
              id: 'o0',
              timeUs: 0,
              value: 1,
              easing: KeyframeEasingPreset.easeInOut,
            ),
            kf(id: 'o1', timeUs: 1000000, value: 0.25),
          ],
        ),
      ]);

      final trackEncoded = track.toCanonicalJson();
      final trackDecoded = KeyframeCurveTrack.fromJson(
        jsonDecode(trackEncoded),
      );
      expect(trackDecoded.toCanonicalJson(), trackEncoded);
      expect(trackDecoded, track);
      expect(trackEncoded.contains('-0'), isFalse);
      expect(trackDecoded.defaultValue, 0.0);

      final setEncoded = set.toCanonicalJson();
      final setDecoded = KeyframeTrackSet.fromJson(jsonDecode(setEncoded));
      expect(setDecoded.toCanonicalJson(), setEncoded);
      expect(setDecoded, set);

      for (final time in [0, 250000, 1000000, 2500000]) {
        expect(
          evaluator.evaluateTrack(trackDecoded, time),
          evaluator.evaluateTrack(track, time),
        );
        expect(
          evaluator.evaluateTracks(setDecoded.tracks, time),
          evaluator.evaluateTracks(set.tracks, time),
        );
      }

      final snapshot = evaluator.evaluateToSnapshot(set, 750000);
      final snapshotEncoded = snapshot.toCanonicalJson();
      final snapshotDecoded = KeyframeEvaluationSnapshot.fromJson(
        jsonDecode(snapshotEncoded),
      );
      expect(snapshotDecoded.toCanonicalJson(), snapshotEncoded);
      expect(snapshotDecoded, snapshot);

      final speedSheet = evaluator.sampleSpeedSheet(track, 0, 2500000, 16);
      final speedEncoded = speedSheet.toCanonicalJson();
      final speedDecoded = KeyframeCurveSampleSheet.fromJson(
        jsonDecode(speedEncoded),
      );
      expect(speedDecoded.toCanonicalJson(), speedEncoded);
      expect(speedDecoded, speedSheet);

      final valueSheet = evaluator.sampleValueSheet(track, 0, 2500000, 16);
      final valueEncoded = valueSheet.toCanonicalJson();
      expect(
        KeyframeCurveSampleSheet.fromJson(jsonDecode(valueEncoded))
            .toCanonicalJson(),
        valueEncoded,
      );

      // Keys are lexicographically sorted in the canonical payload.
      final parsed = jsonDecode(trackEncoded) as Map<String, dynamic>;
      expect(parsed.keys.toList(), [
        'defaultValue',
        'keyframes',
        'propertyId',
        'schema',
      ]);
    });
  });
}
