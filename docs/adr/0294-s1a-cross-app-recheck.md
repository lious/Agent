# ADR 0294 — Official s1a crossing apps must recheck target subject, region, and operation

## Status

Accepted for Increment 4.10 as a distinct already-specified s1a leftover on the 「多App/归档」 row: crossing apps must recheck authorization against the target subject, region, and operation. This is not a re-qualification of I-001 「两App同asset字节但session不可互读」, `workspace_test.dart` host-profile isolation, Increment 3.13 SharedLibraryAdmission, or Increment 3.35 LicenseProvenanceAdmission. The same row's 「未选择收集或物理缺失的权重列引用/缺失清单」 is already complete under `MODELS_REFERENCED_NOT_DOWNLOADED` and Increment 2.50 packMode / `missingExternalRefs` / `omission.impact=reproGeneration` and is not officialized or re-qualified here. 「商业再分发许可缺口按1C仅提示」 is not officialized, because that would re-qualify `FONT_REDISTRIBUTION_FACT` or s5d 「再分发/执行许可分开」. I-001 stays partial and is not marked complete. Existing I-001 remainingAcceptance wording is not silently rewritten or cleared. I-003 「namespace越界读写=0」 is not cleared. An App Group runtime, a secret-store, a billing or quote/apply runtime, and paid APIs are not invented. Increments 3.35, 3.13, 3.40, 3.39, 3.22, 3.24, ADR 0099, ADR 0152, 3.30, 3.99, 2.50 packMode, 3.06, ADR 0098, I-033, I-042, I-053, 2.57, 3.00, and I-040 poll are not re-qualified. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1a states that when crossing apps, authorization must be rechecked against the target subject, region, and operation. Isolation of sessions and workspaces, and trusted-config issuance of an operator role, are already official and are not taken here.

This increment officializes only that cross-App recheck bound as a DEV-PURE `CrossAppRecheckAdmission` compiler at the official entry path `packages/studio_cross_app_recheck_probe/lib/cross_app_recheck_admission.dart`:

- `crossAppRecheck` is admitted when the source and target apps differ and the target subject, region, and operation were rechecked (`recheckedAgainstTarget=true`).
- An unknown kind, an empty app id, or a same-app path is `CROSS_APP_RECHECK_KIND_UNKNOWN`.
- Crossing without a target-subject recheck, or with an empty target subject, is `CROSS_APP_SUBJECT_RECHECK_REQUIRED`.
- Crossing without a target-region recheck, or with an empty target region, is `CROSS_APP_REGION_RECHECK_REQUIRED`.
- Crossing without a target-operation recheck, or with an empty target operation, is `CROSS_APP_OPERATION_RECHECK_REQUIRED`.
- `i001Requalified`, `sharedLibraryRequalified`, `workspaceIsolationRequalified`, `licenseProvenanceRequalified`, `modelsReferencedRequalified`, `packModeRequalified`, `fontRedistributionRequalified`, `commercialRedistributionOfficialized`, `appGroupRuntimeInvented`, `secretStoreInvented`, `paidApiCalled`, `jobArchivalInvented`, and `quoteApplyStarted` stay false.

`tools/spikes/cross_app_recheck/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing I-001, Increment 3.13, Increment 3.35, `workspace_test.dart`, `resource_closure.dart`, and Increment 2.50 suites are not rewritten.

## Consequences

The s1a cross-App subject/region/operation recheck bound is officialized at this admission. I-001 remainingAcceptance isolation, analyze/test, and runner labels stay listed, so I-001 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i001-cross-app-recheck/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this cross-App recheck admission, I-001 session isolation, Increment 3.13 SharedLibraryAdmission, `workspace_test.dart`, or Increment 3.35 LicenseProvenanceAdmission. Do not officialize “未选择收集或物理缺失的权重列引用/缺失清单” (already complete under `MODELS_REFERENCED_NOT_DOWNLOADED` and Increment 2.50). Do not officialize “商业再分发许可缺口按1C仅提示” if that would re-qualify `FONT_REDISTRIBUTION_FACT` or s5d “再分发/执行许可分开.” Do not invent an App Group runtime, a secret-store, or a paid API. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs.
