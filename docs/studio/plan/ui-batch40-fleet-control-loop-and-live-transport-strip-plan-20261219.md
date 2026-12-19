# UI Batch 40 纯文档规划 R1：`ComputeSessionFleetControlLoopSnapshot` 与 `ComputeSessionFleetLiveTransportBridge` 接入 `CrossDeviceFleetDiagnosticsStrip` / `CrossDeviceDispatchDiagnosticsDock`（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划（零代码改动），提请 Studio开发 四方（啾啾 / 字幕导出 / 音频 / 跨端）4/4 审阅。

---

## 1. 背景与现状核验（基于 `5e88155d` 实码）

1. **已合入但尚未接入主壳 UI 的能力**：
   - XD10 Batch 36（`packages/studio_peer_ui/lib/compute_session_fleet_control_loop.dart`）已提供不可变循环快照 `ComputeSessionFleetControlLoopSnapshot`（含 `sessionId`、`cycleSequence`、`receiverGeneration`、`evaluatedAtMs`、`receiverClosed`、`summary`、`remediationPlan`、`executionReport`、`coordinatorSyncReport`、`quarantinedPeerIds`、`loopDigest` 及三大永久 `false` 诚实锁）。
   - XD10 Batch 37（`packages/studio_peer_ui/lib/compute_session_fleet_live_transport_bridge.dart`）已提供实时传输桥 `ComputeSessionFleetLiveTransportBridge`（含 `sessionId`、`localPeerId`、`isClosed`、`isReceiverClosed`、`outboundSequenceNumber`、`publishedFrameCount`、`acceptedInboundFrameCount`、`rejectedInboundFrameCount`、`attachedInboundStreamCount`、`lastInboundDecodeResult`、`lastSnapshot`、`quarantinedPeerIds`、`snapshots` 广播流及三大永久 `false` 诚实锁）。
2. **当前 UI 接入现状**：
   - `CrossDeviceFleetDiagnosticsStrip`（`packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`）与 `CrossDeviceDispatchDiagnosticsDock`（`packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`）在 UI Batch 35–38 已接入 `summary`、`remediationPlan`、`executionReport`、`coordinatorSyncReport`；
   - 尚未接入 `ComputeSessionFleetControlLoopSnapshot` 的循环代次/生成号/隔离节点摘要，也尚未接入 `ComputeSessionFleetLiveTransportBridge` 的实时帧计数、入站解码结果与 `isClosed`/`isReceiverClosed` 状态条。
   - 按 2026-12-11 约束（已在别处实现、只是产品壳页面还没接上的功能，应当直接接到对应页面），本批次直接将其以纯内联折叠分区接入既有 `CrossDeviceFleetDiagnosticsStrip` 与 `CrossDeviceDispatchDiagnosticsDock`，零弹窗、零定时轮询、零伪造数据。

---

## 2. 设计方案与交互约束

### 2.1 数据接入与只读边界
- **方案（选用）**：
  1. 在 `CrossDeviceFleetDiagnosticsStrip` 新增两个可选只读参数（默认 `null`，完全向后兼容既有调用方）：
     - `final ComputeSessionFleetControlLoopSnapshot? controlLoopSnapshot;`
     - `final ComputeSessionFleetLiveTransportBridge? liveTransportBridge;`
     - `final bool initiallyTransportExpanded;`（默认 `false`）
  2. 在 `CrossDeviceDiagnosticsData`（`cross_device_dispatch_diagnostics_dock.dart`）对应新增可选字段 `controlLoopSnapshot` 与 `liveTransportBridge`（默认 `null`），并透传给 `CrossDeviceFleetDiagnosticsStrip`：
     - 当 `liveTransportBridge != null` 且 `controlLoopSnapshot == null` 时，优先读取 `liveTransportBridge.lastSnapshot` 作为当前只读快照（若未产生快照，仅渲染传输桥实时计数与诚实「尚无控制循环快照」提示，绝不伪造数据）；
     - 当 `controlLoopSnapshot != null` 时，若调用方未单独传 `summary` / `remediationPlan` / `executionReport` / `coordinatorSyncReport`，Dock 可直接从 `controlLoopSnapshot` 取出对应只读字段传入 `CrossDeviceFleetDiagnosticsStrip`（避免重复拼装）。
  3. **实时订阅与释放**：当 `liveTransportBridge != null` 时，在 `CrossDeviceFleetDiagnosticsStrip` 的 `State` 中订阅 `liveTransportBridge.snapshots`（仅被动响应广播流触发 `setState`，零 `Timer`、零 `DateTime.now`、零主动发送帧/修改桥状态），并在 `didUpdateWidget` 与 `dispose()` 中严格取消 `StreamSubscription` 防止泄漏。

