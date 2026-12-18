import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';

import 'caption.dart';
import 'caption_sidecar_delivery_diff.dart';
import 'caption_sidecar_delivery_envelope.dart';
import 'caption_sidecar_delivery_package.dart';

const List<CaptionFormat> _canonicalGateFormatOrder = <CaptionFormat>[
  CaptionFormat.srt,
  CaptionFormat.vtt,
  CaptionFormat.ass,
];

int _gateFormatOrderIndex(CaptionFormat? format) {
  if (format == null) {
    return _canonicalGateFormatOrder.length;
  }
  return _canonicalGateFormatOrder.indexOf(format);
}

/// Overall release gate verdict for a verified sidecar delivery package.
enum CaptionSidecarDeliveryGateDecision {
  approved,
  approvedWithWarnings,
  blocked,
}

/// Severity of an individual release gate violation.
enum CaptionSidecarDeliveryGateViolationSeverity { warning, blocking }

/// Explicit, immutable release gate policy for sidecar caption deliveries.
class CaptionSidecarDeliveryGatePolicy {
  const CaptionSidecarDeliveryGatePolicy({
    this.requiredFormats = const <CaptionFormat>[],
    this.requireAtLeastOneDeliverableFile = true,
    this.disallowBlockedRequiredFormats = true,
    this.requireBaselineRegressionFree = true,
    this.failOnNewlyBlockedFormats = true,
    this.disallowedWarningCodes = const <String>[],
    this.maxTotalWarnings,
  });

  final List<CaptionFormat> requiredFormats;
  final bool requireAtLeastOneDeliverableFile;
  final bool disallowBlockedRequiredFormats;
  final bool requireBaselineRegressionFree;
  final bool failOnNewlyBlockedFormats;
  final List<String> disallowedWarningCodes;
  final int? maxTotalWarnings;

  Map<String, Object?> toJson() => <String, Object?>{
    'requiredFormats': [for (final f in requiredFormats) f.name],
    'requireAtLeastOneDeliverableFile': requireAtLeastOneDeliverableFile,
    'disallowBlockedRequiredFormats': disallowBlockedRequiredFormats,
    'requireBaselineRegressionFree': requireBaselineRegressionFree,
    'failOnNewlyBlockedFormats': failOnNewlyBlockedFormats,
    'disallowedWarningCodes': disallowedWarningCodes,
    'maxTotalWarnings': maxTotalWarnings,
  };
}

/// Structured, deterministic violation entry in [CaptionSidecarDeliveryGateReport].
class CaptionSidecarDeliveryGateViolation {
  const CaptionSidecarDeliveryGateViolation({
    required this.code,
    required this.severity,
    required this.detail,
    this.format,
  });

  final String code;
  final CaptionSidecarDeliveryGateViolationSeverity severity;
  final CaptionFormat? format;
  final String detail;

  Map<String, Object?> toJson() => <String, Object?>{
    'code': code,
    'severity': severity.name,
    'format': format?.name,
    'detail': detail,
  };
}

/// Deterministic, canonicalized read-only release gate sign-off report for a
/// verified [CaptionSidecarDeliveryPackage] (or [CaptionSidecarDeliveryEnvelope]).
class CaptionSidecarDeliveryGateReport {
  CaptionSidecarDeliveryGateReport({
    required this.candidatePackageSha256,
    required this.candidateManifestSha256,
    required this.baselinePackageSha256,
    required this.diffSha256,
    required this.decision,
    required this.canRelease,
    required List<CaptionFormat> deliverableFormats,
    required List<CaptionFormat> excludedFormats,
    required this.totalWarningCount,
    required List<CaptionSidecarDeliveryGateViolation> violations,
    required this.gateJson,
    required this.gateSha256,
  }) : deliverableFormats = List<CaptionFormat>.unmodifiable(
         deliverableFormats,
       ),
       excludedFormats = List<CaptionFormat>.unmodifiable(excludedFormats),
       violations = List<CaptionSidecarDeliveryGateViolation>.unmodifiable(
         violations,
       );

  static const String schemaId = 'studio.captionSidecarDeliveryGate.v1';

