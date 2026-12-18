# XD10 Batch 23 规划：同会话跨端计算节点心跳与分片租约看门狗（Compute Session Lease Watchdog）

> **日期**：2026-12-19（Asia/Shanghai，UTC+8）
> **负责助手**：跨端
> **规划基线**：`f01e55a6`（`origin/feat/studio-foundation-20261125`）
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch23-plan-20261219` · `kuaduan/cross-platform-batch23-plan-20261219`（`remote.origin.pushurl = DISABLED`，未推送）
> **提交性质**：纯文档规划（R1），零产品代码、零测试代码；待四家（啾啾、字幕导出、音频、美术设计）全票过审后再切独立编码工作区按先红后绿 TDD 落地。

---

## 1. 背景与目标

主线 `f01e55a6` 已具备：
- Batch 14：`ComputeWorkloadPartitionPlanner`（分片规划）
- Batch 15：`ComputeWorkloadChunkAssembler`（分片组装报告）
- Batch 18：`ComputeSessionPeerDrainPlanner`（显式/离线/不合资格节点摘除与在途分片疏散）

但在真实同会话跨端计算场景中，手机、平板或另一台桌面设备常发生**静默失联、切后台挂起或单分片卡死超时**，不会主动发送离线帧。现有 `ComputeSessionPeerDrainPlanner` 仅能识别显式传入的 `drainingPeerIds` 或已标为 `online: false` 的节点，缺少基于确定性单调时钟 `nowMs` 的**心跳超时 + 分片租约过期判定与自动联动疏散规划**。

Batch 23 在 `packages/studio_peer_ui/` 下新增纯 Dart Web-safe、完全无状态、确定性的 `ComputeSessionLeaseWatchdog`，由调用方传入单调时钟 `nowMs`（严禁调用 `DateTime.now()`）、心跳超时阈值 `heartbeatTimeoutMs`、分片租约上限 `chunkLeaseTtlMs` 以及各节点心跳与分片派发快照，自动判定健康/心跳失联/租约超时节点，并联动 `ComputeSessionPeerDrainPlanner.plan(...)` 生成可审计的疏散计划与确定性 `watchdogSha256`。

---

## 2. 方案对比

| 方案 | 设计要点 | 优点 | 缺点 / 结论 |
| --- | --- | --- | --- |
| **方案 A（推荐）**：在 `packages/studio_peer_ui/lib/` 新增纯 Dart Web-safe 子库 `compute_session_lease_watchdog.dart`，显式传入单调 `nowMs`，纯函数评估心跳与租约并联动既有 `ComputeSessionPeerDrainPlanner.plan(...)` | 零新依赖、零定时器、零平台 I/O、100% 确定性可复现，可直接被 Web/桌面/移动端及后续 `studio_editor_ui` 消费，且与 Batch 22 零冲突 | 边界清晰，Fail-Closed，可直接基于 `f01e55a6` 独立落地 | **采纳** |
| **方案 B**：引入 `dart:async` `Timer.periodic` 与 `DateTime.now()` 做后台轮询看门狗 | 看似自动化 | 破坏纯函数确定性，引入时钟漂移与测试抖动，且不利于 UI 快照回放 | 淘汰 |
| **方案 C**：直接改写 Batch 18 `ComputeSessionPeerDrainPlanner` 的构造与参数签名 | 少一个文件 | 破坏既有 Batch 18/21 契约与测试稳定性 | 淘汰 |

---

## 3. 详细设计与边界

### 3.1 文件与依赖边界（后续编码阶段）
- 仅新增 2 个 Dart 文件 + 更新本规划文档 R2：
  1. `packages/studio_peer_ui/lib/compute_session_lease_watchdog.dart`（纯 Dart Web-safe；静态扫描 `dart:io|dart:ffi|package:flutter/|studio_peer_io|studio_editor_ui` 必须 0 命中）
  2. `packages/studio_peer_ui/test/compute_session_lease_watchdog_20261219_test.dart`（先红后绿 TDD T1–T4）
- **不动 `packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel**，**零新增依赖**（仅复用 `dart:convert`、`package:crypto/crypto.dart` 及既有 `compute_capability_router.dart`、`compute_schedule_view_model.dart`、`compute_workload_partition_planner.dart`、`compute_workload_chunk_assembler.dart`、`compute_session_peer_drain_planner.dart`）。
- **零触碰**：`packages/studio_peer_io/`、`packages/studio_editor_ui/`、字幕导出、音频、编辑器命令逆操作、C++/`native/`、`schemas/project.schema.json`、SQLite `user_version = 9`、`docs/implementation/` 及冻结测试。

### 3.2 核心类型与 API
1. `ComputePeerHeartbeatSample`：`peerId`、`lastHeartbeatMs`（`>= 0`）。
2. `ComputeChunkLeaseSample`：`jobId`、`assignedPeerId`、`leasedAtMs`（`>= 0`）。
3. `ComputePeerLeaseHealth`（enum）：`healthy`、`staleHeartbeat`、`leaseExpired`、`staleAndLeaseExpired`。
4. `ComputePeerWatchdogVerdict`：`peerId`、`health`、`heartbeatAgeMs`、`expiredJobIds`（字典序）、`shouldEvacuate`、`toJson()`。
5. `ComputeSessionLeaseWatchdogReport`（`schemaId = 'studio.computeSessionLeaseWatchdogReport.v1'`）：
   - `sessionId`、`workloadId`、`nowMs`、`heartbeatTimeoutMs`、`chunkLeaseTtlMs`
   - `peerVerdicts`（按 `peerId` 字典序）
   - `evacuatedPeerIds`（按字典序）、`expiredLeaseJobIds`（按字典序）
   - `drainPlan`（联动 `ComputeSessionPeerDrainPlanner.plan(...)` 生成的疏散计划）
   - `watchdogSha256`（64 位小写十六进制 SHA-256）
   - **三项不可关闭诚实锁**：`directRtcAvailable => false`、`verifiedOnLinuxOnly => true`、`sixPlatformHardwareVerified => false`
   - `toJson()`
