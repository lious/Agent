# s1a territory must not be empty, unknown revenue must not be 0, and unknown competes must not be false DEV API v1 (Increment 4.18)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base b5eab74734ff2f379a30772ca3e59486b35fbcdd was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」
is already complete and is not officialized or re-qualified here.
Increment 3.35 `LicenseProvenanceAdmission` already refuses an
operator role not issued by trusted configuration
(`ROLE_NOT_TRUSTED_CONFIG`) and a request that self-selects a
personal exemption (`PERSONAL_EXEMPTION_SELF_SELECTED`). An LLM
or external Skill is not trusted AppProfile configuration, and
switching to 「个人模式」 is a self-selected personal exemption.
Increment 4.07 already stopped honestly on that wrap. Officializing
the sentence again would only wrap that code.

This fills the missing component-interface contract for the
still-unofficial s1a comment leftover 「地域不能为空；…未知不能当0；competes未知不能当false」.
Source: s1a comment above `LicenseComplianceGate.assessFacts`.
Increment 4.14 officializes only that *known* non-commercial,
territory, revenue, and competition restrictions must be
disclosed as-is; it does not admit or refuse filling unknown
revenue as 0, filling unknown competition as false, or leaving
territory empty. 「营收按许可证affiliate范围聚合」 is not
officialized, because that would invent an aggregation runtime.
This admission does not evaluate actual revenue, competition,
or territory membership, and does not invent a
`CommercialUseContext` evaluator. Declared flags are labels only.

This increment does not re-qualify Increment 3.35, Increment 4.14,
Increment 4.17, Increment 4.16, Increment 4.11, Increment 4.15,
Increment 4.13, or I-033 「不代表许可grant」. 「不因有API就推断获得自托管权利」
and 「不伪造grant」 are not officialized again. I-013 stays
partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a CommercialUseContext evaluator, a billing
runtime, a paid API, or a packing runtime, downloading
production weights, or claiming real-device, paid-API, or
store-release acceptance. Real-funds reconciliation stays
unopened.

`UnknownDefaultAdmission.admit()`:

- admits `unknownDefault` only when territory is present and
  unknown revenue and unknown competition were not filled in as
  0 or false (`affiliateRevenueAggregated` stays false)
- an unknown kind is `UNKNOWN_DEFAULT_KIND_UNKNOWN`
- an empty territory is `TERRITORY_MUST_NOT_BE_EMPTY`
- treating unknown revenue as 0 is
  `UNKNOWN_REVENUE_TREATED_AS_ZERO`
- treating unknown competition as false is
  `UNKNOWN_COMPETES_TREATED_AS_FALSE`

`restrictionDisclosureRequalified`, `licenseProvenanceRequalified`,
`sharedObligationRequalified`, `distributionCompatibilityRequalified`,
`operationImplicationRequalified`, `publisherResponsibilityRequalified`,
`subjectClassificationRequalified`, `i033GrantRequalified`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`, and
`affiliateRevenueAggregated` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-unknown-default/`.
ADR 0302.
