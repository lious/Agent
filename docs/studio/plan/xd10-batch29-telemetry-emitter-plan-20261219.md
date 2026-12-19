# XD10 Batch 29 纯文档规划：纯 Dart Web 安全 `ComputeSessionTelemetryEmitter` 增量遥测发布器（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，已完成自我审核，待四方审阅齐 4/4 后再基于届时最新主线进入先红后绿 TDD 编码）。
> **基线**：`a0dd4e26`（`feat/studio-foundation-20261125`）。隔离工作区 `/workspace/studio-xd10-batch29-telemetry-emitter-plan-20261219`，分支 `xd10/batch29-telemetry-emitter-plan-20261219`，`remote.origin.pushurl = DISABLED`。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **诚实口径**：仅限云端 Linux 本机 Dart/Flutter 测试验证口径；直接 RTC 候选因托管网络策略保持不可用（`directRtcAvailable == false`），`I-016～I-019` 保持 `planned`，`I-020` 保持 `partial`，**不宣称**六端真机验收完成或预览导出整体一致。

---

## 1. 现状与缺口（基于 `a0dd4e26` 实码核实）

1. **已完成链路（Batch 25–28）**：
   - `packages/studio_peer_ui/lib/compute_session_diagnostics_adapter.dart:78–98` 定义了 `ComputeSessionTelemetryInputs`（8 个可选字段：`activePartitionPlan`、`prioritizedWorkloads`、`activeAssemblyReport`、`peerHeartbeats`、`activeLeases`、`finalizationReceipts`、`baselineAuditBundle`、`snapshotAtMs`）；
   - `packages/studio_peer_io/lib/compute_live_event_emitter.dart:15–100` 为 `computeLiveEvents` 提供了广播发布器 `ComputeLiveEventEmitter`；
   - Batch 28（`a0dd4e26`）已在 `ShellPanelControllers` 与 `StudioDesktopShellApp` 打通 `Stream<ComputeSessionTelemetryInputs?>? computeTelemetryEvents` 订阅、Fail-Closed 错误隔离与 `dispose()` 回收。
2. **缺口**：
   - `packages/studio_peer_ui/` 尚未提供与 `computeTelemetryEvents` 对称的纯 Dart Web 安全发布器；任何宿主（Web/桌面/移动端测试或运行时）要向 `StudioDesktopShellApp(computeTelemetryEvents: ...)` 持续推送增量遥测（如先有分片计划，再更新心跳/租约、多作业队列、收尾回执与审计基线，最后重置空态），都必须手工维护 `StreamController`、合并已有字段、校验 `snapshotAtMs >= 0` 以及防关闭后误发。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
