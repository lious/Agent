/// V-024 / I-060 Slice 2: Pure-Dart multi-track bus-mix + two-pass LUFS
/// normalization + optional true-peak limiter preview/export parity harness.
///
/// Division of responsibility (zero DSP duplication):
/// - [AudioMixerGraph] (`mixer.dart`) owns multi-track fader/pan/mute/solo bus
///   summing; this harness composes it directly without re-implementing mixing.
/// - [LoudnessMeter] / [LoudnessNormalizer] (`loudness_meter.dart`,
///   `normalizer.dart`) own ITU-R BS.1770 loudness analysis and gain staging.
/// - [applyProgramLimiterAfterBusMix] (`program_limiter_after_bus_mix.dart`)
///   owns the default-off interleaved post-mix hook; this harness verifies its
///   `limiterEnabled: false` bypass is bit-identical (`0.0` sample delta).
/// - [TruePeakLimiterStream] (`limiter_stream.dart`) owns causal lookahead
///   chunked limiting; this harness verifies preview chunk sizes (256 / 512
///   frames) vs export chunk size (4096 frames) vs one-shot whole-buffer parity.
///
/// Pure Dart, Web-safe: zero `dart:io`, zero `dart:ffi`, zero `package:flutter/`.
/// Local Linux CPU evidence only — never flips the official [LimiterExportAdmission]
/// gate (`defaultExportUsesLimiter == false`, `officialGateFlipped == false`).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../buffer.dart';
import '../dsp_math.dart';
import '../limiter.dart';
import '../limiter_stream.dart';
import '../loudness_meter.dart';
import '../mixer.dart';
import '../program_limiter_after_bus_mix.dart';

/// One deterministic commercial bus-mix + loudness + limiter scenario.
final class V024BusMixScenario {
  const V024BusMixScenario({
    required this.scenarioId,
    required this.targetLufs,
    required this.ceilingDb,
    required this.lookaheadMs,
    required this.releaseMs,
  });

  final String scenarioId;
  final double targetLufs;
  final double ceilingDb;
  final double lookaheadMs;
  final double releaseMs;

  static const List<V024BusMixScenario> defaultScenarios = [
    V024BusMixScenario(
      scenarioId: 'web-minus14lufs-minus1dbtp',
      targetLufs: -14.0,
      ceilingDb: -1.0,
      lookaheadMs: 5.0,
      releaseMs: 100.0,
    ),
    V024BusMixScenario(
      scenarioId: 'podcast-minus16lufs-minus1p5dbtp',
      targetLufs: -16.0,
      ceilingDb: -1.5,
      lookaheadMs: 10.0,
      releaseMs: 50.0,
    ),
    V024BusMixScenario(
      scenarioId: 'broadcast-minus23lufs-minus2dbtp',
      targetLufs: -23.0,
      ceilingDb: -2.0,
      lookaheadMs: 5.0,
      releaseMs: 100.0,
    ),
  ];
}

/// Measured parity and fidelity metrics for one [V024BusMixScenario].
final class V024BusMixParityResult {
  const V024BusMixParityResult({
    required this.scenarioId,
    required this.targetLufs,
    required this.integratedLufs,
    required this.ceilingDb,
    required this.measuredTruePeakDbtp,
    required this.preview256VsOneShotMaxDiff,
    required this.preview512VsExport4096MaxDiff,
    required this.lengthDeltaSamples,
    required this.hasNonFinite,
    required this.bypassMaxDiff,
    required this.manualGainPreserved,
    required this.passed,
  });

  final String scenarioId;
  final double targetLufs;
  final double integratedLufs;
  final double ceilingDb;
  final double measuredTruePeakDbtp;
  final double preview256VsOneShotMaxDiff;
  final double preview512VsExport4096MaxDiff;
  final int lengthDeltaSamples;
  final bool hasNonFinite;
  final double bypassMaxDiff;
  final bool manualGainPreserved;
  final bool passed;

  Map<String, Object?> toJson() => {
        'scenarioId': scenarioId,
        'targetLufs': targetLufs,
        'integratedLufs': integratedLufs,
        'ceilingDb': ceilingDb,
        'measuredTruePeakDbtp': measuredTruePeakDbtp,
        'preview256VsOneShotMaxDiff': preview256VsOneShotMaxDiff,
        'preview512VsExport4096MaxDiff': preview512VsExport4096MaxDiff,
        'lengthDeltaSamples': lengthDeltaSamples,
        'hasNonFinite': hasNonFinite,
        'bypassMaxDiff': bypassMaxDiff,
        'manualGainPreserved': manualGainPreserved,
        'passed': passed,
      };
}

/// Aggregate deterministic report for V-024 / I-060 Slice 2.
final class V024BusMixParityReport {
  const V024BusMixParityReport({
    required this.sampleRate,
    required this.channels,
    required this.results,
    required this.allScenariosPassed,
  });

  final int sampleRate;
  final int channels;
  final List<V024BusMixParityResult> results;
  final bool allScenariosPassed;

