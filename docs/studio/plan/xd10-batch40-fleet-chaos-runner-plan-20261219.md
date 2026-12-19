# XD10 Batch 40 纯文档规划 R1：`ComputeSessionFleetChaosScenarioRunner`（纯 Dart Web 安全多节点同会话混沌演练编排器与可复现审计报告器，2026-12-19 Asia/Shanghai）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development and superpowers:verification-before-completion when implementing this plan after 4/4 peer approval.
> **状态**：R1 纯文档规划（零代码改动），基于主线 `8fa0d635`，提请 Studio开发 四方（啾啾 / 字幕导出 / 音频 / 美术设计）4/4 审阅。

**Goal:** 在 `packages/studio_peer_ui/` 新增纯 Dart Web 安全子库 `compute_session_fleet_chaos_scenario_runner.dart`，以纯数据声明方式（`ComputeSessionFleetChaosScenario` + `ComputeSessionFleetChaosStep`）编排 2–N 个同会话节点的 `ComputeSessionCoordinator` + `ComputeSessionFleetLiveTransportBridge`（Batch 37）+ `ComputeSessionFleetAuditTrail`（Batch 38）+ `ComputeSessionFleetWireMesh`（Batch 39），零 `Timer` 确定性执行故障注入、乱序冲刷、恢复收敛与控制周期，并在 `try/finally` 中安全释放全部内部资源，产出不可变、可 JSON 导出、带规范 64 位小写 SHA-256 `reportDigest` 与三大永久 `false` 诚实锁的 `ComputeSessionFleetChaosReport`。

**Architecture:** `ComputeSessionFleetChaosScenarioRunner.run(ComputeSessionFleetChaosScenario scenario)` 为无状态静态异步入口（调用结束后自动关闭内部创建的全部 `AuditTrail`、`WireMesh` 与 `Bridge`，不遗留任何后台订阅或全局状态）。每条步骤按枚举类型 `ComputeSessionFleetChaosStepKind` 顺序执行并显式 pump 确定性微任务，记录逐步骤执行结果（`ComputeSessionFleetChaosStepResult`），最终汇总每节点收发/拒绝计数与 `auditTrail.toAuditJson()`、`mesh.toSnapshotJson()`，计算规范有序 JSON + `sha256` 的 `reportDigest`。

**Tech Stack:** Dart SDK `^3.14.0`（`packages/studio_peer_ui`，纯 Dart Web 安全，仅依赖 `dart:async` / `dart:convert` / `package:crypto/crypto.dart` 与同包 Batch 37/38/39 既有子库）。

