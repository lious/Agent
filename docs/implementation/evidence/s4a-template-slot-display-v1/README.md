# Increment 3.89 evidence — TemplateSlot safeRect / license / pin-upgrade display

Official plan: `docs/studio/spec/s4a-template-slot-display-v1.md`
ADR: `docs/adr/0287-s4a-template-slot-display.md`

This slice fills the missing 4A TemplateSlot safeRect, license, and
pin-upgrade display component-interface contract from already-written
s4a and art-design prefab-domain constraints, then lands display-only
DEV bindings. It does not invent ImageDocument operators, mark I-026
complete, open I-004 attach or V-003, or rewrite FoundationApp chrome.

## Tests

- `packages/studio_image_editor/test/graphics/prefab/template_prefab_display_test.dart`
- frozen I-026 layer-template and graphics-library suites
- `tools/tests/test_s4a_template_slot_display.py`
