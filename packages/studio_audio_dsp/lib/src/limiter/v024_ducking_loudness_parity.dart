/// V-024 / I-060 Slice 4: Pure-Dart sidechain ducking ([AutoDuckingProcessor])
/// + platform loudness targets ([PlatformLoudnessPreset]) + chunked preview
/// (512 / 1024 frames) vs single-shot export parity harness.
///
/// Division of responsibility (zero DSP duplication):
/// - [AutoDuckingProcessor] (`ducking.dart`) owns the sidechain envelope
///   attenuating the music bed under dialogue bursts.
/// - [AudioMixerGraph] (`mixer.dart`) owns stereo bus summing.
/// - [PlatformLoudnessPreset] (`platform_loudness.dart`) and [LoudnessMeter]
///   (`loudness_meter.dart`) own integrated LUFS measurement and target levels.
/// - [TruePeakLimiterStream] (`limiter_stream.dart`) owns causal lookahead
///   limiting for chunked preview (512 / 1024) and single-shot export.
/// - [applyProgramLimiterAfterBusMix] (`program_limiter_after_bus_mix.dart`)
///   owns the default-off post-mix bypass hook (`limiterEnabled: false`).
/// - [LimiterExportAdmission] (`limiter_export_policy.dart`) keeps the
///   official V-024 / I-060 gate closed (`defaultExportUsesLimiter == false`).
///
/// Pure Dart, Web-safe: zero `dart:io`, zero `dart:ffi`, zero
/// `package:flutter/`. Local Linux CPU evidence only — never flips the
/// official V-024 gate or claims YouTube / Apple Podcasts / EBU acceptance.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../buffer.dart';
import '../dsp_math.dart';
import '../ducking.dart';
import '../limiter.dart';
import '../limiter_stream.dart';
import '../loudness_meter.dart';
import '../mixer.dart';
import '../platform_loudness.dart';
import '../program_limiter_after_bus_mix.dart';
import '../sha256.dart';

/// Measured ducking, platform loudness, true-peak, preview/export parity, and
/// default-off bypass metrics for one [PlatformLoudnessPreset].
final class V024DuckingLoudnessScenarioResult {
  const V024DuckingLoudnessScenarioResult({
    required this.presetId,
    required this.targetLufs,
    required this.ceilingDbTp,
    required this.maxDuckingReductionDb,
    required this.measuredIntegratedLufs,
    required this.measuredTruePeakDbtp,
    required this.preview512VsExportMaxDiff,
    required this.preview1024VsExportMaxDiff,
    required this.defaultExportBypassMaxDiff,
    required this.lengthDeltaSamples,
    required this.hasNonFinite,
    required this.defaultExportSha256,
    required this.exportSha256,
    required this.preview512Sha256,
    required this.preview1024Sha256,
    required this.passed,
  });

  final String presetId;
  final double targetLufs;
  final double ceilingDbTp;
  final double maxDuckingReductionDb;
  final double measuredIntegratedLufs;
  final double measuredTruePeakDbtp;
  final double preview512VsExportMaxDiff;
  final double preview1024VsExportMaxDiff;
  final double defaultExportBypassMaxDiff;
  final int lengthDeltaSamples;
  final bool hasNonFinite;
  final String defaultExportSha256;
  final String exportSha256;
  final String preview512Sha256;
  final String preview1024Sha256;
  final bool passed;

  Map<String, Object?> toJson() => {
        'presetId': presetId,
        'targetLufs': targetLufs,
        'ceilingDbTp': ceilingDbTp,
        'maxDuckingReductionDb': maxDuckingReductionDb,
        'measuredIntegratedLufs': measuredIntegratedLufs,
        'measuredTruePeakDbtp': measuredTruePeakDbtp,
        'preview512VsExportMaxDiff': preview512VsExportMaxDiff,
        'preview1024VsExportMaxDiff': preview1024VsExportMaxDiff,
        'defaultExportBypassMaxDiff': defaultExportBypassMaxDiff,
        'lengthDeltaSamples': lengthDeltaSamples,
        'hasNonFinite': hasNonFinite,
        'defaultExportSha256': defaultExportSha256,
        'exportSha256': exportSha256,
        'preview512Sha256': preview512Sha256,
        'preview1024Sha256': preview1024Sha256,
        'passed': passed,
      };
}