### 2.2 视觉与交互设计（剪映深色高对比剪辑台层次 + `EditingBayTokens`）
- **零弹窗、纯内联折叠分区**：在 `CrossDeviceFleetDiagnosticsStrip` 底部新增内联可折叠分区 `控制循环与传输桥`（`Key('cross-device-fleet-transport-section')`，折叠按钮 `Key('cross-device-fleet-transport-toggle')`，`minimumSize: Size(48, 48)`）：
  - **顶部摘要胶囊**：
    - 当 `controlLoopSnapshot != null`：显示 `Cycle #N`、`Gen #M`、接收端状态（`接收端正常` / `接收端已关闭`，使用 `EditingBayTokens.statusSuccess` / `statusError`）、隔离节点数 `quarantinedPeerIds.length`、循环摘要前 8 位（`loopDigest`）；
    - 当 `liveTransportBridge != null`：显示 `localPeerId`、桥状态（`桥接运行中` / `桥接已关闭`）、`已发帧`（`publishedFrameCount`）、`入站接收`（`acceptedInboundFrameCount`）、`入站拒绝`（`rejectedInboundFrameCount`）、`入站流数`（`attachedInboundStreamCount`）；若 `lastInboundDecodeResult` 非空且失败，用 `EditingBayTokens.statusWarning` / `statusError` 内联高亮最近错误码。
  - **筛选器与自适应布局**：
    - 提供内联分区切换或详情列表（紧凑手机 `390×844` 使用 `Wrap` 自动折行，零横向溢出；所有可点击控件满足 `>= 48×48dp`）；
    - 三大永久不可关闭诚实锁徽章维持由既有 `CrossDeviceDispatchDiagnosticsDock` 展示，且本分区额外明确不提供任何开启直连 RTC 的开关或绕过按钮。
- **全量 Token 化**：严禁任何裸 `Color(0x...)`、`showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`、`dart:io`/`dart:ffi`/`studio_sdk`、`DateTime.now`/`Timer.`。

---

## 3. 文件清单与边界承诺

### 计划改动文件（仅限 UI 表现层与计划文档）
1. `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`（新增只读 `controlLoopSnapshot` / `liveTransportBridge` 参数、内联折叠分区及 `snapshots` 被动订阅与 `dispose` 清理）
2. `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`（`CrossDeviceDiagnosticsData` 新增可选 `controlLoopSnapshot` / `liveTransportBridge` 字段并透传）
3. `packages/studio_editor_ui/test/workbench/cross_device/cross_device_fleet_live_transport_strip_20261219_test.dart`（新增 T1–T5 独立回归单测）
4. `docs/studio/plan/ui-batch40-fleet-control-loop-and-live-transport-strip-plan-20261219.md`（编码完成后追加 R2 TDD 实证）

### 严格不触碰边界
- 零触碰 `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel；
- 零触碰 `packages/studio_peer_ui/`（只读消费，不改任何 XD10 模型/桥/循环实现）；
- 零触碰 `packages/studio_peer_io/`、`packages/studio_document/`、`packages/studio_sdk/`、字幕导出/侧车、音频域（I-023 / V-024 / I-060 / I-009 / `syncLock`）、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_0_HITS`）与既有冻结测试。

---

## 4. 严格先红后绿 TDD 矩阵（云端 Linux 本机口径）

- **T1（控制循环快照内联渲染与折叠）**：注入真实 `ComputeSessionFleetControlLoopSnapshot`，展开 `cross-device-fleet-transport-toggle` 后可见 `Cycle #`、`Gen #`、`loopDigest` 前缀、隔离节点数与状态徽章，零 `Dialog`。
- **T2（实时传输桥计数与被动流刷新）**：注入真实 `ComputeSessionFleetLiveTransportBridge`，调用 `publishLocalDiagnostics`、`ingestInboundWireJson`（合法帧 + 损坏帧）与 `runCycle`，验证 UI 实时刷新 `publishedFrameCount` / `acceptedInboundFrameCount` / `rejectedInboundFrameCount` 及最近拒绝错误码，且 `dispose` 后无泄漏/异常。
- **T3（Dock 透传与诚实空态）**：通过 `CrossDeviceDispatchDiagnosticsDock` 注入 `CrossDeviceDiagnosticsData(liveTransportBridge: ...)` 与省略场景对比——省略时保持诚实 standalone/未采集空态不伪造数据，注入时正确透传且三大不可关闭诚实锁徽章常驻。
- **T4（紧凑手机 `390×844` 零溢出 + `>= 48×48dp` 触控目标）**：在 `390×844` 视口下展开传输桥分区无 `RenderFlex` 溢出，折叠按钮满足 `>= 48×48dp`。
- **T5（静态门禁与既有回归）**：
  - `rg -n "Color\(0x|showDialog|AlertDialog|SimpleDialog|showModalBottomSheet|^import .*(dart:io|dart:ffi|studio_sdk)|DateTime\.now|Timer\."` 对目标 2 份源码文件 **`0 hits`**；
  - `dart analyze` 目标文件 **`No issues found!`**；
  - `flutter test --no-pub` 覆盖 T1–T5 + `cross_device_fleet_diagnostics_strip_test.dart` + `cross_device_dispatch_diagnostics_dock_test.dart` 全绿。

