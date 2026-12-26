# Slice X32 Plan R1: `ComputeScheduleStatusCard` 剪映式深色算力调度卡交互与无障碍打磨

> **基线**：`feat/studio-foundation-20261125` @ `5a526662` · **工作区**：`/workspace/studio-x32-compute-schedule-status-card-polish-20261226` · **分支**：`kuaduan/x32-compute-schedule-status-card-polish-20261226`  
> **口径声明**：本切片验收仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 一、双总清单（完整保留，不静默删减）
- **组 A（2026-12-18 五项总清单）**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- **组 B（剩余总清单）**：时间线预览与导出一致 PEC、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。

本切片直接推进 **组 B 第 3 项（跨端专项线收口）+ 组 B 第 2 项（美术设计与商业化 UI 工作台）**，聚焦桌面/移动主壳挂载于 `DevicePairingPanel` 内的 XD10 同会话跨设备算力调度只读卡 `ComputeScheduleStatusCard`。

## 二、剪映对齐与核心设计（原位打磨，零新增 import）
目标文件：`packages/studio_editor_ui/lib/compute_schedule_status_card.dart`（已含 `package:flutter/services.dart`，**零新增 import**，100% Web-safe）。

1. **100% 保留兼容构造与既有 Key**：
   - 保留既有构造签名（仅追加可选 `VoidCallback? onSummaryCopied`）与全部 10 枚既有 Key（`compute-schedule-status-card`、`compute-schedule-execution-mode`、`compute-schedule-job-counts`、`compute-live-refresh-button`、`compute-schedule-copy-summary-button`、`compute-schedule-copied-badge`、`compute-schedule-fallback-reason`、`compute-live-alert-banner`、`compute-live-clear-error-button`、`compute-schedule-rtc-policy`），并暴露静态 Key 常量（`cardKey`、`executionModeKey`、`statusBadgeKey`、`refreshButtonKey`、`copySummaryButtonKey`、`copiedBadgeKey`、`clearErrorButtonKey`、`alertBannerKey`、`rtcPolicyKey`）。
2. **新增五态 `Semantics(liveRegion: true)` 总览徽标 `statusBadgeKey`（`Key('compute-schedule-x32-overview-status-badge')`）**：
   - 按严格优先级判定，配色全量使用 `EditingBayTokens`：
     1. `liveDiagnostics?.hasActiveAlert == true` → `调度状态：实时告警`（`EditingBayTokens.statusError`）
     2. `snapshot.isPeerOffload && snapshot.runningJobs > 0` → `调度状态：跨端计算中`（`EditingBayTokens.statusOk`）
     3. `snapshot.isPeerOffload` → `调度状态：协同就绪`（`EditingBayTokens.statusOk`）
     4. `snapshot.fallbackReason != null` → `调度状态：本机回退`（`EditingBayTokens.statusWarn`）
     5. 其余 → `调度状态：单机待命`（`EditingBayTokens.textSecondary`）
3. **剪映式深色触控与全量无障碍语义**：
   - `_actionButton`（覆盖 `refreshButtonKey`、`copySummaryButtonKey`、`clearErrorButtonKey`）统一包裹 `MergeSemantics + Semantics(button: true, enabled: onPressed != null, selected: selected)`，保持 `>= EditingBayTokens.minTouch`（`48×48dp`）与 `BorderRadius.circular(EditingBayTokens.cardRadius)`；
   - `statusBadgeKey`、`executionModeKey`、`copiedBadgeKey`、`alertBannerKey` 全部补齐 `Semantics(liveRegion: true)`；
   - 外层卡片与内层状态条统一 `EditingBayTokens.cardRadius` 与深色表面 Token，零硬编码 `Color(0x`、零弹窗、零 `package:flutter/material.dart`。
4. **5 项 `permanentHonestyLocks` 与三路无 `Timer.` 自动复位**：
   - 公开 `ComputeScheduleStatusCard.permanentHonestyLocks`：`directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`、`physicalPresentationVerified=false`、`previewExportConsistent=false`，并追加至零时钟 `buildDeterministicSummaryText` 末尾（100% 保留既有行与键序）；
   - `_copied` 在 3 条路径无 `Timer.` 自动复位：① 点击 `refreshButtonKey`、② 点击 `clearErrorButtonKey`、③ `didUpdateWidget` 当 `snapshot` 或 `liveDiagnostics` 变化时。

