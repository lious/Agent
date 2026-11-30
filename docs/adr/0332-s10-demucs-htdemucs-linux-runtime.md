# ADR 0332 — Official Linux htdemucs run path for the installed demucs-htdemucs@1.0.0 pack

## Status

Accepted for Increment 4.49. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment continues the same model and feature
as Increment 4.48 (`demucs-htdemucs@1.0.0` / I-047 / V-010). It does
not start the next pack. RNNoise has no pack id and one is not
invented. Whisper leftovers already closed as implementable in
Increment 4.47 are not continued.

## Decision

Officialize the already-planned s8r Linux htdemucs run path now that
Increment 4.48 has pinned and installed the official pack, plus a
Linux facebookresearch/demucs v4.0.1 run path that loads that
already-installed pack.

The official runtime is facebookresearch/demucs v4.0.1, source
revision `ef66d254cd6d558e207eeff2c4b8d053db2e77dd` (tag v4.0.1,
repository https://github.com/facebookresearch/demucs). It is
installed outside the git work tree together with the official CPU
torch wheel required by the already-planned desktop Torch worker path
in s8o. `studio-demucs-run` decodes with FFmpeg to f32 stereo 44.1 kHz
and feeds model domain `[1, 2, T]`. The official checkpoint is the
single `htdemucs` model, not the `htdemucs_ft` four-model bag.
`model.segment` on that checkpoint is 7.8 s, which is the official
Transformer segment cap. Initial product policy is 6 s / 25% overlap;
`shifts=0` for consistency. Cross-backend bit-exact is not claimed.

Input normalization and inverse use the same official `separate.py`
global mean/std path. The same global gain is applied; per-stem
peak-normalize is refused. Official `demucs.apply.apply_model`
performs the chunked overlap-add (`out[n]=sum(w*y)/sum(w)`, triangle
weights starting at 1 so edge weights are non-zero, short tail pad
then crop to the real sample count). After that official pass, a
missing chunk, NaN, clip, shortened output, zero edge weights, or
double latency compensation is an error, not a silent pad of silence.
The original audio file is never overwritten.

Four-stem residual energy is reported and is not guaranteed zero.
Two-stem accompaniment is the explicit choice
`accompaniment=original−vocals`, labeled as containing residual, not
as a pure model accompaniment.

The shared module `packages/studio_model_install` remains the only
downloader. The run path verifies the pinned upstream sha256
`8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4`
and size `84141911` and does not re-download unless the pin is
missing or that digest fails. A missing pack is `MODEL_NOT_INSTALLED`.
A missing or failed official runner is `MODEL_ABI_UNVERIFIED`. Manual
editing stays possible when the runtime or pack is missing (ADR 0237).
A missing local model is not auto-promoted to a paid cloud job.
`V010_GATE_UNMET` must not auto-accept.

Current torch defaults `weights_only=True`. Official demucs 4.0.1
`states.load_model(path)` therefore cannot open this trusted
checkpoint by path alone. The runner loads the official package dict
with `weights_only=False` and reconstructs the module through official
`demucs.states.load_model`. This is not an unofficial quantization
and not a stub separator.

V-010 official remainingAcceptance stays exactly: 「已知混音SI-SDR改善目标≥3dB；输出无NaN/clip；含residual重建相对RMS误差≤1e-5；10段语音主观中位≥3.5/5。」 This increment does not rewrite it. The 10-clip subjective
median is not invented. If the objective clauses (known-mix SI-SDR
improvement ≥ 3 dB, no NaN/clip, reconstruction-with-residual
relative RMS ≤ 1e-5) can be honestly measured on this host, they are
recorded. V-010 and I-047 are not marked complete unless official
remainingAcceptance is actually fully met. Because the subjective
clause cannot be invented, V-010 stays blocked even when the
objective clauses pass.

`user_version` stays 9. `LICENSE.core` is not touched. Weight files
and torch/demucs caches are not git-added.

## Consequences

Linux hosts can run real official htdemucs inference on the installed
official pack and emit objective V-010 measurements. Qualification
stays blocked while the 10-clip subjective median is unmet. Counts
stay 0 complete / 62 partial / 12 planned / 13 blocked unless a later
increment actually meets the frozen remainingAcceptance. The next
pack is not started.

## Evidence

`docs/implementation/evidence/s10-demucs-htdemucs-linux-runtime-v1/`.
Increment 4.48 evidence in
`docs/implementation/evidence/s10-demucs-htdemucs-official-pack-v1/`
stays frozen.

## Follow-up

Do not mark V-010 passed until official remainingAcceptance is
actually met, including the 10-clip subjective median, which this
increment does not invent. Do not invent `rnnoise@1.0.0`. The next
increment may take the next already-official pack and feature, one at
a time, or continue V-010 if a real 10-clip subjective review becomes
available. Do not open paid APIs. Do not merge to main. Do not commit
weights.
