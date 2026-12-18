# P0 UI Batch 18 纯文档规划与落地记录：跨端 XD10 多作业优先级与全局槽位调度条（2026-12-19 Asia/Shanghai）

> **阶段**：Stage 3 编码落地（Superpowers：`brainstorming` + `writing-plans` + `test-driven-development` + `verification-before-completion`）。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`4bb0fe7f`**（规划起草于 `9e150132`，编码落地已同步至含 Batch 17 的最新主线 `4bb0fe7f`）。
> **工作区 / 分支**：`/workspace/studio-art-ui-batch18-code-20261219` · `art/ui-batch18-xd10-multi-workload-scheduler-code-20261219`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：仅限云端 Linux 本地纯 Dart/Flutter Widget 验证，不宣称六端真机验收或实网联调；不触碰 `studio_peer_ui`、`studio_peer_io`、`studio_sdk.dart` barrel、字幕、音频、C++ 与 schema v9；恒锁 `directRtcAvailable == false`（绝不提供直接 RTC 开关或绕过）、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`。

---

## 1. 背景与目标（逐项对照 `4bb0fe7f` 实码）

跨端 XD10 Batch 19 已在主线落地 `packages/studio_peer_ui/lib/compute_session_multi_workload_scheduler.dart`，现已接入 `packages/studio_editor_ui/lib/` 工作台 UI：

- **真实导出符号**：
  - `ComputeWorkloadPriority`（`critical` / `high` / `normal` / `background`）
  - `ComputePrioritizedWorkloadSpec`（`priority`、`submissionOrder`、`request`：`ComputeWorkloadPartitionRequest`）
  - `ComputeScheduledWorkloadEntry`（`dispatchRank`、`priority`、`submissionOrder`、`partitionPlan`、`remoteChunkCount`、`localFallbackChunkCount`）
  - `ComputeSessionMultiWorkloadSchedule`（`schemaId = 'studio.computeSessionMultiWorkloadSchedule.v1'`、`sessionId`、`localRole`、`scheduledWorkloads`、`peerSlotUsageByPeerId`、`totalWorkloadCount`、`totalChunkCount`、`totalRemoteChunkCount`、`totalLocalFallbackChunkCount`、`scheduleSha256`、`directRtcAvailable`、`verifiedOnLinuxOnly`、`sixPlatformHardwareVerified`）
  - `ComputeSessionMultiWorkloadScheduler.schedule({required String sessionId, required ComputeSessionRole localRole, required List<ComputePeerCapabilityProfile> peers, required List<ComputePrioritizedWorkloadSpec> workloads})`

---

## 2. 新增文件（严格限定 `packages/studio_editor_ui/`）

1. **`packages/studio_editor_ui/lib/cross_device_multi_workload_scheduler_strip.dart`**
   - **定位**：高对比深色工作台内联面板条（底色 `#12151C`、卡片 `#1B202B`、描边 `#2B3344`），零弹窗、零 `dart:io` / `dart:ffi` / `package:studio_sdk/studio_sdk.dart`、零直接 RTC 开关。
   - **构造输入**：接收 `sessionId`、`initialLocalRole`（`ComputeSessionRole`，若为 `worker` 摘要如实展示绝不改写）、`peers`（`List<ComputePeerCapabilityProfile>`）、`workloads`（`List<ComputePrioritizedWorkloadSpec>`）、可选 `onScheduleChanged`。
   - **交互与控件（全触控热区 `>= 48×48dp`）**：
     - 顶部摘要卡：展示 `sessionId`、当前 `localRole`、四项全局计数（`totalWorkloadCount` / `totalChunkCount` / `totalRemoteChunkCount` / `totalLocalFallbackChunkCount`）、各节点累计槽位占用 `peerSlotUsageByPeerId` 及 64 位 `scheduleSha256`；
     - 内联 `ComputeSessionRole` 角色切换芯片（`coordinator` / `standalone`，`>= 48×48dp`）：切换后即时重算 `ComputeSessionMultiWorkloadScheduler.schedule(...)` 并回调可选 `onScheduleChanged`；
     - 内联优先级筛选芯片（`全部` / `critical` / `high` / `normal` / `background`，`>= 48×48dp`）；
     - 逐作业调度卡片（按 `dispatchRank` 升序）：展示 `dispatchRank`、`priority`、`submissionOrder`、`workloadId`、`kind`、`remoteChunkCount`、`localFallbackChunkCount` 与总分片数；
     - 3 枚不可关闭诚实口径铭牌：`直接 RTC 不可用 (directRtcAvailable=false)`、`仅云端 Linux 验证`、`六端真机未验收`；
     - 非法输入 fail-closed 捕获 `ArgumentError` 内联展示错误卡片（`xd10_multi_workload_error_card`），不崩溃。

2. **Widget TDD 测试（先红后绿）**
   - `packages/studio_editor_ui/test/cross_device_multi_workload_scheduler_strip_20261219_test.dart`（T1–T3）：
     - T1：渲染调度摘要、四项全局计数、`peerSlotUsageByPeerId`、64 位 `scheduleSha256`、按 `dispatchRank` 升序作业卡片、`worker` 初始角色原样如实展示与 3 枚不可关闭诚实铭牌；
     - T2：点击内联 `localRole` 切换芯片在 `coordinator` 与 `standalone` 间切换后动态重算 `ComputeSessionMultiWorkloadSchedule`，验证 `scheduleSha256` 变更、`totalRemoteChunkCount == 0` 与 `onScheduleChanged` 触发；
     - T3：内联优先级筛选芯片生效，全交互控件满足 `>= 48×48dp` 触控热区、零直接 RTC 入口，且非法输入 fail-closed 内联展示错误卡片。

---

## 3. 全局红线与验证计划

- **零触碰**：不动 `studio_peer_ui`、`studio_peer_io`、`studio_document`、`studio_sdk`、音频、字幕、C++、schema v9 与 `studio_editor_ui.dart` barrel。
- **静态扫描**：`rg -n "dart:io|dart:ffi|package:studio_sdk/studio_sdk.dart|showDialog|AlertDialog|\bDialog\b"` 扫描新增产品文件 **0 命中**；`dart analyze` **No issues found!**。
- **TDD 验证**：先跑测试确认编译跑红（RED），再落实现并运行 `flutter test --no-pub` 确认 3/3 全绿（GREEN）。

---

## 4. 修改记录

| 日期 | 轮次 | 变更内容 |
| --- | --- | --- |
| 2026-12-19 | R1 | 基于最新主线 `9e150132` 起草 P0 UI Batch 18 纯文档规划，严格对齐跨端 Batch 19 `ComputeSessionMultiWorkloadScheduler.schedule(...)` 实码签名，提交四家互审并获 4/4 全票通过。 |
| 2026-12-19 | R2 | 基于最新主线 `4bb0fe7f` 同步文档基线，按先红后绿 TDD 落地 `cross_device_multi_workload_scheduler_strip.dart` 与 `cross_device_multi_workload_scheduler_strip_20261219_test.dart`（含 `worker` 初始角色如实展示、T2 真实远端分片夹具切换、`ArgumentError` fail-closed 内联错误卡与全 `>= 48×48dp` 热区），`rg` 禁词 0 命中、`dart analyze` 零告警、Widget 测试 3/3 全绿（联跑 Batch 17 与 Batch 15 回归 9/9 全绿）。 |