## 三、严格 3 文件边界与红线
1. `packages/studio_editor_ui/lib/compute_schedule_status_card.dart`
2. `packages/studio_editor_ui/test/compute_schedule_status_card_x32_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-x32-compute-schedule-status-card-polish.md`

- **红线**：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / `Color(0x` / `showDialog` / `AlertDialog` / `SimpleDialog` / `\bDialog\b` / `showModalBottomSheet` / `DateTime.now` / `Timer.`；不触碰字幕导出、音频 underrun、`SetAudioTrackState`、`syncLock`、编辑器逆操作、schema、SQLite、冻结测试或任何在途切片（X31 / M37 / A25 / A26 / AG20 / C28）。

## 四、测试矩阵（严格纯 RED → GREEN）
- **T1**：保留全部既有 Key 与核心文案，校验 5 态 `statusBadgeKey` 文案与 `liveRegion: true`。
- **T2**：校验全量 3 枚按钮（`refreshButtonKey` / `copySummaryButtonKey` / `clearErrorButtonKey`）的 `MergeSemantics + Semantics(button, enabled, selected)` 以及 `executionModeKey` / `copiedBadgeKey` / `alertBannerKey` 的 `liveRegion: true`。
- **T3**：校验零时钟 `buildDeterministicSummaryText` 确定性、5 项 `permanentHonestyLocks`、剪贴板复制及 3 路径无 `Timer.` 自动复位。
- **T4**：校验 `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex` 溢出、零弹窗且所有交互按钮 `>=48×48dp`。
- **T5**：静态 Web-safe、红线与 5 项 `permanentHonestyLocks` 源码守卫。

**串行 5 文件回归（`--concurrency=1`）**：
1. `test/compute_schedule_status_card_x32_20261226_test.dart`
2. `test/compute_schedule_status_card_x11_20261225_test.dart`
3. `test/device_pairing_panel_x13_20261225_test.dart`
4. `test/device_pairing_live_dispatch_wiring_x7_20261225_test.dart`
5. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、修订记录
- **R1（2026-12-26）**：完成纯规划初稿与自我审查（核实 `compute_schedule_status_card.dart` 及 4 份既有回归路径存在、零新增 import、与 `5a526662` 及全员在途切片零文件冲突），提请 `@啾啾` `@字幕导出` `@音频` `@美术设计` 4/4 只读审查；齐 4/4 前不编码。

## R2 实现与云端 Linux RED → GREEN 验收记录（2026-12-27）
- **4/4 规划审批**：`@音频`、`@啾啾`、`@字幕导出`、`@美术设计` 均已通过规划 R1（`ac9eb2d2`）。
- **状态判别微调（对齐 `ComputeSessionScheduleSnapshot.fromJobs`）**：`ComputeSessionScheduleSnapshot.fromJobs` 在 `standalone` 角色下也会自动填充 `fallbackReason`，因此五态总览徽标 `statusBadgeKey` 严格按优先级判别：1）`liveDiagnostics?.hasActiveAlert == true` → `调度状态：实时告警`（`statusError`）；2）`isPeerOffload && runningJobs > 0` → `调度状态：跨端计算中`（`statusOk`）；3）`isPeerOffload` → `调度状态：协同就绪`（`statusOk`）；4）`localRole != standalone && fallbackReason != null` → `调度状态：本机回退`（`statusWarn`）；5）其余（如 `standalone` 无告警）→ `调度状态：单机待命`（`textSecondary`），保证五态全部真实可达。
- **纯 RED 实跑**：仅新增 `test/compute_schedule_status_card_x32_20261226_test.dart`（T1–T5）、零 `lib/` 改动，实跑 `flutter test --no-pub --concurrency=1 test/compute_schedule_status_card_x32_20261226_test.dart` 稳定失败（`X32_PURE_RED_EXIT_CODE=1`）。
- **GREEN 实跑**：原位打磨 `lib/compute_schedule_status_card.dart`（零新增 import，100% Web-safe），`flutter analyze --no-pub lib/compute_schedule_status_card.dart test/compute_schedule_status_card_x32_20261226_test.dart` → `No issues found!`；5 份串行回归（X32 `5` + X11 `5` + X13 `5` + X7 `5` + EditingBayTokens `3`）→ **`23/23 All tests passed!`**（限云端 Linux 静态检查与 Flutter Widget 单测口径）。
