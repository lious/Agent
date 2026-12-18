/// V-024 / I-060 Slice 5: Pure-Dart read-only V-024 qualification evidence
/// bundle aggregator and pre-gate blocker evaluator.
///
/// Aggregates deterministic Linux CPU evidence from Slices 1–4:
/// - Slice 1 ([V024QualificationReport])
/// - Slice 2 ([V024BusMixParityReport])
/// - Slice 3 ([V024AutomationManualGainParityReport])
/// - Slice 4 ([V024DuckingLoudnessParityReport])
///
/// Pure Dart, Web-safe: zero platform I/O, FFI, or UI framework imports.
///
/// Honesty contract:
/// - Read-only aggregation ONLY. Never modifies [LimiterExportAdmission].
/// - `canFlipOfficialExportGate` is ALWAYS `false`.
/// - `defaultExportUsesLimiter` is ALWAYS `false`.
/// - `v024OfficialGateFlipped` is ALWAYS `false`.
/// - `verifiedOnLinuxCpuOnly` is ALWAYS `true`.
/// - `platformReviewAccepted` is ALWAYS `false`.
/// - Any slice record claiming `defaultExportUsesLimiter == true` or
///   `v024OfficialGateFlipped == true` fails closed with [ArgumentError].
library;

import 'dart:convert';

import '../sha256.dart';
import 'v024_automation_manual_gain_parity.dart';
import 'v024_bus_mix_preview_export_parity.dart';
import 'v024_ducking_loudness_parity.dart';
import 'v024_limiter_qualification.dart';

/// Read-only evidence summary for one V-024 Linux CPU qualification slice.
final class V024SliceEvidenceRecord {
  const V024SliceEvidenceRecord({
    required this.sliceId,
    required this.schema,
    required this.passed,
    required this.verifiedOnLinuxCpuOnly,
    required this.defaultExportUsesLimiter,
    required this.v024OfficialGateFlipped,
    required this.evidenceSha256,
  });

  final String sliceId;
  final String schema;
  final bool passed;
  final bool verifiedOnLinuxCpuOnly;
  final bool defaultExportUsesLimiter;
  final bool v024OfficialGateFlipped;
  final String evidenceSha256;

  factory V024SliceEvidenceRecord.fromSlice1Report(
    V024QualificationReport report,
  ) {
    return V024SliceEvidenceRecord(
      sliceId: 'slice1',
      schema: 'studio.audio.v024Slice1.v1',
      passed: report.allFixturesPassed,
      verifiedOnLinuxCpuOnly: report.verifiedOnLinuxCpuOnly,
      defaultExportUsesLimiter: report.defaultExportUsesLimiter,
      v024OfficialGateFlipped: false,
      evidenceSha256: Sha256.hashUtf8(jsonEncode(report.toJson())),
    );
  }

  factory V024SliceEvidenceRecord.fromSlice2Report(
    V024BusMixParityReport report,
  ) {
    return V024SliceEvidenceRecord(
      sliceId: 'slice2',
      schema: 'studio.audio.v024Slice2.v1',
      passed: report.allScenariosPassed,
      verifiedOnLinuxCpuOnly: report.verifiedOnLinuxCpuOnly,
      defaultExportUsesLimiter: report.defaultExportUsesLimiter,
      v024OfficialGateFlipped: report.officialGateFlipped,
      evidenceSha256: Sha256.hashUtf8(jsonEncode(report.toJson())),
    );
  }

  factory V024SliceEvidenceRecord.fromSlice3Report(
    V024AutomationManualGainParityReport report,
  ) {
    return V024SliceEvidenceRecord(
      sliceId: 'slice3',
      schema: 'studio.audio.v024Slice3.v1',
      passed: report.allPassed,
      verifiedOnLinuxCpuOnly: report.verifiedOnLinuxCpuOnly,
      defaultExportUsesLimiter: report.defaultExportUsesLimiter,
      v024OfficialGateFlipped: report.v024OfficialGateFlipped,
      evidenceSha256: Sha256.hashUtf8(jsonEncode(report.toJson())),
    );
  }

  factory V024SliceEvidenceRecord.fromSlice4Report(
    V024DuckingLoudnessParityReport report,
  ) {
    return V024SliceEvidenceRecord(
      sliceId: 'slice4',
      schema: 'studio.audio.v024Slice4.v1',
      passed: report.allPassed,
      verifiedOnLinuxCpuOnly: report.verifiedOnLinuxCpuOnly,
      defaultExportUsesLimiter: report.defaultExportUsesLimiter,
      v024OfficialGateFlipped: report.v024OfficialGateFlipped,
      evidenceSha256: Sha256.hashUtf8(jsonEncode(report.toJson())),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'sliceId': sliceId,
        'schema': schema,
        'passed': passed,
        'verifiedOnLinuxCpuOnly': verifiedOnLinuxCpuOnly,
        'defaultExportUsesLimiter': defaultExportUsesLimiter,
        'v024OfficialGateFlipped': v024OfficialGateFlipped,
        'evidenceSha256': evidenceSha256,
      };
}

/// Deterministic, honesty-bounded V-024 qualification evidence bundle.
final class V024QualificationEvidenceBundle {
  const V024QualificationEvidenceBundle({
    required this.slices,
    required this.allFourLinuxCpuSlicesPassed,
    required this.remainingBlockingGates,
    required this.bundleSha256,
  });

