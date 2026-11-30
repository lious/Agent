# s1a free acquisition is not automatically non-commercial, and creator and operator rights are evaluated separately DEV API v1 (Increment 4.13)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 350175c8e6fefc58a37c1886ae5a0e01d863b41b was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the
already-written s1a 「适用主体」 leftovers 「免费获客也不能自动视为非商业」
and 「用户本人创作权利与运营方权利分别评估」.
Source: s1a row 「适用主体」.

This leftover is not a wrap of the four first-check contracts:

- Increment 3.35 `LicenseProvenanceAdmission` officializes trusted-
  config issuance of an operator role and refuses a request that
  self-selects a personal exemption (`PERSONAL_EXEMPTION_SELF_SELECTED`).
  That is a role-issuance bound, not a classification of free
  user-acquisition, and not a split between the end-user's own
  creative rights and the operator's rights.
- Increment 4.11 `OperationImplicationAdmission` officializes that
  admitting C does not imply H or D, admitting A does not imply
  self-hosting, and admitting O does not reverse-authorize a
  disallowed weight run. It does not classify acquisition or
  split rights-holders.
- Increment 4.12 `LegalSelfContainedAdmission` officializes that a
  package must not be labeled legally self-contained. It is a
  package-label bound, not a subject-classification bound.
- I-033 「不代表许可grant」 is the billing/execution scope limit
  that a receipt or approval is not a license grant. It is not a
  commercial-classification or rights-holder split.

This increment does not evaluate whether a C/H/D/T/Q/R/A/O
operation is substantively permitted, does not invent a
`CommercialUseContext` or billing runtime, and does not open a
paid API. I-013 stays partial and is not marked complete.
Existing I-013 remainingAcceptance wording is not silently
rewritten. I-033 「真实资金对账仍未打开」 stays listed.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize inventing a paid
API, a billing runtime, or a packing runtime, downloading
production weights, or claiming real-device, paid-API, or
store-release acceptance.

`SubjectClassificationAdmission.admit()`:

- admits a subject classification only when free user-acquisition
  is not automatically treated as non-commercial and the
  end-user's own creative rights are evaluated separately from
  the operator's rights (`freeAcquisitionTreatedAsNonCommercial=false`,
  `creatorAndOperatorRightsEvaluatedSeparately=true`)
- an unknown kind is `SUBJECT_CLASSIFICATION_KIND_UNKNOWN`, even
  if a forbidden classification is also present
- automatically treating free user-acquisition as non-commercial
  is `FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL`
- evaluating the end-user's own creative rights and the
  operator's rights as a single assessment is
  `CREATOR_AND_OPERATOR_RIGHTS_MUST_BE_SEPARATE`

`licenseProvenanceRequalified`, `operationImplicationRequalified`,
`legalSelfContainedRequalified`, `i033GrantRequalified`,
`crossAppRecheckRequalified`, `paidApiCalled`,
`jobArchivalInvented`, `quoteApplyStarted`, `secretStoreInvented`,
`packingRuntimeInvented`, and `billingRuntimeInvented` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-subject-classification/`.
ADR 0297.
