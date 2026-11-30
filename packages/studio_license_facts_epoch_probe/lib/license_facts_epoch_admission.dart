import 'package:studio_contracts/studio_contracts.dart';

const licenseFactsEpochKinds = {'licenseFactsEpochIsolation'};

final class LicenseFactsEpochRequest {
  const LicenseFactsEpochRequest({
    required this.kind,
    this.licenseFactsChanged = false,
    this.bumpedPrivacyEpoch = false,
    this.bumpedPortraitEpoch = false,
    this.bumpedVoiceEpoch = false,
    this.bumpedSourceConsentEpoch = false,
    this.reblocksViaLegacyRightsEpoch = false,
  });

  /// `licenseFactsEpochIsolation`.
  final String kind;

  /// True when only commercial-license facts changed.
  final bool licenseFactsChanged;

  final bool bumpedPrivacyEpoch;
  final bool bumpedPortraitEpoch;
  final bool bumpedVoiceEpoch;
  final bool bumpedSourceConsentEpoch;

  /// True when a commercial-license warning is allowed to
  /// re-block through an unmigrated mixed rightsEpoch path.
  final bool reblocksViaLegacyRightsEpoch;
}

final class LicenseFactsEpochReceipt {
  const LicenseFactsEpochReceipt({
    required this.admitted,
    required this.licenseFactsVersionIndependent,
  });

  final bool admitted;

  /// licenseFactsVersion stays independent of
  /// privacy / portrait / voice / sourceConsent epochs.
  final bool licenseFactsVersionIndependent;
}

/// DEV-PURE s1c admission: licenseFactsVersion is independent
/// of privacy, portrait, voice, and sourceConsent epochs.
/// A commercial-license-fact-only change must not bump those
/// epochs. A legacy mixed rightsEpoch must be migrated by
/// reason category; a commercial-license warning must not
/// re-block through that old epoch path.
///
/// This does not officialize “不向additionalProperties:false对象塞新字段”
/// (already complete under existing project and signed-import
/// additionalProperties:false schema validation, including
/// schema_check.dart SCHEMA/extraField). It does not officialize
/// “授权私密证明不进入可移植工程包” (already complete under
/// ADR 0099 / Increment 4.08). It does not officialize
/// “不要求逐次上传凭证或额外风险勾选才能继续”,
/// “默认不是隐性needsReview排队”, “旧端未知时只读呈现”,
/// “不以缺证据另名硬阻断”, “不因缺许可资料退回block”, or
/// “用户源素材/肖像/voice不因本策略获共享权”. Increment 4.31
/// UnknownExtensionAdmission, Increment 4.30 workbench and
/// semantic-tree contracts, Increment 3.32, I-058
/// WARNING_IS_NOT_HARD_BLOCK, and I-033 consent exemption
/// are not re-qualified. A typography runtime, packing
/// runtime, secret-store, billing runtime, and
/// CommercialUseContext evaluator are not invented. I-013
/// stays partial. I-010 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared.
final class LicenseFactsEpochAdmission {
  bool unknownExtensionRequalified = false;
  bool userAssetSharingRequalified = false;
  bool oldAppPolicyRequalified = false;
  bool licenseExecutionRequalified = false;
  bool releaseQualifierRequalified = false;
  bool workbenchChromeRequalified = false;
  bool policyRebaseRequalified = false;
  bool i033GrantRequalified = false;
  bool i033ConsentExemptionRequalified = false;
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
  bool realDeviceClaimed = false;
  bool realDeviceQualificationInvented = false;
  bool fundReconciliationOpened = false;
  bool schemaV10Merged = false;
  bool editProposalsInvented = false;
  bool foundationAppRewritten = false;
  bool i010Requalified = false;
  bool additionalPropertiesBoundRequalified = false;
  bool adr0099Requalified = false;

  LicenseFactsEpochReceipt admit(LicenseFactsEpochRequest request) {
    if (!licenseFactsEpochKinds.contains(request.kind)) {
      throw const StudioException(
        'LICENSE_FACTS_EPOCH_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.licenseFactsChanged &&
        (request.bumpedPrivacyEpoch ||
            request.bumpedPortraitEpoch ||
            request.bumpedVoiceEpoch ||
            request.bumpedSourceConsentEpoch)) {
      throw const StudioException(
        'LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS',
        'publication',
      );
    }
    if (request.reblocksViaLegacyRightsEpoch) {
      throw const StudioException(
        'LICENSE_WARNING_MUST_NOT_REBLOCK_VIA_LEGACY_RIGHTS_EPOCH',
        'publication',
      );
    }
    return const LicenseFactsEpochReceipt(
      admitted: true,
      licenseFactsVersionIndependent: true,
    );
  }
}