|---|---|---|---|
| **方案 A（选定）** | 在 `packages/studio_peer_ui/lib/compute_session_telemetry_emitter.dart` 新增纯 Dart Web 安全独立子库 `ComputeSessionTelemetryEmitter`：持有不可变快照 `latestTelemetry`（默认 `null`，诚实空态），暴露广播流 `Stream<ComputeSessionTelemetryInputs?> get telemetryEvents`，提供整包发布 `emitTelemetry`、增量合并（`updateWorkloadProgress` / `updateLeaseAndHeartbeats` / `updateMultiWorkloadAndReceipts`）、清空重置 `clearTelemetry()`、传输错误转发 `emitStreamError(...)` 与幂等 `close()`；非法 `snapshotAtMs < 0` 在发射前 Fail-Closed 抛 `ArgumentError` 且不污染 `latestTelemetry` 或流。 | 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`，Web 与桌面/移动共用；与 `StudioDesktopShellApp(computeTelemetryEvents: emitter.telemetryEvents)` 无缝直连；零触碰 `studio_peer_ui.dart` barrel、零触碰 `studio_editor_ui/`（与 UI Batch 31 零冲突）与 `studio_sdk/`（与 PEC G32 零冲突）。 | **采用** |
| 方案 B | 把遥测发布逻辑直接塞进 `packages/studio_peer_io/lib/compute_live_event_emitter.dart`。 | `studio_peer_io` 依赖 `dart:io` 且无法给 Web 宿主使用，还会与 `studio_peer_ui` 产生逆向耦合。 | 拒绝 |

---

## 3. 详细设计与边界（仅编码阶段修改，本提交零代码）

### 3.1 新增 `packages/studio_peer_ui/lib/compute_session_telemetry_emitter.dart`
- 纯 Dart Web 安全子库，仅导入 `dart:async` 与 `packages/studio_peer_ui/` 内部既有纯 Dart 模型（`compute_session_audit_bundle_builder.dart`、`compute_session_diagnostics_adapter.dart`、`compute_session_lease_watchdog.dart`、`compute_session_multi_workload_scheduler.dart`、`compute_workload_chunk_assembler.dart`、`compute_workload_execution_finalizer.dart`、`compute_workload_partition_planner.dart`）；
- 核心 API（`final class ComputeSessionTelemetryEmitter`）：
  - `ComputeSessionTelemetryEmitter({ComputeSessionTelemetryInputs? initialTelemetry})`：若传入非空 `initialTelemetry`，校验 `snapshotAtMs == null || snapshotAtMs >= 0`（非法直接抛 `ArgumentError`）；
  - `Stream<ComputeSessionTelemetryInputs?> get telemetryEvents`：广播流；
  - `ComputeSessionTelemetryInputs? get latestTelemetry`：当前最新有效遥测，初始默认 `null`（诚实空态，绝不伪造心跳/租约/回执）；
  - `bool get isClosed` 与 `int get emittedCount`（只统计成功发布的非错误事件数，便于确定性审计与测试）；
  - `ComputeSessionTelemetryInputs? emitTelemetry(ComputeSessionTelemetryInputs telemetry)`：先校验 `telemetry.snapshotAtMs == null || telemetry.snapshotAtMs! >= 0`（非法抛 `ArgumentError`，保留上一 `latestTelemetry` 且不发射）；若未关闭则更新 `latestTelemetry` 并广播；已关闭时安全返回上一 `latestTelemetry` 且不抛异常；
  - `ComputeSessionTelemetryInputs? updateWorkloadProgress({ComputeWorkloadPartitionPlan? activePartitionPlan, ComputeWorkloadAssemblyReport? activeAssemblyReport, int? snapshotAtMs})`：基于当前 `latestTelemetry` 合并更新分片计划与组装报告（其余字段保留原值），校验 `snapshotAtMs` 后广播；
  - `ComputeSessionTelemetryInputs? updateLeaseAndHeartbeats({List<ComputePeerHeartbeatSample>? peerHeartbeats, List<ComputeChunkLeaseSample>? activeLeases, required int snapshotAtMs})`：校验 `snapshotAtMs >= 0`，对列表做 `List.unmodifiable(...)` 不可变防御拷贝后合并并广播；
  - `ComputeSessionTelemetryInputs? updateMultiWorkloadAndReceipts({List<ComputePrioritizedWorkloadSpec>? prioritizedWorkloads, List<ComputeWorkloadFinalizationReceipt>? finalizationReceipts, ComputeSessionAuditBundle? baselineAuditBundle, int? snapshotAtMs})`：校验 `snapshotAtMs`，不可变拷贝后合并并广播；
  - `void clearTelemetry()`：将 `latestTelemetry` 置为 `null`；若未关闭则向 `telemetryEvents` 广播 `null`（驱动主壳回退诚实空态）；
  - `void emitStreamError(Object error, [StackTrace? stackTrace])`：若未关闭且存在订阅者（或广播流未关），通过 `_controller.addError(error, stackTrace)` 转发传输/宿主异常，**不改变 `latestTelemetry`**，配合 Batch 28 的 `COMPUTE_TELEMETRY_STREAM_ERROR` 实现端到端 Fail-Closed 隔离；
  - `Future<void> close()`：幂等关闭广播流，关闭后任何发射/清空/错误转发均为安全 no-op。

### 3.2 明确零触碰清单
- `packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、`packages/studio_peer_io/`、`packages/studio_editor_ui/`（与美术设计 UI Batch 31 零文件冲突）、`packages/studio_document/`、`packages/studio_sdk/`（与 PEC G32 零文件冲突）、`native/`、`apps/studio_demo/`；
- 字幕导出域、音频域（`SetAudioTrackState` / `syncLock` / 声线克隆门禁）、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试。

---

## 4. TDD 验收矩阵（严格先红后绿，仅限云端 Linux 本机 Dart 测试口径）

