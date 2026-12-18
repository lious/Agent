# P0 UI Batch 20 规划：XD10 同会话工作负载检查点与断点恢复条（Cross-Device Workload Checkpoint & Resume Strip）

> **日期**：2026-12-19（Asia/Shanghai，UTC+8）
> **负责助手**：美术设计
> **规划基线**：`1596a44c`（`origin/feat/studio-foundation-20261125`）
> **工作区 / 分支**：`/workspace/studio-art-ui-batch20-plan-20261219` · `art/ui-batch20-xd10-workload-checkpoint-resume-plan-20261219`（`remote.origin.pushurl = DISABLED`，未推送）
> **提交性质**：纯文档规划（R1），零产品代码、零测试代码，待四家（啾啾、跨端、字幕导出、音频）全票审核通过后再切独立编码工作区按 TDD 先红后绿落地。

---

## 1. 背景与目标

跨端 XD10 Batch 20（`f12b1809` → 已合入主线 `7e9058e6`，现位于 `1596a44c`）已在 `packages/studio_peer_ui/lib/compute_session_workload_checkpoint_planner.dart` 落地纯 Dart Web-safe 的同会话工作负载检查点序列化与断点恢复规划器：
- `ComputeSessionWorkloadCheckpointPlanner.capture({required ComputeWorkloadPartitionPlan partitionPlan, required ComputeWorkloadAssemblyReport assemblyReport})` → `ComputeSessionWorkloadCheckpoint`（`studio.computeSessionWorkloadCheckpoint.v1` + `checkpointSha256`）
- `ComputeSessionWorkloadCheckpoint.fromJson(Map<String, Object?> json)`（对篡改 `checkpointSha256`、非法 `schemaId` 或伪造三项诚实锁严格 fail-closed 抛 `FormatException`）
- `ComputeSessionWorkloadCheckpointPlanner.planResume({required ComputeSessionWorkloadCheckpoint checkpoint, required ComputeSessionRole localRole, required List<ComputePeerCapabilityProfile> availablePeers})` → `ComputeSessionWorkloadResumePlan`（`studio.computeSessionWorkloadResumePlan.v1` + `resumePlanSha256`，保留已完成分片零重复计算，仅重派 `pending`/`failed` 分片）

本切片（P0 UI Batch 20）在 `packages/studio_editor_ui/lib/` 新增高对比深色剪辑台风格的严格只读内联组件 **`CrossDeviceWorkloadCheckpointResumeStrip`**，将该检查点捕获、JSON 完整性反序列化与断点恢复规划直连到产品壳 UI。

---

## 2. 严格边界与红线

1. **只接已有真接口，零发明接口**：
   - 仅调用 `packages/studio_peer_ui/lib/compute_session_workload_checkpoint_planner.dart` 中已存在的 `ComputeSessionWorkloadCheckpointPlanner.capture(...)`、`ComputeSessionWorkloadCheckpoint.fromJson(...)`、`ComputeSessionWorkloadCheckpointPlanner.planResume(...)`、`ComputeSessionWorkloadCheckpoint`、`ComputeCheckpointChunkRecord`、`ComputeSessionWorkloadResumePlan`、`ComputeResumedChunkDispatch`，以及既有 `ComputeSessionRole`、`ComputePeerCapabilityProfile`、`ComputeWorkloadPartitionPlan`、`ComputeWorkloadAssemblyReport`、`ComputeChunkAssemblyState`、`ComputeExecutionMode`。
