# s1a a user-initiated download does not automatically exempt the publisher DEV API v1 (Increment 4.15)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 14ed9c6e735836e095abb52558becb1a07372bef was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the
already-written s1a 「分发/API」 leftover 「用户主动下载不自动免除发行方责任」.
Source: s1a row 「分发/API」.

This leftover is not a wrap of the four first-check contracts:

- Increment 4.11 `OperationImplicationAdmission` officializes that
  admitting C does not imply H or D, admitting A does not imply
  self-hosting, and admitting O does not reverse-authorize a
  disallowed weight run. That is an operation-implication bound,
  not a publisher-responsibility bound about a user-initiated
  download.
- Increment 4.13 `SubjectClassificationAdmission` officializes that
  free user-acquisition is not automatically non-commercial and
  that the end-user's own creative rights and the operator's
  rights must be evaluated separately. That is a subject-
  classification bound, not a claim that a user download clears
  the publisher's distribution duties.
- Increment 4.14 `RestrictionDisclosureAdmission` officializes that
  known non-commercial, territory, revenue, and competition
  restrictions must be disclosed as-is. It does not speak to
  publisher exemption.
- I-033 「不代表许可grant」 is the billing/execution scope limit
  that a receipt or approval is not a license grant. It is not a
  user-download exemption bound.

This increment does not officialize 「D/R需核验App商店条款、链接/源代码义务与权重再分发是否相容」,
「不因有API就推断获得自托管权利」 (that would wrap Increment
4.11 `A_DOES_NOT_IMPLY_SELF_HOSTING`), or 「不伪造grant」
(already complete under I-033 and Increment 3.78). It does not
invent a store-terms runtime, a vendor-offer verifier, a paid
API, a packing runtime, or a `CommercialUseContext` evaluator.
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a paid API, a billing runtime, or a packing
runtime, downloading production weights, or claiming
real-device, paid-API, or store-release acceptance.

`PublisherResponsibilityAdmission.admit()`:

- admits a publisher-responsibility path only when a
  user-initiated download is not treated as automatically
  exempting the publisher (`publisherExemptedByUserDownload=false`,
  including when `userInitiatedDownload=true`)
- an unknown kind is `PUBLISHER_RESPONSIBILITY_KIND_UNKNOWN`,
  even if an exemption claim is also present
- treating a user-initiated download as automatically exempting
  the publisher is `USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER`

`operationImplicationRequalified`, `subjectClassificationRequalified`,
`restrictionDisclosureRequalified`, `i033GrantRequalified`,
`licenseProvenanceRequalified`, `legalSelfContainedRequalified`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`, and
`storeTermsRuntimeInvented` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-publisher-responsibility/`.
ADR 0299.
