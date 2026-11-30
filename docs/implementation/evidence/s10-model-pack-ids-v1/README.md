# Increment 3.77 — Official Studio pack-id bindings and install-vs-ABI amendment

Base `1094420dff675bc5e5276c2ec99db0586f0967e2` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 model pack-id bindings v1](../../../studio/spec/s10-model-pack-ids-v1.md)
and ADR 0275: Studio pack ids for models already named in s8o/s8r/s8s/s8t,
an official distinction between `MODEL_NOT_INSTALLED` and
`MODEL_ABI_UNVERIFIED`, and wiring of already-official feature entrypoints
to the shared `packages/studio_model_install` module.

RNNoise stays built-in and has no pack id. This increment does not invent
a run-model surface or attach a ready gate. Official suites are amended
to the new contract, not silently rewritten. Manual editing stays possible.
A missing local model is not auto-promoted to a paid cloud job. Increments
3.74 and 3.75 are not requalified.

Official checks: Dart interface tests for studio_model_install (18),
I-046 (4), I-047 (4), I-048 (4), I-049, I-050, and I-043 (3);
`dart analyze` on the touched packages; `dart format`;
`tools/tests/test_s10_model_pack_ids.py`; the historical acceptance
suite (still 5 pass / 1 known remainingAcceptance inequality, not rewritten).
