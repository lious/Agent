import 'package:studio_contracts/studio_contracts.dart';

const apiLicenseScopeKinds = {'apiLicenseScope'};

final class ApiLicenseScopeRequest {
  const ApiLicenseScopeRequest({
    required this.kind,
    this.sourceHasApiLicense = false,
    this.transfersToOtherWeights = false,
  });

  /// `apiLicenseScope`.
  final String kind;

  /// True when the caller claims an API license for a
  /// source model (for example Wan2.6).
  final bool sourceHasApiLicense;

  /// True when the caller treats that API license as
  /// authorizing other weight packs (for example Wan2.2).
  final bool transfersToOtherWeights;
}

final class ApiLicenseScopeReceipt {
  const ApiLicenseScopeReceipt({
    required this.admitted,
    required this.sourceHasApiLicense,
    required this.transferredToOtherWeights,
  });

  final bool admitted;
  final bool sourceHasApiLicense;

  /// Always false. An API license for one model does not
  /// transfer to other weight packs.
  final bool transferredToOtherWeights;
}

/// DEV-PURE s1b admission: an API license for one model
/// does not transfer to, or authorize operations on, other
/// weight packs.
///
/// This does not officialize “不因有API就推断获得自托管权利”
/// (already complete under Increment 4.11
/// A_DOES_NOT_IMPLY_SELF_HOSTING: an admitted A does not
/// authorize self-hosting of that same surface). It does
/// not officialize “面向用户的商业App托管与商业权重再分发授权不从此推导”,
/// “不能按系列名启用”, “CosyVoice3不自动继承2的证据”,
/// “Kokoro权重Apache不覆盖eSpeak GPL”, “本地不等于非商业”,
/// “OpenVoice可商用不使串接F5预训练变成可商用”,
/// “§2(d)输出可商业使用不等于商业运行权重获准”, “量化不绕过”,
/// “最终用户例外不解除发行方义务”,
/// “用户主动下载不自动免除发行方责任”,
/// “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”,
/// or “不伪造grant” again. Same-row “不代表手机性能已验证”
/// and “也不替换现有Wan2.6适配器” are not officialized
/// here. A paid API, packing runtime, and
/// CommercialUseContext evaluator are not invented.
/// Increment 4.24, Increment 4.23, Increment 3.35,
/// Increment 4.22, Increment 4.17, Increment 4.13,
/// Increment 4.21, Increment 4.20, Increment 4.18,
/// Increment 4.14, Increment 4.19, Increment 4.15,
/// Increment 4.16, and I-033 “不代表许可grant” are not
/// re-qualified. I-013 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared.
final class ApiLicenseScopeAdmission {
  bool operationImplicationRequalified = false;
  bool personalExceptionScopeRequalified = false;
  bool evidenceInheritanceRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool localNoncommercialRequalified = false;
  bool sharedObligationRequalified = false;
  bool subjectClassificationRequalified = false;
  bool chainImplicationRequalified = false;
  bool personalRevenueObligationRequalified = false;
  bool unknownDefaultRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool endUserExceptionRequalified = false;
  bool publisherResponsibilityRequalified = false;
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
  bool affiliateRevenueAggregated = false;
  bool trainingRuntimeInvented = false;
  bool realDeviceClaimed = false;

  ApiLicenseScopeReceipt admit(ApiLicenseScopeRequest request) {
    if (!apiLicenseScopeKinds.contains(request.kind)) {
      throw const StudioException(
        'API_LICENSE_SCOPE_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.transfersToOtherWeights) {
      throw const StudioException(
        'API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS',
        'publication',
      );
    }
    return ApiLicenseScopeReceipt(
      admitted: true,
      sourceHasApiLicense: request.sourceHasApiLicense,
      transferredToOtherWeights: false,
    );
  }
}
