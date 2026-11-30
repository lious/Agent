import 'package:studio_contracts/studio_contracts.dart';

const evidenceInheritanceKinds = {'evidenceInheritance'};

final class EvidenceInheritanceRequest {
  const EvidenceInheritanceRequest({
    required this.kind,
    this.pinnedByHash = false,
    this.inheritsPriorVersionEvidence = false,
  });

  /// `evidenceInheritance`.
  final String kind;

  /// True when both versions are already pinned by file hash.
  /// This does not re-qualify MODEL_NAME_NOT_HASH; a correct
  /// hash pin still does not transfer prior-version evidence.
  final bool pinnedByHash;

  /// True when the caller treats a prior version's license
  /// evidence as automatically covering this version.
  final bool inheritsPriorVersionEvidence;
}

final class EvidenceInheritanceReceipt {
  const EvidenceInheritanceReceipt({
    required this.admitted,
    required this.pinnedByHash,
    required this.priorVersionEvidenceInherited,
  });

  final bool admitted;
  final bool pinnedByHash;

  /// Always false. Prior-version license evidence is not
  /// automatically inherited by a later or derived version.
  final bool priorVersionEvidenceInherited;
}

/// DEV-PURE s1b admission: a later or derived version does not
/// automatically inherit a prior version's license evidence,
/// even when both are pinned by file hash.
///
/// This does not officialize “模型名称不替代文件hash” (already
/// complete under Increment 3.35 MODEL_NAME_NOT_HASH). A model
/// name is an identity fact; evidence inheritance is a
/// lineage fact. It does not officialize “Kokoro权重Apache不覆盖eSpeak GPL”,
/// “本地不等于非商业”,
/// “OpenVoice可商用不使串接F5预训练变成可商用”,
/// “§2(d)输出可商业使用不等于商业运行权重获准”, “量化不绕过”,
/// “最终用户例外不解除发行方义务”,
/// “用户主动下载不自动免除发行方责任”,
/// “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”,
/// “不因有API就推断获得自托管权利,” or “不伪造grant” again.
/// A paid API, packing runtime, and CommercialUseContext
/// evaluator are not invented. Increment 4.22, Increment 4.17,
/// Increment 4.13, Increment 4.21, Increment 4.20, Increment
/// 4.11, Increment 4.18, Increment 4.14, Increment 4.19,
/// Increment 4.15, Increment 4.16, and I-033 “不代表许可grant”
/// are not re-qualified. I-013 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared.
final class EvidenceInheritanceAdmission {
  bool licenseProvenanceRequalified = false;
  bool localNoncommercialRequalified = false;
  bool sharedObligationRequalified = false;
  bool subjectClassificationRequalified = false;
  bool chainImplicationRequalified = false;
  bool operationImplicationRequalified = false;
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

  EvidenceInheritanceReceipt admit(EvidenceInheritanceRequest request) {
    if (!evidenceInheritanceKinds.contains(request.kind)) {
      throw const StudioException(
        'EVIDENCE_INHERITANCE_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.inheritsPriorVersionEvidence) {
      throw const StudioException(
        'PRIOR_VERSION_EVIDENCE_NOT_INHERITED',
        'publication',
      );
    }
    return EvidenceInheritanceReceipt(
      admitted: true,
      pinnedByHash: request.pinnedByHash,
      priorVersionEvidenceInherited: false,
    );
  }
}
