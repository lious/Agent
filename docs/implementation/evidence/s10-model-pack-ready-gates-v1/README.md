# Increment 3.79 — Remaining official pack ids and ready gates

Base `e5fe328f7195472f269913a8039a3282ca4f6a57` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 remaining pack ids and ready gates v1](../../../studio/spec/s10-model-pack-ready-gates-v1.md)
and ADR 0277. New catalog ids: deepfilternet3@1.0.0,
scunet-color-real-psnr@1.0.0, cosyvoice3-0.5b-2512@1.0.0,
openvoice-v2@1.0.0, qwen3-1.7b@1.0.0. RNNoise still has no pack id.
Already-official 3.77 entrypoints now require the corresponding pack
to be ready (`MODEL_PACK_NOT_READY`). Those entrypoints remain the DEV
run-model paths the official sessions already describe and still use
synthetic fixtures only. Increments 3.74–3.78 are not requalified.

Official checks: Dart tests for studio_model_install plus amended
I-043 / I-046–I-050 suites; `dart analyze`; `dart format`;
`tools/tests/test_s10_model_pack_ready_gates.py`; the historical
acceptance suite (still 5 pass / 1 known remainingAcceptance
inequality, not rewritten).
