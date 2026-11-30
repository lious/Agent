# ADR 0307 — Official s1b a later or derived version does not automatically inherit prior-version license evidence

## Status

Accepted for Increment 4.23 as a distinct already-specified s1b leftover on the Kokoro-82M v1.0 / CosyVoice2-0.5B / OpenVoiceV2 row: CosyVoice3 does not automatically inherit CosyVoice2's license evidence. Increment 3.35 `MODEL_NAME_NOT_HASH` officializes only that a model name must not substitute for a file hash; that is an identity bound, not an evidence-lineage bound, and is not re-qualified here. Even when both versions are pinned by hash, prior-version evidence is not automatically inherited. SkyReels 「不能按系列名启用」 is not officialized here and should be first-checked later against `MODEL_NAME_NOT_HASH`. This is not a re-qualification of Increment 3.35 LicenseProvenanceAdmission, Increment 4.22 LocalNoncommercialAdmission, Increment 4.17 SharedObligationAdmission, Increment 4.13 SubjectClassificationAdmission, Increment 4.21 ChainImplicationAdmission, Increment 4.20 PersonalRevenueObligationAdmission, Increment 4.11 OperationImplicationAdmission, Increment 4.18 UnknownDefaultAdmission, Increment 4.14 RestrictionDisclosureAdmission, Increment 4.19 EndUserExceptionAdmission, Increment 4.15 PublisherResponsibilityAdmission, Increment 4.16 DistributionCompatibilityAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 3.41 OutputAssuranceAdmission, Increment 3.78 `assessModelPackLicense`, I-033 「不代表许可grant」, or I-001 session isolation. 「Kokoro权重Apache不覆盖eSpeak GPL」, 「本地不等于非商业」, 「OpenVoice可商用不使串接F5预训练变成可商用」, 「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」, 「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」, 「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」, 「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not officialized again. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed. A paid API, billing, quote/apply, packing, store-terms, secret-store, job-archival, training, or revenue-aggregation runtime is not invented. A `CommercialUseContext` evaluator is not invented. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1b states that CosyVoice3 does not automatically inherit CosyVoice2's evidence. Increment 3.35 officializes only that a model name is not a file hash. That identity bound is not taken here.

This increment officializes only that evidence-lineage bound as a DEV-PURE `EvidenceInheritanceAdmission` compiler at the official entry path `packages/studio_evidence_inheritance_probe/lib/evidence_inheritance_admission.dart`:

- `evidenceInheritance` is admitted only when the caller does not treat a prior version's license evidence as automatically covering a later or derived version (`priorVersionEvidenceInherited=false`, even when `pinnedByHash` is true).
- An unknown kind is `EVIDENCE_INHERITANCE_KIND_UNKNOWN`.
- Treating prior-version evidence as automatically inherited is `PRIOR_VERSION_EVIDENCE_NOT_INHERITED`.
- `licenseProvenanceRequalified`, `localNoncommercialRequalified`, `sharedObligationRequalified`, `subjectClassificationRequalified`, `chainImplicationRequalified`, `operationImplicationRequalified`, `personalRevenueObligationRequalified`, `unknownDefaultRequalified`, `restrictionDisclosureRequalified`, `endUserExceptionRequalified`, `publisherResponsibilityRequalified`, `i033GrantRequalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`, `billingRuntimeInvented`, `commercialUseContextInvented`, `storeTermsRuntimeInvented`, `storeReleaseClaimed`, and `affiliateRevenueAggregated` stay false.

`tools/spikes/evidence_inheritance/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing Increment 3.35 suites are not rewritten. CosyVoice and Illustrious licenses are not evaluated. A model-pack, training, or generation runtime is not invented.

## Consequences

The s1b evidence-inheritance bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-evidence-inheritance/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this evidence-inheritance admission, Increment 3.35 `MODEL_NAME_NOT_HASH`, Increment 4.22, Increment 4.17, Increment 4.13, Increment 4.21, Increment 4.20, Increment 4.11, Increment 4.18, Increment 4.14, Increment 4.19, Increment 4.15, Increment 4.16, or I-033 「不代表许可grant」. Do not officialize “Kokoro权重Apache不覆盖eSpeak GPL”, “本地不等于非商业”, “OpenVoice可商用不使串接F5预训练变成可商用”, “§2(d)输出可商业使用不等于商业运行权重获准”, “量化不绕过”, “最终用户例外不解除发行方义务”, “用户主动下载不自动免除发行方责任”, “可信AppProfile商业角色不可被LLM/外部Skill/‘个人模式’降级”, “不因有API就推断获得自托管权利”, or “不伪造grant” again. First-check s1b “不能按系列名启用” against Increment 3.35 `MODEL_NAME_NOT_HASH`. Do not invent a paid API, a secret-store, a billing runtime, a packing runtime, a store-terms runtime, a revenue-aggregation runtime, a training runtime, or a `CommercialUseContext` evaluator. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs. Do not claim store-release acceptance.
