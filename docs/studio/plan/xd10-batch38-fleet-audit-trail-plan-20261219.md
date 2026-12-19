# XD10 Batch 38 纯文档规划 R1：`ComputeSessionFleetAuditTrail`（受限环形历史与跨周期差异审计轨迹，2026-12-19 Asia/Shanghai）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development and superpowers:verification-before-completion when implementing this plan after 4/4 peer approval.
> **状态**：R1 纯文档规划（零代码改动），基于主线 `d832e1ba`，提请 Studio开发 四方（啾啾 / 字幕导出 / 音频 / 跨端 / 美术设计，含跨端自审）4/4 审阅。

**Goal:** 在 `packages/studio_peer_ui/` 新增纯 Dart Web 安全子库 `compute_session_fleet_audit_trail.dart`，为 `ComputeSessionFleetControlLoopSnapshot`（Batch 36）与 `ComputeSessionFleetLiveTransportBridge`（Batch 37）提供受限环形缓冲历史、跨周期状态差异计算（`ComputeSessionFleetCycleDelta`）与确定性规范 JSON + FNV-1a 64-bit `trailDigest` 审计导出。

**Architecture:** 采用只读观察者（Observer）模式：`ComputeSessionFleetAuditTrail` 被动接收 `recordSnapshot(ComputeSessionFleetControlLoopSnapshot)` 或只读订阅 `ComputeSessionFleetLiveTransportBridge.snapshots`，严格按 `maxEntries`（默认 64，下限 1、上限 1024）执行 FIFO 淘汰，计算相邻周期的增量差异（新增/解除隔离节点、修复动作计数变化、协调器同步报告变化、接收端关闭跃迁、`loopDigest` 变化、单调 `cycleSequence` 校验），并在 `detachBridge()` / `close()` 时严格取消流订阅，绝不回写桥或控制循环状态。

**Tech Stack:** Dart SDK `^3.14.0`（`packages/studio_peer_ui`，纯 Dart Web 安全零 Flutter/IO 依赖）。

