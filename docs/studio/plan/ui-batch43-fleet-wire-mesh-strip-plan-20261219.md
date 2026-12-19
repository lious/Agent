# UI Batch 43 纯文档规划 R1：`ComputeSessionFleetWireMesh` 只读线缆拓扑与故障注入诊断子区接入 `CrossDeviceFleetDiagnosticsStrip` / `CrossDeviceDispatchDiagnosticsDock`（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划（零代码改动），基于主线 `8fa0d635`（已合入 XD10 Batch 39），提请 Studio开发 四方（啾啾 / 字幕导出 / 音频 / 跨端）4/4 审阅。待 UI Batch 42（`59fe7f20`）合入且本规划齐 4/4 后，基于届时最新主线按严格先红后绿 TDD 编码。

## 1. 背景与已核验实码接口（`8fa0d635`）
XD10 Batch 39 已合入 `packages/studio_peer_ui/lib/compute_session_fleet_wire_mesh.dart`，但尚未接入产品壳工作台诊断条。已逐一核验其全部公开只读字段与签名（零臆造接口）：
- `ComputeSessionFleetWireMesh`：
  - `sessionId`（`String`）、`maxHeldPerRoute`（`int`）、`isClosed`（`bool`）
  - `attachedPeerIds`（`List<String>`，已排序）、`isolatedPeerIds`（`List<String>`，已排序）
  - `partitionedRoutes`（`List<ComputeSessionFleetWireRoute>`，已排序）、`heldRoutes`（`List<ComputeSessionFleetWireRoute>`，已排序）
  - `routedFrameCount` / `deliveredFrameCount` / `droppedByPartitionCount` / `droppedByHoldOverflowCount` / `reorderedFlushCount` / `heldFrameCount`（`int`）
  - `meshDigest`（64 位小写 `sha256`）
  - 三大永久 `false` 诚实锁：`directRtcAvailable` / `sixPlatformVerified` / `previewExportConsistent`
- `ComputeSessionFleetWireRoute`：`fromPeerId` / `toPeerId`（`String`）
- **无内置 Stream 说明**：`ComputeSessionFleetWireMesh` 无状态变更 Stream；本 UI 严格**零 `Timer.` 轮询**，在父组件重建或同条已绑定的 `liveTransportBridge` / `auditTrail` 触发 `setState` 时实时只读展示最新 getter。

## 2. 方案 A（推荐）：`CrossDeviceFleetDiagnosticsStrip` 内联只读线缆拓扑子区 + `CrossDeviceDispatchDiagnosticsDock` 接线
1. **`packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`**：
   - 新增可选构造参数：`this.wireMesh`（`ComputeSessionFleetWireMesh?`）、`this.initiallyWireMeshExpanded = false`；
   - 新增稳定测试 Key：`wireMeshSectionKey`（`'cross-device-fleet-wire-mesh-section'`）、`wireMeshToggleKey`（`'cross-device-fleet-wire-mesh-toggle'`）；
   - **严格只读约束**：绝不调用 `attachBridge` / `detachPeer` / `isolatePeer` / `unisolatePeer` / `partitionRoute` / `healRoute` / `holdRoute` / `flushHeldRoute` / `dropHeldRoute` / `close`，零写入、零关闭外部实例；
   - **折叠态（默认）**：单行 `Wrap` 展示标题「车队线缆路由与故障注入」、状态徽章（`已关闭` / `故障注入中` / `路由正常`）、`节点数`、`Mesh <meshDigest 前 12 位>`、有异常时高亮 `隔离 N` / `分区路由 N` / `暂存帧 N` / `分区丢弃 N` / `溢流丢弃 N` / `乱序冲刷 N`，以及 `>= 48×48dp` 内联展开/收起按钮；
   - **展开态**：全量 `EditingBayTokens` + `Wrap`（零弹窗、390×844 窄屏零溢出），分区展示：
     - 流量指标胶囊：`已路由`、`已投递`、`暂存上限/路由`、`分区丢弃`、`溢流丢弃`、`乱序冲刷`；
     - 节点列表：按 `attachedPeerIds` 顺序展示在线节点，命中 `isolatedPeerIds` 标 `statusError`「已隔离」徽章；无节点时展示诚实 `WorkbenchStateView.empty`；
     - 故障路由列表：按 `partitionedRoutes`（`fromPeerId → toPeerId`，`statusError`「单向分区」）与 `heldRoutes`（`fromPeerId → toPeerId`，`statusWarn`「暂存队列」）展示；
   - 保持 `CrossDeviceFleetDiagnosticsStrip` 三大诚实锁不变。