  final String candidatePackageSha256;
  final String candidateManifestSha256;
  final String? baselinePackageSha256;
  final String? diffSha256;
  final CaptionSidecarDeliveryGateDecision decision;
  final bool canRelease;
  final List<CaptionFormat> deliverableFormats;
  final List<CaptionFormat> excludedFormats;
  final int totalWarningCount;
  final List<CaptionSidecarDeliveryGateViolation> violations;
  final String gateJson;
  final String gateSha256;

  bool get burnedIntoMp4 => false;
  bool get burnedIntoPreview => false;
  bool get arbitraryAssLosslessRoundtripClaimed => false;
  bool get verifiedOnLinuxOnly => true;
}

void _validatePolicy(CaptionSidecarDeliveryGatePolicy policy) {
  final maxWarnings = policy.maxTotalWarnings;
  if (maxWarnings != null && maxWarnings < 0) {
    throw ArgumentError.value(
      maxWarnings,
      'policy.maxTotalWarnings',
      'maxTotalWarnings must be non-negative.',
    );
  }

  final seenFormats = <CaptionFormat>{};
  for (final format in policy.requiredFormats) {
    if (!seenFormats.add(format)) {
      throw ArgumentError.value(
        format.name,
        'policy.requiredFormats',
        'Duplicate required format: ${format.name}',
      );
    }
  }

  final seenWarnings = <String>{};
  for (final code in policy.disallowedWarningCodes) {
    if (code.trim().isEmpty || code != code.trim()) {
      throw ArgumentError.value(
        code,
        'policy.disallowedWarningCodes',
        'Disallowed warning code must be non-empty and trimmed.',
      );
    }
    if (!seenWarnings.add(code)) {
      throw ArgumentError.value(
        code,
        'policy.disallowedWarningCodes',
        'Duplicate disallowed warning code: $code',
      );
    }
  }
}

int _compareViolations(
  CaptionSidecarDeliveryGateViolation a,
  CaptionSidecarDeliveryGateViolation b,
) {
  final sevA =
      a.severity == CaptionSidecarDeliveryGateViolationSeverity.blocking ? 0 : 1;
  final sevB =
      b.severity == CaptionSidecarDeliveryGateViolationSeverity.blocking ? 0 : 1;
  if (sevA != sevB) {
    return sevA.compareTo(sevB);
  }
  final codeCmp = a.code.compareTo(b.code);
  if (codeCmp != 0) {
    return codeCmp;
  }
  final fmtCmp = _gateFormatOrderIndex(
    a.format,
  ).compareTo(_gateFormatOrderIndex(b.format));
  if (fmtCmp != 0) {
    return fmtCmp;
  }
  return a.detail.compareTo(b.detail);
}

