# tools/spikes/demucs — official Linux htdemucs run path (Increment 4.49)

Already-planned s8r / V-010 bindings:

- `setup_runtime.sh` — install official facebookresearch/demucs v4.0.1
  (`ef66d254cd6d558e207eeff2c4b8d053db2e77dd`) and CPU torch outside
  the git work tree. Does not download weights.
- `studio_demucs_run.py` — Linux run path: FFmpeg decode to f32 stereo
  44.1 kHz, load the already-installed official
  `demucs-htdemucs@1.0.0` checkpoint, run official
  `demucs.apply.apply_model` with shifts=0, product policy 6 s / 25%
  overlap, and the official Transformer segment cap 7.8 s (the
  checkpoint's own `model.segment`). Single `htdemucs`, not
  `htdemucs_ft`. Same official global-gain path as `separate.py`; no
  per-stem peak-normalize; original file is never overwritten; NaN /
  clip / shortened output / zero edge weights / double latency
  compensation error instead of silent pad. Four-stem residual energy
  is reported and is not claimed zero. Two-stem accompaniment is
  `original−vocals` and is labeled as containing residual.
- `run_probe.py` — objective V-010 probe on a constructed-truth known
  mix. The 10-clip subjective median is not invented.

The runner does not download weights. The Dart loader
`HtdemucsLinuxRuntime` reuses `packages/studio_model_install`,
verifies the pinned sha256, and re-downloads through the shared module
only when the pin is missing or the digest fails.

Default wrapper after setup:

`/workspace/toolchains/demucs-runtime/bin/studio-demucs-run`
