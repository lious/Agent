/// Beat-sync cut policy, modes, and recommended transitions.
/// Pure Dart, web-safe: no dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';

import '../codes.dart';

/// How interior cut points are chosen from a beat grid.
enum BeatSyncCutMode {
  /// Cut on every unique beat marker.
  everyBeat,

  /// Cut only on strong beats (downbeats and/or threshold-qualified).
  strongBeat,

  /// Cut on measure heads (`index % beatsPerMeasure == 0`).
  measure,

  /// Cut on every beat plus the deterministic midpoint of each adjacent pair.
  halfBeat,
}

/// Recommended visual transition at a cut point.
enum BeatSyncTransitionType {
  hardCut,
  flash,
  zoomPunch,
  crossDissolve,
  whipPan,
}

/// Why a cut point exists on the planned timeline.
enum BeatSyncCutReason {
  timelineStart,
  timelineEnd,
  everyBeat,
  strongBeat,
  measureHead,
  halfBeat,
  maxDurationSplit,
}

/// How [BeatSyncCutMode.strongBeat] (and strong-beat tagging) is decided.
enum BeatSyncStrongBeatSelection {
  /// First beat of each measure (`index % beatsPerMeasure == 0`).
  measureHead,

  /// Beats whose strength and confidence meet the policy thresholds.
  threshold,

  /// Union of measure heads and threshold-qualified beats.
  thresholdOrMeasureHead,
}

extension BeatSyncCutModeWire on BeatSyncCutMode {
  String get wireName => name;

  static BeatSyncCutMode parse(
    String raw, {
    String path = 'beatSync.policy.mode',
  }) {
    for (final value in BeatSyncCutMode.values) {
      if (value.name == raw || value.name.toLowerCase() == raw.toLowerCase()) {
        return value;
      }
    }
    throw StudioException(dspUnsupportedLayout, path);
  }
}

extension BeatSyncTransitionTypeWire on BeatSyncTransitionType {
  String get wireName => name;

  static BeatSyncTransitionType parse(
    String raw, {
    String path = 'beatSync.policy.transition',
  }) {
    for (final value in BeatSyncTransitionType.values) {
      if (value.name == raw || value.name.toLowerCase() == raw.toLowerCase()) {
        return value;
      }
    }
    throw StudioException(dspUnsupportedLayout, path);
  }
}

extension BeatSyncCutReasonWire on BeatSyncCutReason {
  String get wireName => name;

  static BeatSyncCutReason parse(
    String raw, {
    String path = 'beatSync.cut.reason',
  }) {
    for (final value in BeatSyncCutReason.values) {
      if (value.name == raw || value.name.toLowerCase() == raw.toLowerCase()) {
        return value;
      }
    }
    throw StudioException(dspUnsupportedLayout, path);
  }
}

extension BeatSyncStrongBeatSelectionWire on BeatSyncStrongBeatSelection {
  String get wireName => name;

  static BeatSyncStrongBeatSelection parse(
    String raw, {
    String path = 'beatSync.policy.strongBeatSelection',
  }) {
    for (final value in BeatSyncStrongBeatSelection.values) {
      if (value.name == raw || value.name.toLowerCase() == raw.toLowerCase()) {
        return value;
      }
    }
    throw StudioException(dspUnsupportedLayout, path);
  }
}

/// Tunables for [BeatSyncCutPlanner]. All numeric fields are validated
/// up front; there is no silent clamping of illegal values.
final class BeatSyncCutPolicy {
  BeatSyncCutPolicy({
    this.mode = BeatSyncCutMode.everyBeat,
    this.beatsPerMeasure = 4,
    this.minShotDurationSec = 0,
    this.maxShotDurationSec,
    this.minStrongBeatStrength = 0,
    this.minStrongBeatConfidence = 0,
    this.strongBeatSelection = BeatSyncStrongBeatSelection.measureHead,
    this.strongBeatTransition = BeatSyncTransitionType.zoomPunch,
    this.regularTransition = BeatSyncTransitionType.hardCut,
    this.splitTransition = BeatSyncTransitionType.hardCut,
    this.timeEpsilonSec = 1e-6,
  }) {
    validate();
  }

  /// Default every-beat policy with no min/max shot constraints.
  static final standard = BeatSyncCutPolicy();

  final BeatSyncCutMode mode;
  final int beatsPerMeasure;
  final double minShotDurationSec;

  /// When null, over-long gaps are left intact.
  final double? maxShotDurationSec;
  final double minStrongBeatStrength;
  final double minStrongBeatConfidence;
  final BeatSyncStrongBeatSelection strongBeatSelection;
  final BeatSyncTransitionType strongBeatTransition;
  final BeatSyncTransitionType regularTransition;
  final BeatSyncTransitionType splitTransition;
  final double timeEpsilonSec;

