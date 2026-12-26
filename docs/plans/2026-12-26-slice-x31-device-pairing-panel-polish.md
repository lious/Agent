# Slice X31 规划：`DevicePairingPanel` 剪映式深色设备配对总面板、五态总览徽标与全量无障碍语义打磨

- 日期：2026-12-26
- 作者：跨端（`Grok Bot <grok-bot@example.invalid>`）
- 基线提交：`539d5007`（`origin/feat/studio-foundation-20261125`）
- 独立分支：`kuaduan/x31-device-pairing-panel-polish-20261226`
- 状态：规划 R1（已自审，待 4/4 只读审查通过后按纯 RED → GREEN 实施）

> **诚实口径声明**：本切片仅在云端 Linux CPU 环境下执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable=false`）或任意 ASS 无损往返；不触碰字幕导出、音频 underrun、`syncLock`、编辑器逆操作矩阵、`schemas/project.schema.json` 或 SQLite `user_version=9`。

## 1. 总清单保留（严格继承组 A / 组 B，无缩水）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片仅打磨只读设备配对与跨端调度入口壳层，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：由 `@啾啾` 按 AG 系列推进，本切片零触碰）
3. **跨端工程互通与归档**（本切片直接推进：打磨桌面/移动主壳挂载的 `DevicePairingPanel`，与 `CrossDeviceDispatchDiagnosticsDock`、`CrossDeviceProjectHandoffPanel` 保持统一剪映深色语汇与无障碍语义）
4. **后台任务中心**（保留：后续继续按独立切片推进）
5. **全量测试**（保留：本切片新增 X31 T1–T5 并串行回归 5 份既有相关测试；全量测试保持敞口）

### 组 B（其余总清单）
6. **PEC 预览与导出一致**（保留：`previewExportConsistent=false` 永久诚实锁不变）
7. **美术设计与商业化 UI 工作台**（协同：统一遵循 `EditingBayTokens` 剪映深色工作台 token 与 `>= 48×48dp` 触控规范）
8. **音频/字幕/跨端三条专项线收口**（本切片推进跨端主壳 `DevicePairingPanel` 收口）
9. **六端全量可视化交互测试**（保留：`sixPlatformVerified=false`、`physicalPresentationVerified=false`，仅在云端 Linux 覆盖 `1280×800` / `390×844` / `844×390` 三视口零溢出）

## 2. 现状问题与方案对比

当前 `packages/studio_editor_ui/lib/device_pairing_panel.dart`（478 行，主壳设备配对与跨端调度总面板，直接挂载 `ComputeScheduleStatusCard`、`CrossDeviceDispatchDiagnosticsDock` 与 `CrossDeviceProjectHandoffPanel`）存在 4 处剪映交互与无障碍缺口：
1. **缺少五态 `Semantics(liveRegion: true)` 总览徽标**：现有 `device-pairing-status-badge` 仅区分 3 档边框色且无 `liveRegion`，无法在屏幕阅读器与视觉上清晰区分「实时告警 / 协同在线 / Web受限只读 / 宿主已挂载 / 单机本地」5 态。
2. **全量 4 枚交互按钮缺少 `MergeSemantics + Semantics(button: true, selected: ...)`**：`device-pairing-section-all`、`device-pairing-section-compute`、`device-pairing-section-handoff`、`device-pairing-copy-summary` 均无 `MergeSemantics + Semantics` 语义包装；`device-pairing-copied-badge` 缺少 `Semantics(liveRegion: true)`。
3. **缺少公开 `permanentHonestyLocks` 常量与 `verifiedOnCloudLinuxOnly` / `previewExportConsistent` 摘要锁**：当前 `buildDeterministicPairingSummaryText` 仅列 3 项 honesty 字段，未公开 5 项 `permanentHonestyLocks`，且 6 枚既有 Key 散落在 build 内部而非公开 `static const Key`。
4. **缺少 `didUpdateWidget` 与 listenable 变更无 `Timer.` 自动复位**：切换 `computeSchedule`、`isWeb`、`nativePeerPanel`、`projectHandoffPanel` 或 `computeScheduleListenable` / `computeLiveDiagnosticsListenable` 推送新值时，`_copied` 不会自动复位。

### 方案比选
| 方案 | 结论与权衡 |
| --- | --- |
| **A. 原位打磨 `DevicePairingPanel`（100% 兼容构造与既有 Key）** | **选用**。零破坏主壳及 X2 / X7 / X8 / X13 / M4 全部 11 份既有测试；**零新增 import**（已含 `package:flutter/services.dart`，100% Web-safe）；一次收口五态 `liveRegion` 徽标、全量 4 枚按钮无障碍语义、5 项 `permanentHonestyLocks` 与多路无 `Timer.` 自动复位。 |
| B. 新建 `DevicePairingPanelV2` 替换 | 否决。会造成双实现分叉并破坏既有主壳与测试引用。 |

## 3. 详细设计（严格对齐剪映深色工作台规范）

1. **兼容构造与既有 Key 100% 保留**：
   - 构造签名零破坏（不改任何必填/可选参数）。
   - 将既有 6 枚 Key 公开为 `static const Key`（值 100% 不变）：
     - `panelTileKey = Key('device-pairing-panel')`
     - `legacyStatusBadgeKey = Key('device-pairing-status-badge')`
     - `copySummaryKey = Key('device-pairing-copy-summary')`
     - `copiedBadgeKey = Key('device-pairing-copied-badge')`
     - `sectionAllKey = Key('device-pairing-section-all')`
     - `sectionComputeKey = Key('device-pairing-section-compute')`
     - `sectionHandoffKey = Key('device-pairing-section-handoff')`
   - 新增 1 枚五态总览 Key：`statusBadgeKey = Key('device-pairing-x31-overview-status-badge')`。
2. **五态 `Semantics(liveRegion: true)` 总览徽标（`statusBadgeKey`）**：
   - 优先级从高到低：
     1. `diagnostics?.hasActiveAlert == true` → **`状态：实时告警`**（`EditingBayTokens.statusError`）
     2. `snapshot.connectedPeerCount > 0` → **`状态：协同在线`**（`EditingBayTokens.statusOk`）
     3. `widget.isWeb` → **`状态：Web受限只读`**（`EditingBayTokens.statusWarn`）
     4. `widget.nativePeerPanel != null || widget.projectHandoffPanel != null` → **`状态：宿主已挂载`**（`EditingBayTokens.statusInfo`）
     5. 其余单机本地兜底 → **`状态：单机本地`**（`EditingBayTokens.textSecondary`，底色 `EditingBayTokens.surfaceRaised`）
   - 既有 `legacyStatusBadgeKey`（`角色: ... · 已连 N 台 · 直接RTC不可用`）与 `copiedBadgeKey` 同步包裹 `Semantics(liveRegion: true)`，既有文案 100% 保留。
3. **全量 4 枚交互按钮无障碍语义 + `>= 48×48dp` 触控**：
   - `sectionAllKey`（`selected: _section == _PairingSectionFilter.all`）
   - `sectionComputeKey`（`selected: _section == _PairingSectionFilter.compute`）
   - `sectionHandoffKey`（`selected: _section == _PairingSectionFilter.handoff`）
   - `copySummaryKey`（`selected: _copied`）
   - 全部包裹 `MergeSemantics + Semantics(button: true, selected: ...)`，并保持 `>= EditingBayTokens.minTouch`（`48×48dp`）；空态交接卡 `device-pairing-handoff-empty` 补齐 `clipBehavior: Clip.antiAlias`。
4. **5 项 `permanentHonestyLocks` 与零时钟确定性摘要**：
   - 公开常量 `permanentHonestyLocks`：
     `directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`、`physicalPresentationVerified=false`、`previewExportConsistent=false`。
   - `buildDeterministicPairingSummaryText` 100% 保留既有 5 行键序与文案，在 `honesty:` 行后追加 `verifiedOnCloudLinuxOnly=true; previewExportConsistent=false`（禁用 `DateTime.now` / `Timer.`，同输入字节恒等）。
5. **多路无 `Timer.` 自动复位 `_copied`**：
   - 切换分区（`_selectSection`）、`didUpdateWidget`（`computeSchedule` / `isWeb` / `nativePeerPanel` / `projectHandoffPanel` / listenable 变更）以及监听 `computeScheduleListenable` / `computeLiveDiagnosticsListenable` 推送更新时，自动将 `_copied` 复位为 `false`；`dispose` 干净解绑监听。

## 4. 严格 3 文件边界与红线守卫

- 仅允许改动以下 3 个文件（**零新增 import**，100% Web-safe，与在途 M36 / A25 / C27 / AG19 零文件冲突）：
  1. `packages/studio_editor_ui/lib/device_pairing_panel.dart`
  2. `packages/studio_editor_ui/test/device_pairing_panel_x31_20261226_test.dart`（新增 T1–T5）
  3. `docs/plans/2026-12-26-slice-x31-device-pairing-panel-polish.md`
- 禁止出现：`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`、`package:studio_sdk/studio_sdk.dart`、`Color(0x`、`showDialog`、`AlertDialog`、`SimpleDialog`、`\bDialog\b`、`showModalBottomSheet`、`DateTime.now`、`Timer.`。

## 5. 纯 RED → GREEN 测试矩阵（T1–T5）与 6 文件串行回归

- **T1**：既有 6 枚 Key 与文案保真，五态 `liveRegion` `statusBadgeKey` 逐态切换断言（实时告警 / 协同在线 / Web受限只读 / 宿主已挂载 / 单机本地）。
- **T2**：全量 4 枚交互按钮 `MergeSemantics + Semantics(button: true, selected: ...)` 与 `legacyStatusBadgeKey` / `copiedBadgeKey` `liveRegion` 断言。
- **T3**：零时钟确定性 `buildDeterministicPairingSummaryText`、一键复制剪贴板写入、`didUpdateWidget` + `computeScheduleListenable` + `computeLiveDiagnosticsListenable` + 切分区四路无 `Timer.` 自动复位。
- **T4**：三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出与全量按钮 `>= 48×48dp` 触控验证。
- **T5**：静态 Web-safe、红线正则零命中与 5 项 `permanentHonestyLocks` 守卫。
- **串行 6 文件回归**（全部既有测试路径均已核实存在）：
  1. `test/device_pairing_panel_x31_20261226_test.dart`
  2. `test/device_pairing_panel_x13_20261225_test.dart`
  3. `test/device_pairing_live_dispatch_wiring_x7_20261225_test.dart`
  4. `test/main_shell_p0a_diagnostics_entrypoints_20261219_test.dart`
  5. `test/cross_device_dispatch_shell_live_wiring_x8_20261225_test.dart`
  6. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 6. 修改记录

| 版本 | 日期 | 变更摘要 |
| --- | --- | --- |
| R1 | 2026-12-26 | 基于主线 `539d5007` 撰写 Slice X31 规划 R1（`DevicePairingPanel` 五态 `liveRegion` 总览徽标、全量 4 枚按钮无障碍语义、5 项 `permanentHonestyLocks`、零时钟摘要与多路无 `Timer.` 自动复位），自审无占位符与冲突，提请 4/4 只读审查。 |

### R2 修订与纯 RED → GREEN 实证（2026-12-26）
- **规划 4/4 审批齐备**：`@美术设计`、`@啾啾`、`@字幕导出`、`@音频` 四方只读审查 R1（`e7120f01`）全部通过。
- **纯 RED 实证**：先新增 `packages/studio_editor_ui/test/device_pairing_panel_x31_20261226_test.dart`（T1–T5）、零改 `lib/device_pairing_panel.dart`，实跑 `X31_PURE_RED_EXIT_CODE=1`。
- **GREEN 与全量验证**：
  - 静态红线与分析：`X31_REDLINE: CLEAN`（零新增 import，100% Web-safe），`flutter analyze --no-pub lib/device_pairing_panel.dart test/device_pairing_panel_x31_20261226_test.dart` → `No issues found!`。
  - 串行 6 文件回归（`--concurrency=1`）：X31 `5` + X13 `5` + X7 `5` + P0A `4` + X8 `5` + EditingBayTokens `3` → **`27/27 All tests passed!`**。
  - 口径声明：仅代表云端 Linux 静态检查与串行 Flutter Widget 单测通过，不宣称物理真机验收、六端全量完成、PEC 达成或直接 RTC 可用。
