# Increment 4.34 reviews

## Review 1 — plan binding
The first-check leftover
「本地许可缺口不额外弹审批；费用/上传/发布等原审批不可被policy替代」
is already complete under the 4.31 first-check and the 1C
allow_with_warning default (a license gap must not open an
extra approval dialog), Increment 4.26 PolicyRebaseAdmission
(a license-policy rebase must not replace or alter a
same-scope fee, upload, or write-scope approval), and I-033
「费用/上传/肖像同意不能被许可warning豁免」. Opening an extra
approval for a local license gap would convert that warning
into a gate. Letting the license policy stand in for fee,
upload, or publish approvals would exempt or replace those
original gates. Officializing that sentence would only wrap
those bounds. Previously officialized leftovers from 4.10–4.33
are not officialized again.

The still-missing leftover is the s1b Illustrious official
evidence-scope footnote 「不用排行榜补许可」. Adjacent
「统一许可证据不全保unknown」 is already complete under the 1C
unknown-stays-unknown bound and the Increment 4.27 Illustrious
row, and is not officialized. Increment 3.35 MODEL_NAME_NOT_HASH
officializes only that a model name must not replace a file
hash. Increment 4.23 officializes only that license evidence
does not automatically inherit across models or versions.
Increment 4.27 officializes only that an unclosed license chain
does not authorize claiming that all outputs are commercially
forbidden. Those bounds are not this
leaderboard-is-not-license-evidence interface: a leaderboard
must not be used to fill in or supplement license evidence.
This leftover remains a missing component-interface.

## Review 2 — acceptance gates
leaderboardLicenseEvidence is admitted only when a leaderboard
is not used to fill in or supplement license evidence
(licenseEvidenceFromLeaderboard stays false). An unknown kind
is LEADERBOARD_LICENSE_KIND_UNKNOWN. Using a leaderboard to
supplement license evidence is
LEADERBOARD_MUST_NOT_SUPPLEMENT_LICENSE. user_version stays 9.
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
stroke/blur/shadows), no real-device qualification runtime,
and no CommercialUseContext evaluator. Store-release,
real-device, screen-reader, and real-inference acceptance are
not claimed. FoundationApp is not rewritten into a four-zone
product UI. Schema v10 and edit_proposals are not merged.
ADR 0229 is not reopened. Increment 4.33, Increment 4.32,
Increment 4.31, Increment 4.30, Increment 4.27, Increment
4.23, Increment 3.35, Increment 4.26, I-058, I-033, I-010,
and C.5 typography are not re-qualified. Cross-device v1.6
is left intact; v1.7 and v1.8 are not started.
「本地许可缺口不额外弹审批；费用/上传/发布等原审批不可被policy替代」,
「Unknown非许可失败不得按名字猜为licenseGap；保留原因并正确分类」,
「Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow」,
「licenseFactsVersion独立于privacy/portrait/voice/sourceConsentEpoch；仅商业许可变化不提升后者」,
「旧混合rightsEpoch必须按reason分类迁移，不能让商业许可warning通过旧epoch路径重新阻断」,
「不向additionalProperties:false对象塞新字段」,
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
