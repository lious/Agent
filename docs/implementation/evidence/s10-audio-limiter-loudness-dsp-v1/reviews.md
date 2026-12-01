# Increment 4.83 reviews

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Official V-024 remainingAcceptance stays exactly:
目标true-peak≤设定ceiling+0.1dB；延迟补偿后相位/长度误差≤1sample；无NaN；同fixture输出误差在冻结容差内。

Official I-060 remainingAcceptance stays exactly:
truepeak/长度达到V-024；同图预览/导出算法一致；preset改变可undo；手调音量不被分析改写。

## 1. Contract / domain

A dedicated `packages/studio_audio_dsp` package was added so that
official `studio_audio_tools` ASR / Demucs runtimes, I-009 gain, and
I-023 downmix were not rewritten. 48 kHz K-weighting coefficients
match the ITU-R BS.1770-4 table to 1e-12. A stereo 1 kHz −20 dBFS
calibration sine measures about −19.993 LUFS (I/M/S) and −20.00 dBTP;
the −23 dBFS tone measures about −22.993 LUFS. Silence is flagged and
JSON never contains NaN or Inf. Official V-024 and I-060 stay
`planned`. The limiter is not the default export processor.

## 2. Edge-cases / true-peak / normalization

An 18 kHz inter-sample-peak fixture has true-peak above the sample
peak. Hot sine, clipped step, inter-sample, and multi-tone mixes
leave the limiter with output true-peak ≤ ceiling + 0.1 dB (a
constant make-down pass absorbs Gibbs overshoot on steps). Output
length matches input. Repeated limiter runs are bit-identical.
Two-pass normalization of the −20 LUFS calibration sine to −14 LUFS
lands within 0.15 LU; a −1 dB manual gain is preserved and is not
rewritten by analysis. Preset changes are undoable and redoable.
Preview and export share the same limiter node
(`previewUsesExportAlgorithm: true`).

## 3. Redlines / static-analysis

`dart analyze packages/studio_audio_dsp` reported 0 issues.
`flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`
reported 0 issues. `dart test packages/studio_audio_dsp` passed
16/16. `flutter test` of `audio_loudness_limiter_panel_test.dart`
passed 3/3. The new Python guardrail covers counts,
remainingAcceptance, LICENSE.core, user_version=9, frozen I-053 /
I-054 / I-058 / ASR / gateway sources, and prior guardrails vs base
`aa572566c9266ee83a4dba37138ca6015d9b0632`. Official 87-task counts
stay 0/62/12/13. Official XD counts stay 0/8/1/1. V-024 and I-060
stay planned. Typography, schema v10, and I-004 attach were not
started. Weight files and build outputs were not committed.
