import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

BeatMarker beat(
  double time, {
  double strength = 1,
  double confidence = 1,
  int? sampleIndex,
}) {
  return BeatMarker(
    timeSeconds: time,
    sampleIndex: sampleIndex ?? (time * 48000).round(),
    strength: strength,
    confidence: confidence,
  );
}

List<BeatMarker> grid({
  required double start,
  required double interval,
  required int count,
  double strength = 1,
  double confidence = 1,
}) {
  return [
    for (var i = 0; i < count; i++)
      beat(start + i * interval, strength: strength, confidence: confidence),
  ];
}

AudioBuffer impulseTrain({
  required double bpm,
  required int sampleRate,
  required double seconds,
  double startSeconds = 0.5,
  int pulseSamples = 32,
}) {
  final frames = (sampleRate * seconds).round();
  final plane = List<double>.filled(frames, 0);
  final interval = 60.0 / bpm;
  var t = startSeconds;
  while (t + pulseSamples / sampleRate < seconds) {
    final start = (t * sampleRate).round();
    for (var i = 0; i < pulseSamples && start + i < frames; i++) {
      final env = 1 - i / pulseSamples;
      plane[start + i] =
          0.95 * env * math.sin(2 * math.pi * 200 * i / sampleRate);
    }
    t += interval;
  }
  return AudioBuffer.stereo(
    plane,
    List<double>.from(plane),
    sampleRate: sampleRate,
  );
}

List<double> interiorTimes(BeatSyncCutPlan plan) => [
  for (final point in plan.points)
    if (point.reason != BeatSyncCutReason.timelineStart &&
        point.reason != BeatSyncCutReason.timelineEnd)
      point.timeSeconds,
];

void expectTimes(
  List<double> actual,
  List<double> expected, {
  double tol = 1e-9,
}) {
  expect(
    actual.length,
    expected.length,
    reason: 'times=$actual expected=$expected',
  );
  for (var i = 0; i < expected.length; i++) {
    expect(actual[i], closeTo(expected[i], tol));
  }
}