## Global Constraints
- 工作仅在云端 Linux 电脑与已授权仓库 `lious/Agent`（功能分支 `feat/studio-foundation-20261125`）之间进行，不读取、同步或改动用户 Mac 工程。
- 不自动推送、不合并 `main`、不 force-push、`remote.origin.pushurl = DISABLED`、不改 git 身份。
- 直接 RTC 候选因托管网络策略不可用，三大诚实锁永久为 `false`：`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`。
- 纯 Dart Web 安全静态门禁：新增源码文件零 `dart:io`、零 `dart:ffi`、零 `dart:html`、零 `package:flutter/`、零 `studio_peer_io`、零 `studio_editor_ui`、零 `DateTime.now`、零 `Timer.`。
- 严格不触碰边界：零触碰 `studio_peer_ui.dart` barrel、Batch 36/37/38/39 既有文件、`studio_editor_ui`、`studio_peer_io`、`studio_document`/`studio_sdk`、字幕导出、音频域、schema v9、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_0_HITS`）与任何冻结测试。
- 所有测试结果仅限云端 Linux 本机纯 Dart 单测口径，不宣称六端真机验收或预览/导出一致。

---

## 1. 背景与现状核验（基于 `8fa0d635` 实码）

1. **已合入能力**：
   - Batch 37（`ComputeSessionFleetLiveTransportBridge`）：提供单节点出站发布 `publishLocalDiagnostics(emittedAtMs: ...)`、入站接收与 `runCycle(evaluatedAtMs: ...)`；
   - Batch 38（`ComputeSessionFleetAuditTrail`）：提供受限 FIFO 审计轨迹、`attachBridge`、`toAuditJson()` 与 `trailDigest`；
   - Batch 39（`ComputeSessionFleetWireMesh`）：提供 N 节点自动扇出防自环路由与全双工隔离、有向不对称分区、受限暂存队列、逆序冲刷、`toSnapshotJson()` 与 `meshDigest`。
2. **现存缺口**：
   - 目前组合 3 批能力做多设备故障演练仍需在测试或调用方手写大量样板代码（逐个构建 coordinator / bridge / auditTrail / mesh、手动 pump 微任务、手动在结尾逆序 `close()`），且缺乏统一的声明式场景模型与可比对的全局演练报告摘要（`reportDigest`）。
   - 亟需一个纯 Dart Web 安全、无全局状态、确定性可复现的演练编排器，将多节点故障/恢复/乱序脚本固化为可序列化 JSON 数据与可审计报告，服务 Web/桌面/移动端测试、CI 回归与后续只读 UI 展示。

---

## 2. 方案对比与选型（Brainstorming）

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| :--- | :--- | :--- | :--- | :--- |
| **方案 A（选用）** | 在 `packages/studio_peer_ui/lib/` 新增独立文件 `compute_session_fleet_chaos_scenario_runner.dart`，提供 `ComputeSessionFleetChaosStepKind`、`ComputeSessionFleetChaosStep`、`ComputeSessionFleetChaosScenario`、`ComputeSessionFleetChaosPeerSummary`、`ComputeSessionFleetChaosStepResult`、`ComputeSessionFleetChaosReport` 与无状态编排器 `ComputeSessionFleetChaosScenarioRunner` | 零改动 Batch 36–39 既有文件与 barrel；纯 Dart Web 安全、零 `Timer`、100% 确定性；支持 JSON 序列化/反序列化（`toJson`/`fromJson`）与逐字节一致的 64 位 SHA-256 `reportDigest`；`try/finally` 自动清理全部内部资源零泄漏 | 编排步骤受限于声明式枚举集 | **选用**：契约清晰、可复用、天然对接 Batch 37/38/39 并为后续只读 UI/CLI 预留纯数据接口 |
| 方案 B | 在 `ComputeSessionFleetWireMesh` 类上直接新增 `runScenario(...)` 方法 | 少一个文件 | 违背单一职责，把 Coordinator/AuditTrail 创建耦合进纯路由网格并修改已合入的 Batch 39 | 否决 |
| 方案 C | 在 `test/` 中仅放内部测试 helper，不提供 `lib/` 公开纯数据模型 | 实现快 | 产品代码与上层 UI/CLI 无法复用声明式演练报告，无法提供稳定的 `schemaVersion` 与 `reportDigest` | 否决 |

---

## 3. 详细 API 与语义设计

### 3.1 新增文件清单（仅新增 2 份代码/测试文件 + 1 份计划文档）
- **新增源码**：`packages/studio_peer_ui/lib/compute_session_fleet_chaos_scenario_runner.dart`
- **新增单测**：`packages/studio_peer_ui/test/compute_session_fleet_chaos_scenario_runner_test.dart`
- **计划文档**：`docs/studio/plan/xd10-batch40-fleet-chaos-runner-plan-20261219.md`（编码完成后追加 R2 TDD 实证）

### 3.2 公开类型与契约

1. **`ComputeSessionFleetChaosStepKind`（枚举）**：
   - `publishDiagnostics`（需要 `peerId`、`atMs >= 0`）
   - `runControlCycle`（需要 `peerId`、`atMs >= 0`）
   - `isolatePeer`（需要 `peerId`）
   - `restorePeer`（需要 `peerId`）
   - `partitionRoute`（需要 `fromPeerId`、`toPeerId`，两者不等）
   - `healRoute`（需要 `fromPeerId`、`toPeerId`，两者不等）
   - `setRouteHoldQueue`（需要 `fromPeerId`、`toPeerId`、`hold`）
   - `flushHeldRoute`（需要 `fromPeerId`、`toPeerId`，可选 `reverseOrder` 默认 `false`）
   - `dropHeldRoute`（需要 `fromPeerId`、`toPeerId`）
   - `detachPeer`（需要 `peerId`）

2. **`ComputeSessionFleetChaosStep`（不可变值对象，支持 `toJson()` / `fromJson()`）**：
   - 字段：`kind`、`peerId`（可选）、`fromPeerId`（可选）、`toPeerId`（可选）、`atMs`（可选）、`hold`（可选）、`reverseOrder`（默认 `false`）；
   - 构造时按 `kind` 严格校验必填字段与非空/非负约束，缺参或非法参数 fail-closed 抛 `ArgumentError`。

3. **`ComputeSessionFleetChaosScenario`（不可变场景定义，支持 `toJson()` / `fromJson()`）**：
   - 常量：`static const int schemaVersion = 1;`
   - 字段：`scenarioId`（非空）、`sessionId`（非空）、`peerIds`（至少 2 个去重非空节点 ID，保留排序/唯一校验，重复或少于 2 个抛 `ArgumentError`）、`steps`（不可变列表）、`maxHeldPerRoute`（默认 `ComputeSessionFleetWireMesh.defaultMaxHeldPerRoute`，`>= 1`）、`maxAuditEntriesPerPeer`（默认 `ComputeSessionFleetAuditTrail.defaultMaxEntries`，`>= 1`）；
   - 构造时额外校验：每个步骤引用的 `peerId` / `fromPeerId` / `toPeerId` 均必须属于 `peerIds`，否则 fail-closed 抛 `ArgumentError`（杜绝运行中途才发现未知节点）。

4. **`ComputeSessionFleetChaosStepResult`（逐步骤输出）**：
   - 字段：`stepIndex`、`kind`、`succeeded`、`affectedCount`（例如 `flushHeldRoute` 投递帧数、`dropHeldRoute` 丢弃帧数、`publishDiagnostics`/`runControlCycle` 成功计 1，其余布尔/控制步骤计 1 或 0）、`note`（固定简短枚举式状态描述）。

5. **`ComputeSessionFleetChaosPeerSummary`（单节点终态汇总）**：
   - 字段：`peerId`、`acceptedInboundFrameCount`、`rejectedInboundFrameCount`、`auditTotalRecordedCount`、`auditEvictedCount`、`auditTrailDigest`、`auditJson`（`auditTrail.toAuditJson()` 快照）。

6. **`ComputeSessionFleetChaosReport`（不可变总报告，支持 `toJson()`）**：
   - 常量：`static const int schemaVersion = 1;`
   - 字段：`scenarioId`、`sessionId`、`peerIds`（排序不可变列表）、`stepResults`（不可变列表）、`peerSummaries`（按 `peerId` 排序的不可变列表）、`meshSnapshot`（`mesh.toSnapshotJson()`，在关闭前采集以反映真实终态拓扑与计数，并补充 `meshClosedAfterRun: true` 标记资源已回收）、`reportDigest`（规范有序 JSON + 64 位小写 `sha256`）；
   - 三大永久诚实锁：`bool get directRtcAvailable => false;`、`bool get sixPlatformVerified => false;`、`bool get previewExportConsistent => false;`。

7. **`ComputeSessionFleetChaosScenarioRunner`（无状态编排器）**：
   - `static Future<ComputeSessionFleetChaosReport> run(ComputeSessionFleetChaosScenario scenario)`：
     - 为每个 `peerId` 创建同会话 `ComputeSessionCoordinator` + `ComputeSessionFleetLiveTransportBridge` + `ComputeSessionFleetAuditTrail`（调用 `auditTrail.attachBridge(bridge)`）并挂载至 `ComputeSessionFleetWireMesh`；
     - 在 `try` 中按序执行每一步并显式 pump 确定性微任务，采集 `meshSnapshot` 与各节点 `PeerSummary`；
     - 在 `finally` 中严格逆序关闭全部 `AuditTrail`、`WireMesh` 与 `Bridge`，确保即使遇异常也不泄漏任何流订阅或控制器；
     - 返回不可变 `ComputeSessionFleetChaosReport`。

---

## 4. 严格先红后绿 TDD 矩阵（云端 Linux 本机口径）

- **T1（3 节点全链路混沌演练：隔离 + 不对称分区 + 逆序乱序冲刷 + 恢复收敛）**：
  - 声明 3 节点（`node-a` / `node-b` / `node-c`）完整演练场景：发布基线帧 → 隔离 `node-c` → 恢复 `node-c` → 单向分区 `node-a -> node-b` → `node-a -> node-b` 开启暂存并连续发 3 帧 → `flushHeldRoute(..., reverseOrder: true)` → `runControlCycle`；
  - 验证 `meshSnapshot` 中 `droppedByPartitionCount`、`reorderedFlushCount == 3`、`node-b` 触发乱序拒绝（`rejectedInboundFrameCount >= 2`）、各节点 `auditTotalRecordedCount >= 1`、`auditTrailDigest` 为 64 位小写十六进制、三大诚实锁恒 `false`。
- **T2（JSON 往返序列化与跨运行逐字节确定性 `reportDigest`）**：
  - 将 `ComputeSessionFleetChaosScenario` 经 `jsonEncode(scenario.toJson())` → `ComputeSessionFleetChaosScenario.fromJson(jsonDecode(...))` 往返重建；
  - 分别运行原场景与反序列化场景，验证两次产出的 `report.reportDigest`（匹配 `^[0-9a-f]{64}$`）与 `jsonEncode(report.toJson())` 逐字节完全一致。
- **T3（严格 fail-closed 构造与反序列化校验）**：
  - 拒绝空 `scenarioId`/`sessionId`、少于 2 个节点、重复 `peerId`、步骤引用未注册节点、`fromPeerId == toPeerId`、负 `atMs`、`maxHeldPerRoute <= 0`、`maxAuditEntriesPerPeer <= 0` 以及 `fromJson` 中的未知 `kind` 或缺失字段（均抛 `ArgumentError`）。
- **T4（`detachPeer`、`dropHeldRoute` 与 `try/finally` 资源回收语义）**：
  - 演练包含 `setRouteHoldQueue` + `dropHeldRoute`（验证 `affectedCount` 精确返回丢弃数）以及 `detachPeer('node-c')` 后向剩余节点发帧，验证 `node-c` 停止接收且报告 `meshSnapshot['attachedPeerIds']` 不再包含 `node-c`，`report.toJson()['meshClosedAfterRun'] == true`。
- **T5（静态门禁、`dart analyze` 与 XD10 全量回归）**：
  - 静态门禁 `rg` 检查 `compute_session_fleet_chaos_scenario_runner.dart` 零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`（`0 hits`）；
  - `dart analyze` 新增 2 文件 `No issues found!`；
  - `flutter test --no-pub test/compute_session*test.dart` 全量回归全绿。

