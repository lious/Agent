# XD10 Batch 26 纯文档规划：P0-A 主壳 `ComputeSessionDiagnosticsAdapter` 只读直连桥接（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4 后再进入先红后绿 TDD 编码）。
> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`3930aa65`（已合入 XD10 Batch 25 `ac3a0541` 与 P0-A UI Batch 26 `3930aa65`）。隔离工作区 `/workspace/studio-xd10-batch26-p0a-shell-bridge-plan-20261219`，分支 `xd10/batch26-p0a-shell-bridge-plan-20261219`，`remote.origin.pushurl = DISABLED`。
> **诚实口径**：仅限云端 Linux 本机 Dart / Flutter Widget 测试验证口径，**不宣称**六端（Web/macOS/Windows/Linux/iOS/Android）真机联调、直接 RTC 可用或生产商店发行验收；`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false` 三项诚实不变量继续硬锁定；`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`；预览与导出整体仍然不一致。

---

## 1. 现状与缺口（基于 `3930aa65` 代码核实）

1. **`packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart`（`ac3a0541`）**：已落地纯 Dart 只读聚合适配器 `ComputeSessionDiagnosticsAdapter.project(...)`，输出不可变 `ComputeSessionDiagnosticsSnapshot`（含 5 个诊断域 `ComputeDiagnosticsDomainReadiness`、`executionMode`、`fallbackReason`、节点与作业计数、`rejectedLiveEventCount`、`lastLiveErrorCode`、64 位十六进制 `snapshotDigest` 与三项不可覆写诚实锁）。
2. **主壳挂载链（`3930aa65`）**：
   - `StudioDesktopShellApp` → `StudioShellControllers`（`shell_panel_host.dart`）→ `DevicePairingPanel` → `CrossDeviceDispatchDiagnosticsDock`；
   - 当前 `StudioShellControllers` 仅维护 `computeScheduleNotifier` 与 `computeLiveDiagnosticsNotifier`，并透传静态可选 `CrossDeviceDiagnosticsData?`；**尚未将 `ComputeSessionDiagnosticsAdapter.project(...)` 的实时投影桥接到主壳**。
3. **本刀目标**：把 `ComputeSessionDiagnosticsAdapter.project(...)` 以单向只读、零 UI 业务聚合、Fail-Closed 方式接入 `StudioShellControllers` → `DevicePairingPanel` → `CrossDeviceDispatchDiagnosticsDock`，让主壳在展开跨端诊断 Dock 时实时展示 5 域真实就绪度（`live` / `emptyNoPeers` / `emptyNoWorkloads` / `notCollected`）、会话执行模式与确定性 `snapshotDigest`，绝不伪造远端节点、作业或遥测通过样本。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
| --- | --- | --- | --- |
| **方案 A（推荐）** | 在 `StudioShellControllers` 新增 `computeDiagnosticsNotifier`（由 `ComputeSessionDiagnosticsAdapter.project(...)` 唯一计算），经可选参数透传给 `DevicePairingPanel` → `CrossDeviceDispatchDiagnosticsDock` 只读展示 5 域就绪度条与可展开 64-hex `snapshotDigest` | 单一事实源、零 UI 业务聚合、100% 向后兼容（全部新参数默认 `null`）、零改 `studio_peer_ui` 与 11 个既有 `cross_device_*_strip.dart` | **采用** |
| 方案 B（拒绝） | 在 `CrossDeviceDispatchDiagnosticsDock.build` 内直接根据 `CrossDeviceDiagnosticsData` 各字段手算就绪度 | 与 `ComputeSessionDiagnosticsAdapter` 重复聚合，破坏确定性 `snapshotDigest` 与单向投影边界 | 拒绝 |

---

## 3. 详细设计与边界

### 3.1 `StudioShellControllers`（`packages/studio_editor_ui/lib/shell_panel_host.dart`）
- 构造函数新增可选参数 `ComputeSessionTelemetryInputs? computeTelemetry`（默认 `null`）；
- 新增字段与只读入口：
  - `late final ValueNotifier<ComputeSessionDiagnosticsSnapshot> computeDiagnosticsNotifier`；
  - `void updateComputeTelemetry(ComputeSessionTelemetryInputs? telemetry)`（更新后立即重投影，`_disposed` 时安全忽略）；
