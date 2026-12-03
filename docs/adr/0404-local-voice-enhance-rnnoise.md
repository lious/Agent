# ADR 0404 — Local RNNoise Voice Enhance (8.02)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 8.02
- Baseline tip before cherry-pick: `b7e84d2e9362161b1e0858808d0d7676346a62f1`
- Source commit (teammate clone, unchanged): `a976ede370aa1db0f346a6ab0ff05d381ed73fc4`

## Context

Creators frequently need podcast / interview denoise before LUFS loudness
(6.04) and export. Cloud denoise APIs are out of scope; we need a **local
open-source** path that stays honest about inference vs DSP fallback and
never ships model weights in git.

## Decision

1. **Web-safe Dart contracts** in `packages/studio_audio_dsp` (`VoiceEnhance*`
   presets / request / result / `UnavailableVoiceEnhancer`): zero `dart:io`,
   no claim of inference they did not run; DSP-only fallback must set
   `performsModelInference=false`.
2. **Linux local runner** `tools/local_audio_ai/enhance_voice.py` +
   `run_e2e_verify.sh`: FFmpeg `arnndn` with **Xiph RNNoise** official
   `std.rnnn` cached outside the repo at `/workspace/models/audio/`
   (`engineId=ffmpeg-arnndn-xiph-rnnoise-std`). Explicit
   `--allow-dsp-fallback` is required for any non-model path.
3. **Honesty boundaries**: this increment proves the Linux cloud box
   end-to-end path. Desktop/mobile true-device backends, store packaging,
   and paid commercial denoise APIs remain **unverified / not claimed**.

## Consequences

Parent verification must re-run analyze, package tests, and the real E2E
script. Workbench UI wiring for the enhancer is deferred to a later
assembly increment.