---

## 5. 自审修改记录（R1）与诚实边界声明

- **R1 自审记录（2026-12-19）**：
  1. **核对 Batch 37/38/39 实码接口**：逐一核对 `8fa0d635` 中 `publishLocalDiagnostics(emittedAtMs: ...)`、`runCycle(evaluatedAtMs: ...)`、`attachBridge(...)`、`toAuditJson()`、`trailDigest`、`toSnapshotJson()`、`meshDigest`、`flushHeldRoute(..., reverseOrder: ...)`、`dropHeldRoute(...)`、`detachPeer(...)` 签名，全部对齐零臆造。
  2. **修正 `meshSnapshot` 采集时机**：初稿若在 `finally` 关闭 `mesh` 之后才取 `mesh.toSnapshotJson()`，会导致 `attachedPeerIds` 被清空、`isClosed` 恒为 `true` 而丢失演练终态拓扑信息；自审后改为在 `try` 尾部（所有步骤执行完毕、关闭前）采集 `meshSnapshot` 与 `peerSummaries`，再于 `finally` 释放资源并在报告显式记录 `meshClosedAfterRun: true`，兼顾终态可观测性与零资源泄漏。
  3. **前置未知节点校验**：将步骤中 `peerId`/`fromPeerId`/`toPeerId` 是否属于 `peerIds` 的校验提前至 `ComputeSessionFleetChaosScenario` 构造期 fail-closed，避免演练执行到一半才报错。
  4. **确认 `DOCS_IMPL_0_HITS` 与纯文档零代码约束**：本提交仅包含 1 份计划文档，零代码改动，待四方 4/4 审阅通过后再切独立编码工作区按严格先红后绿 TDD 实施。
