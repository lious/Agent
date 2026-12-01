# Increment 4.72 evidence — editor model catalog and gated-token wiring

Timezone: Asia/Shanghai (UTC+8).

This directory records the editor business-layer and UI wiring for the
official twelve-pack catalog and the V-017 gated Hugging Face token
entry. No weights or tokens are stored here. V-017 stays unpinned and
blocked.

## Artifacts

- `contract.json`
- `reviews.md` — plan binding, acceptance gates, non-claims

## Dart

`EditorModelCatalogController` and `ModelPackManagerPanel` in
`packages/studio_editor_ui/lib/model_pack_manager.dart`.
