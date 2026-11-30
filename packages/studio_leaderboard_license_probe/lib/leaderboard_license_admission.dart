import 'package:studio_contracts/studio_contracts.dart';

const leaderboardLicenseKinds = {'leaderboardLicenseEvidence'};

final class LeaderboardLicenseRequest {
  const LeaderboardLicenseRequest({
    required this.kind,
    this.supplementsLicenseWithLeaderboard = false,
  });

  /// `leaderboardLicenseEvidence`.
  final String kind;

  /// True when a leaderboard is used to fill in or
  /// supplement license evidence.
  final bool supplementsLicenseWithLeaderboard;
}

final class LeaderboardLicenseReceipt {
  const LeaderboardLicenseReceipt({
    required this.admitted,
    required this.licenseEvidenceFromLeaderboard,
  });

  final bool admitted;

  /// A leaderboard is not a license-evidence source.
  final bool licenseEvidenceFromLeaderboard;
}

/// DEV-PURE s1b admission: a leaderboard must not be used
/// to supplement license evidence.
///
/// This does not officialize “本地许可缺口不额外弹审批；费用/上传/发布等原审批不可被policy替代”
/// (already complete under the 4.31 first-check / 1C
/// allow_with_warning default, Increment 4.26, and I-033).
/// It does not officialize “统一许可证据不全保unknown”
/// (already complete under the 1C unknown-stays-unknown
/// bound / Increment 4.27 Illustrious row). It does not
/// officialize “Unknown非许可失败不得按名字猜为licenseGap；保留原因并正确分类”,
/// “Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow”,
/// “licenseFactsVersion独立于privacy/portrait/voice/sourceConsentEpoch；仅商业许可变化不提升后者”,
/// “旧混合rightsEpoch必须按reason分类迁移，不能让商业许可warning通过旧epoch路径重新阻断”,
/// “不向additionalProperties:false对象塞新字段”,
/// “授权私密证明不进入可移植工程包”,
/// “不要求逐次上传凭证或额外风险勾选才能继续”,
/// “默认不是隐性needsReview排队”, “旧端未知时只读呈现”,
/// “不以缺证据另名硬阻断”, “不因缺许可资料退回block”, or
/// “用户源素材/肖像/voice不因本策略获共享权”. Increment 3.35
/// MODEL_NAME_NOT_HASH, Increment 4.23 EvidenceInheritanceAdmission,
/// Increment 4.27 UnknownOutputBanAdmission, Increment 4.33,
/// Increment 4.32, Increment 4.31, Increment 4.30, and C.5
/// typography are not re-qualified. A typography runtime,
/// packing runtime, secret-store, billing runtime, and
/// CommercialUseContext evaluator are not invented. I-013
/// stays partial. I-010 stays partial. Complete OpenType
/// shaping is not claimed. I-033 “真实资金对账仍未打开”
/// is not cleared.
final class LeaderboardLicenseAdmission {
  bool unknownFailureRequalified = false;
  bool licenseFactsEpochRequalified = false;
  bool unknownExtensionRequalified = false;
  bool policyRebaseRequalified = false;
  bool unknownOutputBanRequalified = false;
  bool evidenceInheritanceRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool i033GrantRequalified = false;
  bool i033ConsentExemptionRequalified = false;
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

  LeaderboardLicenseReceipt admit(LeaderboardLicenseRequest request) {
    if (!leaderboardLicenseKinds.contains(request.kind)) {
      throw const StudioException(
        'LEADERBOARD_LICENSE_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.supplementsLicenseWithLeaderboard) {
      throw const StudioException(
        'LEADERBOARD_MUST_NOT_SUPPLEMENT_LICENSE',
        'publication',
      );
    }
    return const LeaderboardLicenseReceipt(
      admitted: true,
      licenseEvidenceFromLeaderboard: false,
    );
  }
}