- 统一私有重投影方法 `_recomputeComputeDiagnostics()`：
  - 调用 `ComputeSessionDiagnosticsAdapter.project(coordinator: computeCoordinator, liveScheduleOverride: _activeLiveScheduleOverride, rejectedLiveEventCount: _rejectedComputeEventCount, lastLiveErrorCode: _lastComputeLiveError?.code, telemetry: _computeTelemetry)`；
  - 触发时机：构造初始化、`refreshComputeSchedule(...)`、`_onComputeLiveEvent(...)`、`_onComputeLiveStreamError(...)`、`clearComputeLiveError()`、`updateComputeTelemetry(...)`；
  - **Fail-Closed 保护**：若 `liveScheduleOverride` 或 `telemetry` 触发 `ArgumentError`（如实时事件 `sessionId` 与 `computeCoordinator.sessionId` 不一致、或负时间戳），绝不崩溃主壳；回退保留上一份有效 `computeDiagnosticsNotifier.value`，同时记录 `_lastComputeLiveError = StudioException('COMPUTE_DIAGNOSTICS_PROJECTION_REJECTED', error.toString())`、递增 `_rejectedComputeEventCount` 并刷新 `computeLiveDiagnosticsNotifier`；
  - `dispose()` 中释放 `computeDiagnosticsNotifier.dispose()`；
  - 构造 `DevicePairingPanel` 时新增透传 `computeDiagnosticsListenable: computeDiagnosticsNotifier`。

### 3.2 `StudioDesktopShellApp`（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`）
- 新增可选参数 `final ComputeSessionTelemetryInputs? computeTelemetry`（默认 `null`），原样透传给 `StudioShellControllers`。

### 3.3 `DevicePairingPanel`（`packages/studio_editor_ui/lib/device_pairing_panel.dart`）
- 新增 2 个可选参数（均默认 `null`，100% 向后兼容）：
  - `final ComputeSessionDiagnosticsSnapshot? computeDiagnosticsSnapshot;`
  - `final ValueListenable<ComputeSessionDiagnosticsSnapshot>? computeDiagnosticsListenable;`
- 优先级：`computeDiagnosticsSnapshot`（直传优先）> `computeDiagnosticsListenable`（`ValueListenableBuilder` 响应式监听）> `null`（维持 Batch 26 原样，不凭空伪造快照）；
- 将解析出的 `diagnosticsSnapshot` 透传给 `CrossDeviceDispatchDiagnosticsDock`。

### 3.4 `CrossDeviceDispatchDiagnosticsDock`（`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`）
- 新增可选参数 `final ComputeSessionDiagnosticsSnapshot? diagnosticsSnapshot`（默认 `null`）；
- 当 `diagnosticsSnapshot != null` 且 Dock 展开时，在既有空态卡片 / 11 个 strip 上方渲染纯只读 **XD10 实时五域就绪度卡**（Key：`cross-device-diagnostics-readiness-card`）：
  - 全量使用 `EditingBayTokens` + `package:material_ui/material_ui.dart`、零硬编码 `Color(0x`、零弹窗；
  - 展示 `executionMode.name`、`fallbackReason`、`onlinePeerCount` / `availableRemoteWorkerCount` / `gplBlockedPeerCount`、作业计数（`queued` / `running` / `completed` / `cancelled`）、`rejectedLiveEventCount` 与 `lastLiveErrorCode`（非空时）；
  - 逐域展示全部 5 个 `ComputeDiagnosticsDomainReadiness`（`sessionSchedule` / `workloadPartition` / `chunkAssemblyAndRetry` / `leaseWatchdogAndQuarantine` / `auditBundleAndHandoff`）的真实 `state.name`（`live` / `emptyNoPeers` / `emptyNoWorkloads` / `notCollected`）、`itemCount` 与 `reason`；
  - 展示确定性 `snapshotDigest`（默认前 16 位十六进制 + 自定义 `>= 48×48dp` 内联展开按钮 `cross-device-diagnostics-digest-toggle` 查看完整 64-hex）；
  - 三项不可关闭诚实锁徽章（`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`）继续常驻顶部，绝不提供直接 RTC 开关或关闭按钮；
