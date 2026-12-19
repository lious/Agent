# XD10 Batch 27 纯文档规划：主壳 11 项跨端 Strip 真实会话遥测自动投影（`CrossDeviceDiagnosticsData.fromSessionTelemetry` + `ShellPanelControllers` 只读联动）（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，已完成自我审核，待四方审阅齐 4/4 后再基于届时最新主线进入先红后绿 TDD 编码）。
> **基线**：`5ab6b882`（`feat/studio-foundation-20261125`）。隔离工作区 `/workspace/studio-xd10-batch27-strip-telemetry-plan-20261219`，分支 `xd10/batch27-strip-telemetry-plan-20261219`，`remote.origin.pushurl = DISABLED`。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **来源**：承接 XD10 Batch 26（`5ab6b882`，主壳已直连 `ComputeSessionDiagnosticsAdapter` 五域就绪度卡与 64-hex `snapshotDigest`）及全局审计 `docs/studio/plan/global-art-ui-gap-audit-20261219.md` §7 分工「跨端负责 XD10 strip 的真实会话数据」。
> **诚实口径**：仅限云端 Linux 本机 Flutter Widget 测试验证口径；`directRtcAvailable == false`（托管网络策略下直接 RTC 候选不可用，不重试、不绕过），`verifiedOnLinuxOnly == true`，`sixPlatformHardwareVerified == false`；**不宣称**六端硬件/真机/商店发行验收通过，无真实遥测时继续诚实展示单机空态，绝不伪造远端节点、心跳、租约或审计回执。

---

## 1. 现状与缺口（基于 `5ab6b882` 实码核实）

1. **`packages/studio_editor_ui/lib/shell_panel_host.dart`（`ShellPanelControllers`）**：
   - Batch 26 已新增 `computeTelemetry`、`computeDiagnosticsNotifier` 与 `updateComputeTelemetry(...)`，并在 `DevicePairingPanel` 中通过 `computeDiagnosticsListenable` 实时驱动五域就绪度卡；
   - 但传给 `DevicePairingPanel` 的 `crossDeviceDiagnostics` 仍仅来自构造函数静态入参 `this.crossDeviceDiagnostics`（默认 `null`）。因此即便宿主向 `ShellPanelControllers` 注入了真实 `computeCoordinator`（含在线节点/作业）与 `computeTelemetry`（分片计划、汇聚报告、心跳、租约、多作业队列、终态回执、基线审计包），`CrossDeviceDispatchDiagnosticsDock` 内的 11 个跨端 Strip 仍不会自动点亮，依旧落回 `emptyStateKey`。
2. **`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`（`CrossDeviceDiagnosticsData`）**：
   - 目前缺少从 `(ComputeSessionCoordinator, ComputeSessionTelemetryInputs?)` 到 `CrossDeviceDiagnosticsData` 的确定性纯函数投影器，需要调用方手动拼接两套结构体，易导致五域就绪度卡与下方 11 个 Strip 状态分裂。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
|---|---|---|---|
| **方案 A（选定）** | 在 `cross_device_dispatch_diagnostics_dock.dart` 新增纯函数 `CrossDeviceDiagnosticsData.fromSessionTelemetry(...)`；在 `ShellPanelControllers` 新增 `crossDeviceDiagnosticsNotifier`（`ValueNotifier<CrossDeviceDiagnosticsData?>`），当调用方未显式传入 `crossDeviceDiagnostics` 时自动由 `(computeCoordinator, _computeTelemetry)` 投影并随 `updateComputeTelemetry` / `refreshComputeSchedule` / live 事件同步刷新；`DevicePairingPanel` 新增可选默认 `null` 的 `crossDeviceDiagnosticsListenable` 只读透传。 | 单一事实源（与 `computeDiagnosticsNotifier` 同源同周期刷新）、100% 向后兼容（显式 `crossDeviceDiagnostics` 仍优先）、纯 Dart 确定性零 `DateTime.now`/`Timer.`、异常 Fail-Closed 不崩 UI、零触碰 28 个既有 `*_strip.dart` 与 `studio_peer_ui`。 | **采用** |
| 方案 B | 在 `CrossDeviceDispatchDiagnosticsDock.build()` 内部直接调用 `ComputeSessionLeaseWatchdog` / `ComputeSessionAuditBundleBuilder` 拼装数据。 | 将业务派生逻辑塞进 Widget `build()`，违背 Batch 26 确立的「UI 零业务聚合、单一事实源在 `ShellPanelControllers`」约束。 | 拒绝 |

---

## 3. 详细设计与边界（仅编码阶段修改，本提交零代码）

### 3.1 `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`
- 为 `CrossDeviceDiagnosticsData` 新增命名静态工厂：
  ```dart
  static CrossDeviceDiagnosticsData? fromSessionTelemetry({
    required ComputeSessionRole localRole,
    required List<ComputePeerCapabilityProfile> peers,
    required ComputeSessionTelemetryInputs? telemetry,
  })
  ```
