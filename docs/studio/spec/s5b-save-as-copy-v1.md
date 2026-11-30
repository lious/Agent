# s5b Save As copy and relocate DEV API v1 (Increment 3.97)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base 95627fb7304730c373d3da315b0a49c25c5236fe was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the two
already-written s5b Save As leftovers that Increment 3.19
explicitly left unofficialized: a new project copy defaults to
fork a new projectId, and saving the current project to a new
location keeps the id and requires an explicit binding switch.
Source: s5b row 「另存为/命名版本」.

Increment 3.19 officialized only silent-overwrite and
named-version identity (`SILENT_OVERWRITE_FORBIDDEN`,
`NAMED_VERSION_NOT_FORK`, `NAMED_VERSION_NOT_ROLLBACK`). It left
these copy/relocate clauses unofficialized. They are not already
complete under Increment 3.10 ExplicitSaveAdmission (library
`saveManaged` versus already-bound `saveBoundPackage`) or under
I-014 import/restore fork-new-projectId.

The third 3.19 leftover, 「命名版本不复制大媒体」, is already
complete under Increment 3.11 CheckpointIdentityAdmission
(`CHECKPOINT_MEDIA_RECOPY_FORBIDDEN`) together with Increment
3.19's rule that a named version is a label pin of an immutable
checkpoint. This increment does not re-qualify that bound.

This is not a Flutter widget tree, not a StoragePort runtime, not
an I-014 RestoreService, and not a re-qualification of Increments
3.19, 3.10, or 3.11. I-012 stays partial and is not marked
complete. Existing I-012 remainingAcceptance wording is not
silently rewritten.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize inventing a
StoragePort runtime, a Flutter widget tree, or an I-014
RestoreService, writing a ProjectDocument, or claiming
real-device, paid-API, or store-release acceptance.

`SaveAsCopyAdmission.admit()`:

- admits `saveAsCopy` (新工程副本) only when it forks a new
  projectId. Keeping the existing projectId on a copy is refused
- admits `saveAsRelocate` (将当前工程保存到新位置) only when it
  keeps the existing projectId and makes an explicit binding
  switch. Keeping the id without that switch is refused.
  Relocate must not fork a new projectId
- does not reopen Increment 3.19 SaveAsNamedVersionAdmission,
  Increment 3.10 ExplicitSaveAdmission, or Increment 3.11
  CheckpointIdentityAdmission
- does not re-qualify I-014 import/restore fork-new-projectId
- does not re-qualify 「命名版本不复制大媒体」
- does not write ProjectDocument. `user_version` stays 9.
  InversePatch kind stays `restoreSnapshot`

## P2 — errors

- `SAVE_AS_COPY_REQUIRES_NEW_PROJECT_ID` — a new project copy
  keeps the existing projectId instead of forking a new one
- `SAVE_AS_BINDING_SWITCH_REQUIRED` — a relocate keeps the id
  but does not make an explicit binding switch
- `SAVE_AS_RELOCATE_KEEPS_PROJECT_ID` — a relocate forks a new
  projectId instead of keeping the existing id
- `SAVE_AS_COPY_KIND_UNKNOWN` — the kind is not `saveAsCopy` or
  `saveAsRelocate`

## P3 — tests

1. A new project copy that forks a new projectId is admitted; a
   copy that keeps the existing projectId is refused.
2. Relocate is admitted only when it keeps the id and makes an
   explicit binding switch; missing the switch, or forking a new
   id, is refused.
3. Increments 3.19, 3.10, and 3.11 stay closed; I-014
   fork-new-projectId and named-version media recopy are not
   re-qualified; no Flutter widget tree, StoragePort runtime, or
   I-014 RestoreService is invented; `user_version` stays 9.
   Frozen Increment 3.19 / 3.10 / 3.11 suites are re-run and not
   rewritten.

## P4 — landing

I-012 remains partial and is not marked complete. Existing I-012
remainingAcceptance wording is not silently rewritten. I-005
remainingAcceptance is unchanged. I-006 and I-007 remainingAcceptance
stay empty. I-008 remainingAcceptance is unchanged. I-025, I-026,
and I-038 remain partial. The I-037 remainingScope sentence
「签名包导入与 FTS 召回仍未打开」 is kept. Counts stay 0/62/12/13.
