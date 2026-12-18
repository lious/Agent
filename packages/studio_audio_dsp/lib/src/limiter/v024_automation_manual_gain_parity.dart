/// V-024 / I-060 Slice 3: Pure-Dart dynamic Volume/Pan automation (`linear` +
/// `hold`) + I-009 manual gain preservation + chunked preview vs single-shot
/// export parity harness.
///
/// Division of responsibility (zero DSP duplication):
/// - [VolumePanAutomation] (`automation.dart`) and [AudioMixerGraph]
///   (`mixer.dart`) own sample-accurate `linear`/`hold` gain & pan envelopes
///   and multi-track bus summing.
/// - [TruePeakLimiterStream] (`limiter_stream.dart`) owns causal lookahead
///   limiting for both chunked preview (512 / 1024 frames) and single-shot
///   export.
/// - [applyProgramLimiterAfterBusMix] (`program_limiter_after_bus_mix.dart`)
///   owns the default-off post-mix bypass hook (`limiterEnabled: false`).
/// - [LimiterExportAdmission] (`limiter_export_policy.dart`) keeps the
///   official V-024 / I-060 gate closed (`defaultExportUsesLimiter == false`).
///
/// Pure Dart, Web-safe: zero `dart:io`, zero `dart:ffi`, zero
/// `package:flutter/`. Local Linux CPU evidence only — never flips the
/// official V-024 gate or rewrites I-009 manual gain keyframes.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../automation.dart';
import '../buffer.dart';
import '../limiter.dart';
import '../limiter_stream.dart';
import '../mixer.dart';
import '../program_limiter_after_bus_mix.dart';
import '../sha256.dart';
import 'v024_bus_mix_preview_export_parity.dart';

/// Measured parity, manual-gain preservation, and bypass metrics for one
/// [V024BusMixScenario] under dynamic [VolumePanAutomation].
final class V024AutomationParityScenarioResult {
  const V024AutomationParityScenarioResult({
    required this.scenarioId,
    required this.ceilingDb,
    required this.measuredTruePeakDbtp,
    required this.preview512VsExportMaxDiff,
    required this.preview1024VsExportMaxDiff,
    required this.defaultExportBypassMaxDiff,
    required this.lengthDeltaSamples,
    required this.hasNonFinite,
    required this.manualGainPreserved,
    required this.rawMixSha256,
    required this.defaultExportSha256,
    required this.exportSha256,
    required this.preview512Sha256,
    required this.preview1024Sha256,
    required this.passed,
  });

  final String scenarioId;
  final double ceilingDb;
  final double measuredTruePeakDbtp;
  final double preview512VsExportMaxDiff;
  final double preview1024VsExportMaxDiff;
  final double defaultExportBypassMaxDiff;
  final int lengthDeltaSamples;
  final bool hasNonFinite;
  final bool manualGainPreserved;
  final String rawMixSha256;
  final String defaultExportSha256;
  final String exportSha256;
  final String preview512Sha256;
  final String preview1024Sha256;
  final bool passed;

  Map<String, Object?> toJson() => {
        'scenarioId': scenarioId,
        'ceilingDb': ceilingDb,
        'measuredTruePeakDbtp': measuredTruePeakDbtp,
        'preview512VsExportMaxDiff': preview512VsExportMaxDiff,
        'preview1024VsExportMaxDiff': preview1024VsExportMaxDiff,
        'defaultExportBypassMaxDiff': defaultExportBypassMaxDiff,
        'lengthDeltaSamples': lengthDeltaSamples,
        'hasNonFinite': hasNonFinite,
        'manualGainPreserved': manualGainPreserved,
        'rawMixSha256': rawMixSha256,
        'defaultExportSha256': defaultExportSha256,
        'exportSha256': exportSha256,
        'preview512Sha256': preview512Sha256,
        'preview1024Sha256': preview1024Sha256,
        'passed': passed,
      };
}

/// Structured honesty-bounded report for V-024 / I-060 Slice 3.
final class V024AutomationManualGainParityReport {
  const V024AutomationManualGainParityReport({
    required this.sampleRate,
    required this.durationSeconds,
    required this.scenarios,
    required this.i009ManualGainPreserved,
    required this.allPassed,
  });

  final int sampleRate;
  final double durationSeconds;
  final List<V024AutomationParityScenarioResult> scenarios;
  final bool i009ManualGainPreserved;
  final bool allPassed;

  /// Fixed honesty flags: default export never enables the limiter, and local
  /// Linux CPU parity evidence never flips the official V-024 gate.
  bool get defaultExportUsesLimiter => false;
  bool get v024OfficialGateFlipped => false;
  bool get verifiedOnLinuxCpuOnly => true;

