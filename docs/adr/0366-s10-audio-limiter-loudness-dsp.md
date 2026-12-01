# ADR 0366 — ITU-R BS.1770-4 loudness meter, true-peak lookahead limiter, and loudness normalizer

## Status

Accepted for Increment 4.83 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to finish
every planning-document item whose code layer can be written now
authorize this increment. Official V-024 and I-060 stay `planned`.
This increment does not invent official V-017 file digests, does not
claim commercial license clearance, does not mark I-016–I-019 complete,
does not rewrite I-009 gain or I-023 downmix, and does not start
typography, XD v1.8, schema v10, or I-004 attach. The limiter is not
enabled on the default export path.

## Context

V-024 (limiter / loudness DSP determinism) and I-060 (conditional
limiter node) remain planned: official human / device measurement, a
frozen reference profile, and “advanced-dsp” qualification have not
been run. Official s4 specifies a master limiter at a −1 dBTP target
that must be meter-verified, and says peak protection does not replace
loudness measurement. Official I-009 and I-023 slices already exist
and must not be rewritten. `packages/studio_audio_tools` is not
web-safe (`dart:io` ASR / Demucs runtimes).

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Official V-024 remainingAcceptance stays exactly:
目标true-peak≤设定ceiling+0.1dB；延迟补偿后相位/长度误差≤1sample；无NaN；同fixture输出误差在冻结容差内。

Official I-060 remainingAcceptance stays exactly:
truepeak/长度达到V-024；同图预览/导出算法一致；preset改变可undo；手调音量不被分析改写。

## Decision

1. Add a new web-safe package `packages/studio_audio_dsp` (zero
   `dart:io`) rather than extending `studio_audio_tools` or rewriting
   I-009 / I-023.
2. `LoudnessMeter` implements ITU-R BS.1770-4 K-weighting (high-shelf
   pre-filter + RLB high-pass; 48 kHz coefficients match the official
   table) with momentary (400 ms), short-term (3 s), and integrated
   LUFS (absolute −70 LUFS and relative −10 LU gating) plus a 4×
   oversampled true-peak estimator. Silence is `isSilence` with a
   `silenceFloorLufs`; JSON and UI never emit NaN or Inf.
3. `TruePeakLimiterNode` is a deterministic instant-attack lookahead
   limiter (default ceiling −1.0 dBTP, 256-sample lookahead, 100 ms
   release) with a linear make-down pass so official 4× true-peak of
   the output is ≤ ceiling + 0.1 dB on impulsive, hot-sine, and
   clipped-step fixtures. Output length matches input (error ≤ 1
   sample). Repeated runs are bit-identical.
4. `LoudnessNormalizer` offers two-pass (measure, constant gain,
   limit, re-measure) and single-pass preview paths that share the
   same limiter node. Manual gain is a separate field that analysis
   never overwrites. Preset changes (−14 / −16 / −23 LUFS) are
   undoable.
5. `v024Claimed`, `i060Claimed`, `advancedDspQualified`, and
   `defaultExportUsesLimiter` stay false.
6. Wire `EditorLoudnessMeterController` and
   `AudioLoudnessLimiterPanel` (badge: “code-layer DSP / V-024 and
   I-060 remain planned”) into FoundationApp and WebStudioApp.

## Consequences

- Calibration, limiting, and normalization can be exercised in Linux
  and Web builds with synthesized golden signals.
- No V-024 or I-060 pass is claimed, and the limiter is not the
  default export processor.
