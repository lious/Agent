/// Phase 6.04 broadcast / platform loudness planning: two-pass
/// Integrated LUFS, True Peak, LRA and threshold measurement, true-peak
/// limiter planning, deterministic FFmpeg `loudnorm` parameters, and
/// canonical fields that can be written into a SmartRenderCache
/// fingerprint (via `parameters` / `exportConfig` maps).
///
/// Measurement numbers are not a claim that a platform has reviewed or
/// accepted the programme. Web-safe: this library does not import dart:io.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'buffer.dart';
import 'k_weighting.dart';
import 'loudness_meter.dart';
import 'normalizer.dart';
import 'presets.dart';
import 'reading.dart';
import 'sha256.dart';

/// Official Phase 6.04 platform loudness targets.
///
/// The plan document specifies Integrated LUFS only (YouTube −14,
/// Apple Podcasts −16, EBU R128 −23). True-peak ceilings are −1.0 dBTP
/// for all three, matching the existing 4.83 [LoudnessPreset] default.
/// Target LRA is the EBU Tech 3343 general-programme value of 11 LU
/// (the plan does not give a tighter LRA).
final class PlatformLoudnessPreset {
  const PlatformLoudnessPreset({
    required this.id,
    required this.label,
    required this.targetLufs,
    this.ceilingDbTp = -1.0,
    this.targetLra = 11.0,
  });

  final String id;
  final String label;
  final double targetLufs;
  final double ceilingDbTp;
  final double targetLra;

  static const youtube = PlatformLoudnessPreset(
    id: 'youtube',
    label: 'YouTube (−14 LUFS, −1.0 dBTP)',
    targetLufs: -14.0,
  );

  static const applePodcasts = PlatformLoudnessPreset(
    id: 'apple-podcasts',
    label: 'Apple Podcasts (−16 LUFS, −1.0 dBTP)',
    targetLufs: -16.0,
  );

  static const ebuR128 = PlatformLoudnessPreset(
    id: 'ebu-r128',
    label: 'EBU R128 (−23 LUFS, −1.0 dBTP)',
    targetLufs: -23.0,
  );

  static const List<PlatformLoudnessPreset> catalog = [
    youtube,
    applePodcasts,
    ebuR128,
  ];

  static PlatformLoudnessPreset byId(String id) {
    return catalog.firstWhere(
      (preset) => preset.id == id,
      orElse: () =>
          throw ArgumentError('unknown platform loudness preset: $id'),
    );
  }

  /// Numeric targets line up with the 4.83 [LoudnessPreset] catalog.
  LoudnessPreset get legacyPreset => switch (id) {
    'youtube' => LoudnessPreset.youtubeWeb,
    'apple-podcasts' => LoudnessPreset.podcastMobile,
    'ebu-r128' => LoudnessPreset.ebuR128,
    _ => LoudnessPreset(
      id: id,
      label: label,
      targetLufs: targetLufs,
      ceilingDbTp: ceilingDbTp,
    ),
  };

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'targetLufs': targetLufs,
    'ceilingDbTp': ceilingDbTp,
    'targetLra': targetLra,
  };
}

/// Pass 1 measurement: Integrated LUFS, True Peak, LRA, and the
/// BS.1770 relative-gate threshold.
final class LoudnessPass1Measurement {
  const LoudnessPass1Measurement({
    required this.integratedLufs,
    required this.truePeakDbTp,
    required this.lra,
    required this.thresholdLufs,
    required this.isSilence,
    required this.samplePeakDb,
    required this.shortTermPartial,
  });

  final double? integratedLufs;
  final double? truePeakDbTp;
  final double? lra;
  final double? thresholdLufs;
  final bool isSilence;
  final double? samplePeakDb;
  final bool shortTermPartial;

