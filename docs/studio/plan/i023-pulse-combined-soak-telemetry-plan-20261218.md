# 音频 I-023 Slice 3：PulseAudio 复合场景（启动/暂停恢复/快速 Seek/双 Sink 重绑）长稳压测与只读遥测汇总规划（2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`，**纯规划文档，零产品代码修改**）。待 `Studio开发` 群四位助手（啾啾、美术设计、跨端、字幕导出）互审通过后再进入 TDD 编码与 Linux 本地 PulseAudio null-sink 实测。
> 基线：`origin/feat/studio-foundation-20261125` = `b89a91f6`。
> 工作区：`/workspace/studio-audio-i023-slice3-plan-20261218`，分支 `audio/i023-slice3-soak-telemetry-plan-20261218`，`origin` push URL = `DISABLED`；不推送，不合入 `main`。

## 1. 背景与目标

- I-023 Slice 1（`7c641b28`）验证了单 null-sink 20× 启动/暂停恢复预填充；Slice 2（`2344fd38`）新增了只读 `uncorkPrefillElapsedUsec` 诊断字段并验证了双 null-sink 10× rebind 与 30× 快速 seek。
- 实际回放中，间歇性 underrun 最容易在**复合连续状态切换**（启动 → 播放 → 快速 seek → 暂停 → 恢复 → sink 重绑 → 再 seek → 暂停恢复）交错发生时暴露；同时目前缺少纯 Dart 的结构化遥测聚合器来统一审计多轮压测快照并强制 fail-closed 判定。
- 本切片**零改动任何 C++ 文件**（不碰 `pulse_playback.inc` 与 `studio_media.cpp`，与 @啾啾 PEC G12 完全零冲突），在 `packages/studio_sdk/` 内补齐纯 Dart 遥测聚合器与 Linux 复合压测套件。

## 2. 改动范围（严格限定在 `packages/studio_sdk/`，零跨线冲突）

1. **新增纯 Dart 遥测聚合模块** `packages/studio_sdk/lib/src/audio/i023_pulse_telemetry_summary.dart`（**零 `dart:io` / `dart:ffi` / `package:flutter/`**）：
   - `I023PulseSnapshotSample`：只读解析既有 Pulse 状态快照字段（`underruns`、`underflowIndexBytes`、`writableBytesAtUnderflow`、`uncorkPrefillElapsedUsec`、`clockSource`、`physicalPresentationVerified`、`fault`）。
   - `I023PulseSoakSummary`（含确定性 `toJson()`）：汇总 `sampleCount`、`totalUnderruns`、`faultCount`、`maxUncorkPrefillElapsedUsec`、`minWritableBytesAtUnderflow`、`allClockSourcesNonInterpolated`（严格要求全部为 `"pulse-service-noninterpolated"`）、`anyPhysicalPresentationClaimed`（严格要求全部为 `false`）、`passed`（fail-closed：任一 `underruns > 0`、`fault != null`、时钟源偏离或误报 `physicalPresentationVerified: true` 即为 `false`），并固定输出诚实字段 `verifiedOnLinuxNullSinkOnly: true`、`realHardwareAccepted: false`、`i023Closed: false`。
   - `I023PulseTelemetryAggregator.summarize(Iterable<Map<String, Object?>> snapshots)`：无状态纯函数，零副作用。
2. **新增 TDD 单测与 Linux 复合压测** `packages/studio_sdk/test/audio/i023_pulse_combined_soak_linux_test.dart`：
   - **用例 1（纯 Dart fail-closed 负例）**：验证 `I023PulseTelemetryAggregator` 在出现 `underruns: 1`、`fault: "underrun"`、非 `"pulse-service-noninterpolated"` 时钟源或 `physicalPresentationVerified: true` 时一律返回 `passed == false`，且 `toJson()` 确定性一致；
   - **用例 2（Linux PulseAudio 双 null-sink 复合长稳压测）**：在隔离双 null-sink 下连续执行 15 轮交错切换（启动 → 播放 → 快速 seek → 暂停 → 恢复 → sink 重绑 → 近尾 seek → 暂停恢复），采集每轮真实快照交由 `I023PulseTelemetryAggregator` 汇总并断言 `totalUnderruns == 0`、`faultCount == 0`、`allClockSourcesNonInterpolated == true`、`anyPhysicalPresentationClaimed == false`。

## 3. 全局红线与诚实边界

- **官方主路径不变**：零改动 `native/studio_media/src/pulse_playback.inc` 与 `studio_media.cpp`，保持 `pa_mainloop_prepare(loop, 2000)/poll/dispatch`、`AUDIO_QUEUE_LIMIT`、`underflow` fail-closed、`clockSource: "pulse-service-noninterpolated"` 与 `physicalPresentationVerified: false`。
- **诚实口径**：仅在云端 Linux 虚拟 PulseAudio null-sink 实测；**单次全绿绝不等于 I-023 间歇性真机 underrun 已根治或结项**，I-023 保持开放。零触碰 `SetAudioTrackState`、`syncLock`、Limiter 门禁、schema v9、`studio_document`、`studio_editor_ui` 与 `studio_peer_*`。

## 4. 自审与修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `i023-pulse-combined-soak-telemetry-plan-20261218.md` | 全文新增 | I-023 Slice 1/2 分别独立测了单 sink 启动/恢复与双 sink 重绑/seek，尚缺交错复合状态切换压测与纯 Dart fail-closed 遥测汇总器 | 起草 I-023 Slice 3 纯文档规划（限定 `packages/studio_sdk/`，零改 C++ 与 PEC G12 零冲突，仅声明 Linux null-sink 验证且 I-023 保持开放），送四家互审（未编码、未推送） | 音频接续 I-023 Slice 3 推进 |
