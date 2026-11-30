# s10 official word-level forced alignment for the Linux whisper.cpp run path v1 (Increment 4.47)

Status: official PLAN plus an implementation slice.
Base `e14ce3a79eeaa04bbe6b941706c5510ebb8ffb0e` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing the same model and feature as
Increment 4.46 (`whisper-base@1.0.0` / I-046 / V-009) and does not
start Demucs. This is not a typography, XD v1.8, schema v10, or I-004
attach slice.

## R1 — scope and non-claims

This increment officializes the already-planned I-046 leftover
「词级 forced alignment」as a supplement to
[s10 whisper.cpp Linux runtime v1](s10-whisper-cpp-linux-runtime-v1.md)
and s8r, then implements it on the official Linux whisper.cpp v1.9.6
run path.

Increment 4.46 already measured a systematic ~1.2 s offset on the
constructed-truth English word ladder: whisper.cpp token timestamps
placed later isolated words about one word-plus-gap too early because
the whole ladder was one segment and the energy heuristic packed
tokens across the 400 ms silences. Official remainingAcceptance is not
rewritten. Human listening scores are not invented. Human word
alignment of natural speech is not performed. Official or licensed
Chinese clean-speech gold is not invented. `requestCloudAsr` stays
`TOOL_NOT_ALLOWED`. Diarization stays off. `user_version` stays 9.
`LICENSE.core` is not touched. Weight files are not re-downloaded
unless the pin is missing or the digest fails, and they are not
committed. Demucs and `rnnoise@1.0.0` are not started.

## R2 — official word-level alignment

s8r: “token/word时间是估计，不是精确forced alignment.” This slice
does not claim phoneme-level or human alignment of natural speech. It
does officialize an automatic word-level refinement on the already
official Linux run path:

- Input is the recognized word sequence from whisper.cpp tokens in the
  same 16 kHz mono f32[-1,1] window (30 s / 29 s), plus that window's
  PCM. Words are not invented; only recognizer output is aligned.
- Speech islands are detected from 10 ms RMS energy. The threshold is
  `max(0.0015, 0.03 * peakRMS)`. Islands shorter than 80 ms are
  dropped; gaps of 120 ms or less are merged.
- When the island count equals the recognized word count, words map
  one-to-one onto island start/end. This is the path that corrects the
  isolated-word ~1.2 s offset.
- When counts differ, short noise islands may be merged (gaps ≤ 200 ms)
  or dropped, and remaining words are placed inside islands in order,
  preferring the recognizer's relative token times when they already
  sit inside the island, otherwise splitting the island by duration
  priors. Raw token times are retained as `rawT0Ms` / `rawT1Ms`.
- The runner emits a window-level `words` array. The official V-009
  probe uses those word starts when present.
- Number-word normalization (one↔1, two↔2, …) may be used only when
  measuring the already-aligned word-timestamp set. It does not rewrite
  CER/WER and does not fabricate timings.

Missing pack remains `MODEL_NOT_INSTALLED`. Missing or failed official
runner remains `MODEL_ABI_UNVERIFIED`. Manual editing stays possible
(ADR 0237). Locked or hand-edited cues are not overwritten. Silence
and music are still not auto-accepted.

## R3 — V-009 measurements

V-009 remainingAcceptance stays exactly:

净音CER/WER目标≤20%；已对齐词时码中位误差≤200ms；静音/音乐20段无直接自动接受的幻觉；噪声分组单列。

remainingScope stays prefixed:
含base多语/VAD/手改保护负载；不含说话人身份识别。

The official probe is still `python tools/spikes/asr/run_probe.py
--profile <FROZEN_PROFILE> --report artifacts/acceptance/V-009.json`,
using the same already-installed pack
`/workspace/studio-model-packs/whisper-base@1.0.0/versions/1.0.0/ggml-base.bin`
(sha256 `60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe`).
Constructed-truth ladder timings remain known by construction (espeak-ng
word file starts plus 400 ms gaps). Increment 4.46 evidence stays frozen.

If the four official remainingAcceptance clauses are met, that fact is
recorded honestly. Missing official Chinese clean-speech gold and the
absence of human alignment of natural speech remain remainingScope
leftovers and keep V-009 blocked and I-046 partial. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked while V-009 remains
blocked. This increment does not mark V-009 or I-046 complete.

## R4 — deferred

Official Chinese clean-speech gold, human alignment of natural speech,
Demucs / V-010, phone / other-backend qualification, I-016–I-019
hardware ports, typography, cross-device v1.8, I-013 leftover
re-wrapping, schema v10, I-004 attach, and every later model pack
remain out of this slice. T-4 and the overall program stay unfinished.
