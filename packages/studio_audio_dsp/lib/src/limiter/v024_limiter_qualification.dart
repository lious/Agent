/// Pure-Dart V-024 / I-060 Slice 1 deterministic true-peak limiter
/// qualification harness and structured report model.
///
/// Web-safe: zero `dart:io`, zero `dart:ffi`, zero `package:flutter/`.
/// Honesty note:
/// - Does NOT flip `LimiterExportAdmission` or enable the limiter on the
///   default export path (`defaultExportUsesLimiter` stays `false`).
/// - Running this harness on Linux CPU only verifies Linux local CPU
///   determinism (`crossPlatformVerified` stays `false`).
library;

import 'dart:math' as math;

import '../buffer.dart';
import '../fixtures.dart';
import '../limiter.dart';
import '../limiter_stream.dart';

final class V024LimiterPresetCase {
  const V024LimiterPresetCase({
    required this.caseId,
    required this.ceilingDb,
    required this.lookaheadMs,
    required this.releaseMs,
    this.blockFrames = 512,
  });

  final String caseId;
  final double ceilingDb;
  final double lookaheadMs;
  final double releaseMs;
  final int blockFrames;

  int lookaheadSamplesAt(int sampleRate) =>
      math.max(0, (lookaheadMs * sampleRate / 1000.0).round());

  Map<String, Object?> toJson() => {
        'caseId': caseId,
        'ceilingDb': ceilingDb,
        'lookaheadMs': lookaheadMs,
        'releaseMs': releaseMs,
        'blockFrames': blockFrames,
      };
}

final class V024FixtureResult {
  const V024FixtureResult({
    required this.caseId,
    required this.signalName,
    required this.ceilingDb,
    required this.measuredTruePeakDbtp,
    required this.lengthDeltaSamples,
    required this.phaseErrorSamples,
    required this.hasNonFinite,
    required this.chunkedVsOneShotMaxDiff,
    required this.maxGainReductionDb,
    required this.passed,
  });

  final String caseId;
  final String signalName;
  final double ceilingDb;
  final double measuredTruePeakDbtp;
  final int lengthDeltaSamples;
  final int phaseErrorSamples;
  final bool hasNonFinite;
  final double chunkedVsOneShotMaxDiff;
  final double maxGainReductionDb;
  final bool passed;

  Map<String, Object?> toJson() => {
        'caseId': caseId,
        'signalName': signalName,
        'ceilingDb': ceilingDb,
        'measuredTruePeakDbtp': measuredTruePeakDbtp,
        'lengthDeltaSamples': lengthDeltaSamples,
        'phaseErrorSamples': phaseErrorSamples,
        'hasNonFinite': hasNonFinite,
        'chunkedVsOneShotMaxDiff': chunkedVsOneShotMaxDiff,
        'maxGainReductionDb': maxGainReductionDb,
        'passed': passed,
      };
}

final class V024QualificationReport {
  const V024QualificationReport({
    required this.sampleRate,
    required this.channels,
    required this.results,
    required this.allFixturesPassed,
  });

  final int sampleRate;
  final int channels;
  final List<V024FixtureResult> results;
  final bool allFixturesPassed;

  bool get defaultExportUsesLimiter => false;
  bool get verifiedOnLinuxCpuOnly => true;
  bool get crossPlatformVerified => false;
  bool get externalPaidOrGplDependency => false;
  String get licenseDisclosure => 'pure-dart-local-cpu-no-paid-api';

  Map<String, Object?> toJson() => {
        'sampleRate': sampleRate,
        'channels': channels,
        'allFixturesPassed': allFixturesPassed,
        'defaultExportUsesLimiter': defaultExportUsesLimiter,
        'verifiedOnLinuxCpuOnly': verifiedOnLinuxCpuOnly,
        'crossPlatformVerified': crossPlatformVerified,
        'externalPaidOrGplDependency': externalPaidOrGplDependency,
        'licenseDisclosure': licenseDisclosure,
        'results': [for (final r in results) r.toJson()],
      };
}

final class V024LimiterQualificationRunner {
  V024LimiterQualificationRunner({
    this.sampleRate = 48000,
    this.channels = 2,
    List<V024LimiterPresetCase>? presets,
  }) : presets = presets ?? defaultPresets;

  final int sampleRate;
  final int channels;
  final List<V024LimiterPresetCase> presets;

  static const List<V024LimiterPresetCase> defaultPresets = [
    V024LimiterPresetCase(
      caseId: 'broadcast-minus1dbtp-la5ms-rel100ms',
      ceilingDb: -1.0,
      lookaheadMs: 5.0,
      releaseMs: 100.0,
      blockFrames: 512,
    ),
    V024LimiterPresetCase(
      caseId: 'web-minus1p5dbtp-la10ms-rel50ms',
      ceilingDb: -1.5,
      lookaheadMs: 10.0,
      releaseMs: 50.0,
      blockFrames: 384,
    ),
    V024LimiterPresetCase(
      caseId: 'master-minus2dbtp-la0ms-rel100ms',
      ceilingDb: -2.0,
      lookaheadMs: 0.0,
      releaseMs: 100.0,
      blockFrames: 257,
    ),
  ];

