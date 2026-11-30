# Increment 3.85 evidence — FilmCraft DEV operator mapping

Official plan: `docs/studio/spec/s8f-filmcraft-operator-mapping-v1.md`
ADR: `docs/adr/0283-s8f-filmcraft-operator-mapping.md`

This slice maps already-admitted FilmCraft toolIds onto existing
CraftSkillCompiler proposal slots after the 3.72 compile preview.
`previewCompiled` stays empty. The mapping does not apply a
CraftProposal, call CommandCoordinator, write ProjectDocument, start
paid generation, or mark I-037 complete.

## Tests

- `packages/studio_assets/test/skills/signed_import/operator_mapping_test.dart`
- frozen `packages/studio_assets/test/skills/signed_import/preview_test.dart`
- frozen compile-safety and I-036 suites (from the repository root)
- `tools/tests/test_s8f_filmcraft_operator_mapping.py`
