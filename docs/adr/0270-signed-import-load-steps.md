# ADR 0270 — DEV shelf load of whitelisted steps by contentHash

Status: accepted Increment 3.71 plan plus DEV/interface implementation.
Base 47f2f0b6a663d6dbe59598560028500231dce082 was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [signed import load v1](../studio/spec/s8f-signed-import-load-v1.md)
and the s8f.md sentence that a deterministic compiler loads full
whitelisted steps by contentHash.

t158u unblocks this leftover after Increment 3.70 landed DEV retrieve
summaries. Load is an App-owned API: only an already-installed verified
contentHash is accepted, same-namespace ACL and current-grant rights
apply, and the returned steps come from the exact stored bytes.
The caller cannot substitute steps or envelope bytes.
Acknowledgment still installs nothing and is not execution approval.
This increment does not apply a CraftProposal or write ProjectDocument.
It does not instantiate production FTS/RAG or rewrite frozen I-036
fts5Enabled==false assertions.
I-037 remains partial.
