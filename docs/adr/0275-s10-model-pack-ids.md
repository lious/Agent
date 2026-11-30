# ADR 0275 — Official Studio pack-id bindings and install-vs-ABI amendment

Status: accepted Increment 3.77 plan plus DEV/interface implementation.
Base 1094420dff675bc5e5276c2ec99db0586f0967e2 was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s10 model pack-id bindings v1](../studio/spec/s10-model-pack-ids-v1.md).

This increment officializes Studio pack ids for models already named in
s8o / s8r / s8s / s8t, using the existing s8o `name@1.0.0` convention,
and wires already-official feature entrypoints to the shared
studio_model_install module. RNNoise stays built-in and has no pack id.
`MODEL_NOT_INSTALLED` is distinguished from `MODEL_ABI_UNVERIFIED`.
Official suites are amended to that contract, not silently rewritten.
Manual editing stays possible (ADR 0237). A missing local model is not
auto-promoted to a paid cloud job (s8u).

This does not invent a run-model surface, attach a ready requirement,
download production weights, open a real inference runtime, or mark
V-008–V-014 or V-015–V-018 passed. I-043–I-050 remain partial.
