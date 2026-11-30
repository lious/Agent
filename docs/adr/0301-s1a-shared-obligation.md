# ADR 0301 — Official s1a itemized SBOM / rights verification and retention of license, NOTICE, modification notice, attribution, and AUP

## Status

Accepted for Increment 4.17 as a distinct already-specified s1a leftover on the 「共同义务」 row: code, weights, VAE, tokenizer, phonemizer, voice library, training data, and reference material each need declared SBOM / rights verification, and public license text, NOTICE, modification notices, attribution, and AUP must be retained. Increment 3.35 `UPSTREAM_CONDITIONS_WASHED` / `MODEL_NAME_NOT_HASH` officializes only the neighboring transform and hash sentences, not this one. The Increment 4.08 package-public-license-info contract already completed 「工程仅存许可ID、条款hash、公开义务与可分发清单，不带密钥/合同私密正文」 under ADR 0099 / Increment 1.92 / Increment 2.53 / Increment 3.22 / Increment 3.24; that storage bound is not this itemized verification and public-artifact retention admission. Increment 3.41 officializes only 「输出不保证独占/可版权/不侵权」. This is not a packing runtime, not a secret-store, and does not store a private contract body. This is not a re-qualification of Increment 3.35 LicenseProvenanceAdmission, the Increment 4.08 package-public-license-info contract, Increment 3.41 OutputAssuranceAdmission, Increment 4.16 DistributionCompatibilityAdmission, Increment 4.11 OperationImplicationAdmission, Increment 4.15 PublisherResponsibilityAdmission, Increment 4.13 SubjectClassificationAdmission, Increment 4.14 RestrictionDisclosureAdmission, Increment 4.12 LegalSelfContainedAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 4.10 CrossAppRecheckAdmission, Increment 3.78 `assessModelPackLicense`, I-033 「不代表许可grant」, or I-001 session isolation. 「不因有API就推断获得自托管权利」 and 「不伪造grant」 are not officialized again. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed. A paid API, billing, quote/apply, packing, store-terms, secret-store, or job-archival runtime is not invented. A `CommercialUseContext` evaluator is not invented. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1a states that code, weights, VAE, tokenizer, phonemizer, voice libraries, training data, and reference materials must each have SBOM / rights verification, and that license text, NOTICE, modification notices, attribution, and AUP must be kept. The already-official transform, hash, output-assurance, and public-license-info-storage bounds are not taken here.

This increment officializes only that shared-obligation bound as a DEV-PURE `SharedObligationAdmission` compiler at the official entry path `packages/studio_shared_obligation_probe/lib/shared_obligation_admission.dart`:

- `sharedObligation` is admitted for one of the eight itemized component kinds only when rights verification was declared and public license text, NOTICE, modification notice, attribution, and AUP were retained (`privateContractBodyStored=false`).
- An unknown kind, or a component kind outside that set, is `SHARED_OBLIGATION_KIND_UNKNOWN`.
- A path without declared rights verification is `COMPONENT_RIGHTS_UNVERIFIED`.
- Dropping the public license text is `LICENSE_TEXT_NOT_RETAINED`.
- Dropping NOTICE is `NOTICE_NOT_RETAINED`.
- Dropping the modification notice is `MODIFICATION_NOTICE_NOT_RETAINED`.
- Dropping attribution is `ATTRIBUTION_NOT_RETAINED`.
- Dropping AUP is `AUP_NOT_RETAINED`.
- `licenseProvenanceRequalified`, `packagePublicLicenseRequalified`, `outputAssuranceRequalified`, `distributionCompatibilityRequalified`, `operationImplicationRequalified`, `publisherResponsibilityRequalified`, `subjectClassificationRequalified`, `restrictionDisclosureRequalified`, `i033GrantRequalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`, `billingRuntimeInvented`, `commercialUseContextInvented`, `storeTermsRuntimeInvented`, and `storeReleaseClaimed` stay false.

`tools/spikes/shared_obligation/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing Increment 3.35, Increment 3.41, Increment 4.16, and ADR 0099 suites are not rewritten. An SBOM is not built. Private contract bodies are not stored.

## Consequences

The s1a itemized SBOM / rights-verification and public-artifact retention bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-shared-obligation/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this shared-obligation admission, Increment 3.35 `UPSTREAM_CONDITIONS_WASHED`, the Increment 4.08 package-public-license-info contract, Increment 3.41 OutputAssuranceAdmission, Increment 4.16, Increment 4.11 `A_DOES_NOT_IMPLY_SELF_HOSTING`, Increment 4.15, Increment 4.13, Increment 4.14, or I-033 「不代表许可grant」. Do not officialize “不因有API就推断获得自托管权利” or “不伪造grant” again. Do not officialize “A须验证具体vendor/offer/model/revision/地区/输出/转售与嵌入C端权限” if that would invent a paid API or vendor-offer verification runtime. First-check s1a “可信AppProfile商业角色不可被LLM/外部Skill/‘个人模式’降级” against Increment 3.35 `ROLE_NOT_TRUSTED_CONFIG` / `PERSONAL_EXEMPTION_SELF_SELECTED`. Do not invent a paid API, a secret-store, a billing runtime, a packing runtime, or a store-terms runtime. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs. Do not claim store-release acceptance.
