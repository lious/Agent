# Slice X41 规划 R1：同会话跨对端能力匹配路由与零墙钟批次进度遥测

> **工作流声明**：本稿仅为 `规划设计 → 审核优化 → 编码 → 测试` 流程的**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@字幕导出` `@音频` `@美术设计` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行回环 mTLS 单测口径，**不宣称**真实跨机局域网/公网实测、物理真机验收、磁盘自动持久化落盘、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用（`directRtcAvailable == false` 恒成立）或任意 ASS 无损往返。

**Goal:** 在 `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 中以纯增量向下兼容方式为同会话跨设备计算批次新增**按硬件/能力标签匹配的对端路由（Capability-Aware Routing）**与**零墙钟确定性批次进度遥测（`ComputeBatchProgressSnapshot`）**，使需要特定编码/加速能力的分片仅派发给具备匹配且合规能力声明的健康对端，同时为上层工作台提供可实时订阅的确定性进度与对端健康快照。

**Architecture:** 复用既有 X40 `ComputePeerCircuitBreaker`（含半开单试探互斥锁与代次守卫）、`ComputeBatchCheckpoint`（含 `completedNodeByChunkId`）、`ComputeBatchCancellationToken` 与回环 mTLS 链路，新增 `ComputePeerCapabilityProfile`、`ComputeCapabilityChunkInput`、`ComputeBatchProgressSnapshot`、`ComputeCapabilityBatchOutcome` 与 `runCapabilityAwareConcurrentBatch(...)`。

**Tech Stack:** Dart SDK（`packages/studio_peer_io`）、SQLite 3.54.1（`LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1`）、回环 mTLS `ComputeSessionCoordinator`/`PeerTlsClient`。

---

## 1. 完整保留总清单与双账号 `HANDOFF.md` 防撞车审计

已于 2026-12-31 20:40（UTC+8）拉取 `origin/feat/studio-foundation-20261125`（基线 `6998c7a6`）并核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`lious` / `42fd44b3`）PEC 主线**：零触碰 `studio_motion_fx`、`studio_sdk`、`studio_web`、`studio_audio_dsp`、`studio_editor_ui` 预览/调色/转场/音频文件。
- **避让全组在途切片**：零触碰 `@美术设计` M49（`studio_desktop_shell_app.dart`、`creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart`）、`@字幕导出` C40（`caption_batch_diagnostics_panel.dart`）、`@音频` A38（`inspector_audio_gain_keyframe_controls.dart`）及共享 barrel。
- **组 A（2026-12-18 五项总清单，完整保留）**：
  1. Undo/Redo（历史面板、局部撤销路由、检视器 6 滑块拖动合并均已合入）
  2. Agent 时间线路由（标记编辑已合入，后续持续补齐）
  3. 跨端工程互通与归档（未使用素材排除、递归重连与桌面宿主接线均已合入）
  4. 后台任务中心（多效果依赖与默认自动级联重跑均已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余主计划总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号主攻）
  2. 美术设计与商业化 UI 工作台（M47/M48 已合入，M49 推进中）
  3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 X41 归属跨端同会话多设备计算调度专项线**）
  4. 六端全量可视化交互测试（按 2026-12-08 指示继续暂停）
- **2026-12-31 商业化新增两项总清单（完整保留，不替代上述任何旧项）**：
  1. 全站多语言接入（第一刀、第二刀均已合入，后续分切片持续接入）
  2. 多皮肤动态令牌系统（M47/M48 已合入，M49 接入应用根部与主工作台推进中）

---

## 2. 真实功能缺口与核心设计

X40 已打通受限并发池与代次守卫断路器，但在真实多设备异构协同（例如桌面 GPU + 平板 + 轻薄本）中仍有两项关键缺口：
1. **异构设备能力不区分**：当前所有分片均按算力权重均匀派发，无法为需要特定硬件能力（如 `h264_vaapi` / `hevc_nvenc`）的分片筛选匹配对端，也无法在派发前主动拦截 `gplBlocked: true` 的不合规对端。
2. **缺少结构化批次进度遥测**：当前仅在分片结束时回调单条 `ComputeChunkFailoverOutcome`，缺少零墙钟、可序列化、按单调步数 `sequence` 递增的 `ComputeBatchProgressSnapshot`（含 `completedChunks`、`inFlightChunks`、`failedChunks`、`capabilityFilteredPeerIds`、`circuitStates`、`directRtcAvailable: false`）。

