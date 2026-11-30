import 'package:studio_contracts/studio_contracts.dart';

const personalExceptionScopeKinds = {'personalExceptionScope'};

final class PersonalExceptionScopeRequest {
  const PersonalExceptionScopeRequest({
    required this.kind,
    this.personalExceptionInvoked = false,
    this.derivesCommercialHosting = false,
    this.derivesCommercialWeightRedistribution = false,
  });

  /// `personalExceptionScope`.
  final String kind;

  /// True when a personal-creation, client-work, or
  /// sell-output exception is invoked.
  final bool personalExceptionInvoked;

  /// True when the caller treats that exception as authorizing
  /// commercial App hosting for end users (H).
  final bool derivesCommercialHosting;

  /// True when the caller treats that exception as authorizing
  /// commercial weight redistribution (D/R).
  final bool derivesCommercialWeightRedistribution;
}

final class PersonalExceptionScopeReceipt {
  const PersonalExceptionScopeReceipt({
    required this.admitted,
    required this.personalExceptionInvoked,
    required this.commercialHostingDerived,
    required this.commercialWeightRedistributionDerived,
  });

  final bool admitted;
  final bool personalExceptionInvoked;

  /// Always false. A personal-creator exception does not
  /// authorize commercial App hosting for end users.
  final bool commercialHostingDerived;

  /// Always false. A personal-creator exception does not
  /// authorize commercial weight redistribution.
  final bool commercialWeightRedistributionDerived;
}

/// DEV-PURE s1b admission: a personal-creation, client-work,
/// or sell-output exception does not derive commercial App
/// hosting or commercial weight-redistribution authorization.
///
/// This does not officialize “不能按系列名启用” (already
/// complete under Increment 3.35 MODEL_NAME_NOT_HASH: enabling
/// by series name is using a model name in place of a file
/// hash). It does not officialize Increment 4.11 C_DOES_NOT_IMPLY_H
/// / C_DOES_NOT_IMPLY_D (admitted C is a different source
/// fact), Increment 4.13 CREATOR_AND_OPERATOR_RIGHTS_MUST_BE_SEPARATE
/// (separate evaluation is not this derivation bound), or
/// Increment 4.19 END_USER_EXCEPTION_DOES_NOT_EXEMPT_PUBLISHER
/// (publisher obligations are not H/D authorization). It does
/// not officialize “CosyVoice3不自动继承2的证据”,
/// “Kokoro权重Apache不覆盖eSpeak GPL”, “本地不等于非商业”,
/// “OpenVoice可商用不使串接F5预训练变成可商用”,
/// “§2(d)输出可商业使用不等于商业运行权重获准”, “量化不绕过”,
/// “用户主动下载不自动免除发行方责任”,
/// “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”,
/// “不因有API就推断获得自托管权利,” or “不伪造grant” again.
/// A paid API, packing runtime, and CommercialUseContext
/// evaluator are not invented. Increment 4.23, Increment 4.22,
/// Increment 4.17, Increment 4.18, Increment 4.14, Increment
/// 4.15, Increment 4.16, and I-033 “不代表许可grant” are not
/// re-qualified. I-013 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared.
final class PersonalExceptionScopeAdmission {
  bool licenseProvenanceRequalified = false;
  bool operationImplicationRequalified = false;
  bool subjectClassificationRequalified = false;
  bool endUserExceptionRequalified = false;
  bool evidenceInheritanceRequalified = false;
  bool localNoncommercialRequalified = false;
  bool sharedObligationRequalified = false;
  bool chainImplicationRequalified = false;
  bool personalRevenueObligationRequalified = false;
  bool unknownDefaultRequalified = false;
  bool restrictionDisclosureRequalified = false;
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

  PersonalExceptionScopeReceipt admit(
    PersonalExceptionScopeRequest request,
  ) {
    if (!personalExceptionScopeKinds.contains(request.kind)) {
      throw const StudioException(
        'PERSONAL_EXCEPTION_SCOPE_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.derivesCommercialHosting) {
      throw const StudioException(
        'PERSONAL_EXCEPTION_DOES_NOT_DERIVE_HOSTING',
        'publication',
      );
    }
    if (request.derivesCommercialWeightRedistribution) {
      throw const StudioException(
        'PERSONAL_EXCEPTION_DOES_NOT_DERIVE_REDISTRIBUTION',
        'publication',
      );
    }
    return PersonalExceptionScopeReceipt(
      admitted: true,
      personalExceptionInvoked: request.personalExceptionInvoked,
      commercialHostingDerived: false,
      commercialWeightRedistributionDerived: false,
    );
  }
}
