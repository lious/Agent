# ADR 0303 — Official s1b a license end-user exception does not lift publisher obligations

## Status

Accepted for Increment 4.19 as a distinct already-specified s1b leftover on the Stable Audio Open Small 341M row: a license end-user exception does not lift the publisher's obligations. Increment 4.15 `USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER` officializes only that a user-initiated download does not automatically exempt the publisher; that is a different fact and is not re-qualified here. The same s1b row's revenue cap, enterprise authorization, commercial registration, and affiliate aggregation are not officialized, because those would invent a billing runtime, a revenue-aggregation runtime, or a `CommercialUseContext` evaluator. This is not a re-qualification of Increment 4.15 PublisherResponsibilityAdmission, Increment 4.18 UnknownDefaultAdmission, Increment 3.35 LicenseProvenanceAdmission, Increment 4.14 RestrictionDisclosureAdmission, Increment 4.17 SharedObligationAdmission, Increment 4.16 DistributionCompatibilityAdmission, Increment 4.11 OperationImplicationAdmission, Increment 4.13 SubjectClassificationAdmission, Increment 4.12 LegalSelfContainedAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 3.41 OutputAssuranceAdmission, Increment 3.78 `assessModelPackLicense`, I-033 「不代表许可grant」, or I-001 session isolation. 「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」, 「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not officialized again. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed. A paid API, billing, quote/apply, packing, store-terms, secret-store, job-archival, or revenue-aggregation runtime is not invented. A `CommercialUseContext` evaluator is not invented. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1b states that an end-user exception does not lift the publisher's obligations. The already-official user-initiated-download exemption bound is not taken here.

This increment officializes only that end-user-exception bound as a DEV-PURE `EndUserExceptionAdmission` compiler at the official entry path `packages/studio_end_user_exception_probe/lib/end_user_exception_admission.dart`:

- `endUserException` is admitted only when the caller does not treat a license end-user exception as lifting publisher obligations (`publisherExemptedByEndUserException=false`, even when `endUserExceptionInvoked` is true).
- An unknown kind is `END_USER_EXCEPTION_KIND_UNKNOWN`.
- Treating an end-user exception as lifting publisher obligations is `END_USER_EXCEPTION_DOES_NOT_EXEMPT_PUBLISHER`.
- `publisherResponsibilityRequalified`, `unknownDefaultRequalified`, `restrictionDisclosureRequalified`, `licenseProvenanceRequalified`, `sharedObligationRequalified`, `distributionCompatibilityRequalified`, `operationImplicationRequalified`, `subjectClassificationRequalified`, `i033GrantRequalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`, `billingRuntimeInvented`, `commercialUseContextInvented`, `storeTermsRuntimeInvented`, `storeReleaseClaimed`, and `affiliateRevenueAggregated` stay false.

`tools/spikes/end_user_exception/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing Increment 4.15 suites are not rewritten. A specific license, revenue threshold, or model pack is not evaluated.

## Consequences

The s1b end-user-exception bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-end-user-exception/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this end-user-exception admission, Increment 4.15 `USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER`, Increment 4.18, Increment 3.35, Increment 4.14, Increment 4.17, Increment 4.16, Increment 4.11 `A_DOES_NOT_IMPLY_SELF_HOSTING`, Increment 4.13, or I-033 「不代表许可grant」. Do not officialize “可信AppProfile商业角色不可被LLM/外部Skill/‘个人模式’降级”, “不因有API就推断获得自托管权利”, or “不伪造grant” again. First-check s1b “§2(d)输出可商业使用不等于商业运行权重获准” against Increment 4.11 `O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN`. Do not invent a paid API, a secret-store, a billing runtime, a packing runtime, a store-terms runtime, a revenue-aggregation runtime, or a `CommercialUseContext` evaluator. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs. Do not claim store-release acceptance.
