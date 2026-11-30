# s1b a leaderboard must not supplement license evidence DEV API v1 (Increment 4.34)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 48105318f895f8a81e8e0e63ebc9c7de01a1ca26 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「本地许可缺口不额外弹审批；费用/上传/发布等原审批不可被policy替代」
is already complete and is not officialized or re-qualified here.
「本地许可缺口不额外弹审批」 is already complete under the 4.31
first-check and the 1C `allow_with_warning` default: a license
gap is a warning, not a new approval dialog, wait, or hidden
queue. Opening an extra approval for a local license gap would
convert that warning into a gate. 「费用/上传/发布等原审批不可被policy替代」
is already complete under Increment 4.26 PolicyRebaseAdmission
(a license-policy rebase must not replace or alter a
same-scope fee, upload, or write-scope approval, and any
actual scope change still requires re-approval) and I-033
「费用/上传/肖像同意不能被许可warning豁免」 (a license warning
does not exempt those original gates). Officializing that
sentence would only wrap those bounds.

This fills the missing component-interface contract for s1b
Illustrious official-evidence-scope leftover 「不用排行榜补许可」.
Source: s1b footnote 「统一许可证据不全保unknown，不用排行榜补许可」.
「统一许可证据不全保unknown」 is already complete under the 1C
unknown-stays-unknown bound and the Increment 4.27 Illustrious
row, and is not officialized here. Increment 3.35
`MODEL_NAME_NOT_HASH` officializes only that a model name must
not replace a file hash. Increment 4.23 officializes only that
license evidence does not automatically inherit across models
or versions. Increment 4.27 officializes only that an unclosed
license chain does not authorize claiming that all outputs are
commercially forbidden. Those bounds are not this
leaderboard-is-not-license-evidence admission: a leaderboard
must not be used to fill in or supplement license evidence.
Declared flags are labels only.

This increment does not re-qualify Increment 4.33, Increment
4.32, Increment 4.31, Increment 4.30, Increment 4.29, Increment
4.28, Increment 4.27, Increment 4.26, Increment 4.25, Increment
4.24, Increment 4.23, Increment 3.35, Increment 4.22, Increment
4.17, Increment 4.13, Increment 4.21, Increment 4.20, Increment
4.11, Increment 4.18, Increment 4.14, Increment 4.19, Increment
4.15, Increment 4.16, Increment 4.10, Increment 3.32, Increment
3.41, Increment 4.08, I-058, I-053, I-001, I-010, C.5 typography,
ADR 0099, or I-033 「不代表许可grant」.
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
「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-013 stays partial and is not marked
complete. Existing I-013 remainingAcceptance wording is not
silently rewritten. I-010 stays partial after C.5; its
remainingAcceptance prefix is not rewritten, and complete
OpenType shaping, lossless arbitrary ASS round-trip,
real-device, or bit-identical GPU acceptance is not claimed.
I-055 and I-061 stay planned. I-033 「真实资金对账仍未打开」
and 「不代表许可grant」 stay listed.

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
store-release, complete OpenType-shaping, lossless arbitrary
ASS round-trip, or bit-identical GPU acceptance. Typography,
FreeType, HarfBuzz, FriBidi, GSUB/GPOS, ligatures, bidi,
SDF/MSDF, stroke, blur, and shadows are not implemented in
this slice. C.5 typography is left intact.

`LeaderboardLicenseAdmission.admit()`:

- admits `leaderboardLicenseEvidence` only when a leaderboard
  is not used to fill in or supplement license evidence
  (`licenseEvidenceFromLeaderboard` stays false)
- an unknown kind is `LEADERBOARD_LICENSE_KIND_UNKNOWN`
- using a leaderboard to supplement license evidence is
  `LEADERBOARD_MUST_NOT_SUPPLEMENT_LICENSE`

`unknownFailureRequalified`, `licenseFactsEpochRequalified`,
`unknownExtensionRequalified`, `policyRebaseRequalified`,
`unknownOutputBanRequalified`, `evidenceInheritanceRequalified`,
`licenseProvenanceRequalified`, `i033GrantRequalified`,
`i033ConsentExemptionRequalified`, `workbenchChromeRequalified`,
`typographyC5Requalified`, `paidApiCalled`,
`jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`,
`affiliateRevenueAggregated`, `trainingRuntimeInvented`,
`typographyRuntimeInvented`, `realDeviceClaimed`,
`realDeviceQualificationInvented`, `fundReconciliationOpened`,
`schemaV10Merged`, `editProposalsInvented`,
`foundationAppRewritten`, `i010Requalified`,
`completeOpenTypeShapingClaimed`, `losslessAssRoundTripClaimed`,
and `bitIdenticalGpuClaimed` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 and `edit_proposals` are not
merged. Production FTS/RAG is not opened. Cross-device v1.6
harnessPlanContinuation, v1.7, and v1.8 are not started or
modified.

## Evidence

`docs/implementation/evidence/i013-leaderboard-license/`.
ADR 0318.
