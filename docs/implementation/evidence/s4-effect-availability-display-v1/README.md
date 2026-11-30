# Increment 3.90 evidence — EffectRegistry / transition availability display

Official plan: `docs/studio/spec/s4-effect-availability-display-v1.md`
ADR: `docs/adr/0288-s4-effect-availability-display.md`

This slice fills the missing EffectRegistry / transition availability
display component-interface contract from already-written s4 / s8f /
s13b and art-design fx-domain constraints, then lands display-only
DEV bindings. It does not invent a full unregulated filter suite,
open a lumaWipe / I-059 / I-060 / 4B runtime, mark I-008 complete,
or rewrite FoundationApp chrome.

## Tests

- `packages/studio_document/test/effects/effect_availability_display_test.dart`
- frozen I-008 unsupported-technique and leftover-acceptance suites
- `tools/tests/test_s4_effect_availability_display.py`