  static const String schemaVersion =
      'studio.audio.v024QualificationBundle.v1';

  static const List<String> requiredSliceIds = <String>[
    'slice1',
    'slice2',
    'slice3',
    'slice4',
  ];

  /// External non-CPU gates that remain open even when all 4 Linux CPU slices pass.
  static const List<String> externalBlockingGates = <String>[
    'OFFICIAL_GATE_FLIP_UNAUTHORIZED',
    'PHYSICAL_DEVICE_LISTENING_PENDING',
    'PLATFORM_REVIEW_PENDING',
    'SIX_PLATFORM_PARITY_PENDING',
  ];

  final List<V024SliceEvidenceRecord> slices;
  final bool allFourLinuxCpuSlicesPassed;
  final List<String> remainingBlockingGates;
  final String bundleSha256;

  String get schema => schemaVersion;

  /// Hard honesty invariants: this read-only bundle never authorizes flipping
  /// the official V-024 / I-060 export gate or enabling the default limiter.
  bool get canFlipOfficialExportGate => false;
  bool get defaultExportUsesLimiter => false;
  bool get v024OfficialGateFlipped => false;
  bool get verifiedOnLinuxCpuOnly => true;
  bool get platformReviewAccepted => false;

  Map<String, Object?> toJson() => <String, Object?>{
        'schema': schema,
        'allFourLinuxCpuSlicesPassed': allFourLinuxCpuSlicesPassed,
        'canFlipOfficialExportGate': canFlipOfficialExportGate,
        'defaultExportUsesLimiter': defaultExportUsesLimiter,
        'v024OfficialGateFlipped': v024OfficialGateFlipped,
        'verifiedOnLinuxCpuOnly': verifiedOnLinuxCpuOnly,
        'platformReviewAccepted': platformReviewAccepted,
        'remainingBlockingGates': remainingBlockingGates,
        'bundleSha256': bundleSha256,
        'slices': <Map<String, Object?>>[
          for (final slice in slices) slice.toJson(),
        ],
      };
}

/// Fail-closed evaluator aggregating Slices 1–4 evidence records into a
/// [V024QualificationEvidenceBundle].
final class V024QualificationEvidenceBundleEvaluator {
  V024QualificationEvidenceBundleEvaluator._();

  static const Set<String> _knownSliceIds = <String>{
    'slice1',
    'slice2',
    'slice3',
    'slice4',
  };

  static V024QualificationEvidenceBundle evaluate(
    List<V024SliceEvidenceRecord> records,
  ) {
    final byId = <String, V024SliceEvidenceRecord>{};
    for (final record in records) {
      if (!_knownSliceIds.contains(record.sliceId)) {
        throw ArgumentError.value(
          record.sliceId,
          'sliceId',
          'unknown V-024 sliceId (expected slice1..slice4)',
        );
      }
      if (byId.containsKey(record.sliceId)) {
        throw ArgumentError.value(
          record.sliceId,
          'sliceId',
          'duplicate V-024 sliceId',
        );
      }
      if (record.evidenceSha256.trim().isEmpty) {
        throw ArgumentError.value(
          record.evidenceSha256,
          'evidenceSha256',
          'evidenceSha256 must not be empty',
        );
      }
      if (record.defaultExportUsesLimiter) {
        throw ArgumentError.value(
          record.defaultExportUsesLimiter,
          'defaultExportUsesLimiter',
          'forged defaultExportUsesLimiter=true rejected fail-closed',
        );
      }
      if (record.v024OfficialGateFlipped) {
        throw ArgumentError.value(
          record.v024OfficialGateFlipped,
          'v024OfficialGateFlipped',
          'forged v024OfficialGateFlipped=true rejected fail-closed',
        );
      }
      byId[record.sliceId] = record;
    }

    final sortedSlices = <V024SliceEvidenceRecord>[
      for (final id in V024QualificationEvidenceBundle.requiredSliceIds)
        if (byId.containsKey(id)) byId[id]!,
    ];

    final blockers = <String>[
      ...V024QualificationEvidenceBundle.externalBlockingGates,
    ];
    var allFourPassed = true;

    for (final id in V024QualificationEvidenceBundle.requiredSliceIds) {
      final rec = byId[id];
      if (rec == null) {
        allFourPassed = false;
        blockers.add('SLICE_MISSING:$id');
      } else if (!rec.passed) {
        allFourPassed = false;
        blockers.add('SLICE_FAILED:$id');
      }
    }
    blockers.sort();

    final canonicalDigestInput = jsonEncode(<String, Object?>{
      'schema': V024QualificationEvidenceBundle.schemaVersion,
      'allFourLinuxCpuSlicesPassed': allFourPassed,
      'canFlipOfficialExportGate': false,
      'remainingBlockingGates': blockers,
      'slices': <Map<String, Object?>>[
        for (final slice in sortedSlices) slice.toJson(),
      ],
    });
    final bundleSha256 = Sha256.hashUtf8(canonicalDigestInput);

    return V024QualificationEvidenceBundle(
      slices: List<V024SliceEvidenceRecord>.unmodifiable(sortedSlices),
      allFourLinuxCpuSlicesPassed: allFourPassed,
      remainingBlockingGates: List<String>.unmodifiable(blockers),
      bundleSha256: bundleSha256,
    );
  }
}
