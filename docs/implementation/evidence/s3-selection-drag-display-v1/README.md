# Increment 3.94 evidence — I-005 selection and drag display

Official plan: `docs/studio/spec/s3-selection-drag-display-v1.md`
ADR: `docs/adr/0291-s3-selection-drag-display.md`

This slice fills the missing I-005 / s3 selection and drag
display component-interface contract from already-written s3, s5a,
ADR 0046, and Increment 1.24 constraints, then lands display-only
DEV bindings. It does not invent a mobile gesture runtime, OS
clipboard, or auto-close, re-qualify Increment 3.02
CommandClampAdmission or the frozen s3 1/30-second suites, mark
I-005 complete, silently clear remaining I-005 remainingAcceptance
labels, or rewrite FoundationApp chrome.

## Tests

- `packages/studio_document/test/nle/selection_drag_display_test.dart`
- frozen Increment 2.82 `i005_off_frame_grid_link_offset_test.dart`
- frozen s3 1/30-second `s3_opened_matrix_test.dart`
- `tools/tests/test_s3_selection_drag_display.py`
