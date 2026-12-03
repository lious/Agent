/// Master-bus dynamic-headroom / clipping-risk audit. Web-safe: no dart:io.
library;

import 'audio_stem_role.dart';
import 'stems_units.dart';

/// Estimated mix-bus clipping risk relative to the true-peak ceiling.
enum StemClippingRisk {
  low('low'),
  moderate('moderate'),
  high('high');

  const StemClippingRisk(this.id);

  final String id;

  static StemClippingRisk fromId(String id) {
    return StemClippingRisk.values.firstWhere(
      (value) => value.id == id,
      orElse: () =>
          throw ArgumentError.value(id, 'clippingRisk', 'unknown clipping risk'),
    );
  }
}

/// Overall audit grade. Fail outranks warn, which outranks pass.
enum StemMasteringStatus {
  pass('pass'),
  warn('warn'),
  fail('fail');

  const StemMasteringStatus(this.id);

  final String id;

  static StemMasteringStatus fromId(String id) {
    return StemMasteringStatus.values.firstWhere(
      (value) => value.id == id,
      orElse: () =>
          throw ArgumentError.value(id, 'status', 'unknown mastering status'),
    );
  }
}

/// Severity of a single [StemMasteringFinding].
enum StemMasteringFindingSeverity {
  warn('warn'),
  fail('fail');

  const StemMasteringFindingSeverity(this.id);

  final String id;

  static StemMasteringFindingSeverity fromId(String id) {
    return StemMasteringFindingSeverity.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'severity',
        'unknown mastering finding severity',
      ),
    );
  }
}