  Map<String, Object?> toJson() => {
        'sampleRate': sampleRate,
        'durationSeconds': durationSeconds,
        'defaultExportUsesLimiter': defaultExportUsesLimiter,
        'v024OfficialGateFlipped': v024OfficialGateFlipped,
        'verifiedOnLinuxCpuOnly': verifiedOnLinuxCpuOnly,
        'i009ManualGainPreserved': i009ManualGainPreserved,
        'allPassed': allPassed,
        'scenarios': [for (final s in scenarios) s.toJson()],
      };
}

/// Pure-Dart deterministic harness verifying that dynamic `linear` + `hold`
/// [VolumePanAutomation] combined with optional [TruePeakLimiterStream]
/// preserves I-009 manual gain keyframes, keeps default export bit-identical
/// to the raw mix, and matches chunked preview (512 / 1024 frames) against
/// single-shot export.
final class V024AutomationManualGainParityHarness {
  V024AutomationManualGainParityHarness._();

  static const double maxParityTolerance = 1e-6;
  static const double maxTruePeakOvershootDb = 0.15;

  static V024AutomationManualGainParityReport run({
    int sampleRate = 48000,
    double durationSeconds = 1.5,
    List<V024BusMixScenario> scenarios = V024BusMixScenario.defaultScenarios,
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
    if (scenarios.isEmpty) {
      throw ArgumentError.value(scenarios, 'scenarios', 'must not be empty');
    }

    final totalFrames = math.max(1, (sampleRate * durationSeconds).round());
    final results = <V024AutomationParityScenarioResult>[];

    for (final scenario in scenarios) {
      results.add(
        _runScenario(
          scenario: scenario,
          sampleRate: sampleRate,
          durationSeconds: durationSeconds,
          totalFrames: totalFrames,
        ),
      );
    }

    final allManualPreserved = results.every((r) => r.manualGainPreserved);
    final allPassed = allManualPreserved && results.every((r) => r.passed);

    return V024AutomationManualGainParityReport(
      sampleRate: sampleRate,
      durationSeconds: durationSeconds,
      scenarios: List.unmodifiable(results),
      i009ManualGainPreserved: allManualPreserved,
      allPassed: allPassed,
    );
  }

  static V024AutomationParityScenarioResult _runScenario({
    required V024BusMixScenario scenario,
    required int sampleRate,
    required double durationSeconds,
    required int totalFrames,
  }) {
    // 1. Build multi-track mix with explicit I-009 manual faders and dynamic
    // linear + hold VolumePanAutomation curves.
    final dialogueKeys = <AutomationKeyframe>[
      const AutomationKeyframe(
        timeSeconds: 0.0,
        gainDb: -2.0,
        pan: -0.25,
        interp: AutomationInterp.linear,
      ),
      AutomationKeyframe(
        timeSeconds: durationSeconds * 0.35,
        gainDb: 4.5,
        pan: 0.35,
        interp: AutomationInterp.hold,
      ),
      AutomationKeyframe(
        timeSeconds: durationSeconds * 0.70,
        gainDb: -1.5,
        pan: 0.0,
        interp: AutomationInterp.linear,
      ),
      AutomationKeyframe(
        timeSeconds: durationSeconds,
        gainDb: 2.0,
        pan: -0.15,
        interp: AutomationInterp.hold,
      ),
    ];

    final musicKeys = <AutomationKeyframe>[
      const AutomationKeyframe(
        timeSeconds: 0.0,
        gainDb: -6.0,
        pan: 0.2,
        interp: AutomationInterp.hold,
      ),
      AutomationKeyframe(
        timeSeconds: durationSeconds * 0.25,
        gainDb: 1.5,
        pan: -0.4,
        interp: AutomationInterp.linear,
      ),
      AutomationKeyframe(
        timeSeconds: durationSeconds * 0.65,
        gainDb: -4.0,
        pan: 0.3,
        interp: AutomationInterp.hold,
      ),
    ];

    final dialogueAutomation = VolumePanAutomation(dialogueKeys);
    final musicAutomation = VolumePanAutomation(musicKeys);

    final dialogueTrack = MixerTrack(
      id: 'dialogue',
      faderDb: 1.5,
      pan: -0.1,
      busId: 'program_sub',
      automation: dialogueAutomation,
    );
    final musicTrack = MixerTrack(
      id: 'music',
      faderDb: -0.5,
      pan: 0.15,
      busId: 'program_sub',
      automation: musicAutomation,
    );

    final beforeSnapshot = _snapshotManualGain(
      tracks: [dialogueTrack, musicTrack],
      automations: [dialogueAutomation, musicAutomation],
    );

    final graph = AudioMixerGraph(
      sampleRate: sampleRate,
      buses: [
        MixerBus(id: MixerBus.masterId, faderDb: 0.0),
        MixerBus(id: 'program_sub', faderDb: 0.5, routeTo: MixerBus.masterId),
      ],
      tracks: [dialogueTrack, musicTrack],
    );

    final dialogueInput = _synthesizeDialogue(sampleRate, totalFrames);
    final musicInput = _synthesizeMusicBed(sampleRate, totalFrames);
    final dialoguePlanesBefore = _snapshotPlanes(dialogueInput);
    final musicPlanesBefore = _snapshotPlanes(musicInput);

    final mixResult = graph.mix({
      'dialogue': dialogueInput,
      'music': musicInput,
    }, frames: totalFrames);

    final rawInterleaved = _bufferToInterleaved(mixResult.master);
    final rawMixSha256 = _sha256Float32(rawInterleaved);

    // 2. Default export path: limiterEnabled: false must stay bit-identical.
    final bypassResult = applyProgramLimiterAfterBusMix(
      interleavedStereo: Float32List.fromList(rawInterleaved),
      limiterEnabled: false,
      ceilingDbTp: scenario.ceilingDb,
      sampleRate: sampleRate,
    );
    final defaultExportBypassMaxDiff = _maxAbsDiffFloat32(
      rawInterleaved,
      bypassResult.interleavedStereo,
    );
    final defaultExportSha256 = _sha256Float32(bypassResult.interleavedStereo);

    // 3. Opt-in limiter: single-shot export vs 512-frame & 1024-frame preview.
    TruePeakLimiterNode makeNode() => TruePeakLimiterNode(
          lookaheadSamples: (scenario.lookaheadMs * sampleRate / 1000.0).round(),
          releaseSeconds: scenario.releaseMs / 1000.0,
          ceilingDbTp: scenario.ceilingDb,
        );

    final (exportOut, exportReport) = TruePeakLimiterStream(
      node: makeNode(),
      blockFrames: totalFrames,
      ceilingDbTp: scenario.ceilingDb,
    ).processWithFlush(mixResult.master);

    final (preview512Out, preview512Report) = TruePeakLimiterStream(
      node: makeNode(),
      blockFrames: 512,
      ceilingDbTp: scenario.ceilingDb,
    ).processWithFlush(mixResult.master);

    final (preview1024Out, preview1024Report) = TruePeakLimiterStream(
      node: makeNode(),
      blockFrames: 1024,
      ceilingDbTp: scenario.ceilingDb,
    ).processWithFlush(mixResult.master);

    final afterSnapshot = _snapshotManualGain(
      tracks: [dialogueTrack, musicTrack],
      automations: [dialogueAutomation, musicAutomation],
    );
    final manualGainPreserved =
        beforeSnapshot == afterSnapshot &&
        !bypassResult.appliedLimiter &&
        _planesEqual(dialoguePlanesBefore, dialogueInput.planes) &&
        _planesEqual(musicPlanesBefore, musicInput.planes);

    final lengthDeltaSamples =
        (exportReport.outputFrames - totalFrames).abs() +
        (preview512Report.outputFrames - totalFrames).abs() +
        (preview1024Report.outputFrames - totalFrames).abs();

    final hasNonFinite =
        exportReport.hasNaN ||
        preview512Report.hasNaN ||
        preview1024Report.hasNaN ||
        _bufferHasNonFinite(exportOut) ||
        _bufferHasNonFinite(preview512Out) ||
        _bufferHasNonFinite(preview1024Out);

    final preview512VsExportMaxDiff = _maxAbsDiffBuffer(
      preview512Out,
      exportOut,
    );
    final preview1024VsExportMaxDiff = _maxAbsDiffBuffer(
      preview1024Out,
      exportOut,
    );

    final exportSha256 = _sha256Float32(_bufferToInterleaved(exportOut));
    final preview512Sha256 = _sha256Float32(_bufferToInterleaved(preview512Out));
    final preview1024Sha256 = _sha256Float32(
      _bufferToInterleaved(preview1024Out),
    );

    final measuredTruePeakDbtp = exportReport.outputTruePeakDbTp;

    final passed =
        manualGainPreserved &&
        !hasNonFinite &&
        lengthDeltaSamples == 0 &&
        defaultExportBypassMaxDiff == 0.0 &&
        defaultExportSha256 == rawMixSha256 &&
        preview512VsExportMaxDiff <= maxParityTolerance &&
        preview1024VsExportMaxDiff <= maxParityTolerance &&
        preview512Sha256 == exportSha256 &&
        preview1024Sha256 == exportSha256 &&
        measuredTruePeakDbtp <= scenario.ceilingDb + maxTruePeakOvershootDb;

    return V024AutomationParityScenarioResult(
      scenarioId: scenario.scenarioId,
      ceilingDb: scenario.ceilingDb,
      measuredTruePeakDbtp: measuredTruePeakDbtp,
      preview512VsExportMaxDiff: preview512VsExportMaxDiff,
      preview1024VsExportMaxDiff: preview1024VsExportMaxDiff,
      defaultExportBypassMaxDiff: defaultExportBypassMaxDiff,
      lengthDeltaSamples: lengthDeltaSamples,
      hasNonFinite: hasNonFinite,
      manualGainPreserved: manualGainPreserved,
      rawMixSha256: rawMixSha256,
      defaultExportSha256: defaultExportSha256,
      exportSha256: exportSha256,
      preview512Sha256: preview512Sha256,
      preview1024Sha256: preview1024Sha256,
      passed: passed,
    );
  }

  static AudioBuffer _synthesizeDialogue(int sampleRate, int frames) {
    final left = List<double>.filled(frames, 0.0);
    final right = List<double>.filled(frames, 0.0);
    for (var i = 0; i < frames; i++) {
      final t = i / sampleRate;
      final burst = (i % (sampleRate ~/ 4)) < (sampleRate ~/ 40) ? 1.35 : 0.65;
      final wave =
          0.55 * math.sin(2 * math.pi * 440.0 * t) +
          0.30 * math.sin(2 * math.pi * 1320.0 * t);
      left[i] = wave * burst;
      right[i] = wave * burst * 0.92;
    }
    return AudioBuffer(sampleRate: sampleRate, planes: [left, right]);
  }

  static AudioBuffer _synthesizeMusicBed(int sampleRate, int frames) {
    final left = List<double>.filled(frames, 0.0);
    final right = List<double>.filled(frames, 0.0);
    for (var i = 0; i < frames; i++) {
      final t = i / sampleRate;
      left[i] =
          0.35 * math.sin(2 * math.pi * 110.0 * t) +
          0.25 * math.sin(2 * math.pi * 220.0 * t);
      right[i] =
          0.35 * math.sin(2 * math.pi * 165.0 * t) +
          0.25 * math.sin(2 * math.pi * 330.0 * t);
    }
    return AudioBuffer(sampleRate: sampleRate, planes: [left, right]);
  }

  static Float32List _bufferToInterleaved(AudioBuffer buffer) {
    final frames = buffer.frames;
    final out = Float32List(frames * 2);
    final l = buffer.planes[0];
    final r = buffer.planes[1];
    for (var i = 0; i < frames; i++) {
      out[i * 2] = l[i];
      out[i * 2 + 1] = r[i];
    }
    return out;
  }

  static double _maxAbsDiffFloat32(Float32List a, Float32List b) {
    if (a.length != b.length) return double.infinity;
    var maxDiff = 0.0;
    for (var i = 0; i < a.length; i++) {
      final diff = (a[i] - b[i]).abs();
      if (diff > maxDiff) maxDiff = diff;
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
        final diff = (pa[i] - pb[i]).abs();
        if (diff > maxDiff) maxDiff = diff;
      }
    }
    return maxDiff;
  }

  static bool _bufferHasNonFinite(AudioBuffer buf) {
    for (final plane in buf.planes) {
      for (final s in plane) {
        if (!s.isFinite) return true;
      }
    }
    return false;
  }

  static List<List<double>> _snapshotPlanes(AudioBuffer buf) => [
        for (final plane in buf.planes) List<double>.of(plane),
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

  static String _sha256Float32(Float32List samples) {
    final byteData = ByteData(samples.length * 4);
    for (var i = 0; i < samples.length; i++) {
      final v = samples[i] == 0.0 ? 0.0 : samples[i];
      byteData.setFloat32(i * 4, v, Endian.little);
    }
    return Sha256.hashBytes(byteData.buffer.asUint8List());
  }

  static String _snapshotManualGain({
    required List<MixerTrack> tracks,
    required List<VolumePanAutomation> automations,
  }) {
    final buf = StringBuffer();
    for (final t in tracks) {
      buf.write('${t.id}:${t.faderDb}:${t.pan}:${t.muted}:${t.solo}|');
    }
    for (final a in automations) {
      for (final k in a.keys) {
        buf.write('${k.timeSeconds}:${k.gainDb}:${k.pan}:${k.interp.name};');
      }
      buf.write('#');
    }
    return buf.toString();
  }
}