  static AudioBuffer _overloadSineBurst({
    required double frequencyHz,
    required double peakDbFs,
    required int sampleRate,
    required int channels,
    int frames = 5760,
    int padFrames = 640,
  }) {
    final peak = math.pow(10, peakDbFs / 20.0).toDouble();
    final omega = 2 * math.pi * frequencyHz / sampleRate;
    final plane = <double>[
      for (var i = 0; i < frames; i++)
        (i < padFrames || i >= frames - padFrames)
            ? 0.0
            : peak * math.sin(omega * (i - padFrames)),
    ];
    return AudioBuffer(
      sampleRate: sampleRate,
      planes: [for (var c = 0; c < channels; c++) List<double>.from(plane)],
    );
  }

  static AudioBuffer _interSampleTruePeakSignal({
    required int sampleRate,
    required int channels,
    int frames = 4096,
  }) {
    // Alternating [+0.99, +0.99, -0.99, -0.99] creates > +2.9 dBTP inter-sample peaks.
    const pattern = <double>[0.99, 0.99, -0.99, -0.99];
    final plane = <double>[
      for (var i = 0; i < frames; i++)
        i < 512 || i >= frames - 512 ? 0.0 : pattern[i & 3],
    ];
    return AudioBuffer(
      sampleRate: sampleRate,
      planes: [for (var c = 0; c < channels; c++) List<double>.from(plane)],
    );
  }

  Map<String, AudioBuffer> _buildSignals() {
    return {
      'impulse_pulse': GoldenSignals.impulsePulse(
        sampleRate: sampleRate,
      ),
      'sine_440hz_under_ceiling': GoldenSignals.sine(
        frequencyHz: 440.0,
        peak: math.pow(10, -6.0 / 20.0).toDouble(),
        sampleRate: sampleRate,
        seconds: 0.12,
        channels: channels,
      ),
      'sine_997hz_under_ceiling': GoldenSignals.sine(
        frequencyHz: 997.0,
        peak: math.pow(10, -6.0 / 20.0).toDouble(),
        sampleRate: sampleRate,
        seconds: 0.12,
        channels: channels,
      ),
      'sine_overload_plus6dbfs': _overloadSineBurst(
        frequencyHz: 1000.0,
        peakDbFs: 6.0,
        sampleRate: sampleRate,
        channels: channels,
      ),
      'sine_overload_plus12dbfs': _overloadSineBurst(
        frequencyHz: 1000.0,
        peakDbFs: 12.0,
        sampleRate: sampleRate,
        channels: channels,
      ),
      'inter_sample_true_peak': _interSampleTruePeakSignal(
        sampleRate: sampleRate,
        channels: channels,
      ),
    };
  }

  V024QualificationReport runAll() {
    final signals = _buildSignals();
    final results = <V024FixtureResult>[];

    for (final preset in presets) {
      final node = TruePeakLimiterNode(
        lookaheadSamples: preset.lookaheadSamplesAt(sampleRate),
        releaseSeconds: preset.releaseMs / 1000.0,
        ceilingDbTp: preset.ceilingDb,
      );
      final stream = TruePeakLimiterStream(
        node: node,
        blockFrames: preset.blockFrames,
        ceilingDbTp: preset.ceilingDb,
      );

      for (final entry in signals.entries) {
        final (_, flushReport) = stream.processWithFlush(entry.value);
        final lengthDelta = flushReport.outputFrames - flushReport.inputFrames;
        final passed = !flushReport.hasNaN &&
            lengthDelta == 0 &&
            flushReport.phaseErrorSamples.abs() <= 1 &&
            flushReport.outputTruePeakDbTp.isFinite &&
            flushReport.outputTruePeakDbTp <= preset.ceilingDb + 0.1 &&
            flushReport.maxAbsDiffVsWholeBuffer <= 1e-6;

        results.add(
          V024FixtureResult(
            caseId: preset.caseId,
            signalName: entry.key,
            ceilingDb: preset.ceilingDb,
            measuredTruePeakDbtp: flushReport.outputTruePeakDbTp,
            lengthDeltaSamples: lengthDelta,
            phaseErrorSamples: flushReport.phaseErrorSamples,
            hasNonFinite: flushReport.hasNaN,
            chunkedVsOneShotMaxDiff: flushReport.maxAbsDiffVsWholeBuffer,
            maxGainReductionDb: flushReport.maxGainReductionDb,
            passed: passed,
          ),
        );
      }
    }

    return V024QualificationReport(
      sampleRate: sampleRate,
      channels: channels,
      results: List<V024FixtureResult>.unmodifiable(results),
      allFixturesPassed: results.every((r) => r.passed),
    );
  }
}
