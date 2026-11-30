# s1a an unrecognized extension must be presented read-only on an old client DEV API v1 (Increment 4.31)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 6cd00f6765e2974e158178dfa72a51d4d768850e was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftovers 「不要求逐次上传凭证或额外风险勾选才能继续」
and 「默认不是隐性needsReview排队」 are already complete and are
not officialized or re-qualified here. The 1C
`allow_with_warning` default recorded in ADR 0001 already means
a license gap is a warning, not a block, wait, or hidden queue,
and the user may continue. I-058 `WARNING_IS_NOT_HARD_BLOCK`
already refuses treating a commercial-license warning as a hard
block. Requiring a credential upload or an extra risk checkbox
before continuing, or silently queueing the user into
needsReview, would convert that warning into a hard block or
wait. Officializing those sentences would only wrap that
warning-is-not-a-hard-block bound. Adjacent 「按钮仅因非许可硬门禁置灰，明确列独立原因」
is the same bound applied to button enablement and is also not
taken. Adjacent 「同时显示“许可：受限/缺证据”和“本项目：允许执行（有许可风险，非已获授权）”」
is not officialized, because that would wrap I-033
「不代表许可grant」 plus the 1C allow_with_warning display of
risk.

This fills the missing component-interface contract for s1a
comment leftover 「旧端未知时只读呈现」. Source: s1a comment
「Project2.0.0闭合根Schema不变；使用既有扩展/工件引用合同，旧端未知时只读呈现」.
Increment 4.28 officializes only that an old App that has not
implemented the license-execution policy must be marked
unsupported and must not be claimed as already executed by the
current App. That is a policy-implementation bound, not this
unknown-extension presentation bound. Adjacent
「不向additionalProperties:false对象塞新字段」 is not
officialized here, because that would wrap existing
additionalProperties:false schema validation. Adjacent
「授权私密证明不进入可移植工程包」 is not officialized, because
that would wrap ADR 0099. Project 2.0.0 root schema is not
changed. Schema v10 and `edit_proposals` are not merged.
Increment 4.30 workbench chrome and semantic-tree contracts are
left intact and are not re-qualified. FoundationApp is not
rewritten into a four-zone product UI. Declared flags are
labels only.

This increment does not re-qualify Increment 4.30, Increment
4.29, Increment 4.28, Increment 4.27, Increment 4.26, Increment
4.25, Increment 4.24, Increment 4.23, Increment 3.35, Increment
4.22, Increment 4.17, Increment 4.13, Increment 4.21, Increment
4.20, Increment 4.11, Increment 4.18, Increment 4.14, Increment
4.19, Increment 4.15, Increment 4.16, Increment 4.10, Increment
3.32, Increment 3.41, I-058, I-053, I-001, I-010, or I-033
「不代表许可grant」. 「不以缺证据另名硬阻断」,
「不因缺许可资料退回block」, 「用户源素材/肖像/voice不因本策略获共享权」,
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

`UnknownExtensionAdmission.admit()`:

- admits `unknownExtensionReadOnly` only when an unrecognized
  extension is not treated as writable (`readOnly` is true when
  `extensionRecognized` is false)
- an unknown kind is `UNKNOWN_EXTENSION_KIND_UNKNOWN`
- treating an unrecognized extension as writable is
  `UNKNOWN_EXTENSION_MUST_BE_READ_ONLY`

`userAssetSharingRequalified`, `oldAppPolicyRequalified`,
`licenseExecutionRequalified`, `releaseQualifierRequalified`,
`workbenchChromeRequalified`, `i033GrantRequalified`,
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
merged. Production FTS/RAG is not opened.

## Evidence

`docs/implementation/evidence/i013-unknown-extension-readonly/`.
ADR 0315.