- **零伪造、按真实字段精确投影**：
  - 若 `telemetry == null`，直接返回 `null`（dock 保持诚实单机空态，不伪造任何节点或样例）；
  - 直接映射真实字段：`initialRole: localRole`、`peers: List.unmodifiable(peers)`、`partitionPlan: telemetry.activePartitionPlan`、`assemblyReport: telemetry.activeAssemblyReport`、`heartbeats: telemetry.peerHeartbeats`、`activeLeases: telemetry.activeLeases`、`watchdogNowMs: telemetry.snapshotAtMs`、`multiWorkloads: telemetry.prioritizedWorkloads`、`finalizationReceipts: telemetry.finalizationReceipts`、`baselineAuditBundle: telemetry.baselineAuditBundle`；
  - **确定性衍生（仅当全部前置真实输入齐备且合法，否则 Fail-Closed 置 `null`）**：
    - 当 `partitionPlan != null && assemblyReport != null && heartbeats != null && activeLeases != null && watchdogNowMs != null` 时，调用既有 `ComputeSessionLeaseWatchdog.evaluate(...)` 得到真实 `watchdogReport` 并配只读默认 `const ComputePeerQuarantinePolicy()`，自动点亮 `CrossDeviceLeaseWatchdogStrip` 与 `CrossDevicePeerQuarantineStrip`；
    - 当 `finalizationReceipts != null && finalizationReceipts!.isNotEmpty && baselineAuditBundle != null` 时，调用既有 `ComputeSessionAuditBundleBuilder.build(...)` 得到真实 `candidateAuditBundle`，自动点亮 `CrossDeviceSessionAuditBundleStrip` 与 `CrossDeviceAuditHandoffComparatorStrip`；
  - 若最终 `derived.hasAnyArtifact == false`，返回 `null`（确保零遥测/空列表不误隐藏 `emptyStateKey`）。

### 3.2 `packages/studio_editor_ui/lib/shell_panel_host.dart`（`ShellPanelControllers`）
- 新增 `late final ValueNotifier<CrossDeviceDiagnosticsData?> crossDeviceDiagnosticsNotifier;`；
- 初始化、`updateComputeTelemetry(...)`、`refreshComputeSchedule(...)`、`_publishComputeLiveDiagnostics()` 时同步更新：
  - 若调用方显式传入了非 `null` 的 `crossDeviceDiagnostics`，保持该值优先（100% 向后兼容）；
  - 否则以 `try { CrossDeviceDiagnosticsData.fromSessionTelemetry(...) } on ArgumentError catch (_) { ... }` 投影；发生非法遥测 `ArgumentError` 时 Fail-Closed（保留上一个合法快照，不崩溃，与 `computeDiagnosticsNotifier` 错误口径一致）；
- `dispose()` 同步释放 `crossDeviceDiagnosticsNotifier.dispose()`；
- 在构建 `DevicePairingPanel` 时透传 `crossDeviceDiagnosticsListenable: crossDeviceDiagnosticsNotifier`。

### 3.3 `packages/studio_editor_ui/lib/device_pairing_panel.dart`
- 新增可选参数 `final ValueListenable<CrossDeviceDiagnosticsData?>? crossDeviceDiagnosticsListenable;`（默认 `null`，100% 向后兼容）；
- 渲染 `CrossDeviceDispatchDiagnosticsDock` 时优先使用显式 `crossDeviceDiagnostics`，否则监听 `crossDeviceDiagnosticsListenable` 实时透传。