/// Structured diagnostic emitted by the stem-mastering auditor.
final class StemMasteringFinding {
  StemMasteringFinding({
    required this.code,
    required this.severity,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const jsonKeys = <String>[
    'code',
    'severity',
    'messageZh',
    'messageEn',
  ];

  final String code;
  final StemMasteringFindingSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, Object?> toJson() => {
    'code': code,
    'severity': severity.id,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static StemMasteringFinding fromJson(Map<String, Object?> json) {
    return StemMasteringFinding(
      code: requireJsonStringArg(json, 'code'),
      severity: StemMasteringFindingSeverity.fromId(
        requireJsonStringArg(json, 'severity'),
      ),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StemMasteringFinding &&
        other.code == code &&
        other.severity == severity &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, severity, messageZh, messageEn);
}

/// One active stem's contribution to the headroom estimate.
final class StemPeakContribution {
  StemPeakContribution({
    required this.trackId,
    required this.role,
    required double effectiveGainDb,
    required double effectivePan,
    required double nominalPeakDb,
    required double estimatedPeakDb,
    required double nominalRmsDb,
    required double estimatedRmsDb,
    required this.assumedNominalPeak,
  }) : effectiveGainDb = canonicalizeStemDouble(effectiveGainDb, 'effectiveGainDb'),
       effectivePan = canonicalizeStemDouble(effectivePan, 'effectivePan'),
       nominalPeakDb = canonicalizeStemDouble(nominalPeakDb, 'nominalPeakDb'),
       estimatedPeakDb = canonicalizeStemDouble(estimatedPeakDb, 'estimatedPeakDb'),
       nominalRmsDb = canonicalizeStemDouble(nominalRmsDb, 'nominalRmsDb'),
       estimatedRmsDb = canonicalizeStemDouble(estimatedRmsDb, 'estimatedRmsDb') {
    requireNonEmpty(trackId, 'trackId');
  }

  static const jsonKeys = <String>[
    'trackId',
    'role',
    'effectiveGainDb',
    'effectivePan',
    'nominalPeakDb',
    'estimatedPeakDb',
    'nominalRmsDb',
    'estimatedRmsDb',
    'assumedNominalPeak',
  ];

  final String trackId;
  final AudioStemRole role;
  final double effectiveGainDb;
  final double effectivePan;
  final double nominalPeakDb;
  final double estimatedPeakDb;
  final double nominalRmsDb;
  final double estimatedRmsDb;
  final bool assumedNominalPeak;

  Map<String, Object?> toJson() => {
    'trackId': trackId,
    'role': role.id,
    'effectiveGainDb': effectiveGainDb,
    'effectivePan': effectivePan,
    'nominalPeakDb': nominalPeakDb,
    'estimatedPeakDb': estimatedPeakDb,
    'nominalRmsDb': nominalRmsDb,
    'estimatedRmsDb': estimatedRmsDb,
    'assumedNominalPeak': assumedNominalPeak,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static StemPeakContribution fromJson(Map<String, Object?> json) {
    return StemPeakContribution(
      trackId: requireJsonStringArg(json, 'trackId'),
      role: AudioStemRole.fromId(requireJsonStringArg(json, 'role')),
      effectiveGainDb: requireJsonFiniteArg(json, 'effectiveGainDb'),
      effectivePan: requireJsonFiniteArg(json, 'effectivePan'),
      nominalPeakDb: requireJsonFiniteArg(json, 'nominalPeakDb'),
      estimatedPeakDb: requireJsonFiniteArg(json, 'estimatedPeakDb'),
      nominalRmsDb: requireJsonFiniteArg(json, 'nominalRmsDb'),
      estimatedRmsDb: requireJsonFiniteArg(json, 'estimatedRmsDb'),
      assumedNominalPeak: requireJsonBoolArg(json, 'assumedNominalPeak'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StemPeakContribution &&
        other.trackId == trackId &&
        other.role == role &&
        other.effectiveGainDb == effectiveGainDb &&
        other.effectivePan == effectivePan &&
        other.nominalPeakDb == nominalPeakDb &&
        other.estimatedPeakDb == estimatedPeakDb &&
        other.nominalRmsDb == nominalRmsDb &&
        other.estimatedRmsDb == estimatedRmsDb &&
        other.assumedNominalPeak == assumedNominalPeak;
  }

  @override
  int get hashCode => Object.hash(
    trackId,
    role,
    effectiveGainDb,
    effectivePan,
    nominalPeakDb,
    estimatedPeakDb,
    nominalRmsDb,
    estimatedRmsDb,
    assumedNominalPeak,
  );
}

/// Deterministic master-bus headroom / clipping-risk report.
final class StemMasteringAuditReport {
  StemMasteringAuditReport({
    required double estimatedMixPeakDb,
    required double estimatedMixRmsDb,
    required double masterTruePeakCeilingDbTp,
    required double masterGainDb,
    required double headroomDb,
    required double estimatedLimiterReductionDb,
    required this.clippingRisk,
    required double? dialogueClarityDb,
    required this.activeStemCount,
    required this.assumedNominalPeaks,
    required this.contributions,
    required this.status,
    required this.findings,
  }) : estimatedMixPeakDb = canonicalizeStemDouble(
         estimatedMixPeakDb,
         'estimatedMixPeakDb',
       ),
       estimatedMixRmsDb = canonicalizeStemDouble(
         estimatedMixRmsDb,
         'estimatedMixRmsDb',
       ),
       masterTruePeakCeilingDbTp = canonicalizeStemDouble(
         masterTruePeakCeilingDbTp,
         'masterTruePeakCeilingDbTp',
       ),
       masterGainDb = canonicalizeStemDouble(masterGainDb, 'masterGainDb'),
       headroomDb = canonicalizeStemDouble(headroomDb, 'headroomDb'),
       estimatedLimiterReductionDb = canonicalizeStemDouble(
         estimatedLimiterReductionDb,
         'estimatedLimiterReductionDb',
       ),
       dialogueClarityDb = dialogueClarityDb == null
           ? null
           : canonicalizeStemDouble(dialogueClarityDb, 'dialogueClarityDb') {
    if (activeStemCount < 0) {
      throw ArgumentError.value(
        activeStemCount,
        'activeStemCount',
        'must be >= 0',
      );
    }
  }

  static const schemaVersion = '1';
  static const kind = 'stem-mastering-audit';

  /// Reduction at or above this is graded [StemClippingRisk.high].
  static const highRiskReductionDb = 3.0;

  /// Headroom below this (with no limiter action) is [StemClippingRisk.moderate].
  static const comfortableHeadroomDb = 3.0;

  /// Dialogue-minus-music gain below this emits a warn finding.
  static const dialogueClarityWarnDb = 3.0;

  static const jsonKeys = <String>[
    'schemaVersion',
    'kind',
    'estimatedMixPeakDb',
    'estimatedMixRmsDb',
    'masterTruePeakCeilingDbTp',
    'masterGainDb',
    'headroomDb',
    'estimatedLimiterReductionDb',
    'clippingRisk',
    'dialogueClarityDb',
    'activeStemCount',
    'assumedNominalPeaks',
    'contributions',
    'status',
    'findings',
  ];

  /// Worst-case coherent (voltage) sum of active stems after gains + master.
  final double estimatedMixPeakDb;

  /// Incoherent (power) sum of active-stem RMS after gains + master.
  final double estimatedMixRmsDb;
  final double masterTruePeakCeilingDbTp;
  final double masterGainDb;

  /// [masterTruePeakCeilingDbTp] minus [estimatedMixPeakDb]. Negative
  /// means the limiter must reduce the mix to stay under the ceiling.
  final double headroomDb;

  /// `max(0, estimatedMixPeakDb - masterTruePeakCeilingDbTp)`.
  final double estimatedLimiterReductionDb;
  final StemClippingRisk clippingRisk;

  /// Loudest active dialogue estimated peak minus loudest active music
  /// estimated peak, in dB. `null` when either role is missing.
  final double? dialogueClarityDb;
  final int activeStemCount;
  final bool assumedNominalPeaks;
  final List<StemPeakContribution> contributions;
  final StemMasteringStatus status;
  final List<StemMasteringFinding> findings;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'kind': kind,
    'estimatedMixPeakDb': estimatedMixPeakDb,
    'estimatedMixRmsDb': estimatedMixRmsDb,
    'masterTruePeakCeilingDbTp': masterTruePeakCeilingDbTp,
    'masterGainDb': masterGainDb,
    'headroomDb': headroomDb,
    'estimatedLimiterReductionDb': estimatedLimiterReductionDb,
    'clippingRisk': clippingRisk.id,
    'dialogueClarityDb': dialogueClarityDb,
    'activeStemCount': activeStemCount,
    'assumedNominalPeaks': assumedNominalPeaks,
    'contributions': [
      for (final contribution in contributions) contribution.toJson(),
    ],
    'status': status.id,
    'findings': [for (final finding in findings) finding.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static StemMasteringAuditReport fromJson(Map<String, Object?> json) {
    final schema = requireJsonStringArg(json, 'schemaVersion');
    if (schema != schemaVersion) {
      throw ArgumentError.value(schema, 'schemaVersion', 'unsupported schema');
    }
    final kindValue = requireJsonStringArg(json, 'kind');
    if (kindValue != kind) {
      throw ArgumentError.value(kindValue, 'kind', 'unsupported report kind');
    }
    return StemMasteringAuditReport(
      estimatedMixPeakDb: requireJsonFiniteArg(json, 'estimatedMixPeakDb'),
      estimatedMixRmsDb: requireJsonFiniteArg(json, 'estimatedMixRmsDb'),
      masterTruePeakCeilingDbTp: requireJsonFiniteArg(
        json,
        'masterTruePeakCeilingDbTp',
      ),
      masterGainDb: requireJsonFiniteArg(json, 'masterGainDb'),
      headroomDb: requireJsonFiniteArg(json, 'headroomDb'),
      estimatedLimiterReductionDb: requireJsonFiniteArg(
        json,
        'estimatedLimiterReductionDb',
      ),
      clippingRisk: StemClippingRisk.fromId(
        requireJsonStringArg(json, 'clippingRisk'),
      ),
      dialogueClarityDb: optionalJsonFiniteArg(json, 'dialogueClarityDb'),
      activeStemCount: requireJsonIntArg(json, 'activeStemCount'),
      assumedNominalPeaks: requireJsonBoolArg(json, 'assumedNominalPeaks'),
      contributions: [
        for (final item in requireJsonListArg(json, 'contributions'))
          StemPeakContribution.fromJson(asObjectMap(item, 'contributions[]')),
      ],
      status: StemMasteringStatus.fromId(requireJsonStringArg(json, 'status')),
      findings: [
        for (final item in requireJsonListArg(json, 'findings'))
          StemMasteringFinding.fromJson(asObjectMap(item, 'findings[]')),
      ],
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StemMasteringAuditReport &&
        other.estimatedMixPeakDb == estimatedMixPeakDb &&
        other.estimatedMixRmsDb == estimatedMixRmsDb &&
        other.masterTruePeakCeilingDbTp == masterTruePeakCeilingDbTp &&
        other.masterGainDb == masterGainDb &&
        other.headroomDb == headroomDb &&
        other.estimatedLimiterReductionDb == estimatedLimiterReductionDb &&
        other.clippingRisk == clippingRisk &&
        other.dialogueClarityDb == dialogueClarityDb &&
        other.activeStemCount == activeStemCount &&
        other.assumedNominalPeaks == assumedNominalPeaks &&
        other.status == status &&
        listEquals(other.contributions, contributions) &&
        listEquals(other.findings, findings);
  }

  @override
  int get hashCode => Object.hash(
    estimatedMixPeakDb,
    estimatedMixRmsDb,
    masterTruePeakCeilingDbTp,
    masterGainDb,
    headroomDb,
    estimatedLimiterReductionDb,
    clippingRisk,
    dialogueClarityDb,
    activeStemCount,
    assumedNominalPeaks,
    status,
    Object.hashAll(contributions),
    Object.hashAll(findings),
  );
}
