# s1a known non-commercial, territory, revenue, and competition restrictions must be disclosed as-is DEV API v1 (Increment 4.14)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base b6aaca8b22bf73413bd06a2785e972fc653be311 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover includes two clauses. 「不伪造grant」 is
already complete and is not officialized or re-qualified here.
I-033 remainingScope already records 「不代表许可grant」: a
receipt, approval, or paid POST is not a license grant.
Increment 3.78 `assessModelPackLicense` (ADR 0276) already
records that a commercial-license gap must not fabricate a
grant; `grantRef` stays null unless status is `allowed`. 1C
already writes 「不签发不存在的grant」 and that ModelPack
`commercialStatus=unknown/restricted` is filled as-is with
`grantRef=null`. Officializing that clause would only wrap
those contracts.

This fills the missing component-interface contract for the
still-unofficial s1a 「状态」 leftover 「已知非商用、地域、营收、竞争限制如实展示」.
Source: s1a row 「状态」. Increment 3.78 records model-pack
license evidence status (`allowed` / `restricted` / `unknown` /
`missing`); it does not admit or refuse disclosure of known
non-commercial, territory, revenue, or competition
restrictions. I-033 grant wording does not speak to displaying
those restriction facts.

This increment does not re-qualify Increment 4.13
SubjectClassificationAdmission, Increment 3.35, Increment
4.11, or Increment 4.12. It does not invent a
`CommercialUseContext` evaluator, a billing runtime, or a paid
API, and it does not evaluate whether a restriction is
substantively lawful. I-013 stays partial and is not marked
complete. Existing I-013 remainingAcceptance wording is not
silently rewritten. I-033 「真实资金对账仍未打开」 and
「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize inventing a paid
API, a billing runtime, or a packing runtime, downloading
production weights, or claiming real-device, paid-API, or
store-release acceptance.

`RestrictionDisclosureAdmission.admit()`:

- admits a disclosure only when known non-commercial, territory,
  revenue, and competition restrictions are not hidden or
  rewritten as allowed
- an unknown kind is `KNOWN_RESTRICTION_DISCLOSURE_KIND_UNKNOWN`,
  even if a hidden restriction is also present
- hiding or rewriting a known non-commercial restriction is
  `NONCOMMERCIAL_RESTRICTION_MUST_BE_DISCLOSED`
- hiding or rewriting a known territory restriction is
  `TERRITORY_RESTRICTION_MUST_BE_DISCLOSED`
- hiding or rewriting a known revenue restriction is
  `REVENUE_RESTRICTION_MUST_BE_DISCLOSED`
- hiding or rewriting a known competition restriction is
  `COMPETITION_RESTRICTION_MUST_BE_DISCLOSED`

`i033GrantRequalified`, `modelPackLicenseRequalified`,
`subjectClassificationRequalified`, `licenseProvenanceRequalified`,
`operationImplicationRequalified`, `legalSelfContainedRequalified`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `billingRuntimeInvented`, and
`commercialUseContextInvented` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-restriction-disclosure/`.
ADR 0298.
