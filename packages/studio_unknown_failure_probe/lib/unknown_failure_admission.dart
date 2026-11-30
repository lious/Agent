import 'package:studio_contracts/studio_contracts.dart';

const unknownFailureKinds = {'unknownFailureClassification'};

final class UnknownFailureRequest {
  const UnknownFailureRequest({
    required this.kind,
    this.guessedAsLicenseGapByName = false,
    this.reasonRetained = true,
  });

  /// `unknownFailureClassification`.
  final String kind;

  /// True when an unknown non-license failure is guessed
  /// as a licenseGap from its name.
  final bool guessedAsLicenseGapByName;

  /// False when the original failure reason is dropped
  /// instead of being retained and classified.
  final bool reasonRetained;
}

final class UnknownFailureReceipt {
  const UnknownFailureReceipt({
    required this.admitted,
    required this.reasonRetained,
    required this.classifiedAsLicenseGap,
  });

  final bool admitted;
  final bool reasonRetained;

  /// Unknown non-license failures stay not classified
  /// as a licenseGap.
  final bool classifiedAsLicenseGap;
}

/// DEV-PURE s1c admission: an unknown non-license failure
/// must not be guessed as a licenseGap by name. The original
/// reason must be retained and classified correctly.
///
/// This does not officialize “Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow”
/// (already complete under ADR 0001, s1a “能力/安全/隐私/预算等独立门禁仍生效”,
/// and the s1c evaluation rule that a non-license deny stays
/// block). It does not officialize
/// “不向additionalProperties:false对象塞新字段”,
/// “授权私密证明不进入可移植工程包”,
/// “licenseFactsVersion独立于privacy/portrait/voice/sourceConsentEpoch；仅商业许可变化不提升后者”,
/// “旧混合rightsEpoch必须按reason分类迁移，不能让商业许可warning通过旧epoch路径重新阻断”,
/// “不要求逐次上传凭证或额外风险勾选才能继续”,
/// “默认不是隐性needsReview排队”, “旧端未知时只读呈现”,
/// “不以缺证据另名硬阻断”, “不因缺许可资料退回block”, or
/// “用户源素材/肖像/voice不因本策略获共享权”. Increment 3.32
/// HTTP_403_NOT_LICENSE_WARNING, Increment 4.32
/// LicenseFactsEpochAdmission, Increment 4.31, Increment
/// 4.30, and I-058 WARNING_IS_NOT_HARD_BLOCK are not
/// re-qualified. A typography runtime, packing runtime,
/// secret-store, billing runtime, and CommercialUseContext
/// evaluator are not invented. I-013 stays partial. I-010
/// stays partial. I-033 “真实资金对账仍未打开” is not cleared.
final class UnknownFailureAdmission {
  bool licenseFactsEpochRequalified = false;
  bool unknownExtensionRequalified = false;
  bool userAssetSharingRequalified = false;
  bool oldAppPolicyRequalified = false;
  bool licenseExecutionRequalified = false;
  bool releaseQualifierRequalified = false;
  bool workbenchChromeRequalified = false;
  bool policyRebaseRequalified = false;
  bool i033GrantRequalified = false;
  bool independentGateBoundRequalified = false;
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

  UnknownFailureReceipt admit(UnknownFailureRequest request) {
    if (!unknownFailureKinds.contains(request.kind)) {
      throw const StudioException(
        'UNKNOWN_FAILURE_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.guessedAsLicenseGapByName) {
      throw const StudioException(
        'UNKNOWN_NON_LICENSE_FAILURE_MUST_NOT_BE_GUESSED_AS_LICENSE_GAP',
        'publication',
      );
    }
    if (!request.reasonRetained) {
      throw const StudioException(
        'UNKNOWN_FAILURE_REASON_MUST_BE_RETAINED',
        'publication',
      );
    }
    return const UnknownFailureReceipt(
      admitted: true,
      reasonRetained: true,
      classifiedAsLicenseGap: false,
    );
  }
}
