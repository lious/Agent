# Increment 3.70 — DEV SkillShelf retrieve

Base `1b207458f5167f69fc1606292d137ec1c9eb9886` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[signed import retrieve v1](../../../studio/spec/s8f-signed-import-retrieve-v1.md)
and ADR 0269: an App-owned DEV recall of already-installed verified packs
from the official SkillShelf. Matching is literal title/tag/use text with
same-namespace ACL and current-grant rights filter, at most three hits,
and a 1200-byte UTF-8 summary bound. Acknowledgment still installs nothing.
Hits grant no execution authority.

This does not instantiate production FTS/RAG, create `craft_fts`, or rewrite
frozen I-036 `fts5Enabled==false` assertions. The original remainingScope
sentence 「签名包导入与 FTS 召回仍未打开」 is kept. This is not production
installation, production publisher roots, or cross-namespace ShareGrant
qualification. fullA6AcceptanceComplete remains true only in the 3.66
contract. I-037 remains partial. T-4 / the overall program stay unfinished.

Official checks:

- `packages/studio_assets` `retrieve_test.dart` (7), `installer_test.dart` (8),
  and existing `importer_test.dart`
- `dart analyze packages/studio_assets` (0 errors / 0 warnings)
- `dart format --output=none --set-exit-if-changed` on the touched Dart files
- `tools/tests/test_signed_import_retrieve.py`
- existing residual, A6, combined, 3.68 plan, and 3.69 impl contract tests
- the historical acceptance suite (still 5 pass / 1 known remainingAcceptance
  inequality, not rewritten)
