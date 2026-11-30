# ADR 0300 — Official s1a D/R must declare store-terms, link/source-obligation, and weight-redistribution compatibility checks

## Status

Accepted for Increment 4.16 as a distinct already-specified s1a leftover on the 「分发/API」 row: D or R must declare that App Store terms, link and source-code obligations, and weight-redistribution compatibility were checked. The first-check leftover 「不因有API就推断获得自托管权利」 is already complete under Increment 4.11 `A_DOES_NOT_IMPLY_SELF_HOSTING` and is not officialized or re-qualified here. 「A须验证具体vendor/offer/model/revision/地区/输出/转售与嵌入C端权限」 is not officialized, because that would invent a paid API or vendor-offer verification runtime. This is not a store-terms runtime and does not claim store-release acceptance. This is not a re-qualification of Increment 4.11 OperationImplicationAdmission, Increment 4.15 PublisherResponsibilityAdmission, Increment 4.13 SubjectClassificationAdmission, Increment 4.14 RestrictionDisclosureAdmission, I-033 「不代表许可grant」, Increment 3.35 LicenseProvenanceAdmission, Increment 4.12 LegalSelfContainedAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 4.10 CrossAppRecheckAdmission, Increment 3.41 OutputAssuranceAdmission, Increment 3.78 `assessModelPackLicense`, I-058, or I-001 session isolation. 「不伪造grant」 is not officialized again. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed. A paid API, billing, quote/apply, packing, store-terms, or job-archival runtime is not invented. A `CommercialUseContext` evaluator is not invented. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1a states that D and R must check App Store terms, link and source-code obligations, and weight-redistribution compatibility. The API-does-not-imply-self-hosting bound is already official and is not taken here. Increment 4.15 officializes only publisher exemption from a user-initiated download. I-058 officializes the app's own unverified-feature and store-release gate; it is not a D/R compatibility declaration.

This increment officializes only that D/R declaration bound as a DEV-PURE `DistributionCompatibilityAdmission` compiler at the official entry path `packages/studio_distribution_compatibility_probe/lib/distribution_compatibility_admission.dart`:

- `distributionCompatibility` is admitted for D or R only when store terms, link and source-code obligations, and weight-redistribution compatibility were declared checked (`storeReleaseClaimed=false`).
- An unknown kind, or an operation other than D or R, is `DISTRIBUTION_COMPATIBILITY_KIND_UNKNOWN`.
- A D or R path without a declared store-terms check is `STORE_TERMS_COMPATIBILITY_UNVERIFIED`.
- A D or R path without a declared link/source-obligation check is `LINK_SOURCE_OBLIGATION_UNVERIFIED`.
- A D or R path without a declared weight-redistribution check is `WEIGHT_REDISTRIBUTION_COMPATIBILITY_UNVERIFIED`.
- `operationImplicationRequalified`, `publisherResponsibilityRequalified`, `subjectClassificationRequalified`, `restrictionDisclosureRequalified`, `i033GrantRequalified`, `i058Requalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`, `billingRuntimeInvented`, `commercialUseContextInvented`, `storeTermsRuntimeInvented`, and `storeReleaseClaimed` stay false.

`tools/spikes/distribution_compatibility/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing Increment 4.11, Increment 4.15, and I-058 suites are not rewritten. App Store terms are not fetched or evaluated.

## Consequences

The s1a D/R compatibility-declaration bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-distribution-compatibility/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this distribution-compatibility admission, Increment 4.11 `A_DOES_NOT_IMPLY_SELF_HOSTING`, Increment 4.15 PublisherResponsibilityAdmission, Increment 4.13, Increment 4.14, or I-033 「不代表许可grant」. Do not officialize “不因有API就推断获得自托管权利” again. Do not officialize “不伪造grant” again. Do not officialize “A须验证具体vendor/offer/model/revision/地区/输出/转售与嵌入C端权限” if that would invent a paid API or vendor-offer verification runtime. First-check s1a “代码、权重、VAE、tokenizer、phonemizer、声库、训练数据和参考素材逐项SBOM/权利核验；保许可证/NOTICE/修改说明/归因/AUP” against Increment 3.35 `UPSTREAM_CONDITIONS_WASHED` and the already-complete 4.08 package-public-license-info contracts. Do not invent a paid API, a secret-store, a billing runtime, a packing runtime, or a store-terms runtime. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs. Do not claim store-release acceptance.
