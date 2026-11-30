# Increment 4.39 reviews

## Review 1 — plan binding
The first-check leftover 「不继承工具仓许可」 is already
complete under Increment 4.17 SharedObligationAdmission
(code and weights are separate itemized kinds, and each
must retain its own public license text, NOTICE,
modification notice, attribution, and AUP; admitting a
tool-repository license does not admit bundled third-party
UVR, BS-RoFormer, SCUNet, or ncnn components) and
Increment 4.23 PRIOR_VERSION_EVIDENCE_NOT_INHERITED.
Officializing “do not inherit the tool-repository license”
would only wrap those already-official itemized
code-versus-weights and non-inheritance bounds. The same
pattern was already recorded for SkyReels-V1
「仓库自有部分Apache不覆盖所有Hunyuan派生限制」 as a wrap
of Increment 4.17. Same-row
「UVR/BS-RoFormer第三方权重、SCUNet、ncnn各查」 is the same
itemized bound and is not taken. Previously officialized
leftovers from 4.10–4.38 are not officialized again.

The still-missing leftover is the s1c 审计/依赖 row
「肖像/声音/隐私撤销仍即时失效/阻断」. Same-row
「晚到/账单继续原流程」 is not officialized, because that
would wrap Increment 3.32 and I-033 late-cancel
settlement. 「不回写grantRef/verified」 is not officialized,
because that would wrap Increment 3.78 and I-033
「不代表许可grant」. Increment 3.32 officializes only that
a license-fact-only change must not cancel a running job,
drop candidates, or trigger a paid retry. Increment 4.32
officializes only that license-fact changes must not bump
independent consent epochs and must not re-block via a
legacy rightsEpoch. I-033 officializes only that a license
warning does not exempt fees, upload, or portrait consent.
Those bounds are not this consent-revocation interface:
a portrait, voice, or privacy revocation still takes
effect immediately and may block, and must not be deferred
because a license-fact-only change would not cancel a
running job. A privacy or consent-store runtime is not
invented. This leftover remains a missing
component-interface.

## Review 2 — acceptance gates
consentRevocationImmediacy is admitted only when a
portrait, voice, or privacy revocation is not deferred
(consentRevocationDeferred stays false). An unknown kind
is CONSENT_REVOCATION_KIND_UNKNOWN. Deferring a portrait,
voice, or privacy revocation is
CONSENT_REVOCATION_STILL_IMMEDIATE. user_version stays 9.
InversePatch kind stays restoreSnapshot.

## Review 3 — non-claims
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-001
「两App同asset字节但session不可互读」 is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 remainingAcceptance
is unchanged. I-006 and I-007 remainingAcceptance stay empty.
I-012 remainingAcceptance is unchanged. I-025 remainingAcceptance
stays exactly 「恢复最后durable编辑；导出通过I-024。」. I-010
stays partial after C.5; its remainingAcceptance prefix is
unchanged, and complete OpenType shaping, lossless arbitrary
ASS round-trip, real-device, or bit-identical GPU acceptance
is not claimed. I-055 and I-061 stay planned. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed
and are not re-qualified. I-014, I-024, I-026, I-040, I-042,
I-053, and I-054 stay partial. Counts stay 0/62/12/13. No paid
API, no billing runtime, no quote/apply, no fund
reconciliation, no job archival, no secret-store, no packing
runtime, no store-terms runtime, no revenue-aggregation
runtime, no training runtime, no typography runtime
(FreeType/HarfBuzz/FriBidi/GSUB/GPOS/ligatures/bidi/SDF/MSDF/
stroke/blur/shadows), no capability catalog runtime, no
second-account runtime, no alternate-endpoint runtime, no
auth-bypass runtime, no real-device qualification runtime,
and no CommercialUseContext evaluator. Store-release,
real-device, screen-reader, and real-inference acceptance
are not claimed. FoundationApp is not rewritten into a
four-zone product UI. Schema v10 and edit_proposals are not
merged. ADR 0229 is not reopened. Increment 4.38, Increment
4.37, Increment 4.36, Increment 4.35, Increment 4.34,
Increment 4.33, Increment 4.32, Increment 4.31, Increment
4.30, Increment 3.32, Increment 4.17, Increment 4.23, I-058,
I-033, I-010, and C.5 typography are not re-qualified.
Cross-device v1.6 is left intact; v1.7 and v1.8 are not
started.
「不继承工具仓许可」,
「不抹掉个人商业输出权」,
「商业/安全审核备案及完整条款须按目标地域/用途闭合」,
「逐帧LaMa不能冒充已实现时序补全」,
「本轮不扩展承诺其他V2/V3」,
「不是API订购合同」,
and already-landed sentences from Increments 4.10–4.38 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
