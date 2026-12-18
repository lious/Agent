# 音频 V-024 / I-060 Slice 3：I-009 音量/声像自动化包络 × 可选 Limiter 预览↔导出一致性与手动增益零改写规划（2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。待 `Studio开发` 群四位助手（啾啾、字幕导出、跨端、美术设计）互审 4/4 通过后再进入 TDD 编码与 Linux CPU 本地实测。
> 基线：`origin/feat/studio-foundation-20261125` = `5b7505a6`（已含 V-024 Slice 1 `2f24c024`、Slice 2 `508246e7` 与 I-023 Slice 3 `5b7505a6`）。
> 工作区：`/workspace/studio-audio-v024-slice3-plan-20261218`，分支 `audio/v024-slice3-automation-parity-plan-20261218`，`origin` push URL = `DISABLED`；不推送，不合入 `main`。

## 1. 背景与目标

- V-024 / I-060 Slice 1（`2f24c024`）验证了 3 预设 × 6 静态信号的真峰值上限与无 NaN/Inf；Slice 2（`508246e7`）验证了多轨静态增益 `AudioMixerGraph` + `applyProgramLimiterAfterBusMix` 的预览分块与导出整块一致性。
- 商业化规范 §4.5 与 `limiter_export_policy.dart` 明确要求：**I-009 手动增益/音量关键帧自动化永不被 Limiter 改写**，且在携带动态 `VolumePanAutomation`（`linear`/`hold` 包络）的多轨混音场景下，预览流式分块与导出整块必须保持确定性一致，默认导出（`userOptIn == false`）必须零 Limiter 介入。
- 本切片严格限定在 `packages/studio_audio_dsp/` 纯 Dart 范围（零 C++、零 UI、零 schema v9 改动，与 @啾啾 PEC G13 及各线零冲突）。

## 2. 改动范围（编码阶段严格限定在 `packages/studio_audio_dsp/`）

1. **新增纯 Dart 模块** `packages/studio_audio_dsp/lib/src/limiter/v024_automation_manual_gain_parity.dart`（并在 `packages/studio_audio_dsp/lib/studio_audio_dsp.dart` 增加 1 行 export；**零 `dart:io` / `dart:ffi` / `package:flutter/`**）：
   - `V024AutomationParityScenarioResult` 与 `V024AutomationManualGainParityReport`（含确定性 `toJson()` 与固定诚实字段 `defaultExportUsesLimiter: false`、`v024OfficialGateFlipped: false`、`verifiedOnLinuxCpuOnly: true`、`i009ManualGainPreserved: true`）；
   - `V024AutomationManualGainParityHarness.run(...)`：
     - 构造含 `VolumePanAutomation`（覆盖 `linear` 淡入淡出、`hold` 阶跃与声像平移）的多轨信号，先记录输入自动化关键帧序列与逐样本线性增益曲线指纹；
     - 在 **未勾选默认导出**（`LimiterExportRequest(userOptIn: false)`）下验证 `defaultExportUsesLimiter == false` 且输出 PCM 与原始 `AudioMixerGraph` 字节级一致（零 Limiter 染色）；
     - 在 **显式单次勾选可选 Limiter**（`LimiterExportRequest(userOptIn: true)`）下，遍历全部 3 档 `LimiterPreset` 与多种预览分块大小（512 / 1024 帧），断言：① 输入 `VolumePanAutomation` 关键帧与曲线零改写；② 预览分块与导出整块最大绝对误差 `<= 1e-6` 且双次运行 SHA-256 字节级一致；③ 输出满足预设真峰值上限且零 NaN/Inf。
2. **新增 TDD 单测** `packages/studio_audio_dsp/test/v024_automation_manual_gain_parity_20261218_test.dart`（先红后绿，3 组用例）：
   - 用例 1：全 3 档 `LimiterPreset` 在动态 `linear`/`hold` 自动化包络下预览分块（512/1024）与导出整块一致、满足真峰值上限且输入 I-009 自动化包络零改写；
   - 用例 2：默认导出（`userOptIn: false`）零 Limiter 介入（PCM 与原始混音字节一致）且 `defaultExportUsesLimiter == false`、`v024OfficialGateFlipped == false`；
   - 用例 3：双次运行 `toJson()` 字节级确定性一致。

## 3. 全局红线与诚实边界

- **官方门禁不动**：不修改 `LimiterExportAdmission` 官方门禁，不触碰 `packages/studio_varispeed_probe/`（`limiterInvented == false`），保持 `defaultExportUsesLimiter == false` 与 `v024OfficialGateFlipped == false`。
- **零跨线改动**：零改动 C++、`pulse_playback.inc`、`SetAudioTrackState`、`syncLock`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`studio_document`、`studio_editor_ui` 与 `studio_peer_*`。
- **诚实口径**：仅限云端 Linux 本地 CPU 纯 Dart 验证，不宣称全六端真机或官方冻结档案门禁已翻绿，I-023 仍保持开放。

## 4. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `v024-i060-automation-manual-gain-parity-plan-20261218.md` | 全文新增 | V-024 Slice 1/2 覆盖了静态信号与静态总线混音的 Limiter 预览↔导出一致性，尚缺携带 I-009 动态 `VolumePanAutomation`（`linear`/`hold`）包络时的预览/导出分块一致性与手动增益零改写验证 | 起草 V-024 / I-060 Slice 3 纯文档规划（限定 `packages/studio_audio_dsp/` 纯 Dart，保持 `defaultExportUsesLimiter == false` 与官方门禁不变），送四家互审（未编码、未推送） | 音频接续 V-024 / I-060 Slice 3 推进 |
