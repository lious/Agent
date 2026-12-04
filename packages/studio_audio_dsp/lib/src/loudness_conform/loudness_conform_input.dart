/// Already-measured programme loudness figures consumed by the planner.
/// Web-safe: no dart:io.
library;

import 'loudness_conform_units.dart';

/// Measured integrated / short-term loudness, LRA and true peak for
/// one programme. Optional [measuredThreshLufs] and [offset] are used
/// when a first-pass `loudnorm` JSON result is already available;
/// otherwise the planner fills a BS.1770 relative-gate default and a
/// 0 dB offset.
final class LoudnessConformInput {
  LoudnessConformInput({
    required double integratedLufs,
    required double shortTermLufs,
    required double loudnessRangeLu,
    required double truePeakDbTp,
    double? measuredThreshLufs,
    double? offset,
  }) : integratedLufs = canonicalizeConformDouble(integratedLufs),
       shortTermLufs = canonicalizeConformDouble(shortTermLufs),
       loudnessRangeLu = canonicalizeConformDouble(loudnessRangeLu),
       truePeakDbTp = canonicalizeConformDouble(truePeakDbTp),
       measuredThreshLufs = measuredThreshLufs == null
           ? null
           : canonicalizeConformDouble(measuredThreshLufs),
       offset = offset == null ? null : canonicalizeConformDouble(offset) {
    _validate();
  }

  static const jsonKeys = <String>[
    'integratedLufs',
    'shortTermLufs',
    'loudnessRangeLu',
    'truePeakDbTp',
    'measuredThreshLufs',
    'offset',
  ];

  /// Integrated (programme) loudness, in LUFS.
  final double integratedLufs;

  /// Short-term loudness, in LUFS.
  final double shortTermLufs;

  /// Loudness range (LRA), in LU.
  final double loudnessRangeLu;

  /// True-peak estimate, in dBTP.
  final double truePeakDbTp;

  /// Optional measured `loudnorm` relative-gate threshold, in LUFS.
  final double? measuredThreshLufs;

  /// Optional second-pass `loudnorm` `offset` in dB (typically the
  /// first-pass `target_offset`).
  final double? offset;

  /// Threshold actually written into `measured_thresh`.
  double get effectiveMeasuredThreshLufs =>
      measuredThreshLufs ?? defaultMeasuredThreshLufs(integratedLufs);

  /// Offset actually written into `offset` (0.0 when omitted).
  double get effectiveOffset => offset ?? 0.0;

  void _validate() {
    requireInRange(
      integratedLufs,
      'integratedLufs',
      loudnessConformMetricMin,
      loudnessConformMetricMax,
    );
    requireInRange(
      shortTermLufs,
      'shortTermLufs',
      loudnessConformMetricMin,
      loudnessConformMetricMax,
    );
    requireInRange(
      loudnessRangeLu,
      'loudnessRangeLu',
      loudnessConformLraMin,
      loudnessConformLraMax,
    );
    requireInRange(
      truePeakDbTp,
      'truePeakDbTp',
      loudnessConformMetricMin,
      loudnessConformMetricMax,
    );
    final thresh = measuredThreshLufs;
    if (thresh != null) {
      requireInRange(
        thresh,
        'measuredThreshLufs',
        loudnessConformMeasuredIMin,
        loudnessConformMeasuredIMax,
      );
    }
    final off = offset;
    if (off != null) {
      requireInRange(
        off,
        'offset',
        loudnessConformOffsetMin,
        loudnessConformOffsetMax,
      );
    }
  }

  Map<String, Object?> toJson() => {
    'integratedLufs': integratedLufs,
    'shortTermLufs': shortTermLufs,
    'loudnessRangeLu': loudnessRangeLu,
    'truePeakDbTp': truePeakDbTp,
    'measuredThreshLufs': measuredThreshLufs,
    'offset': offset,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static LoudnessConformInput fromJson(Map<String, Object?> json) {
    return LoudnessConformInput(
      integratedLufs: requireJsonFiniteArg(json, 'integratedLufs'),
      shortTermLufs: requireJsonFiniteArg(json, 'shortTermLufs'),
      loudnessRangeLu: requireJsonFiniteArg(json, 'loudnessRangeLu'),
      truePeakDbTp: requireJsonFiniteArg(json, 'truePeakDbTp'),
      measuredThreshLufs: optionalJsonFiniteArg(json, 'measuredThreshLufs'),
      offset: optionalJsonFiniteArg(json, 'offset'),
    );
  }

  LoudnessConformInput copyWith({
    double? integratedLufs,
    double? shortTermLufs,
    double? loudnessRangeLu,
    double? truePeakDbTp,
    double? measuredThreshLufs,
    double? offset,
    bool clearMeasuredThreshLufs = false,
    bool clearOffset = false,
  }) {
    return LoudnessConformInput(
      integratedLufs: integratedLufs ?? this.integratedLufs,
      shortTermLufs: shortTermLufs ?? this.shortTermLufs,
      loudnessRangeLu: loudnessRangeLu ?? this.loudnessRangeLu,
      truePeakDbTp: truePeakDbTp ?? this.truePeakDbTp,
      measuredThreshLufs: clearMeasuredThreshLufs
          ? null
          : (measuredThreshLufs ?? this.measuredThreshLufs),
      offset: clearOffset ? null : (offset ?? this.offset),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LoudnessConformInput &&
        other.integratedLufs == integratedLufs &&
        other.shortTermLufs == shortTermLufs &&
        other.loudnessRangeLu == loudnessRangeLu &&
        other.truePeakDbTp == truePeakDbTp &&
        other.measuredThreshLufs == measuredThreshLufs &&
        other.offset == offset;
  }

  @override
  int get hashCode => Object.hash(
    integratedLufs,
    shortTermLufs,
    loudnessRangeLu,
    truePeakDbTp,
    measuredThreshLufs,
    offset,
  );
}
