# s1b a personal-creator exception does not derive commercial App hosting or commercial weight-redistribution authorization DEV API v1 (Increment 4.24)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base d5be249f8355605f626e091c8766e46c07722ed5 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「不能按系列名启用」 is already complete
and is not officialized or re-qualified here. Increment 3.35
`LicenseProvenanceAdmission` already refuses substituting a
model name for a file hash (`MODEL_NAME_NOT_HASH`). SkyReels-V1
states that weights and the upstream chain are not frozen, so
the series must not be enabled by name. Enabling by series name
is using a model name in place of a file hash. Officializing
that sentence would only wrap that 3.35 code. The same
SkyReels-V1 row's 「仓库自有部分Apache不覆盖所有Hunyuan派生限制」
is not officialized, because that would wrap Increment 4.17
itemized code-versus-weights rights.

This fills the missing component-interface contract for s1b
「个人本人创作/接客户/卖输出可适用例外；面向用户的商业App托管与商业权重再分发授权不从此推导」.
Source: s1b YuE2-3B + YuE2-Vae row. Increment 4.11 officializes
only that an admitted C does not imply H or D. Increment 4.13
officializes only that creator and operator rights must be
evaluated separately, not this derivation of H or D/R from a
personal exception. Increment 4.19 officializes only that a
license end-user exception does not lift publisher obligations.
None of those admits or refuses treating a personal-creator
exception as authorizing commercial App hosting or commercial
weight redistribution. The same YuE2 row's 「训练/派生不凭想象放开」
is not officialized, because that would invent a training
runtime. This admission does not evaluate YuE2 licenses, and
does not invent a `CommercialUseContext` evaluator. Declared
flags are labels only.

This increment does not re-qualify Increment 3.35, Increment
4.11, Increment 4.13, Increment 4.19, Increment 4.23, Increment
4.22, Increment 4.17, Increment 4.21, Increment 4.20, Increment
4.18, Increment 4.14, Increment 4.15, Increment 4.16, or I-033
「不代表许可grant」. 「CosyVoice3不自动继承2的证据」,
「Kokoro权重Apache不覆盖eSpeak GPL」, 「本地不等于非商业」,
「OpenVoice可商用不使串接F5预训练变成可商用」,
「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」,
「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」,
「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-013 stays partial and is not marked
complete. Existing I-013 remainingAcceptance wording is not
silently rewritten. I-033 「真实资金对账仍未打开」 and
「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a CommercialUseContext evaluator, a billing
runtime, a paid API, a packing runtime, a training runtime, or
a store-terms runtime, downloading production weights, or
claiming real-device, paid-API, or store-release acceptance.

`PersonalExceptionScopeAdmission.admit()`:

- admits `personalExceptionScope` only when the caller does not
  treat a personal-creation, client-work, or sell-output
  exception as authorizing commercial App hosting or commercial
  weight redistribution (`commercialHostingDerived` and
  `commercialWeightRedistributionDerived` stay false, even when
  `personalExceptionInvoked` is true)
- an unknown kind is `PERSONAL_EXCEPTION_SCOPE_KIND_UNKNOWN`
- treating that exception as authorizing commercial App hosting
  is `PERSONAL_EXCEPTION_DOES_NOT_DERIVE_HOSTING`
- treating that exception as authorizing commercial weight
  redistribution is
  `PERSONAL_EXCEPTION_DOES_NOT_DERIVE_REDISTRIBUTION`

`licenseProvenanceRequalified`, `operationImplicationRequalified`,
`subjectClassificationRequalified`, `endUserExceptionRequalified`,
`evidenceInheritanceRequalified`, `localNoncommercialRequalified`,
`sharedObligationRequalified`, `chainImplicationRequalified`,
`personalRevenueObligationRequalified`, `unknownDefaultRequalified`,
`restrictionDisclosureRequalified`, `publisherResponsibilityRequalified`,
`i033GrantRequalified`, `paidApiCalled`, `jobArchivalInvented`,
`quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`, and
`affiliateRevenueAggregated` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-personal-exception-scope/`.
ADR 0308.
