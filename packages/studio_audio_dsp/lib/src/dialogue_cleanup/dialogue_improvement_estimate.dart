/// Predicted dialogue-cleanup improvements. Web-safe: no dart:io.
library;

import 'dialogue_cleanup_units.dart';

/// Deterministic estimate of how the compiled chain should move the
/// input diagnostics. These are planning figures, not a claim of a
/// measured FFmpeg result.
final class DialogueImprovementEstimate {
  DialogueImprovementEstimate({
    required double estimatedSnrImprovementDb,
    required double estimatedRumbleReductionDb,
    required double estimatedSibilanceReductionDb,
    required double estimatedOutputLufs,
    required double estimatedOutputTruePeakDbTp,
  }) : estimatedSnrImprovementDb = canonicalizeFxDouble(
         estimatedSnrImprovementDb,
       ),
       estimatedRumbleReductionDb = canonicalizeFxDouble(
         estimatedRumbleReductionDb,
       ),
       estimatedSibilanceReductionDb = canonicalizeFxDouble(
         estimatedSibilanceReductionDb,
       ),
       estimatedOutputLufs = canonicalizeFxDouble(estimatedOutputLufs),
       estimatedOutputTruePeakDbTp = canonicalizeFxDouble(
         estimatedOutputTruePeakDbTp,
       ) {
    _validate();
  }

  static const jsonKeys = <String>[
    'estimatedSnrImprovementDb',
    'estimatedRumbleReductionDb',
    'estimatedSibilanceReductionDb',
    'estimatedOutputLufs',
    'estimatedOutputTruePeakDbTp',
  ];

  final double estimatedSnrImprovementDb;
  final double estimatedRumbleReductionDb;
  final double estimatedSibilanceReductionDb;
  final double estimatedOutputLufs;
  final double estimatedOutputTruePeakDbTp;

  void _validate() {
    requireFinite(estimatedSnrImprovementDb, 'estimatedSnrImprovementDb');
    requireFinite(estimatedRumbleReductionDb, 'estimatedRumbleReductionDb');
    requireFinite(
      estimatedSibilanceReductionDb,
      'estimatedSibilanceReductionDb',
    );
    requireFinite(estimatedOutputLufs, 'estimatedOutputLufs');
    requireFinite(estimatedOutputTruePeakDbTp, 'estimatedOutputTruePeakDbTp');
    if (estimatedSnrImprovementDb < 0) {
      throw ArgumentError.value(
        estimatedSnrImprovementDb,
        'estimatedSnrImprovementDb',
        'must be >= 0',
      );
    }
    if (estimatedRumbleReductionDb < 0) {
      throw ArgumentError.value(
        estimatedRumbleReductionDb,
        'estimatedRumbleReductionDb',
        'must be >= 0',
      );
    }
    if (estimatedSibilanceReductionDb < 0) {
      throw ArgumentError.value(
        estimatedSibilanceReductionDb,
        'estimatedSibilanceReductionDb',
        'must be >= 0',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'estimatedSnrImprovementDb': estimatedSnrImprovementDb,
    'estimatedRumbleReductionDb': estimatedRumbleReductionDb,
    'estimatedSibilanceReductionDb': estimatedSibilanceReductionDb,
    'estimatedOutputLufs': estimatedOutputLufs,
    'estimatedOutputTruePeakDbTp': estimatedOutputTruePeakDbTp,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueImprovementEstimate fromJson(Map<String, Object?> json) {
    return DialogueImprovementEstimate(
      estimatedSnrImprovementDb: requireJsonFiniteArg(
        json,
        'estimatedSnrImprovementDb',
      ),
      estimatedRumbleReductionDb: requireJsonFiniteArg(
        json,
        'estimatedRumbleReductionDb',
      ),
      estimatedSibilanceReductionDb: requireJsonFiniteArg(
        json,
        'estimatedSibilanceReductionDb',
      ),
      estimatedOutputLufs: requireJsonFiniteArg(json, 'estimatedOutputLufs'),
      estimatedOutputTruePeakDbTp: requireJsonFiniteArg(
        json,
        'estimatedOutputTruePeakDbTp',
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueImprovementEstimate &&
        other.estimatedSnrImprovementDb == estimatedSnrImprovementDb &&
        other.estimatedRumbleReductionDb == estimatedRumbleReductionDb &&
        other.estimatedSibilanceReductionDb == estimatedSibilanceReductionDb &&
        other.estimatedOutputLufs == estimatedOutputLufs &&
        other.estimatedOutputTruePeakDbTp == estimatedOutputTruePeakDbTp;
  }

  @override
  int get hashCode => Object.hash(
    estimatedSnrImprovementDb,
    estimatedRumbleReductionDb,
    estimatedSibilanceReductionDb,
    estimatedOutputLufs,
    estimatedOutputTruePeakDbTp,
  );
}