void main() {
  const planner = BeatSyncCutPlanner();

  test('everyBeat cuts on each unique marker and keeps 0.5 s spacing', () {
    final markers = grid(start: 0.5, interval: 0.5, count: 8);
    final plan = planner.planFromMarkers(
      markers,
      totalDurationSec: 5.0,
      policy: BeatSyncCutPolicy(mode: BeatSyncCutMode.everyBeat),
    );
    expectTimes(interiorTimes(plan), [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0]);
    expect(plan.shotCount, 9);
    expect(plan.points.first.reason, BeatSyncCutReason.timelineStart);
    expect(plan.points.last.reason, BeatSyncCutReason.timelineEnd);
    expect(plan.stats.totalDurationSec, 5.0);
    for (final segment in plan.segments.skip(1).take(7)) {
      expect(segment.durationSeconds, closeTo(0.5, 1e-9));
    }
  });

  test('strongBeat measure-head mode keeps downbeats only', () {
    final markers = grid(start: 0.5, interval: 0.5, count: 8);
    final plan = planner.planFromMarkers(
      markers,
      totalDurationSec: 5.0,
      policy: BeatSyncCutPolicy(
        mode: BeatSyncCutMode.strongBeat,
        beatsPerMeasure: 4,
        strongBeatSelection: BeatSyncStrongBeatSelection.measureHead,
      ),
    );
    expectTimes(interiorTimes(plan), [0.5, 2.5]);
    for (final point in plan.points) {
      if (point.timeSeconds == 0.5 || point.timeSeconds == 2.5) {
        expect(point.reason, BeatSyncCutReason.strongBeat);
        expect(point.isStrongBeat, isTrue);
        expect(point.recommendedTransition, BeatSyncTransitionType.zoomPunch);
      }
    }
  });

  test('strongBeat threshold mode keeps only high-strength markers', () {
    final markers = [
      beat(0.5, strength: 1.0, confidence: 0.9),
      beat(1.0, strength: 0.2, confidence: 0.3),
      beat(1.5, strength: 0.15, confidence: 0.2),
      beat(2.0, strength: 0.95, confidence: 0.8),
      beat(2.5, strength: 0.1, confidence: 0.1),
    ];
    final plan = planner.planFromMarkers(
      markers,
      totalDurationSec: 3.0,
      policy: BeatSyncCutPolicy(
        mode: BeatSyncCutMode.strongBeat,
        strongBeatSelection: BeatSyncStrongBeatSelection.threshold,
        minStrongBeatStrength: 0.5,
        minStrongBeatConfidence: 0.6,
        strongBeatTransition: BeatSyncTransitionType.flash,
      ),
    );
    expectTimes(interiorTimes(plan), [0.5, 2.0]);
    for (final point in plan.points.where((p) => p.isStrongBeat)) {
      expect(point.recommendedTransition, BeatSyncTransitionType.flash);
    }
  });

  test('measure mode selects beatsPerMeasure heads', () {
    final markers = grid(start: 0.25, interval: 0.5, count: 9);
    final plan = planner.planFromMarkers(
      markers,
      totalDurationSec: 5.0,
      policy: BeatSyncCutPolicy(
        mode: BeatSyncCutMode.measure,
        beatsPerMeasure: 4,
      ),
    );
    // Indices 0, 4, 8 → 0.25, 2.25, 4.25
    expectTimes(interiorTimes(plan), [0.25, 2.25, 4.25]);
    for (final point in plan.points) {
      if (interiorTimes(plan).contains(point.timeSeconds)) {
        expect(point.reason, BeatSyncCutReason.measureHead);
        expect(point.isStrongBeat, isTrue);
      }
    }
  });

  test('halfBeat inserts deterministic midpoints between adjacent beats', () {
    final markers = grid(start: 0.5, interval: 0.5, count: 4);
    final plan = planner.planFromMarkers(
      markers,
      totalDurationSec: 3.0,
      policy: BeatSyncCutPolicy(mode: BeatSyncCutMode.halfBeat),
    );
    expectTimes(interiorTimes(plan), [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]);
    final halfs = plan.points.where(
      (p) => p.reason == BeatSyncCutReason.halfBeat,
    );
    expect(halfs.map((p) => p.timeSeconds).toList(), [0.75, 1.25, 1.75]);
    for (final point in halfs) {
      expect(point.isStrongBeat, isFalse);
      expect(point.recommendedTransition, BeatSyncTransitionType.hardCut);
    }
  });

  test('minShotDurationSec drops over-dense beats by merging forward', () {
    final markers = grid(start: 0.1, interval: 0.1, count: 20);
    final plan = planner.planFromMarkers(
      markers,
      totalDurationSec: 2.5,
      policy: BeatSyncCutPolicy(
        mode: BeatSyncCutMode.everyBeat,
        minShotDurationSec: 0.4,
      ),
    );
    final times = interiorTimes(plan);
    expect(times, isNotEmpty);
    expect(times.length, lessThan(markers.length));
    for (var i = 1; i < plan.points.length; i++) {
      expect(
        plan.points[i].timeSeconds - plan.points[i - 1].timeSeconds,
        greaterThanOrEqualTo(0.4 - 1e-9),
      );
    }
    // First kept interior should be the first marker that clears 0.4 from 0.
    expect(times.first, closeTo(0.4, 1e-9));
  });

  test('maxShotDurationSec splits long sparse gaps and marks the reason', () {
    final markers = [beat(0.5), beat(3.5)];
    final plan = planner.planFromMarkers(
      markers,
      totalDurationSec: 4.0,
      policy: BeatSyncCutPolicy(
        mode: BeatSyncCutMode.everyBeat,
        maxShotDurationSec: 1.0,
        splitTransition: BeatSyncTransitionType.crossDissolve,
      ),
    );
    final splits = plan.points
        .where((p) => p.reason == BeatSyncCutReason.maxDurationSplit)
        .toList();
    expect(splits, isNotEmpty);
    for (final point in splits) {
      expect(point.recommendedTransition, BeatSyncTransitionType.crossDissolve);
      expect(point.isStrongBeat, isFalse);
    }
    for (final segment in plan.segments) {
      expect(segment.durationSeconds, lessThanOrEqualTo(1.0 + 1e-9));
    }
    // The 3.0 s gap between 0.5 and 3.5 must be divided into 1 s pieces.
    final mid = plan.points
        .where((p) => p.timeSeconds > 0.5 && p.timeSeconds < 3.5)
        .toList();
    expect(mid.length, 2);
    expect(mid[0].timeSeconds, closeTo(1.5, 1e-9));
    expect(mid[1].timeSeconds, closeTo(2.5, 1e-9));
    expect(
      mid.every((p) => p.reason == BeatSyncCutReason.maxDurationSplit),
      isTrue,
    );
  });

  test('everyBeat downbeats receive the configured strong-beat transition', () {
    final markers = grid(start: 0.5, interval: 0.5, count: 4);
    final plan = planner.planFromMarkers(
      markers,
      totalDurationSec: 3.0,
      policy: BeatSyncCutPolicy(
        mode: BeatSyncCutMode.everyBeat,
        beatsPerMeasure: 4,
        strongBeatTransition: BeatSyncTransitionType.whipPan,
        regularTransition: BeatSyncTransitionType.hardCut,
      ),
    );
    final interior = [
      for (final point in plan.points)
        if (point.reason == BeatSyncCutReason.everyBeat) point,
    ];
    expect(interior, hasLength(4));
    expect(interior.first.isStrongBeat, isTrue);
    expect(
      interior.first.recommendedTransition,
      BeatSyncTransitionType.whipPan,
    );
    for (final point in interior.skip(1)) {
      expect(point.isStrongBeat, isFalse);
      expect(point.recommendedTransition, BeatSyncTransitionType.hardCut);
    }
  });

  test('shuffled and duplicate markers yield a deterministic ordered plan', () {
    final canonical = grid(start: 0.5, interval: 0.5, count: 6);
    final messy = <BeatMarker>[
      canonical[4],
      canonical[1],
      beat(1.0, strength: 0.1, confidence: 0.1), // weaker duplicate of 1.0
      canonical[5],
      canonical[0],
      canonical[2],
      canonical[3],
      canonical[1],
    ];
    final policy = BeatSyncCutPolicy(mode: BeatSyncCutMode.everyBeat);
    final clean = planner.planFromMarkers(
      canonical,
      totalDurationSec: 4.0,
      policy: policy,
    );
    final fromMessy = planner.planFromMarkers(
      messy,
      totalDurationSec: 4.0,
      policy: policy,
    );
    expect(jsonEncode(fromMessy.toJson()), jsonEncode(clean.toJson()));
    expectTimes(interiorTimes(fromMessy), [0.5, 1.0, 1.5, 2.0, 2.5, 3.0]);
    // The kept 1.0 s marker is the stronger first-grid one, not the 0.1 duplicate.
    final one = fromMessy.points.firstWhere((p) => p.timeSeconds == 1.0);
    expect(one.strength, 1.0);
    expect(one.confidence, 1.0);
    // Repeating the same call is bit-identical.
    final again = planner.planFromMarkers(
      messy,
      totalDurationSec: 4.0,
      policy: policy,
    );
    expect(jsonEncode(again.toJson()), jsonEncode(fromMessy.toJson()));
  });

  test('empty markers span the full duration and still honor max splits', () {
    final empty = planner.planFromMarkers(
      const [],
      totalDurationSec: 4.0,
      policy: BeatSyncCutPolicy(mode: BeatSyncCutMode.everyBeat),
    );
    expect(interiorTimes(empty), isEmpty);
    expect(empty.shotCount, 1);
    expect(empty.segments.single.durationSeconds, 4.0);
    expect(empty.stats.markerCount, 0);

    final split = planner.planFromMarkers(
      const [],
      totalDurationSec: 4.0,
      policy: BeatSyncCutPolicy(
        mode: BeatSyncCutMode.everyBeat,
        maxShotDurationSec: 1.0,
      ),
    );
    expect(split.shotCount, 4);
    expect(
      split.points.where((p) => p.reason == BeatSyncCutReason.maxDurationSplit),
      hasLength(3),
    );
    for (final segment in split.segments) {
      expect(segment.durationSeconds, closeTo(1.0, 1e-9));
    }
  });

  test('illegal policy, duration and sample-rate values are rejected', () {
    expect(
      () => BeatSyncCutPolicy(beatsPerMeasure: 0),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => BeatSyncCutPolicy(minShotDurationSec: -0.1),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => BeatSyncCutPolicy(minShotDurationSec: 1.0, maxShotDurationSec: 0.5),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => BeatSyncCutPolicy(minStrongBeatConfidence: 1.5),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => BeatSyncCutPolicy(timeEpsilonSec: 0),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => BeatSyncCutPolicy(maxShotDurationSec: double.nan),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => planner.planFromMarkers([beat(0.5)], totalDurationSec: 0),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => planner.planFromMarkers([
        beat(0.5),
      ], totalDurationSec: double.infinity),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => planner.planFromPcm(const [0.0, 0.0], sampleRate: 0),
      throwsA(isA<StudioException>()),
    );
    expect(
      () => BeatSyncCutPolicy.fromJson({'mode': 'not-a-mode'}),
      throwsA(isA<StudioException>()),
    );
  });

  test('policy and plan JSON round-trip without changing values', () {
    final policy = BeatSyncCutPolicy(
      mode: BeatSyncCutMode.halfBeat,
      beatsPerMeasure: 3,
      minShotDurationSec: 0.2,
      maxShotDurationSec: 2.0,
      minStrongBeatStrength: 0.4,
      minStrongBeatConfidence: 0.5,
      strongBeatSelection: BeatSyncStrongBeatSelection.thresholdOrMeasureHead,
      strongBeatTransition: BeatSyncTransitionType.flash,
      regularTransition: BeatSyncTransitionType.crossDissolve,
      splitTransition: BeatSyncTransitionType.whipPan,
      timeEpsilonSec: 1e-5,
    );
    final policyAgain = BeatSyncCutPolicy.fromJson(policy.toJson());
    expect(jsonEncode(policyAgain.toJson()), jsonEncode(policy.toJson()));

    final plan = planner.planFromMarkers(
      grid(start: 0.5, interval: 0.5, count: 8),
      totalDurationSec: 6.0,
      policy: policy,
    );
    final encoded = jsonEncode(plan.toJson());
    final decoded = BeatSyncCutPlan.fromJson(
      Map<String, Object?>.from(jsonDecode(encoded) as Map),
    );
    expect(jsonEncode(decoded.toJson()), encoded);
    expect(decoded.shotCount, plan.shotCount);
    expectTimes(interiorTimes(decoded), interiorTimes(plan));
  });

  test('planFromBuffer uses BeatMarkerDetector on a 120 BPM impulse train', () {
    const sr = 48000;
    const seconds = 4.0;
    final buffer = impulseTrain(bpm: 120, sampleRate: sr, seconds: seconds);
    final policy = BeatSyncCutPolicy(
      mode: BeatSyncCutMode.everyBeat,
      minShotDurationSec: 0.3,
    );
    final plan = planner.planFromBuffer(buffer, policy: policy);
    expect(plan.stats.markerCount, greaterThanOrEqualTo(5));
    expect(plan.shotCount, greaterThanOrEqualTo(5));
    final cuts = interiorTimes(plan);
    expect(cuts.length, greaterThanOrEqualTo(5));
    var maxError = 0.0;
    for (var i = 1; i < cuts.length; i++) {
      final error = (cuts[i] - cuts[i - 1] - 0.5).abs();
      if (error > maxError) maxError = error;
    }
    expect(maxError, lessThanOrEqualTo(0.030));
    final fromPcm = planner.planFromPcm(
      buffer.planes.first,
      sampleRate: sr,
      policy: policy,
    );
    expect(fromPcm.stats.markerCount, plan.stats.markerCount);
    expectTimes(interiorTimes(fromPcm), interiorTimes(plan), tol: 1e-12);
  });
}