  Map<String, Object?> toJson() => {
    'integratedLufs': LoudnessReading.finiteOrNull(integratedLufs),
    'truePeakDbTp': LoudnessReading.finiteOrNull(truePeakDbTp),
    'lra': LoudnessReading.finiteOrNull(lra),
    'thresholdLufs': LoudnessReading.finiteOrNull(thresholdLufs),
    'isSilence': isSilence,
    'samplePeakDb': LoudnessReading.finiteOrNull(samplePeakDb),
    'shortTermPartial': shortTermPartial,
  };
}

/// Pass 2 gain / true-peak limiter plan (does not itself rewrite
/// a user's manual gain).
final class LoudnessPass2Plan {
  const LoudnessPass2Plan({
    required this.gainDb,
    required this.limiterEngaged,
    required this.predictedTruePeakDbTp,
    required this.ceilingDbTp,
    required this.linear,
    required this.method,
  });

  final double gainDb;
  final bool limiterEngaged;
  final double? predictedTruePeakDbTp;
  final double ceilingDbTp;
  final bool linear;

  /// `two-pass-gain-plus-true-peak-limiter` or `silence-no-op`.
  final String method;

  Map<String, Object?> toJson() => {
    'gainDb': LoudnessReading.finiteOrNull(gainDb),
    'limiterEngaged': limiterEngaged,
    'predictedTruePeakDbTp': LoudnessReading.finiteOrNull(
      predictedTruePeakDbTp,
    ),
    'ceilingDbTp': ceilingDbTp,
    'linear': linear,
    'method': method,
  };
}

/// Deterministic FFmpeg `loudnorm` two-pass linear-mode parameters.
final class LoudnormParameters {
  const LoudnormParameters({required this.fields});

  /// Fixed key order used both for the map and the filter string.
  static const keyOrder = <String>[
    'I',
    'TP',
    'LRA',
    'measured_I',
    'measured_LRA',
    'measured_TP',
    'measured_thresh',
    'offset',
    'linear',
    'print_format',
  ];

  final Map<String, String> fields;

  /// `I=-14.0:TP=-1.0:...` with [keyOrder] and no platform variance.
  String get colonArguments {
    return [for (final key in keyOrder) '$key=${fields[key]}'].join(':');
  }

  /// Full filter graph fragment, e.g. `loudnorm=I=-14.0:...`.
  String get filterString => 'loudnorm=$colonArguments';

  Map<String, String> get orderedFields => {
    for (final key in keyOrder) key: fields[key]!,
  };

  Map<String, Object?> toJson() => {
    'fields': orderedFields,
    'filterString': filterString,
  };
}

/// Canonical SmartRenderCache-ready fingerprint of a 6.04 plan.
final class PlatformLoudnessFingerprint {
  const PlatformLoudnessFingerprint({
    required this.canonicalFields,
    required this.canonicalPayload,
    required this.sha256Hex,
  });

  /// Semantic fields only (the digest is not hashed into itself).
  final Map<String, String> canonicalFields;
  final String canonicalPayload;
  final String sha256Hex;

  /// Prefixed string map that can be merged into
  /// `CacheFingerprint.compute(parameters: ...)` or `exportConfig`.
  Map<String, String> get smartRenderCacheFields => {
    for (final entry in canonicalFields.entries)
      'loudness.${entry.key}': entry.value,
    'loudness.sha256': sha256Hex,
  };

  Map<String, Object?> toJson() => {
    'canonicalFields': canonicalFields,
    'canonicalPayload': canonicalPayload,
    'sha256': sha256Hex,
    'smartRenderCacheFields': smartRenderCacheFields,
  };
}

final class PlatformLoudnessPlan {
  const PlatformLoudnessPlan({
    required this.preset,
    required this.pass1,
    required this.pass2,
    required this.loudnorm,
    required this.fingerprint,
  });

  final PlatformLoudnessPreset preset;
  final LoudnessPass1Measurement pass1;
  final LoudnessPass2Plan pass2;
  final LoudnormParameters? loudnorm;
  final PlatformLoudnessFingerprint fingerprint;

