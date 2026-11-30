# s10 official Linux htdemucs run path and V-010 probe bindings v1 (Increment 4.49)

Status: official PLAN plus an implementation slice.
Base `a3eac54acb6ad353a9b868575eb8271b66ce1dac` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment continues the same
model and feature as Increment 4.48: `demucs-htdemucs@1.0.0` for I-047 /
V-010. It is not an RNNoise, typography, XD v1.8, schema v10, or I-004
attach slice, and it does not continue Whisper leftovers.

## R1 — scope and non-claims

This increment officializes the already-planned s8r Linux htdemucs run
path that
[s10 demucs-htdemucs official pack pin v1](s10-demucs-htdemucs-official-pack-pin-v1.md)
recorded as missing, and implements that path so it loads the
already-installed official pack through the shared
`packages/studio_model_install` module. Feature code must not invent a
second downloader. The pack is not re-downloaded unless the pin is
missing or the pinned digest fails.

It does not start the next pack, does not invent `rnnoise@1.0.0`, does
not open paid APIs or paid cloud jobs, does not invent the 10-clip
subjective median, does not claim cross-backend bit-exact, and does
not mark V-010 or I-047 complete unless official remainingAcceptance
is actually met. `user_version` stays 9. `LICENSE.core` is not
touched. Weight files and torch/demucs caches are not committed.

## R2 — official runtime pin

s8o: “人声分离：demucs-htdemucs@1.0.0 … 桌面Torch worker首选”.
s8r: FFmpeg decode → f32 stereo 44.1 kHz → model domain `[1, 2, T]`;
htdemucs output `[1, 4, 2, T]` with fixed labels drums/bass/other/vocals;
single official htdemucs, not `htdemucs_ft`; Transformer segment
official cap 7.8 s; initial product policy 6 s / 25% overlap;
`shifts=0`; do not claim cross-backend bit-exact; same global gain, no
per-stem peak-normalize; official OLA; residual reported and not
guaranteed zero; two-stem accompaniment may be `original−vocals` and
must be labeled as containing residual.

The official Linux runtime is:

- repository: `https://github.com/facebookresearch/demucs`
- tag / version: `v4.0.1`
- source revision: `ef66d254cd6d558e207eeff2c4b8d053db2e77dd`
- entry: `studio-demucs-run` (`tools/spikes/demucs/studio_demucs_run.py`),
  run with official demucs 4.0.1 and CPU torch installed outside the
  git work tree
- official `demucs.apply.apply_model` plus the official `separate.py`
  global mean/std path
- current torch defaults `weights_only=True`, so the runner loads the
  official package dict with `weights_only=False` and reconstructs
  through official `demucs.states.load_model`
- model payload: the already-installed official pack
  `/workspace/studio-model-packs/demucs-htdemucs@1.0.0/versions/1.0.0/955717e8-8726e21a.th`
  (sha256 `8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4`,
  84141911 bytes)
- the checkpoint's own `model.segment` is 7.8 s, matching the official cap

A missing pack is `MODEL_NOT_INSTALLED`. A missing or failed official
runner is `MODEL_ABI_UNVERIFIED`. Manual editing stays possible
(ADR 0237). The Dart API is `HtdemucsLinuxRuntime` in
`packages/studio_audio_tools`. `V010_GATE_UNMET` must not auto-accept.
The original file is never overwritten. Frozen I-047
`AudioRestoreSession` tests are not rewritten.

This slice does not invent the full `workers/studio_torch_local/`
product framework listed in s8o. The already-planned s8r Linux run
path plus this official demucs/torch install are the official bindings
landed here.

## R3 — V-010 measurements

V-010 remainingAcceptance stays exactly:

已知混音SI-SDR改善目标≥3dB；输出无NaN/clip；含residual重建相对RMS误差≤1e-5；10段语音主观中位≥3.5/5。

The official probe is `python tools/spikes/demucs/run_probe.py --profile
<FROZEN_PROFILE> --report artifacts/acceptance/V-010.json`. Materials
are a constructed-truth known mix: synthetic drums, monophonic low
bass, mid plucked chords, and an espeak-ng English vocal, mixed with
one shared scale so the four reference stems are known. This is not a
licensed MUSDB evaluation and is not a 10-clip subjective panel.

The 10-clip subjective median is not invented and is not measured.
Until that subjective clause is honestly met, V-010 stays blocked and
I-047 stays partial, even if the objective clauses pass.

## R4 — deferred

The 10-clip subjective median, RNNoise / DeepFilterNet real runtimes,
phone / other-backend qualification, typography, cross-device v1.8,
schema v10, I-004 attach, source-interval crop / MP4 burn-in, and
every later model pack remain out of this slice. Counts stay
0/62/12/13 while V-010 remains blocked. T-4 and the overall program
stay unfinished.
