# ADR 0295 — Official s1a admitting C does not imply H or D, A does not imply self-hosting, and O does not reverse-authorize a weight run

## Status

Accepted for Increment 4.11 as a distinct already-specified s1a leftover on the 「操作」 row: admitting C does not imply H or D, admitting A does not imply self-hosting, and admitting O does not reverse-authorize a disallowed weight run. This is not a re-qualification of Increment 3.32 LicenseExecutionAdmission, Increment 3.35 LicenseProvenanceAdmission, Increment 4.10 CrossAppRecheckAdmission, I-001 session isolation, `FONT_REDISTRIBUTION_FACT`, or Increment 2.50 packMode. The first-check leftover 「商业再分发许可缺口按1C仅提示，不剔除用户选定收集的字节」 is already complete under `FONT_REDISTRIBUTION_FACT`, Increment 3.32 LicenseExecutionAdmission, and s5d 「再分发/执行许可分开」, and is not officialized or re-qualified here. 「禁止标合法自包含」 is not officialized. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 stays listed. A paid API, quote/apply, generation, inference, or job-archival runtime is not invented. Increments 3.35, 3.32, 4.10, 3.13, 3.40, 3.39, 3.22, 3.24, ADR 0099, ADR 0152, 3.30, 3.99, 2.50 packMode, 3.06, ADR 0098, I-033, I-042, I-053, 2.57, 3.00, and I-040 poll are not re-qualified. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

s1a states that C may be allowed without also authorizing H or D, that A does not authorize self-hosting, and that O does not reverse-authorize a disallowed weight run. Redistribution-hint and license-execution bounds are already official and are not taken here.

This increment officializes only that operation-implication bound as a DEV-PURE `OperationImplicationAdmission` compiler at the official entry path `packages/studio_operation_implication_probe/lib/operation_implication_admission.dart`:

- `operationImplication` is admitted when the operation is one of C/H/D/T/Q/R/A/O and no forbidden implication is claimed (`hostingImplied=false`, `distributionImplied=false`, `selfHostingImplied=false`, `weightRunReverseAuthorized=false`).
- An unknown kind or an operation outside that set is `OPERATION_IMPLICATION_KIND_UNKNOWN`.
- Treating an admitted C as also authorizing H is `C_DOES_NOT_IMPLY_H`.
- Treating an admitted C as also authorizing D is `C_DOES_NOT_IMPLY_D`.
- Treating an admitted A as also authorizing self-hosting is `A_DOES_NOT_IMPLY_SELF_HOSTING`.
- Treating an admitted O as reverse-authorizing a disallowed weight run is `O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN`.
- `fontRedistributionRequalified`, `licenseExecutionRequalified`, `licenseProvenanceRequalified`, `crossAppRecheckRequalified`, `modelsReferencedRequalified`, `packModeRequalified`, `commercialRedistributionOfficialized`, `legallySelfContainedOfficialized`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, and `appGroupRuntimeInvented` stay false.

`tools/spikes/operation_implication/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing Increment 3.32, Increment 3.35, Increment 4.10, `resource_closure.dart`, and Increment 2.50 suites are not rewritten.

## Consequences

The s1a operation-implication bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-operation-implication/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this operation-implication admission, Increment 3.32 LicenseExecutionAdmission, Increment 3.35 LicenseProvenanceAdmission, Increment 4.10 CrossAppRecheckAdmission, I-001 session isolation, `FONT_REDISTRIBUTION_FACT`, or Increment 2.50 packMode. Do not officialize “商业再分发许可缺口按1C仅提示，不剔除用户选定收集的字节” (already complete under `FONT_REDISTRIBUTION_FACT`, Increment 3.32, and s5d “再分发/执行许可分开”). First-check 1C “禁止标合法自包含” against `FONT_REDISTRIBUTION_FACT`, I-033 “不代表许可grant,” technical `sourceCompleteness=selfContained`, and Increment 3.41 OutputAssuranceAdmission; if officializing it would only wrap those, stop honestly and first-check s1a “免费获客也不能自动视为非商业” and “用户本人创作权利与运营方权利分别评估.” Do not invent a paid API, a secret-store, or a packing runtime. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs.
