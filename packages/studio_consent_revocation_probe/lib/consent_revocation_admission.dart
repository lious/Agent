import 'package:studio_contracts/studio_contracts.dart';

const consentRevocationKinds = {'consentRevocationImmediacy'};

final class ConsentRevocationRequest {
  const ConsentRevocationRequest({
    required this.kind,
    this.defersPortraitVoiceOrPrivacyRevocation = false,
  });

  /// `consentRevocationImmediacy`.
  final String kind;

  /// True when a portrait, voice, or privacy revocation
  /// is deferred because a license-fact-only change
  /// would not cancel a running job.
  final bool defersPortraitVoiceOrPrivacyRevocation;
}

final class ConsentRevocationReceipt {
  const ConsentRevocationReceipt({
    required this.admitted,
    required this.consentRevocationDeferred,
  });

  final bool admitted;

  /// Portrait, voice, or privacy revocation is
  /// not deferred; it still takes effect
  /// immediately and may block.
  final bool consentRevocationDeferred;
}

/// DEV-PURE s1c admission: portrait, voice, or
/// privacy revocation still takes effect
/// immediately and may block.
///
/// This does not officialize “不继承工具仓许可”
/// (already complete under Increment 4.17
/// itemized code-versus-weights rights
/// verification and Increment 4.23
/// PRIOR_VERSION_EVIDENCE_NOT_INHERITED). It
/// does not officialize “晚到/账单继续原流程”
/// or re-qualify Increment 3.32
/// LICENSE_FACT_NO_JOB_CANCEL /
/// LICENSE_FACT_NO_DROP_CANDIDATE /
/// LICENSE_FACT_NO_PAID_RETRY. Increment 4.32
/// officializes only that license-fact changes
/// must not bump independent consent epochs
/// and must not re-block via a legacy
/// rightsEpoch. I-033 officializes only that a
/// license warning does not exempt fees,
/// upload, or portrait consent. Those bounds
/// are not re-qualified. Increment 4.38,
/// Increment 4.37, Increment 4.36, Increment
/// 4.35, Increment 4.34, Increment 4.33,
/// Increment 4.32, Increment 4.31, Increment
/// 4.30, and C.5 typography are not
/// re-qualified. A typography runtime, packing
/// runtime, secret-store, billing runtime,
/// paid API, and CommercialUseContext
/// evaluator are not invented. I-013 stays
/// partial. I-010 stays partial. Complete
/// OpenType shaping is not claimed. I-033
/// “真实资金对账仍未打开” is not cleared.
final class ConsentRevocationAdmission {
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

  ConsentRevocationReceipt admit(ConsentRevocationRequest request) {
    if (!consentRevocationKinds.contains(request.kind)) {
      throw const StudioException(
        'CONSENT_REVOCATION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.defersPortraitVoiceOrPrivacyRevocation) {
      throw const StudioException(
        'CONSENT_REVOCATION_STILL_IMMEDIATE',
        'publication',
      );
    }
    return const ConsentRevocationReceipt(
      admitted: true,
      consentRevocationDeferred: false,
    );
  }
}
