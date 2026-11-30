# Increment 3.92 evidence — I-006 video muted/solo and TrimPlanner display

Official plan: `docs/studio/spec/s3-track-edit-availability-display-v1.md`
ADR: `docs/adr/0290-s3-track-edit-availability-display.md`

This slice fills the missing I-006 leftover display
component-interface contract from already-written s3 and ADR 0128
constraints, then lands display-only DEV bindings. It does not open
video muted/solo on SetTrackState, add a TrimPlanner runtime,
invent a new invert algebra, silently break sync, mark I-006
complete, or rewrite FoundationApp chrome.

## Tests

- `packages/studio_document/test/nle/track_edit_availability_display_test.dart`
- frozen I-006 sync-lock bounds suite
- `tools/tests/test_s3_track_edit_availability_display.py`
