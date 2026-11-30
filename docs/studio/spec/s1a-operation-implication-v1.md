# s1a C does not imply H/D, A does not imply self-hosting, O does not reverse-authorize a weight run DEV API v1 (Increment 4.11)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 62b0f60aa08d5a0fc9f928d03fc3f919935a5da7 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「商业再分发许可缺口按1C仅提示，不剔除用户选定收集的字节」
is already complete and is not officialized or re-qualified here.
`FONT_REDISTRIBUTION_FACT` in `packages/studio_document/lib/resource_closure.dart`
records redistribution facts as warnings (hints), including when
`embedAllowed` is false, and does not strip those font bytes from
the closure. Increment 3.32 `LicenseExecutionAdmission` (ADR 0231)
officializes the 1C execution side: a commercial-license gap must
not auto-switch models, relabel HTTP 403, cancel a running job,
drop candidates, or trigger a paid retry. s5d 「再分发/执行许可分开」
already writes that restricted or unknown components may be
user-selected for collection with a risk list and must not be
auto-included. 1C 「归档/资产」 already writes that user-selected
collected bytes are not excluded solely for a commercial license
gap, and that default `referencesOnly` is a volume or portability
design, not a license disable. `_packsBlob` / Increment 2.50
`packMode` decide packing by role and volume, not by license
exclusion; `confirmedCollection` packs the user-confirmed set.
`resource_admission_test.dart` keeps opaque font bytes and never
strips them to pass a renderer gate. Officializing that leftover
would only wrap those contracts, or invent a packing runtime,
so it is not taken.

This fills the missing component-interface contract for the
already-written s1a 「操作」 leftover 「C允许不推出H/D，A不推出自托管，O不反向授权违规运行权重」.
Source: s1a row 「操作」.

Increment 3.32 officializes only license-execution side effects.
Increment 3.35 officializes provenance and trusted-role issuance.
Increment 4.10 officializes cross-App subject, region, and
operation recheck. Those bounds are not this slice and are not
re-qualified here. This increment does not evaluate whether a
C/H/D/T/Q/R/A/O operation is substantively permitted, does not
open a paid API or vendor-offer verification runtime, and does
not invent an inference or weight-run runtime. It does not
officialize 「禁止标合法自包含」. I-013 stays partial and is not
marked complete. Existing I-013 remainingAcceptance wording is
not silently rewritten. I-033 「真实资金对账仍未打开」 stays listed.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize inventing a paid
API, a generation runtime, or a packing runtime, downloading
production weights, or claiming real-device, paid-API, or
store-release acceptance.

`OperationImplicationAdmission.admit()`:

- admits a commercial operation when no forbidden implication is
  claimed (`hostingImplied`, `distributionImplied`,
  `selfHostingImplied`, and `weightRunReverseAuthorized` stay
  false)
- an unknown kind or an operation outside C/H/D/T/Q/R/A/O is
  `OPERATION_IMPLICATION_KIND_UNKNOWN`
- treating an admitted C as also authorizing H is
  `C_DOES_NOT_IMPLY_H`
- treating an admitted C as also authorizing D is
  `C_DOES_NOT_IMPLY_D`
- treating an admitted A as also authorizing self-hosting is
  `A_DOES_NOT_IMPLY_SELF_HOSTING`
- treating an admitted O as reverse-authorizing a disallowed
  weight run is `O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN`

`fontRedistributionRequalified`, `licenseExecutionRequalified`,
`licenseProvenanceRequalified`, `crossAppRecheckRequalified`,
`modelsReferencedRequalified`, `packModeRequalified`,
`commercialRedistributionOfficialized`,
`legallySelfContainedOfficialized`, `paidApiCalled`,
`jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`,
and `appGroupRuntimeInvented` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-operation-implication/`.
ADR 0295.
