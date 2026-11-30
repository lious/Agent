# Increment 3.73 — DEV pinned-upgrade diff of installed FilmCraft packs

Base `7f846ed48d50a2c345926da62004c57e972b0981` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[signed import upgrade v1](../../../studio/spec/s8f-signed-import-upgrade-v1.md)
and ADR 0272: an App-owned DEV upgrade diff of a caller-supplied pinned
identity against an already-installed candidate contentHash. A changed
hash requires explicit recompile. A later library update must not
silently rewrite a pinned contentHash or a hand-tuned timeline.
Acknowledgment still installs nothing and is not upgrade approval.
The diff grants no execution authority and does not write
ProjectDocument. This increment does not invent a params/recipe schema,
apply a CraftProposal, or call CommandCoordinator.

This does not instantiate production FTS/RAG, create `craft_fts`, or rewrite
frozen I-036 `fts5Enabled==false` assertions. The original remainingScope
sentence 「签名包导入与 FTS 召回仍未打开」 is kept. This is not production
installation, production publisher roots, or cross-namespace ShareGrant
qualification. fullA6AcceptanceComplete remains true only in the 3.66
contract. I-037 remains partial. T-4 / the overall program stay unfinished.

Official checks:

- `packages/studio_assets` `upgrade_test.dart` (4), `preview_test.dart` (5),
  `load_test.dart` (5), `retrieve_test.dart` (7), `installer_test.dart` (8),
  and existing `importer_test.dart`
- `dart analyze packages/studio_assets` (0 errors / 0 warnings)
- `dart format --output=none --set-exit-if-changed` on the touched Dart files
- `tools/tests/test_signed_import_upgrade.py`
- existing compile-preview, load, retrieve, residual, A6, combined, 3.68
  plan, and 3.69 impl contract tests
- the historical acceptance suite (still 5 pass / 1 known remainingAcceptance
  inequality, not rewritten)
