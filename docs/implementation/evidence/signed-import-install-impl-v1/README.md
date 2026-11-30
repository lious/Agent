# Increment 3.69 — runtime-tree amendment and DEV SkillShelf implementation

Base `4b1a85504e164ac304e282b34342cb1e47e24615` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

ADR 0268 amends the increment-local runtime-tree `git diff --name-only`
assertions in the 3.63–3.68 official suites so each check is scoped to that
increment's landing commit. Those checks remain valid historical evidence
that those past increments did not edit the runtime tree. They no longer
forbid later official `packages/` work. LICENSE.core hash checks and
historical-contract hash checks stay current-tree checks. Frozen I-036
`fts5Enabled==false` assertions are not rewritten. The 3.68 install evidence
contract is left unchanged and still records that 3.68 did not land runtime.

This increment then implements the already-official
[install v1](../../../studio/spec/s8f-signed-import-install-v1.md) DEV
SkillShelf interface: an opt-in shelf may persist an already-verified pack
only after a separate one-use App-UI install gesture. Acknowledgment still
installs nothing. Unsigned packs cannot be installed as verified.
Installation does not enlarge privileges, write ProjectDocument, change
user_version (stays 9), or open FTS.

This is not production installation, production publisher-root provisioning,
production FTS/RAG, or cross-namespace ShareGrant qualification.
fullA6AcceptanceComplete remains true only in the 3.66 contract.
I-037 remains partial. T-4 / the overall program stay unfinished.

Official checks:

- `packages/studio_assets` `installer_test.dart` (8) and existing
  `importer_test.dart`
- `dart analyze packages/studio_assets` (0 errors / 0 warnings)
- `dart format --output=none --set-exit-if-changed` on the touched Dart files
- `tools/tests/test_signed_import_install_impl.py`
- existing residual, A6, combined, combined-plan, and 3.68 plan tests
  (after the increment-scoped amendment)
- the historical acceptance suite (still 5 pass / 1 known remainingAcceptance
  inequality, not rewritten)