  /// Honesty flags: never flip official gate or claim 6-platform acceptance.
  bool get defaultExportUsesLimiter => false;
  bool get officialGateFlipped => false;
  bool get verifiedOnLinuxCpuOnly => true;
  bool get crossPlatformVerified => false;
  bool get externalPaidOrGplDependency => false;
  String get licenseDisclosure => 'pure-dart-local-cpu-no-paid-api';

  Map<String, Object?> toJson() => {
        'sampleRate': sampleRate,
        'channels': channels,
        'allScenariosPassed': allScenariosPassed,
        'defaultExportUsesLimiter': defaultExportUsesLimiter,
        'officialGateFlipped': officialGateFlipped,
        'verifiedOnLinuxCpuOnly': verifiedOnLinuxCpuOnly,
        'crossPlatformVerified': crossPlatformVerified,
        'externalPaidOrGplDependency': externalPaidOrGplDependency,
        'licenseDisclosure': licenseDisclosure,
        'results': [for (final r in results) r.toJson()],
      };
}

/// Pure-Dart runner verifying preview/export bus-mix parity and bypass fidelity.
final class V024BusMixParityRunner {
  const V024BusMixParityRunner({
    this.sampleRate = 48000,
    this.channels = 2,
    this.scenarios = V024BusMixScenario.defaultScenarios,
  });

  final int sampleRate;
  final int channels;
  final List<V024BusMixScenario> scenarios;

  V024BusMixParityReport runAll() {
    final results = <V024BusMixParityResult>[];
    for (final scenario in scenarios) {
      results.add(_runScenario(scenario));
    }
    return V024BusMixParityReport(
      sampleRate: sampleRate,
      channels: channels,
      results: List.unmodifiable(results),
      allScenariosPassed: results.every((r) => r.passed),
    );
  }

  V024BusMixParityResult _runScenario(V024BusMixScenario scenario) {
    final frames = sampleRate; // 1.0s @ 48 kHz for stable BS.1770 integrated LUFS
    final dialogue = _deterministicTone(
      frequencyHz: 440.0,
      amplitude: 0.22,
      frames: frames,
      phaseOffset: 0.0,
    );
    final musicBed = _deterministicTone(
      frequencyHz: 220.0,
      amplitude: 0.14,
      frames: frames,
      phaseOffset: 0.35,
    );
    final mutedScratch = _deterministicTone(
      frequencyHz: 1000.0,
      amplitude: 0.90,
      frames: frames,
      phaseOffset: 0.0,
    );

    final dialogueBefore = _snapshotPlanes(dialogue);
    final musicBefore = _snapshotPlanes(musicBed);

    final dialogueTrack = MixerTrack(
      id: 'dialogue',
      faderDb: -1.5,
      pan: -0.1,
    );
    final musicTrack = MixerTrack(
      id: 'music_bed',
      faderDb: -6.0,
      pan: 0.15,
    );
    final mutedTrack = MixerTrack(
      id: 'scratch_muted',
      faderDb: 0.0,
      muted: true,
    );

    final mixer = AudioMixerGraph(
      sampleRate: sampleRate,
      tracks: [dialogueTrack, musicTrack, mutedTrack],
    );

    final mixResult = mixer.mix({
      'dialogue': dialogue,
      'music_bed': musicBed,
      'scratch_muted': mutedScratch,
    }, frames: frames);

    // Verify default-off bypass via applyProgramLimiterAfterBusMix (0.0 diff).
    final interleaved = _interleaveStereo(mixResult.master);
    final bypassResult = applyProgramLimiterAfterBusMix(
      interleavedStereo: interleaved,
      limiterEnabled: false,
      ceilingDbTp: scenario.ceilingDb,
      sampleRate: sampleRate,
    );
    final bypassMaxDiff = _maxAbsDiffFloat32(
      interleaved,
      bypassResult.interleavedStereo,
    );

    // Two-pass loudness gain stage (shared between preview & export chunks).
    final meter = LoudnessMeter();
    final preReading = meter.analyze(mixResult.master);
    final preLufs = preReading.integratedLufs;
    final gainDb = (preReading.isSilence || preLufs == null)
        ? 0.0
        : (scenario.targetLufs - preLufs);
    final gainLin = dbToLinear(gainDb);
    final gainStaged = AudioBuffer(
      sampleRate: sampleRate,
      planes: [
        for (final plane in mixResult.master.planes)
          [for (final s in plane) s * gainLin],
      ],
    );

    // Compare preview chunks (256 / 512), export chunks (4096), and one-shot.
    TruePeakLimiterNode makeNode() => TruePeakLimiterNode(
          lookaheadSamples: (scenario.lookaheadMs * sampleRate / 1000.0).round(),
          releaseSeconds: scenario.releaseMs / 1000.0,
          ceilingDbTp: scenario.ceilingDb,
        );

    final (preview256Out, report256) = TruePeakLimiterStream(
      node: makeNode(),
      blockFrames: 256,
      ceilingDbTp: scenario.ceilingDb,
    ).processWithFlush(gainStaged);

    final (preview512Out, report512) = TruePeakLimiterStream(
      node: makeNode(),
      blockFrames: 512,
      ceilingDbTp: scenario.ceilingDb,
    ).processWithFlush(gainStaged);

    final (export4096Out, report4096) = TruePeakLimiterStream(
      node: makeNode(),
      blockFrames: 4096,
      ceilingDbTp: scenario.ceilingDb,
    ).processWithFlush(gainStaged);

    final preview512VsExport4096MaxDiff = _maxAbsDiffBuffer(
      preview512Out,
      export4096Out,
    );

    final postReading = meter.analyze(export4096Out);
    final hasNonFinite = report256.hasNaN ||
        report512.hasNaN ||
        report4096.hasNaN ||
        _bufferHasNonFinite(preview256Out) ||
        _bufferHasNonFinite(preview512Out) ||
        _bufferHasNonFinite(export4096Out);

    final lengthDeltaSamples = (report256.outputFrames - frames).abs() +
        (report512.outputFrames - frames).abs() +
        (report4096.outputFrames - frames).abs();

    final manualGainPreserved = dialogueTrack.faderDb == -1.5 &&
        musicTrack.faderDb == -6.0 &&
        mutedTrack.muted &&
        !bypassResult.appliedLimiter &&
        _planesEqual(dialogueBefore, dialogue.planes) &&
        _planesEqual(musicBefore, musicBed.planes);

    final measuredTp = report4096.outputTruePeakDbTp;
    final postLufs = postReading.integratedLufs ?? double.negativeInfinity;
    final passed = !hasNonFinite &&
        lengthDeltaSamples == 0 &&
        report256.maxAbsDiffVsWholeBuffer <= 1e-6 &&
        preview512VsExport4096MaxDiff <= 1e-6 &&
        measuredTp.isFinite &&
        measuredTp <= scenario.ceilingDb + 0.1 &&
        postLufs.isFinite &&
        (postLufs - scenario.targetLufs).abs() <= 0.5 &&
        bypassMaxDiff == 0.0 &&
        manualGainPreserved;

    return V024BusMixParityResult(
      scenarioId: scenario.scenarioId,
      targetLufs: scenario.targetLufs,
      integratedLufs: postLufs,
      ceilingDb: scenario.ceilingDb,
      measuredTruePeakDbtp: measuredTp,
      preview256VsOneShotMaxDiff: report256.maxAbsDiffVsWholeBuffer,
      preview512VsExport4096MaxDiff: preview512VsExport4096MaxDiff,
      lengthDeltaSamples: lengthDeltaSamples,
      hasNonFinite: hasNonFinite,
      bypassMaxDiff: bypassMaxDiff,
      manualGainPreserved: manualGainPreserved,
      passed: passed,
    );
  }

