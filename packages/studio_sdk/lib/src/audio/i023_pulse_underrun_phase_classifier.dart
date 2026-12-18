/// I-023 Slice 4: Pure-Dart PulseAudio startup / resume / seek / device-rebind
/// intermittent underrun phase classifier and recovery-window evaluator.
///
/// Pure Dart, Web-safe: zero `dart:io`, zero `dart:ffi`, zero
/// `package:flutter/`.
///
/// Honesty invariants:
/// - `clockSource` is strictly verified to be `'pulse-service-noninterpolated'`.
/// - `physicalPresentationVerified` is always `false` (software/null-sink
///   telemetry never claims physical speaker presentation).
/// - `i023Closed` is always `false` (a green soak or clean phase report never
///   closes I-023 on its own).
library;

import 'dart:math' as math;

const String i023ExpectedPulseClockSource = 'pulse-service-noninterpolated';

/// Lifecycle phase in which a PulseAudio telemetry sample was captured.
enum I023PulseLifecyclePhase {
  startup,
  resume,
  seek,
  deviceRebind,
  steadyState,
}

/// One immutable PulseAudio playback telemetry sample for phase classification.
final class I023PulsePhaseSample {
  const I023PulsePhaseSample({
    required this.phase,
    required this.timestampMs,
    required this.underflowCount,
    required this.presentedFrames,
    this.clockSource = i023ExpectedPulseClockSource,
    this.physicalPresentationVerified = false,
  });

  final I023PulseLifecyclePhase phase;
  final int timestampMs;
  final int underflowCount;
  final int presentedFrames;
  final String clockSource;
  final bool physicalPresentationVerified;
}

/// Per-phase aggregated underrun and recovery-window statistics.
final class I023PulsePhaseBucket {
  const I023PulsePhaseBucket({
    required this.phase,
    required this.sampleCount,
    required this.underrunEvents,
    required this.maxRecoveryMs,
    required this.unrecoveredStalls,
  });

  final I023PulseLifecyclePhase phase;
  final int sampleCount;
  final int underrunEvents;
  final int maxRecoveryMs;
  final int unrecoveredStalls;

  Map<String, Object?> toJson() => {
        'phase': phase.name,
        'sampleCount': sampleCount,
        'underrunEvents': underrunEvents,
        'maxRecoveryMs': maxRecoveryMs,
        'unrecoveredStalls': unrecoveredStalls,
      };
}

/// Structured honesty-bounded report produced by [I023PulseUnderrunPhaseClassifier].
final class I023PulseUnderrunPhaseReport {
  const I023PulseUnderrunPhaseReport({
    required this.totalSamples,
    required this.totalNewUnderruns,
    required this.maxRecoveryWindowMs,
    required this.unrecoveredStallDetected,
    required this.passed,
    required this.buckets,
  });

  final int totalSamples;
  final int totalNewUnderruns;
  final int maxRecoveryWindowMs;
  final bool unrecoveredStallDetected;
  final bool passed;
  final Map<I023PulseLifecyclePhase, I023PulsePhaseBucket> buckets;

  String get clockSource => i023ExpectedPulseClockSource;
  bool get physicalPresentationVerified => false;
  bool get i023Closed => false;
  bool get verifiedOnLinuxNullSinkOnly => true;

  I023PulsePhaseBucket bucketFor(I023PulseLifecyclePhase phase) =>
      buckets[phase]!;

  Map<String, Object?> toJson() => {
        'totalSamples': totalSamples,
        'totalNewUnderruns': totalNewUnderruns,
        'maxRecoveryWindowMs': maxRecoveryWindowMs,
        'unrecoveredStallDetected': unrecoveredStallDetected,
        'passed': passed,
        'clockSource': clockSource,
        'physicalPresentationVerified': physicalPresentationVerified,
        'i023Closed': i023Closed,
        'verifiedOnLinuxNullSinkOnly': verifiedOnLinuxNullSinkOnly,
        'buckets': {
          for (final phase in I023PulseLifecyclePhase.values)
            phase.name: buckets[phase]!.toJson(),
        },
      };
}

/// Pure-Dart fail-closed evaluator that buckets PulseAudio underrun deltas by
/// lifecycle phase and verifies post-underrun frame-presentation recovery.
final class I023PulseUnderrunPhaseClassifier {
  I023PulseUnderrunPhaseClassifier._();

