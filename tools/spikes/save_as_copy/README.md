I-012 / s5b Save As copy and relocate admission (Increment 3.97)
lives in `packages/studio_save_as_copy_probe` as
`SaveAsCopyAdmission`.

A new project copy defaults to fork a new projectId. Saving the
current project to a new location keeps the id and requires an
explicit binding switch.

This directory does not host a Flutter widget tree, a StoragePort
runtime, or an I-014 RestoreService. Increment 3.19
SaveAsNamedVersionAdmission, Increment 3.10 ExplicitSaveAdmission,
Increment 3.11 CheckpointIdentityAdmission, I-014 import/restore
fork-new-projectId, and named-version media recopy are not
re-qualified. I-012 stays partial. Existing I-012
remainingAcceptance wording is not cleared.
