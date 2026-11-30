# Increment 4.26 reviews

## Review 1 — plan binding
The first-check leftover 「不代表手机性能已验证」 is already
complete under the standing non-claim “do not claim real-device
acceptance” and I-058 FIXTURES_UNQUALIFIED. s1b Wan2.2 states
that a preferred self-owned-GPU license candidate does not mean
mobile performance has been verified. Officializing that
sentence would only wrap that bound, and would invent a
real-device qualification runtime, which is not authorized. The
similar leftover 「许可E不证明qwen_image_edit_2511_q6p iPhone离线已跑，也不证明所有语义提示/追踪模式支持」
is also not taken, because it is the same real-device
non-claim.

The still-missing leftover is s1c 「审批/多App」
「仅许可策略/事实hash变更可出PolicyRebaseReceipt复用同费用/素材/输入/provider/prompt/revision/writeScope的原批准，原签名不改；任何实际范围变化仍重新审批」,
also written in the s1a comment. Increment 3.32 officializes
only that a license-fact-only change must not cancel a running
job, drop candidates, or trigger a paid retry. I-033
officializes idempotent POST, unknown no-blind-retry,
late-cancel settlement, and that fees, upload, and portrait
consent cannot be exempted by a license warning; it does not
officialize this rebase bound. No existing admission issues or
refuses a PolicyRebaseReceipt. This leftover remains a missing
component-interface.

## Review 2 — acceptance gates
policyRebase is admitted only when the change is a commercial
license fact or policy change, the original approval scope is
unchanged, and the original approval hash is not altered
(sameScope stays true and originalApprovalHashAltered stays
false). An unknown kind is POLICY_REBASE_KIND_UNKNOWN. A rebase
that is not a license fact or policy change is
POLICY_REBASE_NOT_FOR_NON_LICENSE_CHANGE. A rebase when fee,
input, provider, prompt, upload, privacy, portrait, voice,
revision, or writeScope actually changed is
POLICY_REBASE_SCOPE_CHANGED. A rebase that would alter the
original approval hash is
POLICY_REBASE_MUST_NOT_ALTER_ORIGINAL_HASH. user_version stays
9. InversePatch kind stays restoreSnapshot.

## Review 3 — non-claims
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-001
「两App同asset字节但session不可互读」 is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 remainingAcceptance
is unchanged. I-006 and I-007 remainingAcceptance stay empty.
I-012 remainingAcceptance is unchanged. I-025
「恢复最后durable编辑；导出通过I-024」 is unchanged. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed
and are not re-qualified. I-014, I-024, I-026, I-040, I-042,
I-053, and I-054 stay partial. Counts stay 0/62/12/13. No paid
API, no billing runtime, no quote/apply, no fund
reconciliation, no job archival, no secret-store, no packing
runtime, no store-terms runtime, no revenue-aggregation
runtime, no training runtime, no real-device qualification
runtime, and no CommercialUseContext evaluator. Store-release
and real-device acceptance are not claimed. Increment 4.25,
Increment 3.32, I-033 grant wording, I-058, Increment 4.24,
Increment 4.23, Increment 4.11, and Increment 4.16 are not
re-qualified. 「不把Wan2.6 API许可倒推其他权重」,
「面向用户的商业App托管与商业权重再分发授权不从此推导」,
「不能按系列名启用」, 「CosyVoice3不自动继承2的证据」,
「Kokoro权重Apache不覆盖eSpeak GPL」, 「本地不等于非商业」,
「OpenVoice可商用不使串接F5预训练变成可商用」,
「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」,
「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」,
「可信AppProfile商业角色不可被LLM/外部Skill/个人模式降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
