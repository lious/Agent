# ADR 0278 — DEV run-model entrypoints for catalogued Studio packs

Status: accepted Increment 3.80 plan plus DEV/interface implementation.
Base `9f860b35b7b5924d424d4969945ceac6ab6ab326` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s10 DEV run-model entrypoints v1](../studio/spec/s10-dev-run-model-entrypoints-v1.md).

This increment officializes DEV run-model entrypoints on already-
official sessions for MobileSAM, SAM2, BiRefNet, DeepFilterNet3,
SCUNet, CosyVoice3, OpenVoiceV2, and Qwen, using the pack ids bound
in Increments 3.77 and 3.79. Each path requires install and ready,
uses synthetic fixtures only, and does not claim real inference.
RNNoise stays built-in. Existing I-047 denoise, I-048 RealESRGAN,
I-050 CosyVoice2, and I-030 Fake/fail-closed ports are not replaced.
This is not a production weight download and not V-task qualification.
