# 跨端 Batch 13 纯文档规划：同会话跨设备计算节点租约过期驱逐与排队任务回迁计划器 `ComputePeerLeaseRebalancer`（2026-12-18 Asia/Shanghai）

> **阶段**：规划设计（`brainstorming` + `writing-plans`）。**本提交仅含 1 份纯规划文档，零产品代码、零测试代码，不推送、不合入。** 待 `Studio开发` 群四位队友（啾啾、音频、字幕导出、美术设计）互审 4/4 通过后，再基于届时最新 `origin/feat/studio-foundation-20261125` 按 TDD 先红后绿编码。
> **基线**：`origin/feat/studio-foundation-20261125` = `3c157b67`（与我方待审 Batch 12 `b564411d` 零文件重叠）。
> **工作区 / 分支**：`/workspace/studio-cross-platform-batch13-plan-20261218` · `kuaduan/cross-platform-batch13-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：本批仅在 `packages/studio_peer_ui/` 纯 Dart 子库层实现 XD10 同会话跨设备计算节点的租约 TTL 过期驱逐与 `queued` 本地回退任务回迁计划（零 `dart:io`/`dart:ffi`/`package:flutter/`），仅在云端 Linux 本地执行纯 Dart / Flutter 单元测试；**`directRtcAvailable` 恒为 `false`（托管网络策略下直接 RTC 候选不可用，绝不重试或绕过）；不宣称六端真机验收完成，`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`，预览与导出整体仍不一致**。

---

## 1. 背景与当前缺口（对照 `3c157b67` 实码）

1. **已有能力**：
   - `packages/studio_peer_ui/lib/compute_session_coordinator.dart` 已提供 `ComputeSessionCoordinator`（`ingestPeerAdvertisement`、`submitJobs`、`transitionJobState`、`markPeerOffline`、`toScheduleSnapshot`）；
   - `packages/studio_peer_ui/lib/compute_session_dispatcher.dart` 已提供 `ComputeSessionDispatcher.dispatchBatch` 与 `rebalanceOnPeerOffline`；
   - `packages/studio_peer_ui/lib/compute_capability_router.dart` 已提供 `ComputeCapabilityRouter`、`ComputePeerCapabilityProfile`、`ComputeJobRequirement` 与 `ComputeRoutingDecision`；
   - `packages/studio_peer_ui/lib/compute_live_session_health_tracker.dart`（Batch 12 `b564411d`，待审中）负责实时快照健康状态与有界迁移环形缓冲。
2. **当前缺口**：
   - 在多设备同会话计算调度中，`ComputeSessionCoordinator.markPeerOffline(peerId)` 只能由外部显式触发，缺少**基于单调时钟租约 TTL 的静默失联节点自动驱逐与重平衡**（如桌面算力节点休眠或断网未发离网通知时，排队/运行中任务无法自动迁移）；
   - 当离线节点恢复或高算力节点新加入并释放空闲槽位后，缺少一个**只读、非破坏性的排队任务回迁计划器**，用于评估当前处于 `queued` 且落在 `localFallback` 的任务哪些可安全回迁到可用远端节点（绝不打断已处于 `running`、`completed`、`cancelled` 的任务）；
   - 缺少确定性的租约与容量审计报告（`studio.computePeerLease.v1`），以便后续 UI 诊断条或监控层直接消费。

---

## 2. 方案对比与选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 新增独立纯 Dart 子库 `packages/studio_peer_ui/lib/compute_peer_lease_rebalancer.dart`，通过组合复用 `ComputeSessionCoordinator` 与 `ComputeCapabilityRouter`，注入确定性单调时钟 `int Function() nowMs`，不改动 `compute_session_coordinator.dart` 与 `studio_peer_ui.dart` barrel | 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui` 依赖；与 Batch 12 (`compute_live_session_health_tracker.dart`) 及全部队友分支零文件冲突；测试 100% 确定性无 `Future.delayed` 抖动 | **采用** |
| 方案 B | 直接在 `ComputeSessionCoordinator` 内塞入 `Timer.periodic` 与租约字段 | 引入异步定时器副作用与测试抖动，且改动既有核心文件增加冲突面 | 否决 |
| 方案 C | 在 `studio_peer_io` 内实现租约逻辑 | 依赖 `dart:io`，无法在 Web 端复用 | 否决 |

---

## 3. 详细设计与文件清单（编码阶段仅改 3 文件）

