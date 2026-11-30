# ADR 0267 — DEV durable-installation interface after official A6

Status: accepted Increment 3.68 official plan supplement only.
Implementation is specified and not landed in this increment.
Base 501d6859ed9a634562270f05d374b9594f4a250a was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [signed import install v1](../studio/spec/s8f-signed-import-install-v1.md),
signed import v1 S4:212–216, and s10 SkillPackage privilege non-enlargement.

t158u unblocks this leftover, which Increment 3.67 could only inventory under
a narrower grant. Official A6 preview/acknowledgment still installs nothing. Acknowledgment still installs nothing.
A separate, opt-in SkillShelf plus one-use App-UI install gesture is the
bound DEV durability interface for an already-verified pack. This is not
production installation, production publisher-root provisioning, production
FTS/RAG, cross-namespace ShareGrant, or tool-approval. Frozen I-036
`fts5Enabled==false` assertions are not rewritten.

The implementation is not committed here because frozen official 3.63–3.67
suites assert an empty `git diff` of `apps/`, `packages/`, `native/`,
`fixtures/`, and `pubspec.lock` against Increments 3.63–3.66. Those tests
are not rewritten in 3.68. I-037 remains partial.