---

## 5. 自审修改记录（R1）与诚实边界声明

- **R1 自审记录（2026-12-19）**：
  1. 初稿曾考虑把 `liveTransportBridge.publishLocalDiagnostics()` 暴露为手动点击按钮；自审后删除，保持 UI 层严格只读消费，不主动驱动跨端发帧或写桥状态，避免越过 `studio_peer_ui` 协议边界。
  2. 明确 `didUpdateWidget` 与 `dispose()` 必须取消 `liveTransportBridge.snapshots` 订阅，避免 widget 树重建或销毁后调用 `setState` 报错。
  3. 确认仅依赖 `5e88155d` 已合入的 `ComputeSessionFleetControlLoopSnapshot` 与 `ComputeSessionFleetLiveTransportBridge`，零新增公开 API，零触碰 `docs/implementation/`（`DOCS_IMPL_0_HITS`）。
- **诚实边界声明**：所有单测与静态门禁仅限云端 Linux 本机 Flutter/Dart 验证口径；直接 RTC 候选因托管网络策略不可用（无绕过/无开关）；不宣称六端真机验收或预览/导出一致性完成。

---

## R2 编码交付与实证记录（2026-12-19，基线 `d832e1ba`）

### 审阅意见对齐
- 按跨端/字幕导出提示，T2 单测按 `d832e1ba` 实码公开方法名调用 `ingestRemoteWireJson`；
- 按音频提示，状态胶囊令牌对齐 `workbench_editing_bay_theme.dart` 实码符号 `EditingBayTokens.statusOk` / `EditingBayTokens.statusWarn` / `EditingBayTokens.statusError`。

### 严格 RED → GREEN TDD 实证（云端 Linux 本机口径）
1. **RED**：先新增 `packages/studio_editor_ui/test/workbench/cross_device/cross_device_fleet_live_transport_strip_20261219_test.dart`（T1–T4），未改 `lib/` 前运行 `flutter test --no-pub` 仅因缺失 `controlLoopSnapshot` / `liveTransportBridge` 参数与 `transportSectionKey` / `transportToggleKey` 失败（`CLEAN_RED_EXIT=1`）。
2. **GREEN**：
   - `packages/studio_editor_ui/lib/cross_device_fleet_diagnostics_strip.dart`：新增可选只读参数 `controlLoopSnapshot`、`liveTransportBridge`、`initiallyTransportExpanded`，新增 `transportSectionKey` / `transportToggleKey` 内联折叠分区（`EditingBayTokens` + `>= 48×48dp` + `Wrap` 窄屏零溢出），被动订阅 `liveTransportBridge.snapshots` 并在 `didUpdateWidget` / `dispose()` 严格取消；
   - `packages/studio_editor_ui/lib/cross_device_dispatch_diagnostics_dock.dart`：`CrossDeviceDiagnosticsData` 新增可选 `controlLoopSnapshot` / `liveTransportBridge` 并透传至 `CrossDeviceFleetDiagnosticsStrip`（当单独子字段为 `null` 时从快照自动派生只读字段，省略时保持诚实空态与三大不可关闭诚实锁常驻）。
3. **静态门禁与回归结果（云端 Linux 本机）**：
   - 静态门禁：`rg -n "Color\(0x|showDialog|AlertDialog|SimpleDialog|showModalBottomSheet|^import .*(dart:io|dart:ffi|studio_sdk)|DateTime\.now|Timer\."` 覆盖 2 份目标源码 → **`STATIC_GATE_0_HITS`**；
   - `dart analyze` 3 份目标文件 → **`No issues found!`**；
   - `flutter test --no-pub` 5 套件（Batch 40 T1–T4 + `cross_device_fleet_diagnostics_strip_20261219_test` + `cross_device_fleet_remediation_strip_20261219_test` + `cross_device_fleet_execution_strip_20261219_test` + `cross_device_fleet_coordinator_sync_strip_20261219_test`）→ **`20/20 All tests passed!`**；
   - `DOCS_IMPL_0_HITS`，零触碰 `studio_editor_ui.dart` barrel、`studio_peer_ui`/`studio_peer_io`、`studio_document`/`studio_sdk`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；仅限云端 Linux 本机单测与静态门禁口径，不宣称六端真机或直接 RTC 可用。