  bool get isSilence => pass1.isSilence;
  bool get platformReviewClaimed => false;

  Map<String, Object?> toJson() => {
    'preset': preset.toJson(),
    'pass1': pass1.toJson(),
    'pass2': pass2.toJson(),
    'loudnorm': loudnorm?.toJson(),
    'fingerprint': fingerprint.toJson(),
    'platformReviewClaimed': platformReviewClaimed,
  };
}

/// Two-pass platform loudness planner built on the 4.83 meter / limiter.
final class PlatformLoudnessPlanner {
  PlatformLoudnessPlanner({
    LoudnessMeter? meter,
    LoudnessNormalizer? normalizer,
  }) : meter = meter ?? LoudnessMeter(),
       normalizer = normalizer ?? LoudnessNormalizer();

  final LoudnessMeter meter;
  final LoudnessNormalizer normalizer;

  static const schemaVersion = '1';
  static const kind = 'platform-loudness-normalize';
  static const limiterEpsilonDb = 1e-6;

  bool get v024Claimed => false;
  bool get i060Claimed => false;
  bool get defaultExportUsesLimiter => false;
  bool get platformReviewClaimed => false;

  PlatformLoudnessPlan plan(
    AudioBuffer input, {
    PlatformLoudnessPreset preset = PlatformLoudnessPreset.youtube,
  }) {
    final reading = meter.analyze(input);
    final stats = _measureLraAndThreshold(input);
    final pass1 = LoudnessPass1Measurement(
      integratedLufs: reading.integratedLufs,
      truePeakDbTp: reading.truePeakDbTp,
      lra: stats.lra,
      thresholdLufs: stats.thresholdLufs,
      isSilence: reading.isSilence,
      samplePeakDb: reading.samplePeakDb,
      shortTermPartial: stats.shortTermPartial || reading.shortTermPartial,
    );
    final pass2 = _pass2(preset, pass1);
    final loudnorm = pass1.isSilence ? null : _loudnorm(preset, pass1, pass2);
    final fingerprint = _fingerprint(preset, pass1, pass2);
    final plan = PlatformLoudnessPlan(
      preset: preset,
      pass1: pass1,
      pass2: pass2,
      loudnorm: loudnorm,
      fingerprint: fingerprint,
    );
    _assertFinite(plan);
    return plan;
  }

  /// Opt-in two-pass normalize using the existing 4.83 normalizer
  /// (same limiter algorithm). Manual gain is not rewritten here.
  (AudioBuffer, NormalizationReport, PlatformLoudnessPlan) normalizeTwoPass(
    AudioBuffer input, {
    PlatformLoudnessPreset preset = PlatformLoudnessPreset.youtube,
  }) {
    final planned = plan(input, preset: preset);
    final (output, report) = normalizer.normalizeTwoPass(
      input,
      targetLufs: preset.targetLufs,
      ceilingDbTp: preset.ceilingDbTp,
    );
    return (output, report, planned);
  }

  static LoudnessPass2Plan _pass2(
    PlatformLoudnessPreset preset,
    LoudnessPass1Measurement pass1,
  ) {
    if (pass1.isSilence ||
        pass1.integratedLufs == null ||
        !pass1.integratedLufs!.isFinite) {
      return LoudnessPass2Plan(
        gainDb: 0.0,
        limiterEngaged: false,
        predictedTruePeakDbTp: pass1.truePeakDbTp,
        ceilingDbTp: preset.ceilingDbTp,
        linear: true,
        method: 'silence-no-op',
      );
    }
    final gain = preset.targetLufs - pass1.integratedLufs!;
    final predicted = pass1.truePeakDbTp == null
        ? null
        : pass1.truePeakDbTp! + gain;
    final engaged =
        predicted != null && predicted > preset.ceilingDbTp + limiterEpsilonDb;
    return LoudnessPass2Plan(
      gainDb: gain,
      limiterEngaged: engaged,
      predictedTruePeakDbTp: predicted,
      ceilingDbTp: preset.ceilingDbTp,
      linear: true,
      method: 'two-pass-gain-plus-true-peak-limiter',
    );
  }

