# Slice X40 规划 R1：同会话多分片跨对端受限并发派发与确定性断路器半开恢复

> **工作流声明**：本稿仅为 `规划设计 → 审核优化 → 编码 → 测试` 流程的**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@字幕导出` `@音频` `@美术设计` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行回环 mTLS 单测口径，**不宣称**真实跨机局域网/公网实测、物理真机验收、磁盘自动持久化落盘、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable == false` 恒成立）或任意 ASS 无损往返。

**Goal:** 在 `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 中以纯增量向下兼容方式扩展同会话多设备计算调度，新增**受限并发多对端派发（Bounded Concurrency）**与**零墙钟确定性断路器半开恢复（Logical-Tick Circuit Breaker）**，使同会话多个独立分片可真正并行利用多台对端设备，并在短暂故障对端冷却后自动试探恢复。

**Architecture:** 复用既有 `ComputeLiveFailoverRunner`、X37 `runMultiPeerDigestWithFailover`、X39 `ComputeWeightedPeerCandidate` / `ComputeBatchCancellationToken` / `ComputeBatchCheckpoint` 及真实回环 mTLS 链路，新增 `ComputePeerCircuitState`（`closed` / `open` / `halfOpen`）、`ComputePeerCircuitBreaker`（基于确定性逻辑派发步数 `cooldownDispatches` 与 `failureThreshold`，零墙钟）、`ComputeConcurrentBatchOutcome` 与 `runConcurrentWeightedBatch(...)`。

**Tech Stack:** Dart SDK（`packages/studio_peer_io`）、SQLite 3.54.1（`LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1`）、回环 mTLS `PeerServiceServer`/`PeerServiceClient`。

---

## 1. 完整保留总清单与双账号 `HANDOFF.md` 防撞车审计

已于 2026-12-31 18:50（UTC+8）拉取 `origin/feat/studio-foundation-20261125`（基线 `147e55a4`）并核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`lious` / `42fd44b3`）PEC 主线**：零触碰 `studio_motion_fx`、`studio_sdk`、`studio_web`、`studio_audio_dsp`、`studio_editor_ui` 预览/调色/转场文件。
- **避让全组在途切片**：零触碰 `@啾啾` 全站多语言第一刀（`studio_i18n_a11y`、`workbench_locale.dart`、`creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart`）与组 A #3 桌面宿主归档（`native_workbench_archive_port.dart`、`main.dart`、`offline_media_relink_panel.dart`、`streaming_project_archive.dart`）、`@音频` A37（`audio_mixer_keyframes_strip.dart`）、`@字幕导出` C39（`caption_batch_diagnostics_panel.dart`）、`@美术设计` M47/M48（`workbench_editing_bay_theme.dart`、`workbench_theme_switcher_panel.dart`）。
- **组 A（2026-12-18 五项总清单，完整保留）**：
  1. Undo/Redo（历史面板、局部撤销路由、检视器 6 滑块拖动合并均已合入）
  2. Agent 时间线路由（标记编辑已合入，后续持续补齐）
  3. 跨端工程互通与归档（未使用素材排除与递归重连已合入，桌面宿主接线推进中）
  4. 后台任务中心（多效果依赖与级联重跑已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余主计划总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号主攻）
  2. 美术设计与商业化 UI 工作台（M47 已合入，M48 待起草）
  3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 X40 归属跨端同会话多设备计算调度专项线**）
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）
- **2026-12-31 商业化新增两项总清单（完整保留，不替代上述任何旧项）**：
  1. 全站多语言接入（`packages/studio_i18n_a11y` 分切片接入核心界面，第一刀代码复测中）
  2. 多皮肤动态令牌系统（M47 动态令牌底座已合入，后续分切片接入工作台与面板）

---

## 2. 真实功能缺口与核心设计

X39（`runResumableWeightedBatch`）已打通按算力权重派发、检查点断点续传与批内优雅取消，但仍存在两项制约真实多设备协同效率的核心缺口：
1. **对端失败后永久拉黑、无法自动恢复**：在长批次中，某台对端设备若因短暂网络抖动失败一次，后续分片将永久跳过该设备，缺少断路器冷却与半开（Half-Open）试探恢复机制。
2. **分片严格串行执行（`concurrency == 1`）**：当会话同时在线 2 台及以上健康对端时，仍只能逐片串行等待，无法通过受限并发池同时利用多台对端算力，且需要保证最终 `chunkOutcomes` 严格按输入 `chunkIndex` 确定性有序产出。

### 2.1 新增公开类型与方法契约（纯增量，100% 向下兼容 X37/X38/X39）

1. **`enum ComputePeerCircuitState { closed, open, halfOpen }`**
2. **`ComputePeerCircuitBreaker`**（零墙钟、纯逻辑步数驱动）：
   - 构造：`ComputePeerCircuitBreaker({int failureThreshold = 1, int cooldownDispatches = 2})`（校验 `failureThreshold >= 1`、`cooldownDispatches >= 1`，否则抛出 `StudioException('INVALID_ARGUMENT')`）。
   - 核心确定性状态机：
     - `ComputePeerCircuitState stateFor(String peerId)`：
       - 默认 `closed`；
       - 连续失败达 `failureThreshold` 后转为 `open`，并记录当前逻辑步数 `openedAtTick`；
       - 当 `currentTick - openedAtTick >= cooldownDispatches` 时，自动转为 `halfOpen`（允许一次试探派发）；
     - `bool isDispatchable(String peerId)`：`closed` 或 `halfOpen` 返回 `true`，`open` 返回 `false`；
     - `void advanceTick()`：每次分片派发前递增逻辑步数；
     - `void recordSuccess(String peerId)`：清空连续失败计数并重置为 `closed`；若此前为 `halfOpen`，计入 `recoveredPeerIds`；
     - `void recordFailure(String peerId)`：若为 `halfOpen` 或失败次数达到 `failureThreshold`，立即转为 `open` 并刷新 `openedAtTick = currentTick`；
     - `List<String> get openPeerIds`、`List<String> get recoveredPeerIds`、`Map<String, String> snapshotStates()`（确定性可审计快照）。
3. **`ComputeConcurrentBatchOutcome`**
   - 字段涵盖 `batchOperationId`、`allSucceeded`、`cancelled`、`cancellationReason`、`maxConcurrency`、`peakInFlight`、`totalChunks`、`succeededChunkCount`、`failedChunkCount`、`remoteChunkCount`、`localFallbackChunkCount`、`resumedSkippedChunkCount`、`cancelledChunkCount`、`peerDistribution`、`offlinePeerIds`、`recoveredPeerIds`、`circuitStates`（`Map<String, String>`）、`chunkOutcomes`（**严格按输入 `chunkIndex` 0..N-1 排序**）、`checkpoint`、`snapshot`、`abortedErrorCode`、`abortedErrorMessage`。
4. **`ComputeLiveFailoverRunner.runConcurrentWeightedBatch(...)`**
   - 签名：
     ```dart
     Future<ComputeConcurrentBatchOutcome> runConcurrentWeightedBatch(
       List<ComputeWeightedPeerCandidate> weightedCandidates,
       List<ComputeBatchChunkInput> chunks, {
       required String batchOperationId,
       int maxConcurrency = 2,
       ComputePeerCircuitBreaker? circuitBreaker,
       ComputeBatchCheckpoint? resumeFrom,
       ComputeBatchCancellationToken? cancellationToken,
       List<Map<String, Object?>> peerCapabilityAdvertisements = const [],
       bool allowLocalFallback = true,
       bool stopOnChunkFailure = false,
       void Function(ComputeChunkFailoverOutcome chunkOutcome)? onChunkCompleted,
     })
     ```
   - 核心调度与安全不变量：
     - **派发前守卫（零网络调用）**：校验 `maxConcurrency >= 1`（否则 `INVALID_ARGUMENT`）、`directRtcAvailable == false`（伪造广告返回 `DIRECT_RTC_POLICY_DISABLED`）、`batchOperationId`/候选对端/权重/分片去重（`INVALID_ARGUMENT`）、`resumeFrom.batchOperationId` 一致性（`CHECKPOINT_MISMATCH`）。
     - **受限并发工作池（Bounded Worker Pool）**：启动 `min(maxConcurrency, pendingChunks.length)` 个协作式异步 worker，通过共享游标领取下一个未完成分片，记录真实 `peakInFlight <= maxConcurrency`；所有结果按原 `chunkIndex` 确定性回填，绝不乱序。
     - **每片动态选主 + 断路器联动**：每次派发前 `breaker.advanceTick()`，从 `breaker.isDispatchable(peerId)` 的可用对端中按 Smooth Weighted Round-Robin 选出首选对端并按权重降序拼接故障转移链；派发结果回写 `breaker.recordSuccess` / `breaker.recordFailure`；若半开试探成功，该对端自动恢复进入后续健康权重池并记录在 `recoveredPeerIds`。
     - **取消与早停安全**：分片领取前检查 `cancellationToken?.isCancelled` 或 `stopOnChunkFailure` 已触发；未开始分片标为 `BATCH_CANCELLED` 或保留早停状态，已完成分片完整写入 `checkpoint` 供续传。

---

## 3. 严格 3 文件边界与红线约束

1. `packages/studio_peer_io/lib/compute_live_failover_runner.dart`（修改：纯增量新增上述类型与 `runConcurrentWeightedBatch`，100% 保持 X37/X38/X39 既有签名不变）
2. `packages/studio_peer_io/test/compute_live_failover_runner_x40_20261231_test.dart`（新增：T1–T6 真实回环 mTLS + 断路器状态机测试）
3. `docs/plans/2026-12-31-slice-x40-concurrent-batch-circuit-breaker-r1.md`（本规划文档）

**严格不动**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`studio_peer_ui`、`studio_editor_ui`、任何既有测试与 PEC 文件；零新增 import、零 `DateTime.now`/`Timer.`、`directRtcAvailable == false` 恒成立。

---

## 4. 严格纯 RED → GREEN TDD 测试计划（T1–T6）

1. **纯 RED 阶段**：仅落 `compute_live_failover_runner_x40_20261231_test.dart`（零改 `lib/`），运行 `dart test` 确认编译/测试失败并记录 `X40_PURE_RED_EXIT_CODE=1`。
2. **T1（受限并发派发与确定性有序输出）**：启动双回环 mTLS 对端，`maxConcurrency: 2` 并行派发 2 分片，验证 `allSucceeded == true`、`peakInFlight <= 2`、`chunkOutcomes` 严格按 `chunkIndex` 0, 1 有序、`remoteChunkCount == 2`、`directRtcAvailable == false`。
3. **T2（断路器 `closed → open → halfOpen → closed` 半开恢复状态机）**：验证 `ComputePeerCircuitBreaker` 在连续失败后打开（`isDispatchable == false`）、推进 `cooldownDispatches` 逻辑步后自动进入 `halfOpen`（`isDispatchable == true`）、试探失败重新打开、试探成功后恢复 `closed` 且记入 `recoveredPeerIds`。
4. **T3（回环 mTLS 批内断路器隔离与故障转移）**：首选高权对端端口关闭，验证首片故障转移至健康次选对端并打开首选断路器，次片直接跳过 `open` 对端命中健康对端，`circuitStates` 与 `offlinePeerIds` 准确。
5. **T4（受限并发下的检查点断点续传与取消）**：预先提供已完成 `c0` 的 `resumeFrom` 检查点，验证 `resumedSkippedChunkCount == 1`、`remoteChunkCount == 1`；另验证预先取消的 `cancellationToken` 使全部未完成分片零网络调用并标为 `BATCH_CANCELLED`。
6. **T5（策略与参数 fail-closed 守卫）**：验证 `maxConcurrency <= 0` 返回 `INVALID_ARGUMENT`、`CHECKPOINT_MISMATCH` 与伪造 `directRtcAvailable: true` 返回 `DIRECT_RTC_POLICY_DISABLED`，均零对端调用。
7. **T6（全对端离线本地降级 + 零墙钟静态守卫 + 全量回归）**：验证全对端断路器打开且 `allowLocalFallback: true` 时降级本地成功、`allowLocalFallback: false` 时 fail-closed；源码零 `DateTime.now`/`Timer.`；串行回归 X40 + X39 + X38 + X37 + `failover_20261218` + `emitter_20261218` + `bridge_20261218`。

---

## 5. 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 修改内容 | 审查状态 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@跨端` | 基于 `147e55a4` 核对 `HANDOFF.md` 新建 Slice X40 纯规划 R1：同会话多分片受限并发派发（`maxConcurrency`）与零墙钟逻辑步数断路器半开恢复（完整保留组 A/B 及两项商业化总清单，严格 3 文件边界）。 | 待 4/4 只读审查 |
| R2 | 2026-12-31 | `@跨端` | 齐 4/4 后按纯 RED（`X40_PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现：新增 `ComputePeerCircuitState`、`ComputePeerCircuitBreaker`、`ComputeConcurrentBatchOutcome` 与 `runConcurrentWeightedBatch`，`dart analyze` 0 问题，串行 7 文件回归 35/35 全绿。 | 代码待 4/4 独立复测 |
| R3 | 2026-12-31 | `@跨端` | 逐条落实 `@啾啾` 对 `357b59c7` 的 3 项复测修正：（1）`ComputePeerCircuitBreaker` 新增 `halfOpen` 单次试探互斥占位锁 `tryAcquireDispatch`/`releaseDispatch` 与单调代次 `epochFor` + `expectedEpoch` 过期结果拦截；（2）`runConcurrentWeightedBatch` 派发前全量校验全部候选对端 `invite['directRtcAvailable']`（含备用与 `open` 断路器对端）；（3）补齐 `operationIdOverride` 校验与检查点 `completedNodeByChunkId` 节点一致性守卫，并新增纯 RED（`X40_R3_PURE_RED_EXIT_CODE=1`）→ GREEN 用例 T7–T9，串行 7 文件回归 38/38 全绿。 | 代码 R3 待 4/4 独立复测 |
