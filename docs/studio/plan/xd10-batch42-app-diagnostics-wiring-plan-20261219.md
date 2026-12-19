# XD10 Batch 42 纯文档规划 R1：`fromSessionTelemetry` 全量 Fleet 投影与真实 App 诊断注入（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划（零代码改动），基于最新主线 `bae526a9`（已合入 XD10 Batch 41 `baaed119`、UI Batch 44 `9c3a1147` 与 PEC G44 `bae526a9`），提请 Studio开发 四方（啾啾 / 字幕导出 / 音频 / 跨端）4/4 独立审阅。

## 1. 背景与现状核验（基于 `bae526a9` 实码）
1. **`ComputeSessionTelemetryInputs` 缺口**（`packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart:78–98`）：
   - 目前仅包含 Batch 17–25 的 8 个可选字段（`activePartitionPlan`、`prioritizedWorkloads`、`activeAssemblyReport`、`peerHeartbeats`、`activeLeases`、`finalizationReceipts`、`baselineAuditBundle`、`snapshotAtMs`），尚未承载 Batch 35–44 的 fleet 诊断产物与 Batch 41 的混沌回归套件报告。
2. **`CrossDeviceDiagnosticsData.fromSessionTelemetry` 缺口**（`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart:138–226`）：
   - `CrossDeviceDiagnosticsData` 本身已具备全部 9 项 Batch 35–44 fleet 字段（`fleetSummary`、`fleetRemediationPlan`、`fleetExecutionReport`、`fleetCoordinatorSyncReport`、`controlLoopSnapshot`、`liveTransportBridge`、`auditTrail`、`wireMesh`、`chaosReport`）并在 `hasAnyArtifact`（`:100–120`）中计入，但 `fromSessionTelemetry` 目前未投影这 9 项字段，导致通过遥测入口传入 fleet 产物时全部丢失并回退为空态。
3. **真实 App 接线缺口**（`apps/studio_demo/lib/main.dart:218` 与 `apps/studio_web/lib/main.dart:120`）：
   - `StudioDesktopShellApp`（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:128–130, 211–213, 394–396`）已开放 `crossDeviceDiagnostics`、`computeTelemetry`、`computeTelemetryEvents` 三个参数并透传至工作台诊断 Dock，但 `apps/studio_demo` 与 `apps/studio_web` 均未传参（全目录 0 引用），导致真实 App 中已挂载的 11 条跨端诊断 Dock 始终落回空态。

## 2. 方案对比与选型
- **方案 A（选用，纯被动只读透传 + 诚实宿主接线，零伪造节点、零自动联网）**：
  1. **扩展 `ComputeSessionTelemetryInputs`**（`packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart`）：
     - 向后兼容地新增可选只读字段（默认全 `null`）：`fleetSummary`、`fleetRemediationPlan`、`fleetExecutionReport`、`fleetCoordinatorSyncReport`、`controlLoopSnapshot`、`liveTransportBridge`、`auditTrail`、`wireMesh`、`chaosReport`，以及 Batch 41 可选 `chaosSuiteReport`（`ComputeSessionFleetChaosSuiteReport?`）与 `chaosSuiteDiff`（`ComputeSessionFleetChaosSuiteDiff?`）；
     - 既有 `ComputeSessionDiagnosticsAdapter.project(...)` 在上述新增字段为 `null` 时保持输出与 SHA-256 摘要逐字节不变，零破坏既有单测。
  2. **补齐 `CrossDeviceDiagnosticsData.fromSessionTelemetry`**（`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`）：
     - 将 `telemetry` 中上述 9 项 fleet 字段原样投影到 `CrossDeviceDiagnosticsData(...)`（不主动执行任何 `ComputeSessionFleetChaosScenarioRunner.run` / `ComputeSessionFleetChaosRegressionSuite.run` / 网络 I/O）；
     - 保持 `CrossDeviceDispatchDiagnosticsDock.supportedStripCount == 11` 不变；全字段均为 `null` 时仍返回 `null` 以保留诚实空态。
  3. **真实 App 诚实被动接线（`apps/studio_demo` + `apps/studio_web`）**：
     - 新增纯 Dart、Web 安全、零 `dart:io` / `dart:ffi` / `Timer.` / `DateTime.now` 的轻量构建器 `packages/studio_peer_ui/lib/compute_session_shell_telemetry_factory.dart`：依据宿主真实角色与已配对节点列表构建只读 `ComputeSessionTelemetryInputs`（未配对时诚实返回空/单机回退状态，绝不伪造已连接远端节点、绝不自动开启真网或绕过直接 RTC 策略、绝不在 UI 构建期运行混沌演练）；
     - 在 `apps/studio_demo/lib/main.dart:218` 与 `apps/studio_web/lib/main.dart:120` 的 `StudioDesktopShellApp(...)` 接入 `computeTelemetry`（Web 端 100% 纯 Dart 安全，桌面端与现有 `PeerPanel` 零冲突），并在 UI 中常驻三大永久 `false` 诚实锁（`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`）。
- **方案 B（否决）**：在 `studio_demo` / `studio_web` 启动时自动伪造多节点健康样例或自动跑混沌演练填充 UI —— 违背「严禁伪造数据 / 严禁 UI 主动执行演练副作用」铁律，否决。

## 3. 涉及文件与严格边界
- **计划改动文件**：
  1. `packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart`（`ComputeSessionTelemetryInputs` 向后兼容新增可选只读 fleet & Batch 41 字段）
  2. `packages/studio_peer_ui/lib/compute_session_shell_telemetry_factory.dart`（新增纯 Dart、Web 安全宿主遥测工厂，严格零副作用/零伪造）
  3. `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`（`fromSessionTelemetry` 补齐 9 项 fleet 字段透传，保持 `supportedStripCount == 11`）
  4. `apps/studio_demo/lib/main.dart` 与 `apps/studio_web/lib/main.dart`（向 `StudioDesktopShellApp` 接入 `computeTelemetry`）
  5. 新增测试：
     - `packages/studio_peer_ui/test/compute_session_shell_telemetry_factory_test.dart`
     - `packages/studio_editor_ui/test/workbench/cross_device/cross_device_from_session_telemetry_fleet_wiring_20261219_test.dart`
  6. `docs/studio/plan/xd10-batch42-app-diagnostics-wiring-plan-20261219.md`（编码完成后追加 R2 TDD 实证）
- **绝不触碰**：`studio_peer_ui.dart` barrel、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_document`、`studio_sdk`、`native/`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_HITS=0`）、既有 28 份 `*_strip.dart` 主体及任何冻结测试。
- **静态门禁**：`studio_peer_ui` 新增/改动文件零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`；`studio_editor_ui` 改动零 `package:flutter/material.dart`/`Color(0x`/`Dialog`/`showModalBottomSheet`/`DateTime.now`/`Timer.`/`ComputeSessionFleetChaosScenarioRunner.run`。

