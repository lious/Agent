# s1b official variants are not capability-interchangeable DEV API v1 (Increment 4.35)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 2838a080d0ad89b3442fb9705e18b1b38016a394 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「无效文件/hash、坏签名、未知算子仍独立拒绝；不可用placeholder绕结构/完整性验证」
is already complete and is not officialized or re-qualified here.
「无效文件/hash、坏签名、未知算子仍独立拒绝」 is already complete under
s1c 「不覆盖」 (模型签名/hash完整性, 安全, and Schema结构 still
wait/block), existing `MODEL_PACK_BAD_SIGNATURE` and
`INVALID_HASH`, and Increment 3.78 `UNTRUSTED_MODEL_PACK_FORMAT`
(untrusted pickle / YAML `!new` / `trust_remote_code` stay a
hard security gate). Treating those failures as a license
warning would extend `allow_with_warning` to integrity and
structure gates. 「不可用placeholder绕结构/完整性验证」 is already
complete under Increment 3.23 `PLACEHOLDER_ORIGINAL_FORBIDDEN`
(a placeholder must not replace a failed original) and the
same s1c 「不覆盖」 rule that structure and integrity gates must
not be bypassed. Officializing that sentence would only wrap
those bounds.

This fills the missing component-interface contract for s1b
ACE-Step 1.5 leftover 「变体能力不同」. Source: s1b row
「ACE-Step 1.5 official base/sft/turbo」
「变体能力不同，官方自托管API不等于可购买公共SaaS。输入音乐/声线授权另检。」
Same-row 「官方自托管API不等于可购买公共SaaS」 is not
officialized, because that would invent a paid API. Same-row
「输入音乐/声线授权另检」 is not officialized, because that
would wrap Increment 4.17 SharedObligationAdmission.
Increment 3.35 `MODEL_NAME_NOT_HASH` officializes only that a
model name must not replace a file hash. Increment 4.23
officializes only that license evidence does not automatically
inherit across models or versions. Increment 4.25 officializes
only that an API license does not transfer to other weights.
Those bounds are not this variant-capability admission:
official variants, including ACE-Step 1.5 official base, sft,
and turbo, must not be treated as having interchangeable
capabilities. A capability catalog runtime is not invented.
Declared flags are labels only.

This increment does not re-qualify Increment 4.34, Increment
4.33, Increment 4.32, Increment 4.31, Increment 4.30, Increment
4.29, Increment 4.28, Increment 4.27, Increment 4.26, Increment
4.25, Increment 4.24, Increment 4.23, Increment 3.35, Increment
4.22, Increment 4.17, Increment 4.13, Increment 4.21, Increment
4.20, Increment 4.11, Increment 4.18, Increment 4.14, Increment
4.19, Increment 4.15, Increment 4.16, Increment 4.10, Increment
3.32, Increment 3.41, Increment 3.78, Increment 3.23, Increment
4.08, I-058, I-053, I-001, I-010, C.5 typography, ADR 0099, or
I-033 「不代表许可grant」.
「无效文件/hash、坏签名、未知算子仍独立拒绝；不可用placeholder绕结构/完整性验证」,
「不用排行榜补许可」,
「本地许可缺口不额外弹审批；费用/上传/发布等原审批不可被policy替代」,
「Unknown非许可失败不得按名字猜为licenseGap；保留原因并正确分类」,
「Legacy block混合license+capability时，许可转warning、capability保block，不能整条翻allow」,
and already-landed sentences from Increments 4.10–4.34 are not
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
store-terms runtime, a capability catalog runtime, or a
real-device qualification runtime, merging schema v10 or
`edit_proposals`, rewriting FoundationApp, downloading
production weights, opening fund reconciliation, or claiming
real-device, paid-API, real-inference, screen-reader,
store-release, complete OpenType-shaping, lossless arbitrary
ASS round-trip, or bit-identical GPU acceptance. Typography,
FreeType, HarfBuzz, FriBidi, GSUB/GPOS, ligatures, bidi,
SDF/MSDF, stroke, blur, and shadows are not implemented in
this slice. C.5 typography is left intact.

`VariantCapabilityAdmission.admit()`:

- admits `variantCapabilityIsolation` only when official
  variants are not treated as having interchangeable
  capabilities (`variantsInterchangeable` stays false)
- an unknown kind is `VARIANT_CAPABILITY_KIND_UNKNOWN`
- treating official variants as capability-interchangeable is
  `VARIANT_CAPABILITIES_NOT_INTERCHANGEABLE`

`leaderboardLicenseRequalified`, `unknownFailureRequalified`,
`licenseFactsEpochRequalified`, `unknownExtensionRequalified`,
`evidenceInheritanceRequalified`, `licenseProvenanceRequalified`,
`originalPlaceholderRequalified`, `modelPackIntegrityRequalified`,
`i033GrantRequalified`, `workbenchChromeRequalified`,
`typographyC5Requalified`, `paidApiCalled`,
`jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`,
`affiliateRevenueAggregated`, `trainingRuntimeInvented`,
`typographyRuntimeInvented`, `capabilityCatalogInvented`,
`realDeviceClaimed`, `realDeviceQualificationInvented`,
`fundReconciliationOpened`, `schemaV10Merged`,
`editProposalsInvented`, `foundationAppRewritten`,
`i010Requalified`, `completeOpenTypeShapingClaimed`,
`losslessAssRoundTripClaimed`, and `bitIdenticalGpuClaimed`
stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 and `edit_proposals` are not
merged. Production FTS/RAG is not opened. Cross-device v1.6
harnessPlanContinuation, v1.7, and v1.8 are not started or
modified.

## Evidence

`docs/implementation/evidence/i013-variant-capability/`.
ADR 0319.
