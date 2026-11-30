# ADR 0298 — Official s1a known non-commercial, territory, revenue, and competition restrictions must be disclosed as-is

## Status

Accepted for Increment 4.14 as a distinct already-specified s1a leftover on the 「状态」 row: known non-commercial, territory, revenue, and competition restrictions must be disclosed as-is and must not be hidden or rewritten as allowed. The same row's 「不伪造grant」 is already complete under I-033 「不代表许可grant」 and Increment 3.78 `assessModelPackLicense` (ADR 0276: a commercial-license gap must not fabricate a grant) and is not officialized or re-qualified here. This is not a re-qualification of Increment 4.13 SubjectClassificationAdmission, Increment 3.35 LicenseProvenanceAdmission, Increment 4.11 OperationImplicationAdmission, Increment 4.12 LegalSelfContainedAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 4.10 CrossAppRecheckAdmission, Increment 3.41 OutputAssuranceAdmission, or I-001 session isolation. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed. A paid API, billing, quote/apply, packing, or job-archival runtime is not invented. A `CommercialUseContext` evaluator is not invented. Increments 3.35, 4.13, 4.11, 4.12, 4.10, 3.32, 3.78, 3.13, 3.40, 3.39, 3.22, 3.24, ADR 0099, ADR 0152, 3.30, 3.99, 2.50 packMode, 3.06, ADR 0098, I-033, I-042, I-053, 2.57, 3.00, 3.41, and I-040 poll are not re-qualified. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1a states that known non-commercial, territory, revenue, and competition restrictions must be displayed faithfully, and that a grant must not be fabricated. The no-fabricated-grant bound is already official and is not taken here. Increment 3.78 records model-pack license evidence status; it does not admit or refuse disclosure of those four restriction kinds.

This increment officializes only the disclosure bound as a DEV-PURE `RestrictionDisclosureAdmission` compiler at the official entry path `packages/studio_restriction_disclosure_probe/lib/restriction_disclosure_admission.dart`:

- `knownRestrictionDisclosure` is admitted when known non-commercial, territory, revenue, and competition restrictions are not hidden or rewritten as allowed.
- An unknown kind is `KNOWN_RESTRICTION_DISCLOSURE_KIND_UNKNOWN`, even if a hidden restriction is also present.
- Hiding or rewriting a known non-commercial restriction is `NONCOMMERCIAL_RESTRICTION_MUST_BE_DISCLOSED`.
- Hiding or rewriting a known territory restriction is `TERRITORY_RESTRICTION_MUST_BE_DISCLOSED`.
- Hiding or rewriting a known revenue restriction is `REVENUE_RESTRICTION_MUST_BE_DISCLOSED`.
- Hiding or rewriting a known competition restriction is `COMPETITION_RESTRICTION_MUST_BE_DISCLOSED`.
- `i033GrantRequalified`, `modelPackLicenseRequalified`, `subjectClassificationRequalified`, `licenseProvenanceRequalified`, `operationImplicationRequalified`, `legalSelfContainedRequalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, `billingRuntimeInvented`, and `commercialUseContextInvented` stay false.

`tools/spikes/restriction_disclosure/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing I-033 grant wording and Increment 3.78 `assessModelPackLicense` are not rewritten.

## Consequences

The s1a known-restriction disclosure bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-restriction-disclosure/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this restriction-disclosure admission, I-033 「不代表许可grant」, Increment 3.78 `assessModelPackLicense`, Increment 4.13 SubjectClassificationAdmission, Increment 3.35, Increment 4.11, or Increment 4.12. First-check s1a “用户主动下载不自动免除发行方责任.” Do not invent a paid API, a secret-store, a billing runtime, or a packing runtime. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs.
