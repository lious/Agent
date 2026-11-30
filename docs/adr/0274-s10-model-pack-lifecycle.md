# ADR 0274 — DEV model-pack load/ready/drain/unload and memory-budget admission

Status: accepted Increment 3.75 plan plus DEV/interface implementation.
Base 461bd043d29451e96da0327257e1e3461a54b02c was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s10 model-pack lifecycle v1](../studio/spec/s10-model-pack-lifecycle-v1.md)
and the remainder of the s10.md 模型管理 sentence deferred by ADR 0273.

This increment binds independent pointer states load/ready/drain/unload
on the existing generic studio_model_install module, refuses unload
while a pointer is busy, and admits reserved peak RAM as
weights+KV+temp buffers+media panel, never file size. A feature that
requires ready may run only when every required pack is in that state.
Manual editing stays possible (ADR 0237). A missing or not-ready local
model must not auto-promote to a paid cloud job (s8u).

This uses synthetic fixtures and declared accounts only. It does not
download production weights, map real weights into process memory, open
a real inference runtime, invent a profiler or product UI, or mark
V-008–V-013 or V-015–V-018 passed. I-030 remains partial.
