# 音频 V-024 / I-060 Slice 1：真峰值 Limiter 确定性资格基准与 ADR 报告规划（2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。待 `Studio开发` 群四位助手（啾啾、美术设计、跨端、字幕导出）互审通过后再进入 TDD 编码与 Linux 实测。
> 基线：`origin/feat/studio-foundation-20261125` = `76a09a12`。
> 工作区：`/workspace/studio-audio-v024-i060-plan-20261218`，分支 `audio/v024-i060-slice1-plan-20261218`，`origin` push URL = `DISABLED`；不推送，不合入 `main`。

## 1. 背景与为什么先做 V-024 资格基准切片

按规格 `V-024`（`limiter/响度与DSP确定性ADR`）与 `I-060`（`条件limiter/响度DSP执行节点`）：
- `packages/studio_audio_dsp` 已有 `TruePeakLimiterStream` 与 `LimiterExportAdmission`（官方门禁保持 `available == false`、`defaultEnabled == false`、`defaultExportUsesLimiter == false`）。
- 规格明确要求 `I-060` 消费 `V-024` 确定性验证结果，且必须证明：`true-peak ≤ ceiling + 0.1 dB`、延迟补偿后长度与相位误差 `≤ 1 sample`、零 `NaN/Inf`、分块流式与整段一次处理误差在冻结容差内、且**不把未定 limiter 塞进默认导出**。
- 本切片严格在 `packages/studio_audio_dsp/` 内补齐纯 Dart 的 **V-024 确定性资格验证器与报告模型**，作为后续 `I-060` 条件执行节点的前置证据，**零改动任何既有测试与冻结门禁**。

## 2. 改动范围（严格限定在 `packages/studio_audio_dsp/`，零跨线冲突）

1. **新增纯 Dart 资格基准模块** `packages/studio_audio_dsp/lib/src/limiter/v024_limiter_qualification.dart`（并从 `packages/studio_audio_dsp/lib/studio_audio_dsp.dart` 导出；**零 `dart:io` / `dart:ffi` / `package:flutter/`**）：
   - `V024LimiterPresetCase`：覆盖 `48kHz stereo` 下 3 组商用真峰值预设（`-1.0 dBTP`、`-1.5 dBTP`、`-2.0 dBTP`，以及 `lookaheadMs ∈ {0, 5, 10}` / `releaseMs ∈ {50, 100}` 边界）。
   - `V024FixtureResult` 与 `V024QualificationReport`（含 `toJson()`）：
     - 信号矩阵：脉冲（impulse）、低于 ceiling 正弦（440 Hz / 997 Hz）、过载正弦（+6 dBFS / +12 dBFS）、采样间真峰值（inter-sample true-peak）测试信号；
     - 核验指标：`measuredTruePeakDbtp <= ceilingDb + 0.1`、`lengthDeltaSamples == 0`、`phaseErrorSamples <= 1`、`hasNonFinite == false`、`chunkedVsOneShotMaxDiff <= 1e-6`；
     - 诚实字段：`defaultExportUsesLimiter: false`、`verifiedOnLinuxCpuOnly: true`、`crossPlatformVerified: false`、`externalPaidOrGplDependency: false`、`licenseDisclosure: 'pure-dart-local-cpu-no-paid-api'`。
   - `V024LimiterQualificationRunner.runAll()`：顺序跑完上述矩阵并如实返回 `allFixturesPassed`（任一项不达标即 `false`，绝不伪造通过）。
2. **新增 TDD 单测** `packages/studio_audio_dsp/test/v024_limiter_qualification_20261218_test.dart`：
   - 验证全部预设 × 信号矩阵在 Linux 本地 CPU 上确定性通过并满足 `V-024` 全部数值阈值；
   - 验证两次独立运行 `toJson()` 逐字段一致（确定性）；
   - 验证 `defaultExportUsesLimiter == false`、`crossPlatformVerified == false`，且既有 `LimiterExportAdmission` 官方门禁与 `limiter_export_qualification_test.dart` 行为零回归。

## 3. 全局红线与诚实边界

- **绝不默认开启 Limiter**：不改 `LimiterExportAdmission` 默认门禁，不改 `defaultExportUsesLimiter == false`，不触碰 `packages/studio_varispeed_probe/`（`limiterInvented == false` 冻结测试保持全绿）。
- **诚实口径**：仅声明 Linux 本地 CPU 单测通过，**不宣称**六端真机或 `V-024`/`I-060` 已全局结项，不动 `remainingAcceptance`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`SetAudioTrackState`、`syncLock`、`pulse_playback.inc`、`studio_editor_ui` 与 `studio_document`。

## 4. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `v024-i060-limiter-qualification-harness-plan-20261218.md` | 全文新增 | `studio_audio_dsp` 已有 `TruePeakLimiterStream` 与 `LimiterExportAdmission`，尚缺纯 Dart `V-024` 确定性多预设/多信号/分块等价资格验证器与报告模型 | 起草 V-024 / I-060 Slice 1 纯文档规划（限定 `packages/studio_audio_dsp/`，零 `dart:io`/`dart:ffi`，保留 `defaultExportUsesLimiter == false` 与既有官方门禁不改，仅声明 Linux 本地 CPU 验证），送四家互审（未编码、未推送） | 音频按全局新优先级推进 V-024 / I-060 Slice 1 |
