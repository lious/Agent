# ADR 0273 — DEV generic model-pack install and update module

Status: accepted Increment 3.74 plan plus DEV/interface implementation.
Base bd6c229b512af6cab5fb953c2b2440088f684e55 was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s10 model-pack install v1](../studio/spec/s10-model-pack-install-v1.md)
and the s10.md 模型管理 row.

t166u binds model-dependent features to an installed pack, sliced resume,
and use-only-after verify→installed. t167u binds download and update as
one shared generic module, and requires every required pack of a
multi-model feature to be installed before that feature may be used.
A missing requirement is `MODEL_NOT_INSTALLED` and is named; a partial
set must not run. Manual editing stays possible (ADR 0237). A missing
local model must not auto-promote to a paid cloud job (s8u).

This increment uses synthetic fixture packs only. It does not download
production weights, open a real inference runtime, or mark V-008–V-013
or V-015–V-018 passed. load/ready/drain/unload remain a later slice.
It does not write ProjectDocument, instantiate production FTS/RAG, or
rewrite frozen I-036 fts5Enabled==false assertions.
I-030 remains partial.
