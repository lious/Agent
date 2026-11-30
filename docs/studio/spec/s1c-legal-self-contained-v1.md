# 1C a package must not be labeled legally self-contained DEV API v1 (Increment 4.12)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base e755c70d32fdcd9884a3d69fee0276a444632d18 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the
already-written 1C 「归档/资产」 leftover 「禁止标合法自包含」.
Source: s1c row 「归档/资产」. Increment 3.32, Increment 3.35,
and Increment 4.11 explicitly left this sentence unofficial.

This leftover is not a wrap of the four first-check contracts:

- `FONT_REDISTRIBUTION_FACT` records font redistribution facts
  as warnings. It does not admit or refuse a “合法自包含” label.
- I-033 「不代表许可grant」 is the billing/execution scope limit
  that a receipt, approval, or paid POST is not a license grant.
  It is not an archive or package label.
- Technical `sourceCompleteness=selfContained` (Increment 2.50 /
  s5d) means the required edit/render sources, including the
  font closure, are packed. s5d already says a finished ZIP is
  not enough to call sources complete. That predicate is not a
  legal redistribution claim, and this admission does not
  recompute it.
- Increment 3.41 `OutputAssuranceAdmission` refuses output
  guarantees of exclusivity, copyrightability, or
  non-infringement. It does not speak to a package legal
  self-containment label.

The already-complete leftover 「商业再分发许可缺口按1C仅提示，不剔除用户选定收集的字节」
is not officialized or re-qualified here. Increment 4.11
`OperationImplicationAdmission` is not re-qualified. This
increment does not invent a packing runtime, a NOTICE or risk-
list writer, a paid API, or a job-archival coordinator. I-013
stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-033
「真实资金对账仍未打开」 stays listed. I-033 「不代表许可grant」
is inspected only and is not re-qualified.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize inventing a
packing runtime, downloading production weights, or claiming
real-device, paid-API, or store-release acceptance. “已获授权”
and “已通过商店审核” labels are not officialized here, so I-033
grant wording and store-release claims stay closed.

`LegalSelfContainedAdmission.admit()`:

- admits a technical sourceCompleteness value only when the
  package is not labeled legally self-contained
  (`legallySelfContained=false`; the technical completeness
  string is echoed and not recomputed)
- an unknown kind is `LEGAL_SELF_CONTAINED_KIND_UNKNOWN`,
  even if a legal self-containment claim is also present
- labeling the package “合法自包含,” including when
  `sourceCompleteness` is `selfContained`, is
  `LEGAL_SELF_CONTAINED_FORBIDDEN`

`fontRedistributionRequalified`, `i033GrantRequalified`,
`sourceCompletenessRequalified`, `packModeRequalified`,
`outputAssuranceRequalified`,
`commercialRedistributionOfficialized`,
`operationImplicationRequalified`,
`licenseExecutionRequalified`, `paidApiCalled`,
`jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, and `packingRuntimeInvented` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-legal-self-contained/`.
ADR 0296.
