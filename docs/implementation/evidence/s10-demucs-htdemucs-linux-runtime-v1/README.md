# Increment 4.49 — official Linux htdemucs run path and V-010 probe

Base `a3eac54acb6ad353a9b868575eb8271b66ce1dac` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 demucs-htdemucs Linux runtime v1](../../../studio/spec/s10-demucs-htdemucs-linux-runtime-v1.md)
and ADR 0332 under t189u / t190u, continuing the same model and feature
as Increment 4.48 (`demucs-htdemucs@1.0.0` / I-047 / V-010):

- official facebookresearch/demucs v4.0.1 (source revision
  `ef66d254cd6d558e207eeff2c4b8d053db2e77dd`) and CPU torch are
  installed outside the git work tree
- `tools/spikes/demucs/studio-demucs-run` loads the already-installed
  official pack through the shared `studio_model_install` module
  (sha256-verified; no re-download in this slice)
- FFmpeg decodes to f32 stereo 44.1 kHz; official `apply_model` runs
  with `shifts=0`, product policy 6 s / 25% overlap, and the official
  7.8 s Transformer segment cap (the checkpoint's own `model.segment`)
- single official `htdemucs`, not `htdemucs_ft`; same official global
  gain path; residual reported and not claimed zero; two-stem
  accompaniment is `original−vocals` and is labeled as containing
  residual; the original is not overwritten
- already-planned `tools/spikes/demucs/run_probe.py` and
  `tools/acceptance/cases/v010.py` are officialized
- `V010_GATE_UNMET` stays in force; a missing pack is
  `MODEL_NOT_INSTALLED`; a missing runtime is `MODEL_ABI_UNVERIFIED`
- the next pack is not started; `rnnoise@1.0.0` is not invented;
  Whisper leftovers are not continued; weights are not committed;
  `LICENSE.core` is untouched; `user_version` stays 9

Objective V-010 measurements on this Linux cloud host (see
`v010-report.json`), on a constructed-truth known mix (synthetic
drums/bass/other plus an espeak-ng English vocal):

- mean SI-SDR improvement ≈ 24.16 dB (drums ≈ 22.20 dB, bass ≈ 16.97
  dB, other ≈ 28.63 dB, vocals ≈ 28.85 dB); all stems and the mean
  meet ≥ 3 dB
- output had no NaN or clip
- reconstruction-with-residual relative RMS was 0 (≤ 1e-5)
- four-stem residual relative RMS ≈ 0.0434 was reported and not
  claimed zero; length was preserved; the original file was not
  overwritten
- wall time ≈ 5.64 s for 9.0 s of audio (RTF ≈ 0.63) on CPU torch
  2.15.0+cpu
- the 10-clip subjective median was not invented and was not measured

V-010 remainingAcceptance is therefore unmet. V-010 stays blocked.
I-047 stays partial. This is not a pass claim.

Official checks:

- `packages/studio_audio_tools` `htdemucs_linux_runtime_test.dart`
- frozen I-047 `i047_stem_denoise_lock_test.dart` and
  `i047_deepfilter_test.dart` are not rewritten and still pass
- `dart analyze packages/studio_audio_tools packages/studio_model_install`
  (0 errors / 0 warnings)
- `tools/tests/test_s10_demucs_htdemucs_linux_runtime.py`
- frozen 4.48 `tools/tests/test_s10_demucs_htdemucs_official_pack.py`
  still passes
- `python tools/spikes/demucs/run_probe.py --profile SMALL-AI-linux-cloud
  --report artifacts/acceptance/V-010.json`