/// Structured honesty-bounded report for V-024 / I-060 Slice 4.
final class V024DuckingLoudnessParityReport {
  const V024DuckingLoudnessParityReport({
    required this.sampleRate,
    required this.durationSeconds,
    required this.scenarios,
    required this.allPassed,
  });

  final int sampleRate;
  final double durationSeconds;
  final List<V024DuckingLoudnessScenarioResult> scenarios;
  final bool allPassed;

  /// Fixed honesty flags: default export never enables the limiter, local
  /// Linux CPU evidence never flips the official V-024 gate, and platform
  /// loudness figures never claim YouTube / Podcasts / EBU review acceptance.
  bool get defaultExportUsesLimiter => false;
  bool get v024OfficialGateFlipped => false;
  bool get verifiedOnLinuxCpuOnly => true;
  bool get platformReviewAccepted => false;

  Map<String, Object?> toJson() => {
        'sampleRate': sampleRate,
        'durationSeconds': durationSeconds,
        'defaultExportUsesLimiter': defaultExportUsesLimiter,
        'v024OfficialGateFlipped': v024OfficialGateFlipped,
        'verifiedOnLinuxCpuOnly': verifiedOnLinuxCpuOnly,
        'platformReviewAccepted': platformReviewAccepted,
        'allPassed': allPassed,
        'scenarios': [for (final s in scenarios) s.toJson()],
      };
}

/// Pure-Dart deterministic harness combining [AutoDuckingProcessor],
/// [AudioMixerGraph], [PlatformLoudnessPreset], [LoudnessMeter],
/// [applyProgramLimiterAfterBusMix], and [TruePeakLimiterStream].
final class V024DuckingLoudnessParityHarness {
  V024DuckingLoudnessParityHarness._();

  static const double maxParityTolerance = 1e-6;
  static const double maxTruePeakOvershootDb = 0.15;

  static V024DuckingLoudnessParityReport run({
    int sampleRate = 48000,
    double durationSeconds = 2.0,
    List<PlatformLoudnessPreset>? presets,
  }) {
    if (sampleRate <= 0) {
      throw ArgumentError.value(sampleRate, 'sampleRate', 'must be > 0');
    }
    if (!durationSeconds.isFinite || durationSeconds <= 0.0) {
      throw ArgumentError.value(
        durationSeconds,
        'durationSeconds',
        'must be finite and > 0',
      );
    }
    final activePresets = presets ?? PlatformLoudnessPreset.catalog;
    if (activePresets.isEmpty) {
      throw ArgumentError.value(activePresets, 'presets', 'must not be empty');
    }

    final totalFrames = math.max(1, (sampleRate * durationSeconds).round());
    final dialogue = _synthesizeDialogueBursts(sampleRate, totalFrames);
    final music = _synthesizeMusicBed(sampleRate, totalFrames);

    // 1. Apply sidechain auto-ducking once on the music bed keyed by dialogue.
    final ducker = AutoDuckingProcessor(
      sampleRate: sampleRate,
      thresholdDb: -28.0,
      reductionDb: 10.0,
      attackMs: 15.0,
      releaseMs: 180.0,
      holdMs: 40.0,
    );
    final (duckedMusic, duckingTrace) = ducker.process(
      program: music,
      sidechain: dialogue,
    );

    // 2. Sum dialogue + ducked music on stereo master bus.
    final graph = AudioMixerGraph(
      sampleRate: sampleRate,
      buses: [
        MixerBus(id: MixerBus.masterId, faderDb: 0.0),
        MixerBus(id: 'program_sub', faderDb: 0.0, routeTo: MixerBus.masterId),
      ],
      tracks: [
        MixerTrack(id: 'dialogue', faderDb: 0.0, pan: 0.0, busId: 'program_sub'),
        MixerTrack(id: 'music', faderDb: -2.0, pan: 0.0, busId: 'program_sub'),
      ],
    );
    final duckedMix = graph.mix(
      {'dialogue': dialogue, 'music': duckedMusic},
      frames: totalFrames,
    ).master;

    // Measure baseline integrated LUFS of the ducked mix once.
    final baseReading = LoudnessMeter().analyze(duckedMix);
    final rawBaseLufs = baseReading.integratedLufs;
    final baseLufs = (rawBaseLufs != null && rawBaseLufs.isFinite)
        ? rawBaseLufs
        : -24.0;

    final results = <V024DuckingLoudnessScenarioResult>[];
    for (final preset in activePresets) {
      results.add(
        _runPreset(
          preset: preset,
          sampleRate: sampleRate,
          totalFrames: totalFrames,
          duckedMix: duckedMix,
          baseLufs: baseLufs,
          maxDuckingReductionDb: duckingTrace.maxReductionDb,
        ),
      );
    }

    final allPassed = results.every((r) => r.passed);
    return V024DuckingLoudnessParityReport(
      sampleRate: sampleRate,
      durationSeconds: durationSeconds,
      scenarios: List.unmodifiable(results),
      allPassed: allPassed,
    );
  }