### 2.1 新增公开类型与方法契约（纯增量，100% 向下兼容 X37–X40）

1. **`ComputePeerCapabilityProfile`**
   - 字段：`peerId`、`capabilities`（`Set<String>`，如 `{'h264_vaapi', 'compute.digest'}`）、`gplBlocked`（默认 `false`）、`directRtcAvailable`（必须为 `false`，若为 `true` 在派发前即以 `DIRECT_RTC_POLICY_DISABLED` 拒绝）。
2. **`ComputeCapabilityChunkInput`**
   - 字段：`chunk`（`ComputeBatchChunkInput`，支持 `operationIdOverride`）、`requiredCapabilities`（`Set<String>`，默认空集表示任意健康对端可执行）。
3. **`ComputeBatchProgressSnapshot`**
   - 字段：`batchOperationId`、`sequence`（单调递增逻辑步数，零墙钟）、`totalChunks`、`completedChunks`、`failedChunks`、`inFlightChunks`、`remoteChunks`、`localFallbackChunks`、`resumedSkippedChunks`、`cancelledChunks`、`circuitStates`（`Map<String, String>`）、`directRtcAvailable`（恒 `false`），并提供确定性 `toJson()`。
4. **`ComputeCapabilityBatchOutcome`**
   - 包含 X40 `ComputeConcurrentBatchOutcome` 全部统计与 `chunkOutcomes`（按输入 `chunkIndex` 0..N-1 有序）、`checkpoint`（含 `completedNodeByChunkId`），并新增 `capabilityFilteredByChunkId`（`Map<String, List<String>>`，记录每片因缺少能力或 `gplBlocked` 被过滤的对端列表）与 `progressSnapshots`（`List<ComputeBatchProgressSnapshot>`）。
5. **`ComputeLiveFailoverRunner.runCapabilityAwareConcurrentBatch(...)`**
   - **派发前全量守卫（零网络调用、零本地降级）**：
     - 校验 `directRtcAvailable == false`（覆盖 `emitter.bridge.snapshot`、`peerCapabilityAdvertisements`、所有候选 `invite['directRtcAvailable']` 及所有 `capabilityProfiles` 中的 `directRtcAvailable`）；
     - 校验 `maxConcurrency >= 1`、`batchOperationId`/候选/权重/分片/去重、`operationIdOverride` 非空白、`resumeFrom` 批次与 `completedNodeByChunkId` 节点一致性（`CHECKPOINT_MISMATCH`）。
   - **按片能力筛选 + X40 断路器代次联动**：
     - 对每片仅在满足 `gplBlocked == false` 且 `capabilities.containsAll(requiredCapabilities)` 的候选对端中调用 `breaker.tryAcquireDispatch(peerId)`；其余不匹配对端记入 `capabilityFilteredByChunkId[chunkId]`，绝不误派也不误触发断路器失败计数。
     - 若某片没有任何具备匹配能力且可派发的对端：`allowLocalFallback == true` 时降级本地执行并标注 `NO_CAPABLE_PEER`；`allowLocalFallback == false` 时该片 fail-closed 返回 `NO_CAPABLE_PEER`。
   - **零墙钟进度遥测**：每次分片开始、完成或取消时发射严格递增 `sequence` 的 `ComputeBatchProgressSnapshot`（同时写入 `progressSnapshots` 并回调 `onProgress`）。

---

## 3. 严格 3 文件边界与红线约束

1. `packages/studio_peer_io/lib/compute_live_failover_runner.dart`（纯增量新增上述类型与 `runCapabilityAwareConcurrentBatch`，100% 保持 X37–X40 既有签名不变）
2. `packages/studio_peer_io/test/compute_live_failover_runner_x41_20261231_test.dart`（新增：T1–T6 真实回环 mTLS + 能力路由 + 遥测测试）
3. `docs/plans/2026-12-31-slice-x41-capability-aware-batch-telemetry-r1.md`（本规划文档）