  static I023PulseUnderrunPhaseReport evaluate(
    List<I023PulsePhaseSample> samples, {
    int maxRecoveryWindowMs = 250,
  }) {
    if (samples.isEmpty) {
      throw ArgumentError.value(samples, 'samples', 'must not be empty');
    }
    if (maxRecoveryWindowMs <= 0) {
      throw ArgumentError.value(
        maxRecoveryWindowMs,
        'maxRecoveryWindowMs',
        'must be > 0',
      );
    }

    final sampleCounts = <I023PulseLifecyclePhase, int>{
      for (final p in I023PulseLifecyclePhase.values) p: 0,
    };
    final underrunEvents = <I023PulseLifecyclePhase, int>{
      for (final p in I023PulseLifecyclePhase.values) p: 0,
    };
    final maxRecovery = <I023PulseLifecyclePhase, int>{
      for (final p in I023PulseLifecyclePhase.values) p: 0,
    };
    final unrecoveredStalls = <I023PulseLifecyclePhase, int>{
      for (final p in I023PulseLifecyclePhase.values) p: 0,
    };

    int? prevTs;
    int? prevUnderflows;
    int? prevFrames;

    // Active underrun episode awaiting presentedFrames advancement.
    I023PulseLifecyclePhase? openEpisodePhase;
    int? openEpisodeStartMs;
    int? openEpisodeBaselineFrames;

    var totalNewUnderruns = 0;

    for (var i = 0; i < samples.length; i++) {
      final s = samples[i];
      if (s.clockSource != i023ExpectedPulseClockSource) {
        throw ArgumentError.value(
          s.clockSource,
          'samples[$i].clockSource',
          'expected $i023ExpectedPulseClockSource',
        );
      }
      if (s.physicalPresentationVerified) {
        throw ArgumentError.value(
          s.physicalPresentationVerified,
          'samples[$i].physicalPresentationVerified',
          'software/null-sink telemetry must keep physicalPresentationVerified == false',
        );
      }
      if (s.timestampMs < 0) {
        throw ArgumentError.value(
          s.timestampMs,
          'samples[$i].timestampMs',
          'must be >= 0',
        );
      }
      if (s.underflowCount < 0) {
        throw ArgumentError.value(
          s.underflowCount,
          'samples[$i].underflowCount',
          'must be >= 0',
        );
      }
      if (s.presentedFrames < 0) {
        throw ArgumentError.value(
          s.presentedFrames,
          'samples[$i].presentedFrames',
          'must be >= 0',
        );
      }

      if (prevTs != null && s.timestampMs < prevTs) {
        throw ArgumentError.value(
          s.timestampMs,
          'samples[$i].timestampMs',
          'must be monotonically non-decreasing (prev=$prevTs)',
        );
      }
      if (prevUnderflows != null && s.underflowCount < prevUnderflows) {
        throw ArgumentError.value(
          s.underflowCount,
          'samples[$i].underflowCount',
          'must be monotonically non-decreasing (prev=$prevUnderflows)',
        );
      }
      if (prevFrames != null && s.presentedFrames < prevFrames) {
        throw ArgumentError.value(
          s.presentedFrames,
          'samples[$i].presentedFrames',
          'must be monotonically non-decreasing (prev=$prevFrames)',
        );
      }

      sampleCounts[s.phase] = sampleCounts[s.phase]! + 1;

      final underrunDelta =
          prevUnderflows == null ? s.underflowCount : s.underflowCount - prevUnderflows;

      if (openEpisodePhase != null &&
          s.presentedFrames > openEpisodeBaselineFrames!) {
        final recoveryMs = s.timestampMs - openEpisodeStartMs!;
        maxRecovery[openEpisodePhase] = math.max(
          maxRecovery[openEpisodePhase]!,
          recoveryMs,
        );
        if (recoveryMs > maxRecoveryWindowMs) {
          unrecoveredStalls[openEpisodePhase] =
              unrecoveredStalls[openEpisodePhase]! + 1;
        }
        openEpisodePhase = null;
        openEpisodeStartMs = null;
        openEpisodeBaselineFrames = null;
      }

      if (underrunDelta > 0) {
        totalNewUnderruns += underrunDelta;
        underrunEvents[s.phase] = underrunEvents[s.phase]! + underrunDelta;

        if (openEpisodePhase == null) {
          openEpisodePhase = s.phase;
          openEpisodeStartMs = s.timestampMs;
          openEpisodeBaselineFrames = s.presentedFrames;
        }
      }

      prevTs = s.timestampMs;
      prevUnderflows = s.underflowCount;
      prevFrames = s.presentedFrames;
    }

    // If an underrun episode never saw presentedFrames advance before stream end,
    // classify it as an unrecovered stall.
    if (openEpisodePhase != null) {
      final elapsedMs = samples.last.timestampMs - openEpisodeStartMs!;
      maxRecovery[openEpisodePhase] = math.max(
        maxRecovery[openEpisodePhase]!,
        elapsedMs,
      );
      unrecoveredStalls[openEpisodePhase] =
          unrecoveredStalls[openEpisodePhase]! + 1;
    }

    final buckets = <I023PulseLifecyclePhase, I023PulsePhaseBucket>{
      for (final phase in I023PulseLifecyclePhase.values)
        phase: I023PulsePhaseBucket(
          phase: phase,
          sampleCount: sampleCounts[phase]!,
          underrunEvents: underrunEvents[phase]!,
          maxRecoveryMs: maxRecovery[phase]!,
          unrecoveredStalls: unrecoveredStalls[phase]!,
        ),
    };

    final unrecoveredStallDetected = buckets.values.any(
      (b) => b.unrecoveredStalls > 0,
    );

    return I023PulseUnderrunPhaseReport(
      totalSamples: samples.length,
      totalNewUnderruns: totalNewUnderruns,
      maxRecoveryWindowMs: maxRecoveryWindowMs,
      unrecoveredStallDetected: unrecoveredStallDetected,
      passed: !unrecoveredStallDetected,
      buckets: Map.unmodifiable(buckets),
    );
  }
}
