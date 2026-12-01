/// Single-pass and two-pass loudness normalizer that feeds the same
/// true-peak limiter used for preview and export. Manual gain is never
/// overwritten by analysis.
library;

import 'dart:math' as math;

import 'buffer.dart';
import 'limiter.dart';
import 'loudness_meter.dart';
import 'presets.dart';
import 'reading.dart';

final class NormalizationReport {
  const NormalizationReport({
    required this.input,
    required this.output,
    required this.appliedNormalizerGainDb,
    required this.manualGainDb,
    required this.maxGainReductionDb,
    required this.inputLength,
    required this.outputLength,
    required this.delayCompensatedSamples,
    required this.twoPass,
    required this.targetLufs,
    required this.ceilingDbTp,
    required this.targetReached,
    required this.isSilence,
  });

  final LoudnessReading input;
  final LoudnessReading output;
  final double appliedNormalizerGainDb;
  final double manualGainDb;
  final double maxGainReductionDb;
  final int inputLength;
  final int outputLength;
  final int delayCompensatedSamples;
  final bool twoPass;
  final double targetLufs;
  final double ceilingDbTp;
  final bool targetReached;
  final bool isSilence;

  Map<String, Object?> toJson() => {
    'input': input.toJson(),
    'output': output.toJson(),
    'appliedNormalizerGainDb': LoudnessReading.finiteOrNull(
      appliedNormalizerGainDb,
    ),
    'manualGainDb': LoudnessReading.finiteOrNull(manualGainDb),
    'maxGainReductionDb': LoudnessReading.finiteOrNull(maxGainReductionDb),
    'inputLength': inputLength,
    'outputLength': outputLength,
    'lengthErrorSamples': (outputLength - inputLength).abs(),
    'delayCompensatedSamples': delayCompensatedSamples,
    'twoPass': twoPass,
    'targetLufs': targetLufs,
    'ceilingDbTp': ceilingDbTp,
    'targetReached': targetReached,
    'isSilence': isSilence,
  };
}

final class LoudnessNormalizer {
  LoudnessNormalizer({
    LoudnessMeter? meter,
    TruePeakLimiterNode? limiter,
    LoudnessPresetHistory? presets,
  }) : meter = meter ?? LoudnessMeter(),
       limiter = limiter ?? TruePeakLimiterNode(),
       presets = presets ?? LoudnessPresetHistory();

  final LoudnessMeter meter;
  final TruePeakLimiterNode limiter;
  final LoudnessPresetHistory presets;

  bool get v024Claimed => false;
  bool get i060Claimed => false;
  bool get defaultExportUsesLimiter => false;
  bool get previewUsesExportAlgorithm => true;
  double get manualGainDb => presets.manualGainDb;

  void setManualGainDb(double value) => presets.setManualGainDb(value);

  (AudioBuffer, NormalizationReport) normalizeTwoPass(
    AudioBuffer input, {
    double? targetLufs,
    double? ceilingDbTp,
  }) {
    return _normalize(
      input,
      targetLufs: targetLufs ?? presets.current.targetLufs,
      ceilingDbTp: ceilingDbTp ?? presets.current.ceilingDbTp,
      twoPass: true,
    );
  }

  /// Causal preview path: gain is taken from the current short-term /
  /// momentary reading (or integrated when available) and the *same*
  /// limiter node then runs. Not claimed to match two-pass on varying
  /// programme material.
  (AudioBuffer, NormalizationReport) normalizeSinglePass(
    AudioBuffer input, {
    double? targetLufs,
    double? ceilingDbTp,
  }) {
    return _normalize(
      input,
      targetLufs: targetLufs ?? presets.current.targetLufs,
      ceilingDbTp: ceilingDbTp ?? presets.current.ceilingDbTp,
      twoPass: false,
    );
  }

  (AudioBuffer, NormalizationReport) _normalize(
    AudioBuffer input, {
    required double targetLufs,
    required double ceilingDbTp,
    required bool twoPass,
  }) {
    final measured = meter.analyze(input);
    final manual = presets.manualGainDb;
    var normalizerGain = 0.0;
    if (!measured.isSilence) {
      final source = twoPass
          ? measured.integratedLufs
          : (measured.shortTermLufs ??
                measured.momentaryLufs ??
                measured.integratedLufs);
      if (source != null && source.isFinite) {
        normalizerGain = targetLufs - source;
      }
    }
    final gained = _applyGain(input, manual + normalizerGain);
    final (limited, trace) = limiter.process(gained, ceilingDbTp: ceilingDbTp);
    final outputReading = meter.analyze(limited);
    final reached =
        !outputReading.isSilence &&
        outputReading.integratedLufs != null &&
        (outputReading.integratedLufs! - targetLufs).abs() <= 0.25;
    final report = NormalizationReport(
      input: measured,
      output: outputReading,
      appliedNormalizerGainDb: normalizerGain,
      manualGainDb: manual,
      maxGainReductionDb: trace.maxGainReductionDb,
      inputLength: input.frames,
      outputLength: limited.frames,
      delayCompensatedSamples: trace.delaySamples,
      twoPass: twoPass,
      targetLufs: targetLufs,
      ceilingDbTp: ceilingDbTp,
      targetReached: reached,
      isSilence: outputReading.isSilence,
    );
    for (final value in report.toJson().values) {
      if (value is double && !value.isFinite) {
        throw StateError('NaN/Inf leaked into normalization JSON');
      }
    }
    return (limited, report);
  }

  static AudioBuffer _applyGain(AudioBuffer input, double gainDb) {
    if (gainDb == 0) return input.copy();
    final linear = math.pow(10, gainDb / 20).toDouble();
    return AudioBuffer(
      sampleRate: input.sampleRate,
      planes: [
        for (final plane in input.planes)
          [for (final sample in plane) sample * linear],
      ],
    );
  }
}
