import 'package:studio_contracts/studio_contracts.dart';

const variantCapabilityKinds = {'variantCapabilityIsolation'};

final class VariantCapabilityRequest {
  const VariantCapabilityRequest({
    required this.kind,
    this.treatsVariantsAsInterchangeable = false,
  });

  /// `variantCapabilityIsolation`.
  final String kind;

  /// True when official variants (for example ACE-Step 1.5
  /// official base, sft, and turbo) are treated as having
  /// interchangeable capabilities.
  final bool treatsVariantsAsInterchangeable;
}

final class VariantCapabilityReceipt {
  const VariantCapabilityReceipt({
    required this.admitted,
    required this.variantsInterchangeable,
  });

  final bool admitted;

  /// Official variants are not capability-interchangeable.
  final bool variantsInterchangeable;
}

/// DEV-PURE s1b admission: official variants must not be
/// treated as having interchangeable capabilities.
///
/// This does not officialize “无效文件/hash、坏签名、未知算子仍独立拒绝；不可用placeholder绕结构/完整性验证”
/// (already complete under s1c 不覆盖, MODEL_PACK_BAD_SIGNATURE,
/// INVALID_HASH, Increment 3.78 UNTRUSTED_MODEL_PACK_FORMAT,
/// and Increment 3.23 PLACEHOLDER_ORIGINAL_FORBIDDEN). It
/// does not officialize “官方自托管API不等于可购买公共SaaS”
/// or “输入音乐/声线授权另检”. It does not officialize
/// “不用排行榜补许可”,
/// “本地许可缺口不额外弹审批；费用/上传/发布等原审批不可被policy替代”,
/// “Unknown非许可失败不得按名字猜为licenseGap；保留原因并正确分类”,
/// or “Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow”.
/// Increment 3.35 MODEL_NAME_NOT_HASH, Increment 4.23
/// EvidenceInheritanceAdmission, Increment 4.25, Increment
/// 4.34, Increment 4.33–4.30, and C.5 typography are not
/// re-qualified. A typography runtime, packing runtime,
/// secret-store, billing runtime, paid API, capability
/// catalog runtime, and CommercialUseContext evaluator are
/// not invented. I-013 stays partial. I-010 stays partial.
/// Complete OpenType shaping is not claimed. I-033
/// “真实资金对账仍未打开” is not cleared.
final class VariantCapabilityAdmission {
  bool leaderboardLicenseRequalified = false;
  bool unknownFailureRequalified = false;
  bool licenseFactsEpochRequalified = false;
  bool unknownExtensionRequalified = false;
  bool evidenceInheritanceRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool originalPlaceholderRequalified = false;
  bool modelPackIntegrityRequalified = false;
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

  VariantCapabilityReceipt admit(VariantCapabilityRequest request) {
    if (!variantCapabilityKinds.contains(request.kind)) {
      throw const StudioException(
        'VARIANT_CAPABILITY_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.treatsVariantsAsInterchangeable) {
      throw const StudioException(
        'VARIANT_CAPABILITIES_NOT_INTERCHANGEABLE',
        'publication',
      );
    }
    return const VariantCapabilityReceipt(
      admitted: true,
      variantsInterchangeable: false,
    );
  }
}
