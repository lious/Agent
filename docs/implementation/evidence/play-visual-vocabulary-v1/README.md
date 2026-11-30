# Increment 3.87 evidence — play visual vocabulary DEV bindings

Official plan: `docs/studio/spec/play-visual-vocabulary-v1.md`
ADR: `docs/adr/0285-play-visual-vocabulary.md`

This slice fills the missing role-card / scene-marker / script-binding
component-interface contract from already-written art-design and
crew/LARP design constraints, then lands DEV bindings on existing
`studio_play` types. It is not an 8L PlayRecipe, not I-038, not
RTC, not schema v10, and not a FoundationApp four-zone rewrite.

## Tests

- `packages/studio_play/test/play_visual_vocabulary_test.dart`
- frozen `packages/studio_play/test/crew_play_test.dart` and
  `packages/studio_play/test/mystery_play_test.dart`
- `tools/tests/test_play_visual_vocabulary.py`
