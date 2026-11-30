# ADR 0277 — Remaining official pack ids and ready gates on existing entrypoints

Status: accepted Increment 3.79 plan plus DEV/interface implementation.
Base `e5fe328f7195472f269913a8039a3282ca4f6a57` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s10 remaining pack ids and ready gates v1](../studio/spec/s10-model-pack-ready-gates-v1.md).

This increment officializes `deepfilternet3@1.0.0`,
`scunet-color-real-psnr@1.0.0`, `cosyvoice3-0.5b-2512@1.0.0`,
`openvoice-v2@1.0.0`, and `qwen3-1.7b@1.0.0` from names already
written in official plans. RNNoise stays built-in and has no pack id.
Already-official 3.77 feature entrypoints now also require the
corresponding pack to be in the `ready` state
(`MODEL_PACK_NOT_READY`). Those entrypoints remain the DEV run-model
paths the official sessions already describe and still use synthetic
fixtures only. This is not a real inference runtime and not a
production weight download.
