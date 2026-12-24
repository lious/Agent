# Slice A6 规划：剪映式音频淡入淡出包络、主总线混音与只读响度诊断独立控件（`AudioEnvelopeLoudnessStrip`）

- **日期**：2026-12-25
- **基线**：`5978ed40`（`feat/studio-foundation-20261125`）
- **独立分支**：`audio/a6-envelope-loudness-strip-20261225`
- **工作区**：`/workspace/studio-audio-a6-envelope-loudness-20261225`（`remote.origin.pushurl = DISABLED`）
- **范围性质**：纯新增 3 文件（规划文档 + 独立 UI 控件 + Widget/静态红线 TDD 测试），与 Slice U5 / M3 / X2 / C2 零文件冲突。

## 1. 方案对比与选型

| 维度 | 方案 A（已选定）：纯新增独立控件 `AudioEnvelopeLoudnessStrip` | 方案 B：直接修改共享面板 `professional_workbench_panels.dart` |
| --- | --- | --- |
| 文件冲突风险 | 零冲突（纯新增 3 文件），不与 U5 / M3 / X2 / C2 抢共享文件 | 与 Slice U5 共享面板改造直接冲突 |
| 接口复用 | 直接复用既有 `doc.SetGainKeyframe`、`doc.RemoveGainKeyframe`、`doc.CompoundEditOperation`、`doc.SetMasterAudio`、`EditorLoudnessMeterController` | 相同，但耦合度高 |
| 回归面 | 仅增量覆盖，不破坏 A5 与现有工作台布局 | 容易引入布局/会话回归 |

## 2. 剪映（Jianying / CapCut）交互逻辑对齐

1. **淡入 / 淡出快捷包络（剪映「音频 → 淡化」习惯）**：
   - 提供单点快捷预设「淡入 0.5s / 1.0s / 2.0s」、「淡出 0.5s / 1.0s / 2.0s」与「清除边界关键帧」；
   - 根据 R1 审核要求，每次淡入、淡出或清除边界关键帧均通过既有 `doc.CompoundEditOperation` 打包为**单次原子事务**提交，确保**点一次淡入/淡出 = 1 步 Undo/Redo 完整回退与重做两个端点**；
   - 时间点自动对齐 48 kHz 音频采样网格（`doc.quantizeAudioSample`），片段时长短于预设时长时自动钳制到片段区间内。
2. **主总线混音控制（Master Bus）**：
   - 内联展示主总线当前增益（`[-96, 12] dB`）、声像（`[-1.0, 1.0]`）、静音（`M`）与独奏（`S`），直连既有 `doc.SetMasterAudio`；
   - 快捷步进（`-3 dB` / `0 dB 归零` / `+3 dB`、声像 `L` / `C` / `R`、主总线静音/独奏切换）即点即生效，零弹窗、支持 1 步 Undo/Redo。
3. **只读响度诊断卡（绝不虚报、绝不改导出路径）**：
   - 可选挂载 `EditorLoudnessMeterController`，只读展示 `integratedLufs`、`truePeakDbTp`、`maxGainReductionDb` 及 `lastError`；
   - 常驻 5 枚不可关闭诚实锁徽标：
     - `defaultExportUsesLimiter == false`
     - `v024OfficialGateFlipped == false`
     - `i060Claimed == false`
     - `i023Closed == false`
     - `physicalPresentationVerified == false`
   - 不提供任何开启默认导出 limiter、关闭 I-023 或宣称 V-024/I-060 通过的控件。
4. **准入红线与内联反馈**：
   - 视频轨 / 字幕轨点击淡入/淡出/清除时零写入文档，内联展示 `FEATURE_NOT_IMPLEMENTED`；
   - 锁定音频轨提交时捕获并内联展示 `FIELD_LOCKED`，零弹窗、文档零污染；
   - `syncLock` 全程保持 `false`，绝不擅自打开。
5. **三端触控与令牌规范**：
   - 100% Web-safe（零 `package:flutter/material.dart`、`dart:io`、`Color(0x`、`showDialog`、`AlertDialog`、`DateTime.now`、`Timer.`、`studio_sdk.dart` native barrel）；
   - 纯 `EditingBayTokens` 令牌；`1280×800`、`390×844`、`844×390` 全交互 `>= 48×48dp` 零溢出。

## 3. TDD 验收矩阵（6 组测试）

- **T1（淡入/淡出单步 Compound 事务 + 1 步 Undo/Redo）**：点击「淡入 1.0s」写入 2 个 48kHz 量化关键帧（`-60 dB → 0 dB`），**1 步 Undo 即清掉整段淡入的两个端点**，1 步 Redo 完整恢复；点击「淡出 0.5s」与「清除边界关键帧」同样 1 步 Undo/Redo 完整回退与恢复。
- **T2（主总线 `SetMasterAudio` 混音 + 1 步 Undo/Redo）**：主总线增益 `-3 dB`、声像切换、静音切换通过 `doc.SetMasterAudio` 真实写入 `audioBuses[masterBusId]`，1 步 Undo 精确还原且不触碰任何轨道 `syncLock`。
- **T3（只读响度诊断 + 5 枚不可关闭诚实锁）**：接入 `EditorLoudnessMeterController` 并触发本地测量后，内联只读展示 LUFS / True Peak / GR 读数，且 5 枚诚实锁常驻、`defaultExportUsesLimiter == false`、`v024Claimed == false`、`i060Claimed == false`。
- **T4（非音频轨 `FEATURE_NOT_IMPLEMENTED` + 锁定轨 `FIELD_LOCKED` 零污染）**：视频轨与字幕轨操作返回内联 `FEATURE_NOT_IMPLEMENTED` 且 `revision` 不变；锁定音频轨返回内联 `FIELD_LOCKED` 且 `revision` 不变，零弹窗。
- **T5（三端视口 `>=48×48dp` 零溢出）**：`1280×800`、`390×844`、`844×390` 均无 `RenderFlex` 溢出且核心交互控件满足 `>= 48×48dp`。
- **T6（静态 Web-safe 与红线守卫）**：静态扫描 `audio_envelope_loudness_strip.dart` 零禁用 import / 零硬编码色值 / 零弹窗 / 零墙钟 / 零 `syncLock: true` / 零 limiter 默认启用。

## 4. 自审清单

- [x] 仅云端 Linux Flutter Widget 本机口径验证，不宣称真机硬件、I-023 关闭、V-024/I-060 通过或六端验收。
- [x] 零触碰 `native/`、Pulse `prepare/poll/dispatch`、`LimiterExportAdmission`、`syncLock`、字幕导出、编辑器逆操作矩阵、跨端/RTC。
- [x] 纯新增 3 文件，零冲突。

## 5. 审核意见与修改记录表

| 轮次 | 提出方 | 涉及文档/章节 | 修改前 | 修改后 | 状态 |
| --- | --- | --- | --- | --- | --- |
| R1 | `@啾啾`（`@字幕导出`、`@跨端` 附议） | 本文档 §2.1 & §3 T1；`audio_envelope_loudness_strip.dart`；`audio_envelope_loudness_strip_a6_20261225_test.dart` | 单次点击「淡入 / 淡出 / 清除边界关键帧」可能按 2 次独立 `SetGainKeyframe`/`RemoveGainKeyframe` 提交，导致需 2 步 Undo 才能撤销 | 统一使用既有 `doc.CompoundEditOperation` 将淡入、淡出及清除边界关键帧打包为单次原子事务提交（1 次点击 = 1 步 Undo/Redo），并在 T1 显式断言 1 步 Undo 清掉淡入的两个端点 | 已落地 |
