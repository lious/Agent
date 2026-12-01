# S10 audio limiter and loudness DSP (Increment 4.83)

This supplement binds V-024 true-peak / length / NaN / fixture
invariants and I-060 preview-export identity, preset undo, and
manual-gain protection to a code layer. Official V-024 and I-060 stay
`planned`. SQLite `user_version` stays 9. Official I-009 and I-023
sources are not rewritten. The limiter is not on the default export
path.

## Loudness meter

ITU-R BS.1770-4 K-weighting at 48 kHz and 44.1 kHz:

- Momentary: 400 ms
- Short-term: 3 s (EBU R128)
- Integrated: 400 ms blocks, 75% overlap, absolute gate −70 LUFS,
  relative gate −10 LU
- True-peak: 4× oversampled polyphase FIR, reported as dBTP

A stereo 1 kHz sine at −20 dBFS peak reads about −20 LUFS; −23 dBFS
reads about −23 LUFS (tolerance ±0.1 LU at 48 kHz, ±0.15 LU at
44.1 kHz). Silence is flagged and never serialized as NaN or Inf.

## Limiter and normalizer

Default true-peak ceiling −1.0 dBTP (s4). Lookahead 256 samples,
release 100 ms, instant attack, plus a constant make-down if the
official 4× measurement still exceeds the user ceiling (Gibbs
overshoot on steps). Invariants:

- output true-peak ≤ ceiling + 0.1 dB
- delay-compensated length error ≤ 1 sample
- no NaN / Inf
- bit-identical output on repeated runs

Presets: −14 LUFS (YouTube / TikTok / Web), −16 LUFS (podcast /
mobile), −23 LUFS (EBU R128). Two-pass normalization measures,
applies constant makeup, limits, and re-measures. Single-pass preview
uses the same limiter node. Manual gain is not overwritten. Preset
changes are undoable.

## UI

`AudioLoudnessLimiterPanel` shows Integrated / Short-term / Momentary
LUFS, true-peak dBTP, gain reduction, preset and ceiling selectors,
and measure / two-pass / single-pass actions, with the honesty badge
“code-layer DSP / V-024 and I-060 remain planned”.
