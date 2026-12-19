# XD10 Batch 35: ComputeSessionFleetRemediationCoordinatorBridge（纯文档规划）

> **状态**：纯文档规划（基线 `cd8e5579`，`feat/studio-foundation-20261125`；齐 4/4 ✅ 审阅通过前零代码、不推送）。  
> **流程**：`brainstorming`（方案对比与边界收敛）→ `writing-plans`（细粒度 TDD 实施计划）→ 自审收敛（R1）→ 四方审阅 4/4 ✅ → `test-driven-development` 严格 RED → GREEN 编码 → `verification-before-completion` 云端 Linux 独立复测。

**Goal:** 在 `packages/studio_peer_ui/` 新增纯 Dart Web 安全子库 `ComputeSessionFleetRemediationCoordinatorBridge`，将 Batch 34 `ComputeSessionFleetRemediationExecutionReport` 的隔离/驱逐/重建结论确定性地桥接到同会话调度器 `ComputeSessionCoordinator`（下线故障节点、重平衡在途任务、输出 SHA-256 防篡改同步报告），并提供 fail-closed 的隔离节点再准入拦截（`ingestPeerAdvertisementGuarded`），彻底打通“跨端诊断 → 处置执行 → 同会话计算调度”闭环。

**Architecture:** 独立只读输入 + 显式依赖注入的纯 Dart 桥接类（零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`），复用现有 `ComputeSessionCoordinator.markPeerOffline` 与 `ComputeSessionCoordinator.ingestPeerAdvertisement`，零改动已有 `compute_session_coordinator.dart`、`compute_session_diagnostics_fleet_remediation_executor.dart` 及 `studio_peer_ui.dart` barrel。

**Tech Stack:** Dart / `package:crypto`（SHA-256 规范化 JSON 摘要）/ `flutter test --no-pub`（云端 Linux 本机验证）。

---

## 1. 背景与当前缺口

截至 `cd8e5579`，XD10 跨端诊断与处置链已形成完整上游闭环：
- Batch 31：`ComputeSessionDiagnosticsRemoteReceiver`（防重放、违规/陈旧追踪、`evictSender`、`receiverClosed`）
- Batch 32：`ComputeSessionDiagnosticsFleetAggregator`（`ComputeSessionFleetDiagnosticsSummary` + `summaryDigest`）
- Batch 33：`ComputeSessionDiagnosticsFleetRemediationPlanner`（`ComputeSessionFleetRemediationPlan` + `planDigest`）
- Batch 34：`ComputeSessionDiagnosticsFleetRemediationExecutor`（`ComputeSessionFleetRemediationExecutionReport` + `quarantinedPeerIds` + `releaseQuarantine` + `reportDigest`）

但下游与同会话计算调度器 `ComputeSessionCoordinator` 之间仍存在两处关键断层：
1. **处置结果未联动调度器**：Batch 34 将违规/陈旧节点加入 `quarantinedPeerIds` 或从 receiver 驱逐后，`ComputeSessionCoordinator` 仍视其 `online == true`，在途 `queued`/`running` 计算任务不会自动重平衡到健康对端或安全回退本地（`localFallback`）。
2. **隔离节点缺少 fail-closed 再准入护栏**：若处于隔离中的节点再次广播 `studio.hwCodecCapability.v1`，直接调用 `coordinator.ingestPeerAdvertisement(..., online: true)` 会绕过 `executor.quarantinedPeerIds` 重新上线。

---

## 2. 方案对比（Brainstorming）

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
|---|---|---|---|---|
| **方案 A（推荐）** | 新增独立纯 Dart 子库 `packages/studio_peer_ui/lib/compute_session_fleet_remediation_coordinator_bridge.dart`，提供 `applyExecutionReport` 与 `ingestPeerAdvertisementGuarded` | 零侵入既有 Batch 34 与 `ComputeSessionCoordinator`；职责单一、易于审计与独立单测；天然支持端到端串联（Aggregator → Planner → Executor → Bridge → Coordinator） | 调用方需显式经由 Bridge 接入执行报告与受保护的能力广播 | **采用** |
| **方案 B** | 在 `ComputeSessionCoordinator` 内直接持有 `ComputeSessionDiagnosticsFleetRemediationExecutor` | 调用点少一个对象 | 反向耦合核心调度器与诊断处置栈，扩大既有 Coordinator 测试回归面 | 放弃 |
| **方案 C** | 在 `ComputeSessionDiagnosticsFleetRemediationExecutor.execute` 中增加可选 `ComputeSessionCoordinator` 参数 | 执行与调度合为一次调用 | 改动刚入库 `cd8e5579` 的 Batch 34；混淆接收器层处置与作业层调度边界，报告摘要不再独立 | 放弃 |

---

## 3. Global Constraints（不可突破边界）

1. **纯 Dart Web 安全（T5 静态门禁零命中）**：新增 `.dart` 文件零 `dart:io`、零 `dart:ffi`、零 `package:flutter/`、零 `studio_peer_io`、零 `studio_editor_ui`、零 `DateTime.now`、零 `Timer.`。
2. **永久诚实锁**：`ComputeSessionFleetCoordinatorSyncReport.directRtcAvailable` 硬锁 `false`（托管网络策略下直接 RTC 候选不可用，不重试、不绕过）；仅限云端 Linux 本机验证口径，不宣称六端/真机完成，`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`，预览与导出整体仍不一致。
3. **零越界**：零改动 `studio_peer_ui.dart` barrel、`studio_editor_ui.dart` barrel、既有 `compute_session_coordinator.dart` / `compute_session_diagnostics_fleet_remediation_executor.dart`、`packages/studio_editor_ui/`（与 @美术设计 UI Batch 36 零冲突）、`packages/studio_document/` / `packages/studio_sdk/`（与 @啾啾 PEC G37/G38 零冲突）、字幕导出/烧录、音频域、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试。
4. **Git 边界**：独立工作区 + 独立分支、`remote.origin.pushurl = DISABLED`、不推送、不合入 `main`、不 force-push。

---

## 4. 数据契约与核心不变量

### 4.1 枚举与不可变值对象

1. `enum ComputeCoordinatorSyncOutcome`
   - `markedOfflineAndRebalanced`：目标节点在 `coordinator` 中在线或持有在途任务，已调用 `markPeerOffline` 并发生任务重平衡（含转派健康对端或回退本地）。
   - `markedOfflineNoActiveJobs`：目标节点在 `coordinator` 中在线且无在途任务，已标记离线。
   - `alreadyOffline`：目标节点在 `coordinator` 中已处于 `online == false` 且无在途任务，幂等跳过。
   - `peerNotInCoordinator`：目标节点未注册在 `coordinator.peers` 中，诚实记录、零伪造节点。

2. `enum ComputeCoordinatorOfflineTrigger`
   - `quarantined`：来自 `report.quarantinedPeerIds`（含同时在 `records` 中触发驱逐的去重归并情形，优先标为 `quarantined`）。
   - `evictedStale`：仅来自 `report.records` 中 `actionKind == evictStalePeer && outcome == applied && evictedFromReceiver == true`。

3. `final class ComputeCoordinatorPeerSyncRecord`
   - 字段：`peerId`、`trigger`（`ComputeCoordinatorOfflineTrigger`）、`outcome`（`ComputeCoordinatorSyncOutcome`）、`rebalancedJobIds`（不可变有序列表，转派至其他 `peerOffload` 节点的非终态作业 ID）、`fallbackToLocalJobIds`（不可变有序列表，回退至 `ComputeExecutionMode.localFallback` 的非终态作业 ID）。
   - `toJson()`：完整规范化键值输出。

4. `final class ComputeSessionFleetCoordinatorSyncReport`
   - `static const String schemaId = 'studio.computeSessionFleetCoordinatorSyncReport.v1';`
   - 字段：`schemaVersion`、`sessionId`、`sourceReportDigest`、`sourcePlanDigest`、`sourceSummaryDigest`、`appliedAtMs`、`bool get directRtcAvailable => false`、`sessionRebuildRequired`（`report.requiresRebuildCount > 0`）、`offlinedPeerCount`、`alreadyOfflinePeerCount`、`unknownPeerCount`、`totalRebalancedJobCount`、`totalLocalFallbackJobCount`、`activeQuarantinedPeerIds`（按字典序排序、不可变）、`records`（按 `peerId` 字典序排序、不可变）、`syncDigest`（规范化 JSON 体部的 SHA-256 十六进制摘要）。
   - 严格诚实：`sessionRebuildRequired == true` 时绝不静默清空或重置 `coordinator` 的 live 会话状态，仅诚实暴露 `sessionRebuildRequired: true` 并按确定性规则同步隔离/驱逐节点。

5. `final class ComputeGuardedAdvertisementResult`
   - 字段：`admitted`（`bool`）、`blockedByQuarantine`（`bool`）、`peerId`（`String`）、`profile`（`ComputePeerCapabilityProfile?`，被拦截时为 `null`）、`reasonCode`（`'admitted'` 或 `'peer_quarantined_fail_closed'`）。
   - `toJson()`：完整规范化键值输出。

### 4.2 桥接器方法契约（`ComputeSessionFleetRemediationCoordinatorBridge`）

1. `static ComputeSessionFleetCoordinatorSyncReport applyExecutionReport({required ComputeSessionFleetRemediationExecutionReport report, required ComputeSessionCoordinator coordinator, required int appliedAtMs})`
   - **前置校验（零副作用 fail-closed）**：
     - `appliedAtMs < 0` → 抛 `ArgumentError`。
     - `report.sessionId != coordinator.sessionId` → 抛 `ArgumentError`，`coordinator` 零改动。
   - **确定性目标收集与去重**：
     - 先收集 `report.quarantinedPeerIds`（去空白、标记 trigger=`quarantined`）；
     - 再扫描 `report.records`，将 `outcome == ComputeRemediationActionOutcome.applied && evictedFromReceiver == true && targetPeerId != null` 的节点补入（若已在 `quarantined` 集合则保留 `quarantined`，避免同一节点二次处理；否则若 `actionKind == evictStalePeer` 标为 `evictedStale`，其余标为 `quarantined`）；
     - 目标 `peerId` 按字典序升序处理，保证同输入恒同输出与恒同 `syncDigest`。
   - **单节点同步**：
     - 不在 `coordinator.peers` → `peerNotInCoordinator`。
     - 在 `coordinator.peers`，检查该节点当前 `online` 状态与分配给它的非终态作业（`state != completed && state != cancelled && decision.selectedPeerId == peerId`）：
       - 若 `!peer.online && assignedActiveJobIds.isEmpty` → `alreadyOffline`。
       - 否则调用 `coordinator.markPeerOffline(peerId)`；对照 `assignedActiveJobIds` 统计 `rebalancedJobIds`（新 `decision.executionMode == ComputeExecutionMode.peerOffload` 且 `selectedPeerId != peerId`）与 `fallbackToLocalJobIds`（新 `decision.executionMode == ComputeExecutionMode.localFallback`），均按字典序排序；有任一列表非空则 `markedOfflineAndRebalanced`，否则 `markedOfflineNoActiveJobs`。
   - **计数与摘要**：严格累加各计数器，对 `_canonicalBodyJson()`（含 `directRtcAvailable: false`）做 `utf8.encode` → `crypto.sha256` 生成 `syncDigest`。

2. `static ComputeGuardedAdvertisementResult ingestPeerAdvertisementGuarded({required ComputeSessionCoordinator coordinator, required ComputeSessionDiagnosticsFleetRemediationExecutor executor, required Map<String, Object?> advertisement, required bool online, required bool acceptsRemoteJobs, int maxConcurrentJobs = 1})`
   - 通过 `ComputePeerCapabilityProfile.fromCapabilityAdvertisement` 复用与 `ComputeSessionCoordinator` 完全一致的广播校验提取 `peerId`。
   - 若 `online == true && executor.quarantinedPeerIds.contains(peerId)`：**fail-closed 拒绝上线**，`coordinator` 零改动，返回 `admitted: false, blockedByQuarantine: true, profile: null, reasonCode: 'peer_quarantined_fail_closed'`。
   - 若 `online == false`（离线通告）或节点未隔离（含显式调用 `executor.releaseQuarantine(peerId)` 后）：委托 `coordinator.ingestPeerAdvertisement(...)`，返回 `admitted: true, blockedByQuarantine: false, profile: updated, reasonCode: 'admitted'`。

---

## 5. 文件清单与细粒度 TDD 实施计划

### 预计新增/修改文件（总计 3 文件，零改动既有库代码）
- **Create**: `packages/studio_peer_ui/lib/compute_session_fleet_remediation_coordinator_bridge.dart`
- **Create**: `packages/studio_peer_ui/test/compute_session_fleet_remediation_coordinator_bridge_20261219_test.dart`
- **Update**: `docs/studio/plan/xd10-batch35-fleet-remediation-coordinator-bridge-plan-20261219.md`（编码完成后追加 R2 实测证据）

### Task 1（RED）：先写失败测试（T1–T4）
- **T1（端到端闭环：隔离 + 陈旧驱逐 → 下线重平衡 & 本地回退 & 终态保留）**：
  - 构造完整链条：`ComputeSessionDiagnosticsRemoteReceiver` → `FleetAggregator` → `RemediationPlanner` → `RemediationExecutor(allowAutoEvictStale: true)` → `Bridge.applyExecutionReport(..., coordinator)`；
  - 验证违规隔离节点上的 `running`/`queued` 任务重平衡到健康在线节点，仅剩无可用健康节点时安全回退 `localFallback`，已 `completed`/`cancelled` 任务历史保持原样，计数器与 `syncDigest` 确定性可复现，`directRtcAvailable == false`。
- **T2（幂等、未知节点、去重与 `sessionRebuildRequired` 诚实透出）**：
  - 重复执行 `applyExecutionReport` → 目标节点转为 `alreadyOffline` 且作业不再变动；
  - 不在 `coordinator.peers` 中的隔离节点 → `peerNotInCoordinator`，不伪造 peer；
  - 同一节点同时在 `quarantinedPeerIds` 与 `records` 中出现 → 只产生 1 条 `quarantined` 记录；
  - `receiver.close()` 触发 `rebuildReceiver` 后 → `sessionRebuildRequired == true`，且 `coordinator` 既有健康节点/作业不被静默清空。
- **T3（fail-closed 隔离再准入拦截与显式解封恢复）**：
  - 违规节点被 `executor` 隔离后，通过 `ingestPeerAdvertisementGuarded(..., online: true)` 尝试重新上线 → 被拒绝（`admitted == false, blockedByQuarantine == true, reasonCode == 'peer_quarantined_fail_closed'`），`coordinator.peers` 中该节点维持 `online == false`；
  - 同一隔离节点的 `online: false` 离线通告允许透传；
  - 显式调用 `executor.releaseQuarantine(peerId)` 后再调用 `ingestPeerAdvertisementGuarded(..., online: true)` → 成功恢复上线（`admitted == true, blockedByQuarantine == false`）并可重新承接新作业。
- **T4（跨会话/负时间戳零副作用防线 + `syncDigest` 确定性）**：
  - `report.sessionId != coordinator.sessionId` 与 `appliedAtMs < 0` 均抛 `ArgumentError` 且 `coordinator.peers`/`jobs` 零变动；
  - 同输入二次计算 `syncDigest` 完全一致，修改 `appliedAtMs` 后 `syncDigest` 变化。
- 运行 `flutter test --no-pub test/compute_session_fleet_remediation_coordinator_bridge_20261219_test.dart`，确认 **RED（退出码非 0）**。

### Task 2（GREEN）：实现 `ComputeSessionFleetRemediationCoordinatorBridge`
- 实现 `compute_session_fleet_remediation_coordinator_bridge.dart`，严格满足第 3 节 Global Constraints 与第 4 节契约。
- 运行 `flutter test --no-pub test/compute_session_fleet_remediation_coordinator_bridge_20261219_test.dart`，确认 **GREEN**。

### Task 3（T5 静态门禁 + 分析 + 全量关联回归）
- T5 静态门禁 `rg` 校验 `compute_session_fleet_remediation_coordinator_bridge.dart` 对 `dart:io|dart:ffi|package:flutter/|studio_peer_io|studio_editor_ui|DateTime\.now|Timer\.` **零命中（`T5_ZERO_HITS`）**；
- `dart analyze` 新增 2 个 `.dart` 文件 **0 issues**；
- `flutter test --no-pub` 跑通 Batch 35 + Batch 34/33/32/31/30/29 + `compute_session_coordinator` 关联套件全绿；
- 如运行 `flutter pub get --offline` 触发 `apps/studio_demo/analysis_options.yaml` 变更，立即 `git checkout -- apps/studio_demo/analysis_options.yaml` 还原。

---

## 6. 自审清单与 R1 修正记录

- **占位符扫描**：无 `TBD`/`TODO` 或模糊边界。
- **接口一致性核验（已对照 `cd8e5579` 源码）**：
  - `ComputeSessionCoordinator.markPeerOffline(String peerId)`、`ingestPeerAdvertisement(...)`、`peers`、`jobs`、`sessionId`；
  - `ComputeExecutionMode.peerOffload` / `ComputeExecutionMode.localFallback`（`compute_schedule_view_model.dart:11`）；
  - `ComputeSessionFleetRemediationExecutionReport` 字段：`sessionId`、`sourcePlanDigest`、`sourceSummaryDigest`、`reportDigest`、`requiresRebuildCount`、`quarantinedPeerIds`、`records`、`directRtcAvailable`；
  - `ComputeSessionDiagnosticsFleetRemediationExecutor` 字段：`quarantinedPeerIds`、`releaseQuarantine(String peerId)`。
- **R1 自审修正**：
  1. 补充了 `online == false` 离线广播在 `ingestPeerAdvertisementGuarded` 中的显式放行规则（仅拦截 `online == true` 的隔离节点重新上线，避免误拦合法离线同步）；
  2. 明确了同一节点同时出现在 `quarantinedPeerIds` 与 `records` 时的去重与 `trigger` 优先级（`quarantined` 优先于 `evictedStale`），避免双重计数与重复 `markPeerOffline` 调用；
  3. 明确了 `sessionRebuildRequired == true` 时绝不静默重置 `coordinator`，保持诚实与无隐藏破坏性副作用。

## 11. R2 编码与测试实证（2026-12-19，云端 Linux 本机口径）

- **基线与隔离**：基于主线 `9020bcc6`（已含 Batch 34 `cd8e5579`、PEC G37 `3bb10d50`、UI Batch 36 `9020bcc6`），在独立工作区 `/workspace/studio-xd10-batch35-fleet-remediation-coordinator-bridge-code-20261219` 分支 `xd10/batch35-fleet-remediation-coordinator-bridge-code-20261219`（`push=DISABLED`，未推送）执行严格 TDD。
- **TDD RED**：先落位 `packages/studio_peer_ui/test/compute_session_fleet_remediation_coordinator_bridge_20261219_test.dart`，在未创建实现文件前运行 `flutter test --no-pub`，确认 `CLEAN_RED_EXIT=1`。
- **TDD GREEN & 门禁**：
  - 实现 `packages/studio_peer_ui/lib/compute_session_fleet_remediation_coordinator_bridge.dart`（纯 Dart、零外部包、零 UI 依赖、零墙钟/计时器）；
  - T5 静态门禁：`T5_ZERO_HITS`；
  - `dart analyze` 两份新增 `.dart` 文件：`No issues found!`（0 issues）；
  - `flutter test --no-pub` 8 套件（Batch 35 T1–T4 4/4 + Batch 25/30/31/32/33/34 + `compute_session_coordinator` 回归）：**36/36 全绿**；
  - 零触碰 `studio_peer_ui.dart` barrel、`studio_editor_ui`、schema v9、`LICENSE.core`、`docs/implementation/`、字幕/音频/编辑器逆操作与既有冻结测试；仅限云端 Linux 本机纯 Dart 测试口径，不宣称六端/真机验收。
