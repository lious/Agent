# s1a cross-App subject/region/operation recheck DEV API v1 (Increment 4.10)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base a8d8e395427516e2e001c990dcb7fcfd0f32f851 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the
already-written s1a 「多App/归档」 leftover 「跨App按目标主体/地区/操作重检」.
Source: s1a row 「多App/归档」.

The same row's 「未选择收集或物理缺失的权重列引用/缺失清单」 is already
complete under `MODELS_REFERENCED_NOT_DOWNLOADED` in
`packages/studio_document/lib/resource_closure.dart` and Increment
2.50 packMode / `missingExternalRefs` / `omission.impact=reproGeneration`
(ADR 0149, `project_archive.dart` `_modelOmissions`, and
`i013_unpackable_manifest_test.dart`). That leftover is not
officialized or re-qualified here.

Increment 3.35 officializes only LicenseProvenanceAdmission
(upstream conditions, model name is not a hash, trusted-config
role, no self-selected personal exemption). Increment 3.13
officializes SharedLibraryAdmission. `workspace_test.dart` and
I-001 officialize host-profile / session isolation
(「两App同asset字节但session不可互读」). Those isolation bounds
are not this slice and are not re-qualified here.

This increment does not invent an App Group runtime, a secret-store,
a billing runtime, quote/apply, or a paid API, and does not
download production weights. It does not officialize
「商业再分发许可缺口按1C仅提示」. I-001 stays partial and is not
marked complete. Existing I-001 remainingAcceptance wording is
not silently rewritten.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize inventing an
App Group or license-evaluation runtime, downloading production
weights, or claiming real-device, paid-API, or store-release
acceptance.

`CrossAppRecheckAdmission.admit()`:

- admits a cross-App path only when the target subject, region,
  and operation were explicitly rechecked
- a path that is not a cross-App move, or an unknown kind, is
  `CROSS_APP_RECHECK_KIND_UNKNOWN`
- crossing without a target-subject recheck, or with an empty
  target subject, is `CROSS_APP_SUBJECT_RECHECK_REQUIRED`
- crossing without a target-region recheck, or with an empty
  target region, is `CROSS_APP_REGION_RECHECK_REQUIRED`
- crossing without a target-operation recheck, or with an empty
  target operation, is `CROSS_APP_OPERATION_RECHECK_REQUIRED`
- `i001Requalified`, `sharedLibraryRequalified`,
  `workspaceIsolationRequalified`, `licenseProvenanceRequalified`,
  `modelsReferencedRequalified`, `packModeRequalified`,
  `fontRedistributionRequalified`,
  `commercialRedistributionOfficialized`, `appGroupRuntimeInvented`,
  `secretStoreInvented`, `paidApiCalled`, `jobArchivalInvented`,
  and `quoteApplyStarted` stay false

The admission does not evaluate whether a given C/H/D/T/Q/R/A/O
operation is substantively permitted. It only requires that the
target subject, region, and operation were rechecked.

## P2 — official entry

`packages/studio_cross_app_recheck_probe/lib/cross_app_recheck_admission.dart`

`tools/spikes/cross_app_recheck/README.md` points at the Dart
admission. `run_probe.py` and `run_qualification.py` are not
opened as a claimed qualification.

## P3 — tests

`packages/studio_cross_app_recheck_probe/test/license/s1a_cross_app_recheck_test.dart`

`tools/tests/test_s1a_cross_app_recheck.py` checks the plan, ADR,
task-status bindings, and frozen remainingAcceptance hashes.

## P4 — task-status

I-001 remains partial. I-001 remainingAcceptance
(flutter analyze/dart test零错误；两App同asset字节但session不可互读；
runner未知任务非零退出) is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 and I-012
remainingAcceptance hashes stay frozen. I-033
「真实资金对账仍未打开」 stays listed. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked.