2. **文件与依赖隔离**：
   - 后续编码仅新增 2 个文件 + 更新本规划文档（R2）：
     - `packages/studio_editor_ui/lib/cross_device_workload_checkpoint_resume_strip.dart`
     - `packages/studio_editor_ui/test/cross_device_workload_checkpoint_resume_strip_20261219_test.dart`
   - **不动** `packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel，**零新增依赖**（继续使用既有 `package:material_ui/material_ui.dart` 与 `package:studio_peer_ui/...`）。
   - **零触碰** `packages/studio_peer_ui/`、`packages/studio_peer_io/`、`packages/studio_document/`、`packages/studio_sdk/`、音频、字幕、`native/`、schema v9。
3. **纯 Flutter/Dart Web-safe 与零弹窗红线**：
   - 严禁 `dart:io`、`dart:ffi`、`package:studio_sdk/studio_sdk.dart`、`showDialog`、`AlertDialog`、`\bDialog\b`（含注释）。
   - 严格只读规划视图：零磁盘写入、零网络发送、零直接 RTC 开关或重试入口。
4. **三项不可关闭诚实铭牌（硬锁常驻）**：
   - 无论处于正常恢复规划还是 `ArgumentError` / `FormatException` fail-closed 错误态，均常驻展示 3 枚不可关闭诚实铭牌：
     1. 直接 RTC 候选不可用（`directRtcAvailable == false`，遵循托管网络策略不绕过）
     2. 仅云端 Linux 验证（`verifiedOnLinuxOnly == true`）
     3. 六端真机未验收（`sixPlatformHardwareVerified == false`）

---

## 3. UI 与交互规格

### 3.1 双构造入口（覆盖捕获与 JSON 防篡改反序列化）
1. **默认捕获 + 恢复规划构造**：
   `CrossDeviceWorkloadCheckpointResumeStrip({Key? key, required ComputeWorkloadPartitionPlan partitionPlan, required ComputeWorkloadAssemblyReport assemblyReport, required List<ComputePeerCapabilityProfile> availablePeers, ComputeSessionRole initialLocalRole = ComputeSessionRole.coordinator})`
   - 内部依次调用 `ComputeSessionWorkloadCheckpointPlanner.capture(...)` 与 `ComputeSessionWorkloadCheckpointPlanner.planResume(...)`；
   - 任一步抛 `ArgumentError` 时 fail-closed 渲染内联错误卡 `Key('xd10_checkpoint_resume_error_card')`。
2. **JSON 检查点反序列化 + 恢复规划构造**：
   `CrossDeviceWorkloadCheckpointResumeStrip.fromCheckpointJson({Key? key, required Map<String, Object?> checkpointJson, required List<ComputePeerCapabilityProfile> availablePeers, ComputeSessionRole initialLocalRole = ComputeSessionRole.coordinator})`
   - 内部先调用 `ComputeSessionWorkloadCheckpoint.fromJson(checkpointJson)`，再调用 `planResume(...)`；
   - 捕获 `FormatException`（摘要篡改、伪造诚实锁、非法 schema）或 `ArgumentError` 时均 fail-closed 渲染 `Key('xd10_checkpoint_resume_error_card')`。

### 3.2 视觉与内联交互（高对比深色工作台，触控热区均 `>= 48×48dp`）
- 色板沿用 Batch 16–19：`#12151C` 背景、`#1B202B` 卡片、`#2B3344` 边框、`#F3F4F6` 主文、`#9CA3AF` 次文、绿 `#22C55E`（保留已完成 / 远端重派）、琥珀 `#F59E0B`（本地回退 / 待完成）、红 `#EF4444`（失败分片 / fail-closed 拦截）。
- **初始角色如实保留**：若调用方传入 `initialLocalRole: ComputeSessionRole.worker`，首帧按 `worker` 如实展示与重算（绝不静默改写），并提供 `coordinator` / `standalone` 内联切换芯片（`Key('xd10_checkpoint_role_coordinator')`、`Key('xd10_checkpoint_role_standalone')`，均 `>= 48×48dp`）。
- **顶部指标与摘要区**：
  - 展示 `sessionId`、`workloadId`、`kind`、当前 `localRole`；
  - 指标卡：保留已完成（`preservedCompletedCount`）、远端重派（`resumedRemoteCount`）、本地回退重派（`resumedLocalFallbackCount`）、检查点三态计数（`completedChunkCount` / `pendingChunkCount` / `failedChunkCount`）；
  - 完整 64 位 `checkpointSha256`、`sourceCheckpointSha256` 与 `resumePlanSha256`。
- **内联分片筛选芯片（均 `>= 48×48dp`）**：
  - `Key('xd10_checkpoint_filter_all')`（全部）
  - `Key('xd10_checkpoint_filter_preserved')`（保留已完成）
  - `Key('xd10_checkpoint_filter_resumed')`（重派未完成）
- **分片卡片列表**：
  - 保留已完成分片卡 `Key('xd10_checkpoint_preserved_${chunk.chunkIndex}')`：展示 `chunkIndex`、`jobId`、时间范围 `[startUs, endUs)`、`artifactDigest` 与「已保留（零重复计算）」绿标；
  - 重派分片卡 `Key('xd10_checkpoint_resumed_${dispatch.chunkIndex}')`：展示 `chunkIndex`、`jobId`、`previousState`（`pending`/`failed`）、新路由 `executionMode`（`peerOffload` 含 `selectedPeerId` 或 `localFallback`）及路由原因 `decision.reason`。
