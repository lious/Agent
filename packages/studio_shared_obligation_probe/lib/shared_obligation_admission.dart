import 'package:studio_contracts/studio_contracts.dart';

const sharedObligationKinds = {'sharedObligation'};

/// s1a itemized components that each need SBOM / rights verification.
const sharedObligationComponents = {
  'code',
  'weights',
  'vae',
  'tokenizer',
  'phonemizer',
  'voiceLibrary',
  'trainingData',
  'referenceMaterial',
};

final class SharedObligationRequest {
  const SharedObligationRequest({
    required this.kind,
    required this.componentKind,
    this.rightsVerified = false,
    this.licenseRetained = false,
    this.noticeRetained = false,
    this.modificationNoticeRetained = false,
    this.attributionRetained = false,
    this.aupRetained = false,
  });

  /// `sharedObligation`.
  final String kind;

  /// One of the eight s1a itemized component kinds.
  final String componentKind;

  /// True when SBOM / rights verification was declared for this component.
  final bool rightsVerified;

  /// True when the public license text was retained.
  final bool licenseRetained;

  /// True when NOTICE was retained.
  final bool noticeRetained;

  /// True when the modification notice was retained.
  final bool modificationNoticeRetained;

  /// True when attribution was retained.
  final bool attributionRetained;

  /// True when the acceptable-use policy was retained.
  final bool aupRetained;
}

final class SharedObligationReceipt {
  const SharedObligationReceipt({
    required this.admitted,
    required this.componentKind,
    required this.rightsVerified,
    required this.licenseRetained,
    required this.noticeRetained,
    required this.modificationNoticeRetained,
    required this.attributionRetained,
    required this.aupRetained,
    required this.privateContractBodyStored,
  });

  final bool admitted;
  final String componentKind;
  final bool rightsVerified;
  final bool licenseRetained;
  final bool noticeRetained;
  final bool modificationNoticeRetained;
  final bool attributionRetained;
  final bool aupRetained;

  /// Always false. Retaining public license, NOTICE, modification
  /// notice, attribution, and AUP is not storing a private
  /// contract body (Increment 4.08 / ADR 0099).
  final bool privateContractBodyStored;
}

/// DEV-PURE s1a admission: each of code, weights, VAE, tokenizer,
/// phonemizer, voice library, training data, and reference
/// material must have declared SBOM / rights verification, and
/// public license text, NOTICE, modification notice, attribution,
/// and AUP must be retained.
///
/// This does not officialize “量化、LoRA、合并、改名不洗掉上游条件”
/// or “模型名称不替代文件hash” (already complete under Increment
/// 3.35 UPSTREAM_CONDITIONS_WASHED / MODEL_NAME_NOT_HASH). It
/// does not officialize “工程仅存许可ID、条款hash、公开义务与可分发清单，不带密钥/合同私密正文”
/// (already complete under the Increment 4.08 package-public-
/// license-info contract). It does not re-qualify Increment 3.41
/// OutputAssuranceAdmission, Increment 4.16
/// DistributionCompatibilityAdmission, Increment 4.11, Increment
/// 4.15, Increment 4.13, Increment 4.14, or I-033
/// “不代表许可grant.” A packing runtime, secret-store, paid API,
/// and CommercialUseContext evaluator are not invented. I-013
/// stays partial. I-033 “真实资金对账仍未打开” is not cleared.
final class SharedObligationAdmission {
  bool licenseProvenanceRequalified = false;
  bool packagePublicLicenseRequalified = false;
  bool outputAssuranceRequalified = false;
  bool distributionCompatibilityRequalified = false;
  bool operationImplicationRequalified = false;
  bool publisherResponsibilityRequalified = false;
  bool subjectClassificationRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool i033GrantRequalified = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;
  bool secretStoreInvented = false;
  bool packingRuntimeInvented = false;
  bool billingRuntimeInvented = false;
  bool commercialUseContextInvented = false;
  bool storeTermsRuntimeInvented = false;
  bool storeReleaseClaimed = false;

  SharedObligationReceipt admit(SharedObligationRequest request) {
    if (!sharedObligationKinds.contains(request.kind) ||
        !sharedObligationComponents.contains(request.componentKind)) {
      throw const StudioException(
        'SHARED_OBLIGATION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (!request.rightsVerified) {
      throw const StudioException(
        'COMPONENT_RIGHTS_UNVERIFIED',
        'publication',
      );
    }
    if (!request.licenseRetained) {
      throw const StudioException('LICENSE_TEXT_NOT_RETAINED', 'publication');
    }
    if (!request.noticeRetained) {
      throw const StudioException('NOTICE_NOT_RETAINED', 'publication');
    }
    if (!request.modificationNoticeRetained) {
      throw const StudioException(
        'MODIFICATION_NOTICE_NOT_RETAINED',
        'publication',
      );
    }
    if (!request.attributionRetained) {
      throw const StudioException('ATTRIBUTION_NOT_RETAINED', 'publication');
    }
    if (!request.aupRetained) {
      throw const StudioException('AUP_NOT_RETAINED', 'publication');
    }
    return SharedObligationReceipt(
      admitted: true,
      componentKind: request.componentKind,
      rightsVerified: true,
      licenseRetained: true,
      noticeRetained: true,
      modificationNoticeRetained: true,
      attributionRetained: true,
      aupRetained: true,
      privateContractBodyStored: false,
    );
  }
}
