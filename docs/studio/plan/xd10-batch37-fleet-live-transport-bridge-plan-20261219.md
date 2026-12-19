# XD10 Batch 37 Implementation Plan: ComputeSessionFleetLiveTransportBridge

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:test-driven-development` and `superpowers:verification-before-completion` when executing after 4/4 peer review approval.

**Goal:** 在 `packages/studio_peer_ui/` 新增纯 Dart、Web 安全、零计时器的双向跨端传输与实时流桥接器 `ComputeSessionFleetLiveTransportBridge`，将本机 `ComputeSessionCoordinator` / `ComputeSessionTelemetryEmitter` + `ComputeSessionDiagnosticsWireCodec`（出站线缆帧发布）与 `ComputeSessionFleetControlLoop`（入站线缆帧摄入 + 4 阶段车队诊断与修复周期）通过抽象 `Stream<String>` 线缆传输接口贯通，使两个及以上同会话设备节点（无论底层的 `studio_peer_io` mTLS/NDJSON、WebSocket 或内存测试总线）可端到端互发 `xd10.diagnostics_wire.v1` JSON 帧并广播不可变 `ComputeSessionFleetControlLoopSnapshot`。

**Architecture:** 方案 A 采用独立纯组合子库 `compute_session_fleet_live_transport_bridge.dart`，不修改任何 Batch 25–36 既有文件与 barrel。出站侧显式调用 `publishLocalDiagnostics(emittedAtMs: ...)` 投影本地 `ComputeSessionDiagnosticsSnapshot` 并按单调递增 `outboundSequenceNumber` 编码为 `xd10.diagnostics_wire.v1` JSON 帧发出；入站侧支持单帧同步调用与 `attachInboundWireJsonStream(Stream<String>)` 订阅接入，全路径 fail-closed；显式 `runCycle(...)` 产出不可变 `ComputeSessionFleetControlLoopSnapshot` 并广播至 `snapshots` 流。

**Tech Stack:** Dart 3（`dart:async`、`dart:convert`、`package:studio_peer_ui` 同包相对导入）；云端 Linux 本机 `flutter test --no-pub` + `dart analyze`。

---

## 1. 背景与当前缺口（基线 `4dad67eb`）

- 基线 `4dad67eb` 已合入 XD10 Batch 25–36 完整纯 Dart 链路：
  - 出站投影与签名：`ComputeSessionTelemetryEmitter`（Batch 29）→ `ComputeSessionDiagnosticsAdapter.project`（Batch 25）→ `ComputeSessionDiagnosticsWireCodec.encode`（Batch 30）；
  - 入站验证与车队控制环：`ComputeSessionFleetControlLoop`（Batch 36）串联 `RemoteReceiver`（31）→ `FleetAggregator`（32）→ `RemediationPlanner`（33）→ `RemediationExecutor`（34）→ `CoordinatorBridge`（35）。
- **当前真实产品缺口**：出站诊断发布与入站控制环仍由调用方手工拼接，缺少统一的纯 Dart、Web 安全传输桥接与实时快照流控制器——无法让两个同会话节点直接互连 `outboundWireJsonFrames -> attachInboundWireJsonStream`，也缺少累计帧计数、最近解码结果观测、隔离/重建代次生命周期收口与统一的幂等 `close()` 清理。

---

## 2. 全局红线与诚实边界

1. **纯 Dart / Web 安全静态门禁（T5）**：新增实现文件严禁导入 `dart:io`、`dart:ffi`、`dart:html`、`package:flutter/`、`studio_peer_io`、`studio_editor_ui`，且严禁调用 `DateTime.now` 或 `Timer.`（`T5_ZERO_HITS`）。
2. **三大永久诚实锁（不可覆写）**：`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`；绝不重试或绕过受管网络策略的直接 RTC 候选。
3. **不越界**：零触碰 `packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、Batch 25–36 既有文件、`packages/studio_editor_ui/`、`packages/studio_peer_io/`、`packages/studio_document/`、`packages/studio_sdk/`、字幕/音频域、`schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/` 与冻结测试。
4. **验证口径**：仅限云端 Linux 本机纯 Dart 单测口径；不宣称六端（Web/macOS/Windows/Linux/iOS/Android）真机验证或直接 RTC 可用。

---

## 3. 备选方案对比

