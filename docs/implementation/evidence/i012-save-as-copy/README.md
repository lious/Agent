# Increment 3.97 evidence — I-012 Save As copy and relocate

Official plan: `docs/studio/spec/s5b-save-as-copy-v1.md`
ADR: `docs/adr/0292-s5b-save-as-copy.md`

This slice fills the missing I-012 / s5b Save As copy and relocate
component-interface contract for the leftovers Increment 3.19
explicitly left unofficialized, then lands a DEV-PURE admission
binding. A new project copy defaults to fork a new projectId.
Saving the current project to a new location keeps the id and
requires an explicit binding switch. Named-version media recopy
remains the Increment 3.11 bound and is not re-qualified. This
slice does not reopen Increments 3.19, 3.10, or 3.11, invent a
Flutter widget tree, StoragePort runtime, or I-014 RestoreService,
or mark I-012 complete.

## Tests

- `packages/studio_save_as_copy_probe/test/storage/save/i012_save_as_copy_test.dart`
- frozen Increment 3.19 / 3.10 / 3.11 admission suites
- `tools/tests/test_s5b_save_as_copy.py`