  void validate() {
    if (beatsPerMeasure < 1) {
      throw const StudioException(
        dspUnsupportedLayout,
        'beatSync.policy.beatsPerMeasure',
      );
    }
    _requireFiniteNonNegative(
      minShotDurationSec,
      'beatSync.policy.minShotDurationSec',
    );
    final maxShot = maxShotDurationSec;
    if (maxShot != null) {
      _requireFinitePositive(maxShot, 'beatSync.policy.maxShotDurationSec');
      if (maxShot < minShotDurationSec) {
        throw const StudioException(
          dspUnsupportedLayout,
          'beatSync.policy.maxShotDurationSec',
        );
      }
    }
    _requireFiniteNonNegative(
      minStrongBeatStrength,
      'beatSync.policy.minStrongBeatStrength',
    );
    _requireFinite(
      minStrongBeatConfidence,
      'beatSync.policy.minStrongBeatConfidence',
    );
    if (minStrongBeatConfidence < 0 || minStrongBeatConfidence > 1) {
      throw const StudioException(
        dspUnsupportedLayout,
        'beatSync.policy.minStrongBeatConfidence',
      );
    }
    _requireFinitePositive(timeEpsilonSec, 'beatSync.policy.timeEpsilonSec');
  }

  Map<String, Object?> toJson() => {
    'mode': mode.wireName,
    'beatsPerMeasure': beatsPerMeasure,
    'minShotDurationSec': minShotDurationSec,
    'maxShotDurationSec': maxShotDurationSec,
    'minStrongBeatStrength': minStrongBeatStrength,
    'minStrongBeatConfidence': minStrongBeatConfidence,
    'strongBeatSelection': strongBeatSelection.wireName,
    'strongBeatTransition': strongBeatTransition.wireName,
    'regularTransition': regularTransition.wireName,
    'splitTransition': splitTransition.wireName,
    'timeEpsilonSec': timeEpsilonSec,
  };

  factory BeatSyncCutPolicy.fromJson(Map<String, Object?> json) {
    return BeatSyncCutPolicy(
      mode: json['mode'] == null
          ? BeatSyncCutMode.everyBeat
          : BeatSyncCutModeWire.parse(
              _asString(json['mode'], 'beatSync.policy.mode'),
            ),
      beatsPerMeasure: _asInt(
        json['beatsPerMeasure'],
        'beatSync.policy.beatsPerMeasure',
        defaultValue: 4,
      ),
      minShotDurationSec: _asDouble(
        json['minShotDurationSec'],
        'beatSync.policy.minShotDurationSec',
        defaultValue: 0,
      ),
      maxShotDurationSec: json['maxShotDurationSec'] == null
          ? null
          : _asDouble(
              json['maxShotDurationSec'],
              'beatSync.policy.maxShotDurationSec',
            ),
      minStrongBeatStrength: _asDouble(
        json['minStrongBeatStrength'],
        'beatSync.policy.minStrongBeatStrength',
        defaultValue: 0,
      ),
      minStrongBeatConfidence: _asDouble(
        json['minStrongBeatConfidence'],
        'beatSync.policy.minStrongBeatConfidence',
        defaultValue: 0,
      ),
      strongBeatSelection: json['strongBeatSelection'] == null
          ? BeatSyncStrongBeatSelection.measureHead
          : BeatSyncStrongBeatSelectionWire.parse(
              _asString(
                json['strongBeatSelection'],
                'beatSync.policy.strongBeatSelection',
              ),
            ),
      strongBeatTransition: json['strongBeatTransition'] == null
          ? BeatSyncTransitionType.zoomPunch
          : BeatSyncTransitionTypeWire.parse(
              _asString(
                json['strongBeatTransition'],
                'beatSync.policy.strongBeatTransition',
              ),
              path: 'beatSync.policy.strongBeatTransition',
            ),
      regularTransition: json['regularTransition'] == null
          ? BeatSyncTransitionType.hardCut
          : BeatSyncTransitionTypeWire.parse(
              _asString(
                json['regularTransition'],
                'beatSync.policy.regularTransition',
              ),
              path: 'beatSync.policy.regularTransition',
            ),
      splitTransition: json['splitTransition'] == null
          ? BeatSyncTransitionType.hardCut
          : BeatSyncTransitionTypeWire.parse(
              _asString(
                json['splitTransition'],
                'beatSync.policy.splitTransition',
              ),
              path: 'beatSync.policy.splitTransition',
            ),
      timeEpsilonSec: _asDouble(
        json['timeEpsilonSec'],
        'beatSync.policy.timeEpsilonSec',
        defaultValue: 1e-6,
      ),
    );
  }
}

void _requireFinite(double value, String path) {
  if (!value.isFinite) {
    throw StudioException(dspUnsupportedLayout, path);
  }
}

void _requireFiniteNonNegative(double value, String path) {
  _requireFinite(value, path);
  if (value < 0) {
    throw StudioException(dspUnsupportedLayout, path);
  }
}

void _requireFinitePositive(double value, String path) {
  _requireFinite(value, path);
  if (value <= 0) {
    throw StudioException(dspUnsupportedLayout, path);
  }
}

String _asString(Object? raw, String path) {
  if (raw is String && raw.isNotEmpty) return raw;
  throw StudioException(dspUnsupportedLayout, path);
}

int _asInt(Object? raw, String path, {int? defaultValue}) {
  if (raw == null && defaultValue != null) return defaultValue;
  if (raw is int) return raw;
  if (raw is num && raw == raw.roundToDouble()) return raw.toInt();
  throw StudioException(dspUnsupportedLayout, path);
}

double _asDouble(Object? raw, String path, {double? defaultValue}) {
  if (raw == null && defaultValue != null) return defaultValue;
  if (raw is num) return raw.toDouble();
  throw StudioException(dspUnsupportedLayout, path);
}
