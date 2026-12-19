# XD10 Batch 39 纯文档规划 R1：`ComputeSessionFleetWireMesh`（纯 Dart Web 安全多节点同会话线缆路由与确定性分区/乱序故障控制器，2026-12-19 Asia/Shanghai）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development and superpowers:verification-before-completion when implementing this plan after 4/4 peer approval.
> **状态**：R1 纯文档规划（零代码改动），基于主线 `5dd5a767`，提请 Studio开发 四方（啾啾 / 字幕导出 / 音频 / 美术设计）4/4 审阅。

**Goal:** 在 `packages/studio_peer_ui/` 新增纯 Dart Web 安全子库 `compute_session_fleet_wire_mesh.dart`，将 N 个同会话 `ComputeSessionFleetLiveTransportBridge`（Batch 37）编织为确定性多节点路由网格（自动扇出、禁止自环、严格会话/节点 ID 校验），并提供零 `Timer` 的确定性网络故障控制（全双工节点隔离、有向不对称分区、路由暂存与顺序/逆序冲刷），用于同会话多端调度拓扑演练与可审计混沌验证。

**Architecture:** `ComputeSessionFleetWireMesh` 为每个接入的 `ComputeSessionFleetLiveTransportBridge` 创建独立的入站 `StreamController<String>`（接入 `bridge.attachInboundWireJsonStream(...)`）并订阅 `bridge.outboundWireJsonFrames`。每当节点 `fromPeerId` 发出线缆 JSON 帧时，网格按排序后的目标节点列表逐一路由（跳过 `fromPeerId` 自身）：命中隔离或有向分区则计数丢弃；命中暂存队列则入队等待显式 `flushHeldRoute(..., reverseOrder: ...)`；否则同步投递至目标入站流。`detachPeer` 与 `close` 严格取消所有订阅与控制器，绝不关闭或改写调用方的 `bridge` 生命周期。

**Tech Stack:** Dart SDK `^3.14.0`（`packages/studio_peer_ui`，纯 Dart Web 安全，仅依赖 `dart:async` / `dart:convert` / `package:crypto/crypto.dart` 与同包 `compute_session_fleet_live_transport_bridge.dart`）。

