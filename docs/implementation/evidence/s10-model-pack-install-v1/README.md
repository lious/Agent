# Increment 3.74 — DEV generic model-pack install and update module

Base `bd6c229b512af6cab5fb953c2b2440088f684e55` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 model-pack install v1](../../../studio/spec/s10-model-pack-install-v1.md)
and ADR 0273, binding the s10.md 模型管理 row plus t166u and t167u:

- download and update are one shared generic module in
  `packages/studio_model_install`, reused by model-dependent features
- download goes to staging; sliced/chunked transfer resumes after an
  interruption; signed manifest + sha256 verify promotes to installed
- a failed verify or insufficient disk isolates the bad pack and keeps
  the previous version
- a feature that requires several models may be used only when every
  required pack is installed; a miss is `MODEL_NOT_INSTALLED` and is named
- manual editing stays possible while a model is missing (ADR 0237)
- a missing local model is not auto-promoted to a paid cloud job (s8u)

This uses synthetic fixture packs only. It does not download production
weights, open a real inference runtime, or mark V-008–V-013 or
V-015–V-018 passed. load/ready/drain/unload remain a later slice. This
does not instantiate production FTS/RAG, create `craft_fts`, or rewrite
frozen I-036 `fts5Enabled==false` assertions. The original remainingScope
sentence 「签名包导入与 FTS 召回仍未打开」 is kept on I-037. user_version
stays 9. I-030 and I-037 remain partial. T-4 / the overall program stay
unfinished.

Official checks:

- `packages/studio_model_install` `model_pack_install_test.dart` (10)
- `dart analyze packages/studio_model_install` (0 errors / 0 warnings)
- `dart format --output=none --set-exit-if-changed` on the new package
- `tools/tests/test_s10_model_pack_install.py`
- the historical acceptance suite (still 5 pass / 1 known remainingAcceptance
  inequality, not rewritten)