/// Evaluates a verified [CaptionSidecarDeliveryPackage] against [policy] (and
/// optionally against a verified [baseline] via Batch 18 diff comparator).
///
/// Fails closed with [ArgumentError] on tampered packages or invalid [policy].
CaptionSidecarDeliveryGateReport evaluateCaptionSidecarDeliveryReleaseGate({
  required CaptionSidecarDeliveryPackage candidate,
  CaptionSidecarDeliveryPackage? baseline,
  CaptionSidecarDeliveryGatePolicy policy =
      const CaptionSidecarDeliveryGatePolicy(),
}) {
  _validatePolicy(policy);

  final candidateCheck = verifyCaptionSidecarDeliveryPackage(candidate);
  if (!candidateCheck.valid) {
    throw ArgumentError.value(
      candidateCheck.mismatchReasons,
      'candidate',
      'Invalid or tampered candidate delivery package: ${candidateCheck.mismatchReasons.join(", ")}',
    );
  }

  CaptionSidecarDeliveryDiffReport? diff;
  if (baseline != null) {
    diff = compareCaptionSidecarDeliveryPackages(
      baseline: baseline,
      candidate: candidate,
    );
  }

  final deliverableByFormat = <CaptionFormat, CaptionSidecarPackagedFile>{
    for (final file in candidate.includedFiles) file.format: file,
  };
  final excludedByFormat = <CaptionFormat, CaptionSidecarExcludedFormat>{
    for (final excluded in candidate.excludedFormats) excluded.format: excluded,
  };

  final deliverableFormats = <CaptionFormat>[
    for (final format in _canonicalGateFormatOrder)
      if (deliverableByFormat.containsKey(format)) format,
  ];
  final excludedFormats = <CaptionFormat>[
    for (final format in _canonicalGateFormatOrder)
      if (excludedByFormat.containsKey(format)) format,
  ];

  final violations = <CaptionSidecarDeliveryGateViolation>[];

  if (policy.requireAtLeastOneDeliverableFile && deliverableFormats.isEmpty) {
    violations.add(
      const CaptionSidecarDeliveryGateViolation(
        code: 'EMPTY_DELIVERY_PACKAGE',
        severity: CaptionSidecarDeliveryGateViolationSeverity.blocking,
        detail: 'Delivery package contains zero deliverable sidecar files.',
      ),
    );
  }

  final orderedRequired = <CaptionFormat>[
    for (final format in _canonicalGateFormatOrder)
      if (policy.requiredFormats.contains(format)) format,
  ];
  for (final format in orderedRequired) {
    if (deliverableByFormat.containsKey(format)) {
      continue;
    }
    if (excludedByFormat.containsKey(format) &&
        policy.disallowBlockedRequiredFormats) {
      final reasons = excludedByFormat[format]!.blockingIssues.join('; ');
      violations.add(
        CaptionSidecarDeliveryGateViolation(
          code: 'REQUIRED_FORMAT_BLOCKED',
          severity: CaptionSidecarDeliveryGateViolationSeverity.blocking,
          format: format,
          detail:
              'Required format ${format.name} was excluded due to blocking issues: $reasons',
        ),
      );
    } else {
      violations.add(
        CaptionSidecarDeliveryGateViolation(
          code: 'MISSING_REQUIRED_FORMAT',
          severity: CaptionSidecarDeliveryGateViolationSeverity.blocking,
          format: format,
          detail:
              'Required format ${format.name} is missing from deliverable files.',
        ),
      );
    }
  }

  var totalWarningCount = 0;
  final disallowedSet = policy.disallowedWarningCodes.toSet();
  for (final format in deliverableFormats) {
    final file = deliverableByFormat[format]!;
    final sortedWarnings = List<String>.from(file.warningCodes)..sort();
    totalWarningCount += sortedWarnings.length;
    for (final code in sortedWarnings) {
      if (disallowedSet.contains(code)) {
        violations.add(
          CaptionSidecarDeliveryGateViolation(
            code: 'DISALLOWED_WARNING_CODE',
            severity: CaptionSidecarDeliveryGateViolationSeverity.blocking,
            format: format,
            detail:
                'Format ${format.name} emitted disallowed warning code $code.',
          ),
        );
      }
    }
  }

  final maxWarnings = policy.maxTotalWarnings;
  if (maxWarnings != null && totalWarningCount > maxWarnings) {
    violations.add(
      CaptionSidecarDeliveryGateViolation(
        code: 'TOTAL_WARNING_LIMIT_EXCEEDED',
        severity: CaptionSidecarDeliveryGateViolationSeverity.blocking,
        detail:
            'Total warning count $totalWarningCount exceeds maxTotalWarnings $maxWarnings.',
      ),
    );
  }

  if (diff != null) {
    if (policy.failOnNewlyBlockedFormats) {
      for (final format in diff.newlyBlockedFormats) {
        violations.add(
          CaptionSidecarDeliveryGateViolation(
            code: 'NEWLY_BLOCKED_FORMAT',
            severity: CaptionSidecarDeliveryGateViolationSeverity.blocking,
            format: format,
            detail:
                'Format ${format.name} became blocked compared to baseline.',
          ),
        );
      }
    }
    if (policy.requireBaselineRegressionFree && !diff.isRegressionFree) {
      violations.add(
        CaptionSidecarDeliveryGateViolation(
          code: 'BASELINE_REGRESSION_DETECTED',
          severity: CaptionSidecarDeliveryGateViolationSeverity.blocking,
          detail:
              'Candidate regressed relative to baseline (diffSha256=${diff.diffSha256}).',
        ),
      );
    }
  }

  violations.sort(_compareViolations);

  final hasBlocking = violations.any(
    (v) => v.severity == CaptionSidecarDeliveryGateViolationSeverity.blocking,
  );
  final CaptionSidecarDeliveryGateDecision decision;
  if (hasBlocking) {
    decision = CaptionSidecarDeliveryGateDecision.blocked;
  } else if (totalWarningCount > 0) {
    decision = CaptionSidecarDeliveryGateDecision.approvedWithWarnings;
  } else {
    decision = CaptionSidecarDeliveryGateDecision.approved;
  }
  final canRelease = decision != CaptionSidecarDeliveryGateDecision.blocked;

  final canonicalPolicy = <String, Object?>{
    'requiredFormats': [for (final f in orderedRequired) f.name],
    'requireAtLeastOneDeliverableFile': policy.requireAtLeastOneDeliverableFile,
    'disallowBlockedRequiredFormats': policy.disallowBlockedRequiredFormats,
    'requireBaselineRegressionFree': policy.requireBaselineRegressionFree,
    'failOnNewlyBlockedFormats': policy.failOnNewlyBlockedFormats,
    'disallowedWarningCodes': List<String>.from(policy.disallowedWarningCodes)
      ..sort(),
    'maxTotalWarnings': policy.maxTotalWarnings,
  };

  final payload = <String, Object?>{
    'schema': CaptionSidecarDeliveryGateReport.schemaId,
    'candidatePackageSha256': candidate.packageSha256,
    'candidateManifestSha256': candidate.manifestSha256,
    'baselinePackageSha256': baseline?.packageSha256,
    'diffSha256': diff?.diffSha256,
    'policy': canonicalPolicy,
    'decision': decision.name,
    'canRelease': canRelease,
    'deliverableFormats': [for (final f in deliverableFormats) f.name],
    'excludedFormats': [for (final f in excludedFormats) f.name],
    'totalWarningCount': totalWarningCount,
    'violations': [for (final v in violations) v.toJson()],
    'honesty': const <String, Object?>{
      'burnedIntoMp4': false,
      'burnedIntoPreview': false,
      'arbitraryAssLosslessRoundtripClaimed': false,
      'verifiedOnLinuxOnly': true,
    },
  };

  final gateJson = canonicalize(payload);
  final gateSha256 = sha256.convert(utf8.encode(gateJson)).toString();

  return CaptionSidecarDeliveryGateReport(
    candidatePackageSha256: candidate.packageSha256,
    candidateManifestSha256: candidate.manifestSha256,
    baselinePackageSha256: baseline?.packageSha256,
    diffSha256: diff?.diffSha256,
    decision: decision,
    canRelease: canRelease,
    deliverableFormats: deliverableFormats,
    excludedFormats: excludedFormats,
    totalWarningCount: totalWarningCount,
    violations: violations,
    gateJson: gateJson,
    gateSha256: gateSha256,
  );
}

