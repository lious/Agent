/// I-023 Slice 7: Pure-Dart PulseAudio closure-readiness evidence bundle and
/// external physical-hardware blocking gate evaluator.
///
/// Pure Dart, Web-safe: zero platform I/O, FFI, or UI framework imports.
/// Importable directly via
/// `package:studio_sdk/src/audio/i023_pulse_closure_evidence_gate.dart`
/// without modifying the `studio_sdk.dart` barrel.
///
/// Honesty & anti-greenwashing invariants:
/// - Even when `>= 5` Linux `module-null-sink` soak runs pass with an improved
///   or unchanged trend, closure remains hard-blocked by all 4 external
///   physical-hardware / six-platform / manual sign-off gates.
/// - `canCloseI023` is always `false`.
/// - `i023Closed` is always `false`.
/// - `physicalPresentationVerified` is always `false`.
/// - `verifiedOnLinuxNullSinkOnly` is always `true`.
/// - `singleRunPassIsSufficient` is always `false`.
/// - `provesPhysicalHardwareFix` is always `false`.
/// - `clockSource` is always `'pulse-service-noninterpolated'`.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'i023_pulse_multi_run_soak_evaluator.dart';
import 'i023_pulse_soak_trend_comparator.dart';
import 'i023_pulse_underrun_phase_classifier.dart';

/// External blocking gates that Linux `module-null-sink` tests can never clear.
const List<String> i023ExternalClosureBlockingGates = <String>[
  'MANUAL_CLOSURE_SIGNOFF_PENDING',
  'PHYSICAL_HARDWARE_PRESENTATION_PENDING',
  'REAL_SINK_SOAK_PENDING',
  'SIX_PLATFORM_AUDIO_PARITY_PENDING',
];

/// Deterministic, SHA-256-sealed closure evidence report for I-023 Slice 7.
final class I023PulseClosureEvidenceReport {
  static const String schemaId =
      'studio.audio.i023PulseClosureEvidenceGate.v1';

  const I023PulseClosureEvidenceReport({
    required this.releaseCandidateLabel,
    required this.linuxNullSinkSoakPassed,
    required this.soakTotalRuns,
    required this.soakPassedRuns,
    required this.soakFailedRuns,
    required this.soakIntermittencyRate,
    required this.trendVerdict,
    required this.remainingBlockingGates,
    required this.evidenceSha256,
  });

  final String releaseCandidateLabel;
  final bool linuxNullSinkSoakPassed;
  final int soakTotalRuns;
  final int soakPassedRuns;
  final int soakFailedRuns;
  final double soakIntermittencyRate;
  final I023SoakTrendVerdict? trendVerdict;
  final List<String> remainingBlockingGates;
  final String evidenceSha256;

  String get schema => schemaId;

  /// Hard-coded honesty invariants: Linux null-sink evidence never closes I-023
  /// or proves physical audio hardware presentation.
  bool get canCloseI023 => false;
  bool get i023Closed => false;
  bool get physicalPresentationVerified => false;
  bool get verifiedOnLinuxNullSinkOnly => true;
  bool get singleRunPassIsSufficient => false;
  bool get provesPhysicalHardwareFix => false;
  String get clockSource => i023ExpectedPulseClockSource;

  Map<String, Object?> toJson() => <String, Object?>{
        'schema': schema,
        'releaseCandidateLabel': releaseCandidateLabel,
        'linuxNullSinkSoakPassed': linuxNullSinkSoakPassed,
        'soakTotalRuns': soakTotalRuns,
        'soakPassedRuns': soakPassedRuns,
        'soakFailedRuns': soakFailedRuns,
        'soakIntermittencyRate': soakIntermittencyRate,
        'trendVerdict': trendVerdict?.name,
        'remainingBlockingGates': remainingBlockingGates,
        'canCloseI023': canCloseI023,
        'i023Closed': i023Closed,
        'physicalPresentationVerified': physicalPresentationVerified,
        'verifiedOnLinuxNullSinkOnly': verifiedOnLinuxNullSinkOnly,
        'singleRunPassIsSufficient': singleRunPassIsSufficient,
        'provesPhysicalHardwareFix': provesPhysicalHardwareFix,
        'clockSource': clockSource,
        'evidenceSha256': evidenceSha256,
      };
}

/// Fail-closed evaluator aggregating multi-run soak & optional trend evidence.
final class I023PulseClosureEvidenceGate {
  I023PulseClosureEvidenceGate._();

