# Reviews — V-024 / I-060 CPU fixture qualification

Official V-024 remainingAcceptance stays exactly:
目标true-peak≤设定ceiling+0.1dB；延迟补偿后相位/长度误差≤1sample；无NaN；同fixture输出误差在冻结容差内。

Official I-060 remainingAcceptance stays exactly:
truepeak/长度达到V-024；同图预览/导出算法一致；preset改变可undo；手调音量不被分析改写。

## 1. Contract / domain

Export admission (`LimiterExportAdmission`) presents the limiter option
as unavailable with an explicit V-024 reason before the advanced-dsp
gate. A test-only fake gate shows that after qualification the option
is available but still default-off and only enters an export on
explicit user opt-in. `defaultExportUsesLimiter` stays false. Manual
gain is not rewritten. Preview and export resolve to one
`TruePeakLimiterNode` via `AudioDspRegistry`.

## 2. Edge cases / flush / fallback

`TruePeakLimiterStream.processWithFlush` checks length and phase after
lookahead flush on pulse and under-ceiling sine. Hot fixtures still
meet ceiling + 0.1 dB through the existing node. Failure path
(`LimiterFallbackProcessor`) keeps basic gain, leaves advanced
limiter off, and emits `LIMITER_CLIP_WARNING`.

## 3. Redlines

Official task-status / remainingAcceptance / LICENSE.core /
user_version=9 / studio_editor_ui / pubspec.yaml were not modified.
`packages/studio_audio_dsp/lib` stays free of `dart:io` and of dart2js
unsupported 64-bit literals. Native `audio_dsp/` was not invented.
No push, no main merge, no CloudAgent.