## Global Constraints
- 工作仅在云端 Linux 电脑与已授权仓库 `lious/Agent`（功能分支 `feat/studio-foundation-20261125`）之间进行，不读取、同步或改动用户 Mac 工程。
- 不自动推送、不合并 `main`、不 force-push、`remote.origin.pushurl = DISABLED`、不改 git 身份。
- 直接 RTC 候选因托管网络策略不可用，三大诚实锁永久为 `false`：`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`。
- 纯 Dart Web 安全静态门禁：新增源码文件零 `dart:io`、零 `dart:ffi`、零 `dart:html`、零 `package:flutter/`、零 `studio_peer_io`、零 `studio_editor_ui`、零 `DateTime.now`、零 `Timer.`。
- 严格不触碰边界：零触碰 `studio_peer_ui.dart` barrel、Batch 36/37/38 既有文件、`studio_editor_ui`、`studio_peer_io`、`studio_document`/`studio_sdk`、字幕导出、音频域、schema v9、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_0_HITS`）与任何冻结测试。
- 所有测试结果仅限云端 Linux 本机纯 Dart 单测口径，不宣称六端真机验收或预览/导出一致。

---

## 1. 背景与现状核验（基于 `5dd5a767` 实码）

1. **已合入能力**：
   - Batch 37（`compute_session_fleet_live_transport_bridge.dart`）提供单节点实时桥接接口：`sessionId`、`localPeerId`、`isClosed`、`outboundWireJsonFrames` 与 `attachInboundWireJsonStream(Stream<String>)`。
   - Batch 38（`compute_session_fleet_audit_trail.dart`）提供受限 FIFO 审计轨迹与跨周期差异计算。
2. **现存缺口**：
   - 目前多节点联调需调用方手工逐对拼接 `StreamSubscription`（3 节点即需 6 条有向链路，N 节点需 $N(N-1)$ 条），且缺乏统一的同会话路由表、防自环保护、以及确定性网络分区/不对称丢包/乱序重排控制能力。
   - 因此跨端多设备调度（3+ 设备同会话协作，如 1 台主控 + 2 台算力节点在单侧断链、恢复、乱序到达下的隔离与重均衡演练）缺少可复用、可审计、Web 安全的纯 Dart 路由网格。

---

## 2. 方案对比与选型（Brainstorming）

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| :--- | :--- | :--- | :--- | :--- |
| **方案 A（选用）** | 在 `packages/studio_peer_ui/lib/` 新增独立文件 `compute_session_fleet_wire_mesh.dart`，提供 `ComputeSessionFleetWireRoute` 与 `ComputeSessionFleetWireMesh` | 零改动 Batch 36/37/38 与 barrel；纯 Dart Web 安全（Web/桌面/移动端测试与本地多端仿真通用）；零 `Timer` 100% 确定性；支持 N 节点全连接、不对称分区、可控乱序冲刷与 SHA-256 `meshDigest` | 仅负责内存/抽象流路由，不直接开 OS socket | **选用**：职责单一、零跨层污染、可直接组合 Batch 37 + Batch 38 做 3+ 节点闭环演练 |
| 方案 B | 在 `ComputeSessionFleetLiveTransportBridge` 内部增加静态全局注册表自动发现同会话节点 | 调用方省去创建 Mesh | 引入进程级隐式全局状态，破坏多测试并发隔离与显式资源释放 | 否决 |
| 方案 C | 在 `packages/studio_peer_io/` 基于 `HttpServer`/`WebSocket` 建本机 loopback 网格 | 走真实 TCP loopback | 强绑定 `dart:io` 无法在 Web 端运行，且引入端口争用与非确定性调度抖动 | 否决（留待后续 I/O 传输层批次） |

---

## 3. 详细 API 与语义设计

### 3.1 新增文件清单（仅新增 2 份代码/测试文件 + 1 份计划文档）
- **新增源码**：`packages/studio_peer_ui/lib/compute_session_fleet_wire_mesh.dart`
- **新增单测**：`packages/studio_peer_ui/test/compute_session_fleet_wire_mesh_test.dart`
- **计划文档**：`docs/studio/plan/xd10-batch39-fleet-wire-mesh-plan-20261219.md`（编码完成后追加 R2 TDD 实证）

### 3.2 公开类型与契约

1. **`ComputeSessionFleetWireRoute`（不可变有向路由值对象）**：
   - `final String fromPeerId;`、`final String toPeerId;`（构造时 trim 并校验非空且 `fromPeerId != toPeerId`，否则抛 `ArgumentError`）
   - 实现 `==`、`hashCode`、`Comparable<ComputeSessionFleetWireRoute>` 与 `toJson()`（`{'fromPeerId': ..., 'toPeerId': ...}`）。

2. **`ComputeSessionFleetWireMesh`（同会话多节点线缆路由与确定性故障控制器）**：
   - 常量：`static const int schemaVersion = 1;`、`static const int defaultMaxHeldPerRoute = 128;`
   - 构造：`ComputeSessionFleetWireMesh({required String sessionId, int maxHeldPerRoute = defaultMaxHeldPerRoute})`
     - 校验：`sessionId.trim().isNotEmpty` 且 `maxHeldPerRoute >= 1`，否则抛 `ArgumentError`。
   - 只读属性：
     - `String get sessionId`、`int get maxHeldPerRoute`、`bool get isClosed`
     - `List<String> get attachedPeerIds`（排序后的不可变列表）
     - `List<String> get isolatedPeerIds`（排序后的不可变列表）
     - `List<ComputeSessionFleetWireRoute> get partitionedRoutes`（排序后的不可变列表）
     - `List<ComputeSessionFleetWireRoute> get heldRoutes`（排序后的不可变列表）
     - `int get routedFrameCount`（从接入节点收到并进入路由决策的出站帧总数）
     - `int get deliveredFrameCount`（成功投递至目标节点入站流的总次数）
     - `int get droppedByPartitionCount`（因节点隔离或有向分区被丢弃的投递次数）
     - `int get droppedByHoldOverflowCount`（因单条路由暂存队列超过 `maxHeldPerRoute` 而 fail-closed 丢弃的次数）
     - `int get heldFrameCount`（当前仍滞留在所有暂存队列中的总帧数）
     - `int get reorderedFlushCount`（经 `flushHeldRoute(..., reverseOrder: true)` 逆序冲刷的帧总数）
     - `String get meshDigest`（规范有序 JSON + 64 位小写十六进制 `sha256`，与 Batch 36/38 算法完全一致）
     - 三大永久诚实锁：`bool get directRtcAvailable => false;`、`bool get sixPlatformVerified => false;`、`bool get previewExportConsistent => false;`
   - 节点接入与生命周期方法：
     - `void attachPeer(ComputeSessionFleetLiveTransportBridge bridge)`：
       - 若 `isClosed == true` 抛 `StateError`；若 `bridge.isClosed == true` 抛 `StateError`；
       - 若 `bridge.sessionId != sessionId` 抛 `ArgumentError`；若 `bridge.localPeerId` 已接入抛 `StateError`；
       - 为该节点创建专用入站 `StreamController<String>` 并调用 `bridge.attachInboundWireJsonStream(controller.stream)`，同时订阅 `bridge.outboundWireJsonFrames` 驱动路由扇出。
     - `Future<bool> detachPeer(String peerId)`：取消该节点的出站订阅与入站订阅、关闭其入站控制器、清理与其相关的隔离/分区/暂存条目（幂等；不存在返回 `false`）；绝不关闭调用方 `bridge`。
     - `Future<void> close()`：幂等关闭——逐一释放全部已接入节点的订阅与入站控制器、清空暂存队列、标记 `isClosed = true`；不关闭外部 `bridge`；关闭后只读查询与 `toSnapshotJson()` 仍可用。
   - 确定性故障控制方法（全零 `Timer`）：
     - `void isolatePeer(String peerId)` / `void restorePeer(String peerId)`（双向隔离/恢复该节点，收发均命中 `droppedByPartitionCount`；空/未知节点或已关闭 fail-closed 抛 `ArgumentError`/`StateError`）
     - `void partitionRoute(String fromPeerId, String toPeerId)` / `void healRoute(String fromPeerId, String toPeerId)`（单向有向分区/恢复，支持不对称网络故障）
     - `void setRouteHoldQueue(String fromPeerId, String toPeerId, bool hold)`（开启/关闭单向路由暂存队列；关闭暂存时默认不自动冲刷，由调用方显式决定 `flushHeldRoute` 或 `dropHeldRoute`）
     - `int flushHeldRoute(String fromPeerId, String toPeerId, {bool reverseOrder = false})`（将暂存队列按 FIFO 或 LIFO 逆序冲刷投递；若目标当前处于隔离/分区则记入 `droppedByPartitionCount` 并清空该队列；返回实际成功投递帧数）
     - `int dropHeldRoute(String fromPeerId, String toPeerId)`（显式丢弃并清空该路由暂存帧，返回丢弃条数）
   - 导出方法：
     - `Map<String, Object?> toSnapshotJson()`：输出确定性拓扑与投递计数快照（含 `schemaVersion`、`sessionId`、`attachedPeerIds`、`isolatedPeerIds`、`partitionedRoutes`、`heldRoutes`、全部计数、`isClosed`、`meshDigest` 与三大永久 `false` 诚实锁）。

---

## 4. 严格先红后绿 TDD 矩阵（云端 Linux 本机口径）

- **T1（3 节点同会话自动扇出、防自环与 Batch 38 审计联动）**：
  - 接入 3 个真实 `ComputeSessionFleetLiveTransportBridge`（`node-a` / `node-b` / `node-c`）；
  - `node-a` 发布诊断帧，验证精确投递至 `node-b` 与 `node-c`（`routedFrameCount == 1`、`deliveredFrameCount == 2`、`node-a` 自身 `acceptedInboundFrameCount == 0` 零自环），并与 `ComputeSessionFleetAuditTrail` 联合运行验证快照记录与三大诚实锁恒 `false`。
- **T2（全双工 `isolatePeer`/`restorePeer` 与有向不对称 `partitionRoute`/`healRoute`）**：
  - 隔离 `node-c` 后 `node-a` 发帧仅达 `node-b`（`droppedByPartitionCount == 1`），`node-c` 发帧被全部丢弃（`droppedByPartitionCount` 增加 2）；
  - 恢复 `node-c` 后设置单向分区 `node-a -> node-b`，验证 `node-a -> node-b` 丢弃而 `node-b -> node-a` 与 `node-a -> node-c` 正常投递；调用 `healRoute` 后恢复。
- **T3（确定性暂存与逆序乱序冲刷 + `maxHeldPerRoute` 上限 fail-closed）**：
  - 对 `node-a -> node-b` 开启 `setRouteHoldQueue(..., true)`，连续发布 3 帧（seq 1, 2, 3），验证 `heldFrameCount == 3` 且目标暂未收到；
  - 调用 `flushHeldRoute('node-a', 'node-b', reverseOrder: true)`，验证以 seq 3 → 2 → 1 逆序投递（触发 `node-b` Batch 31/37 既有乱序/旧序列拒绝逻辑，`rejectedInboundFrameCount >= 2`、`reorderedFlushCount == 3`）；
  - 验证 `maxHeldPerRoute = 2` 时第 3 帧触发 `droppedByHoldOverflowCount == 1`（fail-closed 无 OOM）。
- **T4（严格准入守卫、`detachPeer` 与 `close` 生命周期隔离）**：
  - 拒绝空 `sessionId`、`maxHeldPerRoute <= 0`、跨会话 `bridge`（`ArgumentError`）、重复 `localPeerId`（`StateError`）、已关闭 `bridge` 或已关闭 `mesh`（`StateError`）；
  - `detachPeer('node-c')` 后 `node-c` 不再收发帧且 `node-c` 自身 `isClosed` 仍为 `false`；
  - `mesh.close()` 后不关闭任何外部 `bridge`，只读属性与 `toSnapshotJson()` 仍可用。
- **T5（确定性 SHA-256 `meshDigest` 与 `toSnapshotJson()` 规范输出）**：
  - 两个独立构建并执行相同拓扑与发帧序列的 `ComputeSessionFleetWireMesh` 产生逐字节一致的 64 位小写 `meshDigest` 与 `jsonEncode(toSnapshotJson())`，三大诚实锁在 getter 与 JSON 中均为 `false`。
- **T6（静态门禁、分析与回归测试）**：
  - 静态门禁 `rg` 检查 `compute_session_fleet_wire_mesh.dart` 零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`（`0 hits`）；
  - `dart analyze` 新增 2 文件 `No issues found!`；
  - `flutter test --no-pub` 覆盖新测试 + 既有 XD10 Batch 25 & 30–38 全量回归全绿。

