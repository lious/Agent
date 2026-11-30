# ADR 0292 — Official s5b Save As copy forks a new projectId, and relocate keeps the id only with an explicit binding switch (I-012 leftover)

Status: accepted Increment 3.97 plan plus DEV-PURE admission implementation.
Base `95627fb7304730c373d3da315b0a49c25c5236fe` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s5b Save As copy and relocate DEV API v1](../studio/spec/s5b-save-as-copy-v1.md).

s5b already writes that Save As offers a new project copy
(defaulting to fork a new projectId) and saving the current
project to a new location (keeping the id and explicitly
switching the binding). Increment 3.19 officialized only
silent-overwrite and named-version identity, and explicitly left
these two clauses unofficialized. Increment 3.10
ExplicitSaveAdmission officializes library `saveManaged` versus
already-bound `saveBoundPackage`, not these Save As copy modes.
I-014 fork-new-projectId officializes import/restore forks, not
Save As copies. The third 3.19 leftover, that named versions do
not recopy large media, is already complete under Increment 3.11
CheckpointIdentityAdmission (`CHECKPOINT_MEDIA_RECOPY_FORBIDDEN`)
together with 3.19's named-version-is-a-checkpoint-pin identity,
and is not re-qualified here.

## Decision

1. Admit `saveAsCopy` only when it forks a new projectId. A copy
   that keeps the existing projectId is
   `SAVE_AS_COPY_REQUIRES_NEW_PROJECT_ID`.
2. Admit `saveAsRelocate` only when it keeps the existing
   projectId and makes an explicit binding switch. Keeping the
   id without that switch is `SAVE_AS_BINDING_SWITCH_REQUIRED`.
   Relocate must not fork a new projectId
   (`SAVE_AS_RELOCATE_KEEPS_PROJECT_ID`).
3. Do not reopen Increments 3.19, 3.10, or 3.11. Do not
   re-qualify I-014 fork-new-projectId. Do not invent a Flutter
   widget tree, a StoragePort runtime, or an I-014 RestoreService.
   I-012 remains partial. Existing I-012 remainingAcceptance
   wording is not silently rewritten. `user_version` stays 9.
   InversePatch kind stays `restoreSnapshot`.

## Consequences

A later official I-012 slice may open a StoragePort runtime or an
I-014 RestoreService after those surfaces are officially opened
and the user consents. This increment does not open them,
download production weights, or mark I-012 complete.
