# Increment 4.37 reviews

## Review 1 — plan binding
The first-check leftover 「本轮不扩展承诺其他V2/V3」 is already
complete under Increment 4.23 PRIOR_VERSION_EVIDENCE_NOT_INHERITED
(a prior version's license evidence does not automatically
cover a later or derived version), Increment 4.25
API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS (an API
license must not be transferred to other weight packs),
and Increment 3.35 MODEL_NAME_NOT_HASH / the Increment
4.24 wrap of 「不能按系列名启用」 (enabling by series name
is using a model name in place of a file hash).
Officializing “this round does not extend the commitment
to other V2/V3 variants” would only wrap those already-
official “evidence, license, and series-name commitments
do not transfer to other versions or weights” bounds.
Same SkyReels-V2-row 「Skywork Community非系列统一Apache」
and 「具体权重依赖未冻结」 are the same 3.35 bound and are
not taken. Previously officialized leftovers from
4.10–4.36 are not officialized again.

The still-missing leftover is the s1b ProPainter /
E2FGVI官方 / AnimeGANv2受限配置 row
「逐帧LaMa不能冒充已实现时序补全」. Same-row
「API授权事实另评」 is not officialized, because that would
invent a paid API or vendor-offer verification runtime.
Same-row 「供应商真实拒绝/鉴权失败或接口能力不存在仍不可执行」
is not officialized, because that would wrap s1c 「不覆盖」
and the Increment 4.36 first-check. 「可凭另授商业许可按范围重评」
is not officialized, because that would invent a paid-
licensing path or wrap Increment 4.23. Increment 4.35
officializes only that official variants of the same
product are not capability-interchangeable. I-058
FIXTURES_UNQUALIFIED officializes only that fixtures do
not qualify unverified capabilities. Those bounds are
not this technique-substitution interface: per-frame
LaMa must not be passed off as already-implemented
temporal inpainting, including ProPainter or E2FGVI
temporal completion. A capability catalog runtime is
not invented. This leftover remains a missing
component-interface.

## Review 2 — acceptance gates
lamaTemporalIsolation is admitted only when per-frame
LaMa is not treated as already-implemented temporal
inpainting (frameLamaIsTemporalInpainting stays false).
An unknown kind is LAMA_TEMPORAL_KIND_UNKNOWN. Treating
per-frame LaMa as already-implemented temporal
inpainting is FRAME_LAMA_NOT_TEMPORAL_INPAINTING.
user_version stays 9. InversePatch kind stays
restoreSnapshot.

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
merged. ADR 0229 is not reopened. Increment 4.36, Increment
4.35, Increment 4.34, Increment 4.33, Increment 4.32,
Increment 4.31, Increment 4.30, Increment 4.25, Increment
4.23, Increment 3.35, I-058, I-033, I-010, and C.5 typography
are not re-qualified. Cross-device v1.6 is left intact; v1.7
and v1.8 are not started.
「本轮不扩展承诺其他V2/V3」,
「不是API订购合同」,
「provider因许可拒绝的事实仍providerRefusal，不绕其鉴权/另接口/另一账号」,
「变体能力不同」,
「无效文件/hash、坏签名、未知算子仍独立拒绝；不可用placeholder绕结构/完整性验证」,
「不用排行榜补许可」,
and already-landed sentences from Increments 4.10–4.36 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
