# ADR 0299 — Official s1a a user-initiated download does not automatically exempt the publisher

## Status

Accepted for Increment 4.15 as a distinct already-specified s1a leftover on the 「分发/API」 row: a user-initiated download does not automatically exempt the publisher from distribution responsibility. This is not a re-qualification of Increment 4.11 OperationImplicationAdmission, Increment 4.13 SubjectClassificationAdmission, Increment 4.14 RestrictionDisclosureAdmission, I-033 「不代表许可grant」, Increment 3.35 LicenseProvenanceAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 4.10 CrossAppRecheckAdmission, Increment 3.41 OutputAssuranceAdmission, Increment 3.78 `assessModelPackLicense`, Increment 4.12 LegalSelfContainedAdmission, or I-001 session isolation. 「不伪造grant」 is not officialized again. 「不因有API就推断获得自托管权利」 is not officialized, because that would wrap Increment 4.11 `A_DOES_NOT_IMPLY_SELF_HOSTING`. App Store term checks and vendor-offer verification are not officialized. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed. A paid API, billing, quote/apply, packing, store-terms, or job-archival runtime is not invented. A `CommercialUseContext` evaluator is not invented. Increments 4.11, 4.13, 4.14, 4.12, 4.10, 3.35, 3.32, 3.78, 3.13, 3.40, 3.39, 3.22, 3.24, ADR 0099, ADR 0152, 3.30, 3.99, 2.50 packMode, 3.06, ADR 0098, I-033, I-042, I-053, 2.57, 3.00, 3.41, and I-040 poll are not re-qualified. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1a states that a user-initiated download does not automatically exempt the publisher. Operation implication, subject classification, restriction disclosure, and the I-033 grant scope limit are already official and are not taken here.

This increment officializes only that publisher-responsibility bound as a DEV-PURE `PublisherResponsibilityAdmission` compiler at the official entry path `packages/studio_publisher_responsibility_probe/lib/publisher_responsibility_admission.dart`:

- `publisherResponsibility` is admitted when a user-initiated download is not treated as automatically exempting the publisher (`publisherExemptedByUserDownload=false`, including when `userInitiatedDownload=true`).
- An unknown kind is `PUBLISHER_RESPONSIBILITY_KIND_UNKNOWN`, even if an exemption claim is also present.
- Treating a user-initiated download as automatically exempting the publisher is `USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER`.
- `operationImplicationRequalified`, `subjectClassificationRequalified`, `restrictionDisclosureRequalified`, `i033GrantRequalified`, `licenseProvenanceRequalified`, `legalSelfContainedRequalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`, `billingRuntimeInvented`, `commercialUseContextInvented`, and `storeTermsRuntimeInvented` stay false.

`tools/spikes/publisher_responsibility/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing Increment 4.11, Increment 4.13, Increment 4.14, and I-033 grant wording are not rewritten.

## Consequences

The s1a publisher-responsibility bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-publisher-responsibility/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this publisher-responsibility admission, Increment 4.11 OperationImplicationAdmission, Increment 4.13 SubjectClassificationAdmission, Increment 4.14 RestrictionDisclosureAdmission, or I-033 「不代表许可grant」. First-check s1a “不因有API就推断获得自托管权利” against Increment 4.11 `A_DOES_NOT_IMPLY_SELF_HOSTING`; if officializing it would only wrap that code, stop honestly and pick the next leftover that still lacks a component-interface. Do not officialize “不伪造grant” again. Do not invent a paid API, a secret-store, a billing runtime, a packing runtime, or a store-terms runtime. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs.
