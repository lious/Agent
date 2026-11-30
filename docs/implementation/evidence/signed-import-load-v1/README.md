# Increment 3.71 — DEV SkillShelf load of admitted steps by contentHash

Base `47f2f0b6a663d6dbe59598560028500231dce082` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[signed import load v1](../../../studio/spec/s8f-signed-import-load-v1.md)
and ADR 0270: an App-owned DEV load of already-admitted FilmCraft steps
from an already-installed verified pack, keyed only by that pack's
contentHash. Same-namespace ACL and current-grant rights apply. The
caller cannot supply envelope bytes or substituted steps.
Acknowledgment still installs nothing and is not execution approval.
Loaded steps grant no execution authority and do not write
ProjectDocument. This increment does not apply a CraftProposal or call
CommandCoordinator.

This does not instantiate production FTS/RAG, create `craft_fts`, or rewrite
frozen I-036 `fts5Enabled==false` assertions. The original remainingScope
sentence 「签名包导入与 FTS 召回仍未打开」 is kept. This is not production
installation, production publisher roots, or cross-namespace ShareGrant
qualification. fullA6AcceptanceComplete remains true only in the 3.66
contract. I-037 remains partial. T-4 / the overall program stay unfinished.

Official checks:

- `packages/studio_assets` `load_test.dart` (5), `retrieve_test.dart` (7),
  `installer_test.dart` (8), and existing `importer_test.dart`
- `dart analyze packages/studio_assets` (0 errors / 0 warnings)
- `dart format --output=none --set-exit-if-changed` on the touched Dart files
- `tools/tests/test_signed_import_load.py`
- existing retrieve, residual, A6, combined, 3.68 plan, and 3.69 impl contract tests
- the historical acceptance suite (still 5 pass / 1 known remainingAcceptance
  inequality, not rewritten)
