/// Validated multicam alignment configuration. Web-safe: no dart:io.
library;

import 'dart:convert';

import 'multicam_sync_strategy.dart';
import 'multicam_sync_units.dart';

/// Analysis / search parameters for [MulticamSyncEngine].
///
/// [envelopeHopMs] is both the RMS window and the hop of the energy
/// envelope. A parabolic (sub-hop) interpolation is applied around
/// the NCC peak so the reported delay is not quantized to the hop.
final class MulticamSyncConfig {
  MulticamSyncConfig({
    this.strategy = MulticamSyncStrategy.hybridVerify,
    double maxSearchOffsetMs = multicamDefaultMaxSearchOffsetMs,
    double minConfidence = multicamDefaultMinConfidence,
    required double frameRate,
    this.referenceCameraId,
    double envelopeHopMs = multicamDefaultEnvelopeHopMs,
    double driftWarningThresholdMs = multicamDefaultDriftWarningThresholdMs,
  }) : maxSearchOffsetMs = canonicalizeSyncDouble(
         maxSearchOffsetMs,
         'maxSearchOffsetMs',
       ),
       minConfidence = canonicalizeUnitInterval(minConfidence, 'minConfidence'),
       frameRate = canonicalizeSyncDouble(frameRate, 'frameRate'),
       envelopeHopMs = canonicalizeSyncDouble(envelopeHopMs, 'envelopeHopMs'),
       driftWarningThresholdMs = canonicalizeSyncDouble(
         driftWarningThresholdMs,
         'driftWarningThresholdMs',
       ) {
    _validate();
  }

  static const jsonKeys = <String>[
    'strategy',
    'maxSearchOffsetMs',
    'minConfidence',
    'frameRate',
    'referenceCameraId',
    'envelopeHopMs',
    'driftWarningThresholdMs',
  ];

  final MulticamSyncStrategy strategy;
  final double maxSearchOffsetMs;
  final double minConfidence;
  final double frameRate;

  /// Preferred reference camera id. When `null`, the engine uses the
  /// first track in the input list (deterministic).
  final String? referenceCameraId;
  final double envelopeHopMs;
  final double driftWarningThresholdMs;

  /// Integer / NTSC-family nominal fps used by SMPTE math.
  int get nominalFrameRate => nominalSmpteFrameRate(frameRate, 'frameRate');

  void _validate() {
    requireInRange(
      maxSearchOffsetMs,
      'maxSearchOffsetMs',
      multicamMaxSearchOffsetMsMin,
      multicamMaxSearchOffsetMsMax,
    );
    requireInRange(minConfidence, 'minConfidence', 0.0, 1.0);
    requireInRange(
      frameRate,
      'frameRate',
      multicamFrameRateMin,
      multicamFrameRateMax,
    );
    // Reject rates that cannot be used for SMPTE conversion.
    nominalSmpteFrameRate(frameRate, 'frameRate');
    final referenceId = referenceCameraId;
    if (referenceId != null) {
      requireNonEmpty(referenceId, 'referenceCameraId');
    }
    requireInRange(
      envelopeHopMs,
      'envelopeHopMs',
      multicamEnvelopeHopMsMin,
      multicamEnvelopeHopMsMax,
    );
    requireInRange(
      driftWarningThresholdMs,
      'driftWarningThresholdMs',
      multicamDriftWarningThresholdMsMin,
      multicamDriftWarningThresholdMsMax,
    );
  }

  Map<String, Object?> toJson() => {
    'strategy': strategy.id,
    'maxSearchOffsetMs': maxSearchOffsetMs,
    'minConfidence': minConfidence,
    'frameRate': frameRate,
    'referenceCameraId': referenceCameraId,
    'envelopeHopMs': envelopeHopMs,
    'driftWarningThresholdMs': driftWarningThresholdMs,
  };

  String toCanonicalJson() => encodeCanonicalSyncJson(toJson());

  static MulticamSyncConfig fromJson(Map<String, Object?> json) {
    return MulticamSyncConfig(
      strategy: MulticamSyncStrategy.fromId(
        requireJsonStringArg(json, 'strategy'),
      ),
      maxSearchOffsetMs: requireJsonFiniteArg(json, 'maxSearchOffsetMs'),
      minConfidence: requireJsonFiniteArg(json, 'minConfidence'),
      frameRate: requireJsonFiniteArg(json, 'frameRate'),
      referenceCameraId: requireJsonNullableStringArg(
        json,
        'referenceCameraId',
      ),
      envelopeHopMs: requireJsonFiniteArg(json, 'envelopeHopMs'),
      driftWarningThresholdMs: requireJsonFiniteArg(
        json,
        'driftWarningThresholdMs',
      ),
    );
  }

  static MulticamSyncConfig fromCanonicalJson(String encoded) {
    return MulticamSyncConfig.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'config'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MulticamSyncConfig &&
        other.strategy == strategy &&
        other.maxSearchOffsetMs == maxSearchOffsetMs &&
        other.minConfidence == minConfidence &&
        other.frameRate == frameRate &&
        other.referenceCameraId == referenceCameraId &&
        other.envelopeHopMs == envelopeHopMs &&
        other.driftWarningThresholdMs == driftWarningThresholdMs;
  }

  @override
  int get hashCode => Object.hash(
    strategy,
    maxSearchOffsetMs,
    minConfidence,
    frameRate,
    referenceCameraId,
    envelopeHopMs,
    driftWarningThresholdMs,
  );
}