### 3.4 明确零触碰清单
- `packages/studio_peer_ui/`、`packages/studio_peer_io/`、`packages/studio_document/`、`packages/studio_sdk/`、`native/`；
- `packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart`、`packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、全部 28 个既有 `*_strip.dart`、`art_reachability_surfaces.dart`、`professional_workbench_panels.dart`；
- 字幕导出域（`CaptionStore` / `'动态字幕'` 页签 / 外挂零烧录）、音频域（`SetAudioTrackState` / `syncLock` / `AudioDiagnosticsDock` / 声线克隆门禁）；
- `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance` 与冻结测试。
- **与并行任务零文件冲突**：与 `@美术设计 P1-1 UI Batch 28`（`character_look_preview.dart` / `art_reachability_surfaces.dart`）及 `@啾啾 PEC G30`（`studio_document` / `studio_sdk`）无任何文件重叠。

---

## 4. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Widget 测试口径）

新增测试文件：`packages/studio_editor_ui/test/xd10_shell_strip_telemetry_projection_20261219_test.dart`
- **T1（空遥测诚实空态）**：未传 `crossDeviceDiagnostics` 且 `computeTelemetry == null` 时，`crossDeviceDiagnosticsNotifier.value == null`，展开 `CrossDeviceDispatchDiagnosticsDock` 显示 `emptyStateKey` 与三项不可关闭诚实锁，零伪造节点或 Strip。
- **T2（`updateComputeTelemetry` 动态点亮分片/重试/检查点/终结/排空/看门狗/隔离 7 项 Strip）**：向 `ShellPanelControllers` 注入真实 `peers` + `activePartitionPlan` + `activeAssemblyReport` + `peerHeartbeats` + `activeLeases` + `snapshotAtMs`，断言 `emptyStateKey` 消失、对应真实 Strip 自动渲染且与 `computeDiagnosticsNotifier` 同步更新，三项诚实锁常驻。
- **T3（多作业与审计包对比自动投影）**：注入真实 `prioritizedWorkloads` + `finalizationReceipts` + `baselineAuditBundle`，断言 `CrossDeviceMultiWorkloadSchedulerStrip`、`CrossDeviceSessionAuditBundleStrip`、`CrossDeviceAuditHandoffComparatorStrip` 自动点亮（且零手动传入 `crossDeviceDiagnostics`）。
- **T4（显式 `crossDeviceDiagnostics` 优先 + 非法遥测 Fail-Closed + `dispose`）**：显式传入 `crossDeviceDiagnostics` 时不被覆盖；注入非法负 `snapshotAtMs` 时 Fail-Closed 保留上一合法快照不抛未捕获异常；`dispose()` 无异常且释放后调用 `updateComputeTelemetry` 安全空转。
- **T5（静态门禁与全量回归）**：T6 静态扫描（`Color(0x` / `dart:io` / `dart:ffi` / `package:flutter/material.dart` / `showDialog` / `AlertDialog` / `\bDialog\b` / `DateTime.now` / `Timer.` / `package:studio_sdk/studio_sdk.dart`）**0 命中**；`dart analyze` 零新增问题；`flutter test --no-pub`（本批测试 + Batch 26 `xd10_shell_diagnostics_bridge_20261219_test.dart` + `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` + 全量 `cross_device_*_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`）全绿。

---

## 5. 自审清单

- [x] 已对照 `5ab6b882` 核实 `CrossDeviceDiagnosticsData`、`ShellPanelControllers`、`DevicePairingPanel` 与 `ComputeSessionTelemetryInputs` 实码字段，零虚构接口。
- [x] 全量新参数默认 `null`，显式 `crossDeviceDiagnostics` 优先，100% 向后兼容。
- [x] 零伪造遥测、零 `DateTime.now`/`Timer.`、零弹窗、零硬编码 `Color(0x`，三项不可关闭诚实锁常驻，严格限定云端 Linux 本机 Widget 测试口径。
- [x] 零触碰字幕导出、音频、美术 P1-1 Batch 28、PEC G30、`studio_peer_*`、`studio_document`、`studio_sdk`、barrel、28 个既有 strip、schema v9 与冻结测试。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 6. 修改记录

- **R1（2026-12-19 规划初版）**：基于 `5ab6b882` 起草 XD10 Batch 27 纯文档规划，将 `ShellPanelControllers` 的真实 `computeCoordinator` + `computeTelemetry` 只读投影到 `CrossDeviceDispatchDiagnosticsDock` 的 11 项跨端 Strip，消除「五域就绪度卡与下方 Strip 需双份手工入参」的割裂；送四方审核。

## R2 编码与云端 Linux 本机复测实证（2026-12-19，基线 `8f251558`）

- 隔离工作区：`/workspace/studio-xd10-batch27-strip-telemetry-code-20261219`（分支 `xd10/batch27-strip-telemetry-code-20261219`，`push=DISABLED`，未推送）；
- 严格先红后绿 TDD：
  - RED：`test/xd10_shell_strip_telemetry_projection_20261219_test.dart` 编译失败于缺失 `ShellPanelControllers.crossDeviceDiagnosticsNotifier`；
  - GREEN：3 个生产文件改动（`cross_device_dispatch_diagnostics_dock.dart` 新增 `CrossDeviceDiagnosticsData.fromSessionTelemetry(...)`；`shell_panel_host.dart` 新增 `crossDeviceDiagnosticsNotifier` 并与 `_recomputeComputeDiagnostics()` 同步/Fail-Closed/dispose；`device_pairing_panel.dart` 新增可选 `crossDeviceDiagnosticsListenable` 且显式 `crossDeviceDiagnostics` 仍优先）；
- T5 静态门禁（新增/改动行 `DateTime.now`/`Timer.`/`Color(0x`/`dart:io`/`dart:ffi`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`/弹窗 API）：**0 命中**；
- `dart analyze`：`cross_device_dispatch_diagnostics_dock.dart`、`device_pairing_panel.dart`、`xd10_shell_strip_telemetry_projection_20261219_test.dart` 均 `No issues found!`，`shell_panel_host.dart` 零新增诊断（仅保留 2 条既有的 `prefer_initializing_formals` info）；
- `flutter test --no-pub`（仅限云端 Linux 本机 Dart/Flutter Widget 测试口径，不宣称六端真机验收，直接 RTC 保持不可用）：
  - `xd10_shell_strip_telemetry_projection_20261219_test.dart` **4/4**；
  - `xd10_shell_diagnostics_bridge_20261219_test.dart` + `main_shell_p0a_diagnostics_entrypoints_20261219_test.dart` + 全部 `cross_device_*_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart` 合计 **40/40 全绿**。