新增测试文件：`packages/studio_peer_ui/test/compute_session_telemetry_emitter_20261219_test.dart`
- **T1（初始空态 + 增量合并 + 不可变拷贝）**：默认构造 `latestTelemetry == null`、`emittedCount == 0`；依次调用 `updateWorkloadProgress` → `updateLeaseAndHeartbeats` → `updateMultiWorkloadAndReceipts`，断言每次事件均保留先前字段、外部修改入参列表不影响已发布快照，且每次快照均可被 `ComputeSessionDiagnosticsAdapter.project(...)` 正常投影（三项诚实锁保持不变：`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`）。
- **T2（Fail-Closed 非法 `snapshotAtMs < 0` 拒绝与上一快照保留）**：构造期传入 `snapshotAtMs: -1` 抛 `ArgumentError`；先发布有效遥测后，向 `emitTelemetry` / `updateLeaseAndHeartbeats` 传入 `snapshotAtMs: -5`，断言抛 `ArgumentError`、`latestTelemetry` 保持上一有效快照、`emittedCount` 不递增、流上不发出脏事件。
- **T3（`clearTelemetry` 空态重置与 `emitStreamError` 错误隔离）**：调用 `clearTelemetry()` 后 `latestTelemetry == null` 且流收到 `null`；先发布有效遥测再调用 `emitStreamError(StateError('lan-relay-drop'))`，断言订阅者 `onError` 收到该错误且 `latestTelemetry` 仍保留上一有效快照。
- **T4（幂等 `close()` 与关闭后安全 no-op）**：重复调用 `await close()` 零异常且 `isClosed == true`；关闭后再调用 `emitTelemetry`、`updateWorkloadProgress`、`clearTelemetry`、`emitStreamError` 均零异常且不发出新事件。
- **T5（静态门禁与回归）**：新增文件 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.` **0 命中**；`dart analyze` 新增 2 文件 `No issues found!`；回归 `compute_session_diagnostics_adapter_20261219_test.dart`。

---

## 5. 自审清单

- [x] 已对照 `a0dd4e26` 核实 `ComputeSessionTelemetryInputs` 全部 8 个真实字段（`activePartitionPlan`、`prioritizedWorkloads`、`activeAssemblyReport`、`peerHeartbeats`、`activeLeases`、`finalizationReceipts`、`baselineAuditBundle`、`snapshotAtMs`），零虚构符号。
- [x] 保持纯 Dart Web 安全（零 `dart:io`/`dart:ffi`/`package:flutter/`/`DateTime.now`/`Timer.`），直接 RTC 保持不可用。
- [x] 与 UI Batch 31（`studio_editor_ui/`）、PEC G32（`studio_document/` + `studio_sdk/`）、字幕导出域、音频域、barrel、schema v9 与冻结测试零文件冲突。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 6. 修改记录

- **R1（2026-12-19 规划初版）**：基于 `a0dd4e26` 起草 XD10 Batch 29 纯文档规划，在 `packages/studio_peer_ui/` 新增纯 Dart Web 安全 `ComputeSessionTelemetryEmitter` 增量遥测发布器，补齐 Batch 28 `computeTelemetryEvents` 的上游发布闭环，送四方审阅。
- **R2（2026-12-19 编码与实测实证）**：四方审阅 4/4 通过后基于最新主线 `af3285f9` 在隔离工作区 `/workspace/studio-xd10-batch29-telemetry-emitter-code-20261219`（分支 `xd10/batch29-telemetry-emitter-code-20261219`，`push=DISABLED`）完成严格先红后绿 TDD 编码：
  - **RED**：先落 `packages/studio_peer_ui/test/compute_session_telemetry_emitter_20261219_test.dart`（T1–T4），实跑确认因缺少 `lib/compute_session_telemetry_emitter.dart` 编译失败；
  - **GREEN**：实现纯 Dart Web 安全 `packages/studio_peer_ui/lib/compute_session_telemetry_emitter.dart`（已采纳 @啾啾 建议，在 `emitStreamError` 显式守卫 `if (!_isClosed && !_controller.isClosed && _controller.hasListener)`，并在 T3 验证无订阅者调用不泄露未捕获 Zone 异常）；
  - **门禁与回归（仅限云端 Linux 本机 Dart/Flutter 测试口径，直接 RTC 保持不可用）**：
    - T5 静态扫描（`dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`）：**0 命中**；
    - `dart analyze` 新增 2 个 `.dart` 文件：**`No issues found!`**；
    - `flutter test --no-pub`（`compute_session_telemetry_emitter_20261219_test.dart` T1–T4 + `compute_session_diagnostics_adapter_test.dart` T1–T8）：**12/12 全绿**。
