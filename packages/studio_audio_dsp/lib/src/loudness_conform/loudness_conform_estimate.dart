/// Predicted programme-loudness figures after conformity.
/// Web-safe: no dart:io.
library;

import 'loudness_conform_units.dart';

/// Deterministic estimate of how the compiled two-pass `loudnorm`
/// should move the input metrics. These are planning figures, not a
/// claim of a measured FFmpeg result.
final class LoudnessConformEstimate {
  LoudnessConformEstimate({
    required double estimatedIntegratedLufs,
    required double estimatedShortTermLufs,
    required double estimatedLoudnessRangeLu,
    required double estimatedTruePeakDbTp,
  }) : estimatedIntegratedLufs = canonicalizeConformDouble(
         estimatedIntegratedLufs,
       ),
       estimatedShortTermLufs = canonicalizeConformDouble(
         estimatedShortTermLufs,
       ),
       estimatedLoudnessRangeLu = canonicalizeConformDouble(
         estimatedLoudnessRangeLu,
       ),
       estimatedTruePeakDbTp = canonicalizeConformDouble(
         estimatedTruePeakDbTp,
       ) {
    _validate();
  }

  static const jsonKeys = <String>[
    'estimatedIntegratedLufs',
    'estimatedShortTermLufs',
    'estimatedLoudnessRangeLu',
    'estimatedTruePeakDbTp',
  ];

  final double estimatedIntegratedLufs;
  final double estimatedShortTermLufs;
  final double estimatedLoudnessRangeLu;
  final double estimatedTruePeakDbTp;

  void _validate() {
    requireInRange(
      estimatedIntegratedLufs,
      'estimatedIntegratedLufs',
      loudnessConformMetricMin,
      loudnessConformMetricMax,
    );
    requireInRange(
      estimatedShortTermLufs,
      'estimatedShortTermLufs',
      loudnessConformMetricMin,
      loudnessConformMetricMax,
    );
    requireInRange(
      estimatedLoudnessRangeLu,
      'estimatedLoudnessRangeLu',
      loudnessConformLraMin,
      loudnessConformLraMax,
    );
    requireInRange(
      estimatedTruePeakDbTp,
      'estimatedTruePeakDbTp',
      loudnessConformMetricMin,
      loudnessConformMetricMax,
    );
  }

  Map<String, Object?> toJson() => {
    'estimatedIntegratedLufs': estimatedIntegratedLufs,
    'estimatedShortTermLufs': estimatedShortTermLufs,
    'estimatedLoudnessRangeLu': estimatedLoudnessRangeLu,
    'estimatedTruePeakDbTp': estimatedTruePeakDbTp,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static LoudnessConformEstimate fromJson(Map<String, Object?> json) {
    return LoudnessConformEstimate(
      estimatedIntegratedLufs: requireJsonFiniteArg(
        json,
        'estimatedIntegratedLufs',
      ),
      estimatedShortTermLufs: requireJsonFiniteArg(
        json,
        'estimatedShortTermLufs',
      ),
      estimatedLoudnessRangeLu: requireJsonFiniteArg(
        json,
        'estimatedLoudnessRangeLu',
      ),
      estimatedTruePeakDbTp: requireJsonFiniteArg(
        json,
        'estimatedTruePeakDbTp',
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is LoudnessConformEstimate &&
        other.estimatedIntegratedLufs == estimatedIntegratedLufs &&
        other.estimatedShortTermLufs == estimatedShortTermLufs &&
        other.estimatedLoudnessRangeLu == estimatedLoudnessRangeLu &&
        other.estimatedTruePeakDbTp == estimatedTruePeakDbTp;
  }

  @override
  int get hashCode => Object.hash(
    estimatedIntegratedLufs,
    estimatedShortTermLufs,
    estimatedLoudnessRangeLu,
    estimatedTruePeakDbTp,
  );
}
