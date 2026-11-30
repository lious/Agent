# ADR 0269 — DEV shelf retrieve after official SkillShelf install

Status: accepted Increment 3.70 plan plus DEV/interface implementation.
Base 1b207458f5167f69fc1606292d137ec1c9eb9886 was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [signed import retrieve v1](../studio/spec/s8f-signed-import-retrieve-v1.md)
and the `retrieve(query)` sketch in s8f.md.

t158u unblocks this leftover after Increment 3.69 landed the DEV SkillShelf
install interface. Retrieve is an App-owned recall of already-installed
verified packs: same-namespace ACL, current-grant rights filter, literal
tag/title match, top 3, 1200-byte UTF-8 summary bound. It does not instantiate production FTS/RAG, create `craft_fts`, or rewrite frozen I-036 `fts5Enabled==false` assertions. Acknowledgment still installs nothing.
Hits grant no execution authority and do not enlarge privileges. I-037 remains partial.
