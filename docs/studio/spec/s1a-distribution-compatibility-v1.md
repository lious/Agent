# s1a D/R must declare store-terms, link/source-obligation, and weight-redistribution compatibility checks DEV API v1 (Increment 4.16)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base b467ff899eb0b3f23f986ef72d3e26e08fc59d63 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「不因有API就推断获得自托管权利」 is already
complete and is not officialized or re-qualified here. Increment
4.11 `OperationImplicationAdmission` already refuses treating an
admitted A (authorized third-party API) as also authorizing
self-hosting (`A_DOES_NOT_IMPLY_SELF_HOSTING`). s1a defines A as
「调用获授权第三方API并集成C端」 and the 「操作」 row already
says 「A不推出自托管」. Officializing that leftover would only
wrap that code. The adjacent clause 「A须验证具体vendor/offer/model/revision/地区/输出/转售与嵌入C端权限」
is not taken, because that would invent a paid API or
vendor-offer verification runtime.

This fills the missing component-interface contract for the
still-unofficial s1a 「分发/API」 leftover 「D/R需核验App商店条款、链接/源代码义务与权重再分发是否相容」.
Source: s1a row 「分发/API」. Increment 4.15 officializes only
that a user-initiated download does not automatically exempt
the publisher, and explicitly left this D/R sentence
unofficial. I-058 officializes the app's own unverified-feature
and store-release gate protocol; it does not admit or refuse
D/R compatibility declarations. This admission does not
evaluate App Store terms, invent a store-terms runtime, or
claim store-release acceptance. Declared checks are flags only.

This increment does not re-qualify Increment 4.11, Increment
4.15, Increment 4.13, Increment 4.14, or I-033
「不代表许可grant」. 「不伪造grant」 is not officialized again.
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a store-terms runtime, a paid API, or a
packing runtime, downloading production weights, or claiming
real-device, paid-API, or store-release acceptance.

`DistributionCompatibilityAdmission.admit()`:

- admits D or R only when App Store terms, link and source-code
  obligations, and weight-redistribution compatibility were
  declared checked (`storeReleaseClaimed` stays false)
- an unknown kind, or an operation other than D or R, is
  `DISTRIBUTION_COMPATIBILITY_KIND_UNKNOWN`
- a D or R path without a declared store-terms check is
  `STORE_TERMS_COMPATIBILITY_UNVERIFIED`
- a D or R path without a declared link/source-obligation check
  is `LINK_SOURCE_OBLIGATION_UNVERIFIED`
- a D or R path without a declared weight-redistribution check
  is `WEIGHT_REDISTRIBUTION_COMPATIBILITY_UNVERIFIED`

`operationImplicationRequalified`, `publisherResponsibilityRequalified`,
`subjectClassificationRequalified`, `restrictionDisclosureRequalified`,
`i033GrantRequalified`, `i058Requalified`, `paidApiCalled`,
`jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`,
`packingRuntimeInvented`, `billingRuntimeInvented`,
`commercialUseContextInvented`, `storeTermsRuntimeInvented`, and
`storeReleaseClaimed` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-distribution-compatibility/`.
ADR 0300.
