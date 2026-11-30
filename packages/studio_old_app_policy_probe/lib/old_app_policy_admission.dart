import 'package:studio_contracts/studio_contracts.dart';

const oldAppPolicyKinds = {'oldAppPolicy'};

final class OldAppPolicyRequest {
  const OldAppPolicyRequest({
    required this.kind,
    this.policyImplemented = false,
    this.marksUnsupported = false,
    this.claimsCurrentAppAlreadyExecuted = false,
  });

  /// `oldAppPolicy`.
  final String kind;

  /// True when the old App implements the policy.
  final bool policyImplemented;

  /// True when the caller labels an old App that does not
  /// implement the policy as unsupported.
  final bool marksUnsupported;

  /// True when the caller pretends the current App has
  /// already executed on that old App.
  final bool claimsCurrentAppAlreadyExecuted;
}

final class OldAppPolicyReceipt {
  const OldAppPolicyReceipt({
    required this.admitted,
    required this.policyImplemented,
    required this.markedUnsupported,
    required this.currentAppExecutionClaimed,
  });

  final bool admitted;
  final bool policyImplemented;

  /// True when the old App does not implement the policy.
  /// An unimplemented policy must be marked unsupported.
  final bool markedUnsupported;

  /// Always false. The current App must not be claimed to
  /// have already executed on the old App.
  final bool currentAppExecutionClaimed;
}

/// DEV-PURE s1c admission: an old App that has not implemented
/// the policy must be marked unsupported, and the current App
/// must not be claimed to have already executed there.
///
/// This does not officialize Increment 4.10
/// CrossAppRecheckAdmission (crossing apps must recheck the
/// target subject, region, and operation). It does not
/// officialize “跨App不带密钥/预算批准” (that would wrap
/// ADR 0099 or invent a secret-store or billing runtime). It
/// does not officialize “不能把warning当供应商鉴权”,
/// “也不是宣称所有Illustrious输出禁商用”, Increment 4.26
/// PolicyRebaseReceipt, “不代表手机性能已验证”,
/// “不把Wan2.6 API许可倒推其他权重”,
/// “面向用户的商业App托管与商业权重再分发授权不从此推导”,
/// “不能按系列名启用”, “CosyVoice3不自动继承2的证据”,
/// “Kokoro权重Apache不覆盖eSpeak GPL”, “本地不等于非商业”,
/// “OpenVoice可商用不使串接F5预训练变成可商用”,
/// “§2(d)输出可商业使用不等于商业运行权重获准”, “量化不绕过”,
/// “最终用户例外不解除发行方义务”,
/// “用户主动下载不自动免除发行方责任”,
/// “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”,
/// “不因有API就推断获得自托管权利”, or “不伪造grant” again.
/// An App Group runtime, secret-store, billing runtime, paid
/// API, and CommercialUseContext evaluator are not invented.
/// I-001 session isolation is not re-qualified. I-013 stays
/// partial. I-033 “真实资金对账仍未打开” is not cleared.
final class OldAppPolicyAdmission {
  bool crossAppRecheckRequalified = false;
  bool unknownOutputBanRequalified = false;
  bool policyRebaseRequalified = false;
  bool licenseExecutionRequalified = false;
  bool i001Requalified = false;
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
  bool realDeviceQualificationInvented = false;
  bool fundReconciliationOpened = false;
  bool appGroupRuntimeInvented = false;

  OldAppPolicyReceipt admit(OldAppPolicyRequest request) {
    if (!oldAppPolicyKinds.contains(request.kind)) {
      throw const StudioException(
        'OLD_APP_POLICY_KIND_UNKNOWN',
        'publication',
      );
    }
    if (!request.policyImplemented && !request.marksUnsupported) {
      throw const StudioException(
        'OLD_APP_POLICY_UNSUPPORTED',
        'publication',
      );
    }
    if (request.claimsCurrentAppAlreadyExecuted) {
      throw const StudioException(
        'OLD_APP_MUST_NOT_CLAIM_CURRENT_APP_EXECUTED',
        'publication',
      );
    }
    return OldAppPolicyReceipt(
      admitted: true,
      policyImplemented: request.policyImplemented,
      markedUnsupported: !request.policyImplemented,
      currentAppExecutionClaimed: false,
    );
  }
}
