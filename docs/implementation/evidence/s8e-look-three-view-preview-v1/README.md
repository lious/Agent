# Increment 3.86 evidence — Look / three-view DEV preview

Official plan: `docs/studio/spec/s8e-look-three-view-preview-v1.md`
ADR: `docs/adr/0284-s8e-look-three-view-preview.md`

This slice fills the missing Look / three-view component-interface
contract from already-written s8e constraints and lands DEV
bindings. Missing sides are marked missing and are not presented
as real captures. I-004 attach stays unopened. I-036 stays
partial. This is not a Flutter pixel widget tree and not a
FoundationApp four-zone rewrite.

## Tests

- `packages/studio_assets/test/assets/character_versions/i036_look_three_view_preview_test.dart`
- frozen I-036 character binding and pack-library suites (from the
  repository root)
- `tools/tests/test_s8e_look_three_view_preview.py`
