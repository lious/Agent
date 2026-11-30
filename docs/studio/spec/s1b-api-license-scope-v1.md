# s1b an API license for one model does not transfer to other weight packs DEV API v1 (Increment 4.25)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 733ad1f410fc8b688b7ec5db39fba1b5fd9b18d2 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「不把Wan2.6 API许可倒推其他权重」 is a
cross-weight license-scope bound, not a wrap of Increment 4.11
`A_DOES_NOT_IMPLY_SELF_HOSTING`. Increment 4.11 officializes
only that an admitted A (authorized third-party API) does not
imply self-hosting rights for that same admitted surface. This
leftover is that an API license for one model (for example
Wan2.6) must not be used to infer rights over other weight
packs (for example Wan2.2 official weights). 4.11 cannot refuse
transferring an API license across weight packs unless the
implied operation is specifically self-hosting of the same
surface. Increment 4.23 officializes only that prior-version
license evidence is not automatically inherited, not this
API-license transfer bound. Increment 4.21 officializes only
that one component being commercial does not make a chained
component commercial.

This fills the missing component-interface contract for s1b
「不把Wan2.6 API许可倒推其他权重」. Source: s1b Wan2.2 TI2V-5B,
I2V-A14B, T2V-A14B official row. Same-row 「不代表手机性能已验证」
is not officialized here, because that is a separate leftover
and officializing it in this slice would risk inventing a
real-device qualification runtime. Same-row 「也不替换现有Wan2.6适配器」
is a product-scope non-claim, not officialized as an admission.
This admission does not evaluate Wan2.6 or Wan2.2 licenses, and
does not invent a paid API or a `CommercialUseContext`
evaluator. Declared flags are labels only.

This increment does not re-qualify Increment 4.11, Increment
4.24, Increment 4.23, Increment 3.35, Increment 4.22, Increment
4.17, Increment 4.13, Increment 4.21, Increment 4.20, Increment
4.18, Increment 4.14, Increment 4.19, Increment 4.15, Increment
4.16, or I-033 「不代表许可grant」. 「面向用户的商业App托管与商业权重再分发授权不从此推导」,
「不能按系列名启用」, 「CosyVoice3不自动继承2的证据」,
「Kokoro权重Apache不覆盖eSpeak GPL」, 「本地不等于非商业」,
「OpenVoice可商用不使串接F5预训练变成可商用」,
「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」,
「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」,
「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-013 stays partial and is not marked
complete. Existing I-013 remainingAcceptance wording is not
silently rewritten. I-033 「真实资金对账仍未打开」 and
「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a CommercialUseContext evaluator, a billing
runtime, a paid API, a packing runtime, a training runtime, or
a store-terms runtime, downloading production weights, or
claiming real-device, paid-API, or store-release acceptance.

`ApiLicenseScopeAdmission.admit()`:

- admits `apiLicenseScope` only when the caller does not treat
  an API license for one model as authorizing other weight
  packs (`transferredToOtherWeights` stays false, even when
  `sourceHasApiLicense` is true)
- an unknown kind is `API_LICENSE_SCOPE_KIND_UNKNOWN`
- treating that API license as authorizing other weight packs
  is `API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS`

`operationImplicationRequalified`, `personalExceptionScopeRequalified`,
`evidenceInheritanceRequalified`, `licenseProvenanceRequalified`,
`localNoncommercialRequalified`, `sharedObligationRequalified`,
`subjectClassificationRequalified`, `chainImplicationRequalified`,
`personalRevenueObligationRequalified`, `unknownDefaultRequalified`,
`restrictionDisclosureRequalified`, `endUserExceptionRequalified`,
`publisherResponsibilityRequalified`, `i033GrantRequalified`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`,
`affiliateRevenueAggregated`, `trainingRuntimeInvented`, and
`realDeviceClaimed` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-api-license-scope/`.
ADR 0309.
