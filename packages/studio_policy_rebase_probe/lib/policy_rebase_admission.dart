import 'package:studio_contracts/studio_contracts.dart';

const policyRebaseKinds = {'policyRebase'};

final class PolicyRebaseRequest {
  const PolicyRebaseRequest({
    required this.kind,
    this.licenseFactOrPolicyChange = false,
    this.scopeChanged = false,
    this.altersOriginalApprovalHash = false,
  });

  /// `policyRebase`.
  final String kind;

  /// True when the change is a commercial license fact or
  /// policy change only.
  final bool licenseFactOrPolicyChange;

  /// True when fee, input, provider, prompt, upload, privacy,
  /// portrait, voice, revision, or writeScope actually changed.
  final bool scopeChanged;

  /// True when the caller would alter the original approval
  /// hash or signature.
  final bool altersOriginalApprovalHash;
}

final class PolicyRebaseReceipt {
  const PolicyRebaseReceipt({
    required this.admitted,
    required this.licenseFactOrPolicyChange,
    required this.sameScope,
    required this.originalApprovalHashAltered,
  });

  final bool admitted;
  final bool licenseFactOrPolicyChange;

  /// Always true when admitted. A rebase may reuse only a
  /// same-scope original approval.
  final bool sameScope;

  /// Always false. A rebase must not alter the original
  /// approval hash.
  final bool originalApprovalHashAltered;
}

/// DEV-PURE s1c admission: a PolicyRebaseReceipt may be
/// admitted only for a commercial license fact or policy
/// change, reusing a same-scope original approval, without
/// altering the original approval hash. Any actual scope
/// change still requires re-approval.
///
/// This does not officialize “不代表手机性能已验证” (already
/// complete under the standing non-claim “do not claim
/// real-device acceptance” and I-058 FIXTURES_UNQUALIFIED).
/// It does not officialize “不把Wan2.6 API许可倒推其他权重”,
/// “面向用户的商业App托管与商业权重再分发授权不从此推导”,
/// “不能按系列名启用”, “CosyVoice3不自动继承2的证据”,
/// “Kokoro权重Apache不覆盖eSpeak GPL”, “本地不等于非商业”,
/// “OpenVoice可商用不使串接F5预训练变成可商用”,
/// “§2(d)输出可商业使用不等于商业运行权重获准”, “量化不绕过”,
/// “最终用户例外不解除发行方义务”,
/// “用户主动下载不自动免除发行方责任”,
/// “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”,
/// “不因有API就推断获得自托管权利”, or “不伪造grant” again.
/// A billing runtime, quote/apply path, paid API, packing
/// runtime, real-device qualification runtime, and
/// CommercialUseContext evaluator are not invented. I-033
/// “真实资金对账仍未打开” is not cleared. I-033
/// “不代表许可grant” is not re-qualified. I-013 stays partial.
final class PolicyRebaseAdmission {
  bool apiLicenseScopeRequalified = false;
  bool personalExceptionScopeRequalified = false;
  bool licenseExecutionRequalified = false;
  bool releaseQualifierRequalified = false;
  bool operationImplicationRequalified = false;
  bool evidenceInheritanceRequalified = false;
  bool licenseProvenanceRequalified = false;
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

  PolicyRebaseReceipt admit(PolicyRebaseRequest request) {
    if (!policyRebaseKinds.contains(request.kind)) {
      throw const StudioException(
        'POLICY_REBASE_KIND_UNKNOWN',
        'publication',
      );
    }
    if (!request.licenseFactOrPolicyChange) {
      throw const StudioException(
        'POLICY_REBASE_NOT_FOR_NON_LICENSE_CHANGE',
        'publication',
      );
    }
    if (request.scopeChanged) {
      throw const StudioException(
        'POLICY_REBASE_SCOPE_CHANGED',
        'publication',
      );
    }
    if (request.altersOriginalApprovalHash) {
      throw const StudioException(
        'POLICY_REBASE_MUST_NOT_ALTER_ORIGINAL_HASH',
        'publication',
      );
    }
    return PolicyRebaseReceipt(
      admitted: true,
      licenseFactOrPolicyChange: request.licenseFactOrPolicyChange,
      sameScope: true,
      originalApprovalHashAltered: false,
    );
  }
}