/// Decodes and verifies canonical JSON delivery envelope(s) via Batch 17 and
/// evaluates the candidate against [policy] (and optional [baselineEnvelopeJson]).
CaptionSidecarDeliveryGateReport
evaluateCaptionSidecarDeliveryEnvelopeReleaseGate({
  required String candidateEnvelopeJson,
  String? baselineEnvelopeJson,
  String? expectedCandidateEnvelopeSha256,
  String? expectedBaselineEnvelopeSha256,
  CaptionSidecarDeliveryGatePolicy policy =
      const CaptionSidecarDeliveryGatePolicy(),
}) {
  final candidateEnvelope = decodeAndVerifyCaptionSidecarDeliveryEnvelope(
    candidateEnvelopeJson,
    expectedEnvelopeSha256: expectedCandidateEnvelopeSha256,
  );
  final baselineEnvelope = baselineEnvelopeJson == null
      ? null
      : decodeAndVerifyCaptionSidecarDeliveryEnvelope(
          baselineEnvelopeJson,
          expectedEnvelopeSha256: expectedBaselineEnvelopeSha256,
        );
  return evaluateCaptionSidecarDeliveryReleaseGate(
    candidate: candidateEnvelope.package,
    baseline: baselineEnvelope?.package,
    policy: policy,
  );
}