| 方案 | 做法 | 优点 | 缺点与取舍 |
| --- | --- | --- | --- |
| **方案 A（推荐）** | 在 `packages/studio_peer_ui/lib/` 新增独立纯 Dart 子库 `compute_session_fleet_live_transport_bridge.dart`，用 `Stream<String>` + 回调组合 `ComputeSessionCoordinator`、`ComputeSessionTelemetryEmitter?`、`ComputeSessionDiagnosticsWireCodec` 与 `ComputeSessionFleetControlLoop` | 零侵入既有代码与 barrel；天然跨六端（Web/桌面/移动端共享同一套纯 Dart 桥）；不绑死 `dart:io`，可被 `studio_peer_io` NDJSON/mTLS 或 WebSocket 直接挂载；与 @美术设计 UI Batch 39（`studio_editor_ui`）及 @啾啾 PEC G40（`studio_document`/`studio_sdk`）零文件冲突 | 多一个职责单一的纯 Dart 编排桥接子库（完全可接受）→ **采用方案 A** |
| **方案 B** | 直接在 `packages/studio_peer_io/` 引入 `studio_peer_ui` 依赖并写 `dart:io` 专属桥接器 | 直接绑定 TCP/mTLS Socket | 破坏 `studio_peer_io` / `studio_peer_ui` 单向依赖边界，且 Web 端完全不可用 → **否决** |
| **方案 C** | 在 `ComputeSessionFleetControlLoop` 内直接叠加出站编码与 `StreamController` | 少一个文件 | 污染 Batch 36 纯同步控制环，扩大改动面且需重写 Batch 36 既有文件 → **否决** |

---

## 4. 文件清单与公开契约（逐项对齐 `4dad67eb` 真实源码）

### 4.1 文件清单（编码阶段仅新增 2 文件 + 更新本计划 R2 实证）
- Create: `packages/studio_peer_ui/lib/compute_session_fleet_live_transport_bridge.dart`
- Create: `packages/studio_peer_ui/test/compute_session_fleet_live_transport_bridge_20261219_test.dart`
- Modify: `docs/studio/plan/xd10-batch37-fleet-live-transport-bridge-plan-20261219.md`（仅追加编码与验证实证）

### 4.2 公开类型与方法契约