6. `ComputeSessionLeaseWatchdog.evaluate(...)`：
   - 入参：`partitionPlan`、`assemblyReport`、`peers`、`heartbeats`、`activeLeases`、`nowMs`、`heartbeatTimeoutMs`（`> 0`）、`chunkLeaseTtlMs`（`> 0`）、可选 `localRoleOverride`。
   - Fail-Closed 校验（全部抛 `ArgumentError`）：
     - `nowMs < 0`、`heartbeatTimeoutMs <= 0`、`chunkLeaseTtlMs <= 0`；
     - `heartbeats` 中 `peerId` 为空、重复、或 `lastHeartbeatMs < 0` / `lastHeartbeatMs > nowMs`（未来时钟倒挂）；
     - `activeLeases` 中 `jobId`/`assignedPeerId` 为空、重复 `jobId`、`leasedAtMs < 0` / `leasedAtMs > nowMs`、或 `jobId` 不属于 `partitionPlan`；
     - 透传 `ComputeSessionPeerDrainPlanner.plan(...)` 对 `partitionPlan`/`assemblyReport`/`peers` 一致性的严格校验。
   - 判定逻辑：
     - 仅对未完成（pending）分片检查 `nowMs - leasedAtMs > chunkLeaseTtlMs`（已完成分片忽略不重复疏散）；
     - 若某节点心跳缺失或 `nowMs - lastHeartbeatMs > heartbeatTimeoutMs`，标记 `staleHeartbeat`；若存在过期 pending 分片，标记 `leaseExpired`；二者兼有为 `staleAndLeaseExpired`；
     - 将所有 `shouldEvacuate == true` 的 `peerId` 作为 `drainingPeerIds` 传给 `ComputeSessionPeerDrainPlanner.plan(...)`，保证受影响 pending 分片严格按槽位预算疏散到健康 LGPL 节点或 `localFallback`。

---

## 4. TDD 验收矩阵（先红后绿）

- **T1（全健康零疏散 + 确定性 `watchdogSha256`）**：所有在线节点心跳在阈值内、pending 租约未过期，输出全 `healthy`、`evacuatedPeerIds` 为空、`drainPlan.evacuations` 为空，重复调用 `watchdogSha256` 一致，三项诚实锁恒真。
- **T2（心跳失联与分片租约过期联动疏散）**：构造 `peer-a` 心跳超时、`peer-b` 心跳正常但 pending 分片租约过期、`peer-c` 健康且有余量；验证各自判定为 `staleHeartbeat` / `leaseExpired` / `healthy`，且 `drainPlan` 仅疏散受影响 pending 分片并保留已完成分片。
- **T3（standalone 角色回退与已完成分片幂等忽略）**：`localRoleOverride: ComputeSessionRole.standalone` 时全部疏散走 `localFallback`；已完成分片即使其旧租约时间戳超过 `chunkLeaseTtlMs` 也不触发误判或重复疏散。
- **T4（Fail-Closed 参数矩阵）**：负时钟、非正阈值、未来时间戳（`lastHeartbeatMs > nowMs` / `leasedAtMs > nowMs`）、重复 `peerId` / `jobId`、未知 `jobId`、不匹配的 `partitionPlan`/`assemblyReport` 全部抛 `ArgumentError`。

---

## 5. 自审清单

- [x] 纯文档 1 文件，零产品代码、零测试代码，基线为最新主线 `f01e55a6`，`remote.origin.pushurl = DISABLED`；
- [x] 严格限定 `packages/studio_peer_ui/`，不动 `studio_peer_ui.dart` barrel，零新依赖，纯 Dart Web-safe；
- [x] 不触碰 `studio_peer_io`/`studio_editor_ui`/字幕/音频/C++/schema v9，与 Batch 22 零冲突；
- [x] 诚实口径：直接 RTC 仍不可用（不重试不绕过），仅云端 Linux 本地纯 Dart 验证，不宣称六端真机验收，`I-016～I-019` 维持 `planned`、`I-020` 维持 `partial`。

---

## 6. 修改记录

| 日期 | 轮次 | 涉及文档 / 章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | R1 | `docs/studio/plan/cross-platform-batch23-plan-20261219.md` 全文 | 无 | 基于最新主线 `f01e55a6` 起草 XD10 Batch 23（同会话跨端计算节点心跳与分片租约看门狗）纯文档规划，含方案对比、边界、TDD T1–T4 与自审清单 | 首次送审，提请四家互审 |

## R2 落地与实测记录（2026-12-19，基线 `33707d60`）
- 已基于最新主线 **`33707d60`** 在独立工作区 `/workspace/studio-cross-platform-batch23-20261219`（分支 `kuaduan/cross-platform-batch23-20261219`，`push=DISABLED`）按先红后绿 TDD 落地：
  - `packages/studio_peer_ui/lib/compute_session_lease_watchdog.dart`（纯 Dart Web-safe，零定时器与 `DateTime.now()`，显式单调时钟 `nowMs` 判定并联动既有 `ComputeSessionPeerDrainPlanner.planDrain(...)` 与 `ComputeChunkAssemblyState`）；
  - `packages/studio_peer_ui/test/compute_session_lease_watchdog_20261219_test.dart`（T1–T4 全绿）；
  - 不动 `studio_peer_ui.dart` barrel，零新依赖，静态边界扫描 `0` 命中。
