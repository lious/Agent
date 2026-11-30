# Increment 4.30 evidence — workbench product chrome and 12D semantic tree

Official plans:

- `docs/studio/spec/s1-workbench-product-chrome-v1.md`
- `docs/studio/spec/s12d-clip-layer-semantic-tree-v1.md`

ADR: `docs/adr/0314-workbench-chrome-and-semantic-tree.md`

This slice writes the missing implementable component interfaces for the
already-planned finished workbench chrome and the 12D clip/layer
alternatives, then lands DEV bindings. FoundationApp is not rewritten
into a four-zone product UI. I-055 stays planned. Increments 3.86
(Look / three-view) and 3.87 (role-card / scene-marker) are already
official and are not reopened. This is not VoiceOver/TalkBack, not
V-026=gltf-preview, and not NeRF/3DGS.

## Tests

- `packages/studio_editor_ui/test/workbench/product_chrome/workbench_product_chrome_test.dart` (6)
- `packages/studio_editor_ui/test/accessibility/clip_layer_semantic_tree_test.dart` (6)
- frozen `packages/studio_editor_ui/test/accessibility/i055_accessibility_actions_test.dart`
- frozen `packages/studio_editor_ui/test/workbench/visual_language/i025_workbench_visual_language_test.dart`
- `tools/tests/test_workbench_chrome_and_semantic_tree.py` (2)

Official new counts: document 2 / SDK 12 / UI 0.
