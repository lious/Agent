# s1b a license end-user exception does not lift publisher obligations DEV API v1 (Increment 4.19)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 3751e1440867aafb9d5fd1b1dd1230242622ecf1 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover is this s1b sentence, not Increment
4.15's already-official user-initiated-download bound.
Increment 4.15 `PublisherResponsibilityAdmission` already
refuses treating a *user-initiated download* as automatically
exempting the publisher (`USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER`).
That is the s1a 「分发/API」 leftover 「用户主动下载不自动免除发行方责任」.
A license *end-user exception* is a different fact: a personal
or consumer carve-out in the license terms does not lift the
publisher's own obligations. Officializing this sentence would
not only wrap that 4.15 code, because 4.15 does not admit or
refuse an end-user-exception claim.

This fills the missing component-interface contract for s1b
「最终用户例外不解除发行方义务」. Source: s1b Stable Audio Open
Small 341M row. The same row's conservative revenue cap,
enterprise authorization, commercial registration, and
affiliate aggregation are not officialized, because those would
invent a billing runtime, a revenue-aggregation runtime, or a
`CommercialUseContext` evaluator. This admission does not
evaluate a specific license, revenue threshold, or model pack.
Declared flags are labels only.

This increment does not re-qualify Increment 4.15, Increment
4.18, Increment 3.35, Increment 4.14, Increment 4.17, Increment
4.16, Increment 4.11, Increment 4.13, or I-033
「不代表许可grant」. 「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-013 stays partial and is not marked
complete. Existing I-013 remainingAcceptance wording is not
silently rewritten. I-033 「真实资金对账仍未打开」 and
「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a CommercialUseContext evaluator, a billing
runtime, a paid API, a packing runtime, or a store-terms
runtime, downloading production weights, or claiming
real-device, paid-API, or store-release acceptance.

`EndUserExceptionAdmission.admit()`:

- admits `endUserException` only when the caller does not treat
  a license end-user exception as lifting publisher obligations
  (`publisherExemptedByEndUserException` stays false, even when
  `endUserExceptionInvoked` is true)
- an unknown kind is `END_USER_EXCEPTION_KIND_UNKNOWN`
- treating an end-user exception as lifting publisher
  obligations is `END_USER_EXCEPTION_DOES_NOT_EXEMPT_PUBLISHER`

`publisherResponsibilityRequalified`, `unknownDefaultRequalified`,
`restrictionDisclosureRequalified`, `licenseProvenanceRequalified`,
`sharedObligationRequalified`, `distributionCompatibilityRequalified`,
`operationImplicationRequalified`, `subjectClassificationRequalified`,
`i033GrantRequalified`, `paidApiCalled`, `jobArchivalInvented`,
`quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`, and
`affiliateRevenueAggregated` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-end-user-exception/`.
ADR 0303.