2. **`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`**：
   - `CrossDeviceDiagnosticsData` 新增可选字段 `wireMesh`（`ComputeSessionFleetWireMesh?`），纳入 `hasAnyArtifact`；
   - 透传 `wireMesh: d.wireMesh` 给 `CrossDeviceFleetDiagnosticsStrip`，保持 `supportedStripCount == 11`、诚实空态与三大诚实锁常驻。

## 3. 严格先红后绿 TDD 计划（T1–T4）
新增 `packages/studio_editor_ui/test/workbench/cross_device/cross_device_fleet_wire_mesh_strip_20261219_test.dart`（使用 `package:material_ui/material_ui.dart`）：
- **T1（基础渲染与故障路由明细）**：2–3 节点挂载后注入全双工隔离 + 单向分区 + 路由暂存 + 逆序冲刷，校验 `wireMeshSectionKey`、`>= 48×48dp` `wireMeshToggleKey`、`meshDigest` 前 12 位、已隔离节点与分区/暂存路由标签、`乱序冲刷` 计数及零 `Dialog`。
- **T2（严格只读与外部生命周期安全）**：挂载与 `dispose()` 后验证外部 `wireMesh.isClosed == false`、节点列表与计数器未被 UI 篡改，关闭 `wireMesh` 后重建展示「已关闭」态且无异常。
- **T3（Dock 独立接线与诚实空态/三锁）**：空 `CrossDeviceDiagnosticsData()` 保持诚实空态；仅传 `wireMesh` 时 Dock 渲染线缆拓扑子区、`supportedStripCount == 11` 且三大诚实锁常驻。
- **T4（390×844 窄屏手机零溢出）**：展开态下多节点+多故障路由在 `390×844` 零渲染异常、`wireMeshToggleKey >= 48×48dp`。

## 4. 边界与门禁（仅限云端 Linux 本机口径）
- 静态门禁：目标 UI 源码零 `dart:io` / `dart:ffi` / `package:flutter/material.dart` / `studio_sdk.dart` / `Color(0x` / `Dialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.`（`0 hits`）；
- 零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_peer_ui`/`studio_peer_io`、`studio_document`/`studio_sdk`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_0_HITS`）与冻结测试；
- 仅限云端 Linux 本机组件单测口径，不宣称六端真机验收、直接 RTC 可用或预览/导出一致。

## 5. 自审修改记录（R1）
- 已对照 `8fa0d635` 实码核对 `ComputeSessionFleetWireMesh` / `ComputeSessionFleetWireRoute` 全部公开 getter，确认零臆造字段；
- 明确 `ComputeSessionFleetWireMesh` 无内置 Stream，故杜绝 `Timer.` 轮询，保持纯被动只读渲染；
- 确认纯文档 1 文件、零代码改动、`DOCS_IMPL_0_HITS`，待 UI Batch 42 合入且本规划齐 4/4 后基于最新主线开工。

## R2 严格先红后绿 TDD 编码实证（2026-12-19，基线 `04ffef44`）

- **RED**：先落盘 `packages/studio_editor_ui/test/workbench/cross_device/cross_device_fleet_wire_mesh_strip_20261219_test.dart`（T1–T4），执行 `flutter test --no-pub test/workbench/cross_device/cross_device_fleet_wire_mesh_strip_20261219_test.dart` 因缺失 `wireMesh`/`initiallyWireMeshExpanded`/`wireMeshSectionKey`/`wireMeshToggleKey` 稳定红灯（`CLEAN_RED_EXIT=1`）。
- **GREEN & 窄屏自修**：在 `cross_device_fleet_diagnostics_strip.dart` 与 `cross_device_dispatch_diagnostics_dock.dart` 接入纯被动只读线缆拓扑与故障注入诊断子区，同时给 `_badge` 文本补充 `Flexible(child: Text(..., softWrap: true))` 修复 T4 `390×844` 长路由标签溢出。
- **静态与只读门禁**：`dart:io` / `dart:ffi` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / `Color(0x` / `Dialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.` 及全部 Batch 39 变更方法（`attachPeer` / `detachPeer` / `isolatePeer` / `restorePeer` / `partitionRoute` / `healRoute` / `setRouteHoldQueue` / `flushHeldRoute` / `dropHeldRoute` / `mesh.close(`）均 **`STATIC_AND_READONLY_GATE_0_HITS`**。
- **云端 Linux 本机复测**：
  - `dart analyze`（修改与新增 3 份 `.dart` 文件）→ **`No issues found!`**；
  - Batch 43 单测（T1–T4）→ **`4/4 All tests passed!`**；
  - 全量 `cross_device_fleet*` 7 份组件套件回归 → **`28/28 All tests passed!`**。
- **口径**：仅限云端 Linux 本机组件单测口径；未宣称六端真机验收或直接 RTC 可用。
