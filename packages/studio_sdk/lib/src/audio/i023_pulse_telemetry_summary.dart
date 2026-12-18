/// Pure-Dart read-only telemetry aggregator for I-023 PulseAudio soak tests.
///
/// Zero `dart:io`, zero `dart:ffi`, zero `package:flutter/`.
/// Enforces fail-closed invariants and honest Linux null-sink scope reporting:
/// a passing soak summary NEVER claims real-hardware acceptance or I-023 closure.
const String kI023ExpectedPulseClockSource = 'pulse-service-noninterpolated';

final class I023PulseSnapshotSample {
  const I023PulseSnapshotSample({
    required this.underruns,
    required this.underflowIndexBytes,
    required this.writableBytesAtUnderflow,
    required this.uncorkPrefillElapsedUsec,
    required this.clockSource,
    required this.physicalPresentationVerified,
    required this.fault,
  });

  factory I023PulseSnapshotSample.fromSnapshot(Map<String, Object?> snapshot) {
    int readInt(String key, int fallback) {
      final value = snapshot[key];
      if (value is int) return value;
      if (value is num) return value.toInt();
      return fallback;
    }

    final rawFault = snapshot['fault'];
    final fault = rawFault == null
        ? null
        : (rawFault.toString().trim().isEmpty ? null : rawFault.toString());

    final rawClock = snapshot['clockSource'];
    final clockSource = rawClock is String ? rawClock : '';

    final rawPhysical = snapshot['physicalPresentationVerified'];
    // Fail-closed: anything other than explicit `false` is treated as claiming/invalid.
    final physicalPresentationVerified = rawPhysical is bool ? rawPhysical : true;

    return I023PulseSnapshotSample(
      underruns: readInt('underruns', -1),
      underflowIndexBytes: readInt('underflowIndexBytes', -1),
      writableBytesAtUnderflow: readInt('writableBytesAtUnderflow', -1),
      uncorkPrefillElapsedUsec: readInt('uncorkPrefillElapsedUsec', -1),
      clockSource: clockSource,
      physicalPresentationVerified: physicalPresentationVerified,
      fault: fault,
    );
  }

  final int underruns;
  final int underflowIndexBytes;
  final int writableBytesAtUnderflow;
  final int uncorkPrefillElapsedUsec;
  final String clockSource;
  final bool physicalPresentationVerified;
  final String? fault;

  Map<String, Object?> toJson() => <String, Object?>{
        'underruns': underruns,
        'underflowIndexBytes': underflowIndexBytes,
        'writableBytesAtUnderflow': writableBytesAtUnderflow,
        'uncorkPrefillElapsedUsec': uncorkPrefillElapsedUsec,
        'clockSource': clockSource,
        'physicalPresentationVerified': physicalPresentationVerified,
        'fault': fault,
      };
}

final class I023PulseSoakSummary {
  const I023PulseSoakSummary({
    required this.sampleCount,
    required this.totalUnderruns,
    required this.faultCount,
    required this.maxUncorkPrefillElapsedUsec,
    required this.minWritableBytesAtUnderflow,
    required this.allClockSourcesNonInterpolated,
    required this.anyPhysicalPresentationClaimed,
    required this.passed,
  });

  final int sampleCount;
  final int totalUnderruns;
  final int faultCount;
  final int maxUncorkPrefillElapsedUsec;
  final int? minWritableBytesAtUnderflow;
  final bool allClockSourcesNonInterpolated;
  final bool anyPhysicalPresentationClaimed;
  final bool passed;

  // Fixed honesty flags: Linux null-sink soak never closes I-023 or proves hardware.
  bool get verifiedOnLinuxNullSinkOnly => true;
  bool get realHardwareAccepted => false;
  bool get i023Closed => false;

  Map<String, Object?> toJson() => <String, Object?>{
        'sampleCount': sampleCount,
        'totalUnderruns': totalUnderruns,
        'faultCount': faultCount,
        'maxUncorkPrefillElapsedUsec': maxUncorkPrefillElapsedUsec,
        'minWritableBytesAtUnderflow': minWritableBytesAtUnderflow,
        'allClockSourcesNonInterpolated': allClockSourcesNonInterpolated,
        'anyPhysicalPresentationClaimed': anyPhysicalPresentationClaimed,
        'passed': passed,
        'verifiedOnLinuxNullSinkOnly': verifiedOnLinuxNullSinkOnly,
        'realHardwareAccepted': realHardwareAccepted,
        'i023Closed': i023Closed,
      };
}

abstract final class I023PulseTelemetryAggregator {
  static I023PulseSoakSummary summarize(
    Iterable<Map<String, Object?>> snapshots,
  ) {
    var sampleCount = 0;
    var totalUnderruns = 0;
    var faultCount = 0;
    var maxUncorkPrefillElapsedUsec = -1;
    int? minWritableBytesAtUnderflow;
    var allClockSourcesNonInterpolated = true;
    var anyPhysicalPresentationClaimed = false;
    var anyNegativeUnderrunField = false;

    for (final raw in snapshots) {
      final sample = I023PulseSnapshotSample.fromSnapshot(raw);
      sampleCount++;

      if (sample.underruns < 0) {
        anyNegativeUnderrunField = true;
      } else {
        totalUnderruns += sample.underruns;
      }

      if (sample.fault != null) {
        faultCount++;
      }

      if (sample.uncorkPrefillElapsedUsec > maxUncorkPrefillElapsedUsec) {
        maxUncorkPrefillElapsedUsec = sample.uncorkPrefillElapsedUsec;
      }

      if (sample.writableBytesAtUnderflow >= 0) {
        if (minWritableBytesAtUnderflow == null ||
            sample.writableBytesAtUnderflow < minWritableBytesAtUnderflow) {
          minWritableBytesAtUnderflow = sample.writableBytesAtUnderflow;
        }
      }

      if (sample.clockSource != kI023ExpectedPulseClockSource) {
        allClockSourcesNonInterpolated = false;
      }

      if (sample.physicalPresentationVerified) {
        anyPhysicalPresentationClaimed = true;
      }
    }

    final passed = sampleCount > 0 &&
        !anyNegativeUnderrunField &&
        totalUnderruns == 0 &&
        faultCount == 0 &&
        allClockSourcesNonInterpolated &&
        !anyPhysicalPresentationClaimed;

    return I023PulseSoakSummary(
      sampleCount: sampleCount,
      totalUnderruns: totalUnderruns,
      faultCount: faultCount,
      maxUncorkPrefillElapsedUsec: maxUncorkPrefillElapsedUsec,
      minWritableBytesAtUnderflow: minWritableBytesAtUnderflow,
      allClockSourcesNonInterpolated: allClockSourcesNonInterpolated,
      anyPhysicalPresentationClaimed: anyPhysicalPresentationClaimed,
      passed: passed,
    );
  }
}