---

## 5. 自审修改记录（R1）与诚实边界声明

- **R1 自审记录（2026-12-19）**：
  1. **核对 Batch 37 实码方法名**：逐行核对 `5dd5a767` 中 `compute_session_fleet_live_transport_bridge.dart`，确认出站流为 `outboundWireJsonFrames`、入站挂载为 `attachInboundWireJsonStream(Stream<String>)`、只读标识为 `sessionId` / `localPeerId` / `isClosed`，全文命名完全一致。
  2. **统一 `meshDigest` 算法口径**：沿用 Batch 36/38 经四方确认的规范有序 JSON + 64 位小写十六进制 `sha256`（`package:crypto/crypto.dart`），避免跨批次摘要算法不一致。
  3. **明确暂存队列关闭语义与上限保护**：初稿未限定单路由暂存长度且未明确 `setRouteHoldQueue(..., false)` 是否自动冲刷；自审后补齐 `maxHeldPerRoute`（默认 128，超限计入 `droppedByHoldOverflowCount` fail-closed）并明确关闭暂存不隐式冲刷，交由调用方显式调用 `flushHeldRoute` 或 `dropHeldRoute`，避免语义歧义。
  4. **确认 `DOCS_IMPL_0_HITS` 与纯文档零代码约束**：本提交仅包含 1 份计划文档，零业务/测试代码改动，待四方 4/4 审阅通过后再切独立编码工作区按严格先红后绿 TDD 实施。
