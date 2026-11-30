# Increment 4.33 reviews

## Review 1 — plan binding
The first-check leftover
「Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow」
is already complete under ADR 0001 (the 1C allow_with_warning
default is not extended to privacy, budget, or permission
gates), s1a 「能力/安全/隐私/预算等独立门禁仍生效」, and the
s1c evaluation rule that any non-license deny stays block. A
license gap becomes allow_with_warning only when the other
gates have passed. Flipping a mixed legacy license+capability
block wholesale to allow, or converting the capability half
to a warning, would extend allow_with_warning to a capability
gate. Officializing that sentence would only wrap that
already-official independent-non-license-gate bound. Adjacent
「旧LicenseDecision.block不能直接喂Run.failed：先按注册reason.category拆分」
and 「MODEL_ABI_UNVERIFIED / VOICE_RIGHTS_REVOKED / HTTP403等仍独立hard」
are the same bound and are not taken. HTTP 403 relabel remains
Increment 3.32 HTTP_403_NOT_LICENSE_WARNING and is not
re-qualified. Previously officialized leftovers from 4.10–4.32
are not officialized again.

The still-missing leftover is the s1c comment
「Unknown非许可失败不得按名字猜为licenseGap；保留原因并正确分类」.
Increment 3.32 officializes only that a known HTTP 403 must
not be relabeled as a license warning and retried. That
known-code relabel bound is not this unknown-failure
classification bound: an unclassified non-license failure
must not be guessed as a licenseGap from its name, and the
original reason must be retained and classified correctly.
Adjacent 「本地许可缺口不额外弹审批；费用/上传/发布等原审批不可被policy替代」
and 「无效文件/hash、坏签名、未知算子仍独立拒绝；不可用placeholder绕结构/完整性验证」
are not officialized here. This leftover remains a missing
component-interface.

## Review 2 — acceptance gates
unknownFailureClassification is admitted only when an unknown
non-license failure is not guessed as a licenseGap by name and
the original reason is retained (classifiedAsLicenseGap stays
false, reasonRetained stays true). An unknown kind is
UNKNOWN_FAILURE_KIND_UNKNOWN. Guessing an unknown non-license
failure as a licenseGap by name is
UNKNOWN_NON_LICENSE_FAILURE_MUST_NOT_BE_GUESSED_AS_LICENSE_GAP.
Dropping the original failure reason is
UNKNOWN_FAILURE_REASON_MUST_BE_RETAINED. user_version stays 9.
InversePatch kind stays restoreSnapshot.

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
reopened. Increment 4.32, Increment 4.31, Increment 4.30,
Increment 3.32 HTTP_403_NOT_LICENSE_WARNING, I-058, I-033 grant
wording, and I-010 are not re-qualified. Cross-device v1.6 is
left intact; v1.7 and v1.8 are not started.
「Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow」,
「不向additionalProperties:false对象塞新字段」,
「授权私密证明不进入可移植工程包」,
「licenseFactsVersion独立于privacy/portrait/voice/sourceConsentEpoch；仅商业许可变化不提升后者」,
「旧混合rightsEpoch必须按reason分类迁移，不能让商业许可warning通过旧epoch路径重新阻断」,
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