- **底部 3 枚不可关闭诚实铭牌**（正常与错误态均常驻）。

---

## 4. TDD 测试矩阵（先红后绿）

测试文件：`packages/studio_editor_ui/test/cross_device_workload_checkpoint_resume_strip_20261219_test.dart`

| 编号 | 场景 | 核心断言 |
| --- | --- | --- |
| T1 | 混合完成/待完成/失败捕获 + 断点恢复 + `>= 48×48dp` 内联筛选与角色切换 | 构造含 completed / pending / failed 分片的 `partitionPlan` + `assemblyReport`：渲染 `checkpointSha256` / `resumePlanSha256`、保留与重派计数；筛选芯片与角色切换芯片均 `>= 48×48dp`；切换到 `standalone` 后所有未完成分片转为 `localFallback`（`resumedRemoteCount == 0`）；如实保留 `initialLocalRole: ComputeSessionRole.worker` 不被改写；3 枚诚实铭牌常驻、零直接 RTC 入口。 |
| T2 | `fromCheckpointJson` 防篡改 fail-closed | 篡改合法检查点 JSON 的 `checkpointSha256` 或伪造 `directRtcAvailable: true`，渲染 `CrossDeviceWorkloadCheckpointResumeStrip.fromCheckpointJson(...)`：不崩溃，渲染 `xd10_checkpoint_resume_error_card` 显示 `FormatException` 原因，3 枚诚实铭牌仍常驻。 |
| T3 | 捕获与恢复入参 fail-closed（`ArgumentError`） | 传入不匹配的 `partitionPlan` / `assemblyReport` 或重复 `peerId` 的 `availablePeers`，渲染默认构造组件：不崩溃，渲染 `xd10_checkpoint_resume_error_card` 显示 `ArgumentError` 原因，3 枚诚实铭牌仍常驻、零弹窗。 |

---

## 5. 验证计划与诚实口径

编码阶段（四家全票通过后启动）将在独立工作区执行：
1. **RED**：先写 T1–T3 确认缺失 `cross_device_workload_checkpoint_resume_strip.dart` 编译失败；
2. **GREEN**：
   - `rg -n "dart:io|dart:ffi|package:studio_sdk/studio_sdk.dart|showDialog|AlertDialog|\bDialog\b"` 扫描产品文件 **0 命中**；
   - `dart analyze` 新增 2 个 Dart 文件 **No issues found!**；
   - `packages/studio_editor_ui` 下 `flutter test --no-pub` 跑通 Batch 20（3/3）+ Batch 18（3/3）+ Batch 17（3/3）共 **9/9**。
3. **诚实口径**：仅限云端 Linux 本地纯 Dart / Flutter Widget 测试验证，不宣称六端真机验收或实网联调，直接 RTC 仍不可用。

---

## 6. 修改记录

| 日期 | 版本 | 变更说明 |
| --- | --- | --- |
| 2026-12-19 | R1 | 基于最新主线 `1596a44c` 起草 P0 UI Batch 20（XD10 同会话工作负载检查点与断点恢复条）纯文档规划，零代码改动，送四家互审。 |
| 2026-12-19 | R2 | 四家全票通过后基于最新主线 `b0efd707` 切独立编码工作区 `/workspace/studio-art-ui-batch20-code-20261219` 按先红后绿 TDD 落地 `CrossDeviceWorkloadCheckpointResumeStrip` 与 T1–T3 测试；落地对齐说明：① `ComputeRoutingDecision` 实码字段为 `selectedLane`（`peerOffload`）与 `fallbackReason`/`fallbackCode`（`localFallback`），重派卡据此如实展示通道或回退原因；② 分片卡头改用 `Wrap` 防止窄屏横向溢出；③ 沿用 `studio_editor_ui` 既有 `package:material_ui/material_ui.dart` 依赖（当前工具链 Flutter `v3.47.0-0.0.pre` 中 `package:flutter/material.dart` 已弃用）。云端 Linux 验证：`rg` 禁词扫描 0 命中、`dart analyze` `No issues found!`、`flutter test --no-pub`（Batch 20 + Batch 18 + Finalizer）9/9 全绿。 |
