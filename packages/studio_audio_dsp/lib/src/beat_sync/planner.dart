/// Deterministic beat-sync cut planner built on [BeatMarkerDetector].
/// Pure Dart, web-safe: no dart:io.
library;

import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import '../beat_detector.dart';
import '../buffer.dart';
import '../codes.dart';
import 'plan.dart';
import 'policy.dart';

final class _Candidate {
  const _Candidate({
    required this.timeSeconds,
    required this.reason,
    required this.isStrongBeat,
    required this.transition,
    this.strength,
    this.confidence,
    this.sourceSampleIndex,
  });

  final double timeSeconds;
  final BeatSyncCutReason reason;
  final bool isStrongBeat;
  final BeatSyncTransitionType transition;
  final double? strength;
  final double? confidence;
  final int? sourceSampleIndex;

  BeatSyncCutPoint toPoint() => BeatSyncCutPoint(
    timeSeconds: timeSeconds,
    reason: reason,
    recommendedTransition: transition,
    isStrongBeat: isStrongBeat,
    strength: strength,
    confidence: confidence,
    sourceSampleIndex: sourceSampleIndex,
  );
}

/// Plans a deterministic cut timeline from PCM or already-detected markers.
final class BeatSyncCutPlanner {
  const BeatSyncCutPlanner({this.detector});

  /// Optional detector used by [planFromBuffer] / [planFromPcm].
  /// When null, a default [BeatMarkerDetector] is constructed per call.
  final BeatMarkerDetector? detector;