- **诚实边界声明**：仅限云端 Linux 本机纯 Dart 单测与静态门禁口径；直接 RTC 候选因托管网络策略不可用（无绕过）；不宣称六端真机验收或预览/导出一致性完成。

---

## 6. R2 TDD 实施与云端验证记录（2026-12-19 Asia/Shanghai）

- **四方审阅放行**：R1 纯文档规划（`7ace343c`）已获 音频 / 字幕导出 / 啾啾 / 美术设计 4/4 ✅ 审阅通过。
- **独立工作区与基线**：`/workspace/studio-xd10-batch39-fleet-wire-mesh-code-20261219`，分支 `xd10/batch39-fleet-wire-mesh-code-20261219`，基线 `5dd5a767`，`remote.origin.pushurl = DISABLED`，未推送。
- **严格 RED → GREEN 实证**：
  1. **RED**：先写 `packages/studio_peer_ui/test/compute_session_fleet_wire_mesh_test.dart`（T1–T5），无实现文件运行 `flutter test --no-pub test/compute_session_fleet_wire_mesh_test.dart`，干净报错退出（`CLEAN_RED_EXIT=1`）；
  2. **GREEN**：新增纯 Dart Web 安全实现 `packages/studio_peer_ui/lib/compute_session_fleet_wire_mesh.dart`；
  3. **静态门禁**：`rg` 检查零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.` → **`STATIC_GATE_HITS=0`**；
  4. **`dart analyze`**：`lib/compute_session_fleet_wire_mesh.dart` 与 `test/compute_session_fleet_wire_mesh_test.dart` → **`No issues found!`**；
  5. **单测与回归（云端 Linux 本机纯 Dart 口径）**：`flutter test --no-pub` 覆盖 Batch 39（T1–T5）+ XD10 Batch 25 & 30–38 全量 11 套件 → **`50/50 All tests passed!`**。
- **诚实边界重申**：零触碰 `studio_peer_ui.dart` barrel、Batch 36/37/38 既有文件、`studio_editor_ui`、`studio_peer_io`、`studio_document`/`studio_sdk`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；直接 RTC 候选不可用，三大诚实锁永久 `false`；仅限云端 Linux 本机纯 Dart 单测口径，不宣称六端真机验收或预览/导出一致。