- 当 `diagnosticsSnapshot == null` 时，渲染行为与 Batch 26 逐字节逻辑一致。

---

## 4. 编码阶段文件清单（仅编码阶段修改，本规划提交零代码）

| 文件 | 变更类型 | 说明 |
| --- | --- | --- |
| `packages/studio_editor_ui/lib/shell_panel_host.dart` | 扩展 | `computeTelemetry`、`computeDiagnosticsNotifier`、`updateComputeTelemetry`、Fail-Closed 投影与 `dispose` |
| `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` | 扩展 | 透传可选 `computeTelemetry` |
| `packages/studio_editor_ui/lib/device_pairing_panel.dart` | 扩展 | 透传可选 `computeDiagnosticsSnapshot` / `computeDiagnosticsListenable` |
| `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart` | 扩展 | 渲染可选只读 `diagnosticsSnapshot` 五域就绪度卡与 `>= 48×48dp` 64-hex 摘要内联展开 |
| `packages/studio_editor_ui/test/xd10_shell_diagnostics_bridge_20261219_test.dart` | 新增 | T1–T6 严格先红后绿 Widget 与控制器桥接测试 |
| `docs/studio/plan/xd10-batch26-p0a-shell-diagnostics-bridge-plan-20261219.md` | 更新 | 编码阶段追加 R2 验证记录 |

**明确零触碰清单**：
- `packages/studio_peer_ui/`（直接复用 `ac3a0541` 的 `ComputeSessionDiagnosticsAdapter`，零改源码与 `studio_peer_ui.dart` barrel）
- `packages/studio_peer_io/`、`packages/studio_document/`、`packages/studio_sdk/`、`native/`
- `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart`、全部 26 个既有 `*_strip.dart` 本体
- 字幕导出 / `CaptionStore`、音频 underrun / `SetAudioTrackState` / `syncLock`、编辑器逆操作主路径
- `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance` 与冻结测试

---

## 5. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Widget 测试口径）

- **T1（单机零遥测诚实空态）**：默认无远端节点、无 `computeTelemetry` 构建 `StudioShellControllers` + `DevicePairingPanel`，展开 `CrossDeviceDispatchDiagnosticsDock` 后展示 5 个域全部为诚实非 `live` 状态（`emptyNoPeers` / `notCollected`）、3 条不可关闭诚实锁常驻、且保留原空态提示，绝不伪造节点或通过样例。
- **T2（真实协调器状态 + `updateComputeTelemetry` 实时响应）**：向 `computeCoordinator` 注册真实节点/作业并调用 `refreshComputeSchedule()` 与 `updateComputeTelemetry(...)`（含真实 `snapshotAtMs` 与遥测切片），断言 `computeDiagnosticsNotifier` 实时更新为对应 `live` 域计数，Dock 同步渲染新 `snapshotDigest` 与五域状态。
- **T3（实时事件流错误计数 & Fail-Closed 跨会话隔离）**：向 `computeLiveEvents` 注入畸形事件或跨 `sessionId` 事件，断言主壳零崩溃、保留上一份有效快照、`rejectedLiveEventCount` 递增、`lastLiveErrorCode` 内联可见；`clearComputeLiveError()` 清除错误码文案但保留累计拒绝数。
- **T4（64-hex `snapshotDigest` 内联展开 & `>= 48×48dp` 触控目标）**：点击 `cross-device-diagnostics-digest-toggle`（实测尺寸 `>= 48×48dp`）可内联展开完整 64 位小写十六进制 `snapshotDigest` 且与 `ComputeSessionDiagnosticsAdapter.project(...)` 输出逐字一致；零弹窗。
- **T5（向后兼容）**：不传任何新参数调用 `DevicePairingPanel` / `CrossDeviceDispatchDiagnosticsDock` / `StudioDesktopShellApp` 与既有 Batch 26 行为完全兼容，既有 `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` 全部通过。
- **T6（静态门禁与全量回归）**：新增/改动 UI 文件 `Color(0x` **0 命中**；`dart:io|dart:ffi|package:studio_sdk/studio_sdk\.dart|package:flutter/material\.dart|showDialog|AlertDialog|\bDialog\b|DateTime\.now|Timer\.` **0 命中**；`dart analyze` 零新增问题；`xd10_shell_diagnostics_bridge_20261219_test.dart` + `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` + 全量 `cross_device_*_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart` 全绿。

