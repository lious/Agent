# Increment 3.75 — DEV model-pack load/ready/drain/unload and memory-budget admission

Base `461bd043d29451e96da0327257e1e3461a54b02c` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 model-pack lifecycle v1](../../../studio/spec/s10-model-pack-lifecycle-v1.md)
and ADR 0274, binding the remainder of the s10.md 模型管理 sentence that
Increment 3.74 deferred:

- load/ready/drain/unload are independent pointer states on the existing
  generic `packages/studio_model_install` module
- busy must not unload the pointer
- reserved peak RAM is weights + KV + temporary buffers + the media panel;
  file size is not peak RAM
- a feature that requires ready may be used only when every required pack
  is in that state; a miss is named and is not substituted
- manual editing stays possible (ADR 0237); a missing or not-ready local
  model is not auto-promoted to a paid cloud job (s8u)

This uses synthetic fixtures and declared accounts only. It does not
download production weights, map real weights into process memory, open
a real inference runtime, invent a profiler or product UI, or mark
V-008–V-013 or V-015–V-018 passed. This does not instantiate production
FTS/RAG or rewrite frozen I-036 `fts5Enabled==false` assertions. The
original remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is kept
on I-037. user_version stays 9. I-030 and I-037 remain partial. T-4 /
the overall program stay unfinished. Increment 3.74 is not requalified.

Official checks:

- `packages/studio_model_install` `model_pack_lifecycle_test.dart` (8)
  and existing `model_pack_install_test.dart` (10)
- `dart analyze packages/studio_model_install` (0 errors / 0 warnings)
- `dart format --output=none --set-exit-if-changed` on the package
- `tools/tests/test_s10_model_pack_lifecycle.py`
- the historical acceptance suite (still 5 pass / 1 known remainingAcceptance
  inequality, not rewritten)
