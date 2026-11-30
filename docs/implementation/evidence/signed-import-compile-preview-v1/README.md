# Increment 3.72 — DEV compile preview/diff of loaded admitted steps

Base `55794673be2cd87ae4e7b985d45ea4c1dae1492f` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[signed import compile preview v1](../../../studio/spec/s8f-signed-import-compile-preview-v1.md)
and ADR 0271: an App-owned DEV compile preview/diff of already-admitted
FilmCraft steps from an already-installed verified pack, keyed only by
that pack's contentHash. Same-namespace ACL and current-grant rights
apply. Document patch groups and commands stay empty; inverseKind is
`restoreSnapshot`. Acknowledgment still installs nothing and is not
execution approval. The preview grants no execution authority and does
not write ProjectDocument. This increment does not apply a CraftProposal
or call CommandCoordinator. ToolRuntime, Budget, Upload, License, and
Portrait gates remain required before a later apply.

This does not instantiate production FTS/RAG, create `craft_fts`, or rewrite
frozen I-036 `fts5Enabled==false` assertions. The original remainingScope
sentence 「签名包导入与 FTS 召回仍未打开」 is kept. This is not production
installation, production publisher roots, or cross-namespace ShareGrant
qualification. fullA6AcceptanceComplete remains true only in the 3.66
contract. I-037 remains partial. T-4 / the overall program stay unfinished.

Official checks:

- `packages/studio_assets` `preview_test.dart` (5), `load_test.dart` (5),
  `retrieve_test.dart` (7), `installer_test.dart` (8), and existing
  `importer_test.dart`
- `dart analyze packages/studio_assets` (0 errors / 0 warnings)
- `dart format --output=none --set-exit-if-changed` on the touched Dart files
- `tools/tests/test_signed_import_compile_preview.py`
- existing load, retrieve, residual, A6, combined, 3.68 plan, and 3.69 impl
  contract tests
- the historical acceptance suite (still 5 pass / 1 known remainingAcceptance
  inequality, not rewritten)