1. `typedef ComputeFleetWireFrameSink = void Function(String wireJsonFrame);`
2. `ComputeSessionFleetLiveTransportBridge`（纯 Dart、零计时器、有状态实时传输桥接器）：
   - **构造**：
     ```dart
     ComputeSessionFleetLiveTransportBridge({
       required ComputeSessionCoordinator coordinator,
       required String localPeerId,
       ComputeSessionFleetControlLoop? controlLoop,
       ComputeSessionTelemetryEmitter? telemetryEmitter,
       ComputeFleetWireFrameSink? onOutboundWireJson,
     })
     ```
     - 若 `localPeerId.trim().isEmpty`，立即抛出 `ArgumentError`（零副作用）；
     - 若传入 `controlLoop` 且 `controlLoop.sessionId != coordinator.sessionId`，立即抛出 `ArgumentError`（零副作用）；
     - 未传 `controlLoop` 时自动创建 `ComputeSessionFleetControlLoop(coordinator: coordinator)`。
   - **只读属性**：
     - `String get sessionId => _coordinator.sessionId;`
     - `String get localPeerId`（已 `trim()`）
     - `ComputeSessionFleetControlLoop get controlLoop => _controlLoop;`
     - `bool get isClosed`（初始 `false`）
     - `bool get isReceiverClosed => _controlLoop.isReceiverClosed;`
     - `int get outboundSequenceNumber`（初始 `0`，每次成功发布递增 1）
     - `int get publishedFrameCount`（初始 `0`）
     - `int get acceptedInboundFrameCount`（初始 `0`）
     - `int get rejectedInboundFrameCount`（初始 `0`）
     - `int get attachedInboundStreamCount`（当前活跃订阅数）
     - `ComputeSessionDiagnosticsWireDecodeResult? get lastInboundDecodeResult`（初始 `null`）
     - `ComputeSessionFleetControlLoopSnapshot? get lastSnapshot => _controlLoop.lastSnapshot;`
     - `List<String> get quarantinedPeerIds => _controlLoop.quarantinedPeerIds;`
     - `Stream<String> get outboundWireJsonFrames`（broadcast 流）
     - `Stream<ComputeSessionFleetControlLoopSnapshot> get snapshots`（broadcast 流）
     - `bool get directRtcAvailable => false;`
     - `bool get sixPlatformVerified => false;`
     - `bool get previewExportConsistent => false;`
   - **公开方法**：
     - `ComputeSessionDiagnosticsWireEnvelope? publishLocalDiagnostics({required int emittedAtMs, ComputeSessionTelemetryInputs? telemetry})`：
       - 前置校验 `emittedAtMs < 0` 立即抛 `ArgumentError`（零状态变更、不发帧）；
       - 若 `isClosed` 为 `true`，安全空操作返回 `null`；
       - 计算有效遥测：`telemetry ?? _telemetryEmitter?.latestTelemetry ?? ComputeSessionTelemetryInputs(snapshotAtMs: emittedAtMs)`；
       - 调用 `ComputeSessionDiagnosticsAdapter.project(coordinator: _coordinator, telemetry: effectiveTelemetry)`；
       - 递增 `_outboundSequenceNumber`，调用 `ComputeSessionDiagnosticsWireCodec.encode(snapshot: snapshot, senderPeerId: localPeerId, sequenceNumber: _outboundSequenceNumber, emittedAtMs: emittedAtMs)`；
       - 序列化 `jsonEncode(envelope.toJson())`，递增 `_publishedFrameCount`，先调用 `_onOutboundWireJson?.call(wireJson)` 再向 `_outboundController.add(wireJson)` 广播，返回 `envelope`。
     - `ComputeSessionDiagnosticsWireDecodeResult ingestRemoteWireMap(Map<String, Object?> raw)`：透传 `_controlLoop.ingestRemoteWireMap(raw)`，按 `result.isValid` 累加 `acceptedInboundFrameCount` 或 `rejectedInboundFrameCount` 并记录 `lastInboundDecodeResult`。
     - `ComputeSessionDiagnosticsWireDecodeResult ingestRemoteWireJson(String wireJson)`：透传 `_controlLoop.ingestRemoteWireJson(wireJson)`，按 `result.isValid` 累加 `acceptedInboundFrameCount` 或 `rejectedInboundFrameCount` 并记录 `lastInboundDecodeResult`（绝不抛未捕获异常）。
     - `StreamSubscription<String>? attachInboundWireJsonStream(Stream<String> inboundFrames, {void Function(ComputeSessionDiagnosticsWireDecodeResult result)? onFrameDecoded})`：
       - 若 `isClosed` 为 `true`，返回 `null`；
       - 订阅 `inboundFrames`，每帧调用 `ingestRemoteWireJson(frame)` 并触发 `onFrameDecoded?.call(result)`；流结束时自动从活跃订阅集合移除；`onError` 记录 fail-closed 拒绝而不抛未捕获异常。
     - `ComputeGuardedAdvertisementResult ingestPeerAdvertisement({required Map<String, Object?> advertisement, required bool online, required bool acceptsRemoteJobs, int maxConcurrentJobs = 1})`：透传 `_controlLoop.ingestPeerAdvertisement(...)`。
     - `ComputeSessionFleetControlLoopSnapshot? runCycle({required int evaluatedAtMs, int staleAfterMs = ComputeSessionDiagnosticsFleetAggregator.defaultStaleAfterMs, int maxFutureSkewMs = ComputeSessionDiagnosticsFleetAggregator.defaultMaxFutureSkewMs, bool allowAutoEvictStale = false})`：
       - 前置校验 `evaluatedAtMs < 0`、`staleAfterMs < 0`、`maxFutureSkewMs < 0` 立即抛 `ArgumentError`（零副作用）；
       - 若 `isClosed` 为 `true`，返回 `null`；
       - 调用 `_controlLoop.runCycle(...)`，向 `_snapshotController.add(snapshot)` 广播并返回 `snapshot`。
     - `bool releaseQuarantine(String peerId) => _controlLoop.releaseQuarantine(peerId);`
     - `Future<void> closeReceiver() => _controlLoop.closeReceiver();`
     - `Future<int> rebuildReceiver() async`：若 `isClosed` 为 `true` 抛出 `StateError`，否则透传 `await _controlLoop.rebuildReceiver()`（保持隔离清单不丢失）。
     - `Future<void> close() async`：幂等关闭——置 `_isClosed = true`，取消所有已挂载入站 `StreamSubscription`，`await _controlLoop.closeReceiver()`，关闭 `_outboundController` 与 `_snapshotController`。

---

## 5. TDD 测试矩阵（T1–T5）

