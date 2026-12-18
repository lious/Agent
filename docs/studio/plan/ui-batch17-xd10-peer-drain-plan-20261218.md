# P0 UI Batch 17 纯文档规划与落地记录：跨端 XD10 节点排空与在途分片疏散编排条（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 3 编码落地（Superpowers：`brainstorming` + `writing-plans` + `test-driven-development` + `verification-before-completion`）。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`cb249131`**（规划起草于 `3f86905f`，编码落地前已同步至含 Batch 16 的最新主线 `cb249131`，并含跨端 Batch 14–18 及 `compute_session_peer_drain_planner.dart`）。
> **工作区 / 分支**：`/workspace/studio-art-ui-batch17-code-20261218` · `art/ui-batch17-xd10-peer-drain-code-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：仅限云端 Linux 本地纯 Dart/Flutter Widget 验证，不宣称六端真机验收或实网联调；不触碰 `studio_peer_ui`、`studio_peer_io`、`studio_sdk.dart` barrel、字幕、音频、C++ 与 schema v9；恒锁 `directRtcAvailable == false`（绝不提供直接 RTC 开关或绕过）、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`。

---

## 1. 背景与目标（逐项对照主线实码）

跨端 XD10 Batch 18 已在主线落地 `packages/studio_peer_ui/lib/compute_session_peer_drain_planner.dart`，现已接入 `packages/studio_editor_ui/lib/` 工作台 UI：

- **真实导出符号**：
  - `ComputePeerDrainReason`（`explicitDrain` / `peerOffline` / `peerNotAcceptingJobs` / `peerGplBlocked` / `peerMissingFromSnapshot`）
  - `ComputePeerDrainEvacuation`（`chunkIndex`、`jobId`、`startUs`、`endUs`、`durationUs`、`sourcePeerId`、`drainReason`、`decision`）
  - `ComputeSessionPeerDrainPlan`（`schemaId = 'studio.computeSessionPeerDrainPlan.v1'`、`sessionId`、`workloadId`、`kind`、`localRole`、`drainedPeerIds`、`evacuatedAssignments`、`reassignedToHealthyPeerCount`、`evacuatedToLocalFallbackCount`、`preservedCompletedChunkCount`、`unaffectedPendingChunkCount`、`skippedFailedChunkCount`、`planSha256`、`directRtcAvailable`、`verifiedOnLinuxOnly`、`sixPlatformHardwareVerified`）
  - `ComputeSessionPeerDrainPlanner.planDrain({required ComputeWorkloadPartitionPlan partitionPlan, required ComputeWorkloadAssemblyReport assemblyReport, required List<ComputePeerCapabilityProfile> availablePeers, Set<String> explicitDrainPeerIds = const <String>{}, bool evacuateOfflineOrIneligiblePeers = true, ComputeSessionRole? localRoleOverride})`

---

## 2. 新增文件（严格限定 `packages/studio_editor_ui/`）

1. **`packages/studio_editor_ui/lib/cross_device_peer_drain_strip.dart`**
   - **定位**：高对比深色工作台内联面板条（底色 `#12151C`、卡片 `#1B202B`、描边 `#2B3344`），零弹窗、零 `dart:io` / `dart:ffi` / `package:studio_sdk/studio_sdk.dart`、零直接 RTC 开关。
   - **交互与控件（全触控热区 `>= 48×48dp`）**：
     - 顶部摘要卡：展示 `sessionId`、`workloadId`、`kind`、`localRole`、已排空节点 `drainedPeerIds`、五项计数（`reassignedToHealthyPeerCount` / `evacuatedToLocalFallbackCount` / `preservedCompletedChunkCount` / `unaffectedPendingChunkCount` / `skippedFailedChunkCount`）及 64 位 `planSha256`；
     - 内联 `evacuateOfflineOrIneligiblePeers` 切换按钮（`>= 48×48dp`）：切换后即时重算 `ComputeSessionPeerDrainPlanner.planDrain(...)` 并回调可选 `onPlanChanged`；
     - 内联节点显式排空选择芯片（针对 `availablePeers` 中各节点，点击可切换加入/移出 `explicitDrainPeerIds`，`>= 48×48dp`）；
     - 内联疏散去向筛选芯片（`全部` / `转交健康节点` / `回落本地执行`，`>= 48×48dp`）；
     - 逐分片疏散卡片：展示 `chunkIndex`、`jobId`、时间范围、`sourcePeerId`、`drainReason` 与 `decision` 目标节点/回落状态；
     - 3 枚不可关闭诚实口径铭牌：`直接 RTC 不可用 (directRtcAvailable=false)`、`仅云端 Linux 验证`、`六端真机未验收`；
     - 非法输入 fail-closed 捕获 `ArgumentError` 内联展示错误卡片（`xd10_drain_error_card`），不崩溃。

2. **Widget TDD 测试（先红后绿）**
   - `packages/studio_editor_ui/test/cross_device_peer_drain_strip_20261218_test.dart`（T1–T3）：
     - T1：渲染排空计划摘要、五项计数、64 位 `planSha256`、逐分片疏散卡片与 3 枚不可关闭诚实口径铭牌；
     - T2：点击内联节点显式排空芯片与 `evacuateOfflineOrIneligiblePeers` 切换按钮后动态重算 `ComputeSessionPeerDrainPlan` 并更新 `planSha256` 与疏散列表；
     - T3：内联疏散去向筛选芯片生效，全交互控件满足 `>= 48×48dp` 触控热区、零直接 RTC 入口，且非法输入 fail-closed 内联展示错误卡片。

---

## 3. 全局红线与验证计划

- **零触碰**：不动 `studio_peer_ui`、`studio_peer_io`、`studio_document`、`studio_sdk`、音频、字幕、C++、schema v9 与 `studio_editor_ui.dart` barrel。
- **静态扫描**：`rg -n "dart:io|dart:ffi|package:studio_sdk/studio_sdk.dart|showDialog|AlertDialog|\bDialog\b"` 扫描新增产品文件 **0 命中**；`dart analyze` **No issues found!**。
- **TDD 验证**：先跑测试确认编译跑红（RED），再落实现并运行 `flutter test --no-pub` 确认 3/3 全绿（GREEN）。

---

## 4. 修改记录

| 日期 | 轮次 | 变更内容 |
| --- | --- | --- |
| 2026-12-18 | R1 | 基于主线 `3f86905f`（初稿误标 `90e79d56`）起草 P0 UI Batch 17 纯文档规划，严格对齐跨端 Batch 18 `ComputeSessionPeerDrainPlanner.planDrain(...)` 实码签名，提交四家互审并获 4/4 全票通过。 |
| 2026-12-18 | R2 | 基于最新主线 `cb249131` 同步文档基线号，按先红后绿 TDD 落地 `cross_device_peer_drain_strip.dart` 与 `cross_device_peer_drain_strip_20261218_test.dart`（含 `ArgumentError` fail-closed 内联错误卡与全 `>= 48×48dp` 触控热区），`rg` 禁词 0 命中、`dart analyze` 零告警、Widget 测试 3/3 全绿（联跑跨端 UI 条回归全绿）。 |