## Global Constraints
- 工作仅在云端 Linux 电脑与已授权仓库 `lious/Agent`（功能分支 `feat/studio-foundation-20261125`）之间进行，不读取、同步或改动用户 Mac 工程。
- 不自动推送、不合并 `main`、不 force-push、`remote.origin.pushurl = DISABLED`、不改 git 身份。
- 直接 RTC 候选因托管网络策略不可用，三大诚实锁永久为 `false`：`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`。
- 纯 Dart Web 安全静态门禁：新增源码文件零 `dart:io`、零 `dart:ffi`、零 `dart:html`、零 `package:flutter/`、零 `studio_peer_io`、零 `studio_editor_ui`、零 `DateTime.now`、零 `Timer.`。
- 严格不触碰边界：零触碰 `studio_peer_ui.dart` barrel、`studio_editor_ui`、`studio_peer_io`、`studio_document`、`studio_sdk`、字幕导出、音频域、schema v9、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_0_HITS`）与任何冻结测试。
- 所有测试结果仅限云端 Linux 本机纯 Dart 单测口径，不宣称六端真机验收或预览/导出一致。

---

## 1. 背景与现状核验（基于 `d832e1ba` 实码）

1. **已合入能力**：
   - XD10 Batch 36（`packages/studio_peer_ui/lib/compute_session_fleet_control_loop.dart`）每执行一次 `runCycle()` 输出不可变快照 `ComputeSessionFleetControlLoopSnapshot`（含 `sessionId`、`cycleSequence`、`receiverGeneration`、`evaluatedAtMs`、`receiverClosed`、`summary`、`remediationPlan`、`executionReport`、`coordinatorSyncReport`、`coordinatorDiagnosticsSnapshot`、`quarantinedPeerIds`、`loopDigest` 及三大永久 `false` 诚实锁）。
   - XD10 Batch 37（`packages/studio_peer_ui/lib/compute_session_fleet_live_transport_bridge.dart`）提供实时传输桥 `ComputeSessionFleetLiveTransportBridge`，仅保留最新单帧 `lastSnapshot` 并通过 `snapshots` 广播流对外推送。
2. **现存缺口**：
   - `bridge.lastSnapshot` 每次周期都会被新快照覆盖，一旦某个节点发生抖动、触发隔离/修复后又恢复，或接收端中途关闭，调用方、后续诊断 UI 与跨会话审计工具无法回溯「何时发生、前后周期差异是什么、共经历了多少次状态跃迁」。
   - 缺少受限内存（FIFO 环形缓冲）+ 确定性差异摘要 + 可对比 `trailDigest` 的纯 Dart 历史审计组件。

---

## 2. 方案对比与选型（Brainstorming）

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| :--- | :--- | :--- | :--- | :--- |
| **方案 A（选用）** | 在 `packages/studio_peer_ui/lib/` 新增独立只读文件 `compute_session_fleet_audit_trail.dart`，提供 `ComputeSessionFleetCycleDelta`、`ComputeSessionFleetAuditEntry`、`ComputeSessionFleetAuditTrail`（可选被动绑定 `ComputeSessionFleetLiveTransportBridge.snapshots`） | 零修改现有 Batch 36/37 文件与 barrel；严格只读不耦合传输层；受限 FIFO 内存防泄漏；纯 Dart Web 安全可被未来 UI 与审计工具直接消费 | 调用方需显式创建并可选 `attachBridge(bridge)`（并在结束时 `close()`） | **选用**：职责单一、边界最干净、易于独立 TDD |
| 方案 B | 直接把历史环形列表塞进 `ComputeSessionFleetControlLoop` 与 `ComputeSessionFleetLiveTransportBridge` 内部 | 调用方少创建一个对象 | 扩大 Batch 36/37 既有文件改动面，与正在进行中的 UI Batch 40 产生潜在耦合，违背单一职责 | 否决 |
| 方案 C | 在 `packages/studio_peer_io/` 落盘 SQLite/文件持久化审计日志 | 进程重启后可保留 | 绑定 `dart:io` 无法在 Web 端运行；且跨端持久化需额外 schema 评审 | 否决（留待后续 I/O 持久化批次） |

---

## 3. 详细 API 与语义设计

### 3.1 新增文件清单（仅新增 2 份代码/测试文件 + 1 份计划文档）
- **新增源码**：`packages/studio_peer_ui/lib/compute_session_fleet_audit_trail.dart`
- **新增单测**：`packages/studio_peer_ui/test/compute_session_fleet_audit_trail_test.dart`
- **计划文档**：`docs/studio/plan/xd10-batch38-fleet-audit-trail-plan-20261219.md`（编码完成后追加 R2 TDD 实证）

### 3.2 公开类型与字段契约

1. **`ComputeSessionFleetCycleDelta`（不可变值对象）**：
   - `final bool isBaseline;`（首条记录为 `true`，无前驱快照）
   - `final int? previousCycleSequence;`
   - `final int currentCycleSequence;`
   - `final bool cycleSequenceMonotonic;`（首条为 `true`；后续为 `currentCycleSequence > previousCycleSequence`）
   - `final List<String> newlyQuarantinedPeerIds;`（排序后的不可变列表：`current - previous`）
   - `final List<String> clearedQuarantinedPeerIds;`（排序后的不可变列表：`previous - current`）
   - `final int remediationActionCountDelta;`（`current.remediationPlan.actions.length - previous.remediationPlan.actions.length`，首条为 `0`）
   - `final bool receiverClosedTransition;`（`!previous.receiverClosed && current.receiverClosed`，首条为 `false`）
   - `final bool loopDigestChanged;`（首条为 `true`；后续为 `current.loopDigest != previous.loopDigest`）
   - `Map<String, Object?> toJson()`

2. **`ComputeSessionFleetAuditEntry`（不可变历史条目）**：
   - `final int sequenceIndex;`（单调递增的记录序号，从 `1` 开始，即使发生 FIFO 淘汰也持续递增，便于判断已淘汰条数）
   - `final ComputeSessionFleetControlLoopSnapshot snapshot;`
   - `final ComputeSessionFleetCycleDelta delta;`
   - `Map<String, Object?> toJson()`

3. **`ComputeSessionFleetAuditTrail`（受限环形历史记录器）**：
   - 常量：`static const int schemaVersion = 1;`、`static const int defaultMaxEntries = 64;`、`static const int maxAllowedEntries = 1024;`
   - 构造：`ComputeSessionFleetAuditTrail({required String sessionId, int maxEntries = defaultMaxEntries})`
     - 校验：`sessionId.trim().isNotEmpty` 否则 `ArgumentError`；`maxEntries >= 1 && maxEntries <= maxAllowedEntries` 否则 `ArgumentError`。
   - 只读属性：
     - `String get sessionId`
     - `int get maxEntries`
     - `bool get isClosed`
     - `bool get isBridgeAttached`
     - `int get totalRecordedCount`（累计接收合法快照总数）
     - `int get evictedCount`（因超出 `maxEntries` 被 FIFO 淘汰的总数）
     - `int get rejectedSessionMismatchCount`（因 `snapshot.sessionId != sessionId` 被 fail-closed 拒绝的次数）
     - `int get nonMonotonicCycleCount`（记录到的 `cycleSequence <= previousCycleSequence` 次数，仅统计告警不崩溃）
     - `List<ComputeSessionFleetAuditEntry> get entries`（不可变视图，按记录顺序从旧到新）
     - `ComputeSessionFleetAuditEntry? get latestEntry`
     - `String get trailDigest`（对当前保留窗口与累计计数做规范有序 JSON 序列化后的 16 位小写十六进制 FNV-1a 64-bit 摘要，复用与 Batch 36 一致的纯 Dart 确定性算法）
     - 三大永久诚实锁：`bool get directRtcAvailable => false;`、`bool get sixPlatformVerified => false;`、`bool get previewExportConsistent => false;`
     - `Stream<ComputeSessionFleetAuditEntry> get onEntryRecorded`（广播流，每成功记录 1 条推送 1 次）
   - 方法：
     - `ComputeSessionFleetAuditEntry? recordSnapshot(ComputeSessionFleetControlLoopSnapshot snapshot)`：
       - 若 `isClosed == true`：直接 fail-closed 返回 `null`（不抛异常、不写状态）；
       - 若 `snapshot.sessionId != sessionId`：`rejectedSessionMismatchCount++`，返回 `null`（fail-closed）；
       - 否则基于 `_lastRecordedSnapshot`（即使首条已淘汰，仍保留最近一次成功记录的快照引用以保证跨淘汰边界的 `delta` 连续准确）构造 `ComputeSessionFleetCycleDelta` 与 `ComputeSessionFleetAuditEntry`，写入环形队列；若队列长度超出 `maxEntries`，移除最旧 1 条并 `evictedCount++`；推送至 `onEntryRecorded` 并返回新条目。
     - `void attachBridge(ComputeSessionFleetLiveTransportBridge bridge, {bool seedLastSnapshot = true})`：
       - 若 `isClosed == true` 抛 `StateError`；若 `bridge.sessionId != sessionId` 抛 `ArgumentError`；
       - 先自动取消旧绑定（如有），若 `seedLastSnapshot == true` 且 `bridge.lastSnapshot != null`，立即同步调用 `recordSnapshot(bridge.lastSnapshot!)`（且去重：不重复记录同一 `cycleSequence` + `loopDigest`）；随后被动订阅 `bridge.snapshots`，绝不调用桥上任何写/发帧方法。
     - `Future<void> detachBridge()`：取消流订阅并清空引用（幂等）。
     - `Future<void> close()`：幂等关闭——先 `detachBridge()`，标记 `_isClosed = true`，关闭广播流控制器；关闭后只读查询与 `toAuditJson()` 仍可用，写入操作 fail-closed 返回 `null`。
     - `Map<String, Object?> toAuditJson()`：输出确定性审计 JSON（含 `schemaVersion`、`sessionId`、`maxEntries`、`totalRecordedCount`、`evictedCount`、`rejectedSessionMismatchCount`、`nonMonotonicCycleCount`、`isClosed`、`trailDigest`、三大永久 `false` 诚实锁、以及按序排列的 `entries`）。

---

## 4. 严格先红后绿 TDD 矩阵（云端 Linux 本机口径）

- **T1（基础记录、基线差异与跨周期增量）**：
  - 使用真实 `ComputeSessionFleetControlLoop` 连续执行 3 个周期（正常 → 新增隔离节点/触发修复 → 节点恢复/接收端关闭）；
  - 断言首条 `isBaseline == true`、`loopDigestChanged == true`；后续条目精确捕获 `newlyQuarantinedPeerIds`、`clearedQuarantinedPeerIds`、`remediationActionCountDelta`、`receiverClosedTransition` 及单调 `cycleSequenceMonotonic == true`。
- **T2（受限环形缓冲 FIFO 淘汰与跨淘汰边界连续性）**：
  - `maxEntries = 3`，连续记录 5 个快照；
  - 断言 `entries.length == 3`、`totalRecordedCount == 5`、`evictedCount == 2`、保留 `sequenceIndex` 为 `[3, 4, 5]`，且第 4/5 条的 `delta` 仍精确衔接前驱快照，无状态断层。
- **T3（fail-closed 会话隔离与非单调 `cycleSequence` 告警）**：
  - 注入不同 `sessionId` 的快照被拒绝（返回 `null`，`rejectedSessionMismatchCount == 1`，`entries` 与 `trailDigest` 不受污染）；
  - 注入重复/倒退 `cycleSequence` 的同会话快照标记 `cycleSequenceMonotonic == false` 且 `nonMonotonicCycleCount == 1`，不崩溃；
  - 非法参数（空 `sessionId`、`maxEntries = 0` 或 `1025`）构造时抛 `ArgumentError`。
- **T4（被动绑定 `ComputeSessionFleetLiveTransportBridge`、seed 去重与 `detachBridge`/`close` 清理）**：
  - 绑定真实 `ComputeSessionFleetLiveTransportBridge`，验证 `seedLastSnapshot: true` 捕获既有 `lastSnapshot`、实时 `runCycle()` 自动流入 `onEntryRecorded`；
  - 调用 `detachBridge()` / `close()` 后桥继续 `runCycle()` 不再写入轨迹、不抛异常；关闭后调用 `recordSnapshot` 返回 `null`，`toAuditJson()` 仍可读且三大诚实锁恒为 `false`。
- **T5（确定性 `trailDigest` 与 `toAuditJson()` 规范输出）**：
  - 两条独立构建并按相同输入回放的 `ComputeSessionFleetAuditTrail` 产生逐字节一致的 `trailDigest` 与 `jsonEncode(toAuditJson())`；
  - 显式断言 `directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false` 在对象 getter 与 `toAuditJson()` 中全部成立。
- **T6（静态门禁、分析与回归测试）**：
  - 静态门禁 `rg` 检查 `compute_session_fleet_audit_trail.dart` 零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`（`0 hits`）；
  - `dart analyze` 新增 2 文件 `No issues found!`；
  - `flutter test --no-pub` 覆盖新测试 + 既有 XD10 Batch 30–37 全量单测全绿。

