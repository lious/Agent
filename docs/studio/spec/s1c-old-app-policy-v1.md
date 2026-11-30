# s1c an old App that has not implemented the policy must be marked unsupported and must not be claimed as already executed by the current App DEV API v1 (Increment 4.28)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 5318d2dd1cffd2d350aee87bb02d639686e62a55 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「未实现策略的旧App标不支持，不能伪称当前App已执行」
is a distinct old-App policy-support bound, not a wrap of
Increment 4.10 `CrossAppRecheckAdmission`. Increment 4.10
officializes only that crossing apps must recheck authorization
against the target subject, region, and operation. It cannot
refuse treating an old App that has not implemented the policy
as supported, and it cannot refuse claiming that the current
App has already executed there. I-001 officializes only session
isolation. Increment 4.26 officializes only same-scope
PolicyRebaseReceipt reuse. Those bounds are not re-qualified
here.

This fills the missing component-interface contract for s1c
「审批/多App」 leftover 「未实现策略的旧App标不支持，不能伪称当前App已执行」.
Source: s1c row 「审批/多App」. Adjacent 「跨App不带密钥/预算批准」
is not officialized, because that would wrap ADR 0099
credentials-not-in-package or invent a secret-store or billing
runtime. Adjacent 「执行用目标App支持的同合同策略」 is not
separately officialized, because that would wrap Increment 4.10
rechecking against the target. This admission does not invent
an App Group runtime, a secret-store, a billing runtime, or a
`CommercialUseContext` evaluator. Declared flags are labels only.

This increment does not re-qualify Increment 4.27, Increment
4.26, Increment 4.25, Increment 4.24, Increment 4.23, Increment
3.35, Increment 4.22, Increment 4.17, Increment 4.13, Increment
4.21, Increment 4.20, Increment 4.11, Increment 4.18, Increment
4.14, Increment 4.19, Increment 4.15, Increment 4.16, Increment
4.10, Increment 3.32, Increment 3.41, I-058, I-053, I-001, or
I-033 「不代表许可grant」. 「也不是宣称所有Illustrious输出禁商用」,
「不能把warning当供应商鉴权」, Increment 4.26 PolicyRebaseReceipt,
「不代表手机性能已验证」, 「不把Wan2.6 API许可倒推其他权重」,
「面向用户的商业App托管与商业权重再分发授权不从此推导」,
「不能按系列名启用」, 「CosyVoice3不自动继承2的证据」,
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
authorize inventing an App Group runtime, a secret-store, a
billing runtime, a quote/apply path, a paid API, a
CommercialUseContext evaluator, a packing runtime, a training
runtime, a store-terms runtime, or a real-device qualification
runtime, downloading production weights, opening fund
reconciliation, or claiming real-device, paid-API, or
store-release acceptance.

`OldAppPolicyAdmission.admit()`:

- admits `oldAppPolicy` only when an old App that has not
  implemented the policy is marked unsupported, and the caller
  does not claim that the current App already executed there
  (`markedUnsupported` is true when `policyImplemented` is
  false, and `currentAppExecutionClaimed` stays false)
- an unknown kind is `OLD_APP_POLICY_KIND_UNKNOWN`
- an old App that has not implemented the policy and is not
  marked unsupported is `OLD_APP_POLICY_UNSUPPORTED`
- claiming that the current App already executed on the old App
  is `OLD_APP_MUST_NOT_CLAIM_CURRENT_APP_EXECUTED`

`crossAppRecheckRequalified`, `unknownOutputBanRequalified`,
`policyRebaseRequalified`, `licenseExecutionRequalified`,
`i001Requalified`, `i033GrantRequalified`, `paidApiCalled`,
`jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`,
`packingRuntimeInvented`, `billingRuntimeInvented`,
`commercialUseContextInvented`, `storeTermsRuntimeInvented`,
`storeReleaseClaimed`, `affiliateRevenueAggregated`,
`trainingRuntimeInvented`, `realDeviceClaimed`,
`realDeviceQualificationInvented`, `fundReconciliationOpened`,
and `appGroupRuntimeInvented` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-old-app-policy/`.
ADR 0312.
