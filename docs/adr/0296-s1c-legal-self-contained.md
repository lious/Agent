# ADR 0296 — Official 1C a package must not be labeled legally self-contained

## Status

Accepted for Increment 4.12 as a distinct already-specified 1C leftover on the 「归档/资产」 row: a package must not be labeled “合法自包含.” Technical `sourceCompleteness=selfContained` is not a legal redistribution claim. Increment 3.32, Increment 3.35, and Increment 4.11 explicitly left this sentence unofficial. This is not a re-qualification of `FONT_REDISTRIBUTION_FACT`, I-033 「不代表许可grant」, Increment 2.50 packMode / `sourceCompleteness`, Increment 3.41 OutputAssuranceAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 3.35 LicenseProvenanceAdmission, Increment 4.10 CrossAppRecheckAdmission, Increment 4.11 OperationImplicationAdmission, or I-001 session isolation. The already-complete leftover 「商业再分发许可缺口按1C仅提示，不剔除用户选定收集的字节」 is not officialized or re-qualified here. I-013 stays partial and is not marked complete. Existing I-013 remainingAcceptance wording is not silently rewritten or cleared. I-001 「两App同asset字节但session不可互读」 and I-003 「namespace越界读写=0」 are not cleared. I-033 「真实资金对账仍未打开」 stays listed. A packing runtime, paid API, quote/apply, generation, or job-archival runtime is not invented. Increments 3.35, 3.32, 4.11, 4.10, 3.13, 3.40, 3.39, 3.22, 3.24, ADR 0099, ADR 0152, 3.30, 3.99, 2.50 packMode, 3.06, ADR 0098, I-033, I-042, I-053, 2.57, 3.00, 3.41, and I-040 poll are not re-qualified. Schema v10 is not merged. Project `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. I-001, I-003, I-004, I-005, I-011, I-012, I-013, I-014, I-024, I-025, I-026, I-027, I-029, I-033, I-040, I-042, I-053, and I-054 stay partial and are not marked complete. `fullTaskComplete` stays false. `fullTasksCompleted` stays 0. `run_probe.py` and `run_qualification.py` are not opened as a claimed qualification.

## Decision

1C states that user-selected collected bytes are not excluded solely for a commercial license gap, and that the resulting package must not be labeled “合法自包含.” The collection/no-strip half is already official and is not taken here. Technical `sourceCompleteness=selfContained` remains the Increment 2.50 / s5d packed-source predicate and is not reinterpreted as a legal claim.

This increment officializes only the legal-label bound as a DEV-PURE `LegalSelfContainedAdmission` compiler at the official entry path `packages/studio_legal_self_contained_probe/lib/legal_self_contained_admission.dart`:

- `legalSelfContainedLabel` is admitted when the package is not labeled legally self-contained (`legallySelfContained=false`). The technical `sourceCompleteness` string is echoed and is not recomputed.
- An unknown kind is `LEGAL_SELF_CONTAINED_KIND_UNKNOWN`, even if a legal self-containment claim is also present.
- Labeling the package “合法自包含,” including when `sourceCompleteness` is `selfContained`, is `LEGAL_SELF_CONTAINED_FORBIDDEN`.
- `fontRedistributionRequalified`, `i033GrantRequalified`, `sourceCompletenessRequalified`, `packModeRequalified`, `outputAssuranceRequalified`, `commercialRedistributionOfficialized`, `operationImplicationRequalified`, `licenseExecutionRequalified`, `paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`, and `packingRuntimeInvented` stay false.

`tools/spikes/legal_self_contained/README.md` points at the Dart admission; `run_probe.py` and `run_qualification.py` are not opened. Existing `FONT_REDISTRIBUTION_FACT`, I-033 grant wording, Increment 2.50 `sourceCompleteness`, Increment 3.41, Increment 3.32, and Increment 4.11 suites are not rewritten. “已获授权” and “已通过商店审核” labels are not officialized here.

## Consequences

The 1C “禁止标合法自包含” bound is officialized at this admission. I-013 remainingAcceptance job-archival and packing labels stay listed, so I-013 stays partial and is not marked complete. 87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked. T-4 and the overall program stay not done.

## Evidence

`docs/implementation/evidence/i013-legal-self-contained/`.

## Follow-up

The next increment should pick a still-doable leftover that is not already officialized and does not invent a deferred runtime. Do not re-qualify this legal-self-contained admission, `FONT_REDISTRIBUTION_FACT`, I-033 「不代表许可grant」, Increment 2.50 packMode / `sourceCompleteness`, Increment 3.41 OutputAssuranceAdmission, Increment 3.32 LicenseExecutionAdmission, Increment 4.11 OperationImplicationAdmission, Increment 3.35, or Increment 4.10. Do not officialize “商业再分发许可缺口按1C仅提示，不剔除用户选定收集的字节” (already complete). First-check s1a “免费获客也不能自动视为非商业” and “用户本人创作权利与运营方权利分别评估.” Do not invent a paid API, a secret-store, or a packing runtime. Do not return to the exhausted I-013 packing / session / omitted-history cluster. Do not invent I-013 job archival. Do not start quote/apply or paid APIs.