## 4. 严格先红后绿 TDD 矩阵（仅限云端 Linux 本机单测口径）
- **T1（`fromSessionTelemetry` 全量 9 项 fleet 字段透传）**：构造仅含 `fleetSummary` / `chaosReport` 等 fleet 字段的 `ComputeSessionTelemetryInputs`，校验 `CrossDeviceDiagnosticsData.fromSessionTelemetry(...)` 不再返回 `null`，且 9 项字段全部原样透传、全空时仍返回 `null`、`supportedStripCount == 11`。
- **T2（既有 `ComputeSessionDiagnosticsAdapter` 向后兼容）**：不传新增 fleet 字段时，既有 `ComputeSessionDiagnosticsSnapshot` JSON 与 SHA-256 摘要逐字节不变；全量 `test/compute_session*test.dart` 零退化。
- **T3（纯 Dart 宿主遥测工厂诚实守卫）**：无已配对远端节点时诚实返回空态/单机回退（绝不伪造远端节点）；有外部真实传入的 `fleetSummary`/`chaosReport`/`chaosSuiteReport` 时准确透传并锁定 `directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`；异常负值时间戳 fail-closed 抛 `ArgumentError`。
- **T4（真实 App 接线与 `390×844` / `1280×800` 回归）**：验证 `apps/studio_demo` 与 `apps/studio_web` 均向 `StudioDesktopShellApp` 传入 `computeTelemetry`（零 `dart:io` 泄漏进 Web）、Dock 在 `390×844` 与 `1280×800` 下零溢出且零 `Dialog`；`dart analyze` 0 问题 + `studio_peer_ui` 全量 `compute_session*test.dart` + `studio_editor_ui` 全量 `cross_device_fleet*` 套件全绿。

## 5. R1 自审记录与诚实边界
- 已对照 `bae526a9` 逐一核实 `compute_session_diagnostics_adapter.dart:78`、`cross_device_dispatch_diagnostics_dock.dart:138`、`studio_desktop_shell_app.dart:128`、`apps/studio_demo/lib/main.dart:218` 与 `apps/studio_web/lib/main.dart:120` 全部实码锚点，零臆造符号。
- 仅限云端 Linux 本机单测与组件测试口径；直接 RTC 仍因托管网络策略不可用（`directRtcAvailable == false`），不宣称六端真机验收或预览/导出一致。

## 6. R2 TDD 编码与复测实证（2026-12-19 Asia/Shanghai，基线 `86cdf9ae`）
- **RED（改生产代码前）**：
  - `packages/studio_peer_ui/test/compute_session_shell_telemetry_factory_test.dart` → `RED_PEER_EXIT=1`；
  - `packages/studio_editor_ui/test/workbench/cross_device/cross_device_from_session_telemetry_fleet_wiring_20261219_test.dart` → `RED_UI_EXIT=1`。
- **GREEN & 全量回归（仅限云端 Linux 本机单测与组件测试口径）**：
  - `dart analyze`：`studio_peer_ui`（3 文件）`No issues found!`、`studio_editor_ui`（2 文件）`No issues found!`、`apps/studio_web/lib/main.dart` `No issues found!`、`apps/studio_demo/lib/main.dart` 0 新增告警；
  - Batch 42 新测试：`studio_peer_ui` **`3/3 All tests passed!`**、`studio_editor_ui` **`2/2 All tests passed!`**；
  - 全量回归：`studio_peer_ui` `test/compute_session*test.dart` **`102/102 All tests passed!`**；`studio_editor_ui` `test/workbench/cross_device/` + `test/cross_device_fleet*test.dart` **`34/34 All tests passed!`**；
  - 静态与边界门禁：`PEER_STATIC_HITS=0`、`UI_STATIC_HITS=0`、`WEB_IO_HITS=0`、`DOCS_IMPL_HITS=0`、`FORBIDDEN_TOUCHES=0`；三大诚实锁永久 `false`（`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`）。
