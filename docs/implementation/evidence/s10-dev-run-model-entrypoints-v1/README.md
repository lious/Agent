# Increment 3.80 evidence — DEV run-model entrypoints

Official plan: `docs/studio/spec/s10-dev-run-model-entrypoints-v1.md`
ADR: `docs/adr/0278-s10-dev-run-model-entrypoints.md`

This slice lands DEV run-model entrypoints for MobileSAM, SAM2,
BiRefNet, DeepFilterNet3, SCUNet, CosyVoice3, OpenVoiceV2, and Qwen
on already-official sessions, with install and ready gates and
synthetic fixtures only. It is not a real inference runtime and does
not download production weights.
