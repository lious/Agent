# ADR 0305 — Official s1b one component being commercializable does not make a chained component or pipeline commercializable

## Status

Accepted for Increment 4.21 as a distinct already-specified s1b leftover on the F5-TTS预训练，含F5TTS_v1_Base row: one component being commercializable does not make a chained or composed component, or the pipeline, commercializable. Increment 4.17 `SharedObligationAdmission` officializes only per-component rights verification and retention of license, NOTICE, modification notice, attribution, and AUP; that is not a chain-implication bound and is not re-qualified here. The same row's training-or-separate-authorization sentence is not officialized, because that would invent a training runtime or a paid-licensing path. This is not a re-qualification of Increment 4.17 SharedObligationAdmission, Increment 4.20 PersonalRevenueObligationAdmission, Increment 4.11 OperationImplicationAdmission, Increment 3.35 LicenseProvenanceAdmission, Increment 4.18 UnknownDefaultAdmission, Increment 4.14 RestrictionDisclosureAdmission, Increment 4.19 EndUserExceptionAdmission, Increment 4.15 PublisherResponsibilityAdmission, Increment 4.16 DistributionCompatibilityAdmission, Increment 4.13 SubjectClassificationAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 3.41 OutputAssuranceAdmission, Increment 3.78 `assessModelPackLicense`, I-033 「不代表许可grant」, or I-001 session isolation. 「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」, 「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」, 「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」, 「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not officialized again. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed. A paid API, billing, quote/apply, packing, store-terms, secret-store, job-archival, or revenue-aggregation runtime is not invented. A `CommercialUseContext` evaluator is not invented. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1b states that OpenVoice being commercializable does not make a chained F5 pretrained model commercializable. Increment 4.17 officializes only itemized verification and artifact retention of a single component, not this chain-implication bound.

This increment officializes only that chain-implication bound as a DEV-PURE `ChainImplicationAdmission` compiler at the official entry path `packages/studio_chain_implication_probe/lib/chain_implication_admission.dart`:

- `chainImplication` is admitted only when the caller does not treat one component being commercializable as also making a chained or composed component, or the pipeline, commercializable (`chainedComponentMadeCommercial=false`, even when `componentCommercializable` is true).
- An unknown kind is `CHAIN_IMPLICATION_KIND_UNKNOWN`.
- Treating a commercializable component as making the chain commercializable is `COMPONENT_COMMERCIAL_DOES_NOT_MAKE_CHAIN_COMMERCIAL`.
- `sharedObligationRequalified`, `operationImplicationRequalified`, `licenseProvenanceRequalified`, `personalRevenueObligationRequalified`, `unknownDefaultRequalified`, `restrictionDisclosureRequalified`, `endUserExceptionRequalified`, `publisherResponsibilityRequalified`, `subjectClassificationRequalified`, `i033GrantRequalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`, `billingRuntimeInvented`, `commercialUseContextInvented`, `storeTermsRuntimeInvented`, `storeReleaseClaimed`, and `affiliateRevenueAggregated` stay false.

`tools/spikes/chain_implication/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing Increment 4.17 suites are not rewritten. OpenVoice and F5 licenses are not evaluated. A generation or training runtime is not invented.

## Consequences

The s1b chain-implication bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-chain-implication/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this chain-implication admission, Increment 4.17 SharedObligationAdmission, Increment 4.20, Increment 4.11, Increment 3.35, Increment 4.18, Increment 4.14, Increment 4.19, Increment 4.15, Increment 4.16, Increment 4.13, or I-033 「不代表许可grant」. Do not officialize “§2(d)输出可商业使用不等于商业运行权重获准”, “量化不绕过”, “最终用户例外不解除发行方义务”, “用户主动下载不自动免除发行方责任”, “可信AppProfile商业角色不可被LLM/外部Skill/‘个人模式’降级”, “不因有API就推断获得自托管权利”, or “不伪造grant” again. First-check s1b “Kokoro权重Apache不覆盖eSpeak GPL” against Increment 4.17 SharedObligationAdmission (weights vs phonemizer itemized rights). Do not invent a paid API, a secret-store, a billing runtime, a packing runtime, a store-terms runtime, a revenue-aggregation runtime, or a `CommercialUseContext` evaluator. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs. Do not claim store-release acceptance.
