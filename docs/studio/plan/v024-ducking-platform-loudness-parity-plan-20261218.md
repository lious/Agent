# V-024 / I-060 Slice 4 纯文档规划：侧链闪避（AutoDuckingProcessor）+ 平台响度目标（PlatformLoudnessPreset）预览与导出一致度鉴定（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、字幕导出、跨端、美术设计）互审 4/4 通过后，再按 TDD 先红后绿编码并在云端 Linux 本地复测。
> **基线**：`origin/feat/studio-foundation-20261125` = `7828f614`。
> **工作区 / 分支**：`/workspace/studio-audio-v024-slice4-plan-20261218` · `audio/v024-slice4-ducking-loudness-parity-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本切片仅在 `packages/studio_audio_dsp/` 内提供纯 Dart 离线鉴定夹具，仅在云端 Linux CPU 本地验证；**绝不开启默认导出 Limiter（`defaultExportUsesLimiter == false`）、绝不翻转 V-024 / I-060 官方门禁（`v024OfficialGateFlipped == false`）、不宣称 YouTube / Apple Podcasts / EBU 平台审核通过、不宣称六端真机验收或 I-023 已关闭**。

---

## 1. 背景与当前缺口（对照 `7828f614` 实码）

1. **已有 V-024 / I-060 鉴定序列（Slices 1–3 已入库）**：
   - Slice 1（`v024_limiter_qualification.dart`）：单轨 `TruePeakLimiterStream` 合成信号真峰值与时延鉴定；
   - Slice 2（`v024_bus_mix_preview_export_parity.dart`）：多轨 `AudioMixerGraph` 总线混音 + 两遍 LUFS + 可选 Limiter 预览/导出一致度；
   - Slice 3（`v024_automation_manual_gain_parity.dart`）：动态 `VolumePanAutomation`（`linear` + `hold`）+ I-009 手动增益保留 + 分块预览（512/1024）与整段导出一致度。
2. **本切片补齐的缺口**：
   - 真实剪辑项目中最常见的人声+配乐场景会叠加 **侧链闪避（`AutoDuckingProcessor`）** 与 **平台响度目标（`PlatformLoudnessPreset`：`youtube` −14 LUFS、`apple-podcasts` −16 LUFS、`ebu-r128` −23 LUFS，均 −1.0 dBTP）**。
   - 目前缺少一个纯 Dart、非破坏的组合鉴定夹具，用于在同一报告内量化：
     1. 侧链闪避后音乐底床最大衰减（`maxDuckingReductionDb > 0`）且输出全有限；
     2. 叠加三套 `PlatformLoudnessPreset` 静态增益与可选 `TruePeakLimiterStream` 时，分块预览（512 / 1024 帧）与整段导出采样逐点一致（`preview512VsExportMaxDiff`、`preview1024VsExportMaxDiff`）、零样本长度漂移（`lengthDeltaSamples == 0`）、真峰值受控（`measuredTruePeakDbtp <= ceilingDbTp + tolerance`）；
     3. 默认关闭路径 `applyProgramLimiterAfterBusMix(..., limiterEnabled: false)` 与原始混音逐样本恒等（`defaultExportBypassMaxDiff == 0.0`），`LimiterExportAdmission` 官方门禁保持关闭。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 在 `packages/studio_audio_dsp/lib/src/limiter/` 新增 `v024_ducking_loudness_parity.dart`（+ `studio_audio_dsp.dart` 1 行导出），组合复用既有 `AutoDuckingProcessor`、`AudioMixerGraph`、`PlatformLoudnessPreset`、`LoudnessMeter`、`TruePeakLimiterStream`、`applyProgramLimiterAfterBusMix` 与 `LimiterExportAdmission` | 零 DSP 逻辑重复，纯 Dart Web-safe（零 `dart:io`/`dart:ffi`/`package:flutter/`），零改动既有 DSP/门禁/C++/schema v9，结构化确定性 `toJson()` 与 Slices 1–3 一脉相承 | **采用** |
| 方案 B | 修改 `AutoDuckingProcessor` 或 `platform_loudness.dart` 内部直接耦合 Limiter | 破坏现有模块职责与回归边界，可能意外改变默认导出路径 | 否决 |
| 方案 C | 仅在测试文件里临时拼装断言 | 宿主诊断条与后续门禁审计无法复用结构化报告 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅 3 文件）

1. **新增**：`packages/studio_audio_dsp/lib/src/limiter/v024_ducking_loudness_parity.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`）：
   - `V024DuckingLoudnessScenarioResult`：记录 `presetId`（`youtube` / `apple-podcasts` / `ebu-r128`）、`targetLufs`、`ceilingDbTp`、`maxDuckingReductionDb`、`measuredIntegratedLufs`、`measuredTruePeakDbtp`、`preview512VsExportMaxDiff`、`preview1024VsExportMaxDiff`、`defaultExportBypassMaxDiff`、`lengthDeltaSamples`、`hasNonFinite`、`defaultExportSha256`、`exportSha256`、`preview512Sha256`、`preview1024Sha256`、`passed` 与 `toJson()`；
   - `V024DuckingLoudnessParityReport`：聚合三套平台目标结果，固定诚实标志 `defaultExportUsesLimiter => false`、`v024OfficialGateFlipped => false`、`verifiedOnLinuxCpuOnly => true`、`platformReviewAccepted => false` 与确定性 `toJson()`；
   - `V024DuckingLoudnessParityHarness`：
     - `run({int sampleRate = 48000, double durationSeconds = 2.0, List<PlatformLoudnessPreset>? presets})`；
     - 非法参数（`sampleRate <= 0`、`!durationSeconds.isFinite || durationSeconds <= 0`、空 `presets`）严格 fail-closed 抛 `ArgumentError`。
2. **更新**：`packages/studio_audio_dsp/lib/studio_audio_dsp.dart`（+1 行导出 `export 'src/limiter/v024_ducking_loudness_parity.dart';`）。
3. **新增**：`packages/studio_audio_dsp/test/v024_ducking_loudness_parity_20261218_test.dart`（3 组先红后绿 TDD 用例）：
   - **T1**：三套 `PlatformLoudnessPreset`（YouTube / Apple Podcasts / EBU R128）下侧链闪避生效（`maxDuckingReductionDb > 0`）、真峰值受控、512/1024 分块预览与整段导出一致且零长度漂移；
   - **T2**：默认关闭路径 `applyProgramLimiterAfterBusMix(..., limiterEnabled: false)` 与原始闪避后混音逐样本恒等（`defaultExportBypassMaxDiff == 0.0`），固定诚实口径与确定性 `toJson()` 双次字节一致；
   - **T3**：负向 fail-closed 矩阵（非法 `sampleRate <= 0`、`durationSeconds <= 0`/`NaN`、空 `presets` 均抛 `ArgumentError`，且 `LimiterExportAdmission` 官方门禁未被翻转）。

---

## 4. 红线与边界

- **零改动**：`LimiterExportAdmission` 官方门禁、C++ `pulse_playback.inc`、`SetAudioTrackState`、`syncLock`、`packages/studio_varispeed_probe/`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、UI、字幕导出、跨端与冻结测试。
- **验证口径**：编码阶段仅运行云端 Linux `dart analyze` 与 `dart test`（含 Slice 1–4 联合回归），诚实标注仅限 Linux CPU 纯 Dart 离线验证。

---

## 5. 自审清单与修改记录

| 检查项 | 结论 |
| --- | --- |
| 引用的既有 API 是否全部已在 `7828f614` 实码核对？ | 是：`AutoDuckingProcessor`（`ducking.dart`）、`PlatformLoudnessPreset`（`platform_loudness.dart`）、`TruePeakLimiterStream`、`applyProgramLimiterAfterBusMix`、`LimiterExportAdmission` 均已逐一核实。 |
| 是否纯 Dart 零 `dart:io`/`dart:ffi`/`package:flutter/`？ | 是。 |
| 是否守住默认导出不启 Limiter 与不翻 V-024 官方门禁红线？ | 是，固定 `defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`、`platformReviewAccepted == false`。 |
| 本次提交是否零产品代码、零测试代码？ | 是，仅新增本文档。 |

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `v024-ducking-platform-loudness-parity-plan-20261218.md` | 全文新增 | V-024 已有单轨、总线混音、动态自动化 Slices 1–3，缺少侧链闪避 + 平台响度目标组合预览/导出一致度鉴定 | 基于 `7828f614` 起草纯 Dart `V024DuckingLoudnessParityHarness` 规划（3 文件、3 组 TDD 用例、诚实标志与 fail-closed 矩阵）；纯文档、零产品代码、未推送 | 推进 V-024 / I-060 离线鉴定闭环；四步流程 Stage 1 送四家互审 |