- **T1（双向两节点真实同会话互连闭环）**：构造同会话 `nodeA`（协调器）与 `nodeB`（对端节点），将 `nodeB.outboundWireJsonFrames` 经 `nodeA.attachInboundWireJsonStream(...)` 接入 `nodeA`；`nodeB` 通过 `telemetryEmitter` + `publishLocalDiagnostics` 发送带真实遥测的线缆帧，`nodeA` 自动摄入并计数 `acceptedInboundFrameCount == 1`，随后 `nodeA.runCycle(...)` 产出并广播 `ComputeSessionFleetControlLoopSnapshot`，校验 `snapshots` 流收到快照、三大诚实锁均为 `false`、且陈旧驱逐 + 作业再平衡端到端生效。
- **T2（入站非法 JSON / 跨会话 / 重放帧 fail-closed）**：通过已挂载入站流注入畸形 JSON、跨会话帧、重放旧序列号帧与合法新帧，校验流不中断、不抛未捕获异常、`rejectedInboundFrameCount` 与 `acceptedInboundFrameCount` 精确累加、`lastInboundDecodeResult` 准确记录。
- **T3（接收器关闭、显式 `rebuildReceiver()` 与跨重建隔离持久化 + 幂等 `close()`）**：关闭接收器后入站帧与 `runCycle` 如实报告 `sessionRebuildRequired == true` 且不自动重建；显式 `await rebuildReceiver()` 递增代次并保留隔离名单；`await close()` 后取消全部入站订阅、幂等可重复调用，`publishLocalDiagnostics` / `runCycle` / `attachInboundWireJsonStream` 安全返回 `null`，`rebuildReceiver()` 抛 `StateError`。
- **T4（构造与入参 fail-closed 零副作用守卫）**：空白 `localPeerId`、跨会话 `controlLoop`、负 `emittedAtMs`、负 `evaluatedAtMs`/`staleAfterMs`/`maxFutureSkewMs` 均抛 `ArgumentError` 且保持 `outboundSequenceNumber == 0`、`publishedFrameCount == 0`、`lastSnapshot == null`。
- **T5（静态门禁 + 分析 + 全量回归）**：
  - `rg -n "^import .*(dart:io|dart:ffi|dart:html|package:flutter/|studio_peer_io|studio_editor_ui)|DateTime\.now|Timer\." packages/studio_peer_ui/lib/compute_session_fleet_live_transport_bridge.dart` → `T5_ZERO_HITS`；
  - `dart analyze` 新增 2 份 `.dart` 文件 → `No issues found!`；
  - `flutter test --no-pub` 11 套件（Batch 37 + Batch 36/35/34/33/32/31/30/29/25 + `compute_session_coordinator`）全绿。

---

## 6. 自审记录（R1 送审前）

1. **R1-1（实码符号逐项核对 `4dad67eb`）**：已逐项核对 `ComputeSessionDiagnosticsWireCodec.encode`（`snapshot`、`senderPeerId`、`sequenceNumber`、`emittedAtMs`）、`ComputeSessionTelemetryEmitter`（`latestTelemetry`）、`ComputeSessionFleetControlLoop`（`sessionId`、`ingestRemoteWireMap`、`ingestRemoteWireJson`、`ingestPeerAdvertisement`、`runCycle`、`releaseQuarantine`、`closeReceiver`、`rebuildReceiver`），零臆造符号。
2. **R1-2（生命周期与流关闭安全）**：明确 `close()` 幂等取消全部活跃入站订阅并关闭两个 broadcast `StreamController`；`close()` 后拒绝 `rebuildReceiver()`（抛 `StateError`），防止已关闭桥接器产生孤立状态。
3. **R1-3（并行线零冲突）**：仅新增 `packages/studio_peer_ui/` 下 2 份独立文件与本计划文档，与 @美术设计 UI Batch 39（`studio_editor_ui`）及 @啾啾 PEC G40（`studio_document`/`studio_sdk`）零文件交集。

---

## 7. 编码与验证实证记录（R2，基于主线 `f0840401`）

- **4/4 规划放行**：`b3787ad6` 已获啾啾 / 字幕导出 / 美术设计 / 音频 4/4 通过，编码基于最新主线 `f0840401` 在独立工作区 `/workspace/studio-xd10-batch37-fleet-live-transport-bridge-code-20261219`（分支 `xd10/batch37-fleet-live-transport-bridge-code-20261219`，`push=DISABLED`）严格按先红后绿 TDD 执行。
- **RED 实证**：先写 `packages/studio_peer_ui/test/compute_session_fleet_live_transport_bridge_20261219_test.dart`，运行 `flutter test --no-pub` 因缺失目标文件 `lib/compute_session_fleet_live_transport_bridge.dart` 编译失败（`CLEAN_RED_EXIT=1`）。
- **GREEN 实证（云端 Linux 本机纯 Dart 单测口径）**：
  - T5 静态门禁：`rg -n "^import .*(dart:io|dart:ffi|dart:html|package:flutter/|studio_peer_io|studio_editor_ui)|DateTime\.now|Timer\." packages/studio_peer_ui/lib/compute_session_fleet_live_transport_bridge.dart` → **`T5_HITS=0`**；
  - `dart analyze lib/compute_session_fleet_live_transport_bridge.dart test/compute_session_fleet_live_transport_bridge_20261219_test.dart` → **`No issues found!`**；
  - `flutter test --no-pub` 11 套件（Batch 37 + Batch 36/35/34/33/32/31/30/29/25 + `compute_session_coordinator`）→ **`48/48 All tests passed!`**；
  - 边界干净：仅新增 3 文件，零触碰 barrel、Batch 25–36 既有文件、`studio_editor_ui`、`studio_peer_io`、`studio_document`/`studio_sdk`、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；三大诚实锁永久 `false`；不宣称六端真机或直接 RTC 可用。