  static V024DuckingLoudnessScenarioResult _runPreset({
    required PlatformLoudnessPreset preset,
    required int sampleRate,
    required int totalFrames,
    required AudioBuffer duckedMix,
    required double baseLufs,
    required double maxDuckingReductionDb,
  }) {
    // Compute static loudness trim gain toward the platform target (clamped to
    // a sane range so hot transients still exercise the optional limiter).
    final trimDb = (preset.targetLufs - baseLufs).clamp(-18.0, 18.0);
    final linearGain = dbToLinear(trimDb);
    final gainedMix = _scaleBuffer(duckedMix, linearGain);

    final rawInterleaved = _bufferToInterleaved(gainedMix);
    final rawMixSha256 = _sha256Float32(rawInterleaved);

    // Default-off export path: limiterEnabled: false must stay bit-identical.
    final bypassResult = applyProgramLimiterAfterBusMix(
      interleavedStereo: Float32List.fromList(rawInterleaved),
      limiterEnabled: false,
      ceilingDbTp: preset.ceilingDbTp,
      sampleRate: sampleRate,
    );
    final defaultExportBypassMaxDiff = _maxAbsDiffFloat32(
      rawInterleaved,
      bypassResult.interleavedStereo,
    );
    final defaultExportSha256 = _sha256Float32(bypassResult.interleavedStereo);

    // Opt-in limiter: single-shot export vs 512-frame & 1024-frame preview.
    TruePeakLimiterNode makeNode() => TruePeakLimiterNode(
          lookaheadSamples: (5.0 * sampleRate / 1000.0).round(),
          releaseSeconds: 0.08,
          ceilingDbTp: preset.ceilingDbTp,
        );

    final (exportOut, exportReport) = TruePeakLimiterStream(
      node: makeNode(),
      blockFrames: totalFrames,
      ceilingDbTp: preset.ceilingDbTp,
    ).processWithFlush(gainedMix);

    final (preview512Out, preview512Report) = TruePeakLimiterStream(
      node: makeNode(),
      blockFrames: 512,
      ceilingDbTp: preset.ceilingDbTp,
    ).processWithFlush(gainedMix);

    final (preview1024Out, preview1024Report) = TruePeakLimiterStream(
      node: makeNode(),
      blockFrames: 1024,
      ceilingDbTp: preset.ceilingDbTp,
    ).processWithFlush(gainedMix);

    final postReading = LoudnessMeter().analyze(exportOut);
    final measuredIntegratedLufs = postReading.integratedLufs ?? double.nan;
    final measuredTruePeakDbtp = exportReport.outputTruePeakDbTp;

    final lengthDeltaSamples =
        (exportReport.outputFrames - totalFrames).abs() +
        (preview512Report.outputFrames - totalFrames).abs() +
        (preview1024Report.outputFrames - totalFrames).abs();

    final hasNonFinite =
        !maxDuckingReductionDb.isFinite ||
        !measuredIntegratedLufs.isFinite ||
        !measuredTruePeakDbtp.isFinite ||
        exportReport.hasNaN ||
        preview512Report.hasNaN ||
        preview1024Report.hasNaN ||
        _bufferHasNonFinite(exportOut) ||
        _bufferHasNonFinite(preview512Out) ||
        _bufferHasNonFinite(preview1024Out);

    final preview512VsExportMaxDiff = _maxAbsDiffBuffer(preview512Out, exportOut);
    final preview1024VsExportMaxDiff = _maxAbsDiffBuffer(
      preview1024Out,
      exportOut,
    );

    final exportSha256 = _sha256Float32(_bufferToInterleaved(exportOut));
    final preview512Sha256 = _sha256Float32(_bufferToInterleaved(preview512Out));
    final preview1024Sha256 = _sha256Float32(
      _bufferToInterleaved(preview1024Out),
    );

    final passed =
        !hasNonFinite &&
        !bypassResult.appliedLimiter &&
        maxDuckingReductionDb > 1.0 &&
        lengthDeltaSamples == 0 &&
        defaultExportBypassMaxDiff == 0.0 &&
        defaultExportSha256 == rawMixSha256 &&
        preview512VsExportMaxDiff <= maxParityTolerance &&
        preview1024VsExportMaxDiff <= maxParityTolerance &&
        preview512Sha256 == exportSha256 &&
        preview1024Sha256 == exportSha256 &&
        measuredTruePeakDbtp <= preset.ceilingDbTp + maxTruePeakOvershootDb;

    return V024DuckingLoudnessScenarioResult(
      presetId: preset.id,
      targetLufs: preset.targetLufs,
      ceilingDbTp: preset.ceilingDbTp,
      maxDuckingReductionDb: maxDuckingReductionDb,
      measuredIntegratedLufs: measuredIntegratedLufs,
      measuredTruePeakDbtp: measuredTruePeakDbtp,
      preview512VsExportMaxDiff: preview512VsExportMaxDiff,
      preview1024VsExportMaxDiff: preview1024VsExportMaxDiff,
      defaultExportBypassMaxDiff: defaultExportBypassMaxDiff,
      lengthDeltaSamples: lengthDeltaSamples,
      hasNonFinite: hasNonFinite,
      defaultExportSha256: defaultExportSha256,
      exportSha256: exportSha256,
      preview512Sha256: preview512Sha256,
      preview1024Sha256: preview1024Sha256,
      passed: passed,
    );
  }