- **诚实边界声明**：仅限云端 Linux 本机纯 Dart 单测与静态门禁口径；直接 RTC 候选因托管网络策略不可用（无绕过）；不宣称六端真机验收或预览/导出一致性完成。

---

## 6. R2 严格先红后绿 TDD 实证记录（2026-12-19 Asia/Shanghai，仅限云端 Linux 本机口径）

- **独立工作区与分支**：
  - 工作区：`/workspace/studio-xd10-batch40-fleet-chaos-runner-code-20261219`
  - 分支：`xd10/batch40-fleet-chaos-runner-code-20261219`（基于最新主线 `8fa0d635`，`remote.origin.pushurl=DISABLED`，未推送）
- **先红后绿实证**：
  - **RED**：先落盘 `packages/studio_peer_ui/test/compute_session_fleet_chaos_scenario_runner_test.dart`（T1–T4），运行 `flutter test --no-pub test/compute_session_fleet_chaos_scenario_runner_test.dart` 报缺失 `lib/compute_session_fleet_chaos_scenario_runner.dart` 与未定义符号失败（`CLEAN_RED_EXIT=1`）；
  - **GREEN**：实现纯 Dart Web 安全子库 `packages/studio_peer_ui/lib/compute_session_fleet_chaos_scenario_runner.dart`（无 `Timer.` / `DateTime.now`，`Future<void>.microtask` 确定性微任务泵、`try` 尾部关闭前采集 `meshSnapshot` / `peerSummaries` + `finally` 逆序释放全部 `AuditTrail` / `WireMesh` / `Bridge`、规范有序 JSON + 64 位小写 SHA-256 `reportDigest`、三大永久 `false` 诚实锁）。
- **门禁与全量回归实测**：
  - **静态门禁**（`rg` 检查零 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/` / `studio_peer_io` / `studio_editor_ui` / `DateTime.now` / `Timer.`）→ **`STATIC_GATE_HITS=0`**；
  - **边界核验**（仅新增 2 份 `.dart` 文件 + 1 份计划文档，零触碰 `studio_peer_ui.dart` barrel、Batch 36–39 既有文件、`studio_editor_ui`、`studio_peer_io`、`studio_document`/`studio_sdk`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试）→ **`FORBIDDEN_TOUCHES=0`** / **`DOCS_IMPL_HITS=0`**；
  - **`dart analyze`**（新增 2 份 `.dart` 文件）→ **`No issues found!`**；
  - **Batch 40 单测**（T1–T4）→ **`4/4 All tests passed!`**；
  - **XD10 全量回归**（`flutter test --no-pub test/compute_session*test.dart`）→ **`95/95 All tests passed!`**。
- **诚实口径**：以上验证仅限云端 Linux 本机纯 Dart 单测与静态门禁，不宣称六端真机验收、直接 RTC 可用或预览/导出一致。
