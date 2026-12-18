# 音频 V-024 / I-060 Slice 2：多轨 Bus Mix + 响度归一化 + 可选 Limiter 预览/导出一致性基准规划（2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。待 `Studio开发` 群四位助手（啾啾、美术设计、跨端、字幕导出）互审通过后再进入 TDD 编码与 Linux 本地 CPU 实测。
> 基线：`origin/feat/studio-foundation-20261125` = `3e5bcd2f`。
> 工作区：`/workspace/studio-audio-v024-i060-slice2-plan-20261218`，分支 `audio/v024-i060-slice2-plan-20261218`，`origin` push URL = `DISABLED`；不推送，不合入 `main`。

## 1. 背景与为什么接续 Slice 2

- Slice 1（`b61c5e13` → 已合入 `2f24c024`）完成了单节点 `TruePeakLimiterNode` / `TruePeakLimiterStream` 在 3 组预设 × 6 类确定性信号上的 18/18 资格验证。
- 但真实工程导出与实时预览面对的是 **多轨混音总线（bus mix）+ 手动音量/包络（I-009，不可被改写）+ 可选双遍响度归一化（-14 / -16 / -23 LUFS）+ 可选后置 True-Peak Limiter**，并且预览按小块（256 / 512 frames）推进、导出按大块（4096 frames）或整段推进。
- 本切片严格在 `packages/studio_audio_dsp/` 内新增纯 Dart 的 **预览/导出分块等价与默认旁路保真基准**，补齐 `V-024` / `I-060` 链路级确定性证据，**零改动任何既有官方门禁与冻结测试**。

## 2. 改动范围（严格限定在 `packages/studio_audio_dsp/`，零跨线冲突）

1. **新增纯 Dart 链路一致性基准模块** `packages/studio_audio_dsp/lib/src/limiter/v024_bus_mix_preview_export_parity.dart`（并在 `packages/studio_audio_dsp/lib/studio_audio_dsp.dart` 增加 1 行 export；**零 `dart:io` / `dart:ffi` / `package:flutter/`**）：
   - `V024BusMixScenario`：覆盖 3 组代表商业场景（Web `-14 LUFS / -1.0 dBTP`、Podcast `-16 LUFS / -1.5 dBTP`、Broadcast `-23 LUFS / -2.0 dBTP`），每组构造含手动增益/静音状态的确定性多轨混音输入（48 kHz stereo）。
   - `V024BusMixParityResult` 与 `V024BusMixParityReport`（含确定性 `toJson()`）：
     - **预览 vs 导出 vs 整段一致性**：分别以预览块（256 / 512 frames）、导出块（4096 frames）和整段一次处理跑完混音后链路，验证 `preview256VsOneShotMaxDiff <= 1e-6`、`preview512VsExport4096MaxDiff <= 1e-6`、`lengthDeltaSamples == 0`、`hasNonFinite == false`、`measuredTruePeakDbtp <= ceilingDb + 0.1`、且响度归一化目标误差 `|integratedLufs - targetLufs| <= 0.5`。
     - **默认关闭（bypass）零污染校验**：`limiterEnabled == false` 时输出与未接入 limiter 的混音结果逐样本一致（`bypassMaxDiff == 0.0`），且输入轨道手动增益/缓冲区不被原地篡改（`manualGainPreserved == true`）。
     - **诚实字段**：固定输出 `defaultExportUsesLimiter: false`、`officialGateFlipped: false`、`verifiedOnLinuxCpuOnly: true`、`crossPlatformVerified: false`、`externalPaidOrGplDependency: false`、`licenseDisclosure: 'pure-dart-local-cpu-no-paid-api'`。
   - `V024BusMixParityRunner.runAll()`：顺序执行全部场景并如实汇总 `allScenariosPassed`（任一项超阈即 `false`）。
2. **新增 TDD 单测** `packages/studio_audio_dsp/test/v024_bus_mix_preview_export_parity_20261218_test.dart`：
   - 验证 3 组场景在 Linux 本地 CPU 上全部通过上述数值阈值与分块等价断言；
   - 验证默认 `limiterEnabled: false` 旁路逐样本零差异且不改写手动输入增益；
   - 验证双次运行 `toJson()` 逐字段确定性一致，且 `LimiterExportAdmission` 官方门禁与既有 limiter 测试零回归。

## 3. 全局红线与诚实边界

- **绝不默认开启 Limiter**：不改 `LimiterExportAdmission`、`defaultExportUsesLimiter == false`、`packages/studio_varispeed_probe/`（`limiterInvented == false` 冻结测试全绿）。
- **诚实口径**：仅声明 Linux 本地 CPU 纯 Dart 实测通过，**不宣称**六端真机或 `V-024` / `I-060` 官方门禁已放行或结项；零触碰 `pulse_playback.inc`、`studio_media.cpp`、`SetAudioTrackState`、`syncLock`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`remainingAcceptance`、`studio_document` 与 `studio_editor_ui`。

## 4. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `v024-i060-bus-mix-preview-export-parity-plan-20261218.md` | 全文新增 | Slice 1（`2f24c024`）仅验证了单节点 Limiter 在合成信号上的资格基准，尚缺多轨 Bus Mix + 双遍 LUFS 归一化 + 可选 Limiter 的预览/导出分块等价与默认旁路保真基准 | 起草 V-024 / I-060 Slice 2 纯文档规划（限定 `packages/studio_audio_dsp/`，零 `dart:io`/`dart:ffi`，守住 `defaultExportUsesLimiter == false` 与既有官方门禁不改，仅声明 Linux 本地 CPU 验证），送四家互审（未编码、未推送） | 音频接续 V-024 / I-060 Slice 2 推进 |