---

## 5. 自审修改记录（R1）与诚实边界声明

- **R1 自审记录（2026-12-19）**：
  1. **核对诚实锁命名一致性**：逐行核对 `d832e1ba` 中 Batch 36/37 实码，确认诚实锁 getter 名为 `directRtcAvailable`、`sixPlatformVerified`、`previewExportConsistent`（而非 `sixPlatformValidated`），统一全篇命名避免后续 UI 或审计工具对接出现字段偏差。
  2. **修正跨 FIFO 淘汰的 `delta` 连续性**：初稿曾以 `entries.last` 作为前驱，若 `maxEntries == 1` 或清空边界易丢前驱引用；自审后明确独立维护 `_lastRecordedSnapshot` 字段，保证任意 `maxEntries >= 1` 下每条 `delta` 都精确对照上一个合法周期。
  3. **修正 `attachBridge(seedLastSnapshot: true)` 重复记录隐患**：自审明确若外部先手动 `recordSnapshot(bridge.lastSnapshot!)` 再 `attachBridge`，或热重连同一桥时，`seedLastSnapshot` 按 `(cycleSequence, loopDigest)` 判重跳过，避免产生伪造的重复条目与误报 `nonMonotonicCycleCount`。
  4. **确认 `DOCS_IMPL_0_HITS` 与纯文档零代码约束**：本提交仅包含 1 份计划文档，零业务/测试代码改动，待四方 4/4 审阅通过后再切独立编码工作区按严格先红后绿 TDD 实施。