  static I023PulseClosureEvidenceReport evaluate({
    required I023PulseMultiRunSoakReport soakReport,
    I023PulseSoakTrendComparisonReport? trendReport,
    String releaseCandidateLabel = 'linux-null-sink-candidate',
  }) {
    final trimmedLabel = releaseCandidateLabel.trim();
    if (trimmedLabel.isEmpty) {
      throw ArgumentError.value(
        releaseCandidateLabel,
        'releaseCandidateLabel',
        'must not be blank',
      );
    }

    _validateSoakIntegrity(soakReport);
    if (trendReport != null) {
      _validateTrendIntegrity(trendReport);
    }

    final gates = <String>[...i023ExternalClosureBlockingGates];

    final sufficientRuns =
        soakReport.totalRuns >= i023MinimumSoakRunsFloor &&
        soakReport.minRequiredRuns >= i023MinimumSoakRunsFloor;
    if (!sufficientRuns) {
      gates.add('LINUX_NULL_SINK_SOAK_INSUFFICIENT_RUNS');
    }
    if (!soakReport.soakGatePassed) {
      gates.add('LINUX_NULL_SINK_SOAK_FAILED');
    }

    var trendOk = true;
    if (trendReport != null) {
      switch (trendReport.verdict) {
        case I023SoakTrendVerdict.improved:
        case I023SoakTrendVerdict.unchanged:
          trendOk = true;
        case I023SoakTrendVerdict.regressed:
          trendOk = false;
          gates.add('SOAK_TREND_REGRESSED');
        case I023SoakTrendVerdict.insufficientEvidence:
          trendOk = false;
          gates.add('SOAK_TREND_INSUFFICIENT_EVIDENCE');
      }
    }

    gates.sort();
    final linuxNullSinkSoakPassed =
        sufficientRuns && soakReport.soakGatePassed && trendOk;

    final canonicalPayload = <String, Object?>{
      'schema': I023PulseClosureEvidenceReport.schemaId,
      'releaseCandidateLabel': trimmedLabel,
      'linuxNullSinkSoakPassed': linuxNullSinkSoakPassed,
      'soakTotalRuns': soakReport.totalRuns,
      'soakPassedRuns': soakReport.passedRuns,
      'soakFailedRuns': soakReport.failedRuns,
      'soakIntermittencyRate': soakReport.intermittencyRate,
      'trendVerdict': trendReport?.verdict.name,
      'remainingBlockingGates': gates,
      'canCloseI023': false,
      'i023Closed': false,
      'physicalPresentationVerified': false,
      'verifiedOnLinuxNullSinkOnly': true,
      'singleRunPassIsSufficient': false,
      'provesPhysicalHardwareFix': false,
      'clockSource': i023ExpectedPulseClockSource,
      'soakReport': soakReport.toJson(),
      if (trendReport != null) 'trendReport': trendReport.toJson(),
    };
    final digest = sha256
        .convert(utf8.encode(jsonEncode(canonicalPayload)))
        .toString();

    return I023PulseClosureEvidenceReport(
      releaseCandidateLabel: trimmedLabel,
      linuxNullSinkSoakPassed: linuxNullSinkSoakPassed,
      soakTotalRuns: soakReport.totalRuns,
      soakPassedRuns: soakReport.passedRuns,
      soakFailedRuns: soakReport.failedRuns,
      soakIntermittencyRate: soakReport.intermittencyRate,
      trendVerdict: trendReport?.verdict,
      remainingBlockingGates: List<String>.unmodifiable(gates),
      evidenceSha256: digest,
    );
  }

  static void _validateSoakIntegrity(I023PulseMultiRunSoakReport report) {
    if (report.clockSource != i023ExpectedPulseClockSource) {
      throw ArgumentError.value(
        report.clockSource,
        'soakReport.clockSource',
        'must equal $i023ExpectedPulseClockSource',
      );
    }
    if (report.physicalPresentationVerified ||
        report.i023Closed ||
        report.singleRunPassIsSufficient ||
        !report.verifiedOnLinuxNullSinkOnly) {
      throw ArgumentError(
        'soakReport violated I-023 honesty invariants',
      );
    }
    for (final phase in I023PulseLifecyclePhase.values) {
      if (!report.phaseSummaries.containsKey(phase)) {
        throw ArgumentError.value(
          phase.name,
          'soakReport.phaseSummaries',
          'missing required lifecycle phase summary "${phase.name}"',
        );
      }
    }
  }

  static void _validateTrendIntegrity(
    I023PulseSoakTrendComparisonReport report,
  ) {
    if (report.clockSource != i023ExpectedPulseClockSource) {
      throw ArgumentError.value(
        report.clockSource,
        'trendReport.clockSource',
        'must equal $i023ExpectedPulseClockSource',
      );
    }
    if (report.physicalPresentationVerified ||
        report.i023Closed ||
        report.singleRunPassIsSufficient ||
        report.provesPhysicalHardwareFix ||
        !report.verifiedOnLinuxNullSinkOnly) {
      throw ArgumentError(
        'trendReport violated I-023 honesty invariants',
      );
    }
  }
}