  static AudioBuffer _synthesizeDialogueBursts(int sampleRate, int frames) {
    final left = List<double>.filled(frames, 0.0);
    final right = List<double>.filled(frames, 0.0);
    for (var i = 0; i < frames; i++) {
      final t = i / sampleRate;
      final phase = t % 0.8;
      // Active vocal burst during [0.15s, 0.55s) of each 0.8s window.
      final active = phase >= 0.15 && phase < 0.55;
      final env = active ? 0.55 : 0.0;
      final s =
          env *
          (0.65 * math.sin(2.0 * math.pi * 220.0 * t) +
              0.35 * math.sin(2.0 * math.pi * 660.0 * t));
      left[i] = s;
      right[i] = s;
    }
    return AudioBuffer(sampleRate: sampleRate, planes: [left, right]);
  }

  static AudioBuffer _synthesizeMusicBed(int sampleRate, int frames) {
    final left = List<double>.filled(frames, 0.0);
    final right = List<double>.filled(frames, 0.0);
    for (var i = 0; i < frames; i++) {
      final t = i / sampleRate;
      left[i] =
          0.32 * math.sin(2.0 * math.pi * 110.0 * t) +
          0.18 * math.sin(2.0 * math.pi * 330.0 * t);
      right[i] =
          0.32 * math.sin(2.0 * math.pi * 110.0 * t + 0.3) +
          0.18 * math.sin(2.0 * math.pi * 440.0 * t);
    }
    return AudioBuffer(sampleRate: sampleRate, planes: [left, right]);
  }

  static AudioBuffer _scaleBuffer(AudioBuffer source, double gain) {
    final planes = [
      for (final plane in source.planes)
        [for (final s in plane) finiteOrZero(s * gain)],
    ];
    return AudioBuffer(sampleRate: source.sampleRate, planes: planes);
  }

  static Float32List _bufferToInterleaved(AudioBuffer buf) {
    final frames = buf.frames;
    final out = Float32List(frames * 2);
    final left = buf.planes[0];
    final right = buf.channels > 1 ? buf.planes[1] : buf.planes[0];
    for (var i = 0; i < frames; i++) {
      out[i * 2] = left[i];
      out[i * 2 + 1] = right[i];
    }
    return out;
  }

  static bool _bufferHasNonFinite(AudioBuffer buf) {
    for (final plane in buf.planes) {
      for (final s in plane) {
        if (!s.isFinite) return true;
      }
    }
    return false;
  }

  static double _maxAbsDiffFloat32(Float32List a, Float32List b) {
    final n = math.min(a.length, b.length);
    var maxDiff = (a.length == b.length) ? 0.0 : double.infinity;
    for (var i = 0; i < n; i++) {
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

  static String _sha256Float32(Float32List samples) {
    final bytes = samples.buffer.asUint8List(
      samples.offsetInBytes,
      samples.lengthInBytes,
    );
    return Sha256.hashBytes(bytes);
  }
}