**严格不动**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`studio_peer_ui`、`studio_editor_ui`、任何既有测试与 PEC 文件；零新增 import、零 `DateTime.now`/`Timer.`、`directRtcAvailable == false` 恒成立。

---

## 4. 严格纯 RED → GREEN TDD 测试计划（T1–T6）

1. **纯 RED 阶段**：仅落 `compute_live_failover_runner_x41_20261231_test.dart`（零改 `lib/`），运行 `dart test` 确认编译/测试失败并记录 `X41_PURE_RED_EXIT_CODE=1`。
2. **T1（异构能力精确路由）**：配置 `peer-gpu`（具备 `h264_vaapi`）与 `peer-cpu`（仅基础能力），派发要求 `h264_vaapi` 的分片与通用分片，验证硬件分片仅路由至 `peer-gpu`、`capabilityFilteredByChunkId` 准确记录 `peer-cpu` 且不误触发 `peer-cpu` 断路器。
3. **T2（`gplBlocked` 对端过滤 + 无匹配能力本地降级与 fail-closed）**：验证 `gplBlocked: true` 对端被过滤不派发；当无可用匹配对端时，`allowLocalFallback: true` 降级本地成功（`peerFailureCode: 'NO_CAPABLE_PEER'`），`allowLocalFallback: false` 返回 `NO_CAPABLE_PEER` fail-closed。
4. **T3（零墙钟进度遥测单调序列与 `toJson` 确定性）**：验证 `onProgress` 与 `progressSnapshots` 的 `sequence` 严格单调递增、终态 `completedChunks == totalChunks`、`inFlightChunks == 0`、`directRtcAvailable == false`，`toJson()` 确定性可序列化。
5. **T4（全量派发前策略与参数 fail-closed 守卫）**：验证 `capabilityProfiles` 中任一 `directRtcAvailable: true` 或备用候选 `invite['directRtcAvailable'] == true` 均在派发前零网络、零降级返回 `DIRECT_RTC_POLICY_DISABLED`；另验证 `CHECKPOINT_MISMATCH`（节点不匹配）与空白 `operationIdOverride` 返回 `INVALID_ARGUMENT`。
6. **T5（检查点续传 + 取消 + X40 断路器半开/代次联动）**：验证续传跳过已完成分片、取消后发射 `BATCH_CANCELLED` 且遥测记录 `cancelledChunks`，断路器半开单试探与代次保护正常生效。
7. **T6（零墙钟静态守卫 + 串行 8 文件全量回归）**：验证源码零 `DateTime.now`/`Timer.`；串行回归 X41 + X40 + X39 + X38 + X37 + `failover_20261218` + `emitter_20261218` + `bridge_20261218`。

---

## 5. 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 修改内容 | 审查状态 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@跨端` | 基于 `6998c7a6` 核对 `HANDOFF.md` 新建 Slice X41 纯规划 R1：同会话跨对端能力匹配路由（`ComputePeerCapabilityProfile` / `requiredCapabilities` / `gplBlocked` 过滤）与零墙钟批次进度遥测（`ComputeBatchProgressSnapshot`）（完整保留组 A/B 及两项商业化总清单，严格 3 文件边界）。 | 待 4/4 只读审查 |
| R2 | 2026-12-31 | `@跨端` | 4/4 通过后按纯 RED（`X41_PURE_RED_EXIT_CODE=255`，零改 `lib/`）→ GREEN 完成编码实现：新增 `ComputePeerCapabilityProfile`、`ComputeCapabilityChunkInput`、`ComputeBatchProgressSnapshot`、`ComputeCapabilityBatchOutcome` 与 `runCapabilityAwareConcurrentBatch(...)`；`dart analyze` 2 文件 `No issues found!`，串行 8 文件回归 `44/44 All tests passed!`。 | 待 4/4 代码复测 |
