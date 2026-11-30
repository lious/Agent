import 'package:studio_contracts/studio_contracts.dart';

const auditEventSeparationKinds = {'auditEventSeparation'};

final class AuditEventSeparationRequest {
  const AuditEventSeparationRequest({
    required this.kind,
    this.collapsesAuditEventKinds = false,
  });

  /// `auditEventSeparation`.
  final String kind;

  /// True when fact assessment, policy version,
  /// execution decision, warnings, non-license
  /// gates, and job/plan/revision events are
  /// collapsed into one event.
  final bool collapsesAuditEventKinds;
}

final class AuditEventSeparationReceipt {
  const AuditEventSeparationReceipt({
    required this.admitted,
    required this.auditEventsCollapsed,
  });

  final bool admitted;

  /// Fact assessment, policy version, execution
  /// decision, warnings, non-license gates, and
  /// job/plan/revision stay separate events.
  final bool auditEventsCollapsed;
}

/// DEV-PURE s1c admission: fact assessment,
/// policy version, execution decision, warnings,
/// non-license gates, and job/plan/revision must
/// be recorded as separate events.
///
/// This does not officialize “第三方转换包另验”
/// (already complete under Increment 4.17
/// itemized rights verification, Increment 4.23
/// PRIOR_VERSION_EVIDENCE_NOT_INHERITED, and
/// Increment 3.35 UPSTREAM_CONDITIONS_WASHED).
/// It does not officialize “下载/submit/发行/归档/输出均记录事实+执行决定”
/// or invent I-013 job archival. Increment 3.22
/// officializes only that an audit journal is
/// metadata-only, must not be replayed on import,
/// and a new undo stack starts empty. Increment
/// 4.39 officializes only consent-revocation
/// immediacy. Those bounds are not re-qualified.
/// Increment 4.38, Increment 4.37, Increment
/// 4.36, Increment 4.35, Increment 4.34,
/// Increment 4.33, Increment 4.32, Increment
/// 4.31, Increment 4.30, and C.5 typography are
/// not re-qualified. A typography runtime,
/// packing runtime, secret-store, billing
/// runtime, paid API, and CommercialUseContext
/// evaluator are not invented. I-013 stays
/// partial. I-010 stays partial. Complete
/// OpenType shaping is not claimed. I-033
/// “真实资金对账仍未打开” is not cleared.
final class AuditEventSeparationAdmission {
  bool consentRevocationRequalified = false;
  bool personalOutputRightRequalified = false;
  bool lamaTemporalRequalified = false;
  bool weightLicenseScopeRequalified = false;
  bool variantCapabilityRequalified = false;
  bool leaderboardLicenseRequalified = false;
  bool unknownFailureRequalified = false;
  bool licenseFactsEpochRequalified = false;
  bool licenseExecutionRequalified = false;
  bool sharedObligationRequalified = false;
  bool evidenceInheritanceRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool auditJournalRequalified = false;
  bool unknownExtensionRequalified = false;
  bool i033GrantRequalified = false;
  bool workbenchChromeRequalified = false;
  bool typographyC5Requalified = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;
  bool secretStoreInvented = false;
  bool packingRuntimeInvented = false;
  bool billingRuntimeInvented = false;
  bool commercialUseContextInvented = false;
  bool storeTermsRuntimeInvented = false;
  bool storeReleaseClaimed = false;
  bool affiliateRevenueAggregated = false;
  bool trainingRuntimeInvented = false;
  bool typographyRuntimeInvented = false;
  bool capabilityCatalogInvented = false;
  bool realDeviceClaimed = false;
  bool realDeviceQualificationInvented = false;
  bool fundReconciliationOpened = false;
  bool schemaV10Merged = false;
  bool editProposalsInvented = false;
  bool foundationAppRewritten = false;
  bool i010Requalified = false;
  bool completeOpenTypeShapingClaimed = false;
  bool losslessAssRoundTripClaimed = false;
  bool bitIdenticalGpuClaimed = false;
  bool secondAccountRuntimeInvented = false;
  bool alternateEndpointInvented = false;
  bool authBypassRuntimeInvented = false;

  AuditEventSeparationReceipt admit(AuditEventSeparationRequest request) {
    if (!auditEventSeparationKinds.contains(request.kind)) {
      throw const StudioException(
        'AUDIT_EVENT_SEPARATION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.collapsesAuditEventKinds) {
      throw const StudioException(
        'AUDIT_EVENTS_MUST_REMAIN_SEPARATE',
        'publication',
      );
    }
    return const AuditEventSeparationReceipt(
      admitted: true,
      auditEventsCollapsed: false,
    );
  }
}