  /// Detect beats on [buffer] and plan cuts under [policy].
  BeatSyncCutPlan planFromBuffer(
    AudioBuffer buffer, {
    BeatSyncCutPolicy? policy,
    BeatMarkerDetector? detector,
  }) {
    if (buffer.sampleRate <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'beatSync.sampleRate');
    }
    final resolved = policy ?? BeatSyncCutPolicy.standard;
    resolved.validate();
    final used = detector ?? this.detector ?? BeatMarkerDetector();
    final markers = used.detect(buffer);
    final duration = buffer.frames / buffer.sampleRate;
    return planFromMarkers(
      markers,
      totalDurationSec: duration,
      policy: resolved,
    );
  }

  /// Detect beats from mono PCM samples at [sampleRate] and plan cuts.
  BeatSyncCutPlan planFromPcm(
    List<double> pcm, {
    required int sampleRate,
    BeatSyncCutPolicy? policy,
    BeatMarkerDetector? detector,
  }) {
    if (sampleRate <= 0) {
      throw const StudioException(dspUnsupportedLayout, 'beatSync.sampleRate');
    }
    final buffer = AudioBuffer(sampleRate: sampleRate, planes: [pcm]);
    return planFromBuffer(buffer, policy: policy, detector: detector);
  }

  /// Plan cuts from already-detected [markers] spanning [totalDurationSec].
  ///
  /// Input order is ignored: markers are sorted, de-duplicated, and
  /// clipped to `[0, totalDurationSec]`. The returned plan is always
  /// ordered by time.
  BeatSyncCutPlan planFromMarkers(
    List<BeatMarker> markers, {
    required double totalDurationSec,
    BeatSyncCutPolicy? policy,
  }) {
    final resolved = policy ?? BeatSyncCutPolicy.standard;
    resolved.validate();
    if (!totalDurationSec.isFinite || totalDurationSec <= 0) {
      throw const StudioException(
        dspUnsupportedLayout,
        'beatSync.totalDurationSec',
      );
    }

    final beats = _sanitizeMarkers(markers, totalDurationSec, resolved);
    final candidates = _candidates(beats, resolved);
    final points = _applyDurationConstraints(
      candidates,
      totalDurationSec,
      resolved,
    );
    final segments = _segments(points);
    final stats = _stats(
      markerCount: beats.length,
      points: points,
      segments: segments,
      totalDurationSec: totalDurationSec,
    );
    return BeatSyncCutPlan(
      points: points,
      segments: segments,
      stats: stats,
      policy: resolved,
      totalDurationSec: totalDurationSec,
    );
  }

  List<BeatMarker> _sanitizeMarkers(
    List<BeatMarker> markers,
    double totalDurationSec,
    BeatSyncCutPolicy policy,
  ) {
    final eps = policy.timeEpsilonSec;
    final filtered = <BeatMarker>[];
    for (final marker in markers) {
      if (!marker.timeSeconds.isFinite) continue;
      if (marker.timeSeconds < -eps) continue;
      if (marker.timeSeconds > totalDurationSec + eps) continue;
      final time = marker.timeSeconds < 0
          ? 0.0
          : (marker.timeSeconds > totalDurationSec
                ? totalDurationSec
                : marker.timeSeconds);
      filtered.add(
        BeatMarker(
          timeSeconds: time,
          sampleIndex: marker.sampleIndex,
          strength: marker.strength,
          confidence: marker.confidence,
        ),
      );
    }
    filtered.sort((a, b) {
      final time = a.timeSeconds.compareTo(b.timeSeconds);
      if (time != 0) return time;
      final strength = b.strength.compareTo(a.strength);
      if (strength != 0) return strength;
      return b.confidence.compareTo(a.confidence);
    });
    final unique = <BeatMarker>[];
    for (final marker in filtered) {
      if (unique.isEmpty ||
          (marker.timeSeconds - unique.last.timeSeconds).abs() > eps) {
        unique.add(marker);
      }
    }
    return unique;
  }

  List<bool> _strongMask(List<BeatMarker> beats, BeatSyncCutPolicy policy) {
    return [for (var i = 0; i < beats.length; i++) _isStrong(beats, i, policy)];
  }

  bool _isStrong(List<BeatMarker> beats, int index, BeatSyncCutPolicy policy) {
    final isHead = index % policy.beatsPerMeasure == 0;
    final marker = beats[index];
    final hasExplicitThreshold =
        policy.minStrongBeatStrength > 0 || policy.minStrongBeatConfidence > 0;
    final meetsThreshold =
        hasExplicitThreshold &&
        marker.strength >= policy.minStrongBeatStrength &&
        marker.confidence >= policy.minStrongBeatConfidence;
    switch (policy.strongBeatSelection) {
      case BeatSyncStrongBeatSelection.measureHead:
        return isHead;
      case BeatSyncStrongBeatSelection.threshold:
        return meetsThreshold;
      case BeatSyncStrongBeatSelection.thresholdOrMeasureHead:
        return isHead || meetsThreshold;
    }
  }

  List<_Candidate> _candidates(
    List<BeatMarker> beats,
    BeatSyncCutPolicy policy,
  ) {
    final strong = _strongMask(beats, policy);
    final out = <_Candidate>[];
    void addBeat(int i, BeatSyncCutReason reason) {
      final marker = beats[i];
      final isStrong = strong[i];
      out.add(
        _Candidate(
          timeSeconds: marker.timeSeconds,
          reason: reason,
          isStrongBeat: isStrong,
          transition: isStrong
              ? policy.strongBeatTransition
              : policy.regularTransition,
          strength: marker.strength,
          confidence: marker.confidence,
          sourceSampleIndex: marker.sampleIndex,
        ),
      );
    }

    switch (policy.mode) {
      case BeatSyncCutMode.everyBeat:
        for (var i = 0; i < beats.length; i++) {
          addBeat(i, BeatSyncCutReason.everyBeat);
        }
      case BeatSyncCutMode.strongBeat:
        for (var i = 0; i < beats.length; i++) {
          if (strong[i]) addBeat(i, BeatSyncCutReason.strongBeat);
        }
      case BeatSyncCutMode.measure:
        for (var i = 0; i < beats.length; i++) {
          if (i % policy.beatsPerMeasure == 0) {
            addBeat(i, BeatSyncCutReason.measureHead);
          }
        }
      case BeatSyncCutMode.halfBeat:
        for (var i = 0; i < beats.length; i++) {
          addBeat(i, BeatSyncCutReason.everyBeat);
          if (i + 1 < beats.length) {
            final mid = (beats[i].timeSeconds + beats[i + 1].timeSeconds) / 2;
            out.add(
              _Candidate(
                timeSeconds: mid,
                reason: BeatSyncCutReason.halfBeat,
                isStrongBeat: false,
                transition: policy.regularTransition,
              ),
            );
          }
        }
    }
    out.sort((a, b) => a.timeSeconds.compareTo(b.timeSeconds));
    return out;
  }

  List<BeatSyncCutPoint> _applyDurationConstraints(
    List<_Candidate> candidates,
    double totalDurationSec,
    BeatSyncCutPolicy policy,
  ) {
    final eps = policy.timeEpsilonSec;
    final start = BeatSyncCutPoint(
      timeSeconds: 0,
      reason: BeatSyncCutReason.timelineStart,
      recommendedTransition: policy.regularTransition,
    );
    final end = BeatSyncCutPoint(
      timeSeconds: totalDurationSec,
      reason: BeatSyncCutReason.timelineEnd,
      recommendedTransition: policy.regularTransition,
    );

    final interior = <BeatSyncCutPoint>[];
    for (final candidate in candidates) {
      if (candidate.timeSeconds <= eps) {
        // A beat landing on t=0 is absorbed into the start sentinel,
        // preserving strong-beat metadata for the opening cut.
        continue;
      }
      if (candidate.timeSeconds >= totalDurationSec - eps) continue;
      interior.add(candidate.toPoint());
    }

    final kept = <BeatSyncCutPoint>[start];
    for (final point in interior) {
      if (point.timeSeconds - kept.last.timeSeconds + eps <
          policy.minShotDurationSec) {
        continue;
      }
      kept.add(point);
    }

    if (totalDurationSec - kept.last.timeSeconds + eps <
            policy.minShotDurationSec &&
        kept.length > 1) {
      kept.removeLast();
    }
    if (kept.last.reason != BeatSyncCutReason.timelineEnd) {
      kept.add(end);
    }

    return _splitLongGaps(kept, policy);
  }

  List<BeatSyncCutPoint> _splitLongGaps(
    List<BeatSyncCutPoint> points,
    BeatSyncCutPolicy policy,
  ) {
    final maxShot = policy.maxShotDurationSec;
    if (maxShot == null) return points;
    final eps = policy.timeEpsilonSec;
    final out = <BeatSyncCutPoint>[points.first];
    for (var i = 1; i < points.length; i++) {
      final previous = out.last;
      final next = points[i];
      final gap = next.timeSeconds - previous.timeSeconds;
      if (gap > maxShot + eps) {
        final splits = (gap / maxShot).ceil();
        for (var k = 1; k < splits; k++) {
          final time = previous.timeSeconds + gap * k / splits;
          out.add(
            BeatSyncCutPoint(
              timeSeconds: time,
              reason: BeatSyncCutReason.maxDurationSplit,
              recommendedTransition: policy.splitTransition,
            ),
          );
        }
      }
      out.add(next);
    }
    return out;
  }

  List<BeatSyncShotSegment> _segments(List<BeatSyncCutPoint> points) {
    final segments = <BeatSyncShotSegment>[];
    for (var i = 0; i + 1 < points.length; i++) {
      final start = points[i];
      final end = points[i + 1];
      segments.add(
        BeatSyncShotSegment(
          index: i,
          startSeconds: start.timeSeconds,
          endSeconds: end.timeSeconds,
          startReason: start.reason,
          endReason: end.reason,
          entryTransition: start.recommendedTransition,
          startsOnStrongBeat: start.isStrongBeat,
        ),
      );
    }
    return segments;
  }

  BeatSyncCutPlanStats _stats({
    required int markerCount,
    required List<BeatSyncCutPoint> points,
    required List<BeatSyncShotSegment> segments,
    required double totalDurationSec,
  }) {
    var minShot = 0.0;
    var maxShot = 0.0;
    var sum = 0.0;
    if (segments.isNotEmpty) {
      minShot = segments.first.durationSeconds;
      maxShot = segments.first.durationSeconds;
      for (final segment in segments) {
        final duration = segment.durationSeconds;
        sum += duration;
        minShot = math.min(minShot, duration);
        maxShot = math.max(maxShot, duration);
      }
    }
    final interior = points.length >= 2 ? points.length - 2 : 0;
    return BeatSyncCutPlanStats(
      markerCount: markerCount,
      cutPointCount: points.length,
      interiorCutCount: interior,
      shotCount: segments.length,
      totalDurationSec: totalDurationSec,
      minShotDurationSec: minShot,
      maxShotDurationSec: maxShot,
      meanShotDurationSec: segments.isEmpty ? 0 : sum / segments.length,
    );
  }
}
