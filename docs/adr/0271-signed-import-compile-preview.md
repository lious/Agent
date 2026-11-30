# ADR 0271 — DEV compile preview/diff of loaded admitted steps

Status: accepted Increment 3.72 plan plus DEV/interface implementation.
Base 55794673be2cd87ae4e7b985d45ea4c1dae1492f was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [signed import compile preview v1](../studio/spec/s8f-signed-import-compile-preview-v1.md)
and the s8f.md execute(compiled) sentence that preview/diff is emitted
before any CommandCoordinator revision CAS.

t158u unblocks this leftover after Increment 3.71 landed DEV load of
admitted steps by contentHash. Preview is an App-owned API over that
load: same-namespace ACL and current-grant rights apply, and the
returned steps come from the exact stored bytes.
Acknowledgment still installs nothing and is not execution approval.
This increment does not apply a CraftProposal or call CommandCoordinator.
It does not instantiate production FTS/RAG or rewrite frozen I-036
fts5Enabled==false assertions.
I-037 remains partial.
