# ADR 0302 — Official s1a territory must not be empty, unknown revenue must not be treated as 0, and unknown competes must not be treated as false

## Status

Accepted for Increment 4.18 as a distinct already-specified s1a leftover in the comment above `LicenseComplianceGate.assessFacts`: territory must not be empty, unknown revenue must not be treated as 0, and unknown competition must not be treated as false. The first-check leftover 「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」 is already complete under Increment 3.35 `ROLE_NOT_TRUSTED_CONFIG` / `PERSONAL_EXEMPTION_SELF_SELECTED` (an LLM or external Skill is not trusted AppProfile configuration; switching to 「个人模式」 is a self-selected personal exemption). Increment 4.07 already stopped honestly on that wrap, and the sentence is not officialized or re-qualified here. Increment 4.14 RestrictionDisclosureAdmission officializes only disclosure of *known* restrictions, not these unknown-default bounds. 「营收按许可证affiliate范围聚合」 is not officialized, because that would invent an aggregation runtime. This is not a `CommercialUseContext` evaluator and does not open real-funds reconciliation. This is not a re-qualification of Increment 3.35 LicenseProvenanceAdmission, Increment 4.14 RestrictionDisclosureAdmission, Increment 4.17 SharedObligationAdmission, Increment 4.16 DistributionCompatibilityAdmission, Increment 4.11 OperationImplicationAdmission, Increment 4.15 PublisherResponsibilityAdmission, Increment 4.13 SubjectClassificationAdmission, Increment 4.12 LegalSelfContainedAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 4.10 CrossAppRecheckAdmission, Increment 3.41 OutputAssuranceAdmission, Increment 3.78 `assessModelPackLicense`, I-033 「不代表许可grant」, I-053 `WARNING_DOES_NOT_EXEMPT`, or I-001 session isolation. 「不因有API就推断获得自托管权利」 and 「不伪造grant」 are not officialized again. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed. A paid API, billing, quote/apply, packing, store-terms, secret-store, or job-archival runtime is not invented. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1a states that territory must not be empty, unknown revenue must not be treated as 0, and unknown competition must not be treated as false. The already-official trusted-role and known-restriction-disclosure bounds are not taken here.

This increment officializes only those unknown-default bounds as a DEV-PURE `UnknownDefaultAdmission` compiler at the official entry path `packages/studio_unknown_default_probe/lib/unknown_default_admission.dart`:

- `unknownDefault` is admitted only when territory is present and unknown revenue and unknown competition were not filled in as 0 or false (`affiliateRevenueAggregated=false`).
- An unknown kind is `UNKNOWN_DEFAULT_KIND_UNKNOWN`.
- An empty territory is `TERRITORY_MUST_NOT_BE_EMPTY`.
- Treating unknown revenue as 0 is `UNKNOWN_REVENUE_TREATED_AS_ZERO`.
- Treating unknown competition as false is `UNKNOWN_COMPETES_TREATED_AS_FALSE`.
- `restrictionDisclosureRequalified`, `licenseProvenanceRequalified`, `sharedObligationRequalified`, `distributionCompatibilityRequalified`, `operationImplicationRequalified`, `publisherResponsibilityRequalified`, `subjectClassificationRequalified`, `i033GrantRequalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`, `billingRuntimeInvented`, `commercialUseContextInvented`, `storeTermsRuntimeInvented`, `storeReleaseClaimed`, and `affiliateRevenueAggregated` stay false.

`tools/spikes/unknown_default/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing Increment 3.35 and Increment 4.14 suites are not rewritten. Actual revenue, competition, and territory membership are not evaluated. Affiliate revenue is not aggregated.

## Consequences

The s1a unknown-default bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-unknown-default/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this unknown-default admission, Increment 3.35 `ROLE_NOT_TRUSTED_CONFIG` / `PERSONAL_EXEMPTION_SELF_SELECTED`, Increment 4.14 RestrictionDisclosureAdmission, Increment 4.17, Increment 4.16, Increment 4.11 `A_DOES_NOT_IMPLY_SELF_HOSTING`, Increment 4.15, Increment 4.13, or I-033 「不代表许可grant」. Do not officialize “可信AppProfile商业角色不可被LLM/外部Skill/‘个人模式’降级” again. Do not officialize “不因有API就推断获得自托管权利” or “不伪造grant” again. Do not officialize “营收按许可证affiliate范围聚合” if that would invent an aggregation runtime or a `CommercialUseContext` evaluator. First-check s1b “最终用户例外不解除发行方义务” against Increment 4.15 `USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER`. Do not invent a paid API, a secret-store, a billing runtime, a packing runtime, or a store-terms runtime. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs. Do not claim store-release acceptance.
