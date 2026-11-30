# s1c licenseFactsVersion is independent of consent epochs DEV API v1 (Increment 4.32)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base e7f44e3200e5e2cb15c0e223268d5c8c5f19d554 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「不向additionalProperties:false对象塞新字段」
is already complete and is not officialized or re-qualified here.
Existing project schemas set `additionalProperties: false`, and
signed-import `packages/studio_assets/lib/craft/signed_import/schema_check.dart`
already refuses an extra field on such an object as `SCHEMA` /
`extraField`. Officializing that sentence would only wrap that
validation. Adjacent 「授权私密证明不进入可移植工程包」 is already
complete under ADR 0099 and the Increment 4.08
package-public-license-info contract (together with Increments
1.92 / 2.53 / 3.22 / 3.24), and is not officialized; officializing
it would only wrap ADR 0099, and a packing or secret-store runtime
is not invented.

This fills the missing component-interface contract for s1c
comment leftover 「licenseFactsVersion独立于privacy/portrait/voice/sourceConsentEpoch；仅商业许可变化不提升后者」
and the immediately following 「旧混合rightsEpoch必须按reason分类迁移，不能让商业许可warning通过旧epoch路径重新阻断」.
Source: s1c comments on license-execution schema data. Increment
3.32 officializes only that a license-fact-only change must not
cancel a running job, drop candidates, or trigger a paid retry,
and must not auto-switch models or relabel HTTP 403 as a license
warning. Increment 4.26 officializes only PolicyRebaseReceipt
reuse of a same-scope approval. I-058 `WARNING_IS_NOT_HARD_BLOCK`
officializes only that a commercial-license warning is not a
hard I-058 release block. I-033 officializes only that fees,
upload, and portrait consent cannot be exempted by a license
warning. Those bounds are not this epoch-isolation admission:
`licenseFactsVersion` stays independent of privacy, portrait,
voice, and sourceConsent epochs, a license-fact-only change must
not bump those epochs, a legacy mixed `rightsEpoch` must be
migrated by reason category, and a commercial-license warning
must not re-block through that old epoch path. Adjacent
「Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow」
is not officialized here. Declared flags are labels only.

This increment does not re-qualify Increment 4.31, Increment 4.30,
Increment 4.29, Increment 4.28, Increment 4.27, Increment 4.26,
Increment 4.25, Increment 4.24, Increment 4.23, Increment 3.35,
Increment 4.22, Increment 4.17, Increment 4.13, Increment 4.21,
Increment 4.20, Increment 4.11, Increment 4.18, Increment 4.14,
Increment 4.19, Increment 4.15, Increment 4.16, Increment 4.10,
Increment 3.32, Increment 3.41, Increment 4.08, I-058, I-053,
I-001, I-010, ADR 0099, or I-033 「不代表许可grant」.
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

`LicenseFactsEpochAdmission.admit()`:

- admits `licenseFactsEpochIsolation` only when a
  license-fact-only change does not bump privacy, portrait,
  voice, or sourceConsent epochs, and a license warning is not
  allowed to re-block through a legacy mixed rightsEpoch
  (`licenseFactsVersionIndependent` stays true)
- an unknown kind is `LICENSE_FACTS_EPOCH_KIND_UNKNOWN`
- bumping an independent epoch because license facts changed is
  `LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS`
- re-blocking a license warning through a legacy mixed
  rightsEpoch is
  `LICENSE_WARNING_MUST_NOT_REBLOCK_VIA_LEGACY_RIGHTS_EPOCH`

`unknownExtensionRequalified`, `userAssetSharingRequalified`,
`oldAppPolicyRequalified`, `licenseExecutionRequalified`,
`releaseQualifierRequalified`, `workbenchChromeRequalified`,
`policyRebaseRequalified`, `i033GrantRequalified`,
`i033ConsentExemptionRequalified`, `paidApiCalled`,
`jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`,
`affiliateRevenueAggregated`, `trainingRuntimeInvented`,
`typographyRuntimeInvented`, `realDeviceClaimed`,
`realDeviceQualificationInvented`, `fundReconciliationOpened`,
`schemaV10Merged`, `editProposalsInvented`,
`foundationAppRewritten`, `i010Requalified`,
`additionalPropertiesBoundRequalified`, and `adr0099Requalified`
stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 and `edit_proposals` are not
merged. Production FTS/RAG is not opened. Cross-device v1.6
harnessPlanContinuation, v1.7, and v1.8 are not started or
modified.

## Evidence

`docs/implementation/evidence/i013-license-facts-epoch/`.
ADR 0316.
