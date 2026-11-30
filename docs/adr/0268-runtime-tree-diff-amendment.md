# ADR 0268 — Increment-local runtime-tree diffs do not freeze later official work

Status: accepted Increment 3.69 official amendment, then DEV SkillShelf
implementation of the already-bound 3.68 install interface.
Base 4b1a85504e164ac304e282b34342cb1e47e24615 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The 3.63–3.68 official suites used `git diff --name-only <prior-sha>` against
the current tree and required an empty `apps/`, `packages/`, `native/`,
`fixtures/`, and `pubspec.lock` result. That was increment-local evidence
that those past increments did not edit the runtime tree. It is not a product
contract forbidding later official runtime work.

This amendment keeps those checks as historical evidence by scoping each
runtime-tree diff to the landing commit of that increment (`git diff
--name-only <base> <landed>`). LICENSE.core hash checks and historical
contract hash checks stay current-tree checks and are not dropped. Frozen
I-036 `fts5Enabled==false` assertions and the historical acceptance-suite
strict-equality failure are not rewritten.

The 3.68 `test_signed_import_install.py` current-tree `exists()` checks for
unlanded shelf sources are likewise scoped to commit
`4b1a85504e164ac304e282b34342cb1e47e24615`, so 3.68 remains plan-only
historically without blocking the official implementation.

This increment then implements the already-official 3.68 DEV SkillShelf
binding. Acknowledgment still installs nothing. This is not production
installation, production publisher roots, production FTS/RAG, or
cross-namespace ShareGrant qualification. I-037 remains partial.
