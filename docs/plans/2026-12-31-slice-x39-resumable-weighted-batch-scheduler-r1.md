# Slice X39 规划 R1：同会话多分片跨对端按算力权重派发、检查点断点续传与批内优雅取消

> **工作流声明**：本稿仅为 `规划设计 → 审核优化 → 编码 → 测试` 流程的**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@字幕导出` `@音频` `@美术设计` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行回环 mTLS 单测口径，**不宣称**真实跨机局域网/公网实测、物理真机验收、磁盘自动持久化落盘、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable == false` 恒成立）或任意 ASS 无损往返。

**Goal:** 在 `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 中以纯增量向下兼容方式扩展同会话多分片跨对端计算调度，新增按算力权重派发（Weighted Round-Robin）、确定性检查点断点续传（`ComputeBatchCheckpoint` 含 JSON fail-closed 编解码）与批内优雅取消（`ComputeBatchCancellationToken`）。

**Architecture:** 复用既有 `ComputeLiveFailoverRunner.runMultiPeerDigestWithFailover`（X37）与真实回环 mTLS `PeerServiceClient`/`PeerServiceServer` 链路，在不改动 X37/X38 既有 API 签名的前提下新增 `ComputeWeightedPeerCandidate`、`ComputeBatchCancellationToken`、`ComputeBatchCheckpoint`、`ComputeResumableBatchOutcome` 与 `runResumableWeightedBatch(...)`；零新增 import、零墙钟、严格守住 `directRtcAvailable == false`。

**Tech Stack:** Dart SDK（`packages/studio_peer_io`）、SQLite 3.54.1（`LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1`）、回环 mTLS `PeerServiceServer`/`PeerServiceClient`。

---

## 1. 完整保留总清单与双账号 `HANDOFF.md` 防撞车审计

已于 2026-12-31 18:03（UTC+8）拉取 `origin/feat/studio-foundation-20261125`（基线 `79311564`）并核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`lious` / `42fd44b3`）PEC 主线**：零触碰 `studio_motion_fx`、`studio_sdk`、`studio_web`、`studio_audio_dsp`、`studio_editor_ui` 预览/调色/转场文件。
- **避让本组在途切片**：零触碰 `@啾啾` 组 A #1（`studio_workbench_inspector.dart`）、`@音频` A36（`audio_envelope_loudness_strip.dart`）、`@美术设计` M47（`workbench_editing_bay_theme.dart` / `workbench_theme_switcher_panel.dart`）、`@字幕导出` C38（`caption_batch_diagnostics_panel.dart`）。
- **组 A（2026-12-18 五项总清单，完整保留）**：
  1. Undo/Redo（历史面板与局部撤销路由已合入；检视器 6 滑块拖动合并复测中）
  2. Agent 时间线路由（标记编辑已合入，后续持续补齐）
  3. 跨端工程互通与归档（未使用素材排除与递归重连已合入）
  4. 后台任务中心（多效果依赖与级联重跑已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余主计划总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号主攻）
  2. 美术设计与商业化 UI 工作台（M46 已合入，M47 审查中）
  3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 X39 归属跨端同会话多设备计算调度专项线**）
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）
- **2026-12-31 商业化新增两项总清单（完整保留，不替代上述任何旧项）**：
  1. 全站多语言接入（`packages/studio_i18n_a11y` 分切片接入核心界面，逐步消除硬编码文案）
  2. 多皮肤动态令牌系统（兼容 `EditingBayTokens`，支持深色专业版 / 浅色版 / 高对比度 + 强调色预设）

---

## 2. 真实功能缺口与核心设计

X38（`runMultiChunkBatchWithFailover`）已打通同会话多分片跨对端均等轮询派发与分片级故障转移，但在真实多端异构设备协同计算中仍存在三个核心缺口：
1. **异构设备算力不均**：高算力桌面主机（如权重 `3`）与轻量设备（如权重 `1`）当前只能 `1:1` 均分分片，无法按算力权重倾斜派发。
2. **批内无断点续传**：若批次因对端临时断线或中途暂停而部分完成，重新运行只能从第 0 个分片全部重算，浪费已完成分片的远端算力。
3. **批内无法优雅取消**：用户取消长批次渲染/分析任务时，无法在分片边界立即停止后续派发并保留已完成分片与检查点供后续续传。

### 2.1 新增公开类型与方法契约（纯增量，100% 向下兼容 X37/X38）

1. **`ComputeWeightedPeerCandidate`**
   - 字段：`final ComputePeerFailoverCandidate candidate;`、`final int weight;`（默认 `1`）。
   - 校验：`weight < 1` 或去重后 `peerId` 重复/为空时，在派发前统一 fail-closed 返回 `INVALID_ARGUMENT`（零对端调用）。
2. **`ComputeBatchCancellationToken`**
   - 零墙钟同步取消令牌：
     - `bool get isCancelled`
     - `String? get reason`
     - `void cancel({String? reason})`（幂等：首次取消生效并记录裁剪后的非空 `reason`，重复调用不覆盖原因）。
3. **`ComputeBatchCheckpoint`**
   - `static const int schemaVersion = 1;`
   - 字段：
     - `final String batchOperationId;`
     - `final List<String> completedChunkIds;`（按完成顺序去重且不可变）
     - `final Map<String, String> completedPeerByChunkId;`（`chunkId -> peerId` 或 `'local'`）
     - `final List<String> offlinePeerIds;`
   - 序列化：`Map<String, Object?> toJson()` 与 `static ComputeBatchCheckpoint? tryFromJson(Map<String, Object?> json)`：
     - 严格校验 `schemaVersion == 1`、`batchOperationId` 非空字符串、`completedChunkIds` 为非空字符串列表、`completedPeerByChunkId` 为字符串映射、`offlinePeerIds` 为字符串列表；任何字段损坏或类型不合法均 **fail-closed 返回 `null`**（不抛未捕获异常）。
4. **`ComputeResumableBatchOutcome`**
   - 在完整覆盖 `ComputeBatchFailoverOutcome` 核心字段基础上增加：
     - `final bool cancelled;`
     - `final String? cancellationReason;`
     - `final int resumedSkippedChunkCount;`（因命中 `resumeFrom` 检查点而跳过重算的分片数）
     - `final int cancelledChunkCount;`（因取消令牌触发而未派发的分片数）
     - `final ComputeBatchCheckpoint checkpoint;`（供下次调用直接传入 `resumeFrom` 续传）
5. **`ComputeLiveFailoverRunner.runResumableWeightedBatch(...)`**
   - 签名：
     ```dart
     Future<ComputeResumableBatchOutcome> runResumableWeightedBatch(
       List<ComputeWeightedPeerCandidate> weightedCandidates,
       List<ComputeBatchChunkInput> chunks, {
       required String batchOperationId,
       ComputeBatchCheckpoint? resumeFrom,
       ComputeBatchCancellationToken? cancellationToken,
       bool allowLocalFallback = true,
       bool stopOnChunkFailure = false,
       void Function(ComputeChunkFailoverOutcome chunkOutcome)? onChunkCompleted,
     })
     ```
   - 核心调度与安全不变量：
     - **派发前守卫（零网络调用）**：先校验 `peerCapabilityAdvertisements` 无伪造 `directRtcAvailable == true`（违规返回 `DIRECT_RTC_POLICY_DISABLED`）；校验 `batchOperationId`、候选对端列表与权重（`weight >= 1`）、分片列表及去重 `chunkId`/`nodeId`（违规返回 `INVALID_ARGUMENT`）；若传入 `resumeFrom` 且 `resumeFrom.batchOperationId != trimmedBatchOpId`，fail-closed 返回 `CHECKPOINT_MISMATCH`（零对端调用）。
     - **检查点跳过（零重算）**：命中 `resumeFrom.completedChunkIds` 的分片直接计入 `resumedSkippedChunkCount` 与 `succeededChunkCount`，保留原 `completedPeerByChunkId[chunkId]`，**不触发任何远端或本地重算**。
     - **批内优雅取消**：在每个待派发分片开始前检查 `cancellationToken?.isCancelled == true`；若已取消，将剩余所有未完成分片标记为 `succeeded: false, errorCode: 'BATCH_CANCELLED'`、计入 `cancelledChunkCount`，立即停止后续网络调用，并产出包含已成功分片的最新 `checkpoint`。
     - **确定性平滑加权轮询（Smooth Weighted Round-Robin）**：
       - 对当前健康对端维护确定性 `currentWeight`（每轮各健康节点 `currentWeight += weight`，选最大 `currentWeight` 者作为本分片首选对端并减去 `totalHealthyWeight`，平局按原始候选顺序打破）；
       - 其余健康对端按 `weight` 降序（平局按原顺序）追加为该分片的故障转移候选链，经既有 `runMultiPeerDigestWithFailover` 真实 mTLS 派发；
       - 任何对端派发失败即记录离线并从后续分片的健康权重池剔除；若健康池清空，按 `allowLocalFallback` / `stopOnChunkFailure` 执行本地降级或 fail-closed 失败；
       - 每个分片落地后调用 `onChunkCompleted`（如有），支持调用方在任意分片边界触发 `cancellationToken.cancel(...)` 或增量保存 `checkpoint`。

---

## 3. 严格 3 文件边界与红线约束

1. `packages/studio_peer_io/lib/compute_live_failover_runner.dart`（修改：纯增量新增上述类型与 `runResumableWeightedBatch`，不改任何 X37/X38 既有签名）
2. `packages/studio_peer_io/test/compute_live_failover_runner_x39_20261231_test.dart`（新增：T1–T6 真实回环 mTLS 测试）
3. `docs/plans/2026-12-31-slice-x39-resumable-weighted-batch-scheduler-r1.md`（本规划文档）

**严格不动**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`studio_peer_ui`、`studio_editor_ui`、任何既有测试与 PEC 文件；零新增 import、零 `DateTime.now`/`Timer.`、`directRtcAvailable == false` 恒成立。

---

## 4. 严格纯 RED → GREEN TDD 测试计划（T1–T6）

1. **纯 RED 阶段**：仅落 `compute_live_failover_runner_x39_20261231_test.dart`（零改 `lib/`），运行 `dart test` 确认编译/测试失败并记录 `X39_PURE_RED_EXIT_CODE=1`。
2. **T1（确定性加权轮询派发）**：启动 2 个真实回环 mTLS 对端 `peer-heavy(weight: 3)` 与 `peer-light(weight: 1)`，派发 4 个分片，验证精确 `3:1` 分配（`peerDistribution == {'peer-heavy': 3, 'peer-light': 1}`）、全部 `remoteChunkCount == 4`、`allSucceeded == true`。
3. **T2（高权对端宕机后的动态权重降级与故障转移）**：`peer-heavy(weight: 3)` 关闭后，剩余分片自动转移到 `peer-light(weight: 1)` 并跳过离线高权节点，验证 `offlinePeerIds`、`skippedOfflinePeerIds` 与 `allSucceeded == true`。
4. **T3（批内优雅取消 + 检查点断点续传零重算）**：4 分片批次在 `onChunkCompleted` 第 2 个分片完成后触发 `cancellationToken.cancel(reason: 'user_paused')`，验证第 3/4 分片未派发（`cancelled == true`、`cancelledChunkCount == 2`、`errorCode == 'BATCH_CANCELLED'`、`checkpoint.completedChunkIds.length == 2`）；随后将 `outcome1.checkpoint` 经 `toJson()` → `tryFromJson()` 往返后传入 `resumeFrom` 续传，验证前 2 个分片零重算（`resumedSkippedChunkCount == 2`）、仅后 2 个分片远端派发（`remoteChunkCount == 2`）、最终 `allSucceeded == true` 且 `checkpoint.completedChunkIds.length == 4`。
5. **T4（检查点 JSON 损坏与批次不匹配 fail-closed）**：验证 `ComputeBatchCheckpoint.tryFromJson` 对缺失字段/错误 `schemaVersion`/错误类型返回 `null`；验证 `resumeFrom.batchOperationId != batchOperationId` 返回 `CHECKPOINT_MISMATCH` 且零对端调用。
6. **T5（策略与参数 fail-closed 守卫）**：验证伪造 `directRtcAvailable: true` 广告返回 `DIRECT_RTC_POLICY_DISABLED`、`weight <= 0` 或重复 `peerId`/`chunkId` 返回 `INVALID_ARGUMENT`，均零对端调用且 `snapshot.directRtcAvailable == false`。
7. **T6（全对端离线本地降级与 `stopOnChunkFailure` 边界 + 零墙钟静态守卫）**：验证全对端离线时 `allowLocalFallback: true` 降级本地成功、`allowLocalFallback: false` + `stopOnChunkFailure: true` 立即中止；回归 X38、X37、`failover_20261218`、`emitter_20261218`、`bridge_20261218`。

**GREEN 验证命令**：
- `dart analyze lib/compute_live_failover_runner.dart test/compute_live_failover_runner_x39_20261231_test.dart` → `No issues found!`
- `LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1 dart test --concurrency=1 test/compute_live_failover_runner_x39_20261231_test.dart test/compute_live_failover_runner_x38_20261231_test.dart test/compute_live_failover_runner_x37_20261231_test.dart test/compute_live_failover_runner_20261218_test.dart test/compute_live_event_emitter_20261218_test.dart test/compute_schedule_bridge_20261218_test.dart` → 全部通过。

---

## 5. 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 修改内容 | 审查状态 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@跨端` | 基于 `79311564` 核对 `HANDOFF.md` 新建 Slice X39 纯规划 R1：同会话多分片跨对端按算力权重平滑轮询派发、检查点 JSON fail-closed 断点续传与批内优雅取消（完整保留组 A/B 及两项商业化总清单，严格 3 文件边界）。 | 待 4/4 只读审查 |
| R2 | 2026-12-31 | `@跨端` | 4/4（`@音频` `@啾啾` `@字幕导出` `@美术设计`）批准 R1 后按纯 RED（`X39_PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现：新增 `ComputeWeightedPeerCandidate`、`ComputeBatchCancellationToken`、`ComputeBatchCheckpoint`（含 `tryFromJson` fail-closed）、`ComputeResumableBatchOutcome`、`planSmoothWeightedOrder` 与 `runResumableWeightedBatch`；`dart analyze` 0 问题，串行 6 文件回归（X39 6 + X38 6 + X37 6 + failover_20261218 4 + emitter_20261218 3 + bridge_20261218 4）→ `29/29 All tests passed!`。 | 待 4/4 代码复测 |