  static LoudnormParameters _loudnorm(
    PlatformLoudnessPreset preset,
    LoudnessPass1Measurement pass1,
    LoudnessPass2Plan pass2,
  ) {
    // offset is 0.00 in linear mode: FFmpeg applies I vs measured_I.
    final fields = <String, String>{
      'I': _fmt(preset.targetLufs, 1),
      'TP': _fmt(preset.ceilingDbTp, 1),
      'LRA': _fmt(preset.targetLra, 1),
      'measured_I': _fmt(pass1.integratedLufs!, 2),
      'measured_LRA': _fmt(pass1.lra ?? 0.0, 2),
      'measured_TP': _fmt(pass1.truePeakDbTp ?? 0.0, 2),
      'measured_thresh': _fmt(pass1.thresholdLufs ?? -70.0, 2),
      'offset': _fmt(0.0, 2),
      'linear': pass2.linear ? 'true' : 'false',
      'print_format': 'json',
    };
    return LoudnormParameters(fields: Map.unmodifiable(fields));
  }

  static PlatformLoudnessFingerprint _fingerprint(
    PlatformLoudnessPreset preset,
    LoudnessPass1Measurement pass1,
    LoudnessPass2Plan pass2,
  ) {
    String measured(double? value) =>
        value != null && value.isFinite ? _fmt(value, 2) : 'n/a';
    final fields = <String, String>{
      'kind': kind,
      'schemaVersion': schemaVersion,
      'presetId': preset.id,
      'targetLufs': _fmt(preset.targetLufs, 2),
      'targetTruePeakDbTp': _fmt(preset.ceilingDbTp, 2),
      'targetLra': _fmt(preset.targetLra, 2),
      'linear': pass2.linear ? 'true' : 'false',
      'inputIsSilence': pass1.isSilence ? 'true' : 'false',
      'measuredIntegratedLufs': measured(pass1.integratedLufs),
      'measuredTruePeakDbTp': measured(pass1.truePeakDbTp),
      'measuredLra': measured(pass1.lra),
      'measuredThresholdLufs': measured(pass1.thresholdLufs),
      'gainDb': _fmt(pass2.gainDb, 2),
      'limiterEngaged': pass2.limiterEngaged ? 'true' : 'false',
    };
    final payload = canonicalFieldPayload(fields);
    return PlatformLoudnessFingerprint(
      canonicalFields: Map.unmodifiable(fields),
      canonicalPayload: payload,
      sha256Hex: Sha256.hashUtf8(payload),
    );
  }

  /// Compact JSON object with lexicographically sorted keys. Number
  /// and boolean values are already formatted as strings.
  static String canonicalFieldPayload(Map<String, String> fields) {
    final keys = fields.keys.toList()..sort();
    return '{${[for (final key in keys) '${jsonEncode(key)}:${jsonEncode(fields[key])}'].join(',')}}';
  }

  static String _fmt(double value, int digits) {
    final normalized = value.abs() < 1e-12 ? 0.0 : value;
    return normalized.toStringAsFixed(digits);
  }

  static void _assertFinite(PlatformLoudnessPlan plan) {
    void walk(Object? value) {
      if (value is double && !value.isFinite) {
        throw StateError('NaN/Inf leaked into platform loudness JSON');
      }
      if (value is Map) {
        for (final item in value.values) {
          walk(item);
        }
      }
      if (value is List) {
        for (final item in value) {
          walk(item);
        }
      }
    }

    walk(plan.toJson());
  }
}

final class _LraStats {
  const _LraStats({
    required this.lra,
    required this.thresholdLufs,
    required this.shortTermPartial,
  });

  final double? lra;
  final double? thresholdLufs;
  final bool shortTermPartial;
}

