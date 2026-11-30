# s1c an unknown non-license failure must not be guessed as a licenseGap by name DEV API v1 (Increment 4.33)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 6ff2eb302283abbedd75ffaaffb404d369041433 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow」
is already complete and is not officialized or re-qualified here.
ADR 0001 already records that the 1C `allow_with_warning` default is
not extended to privacy, budget, or permission gates. s1a already
states 「能力/安全/隐私/预算等独立门禁仍生效」. The s1c evaluation
rule already states that any non-license gate in `deny` stays
`block`, and a license gap becomes `allow_with_warning` only when
the other gates have passed. Increment 3.32 officializes only
auto-switch, HTTP 403 relabel, job cancel, candidate drop, and
paid-retry bounds, and does not re-state that independent-gate
default as a new default. Flipping a mixed legacy license+capability
block wholesale to `allow`, or converting the capability half to a
warning, would extend `allow_with_warning` to a capability gate.
Officializing that sentence would only wrap that already-official
independent-non-license-gate bound. Adjacent
「旧LicenseDecision.block不能直接喂Run.failed：先按注册reason.category拆分」
and 「MODEL_ABI_UNVERIFIED / VOICE_RIGHTS_REVOKED / HTTP403等仍独立hard」
are the same bound and are not taken. HTTP 403 relabel remains
Increment 3.32 `HTTP_403_NOT_LICENSE_WARNING` and is not
re-qualified.

This fills the missing component-interface contract for s1c
comment leftover 「Unknown非许可失败不得按名字猜为licenseGap；保留原因并正确分类」.
Source: s1c comments on license-fact assessment. Increment 3.32
officializes only that a known HTTP 403 must not be relabeled as
a license warning and retried. That known-code relabel bound is
not this unknown-failure classification bound: an unclassified
non-license failure must not be guessed as a `licenseGap` from
its name, and the original reason must be retained and classified
correctly. Adjacent 「本地许可缺口不额外弹审批；费用/上传/发布等原审批不可被policy替代」
and 「无效文件/hash、坏签名、未知算子仍独立拒绝；不可用placeholder绕结构/完整性验证」
are not officialized here. Declared flags are labels only.

This increment does not re-qualify Increment 4.32, Increment 4.31,
Increment 4.30, Increment 4.29, Increment 4.28, Increment 4.27,
Increment 4.26, Increment 4.25, Increment 4.24, Increment 4.23,
Increment 3.35, Increment 4.22, Increment 4.17, Increment 4.13,
Increment 4.21, Increment 4.20, Increment 4.11, Increment 4.18,
Increment 4.14, Increment 4.19, Increment 4.15, Increment 4.16,
Increment 4.10, Increment 3.32, Increment 3.41, Increment 4.08,
I-058, I-053, I-001, I-010, ADR 0099, or I-033 「不代表许可grant」.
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
「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-013 stays partial and is not marked
complete. Existing I-013 remainingAcceptance wording is not
silently rewritten. I-010 stays partial; its remainingAcceptance
prefix is not rewritten, and complete OpenType shaping is not
claimed. I-055 and I-061 stay planned. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a typography runtime, a packing runtime, a
secret-store, a billing runtime, a quote/apply path, a paid
API, a CommercialUseContext evaluator, a training runtime, a
store-terms runtime, or a real-device qualification runtime,
merging schema v10 or `edit_proposals`, rewriting FoundationApp,
downloading production weights, opening fund reconciliation, or
claiming real-device, paid-API, real-inference, screen-reader,
or store-release acceptance. Typography, FreeType, HarfBuzz,
GSUB/GPOS, ligatures, bidi, SDF/MSDF, stroke, blur, and shadows
are not implemented in this slice.

`UnknownFailureAdmission.admit()`:

- admits `unknownFailureClassification` only when an unknown
  non-license failure is not guessed as a `licenseGap` by name
  and the original reason is retained (`classifiedAsLicenseGap`
  stays false, `reasonRetained` stays true)
- an unknown kind is `UNKNOWN_FAILURE_KIND_UNKNOWN`
- guessing an unknown non-license failure as a `licenseGap` by
  name is
  `UNKNOWN_NON_LICENSE_FAILURE_MUST_NOT_BE_GUESSED_AS_LICENSE_GAP`
- dropping the original failure reason is
  `UNKNOWN_FAILURE_REASON_MUST_BE_RETAINED`

`licenseFactsEpochRequalified`, `unknownExtensionRequalified`,
`userAssetSharingRequalified`, `oldAppPolicyRequalified`,
`licenseExecutionRequalified`, `releaseQualifierRequalified`,
`workbenchChromeRequalified`, `policyRebaseRequalified`,
`i033GrantRequalified`, `independentGateBoundRequalified`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`,
`affiliateRevenueAggregated`, `trainingRuntimeInvented`,
`typographyRuntimeInvented`, `realDeviceClaimed`,
`realDeviceQualificationInvented`, `fundReconciliationOpened`,
`schemaV10Merged`, `editProposalsInvented`,
`foundationAppRewritten`, and `i010Requalified` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 and `edit_proposals` are not
merged. Production FTS/RAG is not opened. Cross-device v1.6
harnessPlanContinuation, v1.7, and v1.8 are not started or
modified.

## Evidence

`docs/implementation/evidence/i013-unknown-failure-classification/`.
ADR 0317.
