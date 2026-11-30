# ADR 0297 — Official s1a free acquisition is not automatically non-commercial, and creator and operator rights are evaluated separately

## Status

Accepted for Increment 4.13 as a distinct already-specified s1a leftover on the 「适用主体」 row: free user-acquisition must not automatically be treated as non-commercial, and the end-user's own creative rights must be evaluated separately from the operator's rights. This is not a re-qualification of Increment 3.35 LicenseProvenanceAdmission (trusted-config role issuance and `PERSONAL_EXEMPTION_SELF_SELECTED`), Increment 4.11 OperationImplicationAdmission, Increment 4.12 LegalSelfContainedAdmission, I-033 「不代表许可grant」, Increment 3.32 LicenseExecutionAdmission, Increment 4.10 CrossAppRecheckAdmission, or I-001 session isolation. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 stays listed. A paid API, billing, quote/apply, packing, or job-archival runtime is not invented. Increments 3.35, 4.11, 4.12, 4.10, 3.32, 3.13, 3.40, 3.39, 3.22, 3.24, ADR 0099, ADR 0152, 3.30, 3.99, 2.50 packMode, 3.06, ADR 0098, I-033, I-042, I-053, 2.57, 3.00, 3.41, and I-040 poll are not re-qualified. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1a states that free user-acquisition must not automatically be treated as non-commercial, and that the end-user's own creative rights and the operator's rights must be evaluated separately. Role issuance, operation implication, package legal labels, and the I-033 grant scope limit are already official and are not taken here.

This increment officializes only that subject-classification bound as a DEV-PURE `SubjectClassificationAdmission` compiler at the official entry path `packages/studio_subject_classification_probe/lib/subject_classification_admission.dart`:

- `subjectClassification` is admitted when free user-acquisition is not automatically treated as non-commercial and the two rights-holders are evaluated separately (`freeAcquisitionTreatedAsNonCommercial=false`, `creatorAndOperatorRightsEvaluatedSeparately=true`).
- An unknown kind is `SUBJECT_CLASSIFICATION_KIND_UNKNOWN`, even if a forbidden classification is also present.
- Automatically treating free user-acquisition as non-commercial is `FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL`.
- Evaluating the end-user's own creative rights and the operator's rights as a single assessment is `CREATOR_AND_OPERATOR_RIGHTS_MUST_BE_SEPARATE`.
- `licenseProvenanceRequalified`, `operationImplicationRequalified`, `legalSelfContainedRequalified`, `i033GrantRequalified`, `crossAppRecheckRequalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`, and `billingRuntimeInvented` stay false.

`tools/spikes/subject_classification/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing Increment 3.35, Increment 4.11, Increment 4.12, and I-033 grant wording are not rewritten. A `CommercialUseContext` runtime is not invented.

## Consequences

The s1a subject-classification bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-subject-classification/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this subject-classification admission, Increment 3.35 LicenseProvenanceAdmission, Increment 4.11 OperationImplicationAdmission, Increment 4.12 LegalSelfContainedAdmission, or I-033 「不代表许可grant」. First-check s1a “已知非商用、地域、营收、竞争限制如实展示，不伪造grant” against I-033 「不代表许可grant」; if officializing it would only wrap that wording, stop honestly and first-check s1a “用户主动下载不自动免除发行方责任.” Do not invent a paid API, a secret-store, a billing runtime, or a packing runtime. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs.
