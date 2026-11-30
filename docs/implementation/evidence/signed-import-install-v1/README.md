# Increment 3.68 — official durable-installation plan supplement

Base `501d6859ed9a634562270f05d374b9594f4a250a` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

t158u unblocked this leftover, which [Increment 3.67](../i037-residual-inventory)
could only inventory under a narrower grant. Official A6 preview/acknowledgment
still installs nothing. This increment officializes
[signed import install v1](../../../studio/spec/s8f-signed-import-install-v1.md)
and ADR 0267: an opt-in DEV SkillShelf may persist an already-verified pack
only after a separate one-use App-UI install gesture. Unsigned packs cannot
be installed as verified. Installation must not enlarge privileges, write
ProjectDocument, change user_version (stays 9), or open FTS.

This increment lands the official binding only. A matching implementation was
drafted and tested locally, then reverted and left uncommitted, because frozen
official 3.63–3.67 suites run `git diff --name-only` against earlier increment
SHAs and require an empty `apps/`, `packages/`, `native/`, `fixtures/`, and
`pubspec.lock` result. Those tests are not rewritten here. LICENSE.core and
historical contracts stay byte-identical.

This is not production installation, production publisher-root provisioning,
production FTS/RAG, or cross-namespace ShareGrant qualification.
fullA6AcceptanceComplete remains true only in the 3.66 contract.
I-037 remains partial. T-4 / the overall program stay unfinished.
Frozen I-036 `fts5Enabled==false` assertions are not rewritten.

Official checks:

- `tools/tests/test_signed_import_install.py`
- existing residual, A6, and combined contract tests
- the historical acceptance suite (still 5 pass / 1 known remainingAcceptance
  inequality, not rewritten)