/// EBU R128 / Tech 3342 LRA plus the BS.1770-4 integrated relative
/// threshold. Windowing matches [LoudnessMeter]: 400 ms / 3 s blocks
/// with a 100 ms hop.
_LraStats _measureLraAndThreshold(AudioBuffer buffer) {
  final weights = LoudnessMeter.channelWeights(buffer.channels);
  final weighting = KWeighting.forSampleRate(buffer.sampleRate);
  final filtered = [
    for (final plane in buffer.planes) weighting.process(plane),
  ];
  final hop = math.max(1, (buffer.sampleRate * 0.1).round());
  final blockM = math.max(1, (buffer.sampleRate * 0.4).round());
  final blockS = math.max(1, (buffer.sampleRate * 3.0).round());

  final blockSquares = <double>[];
  for (var start = 0; start + blockM <= buffer.frames; start += hop) {
    blockSquares.add(_weightedMeanSquare(filtered, weights, start, blockM));
  }
  final shortTermPartial = buffer.frames < blockS;
  final shortSquares = <double>[];
  if (buffer.frames > 0) {
    if (shortTermPartial) {
      shortSquares.add(
        _weightedMeanSquare(filtered, weights, 0, buffer.frames),
      );
    } else {
      for (var start = 0; start + blockS <= buffer.frames; start += hop) {
        shortSquares.add(_weightedMeanSquare(filtered, weights, start, blockS));
      }
    }
  }

  final absolute = LoudnessMeter.meanSquareThreshold(-70.0);
  final afterAbsolute = [
    for (final z in blockSquares)
      if (z >= absolute) z,
  ];
  double? threshold;
  if (afterAbsolute.isNotEmpty) {
    final absMeanLufs = LoudnessMeter.lufsFromMeanSquare(_mean(afterAbsolute));
    threshold = absMeanLufs - 10.0;
  }

  double? lra;
  final shortLufs = <double>[
    for (final z in shortSquares)
      if (z >= absolute) LoudnessMeter.lufsFromMeanSquare(z),
  ];
  if (shortLufs.isNotEmpty) {
    final absMean = _mean(shortLufs);
    final relative = absMean - 20.0;
    final gated = [
      for (final lu in shortLufs)
        if (lu >= relative) lu,
    ];
    if (gated.isNotEmpty) {
      gated.sort();
      final p10 = _percentile(gated, 10);
      final p95 = _percentile(gated, 95);
      final span = p95 - p10;
      lra = span < 0 ? 0.0 : span;
    } else {
      lra = 0.0;
    }
  }

  return _LraStats(
    lra: LoudnessReading.finiteOrNull(lra),
    thresholdLufs: LoudnessReading.finiteOrNull(threshold),
    shortTermPartial: shortTermPartial,
  );
}

double _weightedMeanSquare(
  List<List<double>> planes,
  List<double> weights,
  int start,
  int length,
) {
  if (length <= 0) return 0;
  var sum = 0.0;
  for (var channel = 0; channel < planes.length; channel++) {
    final weight = channel < weights.length ? weights[channel] : 1.0;
    if (weight == 0) continue;
    var acc = 0.0;
    final plane = planes[channel];
    final end = math.min(start + length, plane.length);
    for (var i = start; i < end; i++) {
      final s = plane[i];
      acc += s * s;
    }
    final count = end - start;
    if (count > 0) sum += weight * (acc / count);
  }
  return sum;
}

double _mean(List<double> values) {
  var sum = 0.0;
  for (final value in values) {
    sum += value;
  }
  return sum / values.length;
}

double _percentile(List<double> sorted, double p) {
  if (sorted.isEmpty) return 0;
  if (sorted.length == 1) return sorted.first;
  final x = (p / 100.0) * (sorted.length - 1);
  final i = x.floor();
  final f = x - i;
  if (i + 1 >= sorted.length) return sorted.last;
  return sorted[i] * (1 - f) + sorted[i + 1] * f;
}
