# Increment 4.32 reviews

## Review 1 — plan binding
The first-check leftover 「不向additionalProperties:false对象塞新字段」
is already complete under existing project and signed-import
additionalProperties:false schema validation. Project schemas
already set additionalProperties to false, and signed-import
schema_check.dart already refuses an extra field on such an
object as SCHEMA / extraField. Officializing that sentence would
only wrap that validation. Adjacent
「授权私密证明不进入可移植工程包」 is already complete under
ADR 0099 and the Increment 4.08 package-public-license-info
contract. Officializing it would only wrap ADR 0099, and a
packing or secret-store runtime is not invented.
「不要求逐次上传凭证或额外风险勾选才能继续」,
「默认不是隐性needsReview排队」, 「旧端未知时只读呈现」,
「不以缺证据另名硬阻断」, 「不因缺许可资料退回block」, and
「用户源素材/肖像/voice不因本策略获共享权」 are not
officialized again.

The still-missing leftover is the s1c comment
「licenseFactsVersion独立于privacy/portrait/voice/sourceConsentEpoch；仅商业许可变化不提升后者」
together with the immediately following
「旧混合rightsEpoch必须按reason分类迁移，不能让商业许可warning通过旧epoch路径重新阻断」.
Increment 3.32 officializes only that a license-fact-only change
must not cancel a running job, drop candidates, or trigger a
paid retry, and must not auto-switch models or relabel HTTP 403.
Increment 4.26 officializes only PolicyRebaseReceipt reuse of a
same-scope approval. I-058 WARNING_IS_NOT_HARD_BLOCK officializes
only that a commercial-license warning is not a hard I-058
release block. I-033 officializes only that fees, upload, and
portrait consent cannot be exempted by a license warning. Those
bounds are not this epoch-isolation interface: licenseFactsVersion
stays independent of privacy, portrait, voice, and sourceConsent
epochs; a license-fact-only change must not bump those epochs; a
legacy mixed rightsEpoch must be migrated by reason category;
and a commercial-license warning must not re-block through that
old epoch path. Adjacent
「Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow」
is not officialized here. This leftover remains a missing
component-interface.

## Review 2 — acceptance gates
licenseFactsEpochIsolation is admitted only when a
license-fact-only change does not bump privacy, portrait, voice,
or sourceConsent epochs, and a license warning is not allowed to
re-block through a legacy mixed rightsEpoch
(licenseFactsVersionIndependent stays true). An unknown kind is
LICENSE_FACTS_EPOCH_KIND_UNKNOWN. Bumping an independent epoch
because license facts changed is
LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS. Re-blocking a
license warning through a legacy mixed rightsEpoch is
LICENSE_WARNING_MUST_NOT_REBLOCK_VIA_LEGACY_RIGHTS_EPOCH.
user_version stays 9. InversePatch kind stays restoreSnapshot.

## Review 3 — non-claims
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-001
「两App同asset字节但session不可互读」 is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 remainingAcceptance
is unchanged. I-006 and I-007 remainingAcceptance stay empty.
I-012 remainingAcceptance is unchanged. I-025 remainingAcceptance
stays exactly 「恢复最后durable编辑；导出通过I-024。」. I-010
stays partial; its remainingAcceptance prefix is unchanged, and
complete OpenType shaping is not claimed. I-055 and I-061 stay
planned. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」
stay listed and are not re-qualified. I-014, I-024, I-026,
I-040, I-042, I-053, and I-054 stay partial. Counts stay
0/62/12/13. No paid API, no billing runtime, no quote/apply,
no fund reconciliation, no job archival, no secret-store, no
packing runtime, no store-terms runtime, no revenue-aggregation
runtime, no training runtime, no typography runtime
(FreeType/HarfBuzz/GSUB/GPOS/ligatures/bidi/SDF/MSDF/stroke/
blur/shadows), no real-device qualification runtime, and no
CommercialUseContext evaluator. Store-release, real-device,
screen-reader, and real-inference acceptance are not claimed.
FoundationApp is not rewritten into a four-zone product UI.
Schema v10 and edit_proposals are not merged. ADR 0229 is not
reopened. ADR 0099 is not re-qualified. Increment 4.31,
Increment 4.30, Increment 4.29, Increment 4.28, Increment 3.32,
Increment 4.26, I-058, I-033 grant wording, and I-010 are not
re-qualified. Cross-device v1.6 is left intact; v1.7 and v1.8
are not started. 「不向additionalProperties:false对象塞新字段」,
「授权私密证明不进入可移植工程包」,
「不要求逐次上传凭证或额外风险勾选才能继续」,
「默认不是隐性needsReview排队」, 「旧端未知时只读呈现」,
「不以缺证据另名硬阻断」, 「不因缺许可资料退回block」,
「用户源素材/肖像/voice不因本策略获共享权」,
「未实现策略的旧App标不支持，不能伪称当前App已执行」,
「也不是宣称所有Illustrious输出禁商用」, 「不能把warning当供应商鉴权」,
Increment 4.26 PolicyRebaseReceipt, 「不代表手机性能已验证」,
「不把Wan2.6 API许可倒推其他权重」,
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
