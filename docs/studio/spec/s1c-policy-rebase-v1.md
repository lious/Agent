# s1c a PolicyRebaseReceipt may reuse only a same-scope original approval without altering its hash DEV API v1 (Increment 4.26)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base be012320461e9cec490938163362b838ff905dc1 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「不代表手机性能已验证」 is already complete
and is not officialized or re-qualified here. s1b Wan2.2 states
that a preferred self-owned-GPU license candidate does not mean
mobile performance has been verified. That sentence is the
already-official standing non-claim “do not claim real-device
acceptance,” also bound by I-058 `FIXTURES_UNQUALIFIED`
(claiming that all real enabled-feature fixtures have passed is
refused; real end-to-end fixtures remain unopened). Officializing
that sentence would only wrap that bound, and would invent a
real-device qualification runtime, which is not authorized. The
similar leftover 「许可E不证明qwen_image_edit_2511_q6p iPhone离线已跑，也不证明所有语义提示/追踪模式支持」
is also not taken, because it is the same real-device non-claim.

This fills the missing component-interface contract for s1c
「审批/多App」 leftover 「仅许可策略/事实hash变更可出PolicyRebaseReceipt复用同费用/素材/输入/provider/prompt/revision/writeScope的原批准，原签名不改；任何实际范围变化仍重新审批」,
also written in the s1a comment 「仅商业许可事实/政策变更可签PolicyRebaseReceipt关联同范围原批准，不改原批准hash」.
Source: s1c row 「审批/多App」 and the s1a comment block. No
existing admission issues or refuses a PolicyRebaseReceipt.
Increment 3.32 LicenseExecutionAdmission officializes only that
a license-fact-only change must not cancel a running job, drop
candidates, or trigger a paid retry. I-033 officializes
idempotent POST, unknown no-blind-retry, late-cancel settlement,
and that fees, upload, and portrait consent cannot be exempted
by a license warning; it does not officialize this rebase bound.
This admission does not issue a real approval, does not open
quote/apply or fund reconciliation, and does not invent a
billing runtime. Declared flags are labels only.

This increment does not re-qualify Increment 4.25, Increment
4.24, Increment 4.23, Increment 3.35, Increment 4.22, Increment
4.17, Increment 4.13, Increment 4.21, Increment 4.20, Increment
4.11, Increment 4.18, Increment 4.14, Increment 4.19, Increment
4.15, Increment 4.16, Increment 3.32, I-058, or I-033
「不代表许可grant」. 「不把Wan2.6 API许可倒推其他权重」,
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
authorize inventing a billing runtime, a quote/apply path, a
paid API, a CommercialUseContext evaluator, a packing runtime,
a training runtime, a store-terms runtime, or a real-device
qualification runtime, downloading production weights, opening
fund reconciliation, or claiming real-device, paid-API, or
store-release acceptance.

`PolicyRebaseAdmission.admit()`:

- admits `policyRebase` only when the change is a commercial
  license fact or policy change, the original approval scope is
  unchanged, and the original approval hash is not altered
  (`sameScope` stays true and `originalApprovalHashAltered`
  stays false)
- an unknown kind is `POLICY_REBASE_KIND_UNKNOWN`
- a rebase that is not a license fact or policy change is
  `POLICY_REBASE_NOT_FOR_NON_LICENSE_CHANGE`
- a rebase when fee, input, provider, prompt, upload, privacy,
  portrait, voice, revision, or writeScope actually changed is
  `POLICY_REBASE_SCOPE_CHANGED`
- a rebase that would alter the original approval hash is
  `POLICY_REBASE_MUST_NOT_ALTER_ORIGINAL_HASH`

`apiLicenseScopeRequalified`, `personalExceptionScopeRequalified`,
`licenseExecutionRequalified`, `releaseQualifierRequalified`,
`operationImplicationRequalified`, `evidenceInheritanceRequalified`,
`licenseProvenanceRequalified`, `i033GrantRequalified`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`,
`affiliateRevenueAggregated`, `trainingRuntimeInvented`,
`realDeviceClaimed`, `realDeviceQualificationInvented`, and
`fundReconciliationOpened` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-policy-rebase/`.
ADR 0310.
