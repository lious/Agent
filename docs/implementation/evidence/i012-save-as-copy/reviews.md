# Increment 3.97 reviews

## Review 1 — plan binding
s5b already writes that Save As offers a new project copy
(defaulting to fork a new projectId) and saving the current
project to a new location (keeping the id and explicitly
switching the binding). Increment 3.19 officialized only
silent-overwrite and named-version identity, and explicitly left
these two clauses unofficialized. Increment 3.10
ExplicitSaveAdmission officializes library saveManaged versus
already-bound saveBoundPackage, not these Save As copy modes.
I-014 fork-new-projectId officializes import/restore forks, not
Save As copies. The third 3.19 leftover, that named versions do
not recopy large media, is already complete under Increment 3.11
CheckpointIdentityAdmission together with 3.19's
named-version-is-a-checkpoint-pin identity, and is not
re-qualified here.

## Review 2 — acceptance gates
A new project copy is admitted only when it forks a new
projectId; keeping the existing id is
SAVE_AS_COPY_REQUIRES_NEW_PROJECT_ID. Relocate is admitted only
when it keeps the existing projectId and makes an explicit
binding switch; a missing switch is
SAVE_AS_BINDING_SWITCH_REQUIRED, and forking a new id on
relocate is SAVE_AS_RELOCATE_KEEPS_PROJECT_ID. An unknown kind is
SAVE_AS_COPY_KIND_UNKNOWN. documentWrites stays 0. user_version
stays 9. InversePatch kind stays restoreSnapshot.

## Review 3 — non-claims
I-012 stays partial and is not marked complete. Existing I-012
remainingAcceptance wording is not silently rewritten. I-005
remainingAcceptance is unchanged. I-006 and I-007
remainingAcceptance stay empty. I-008 remainingAcceptance is
unchanged. I-025, I-026, and I-038 stay partial. Counts stay
0/62/12/13. No Flutter widget tree, no StoragePort runtime, no
I-014 RestoreService, and no WAL-checkpoint runtime. Increments
3.19, 3.10, and 3.11 are not re-qualified. I-014 import/restore
fork-new-projectId and named-version media recopy are not
re-qualified. Increments 3.74–3.94 are not requalified. I-035,
I-055, I-059, I-060, and I-061 stay planned. V-006, V-014, V-020,
and V-026 stay unmet. I-037 remainingAcceptance stays empty and
the FTS remainingScope sentence is unchanged. I-010 and I-023 are
not this slice.
