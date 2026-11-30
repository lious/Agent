# ADR 0272 — DEV pinned-upgrade diff for installed FilmCraft packs

Status: accepted Increment 3.73 plan plus DEV/interface implementation.
Base 7f846ed48d50a2c345926da62004c57e972b0981 was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [signed import upgrade v1](../studio/spec/s8f-signed-import-upgrade-v1.md)
and the s8f.md sentences that a skill upgrade needs an explicit diff and
recompile, and that a later library update must not rewrite a hand-tuned
timeline.

t158u unblocks this leftover after Increment 3.72 landed DEV compile
preview/diff. Upgrade comparison is an App-owned API over a caller
pinned identity and an already-installed candidate contentHash.
Acknowledgment still installs nothing and is not execution approval.
This increment does not apply a CraftProposal or call CommandCoordinator.
It does not write ProjectDocument or invent a params/recipe schema.
It does not instantiate production FTS/RAG or rewrite frozen I-036
fts5Enabled==false assertions.
I-037 remains partial.