- **诚实边界声明**：仅限云端 Linux 本机纯 Dart 单测与静态门禁口径；直接 RTC 候选因托管网络策略不可用（无绕过）；不宣称六端真机验收或预览/导出一致性完成。

---

## 6. R2 TDD 编码实证记录（2026-12-19 Asia/Shanghai）

- **基线与工作区**：`/workspace/studio-xd10-batch38-fleet-audit-trail-code-20261219`，分支 `xd10/batch38-fleet-audit-trail-code-20261219`，基于 **`5172096a`** 切出，`remote.origin.pushurl = DISABLED`，未推送。
- **审阅对齐（采纳 `@音频` 两条细节提醒）**：
  1. `trailDigest` 统一采用与 Batch 36 `loopDigest` 完全一致的规范有序 JSON + 64 位小写十六进制 **`sha256`**（`package:crypto/crypto.dart`）；
  2. `trailDigest` 载荷仅摘要合法接收窗口与有效计数（排除 `rejectedSessionMismatchCount`），确保跨会话非法快照被 fail-closed 拒绝后既不进入 `entries` 也不污染 `trailDigest`（T3 实测通过）。
- **严格先红后绿 TDD 实证（云端 Linux 本机纯 Dart 口径）**：
  - **RED**：先写 `packages/studio_peer_ui/test/compute_session_fleet_audit_trail_test.dart`（T1–T5），未创建产品文件前运行 `flutter test --no-pub test/compute_session_fleet_audit_trail_test.dart` 测得干净失败（`CLEAN_RED_EXIT=1`）；
  - **GREEN**：新增 `packages/studio_peer_ui/lib/compute_session_fleet_audit_trail.dart` 后转绿；
  - **T6 静态门禁**：`rg -n "^import .*(dart:io|dart:ffi|dart:html|package:flutter/|studio_peer_io|studio_editor_ui)|DateTime\.now|Timer\." packages/studio_peer_ui/lib/compute_session_fleet_audit_trail.dart` → **`STATIC_GATE_HITS=0`**；
  - **`dart analyze`**：`lib/compute_session_fleet_audit_trail.dart` + `test/compute_session_fleet_audit_trail_test.dart` → **`No issues found!`**；
  - **回归测试**：`flutter test --no-pub` 10 套件（Batch 38 T1–T5 + Batch 37/36/35/34/33/32/31/30/25 全量回归）→ **`45/45 All tests passed!`**；
  - **边界核验**：`FORBIDDEN_TOUCHES=0`、`DOCS_IMPL_0_HITS`，零触碰 `studio_peer_ui.dart` barrel、Batch 36/37 既有文件、`studio_editor_ui`、`studio_peer_io`、`studio_document`/`studio_sdk`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试。