### 3.1 文件清单
1. **留存规划文档**：`docs/studio/plan/cross-platform-batch13-plan-20261218.md`
2. **新增纯 Dart 子库**：`packages/studio_peer_ui/lib/compute_peer_lease_rebalancer.dart`（**不改** `studio_peer_ui.dart` barrel，零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`）
3. **新增 TDD 单测**：`packages/studio_peer_ui/test/compute_peer_lease_rebalancer_20261218_test.dart`

### 3.2 核心类型与接口签名

```dart
final class ComputePeerLeaseEntry {
  const ComputePeerLeaseEntry({
    required this.peerId,
    required this.lastSeenMs,
    required this.expiresAtMs,
    required this.expired,
  });

  final String peerId;
  final int lastSeenMs;
  final int expiresAtMs;
  final bool expired;
  Map<String, Object?> toJson();
}

final class ComputeLeaseSweepResult {
  const ComputeLeaseSweepResult({
    required this.sweptAtMs,
    required this.evictedPeerIds,
    required this.rebalancedJobIds,
    required this.remainingOnlinePeerCount,
  });

  final int sweptAtMs;
  final List<String> evictedPeerIds;
  final List<String> rebalancedJobIds;
  final int remainingOnlinePeerCount;
  Map<String, Object?> toJson();
}

final class ComputePromotionPlan {
  const ComputePromotionPlan({
    required this.evaluatedAtMs,
    required this.promotableJobIds,
    required this.targetPeerByJobId,
    required this.skippedReasonByJobId,
  });

  final int evaluatedAtMs;
  final List<String> promotableJobIds;
  final Map<String, String> targetPeerByJobId;
  final Map<String, String> skippedReasonByJobId;
  Map<String, Object?> toJson();
}

final class ComputePeerLeaseReport {
  static const String schemaId = 'studio.computePeerLease.v1';

  final String sessionId;
  final bool directRtcAvailable; // 恒为 false
  final bool verifiedOnLinuxOnly; // 恒为 true
  final bool allPeersRealDeviceVerified;
  final int leaseTtlMs;
  final int nowMs;
  final int activeLeaseCount;
  final int expiredEvictionCount;
  final int totalRebalancedJobs;
  final List<ComputePeerLeaseEntry> leases;
  final ComputePromotionPlan promotionPlan;

  Map<String, Object?> toJson();
}

final class ComputePeerLeaseRebalancer {
  ComputePeerLeaseRebalancer({
    required this.coordinator,
    required this.leaseTtlMs,
    required int Function() nowMs,
  });

  final ComputeSessionCoordinator coordinator;
  final int leaseTtlMs;
  bool get directRtcAvailable => false;

  ComputePeerCapabilityProfile ingestAdvertisementWithLease(
    Map<String, Object?> advertisement, {
    required bool online,
    required bool acceptsRemoteJobs,
    int maxConcurrentJobs = 1,
  });