---

## 6. 自审清单

- [x] 已对照 `3930aa65` 逐行核实 `ComputeSessionDiagnosticsAdapter.project(...)`、`StudioShellControllers`、`StudioDesktopShellApp`、`DevicePairingPanel` 与 `CrossDeviceDispatchDiagnosticsDock` 的真实签名与字段名，零虚构接口。
- [x] 已采用单一事实源方案 A（仅在控制器侧调用 `ComputeSessionDiagnosticsAdapter.project(...)`，UI 仅只读渲染），并覆盖跨会话 `ArgumentError` Fail-Closed 保护。
- [x] 已确认全部新增参数默认 `null` 向后兼容，零触碰 `studio_peer_ui`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、26 个既有 strip、schema v9 与冻结测试。
- [x] 已沿用 `EditingBayTokens` + `package:material_ui/material_ui.dart` + `>= 48×48dp` + 零弹窗 + 零 `DateTime.now`/`Timer.`，并锁死三项诚实不变量与云端 Linux 本机 Widget 测试口径。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 7. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `xd10-batch26-p0a-shell-diagnostics-bridge-plan-20261219.md` | 全文新增（R1） | `ComputeSessionDiagnosticsAdapter`（`ac3a0541`）与主壳 `CrossDeviceDispatchDiagnosticsDock`（`3930aa65`）均已在主线，但两者尚未直连，主壳无法实时展示 5 域真实就绪度与确定性 `snapshotDigest` | 基于 `3930aa65` 起草 XD10 Batch 26 纯文档规划：在 `StudioShellControllers` 引入只读 `computeDiagnosticsNotifier` 并经 `DevicePairingPanel` 透传至 `CrossDeviceDispatchDiagnosticsDock` 展示 5 域真实就绪度与可展开 64-hex `snapshotDigest`，零 UI 业务聚合、Fail-Closed 隔离跨会话错误、100% 向后兼容；送四方审核 | 完成 P0-A 跨端真实数据到主壳的端到端只读接线 |
### R2（TDD 编码落地与验证记录，2026-12-19）
- 四方规划审核已齐 4/4 ✅（啾啾、音频、字幕导出、美术设计）；
- 在独立工作区 `/workspace/studio-xd10-batch26-p0a-shell-bridge-code-20261219`（分支 `xd10/batch26-p0a-shell-bridge-code-20261219`，基线 `3930aa65`）严格按先红后绿 TDD 落地：
  - 实码类名核实：`packages/studio_editor_ui/lib/shell_panel_host.dart` 中控制器类名为 `ShellPanelControllers`（计划文档简称 `StudioShellControllers`）；
  - 已改 4 份主壳/面板文件（`shell_panel_host.dart`、`studio_desktop_shell_app.dart`、`device_pairing_panel.dart`、`cross_device_dispatch_diagnostics_dock.dart`）+ 新增 `test/xd10_shell_diagnostics_bridge_20261219_test.dart`（T1–T5）；
  - 先写测试实测红灯（缺 `computeDiagnosticsNotifier` / `updateComputeTelemetry` / `readinessCardKey` / `digestToggleKey`），随后最小实现转绿；
  - 静态扫描 T6 全 0 命中，`dart analyze` 零 error/warning，`flutter test --no-pub` 36/36 全绿（含 T1–T5 + Batch 26 主壳入口 4/4 + 全量 `cross_device_*` + Batch 25 `EditingBayTokens` 3/3）。
