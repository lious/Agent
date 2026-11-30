# Increment 3.91 evidence — s4 P1/P2 speed-mapping / reverse / freeze display

Official plan: `docs/studio/spec/s4-speed-mapping-display-v1.md`
ADR: `docs/adr/0289-s4-speed-mapping-display.md`

This slice fills the missing s4 P1/P2 speed-mapping, reverse, and
freeze availability display component-interface contract from
already-written s4 and ADR 0123 constraints, then lands display-only
DEV bindings. It does not open I-007 remapping or nest runtimes,
implement P2, mark I-007 complete, or rewrite FoundationApp chrome.

## Tests

- `packages/studio_document/test/nle/retime/speed_mapping_display_test.dart`
- frozen I-007 retime/nest suite
- `tools/tests/test_s4_speed_mapping_display.py`