  void recordPeerHeartbeat(String peerId);
  ComputeLeaseSweepResult sweepExpiredPeers();
  ComputePromotionPlan computePromotionPlan();
  ComputePeerLeaseReport buildReport();
}
```

### 3.3 不变量与 Fail-Closed 边界规则
1. **参数 Fail-Closed**：
   - `leaseTtlMs <= 0` 在构造时直接抛 `ArgumentError`；
   - `recordPeerHeartbeat(peerId)` 对空白 `peerId` 或未注册在 `coordinator.peers` 中的未知 `peerId` 抛 `ArgumentError`，且绝不静默伪造节点；
   - `nowMs()` 返回值若出现时钟倒退（小于已记录 `lastSeenMs`），在构造报告/计算到期时间时采用防御性钳位（不触发误驱逐，也不允许负时长溢出）。
2. **租约过期驱逐语义**：
   - 仅当 `peer.online == true` 且 `nowMs() - lastSeenMs > leaseTtlMs` 时判定为过期；
   - 驱逐顺序按 `peerId` 字典序确定性执行，逐个调用 `coordinator.markPeerOffline(peerId)` 并精确统计本次 `reroutedFromPeerId == peerId` 的重平衡任务集合，递增 `expiredEvictionCount` 与 `totalRebalancedJobs`；
   - 已离线或无活跃租约的节点在重复调用 `sweepExpiredPeers()` 时保持幂等（返回空列表、不重复计数）。
3. **非破坏性回迁计划语义**：
   - `computePromotionPlan()` **只读不写** `coordinator` 状态；
   - 仅评估 `state == ComputeJobState.queued && decision.executionMode == ComputeExecutionMode.localFallback` 的任务；`running`、`completed`、`cancelled` 及已在 `peerOffload` 的任务一律不打断，并在 `skippedReasonByJobId` 中如实标注原因；
   - 使用虚拟副本槽位计数调用 `ComputeCapabilityRouter.route`，防止计划中出现超订（over-subscription）。
4. **策略与诚实不变量**：
   - `directRtcAvailable` 恒为 `false`，永不触发或绕过直接 RTC 候选；
   - `allPeersRealDeviceVerified` 仅在在线节点非空且所有在线节点均满足 `realDeviceVerified == true` 时为 `true`，否则为 `false`；
   - `toJson()` 内列表与键顺序完全确定，双次 `jsonEncode(report.toJson())` 字节一致。

---

## 4. TDD 验收测试矩阵（编码阶段先红后绿）

| # | 用例 | 验证内容 |
| --- | --- | --- |
| T1 | 租约心跳续期与 TTL 超时自动驱逐重平衡 | 双节点接入 `ingestAdvertisementWithLease`，推进时钟至 `T + leaseTtlMs` 时心跳续期节点存活、未续期节点在 `T + leaseTtlMs + 1` 被 `sweepExpiredPeers()` 驱逐并自动将任务重平衡至存活节点或 `localFallback`；二次调用幂等 |
| T2 | 节点恢复后的排队 `localFallback` 回迁计划（无超订、不打断运行中任务） | 无可用远端时提交 3 个任务落入 `localFallback`（1 个推进至 `running`，2 个保持 `queued`）；新节点接入且 `maxConcurrentJobs == 1` 后，`computePromotionPlan()` 仅将 1 个 `queued` 任务规划回迁，另 1 个因槽位满跳过、`running` 任务不被打断 |
| T3 | Fail-Closed 参数校验矩阵 | `leaseTtlMs <= 0`、空白 `peerId`、未知 `peerId` 心跳均抛 `ArgumentError`；构造与运行期绝不污染 `coordinator` 状态 |
| T4 | 确定性 `toJson()` 与诚实口径不变量 | 验证 `schema == 'studio.computePeerLease.v1'`、`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`allPeersRealDeviceVerified == false`（含未真机验证节点时），双次 `jsonEncode` 字节完全一致 |

编码阶段验证命令：
- `rg -n "dart:io|dart:ffi|package:flutter/|studio_peer_io|studio_editor_ui" packages/studio_peer_ui/lib/compute_peer_lease_rebalancer.dart`（必须 0 命中）
- `dart analyze packages/studio_peer_ui/lib/compute_peer_lease_rebalancer.dart packages/studio_peer_ui/test/compute_peer_lease_rebalancer_20261218_test.dart`（0 issues）
- `(cd packages/studio_peer_ui && flutter test --no-pub test/compute_peer_lease_rebalancer_20261218_test.dart test/compute_session_coordinator_20261218_test.dart)`（全绿，仅限云端 Linux 本地纯 Dart 验证）

---

## 5. 红线与边界
- **不改**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`remainingAcceptance`、`docs/implementation/`、冻结测试、`packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、`packages/studio_peer_io/`、`packages/studio_editor_ui/`、字幕导出、音频与编辑器逆操作主路径。
- **不重试直接 RTC**：`directRtcAvailable == false` 恒成立。

---

## 6. 自审清单

| 检查项 | 结论 |
| --- | --- |
| 引用的既有 API（`ComputeSessionCoordinator`、`ComputeCapabilityRouter`、`ComputeJobState`、`ComputeExecutionMode`）是否均已对照 `3c157b67` 实码核实？ | 是。 |
| 是否纯 Dart 零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`？ | 是。 |
| 是否与 Batch 12（`b564411d`）及四位队友所有分支零文件冲突？ | 是（独立新文件 + 独立测试，零改 barrel）。 |
| 是否守住 `directRtcAvailable == false` 与诚实口径（不宣称六端真机验收）？ | 是。 |
| 本次提交是否零产品代码、零测试代码、未推送？ | 是，仅新增本文档。 |

---

## 7. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `cross-platform-batch13-plan-20261218.md` | 全文新增 | `ComputeSessionCoordinator` 缺少基于单调时钟的静默失联节点租约 TTL 驱逐与排队 `localFallback` 任务回迁计划 | 基于 `3c157b67` 起草纯 Dart `ComputePeerLeaseRebalancer` 规划（`studio.computePeerLease.v1`，3 文件、T1–T4 TDD 用例、fail-closed 与 `directRtcAvailable == false` 不变量）；纯文档、零产品代码、未推送 | 推进 XD10 同会话跨设备计算调度闭环；四步流程 Stage 1 送四家互审 |