  AudioBuffer _deterministicTone({
    required double frequencyHz,
    required double amplitude,
    required int frames,
    required double phaseOffset,
  }) {
    final omega = 2.0 * math.pi * frequencyHz / sampleRate;
    final left = <double>[
      for (var i = 0; i < frames; i++) amplitude * math.sin(omega * i + phaseOffset),
    ];
    final right = <double>[
      for (var i = 0; i < frames; i++)
        amplitude * math.sin(omega * i + phaseOffset + 0.12),
    ];
    return AudioBuffer(sampleRate: sampleRate, planes: [left, right]);
  }

  static Float32List _interleaveStereo(AudioBuffer buffer) {
    final frames = buffer.frames;
    final out = Float32List(frames * 2);
    final left = buffer.planes[0];
    final right = buffer.planes.length > 1 ? buffer.planes[1] : left;
    for (var i = 0; i < frames; i++) {
      out[i * 2] = left[i];
      out[i * 2 + 1] = right[i];
    }
    return out;
  }

  static double _maxAbsDiffFloat32(Float32List a, Float32List b) {
    if (a.length != b.length) return double.infinity;
    var maxDiff = 0.0;
    for (var i = 0; i < a.length; i++) {
      final d = (a[i] - b[i]).abs();
      if (d > maxDiff) maxDiff = d;
    }
    return maxDiff;
  }

  static double _maxAbsDiffBuffer(AudioBuffer a, AudioBuffer b) {
    if (a.channels != b.channels || a.frames != b.frames) {
      return double.infinity;
    }
    var maxDiff = 0.0;
    for (var c = 0; c < a.channels; c++) {
      final pa = a.planes[c];
      final pb = b.planes[c];
      for (var i = 0; i < a.frames; i++) {
        final d = (pa[i] - pb[i]).abs();
        if (d > maxDiff) maxDiff = d;
      }
    }
    return maxDiff;
  }

  static bool _bufferHasNonFinite(AudioBuffer b) {
    for (final plane in b.planes) {
      for (final s in plane) {
        if (!s.isFinite) return true;
      }
    }
    return false;
  }

  static List<List<double>> _snapshotPlanes(AudioBuffer b) => [
        for (final plane in b.planes) List<double>.from(plane),
      ];

  static bool _planesEqual(List<List<double>> a, List<List<double>> b) {
    if (a.length != b.length) return false;
    for (var c = 0; c < a.length; c++) {
      if (a[c].length != b[c].length) return false;
      for (var i = 0; i < a[c].length; i++) {
        if (a[c][i] != b[c][i]) return false;
      }
    }
    return true;
  }
}
