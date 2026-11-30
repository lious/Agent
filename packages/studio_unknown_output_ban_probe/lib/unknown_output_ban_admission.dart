import 'package:studio_contracts/studio_contracts.dart';

const unknownOutputBanKinds = {'unknownOutputBan'};

final class UnknownOutputBanRequest {
  const UnknownOutputBanRequest({
    required this.kind,
    this.unclosedChain = false,
    this.claimsAllOutputsCommerciallyForbidden = false,
  });

  /// `unknownOutputBan`.
  final String kind;

  /// True when the license chain is unclosed and the fact
  /// remains unknown.
  final bool unclosedChain;

  /// True when the caller treats that unclosed or unknown
  /// chain as a blanket commercial ban on all outputs.
  final bool claimsAllOutputsCommerciallyForbidden;
}

final class UnknownOutputBanReceipt {
  const UnknownOutputBanReceipt({
    required this.admitted,
    required this.unclosedChain,
    required this.allOutputsCommerciallyForbidden,
  });

  final bool admitted;
  final bool unclosedChain;

  /// Always false. An unclosed license chain does not
  /// authorize claiming that all outputs are commercially
  /// forbidden.
  final bool allOutputsCommerciallyForbidden;
}

/// DEV-PURE s1b admission: an unclosed license chain stays
/// unknown and must not be rewritten as a blanket commercial
/// ban on all outputs.
///
/// This does not officialize “不能把warning当供应商鉴权”
/// (already complete under I-033 “费用/上传/肖像同意不能被许可warning豁免”,
/// I-053 WARNING_DOES_NOT_EXEMPT, I-058 warning codes, and
/// Increment 3.32 HTTP_403_NOT_LICENSE_WARNING). It does not
/// officialize “不是宣称已获授权” (already complete under
/// I-033 “不代表许可grant”). It does not officialize
/// Increment 4.26 PolicyRebaseReceipt, “不代表手机性能已验证”,
/// “不把Wan2.6 API许可倒推其他权重”,
/// “面向用户的商业App托管与商业权重再分发授权不从此推导”,
/// “不能按系列名启用”, “CosyVoice3不自动继承2的证据”,
/// “Kokoro权重Apache不覆盖eSpeak GPL”, “本地不等于非商业”,
/// “OpenVoice可商用不使串接F5预训练变成可商用”,
/// “§2(d)输出可商业使用不等于商业运行权重获准”, “量化不绕过”,
/// “最终用户例外不解除发行方义务”,
/// “用户主动下载不自动免除发行方责任”,
/// “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”,
/// or “不因有API就推断获得自托管权利” again. Increment 3.41
/// OutputAssuranceAdmission and Increment 4.14
/// RestrictionDisclosureAdmission are not re-qualified. A
/// CommercialUseContext evaluator, billing runtime, paid API,
/// and real-device qualification runtime are not invented.
/// I-013 stays partial. I-033 “真实资金对账仍未打开” is not
/// cleared.
final class UnknownOutputBanAdmission {
  bool policyRebaseRequalified = false;
  bool outputAssuranceRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool licenseExecutionRequalified = false;
  bool i033GrantRequalified = false;
  bool i053WarningExemptRequalified = false;
  bool i058WarningRequalified = false;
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

  UnknownOutputBanReceipt admit(UnknownOutputBanRequest request) {
    if (!unknownOutputBanKinds.contains(request.kind)) {
      throw const StudioException(
        'UNKNOWN_OUTPUT_BAN_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.unclosedChain &&
        request.claimsAllOutputsCommerciallyForbidden) {
      throw const StudioException(
        'UNCLOSED_CHAIN_DOES_NOT_BAN_ALL_OUTPUTS',
        'publication',
      );
    }
    return UnknownOutputBanReceipt(
      admitted: true,
      unclosedChain: request.unclosedChain,
      allOutputsCommerciallyForbidden: false,
    );
  }
}
