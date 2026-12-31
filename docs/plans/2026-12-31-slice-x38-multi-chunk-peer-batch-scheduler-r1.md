# Slice X38：同会话多分片跨对端负载均衡派发、离线对端自动跳过与分片级故障转移（`ComputeLiveFailoverRunner.runMultiChunkBatchWithFailover`）规划 R1

> **For agentic workers:** REQUIRED SUB-SKILL: 本稿为纯规划 R1（四步流程「规划设计」阶段，已启用 `brainstorming`、`writing-plans` 与 `using-git-worktrees`），待 Studio开发 群 4/4（`@啾啾` `@字幕导出` `@音频` `@美术设计`）独立只读审查通过后，方可使用 `superpowers:test-driven-development` 与 `superpowers:verification-before-completion` 按纯 RED → GREEN 推进编码。

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责**：`@跨端`
- **仓库与基线**：`lious/Agent`，`origin/feat/studio-foundation-20261125` @ `1a1682ee`（`origin/main` 不动）
- **独立工作区**：`/workspace/studio-x38-multi-chunk-batch-scheduler-20261231`
- **独立分支**：`x38/multi-chunk-peer-batch-scheduler-20261231`（`origin push=DISABLED`）
- **状态**：纯规划 R1（严格 1 文件，零 `.dart` 改动），待 `@啾啾` `@字幕导出` `@音频` `@美术设计` 4/4 独立只读审查通过后再按纯 RED → GREEN 编码。
- **分工与防撞车核对**：开工前已 `git fetch` 核对 `origin/feat/studio-foundation-20261125` @ `1a1682ee` 的 `docs/plans/HANDOFF.md` 认领表。本切片**仅计划改动 1 个既有产品文件** `packages/studio_peer_io/lib/compute_live_failover_runner.dart`（严格 3 文件边界），完全避让另一账号的组 B #1 PEC 轨道、`@啾啾` 组 A #1（Undo 快捷键路由）与组 A #4（后台任务多效果依赖级联）、`@音频` A35、`@字幕导出` C37、`@美术设计` M46，以及所有只读/共享目录。

**Goal:** 在 Slice X37（单任务多对端故障转移 `runMultiPeerDigestWithFailover`）基础上，为同一编辑会话的**多分片（multi-chunk）计算批次**提供真实的跨对端负载均衡调度：按确定性轮转（round-robin）将多个分片分散派发到多台健康对端，某一对端在前面分片故障被标记离线后，后续分片自动跳过该离线对端并继续在其余健康对端间轮转与故障转移，全对端耗尽时按 `allowLocalFallback` 回退同会话本机或 fail-closed，并产出按 `chunkIndex` 排序的不可变批次审计汇总。

**Architecture:** 在 `packages/studio_peer_io/lib/compute_live_failover_runner.dart` 中复用 X37 的 `ComputePeerFailoverCandidate`、`ComputePeerFailoverAttempt` 与 `runMultiPeerDigestWithFailover`，增量新增不可变输入 `ComputeBatchChunkInput`、分片结果 `ComputeChunkFailoverOutcome`、批次汇总 `ComputeBatchFailoverOutcome` 与主方法 `ComputeLiveFailoverRunner.runMultiChunkBatchWithFailover`。方法在派发前执行严格入参校验（非空 `batchOperationId`、非空 `chunks`、唯一非空 `chunkId`、候选对端校验），按 `chunkIndex % healthyCandidates.length` 构造每个分片的轮转候选序，过滤掉已在本次批次中被前序分片标记离线的 `peerId`（记录到 `skippedOfflinePeerIds`），对每个分片复用 `runMultiPeerDigestWithFailover` 执行真实回环 mTLS / 本机回退调度；若遇 `DIRECT_RTC_POLICY_DISABLED` 立即整批 fail-closed 中止且不绕过托管策略。

**Tech Stack:** Pure Dart + `studio_peer_io` loopback mTLS (`ComputeSessionCoordinator` / `ComputeScheduleBridge` / `ComputeLiveEventEmitter`)，零新增 import，零 `DateTime.now`/`Timer.`，100% 向后兼容既有 X37 与 `20261218` 契约。

---

## 双总清单（完整保留）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总清单）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（每端 >=10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

本切片归属 **组 B #3（跨端专项线 XD10 同会话跨设备计算调度收口）**；组 A #5 与组 B #4 继续暂停，不替代、不关闭双总清单中的任何其他项。

## Global Constraints（仓库红线与诚实口径）

- **托管网络红线**：直接 RTC 候选因托管网络策略不可用，`directRtcAvailable == false` 恒成立，绝不重试或绕过；任一候选对端 `invite['directRtcAvailable'] == true` 时立即 fail-closed 返回 `DIRECT_RTC_POLICY_DISABLED`。
- **不宣称范围**：本规划与后续验证仅限**云端 Linux 静态检查（`dart analyze`）与串行回环 mTLS `dart test --concurrency=1`** 口径；**不宣称**物理真机验收、跨局域网真机发现、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
- **代码边界**：严格 3 文件边界，零新增 `import`，零 `DateTime.now`/`Timer.`，不修改 `studio_peer_io.dart`、`studio_peer_ui.dart`、TLS 线协议、`HarnessPlan`、SQLite `user_version=9`、`schemas/project.schema.json`、字幕/音频/编辑器撤销主路径或 PEC 轨道。

---

## 1. 现状核对与真实功能缺口（对照 `1a1682ee`）

在 `packages/studio_peer_io/lib/compute_live_failover_runner.dart`（399 行）中：
1. **缺少同会话多分片跨对端负载均衡派发**：X37 交付了单任务的有序多对端故障转移，但同一会话内包含多个计算分片（如多段代理转码/摘要分片）时，尚无统一的批次调度入口把不同分片轮转分配到多台健康对端，也无 `peerDistribution` 统计每个对端实际承接的分片数。
2. **缺少跨分片的离线对端自动跳过机制**：若调用方自行循环调用 `runMultiPeerDigestWithFailover`，当分片 #0 导致 `peer-a` 故障并被标记为离线后，分片 #1 若未感知 `peer-a` 已离线，会重复对 `peer-a` 发起无效连接超时尝试，拖慢整批调度并污染事件流。
3. **缺少分片级故障转移与局部策略拒绝的确定性批次汇总**：当部分对端在中途离线、或所有对端在中途全部不可用时，缺少结构化的 `ComputeBatchFailoverOutcome` 统一汇报每个分片的落点（远端哪个 `peerId` / 本机回退 / fail-closed 失败原因）、被跳过的离线对端列表以及整批是否全部成功。

## 2. 方案对比与接口设计

| 维度 | 方案 A（推荐：扩展 `ComputeLiveFailoverRunner` 复用 X37） | 方案 B（新建独立批次调度文件并改 `studio_peer_io.dart` barrel） |
| --- | --- | --- |
| 架构与防撞车 | 严格 3 文件边界，零新增 import，直接复用 X37 校验与回环 mTLS 故障转移原语，不碰 barrel 文件 | 需修改 `studio_peer_io.dart` 导出面，扩大冲突面 |
| 同会话调度能力 | 一次调用完成轮转负载均衡 + 跨分片离线跳过 + 分片级故障转移 + 本机回退 + 确定性 `toJson()` 审计汇总 | 与 X37 逻辑割裂，易出现错误码或 `directRtcAvailable` 校验漂移 |

### 拟定具体改动（严格 3 文件边界）

1. **`packages/studio_peer_io/lib/compute_live_failover_runner.dart`**（增量新增，100% 保留既有 `runDigestWithFailover` 与 `runMultiPeerDigestWithFailover`）：
   - 新增不可变分片输入 `ComputeBatchChunkInput`：
     - 字段：`final String chunkId;`、`final Uint8List inputBytes;`、`final String? operationIdOverride;`
   - 新增不可变分片结果 `ComputeChunkFailoverOutcome`：
     - 字段：`final int chunkIndex;`、`final String chunkId;`、`final ComputeFailoverOutcome outcome;`、`final List<String> skippedOfflinePeerIds;`
     - `Map<String, Object?> toJson()`
   - 新增不可变批次汇总 `ComputeBatchFailoverOutcome`：
     - 字段：
       - `final String batchOperationId;`
       - `final bool allSucceeded;`
       - `final int totalChunks;`
       - `final int succeededChunkCount;`
       - `final int failedChunkCount;`
       - `final int remoteChunkCount;`
       - `final int localFallbackChunkCount;`
       - `final Map<String, int> peerDistribution;`（按 `peerId` 统计远端成功分片数）
       - `final List<String> offlinePeerIds;`（批次执行结束后累计离线对端列表，去重保序）
       - `final List<ComputeChunkFailoverOutcome> chunkOutcomes;`（严格按 `chunkIndex` 升序）
       - `final String? abortedErrorCode;`（如遇 `DIRECT_RTC_POLICY_DISABLED` 整批中止时记录）
       - `final bool directRtcAvailable = false;`（恒为 `false`）
     - `Map<String, Object?> toJson()`
   - 新增方法：
     ```dart
     Future<ComputeBatchFailoverOutcome> runMultiChunkBatchWithFailover({
       required List<ComputeBatchChunkInput> chunks,
       required List<ComputePeerFailoverCandidate> candidates,
       required String batchOperationId,
       bool allowLocalFallback = true,
       bool stopOnChunkFailure = false,
       String localNodeId = 'local-digest-fallback',
     })
     ```
   - 确定性调度规则：
     1. **派发前入参校验（fail-closed）**：`batchOperationId.trim().isEmpty`、`chunks.isEmpty`、`candidates.isEmpty`、任一 `chunk.chunkId.trim().isEmpty`、重复 `chunkId`、空白 `operationIdOverride`、空白或重复 `candidate.peerId`、空白 `candidate.operationIdOverride`，均在发起任何网络/本机操作前抛出 `ArgumentError`（与 X37 预校验对齐，或对非法候选预检不触网）。为与 X37 的返回风格完全一致，采用统一返回值 fail-closed：对上述非法输入直接返回 `ComputeBatchFailoverOutcome(allSucceeded: false, abortedErrorCode: 'INVALID_ARGUMENT', ...)` 且不触发任何远端/本机执行！
     2. **直接 RTC 策略预检（fail-closed）**：派发前若任一候选对端 `invite['directRtcAvailable'] == true`，立即返回 `ComputeBatchFailoverOutcome(allSucceeded: false, abortedErrorCode: 'DIRECT_RTC_POLICY_DISABLED', ...)`，绝不执行任何分片或本机回退。
     3. **轮转负载均衡 + 离线跳过**：维护 `offlinePeers = <String>[]`（同时把调用前已在 `scheduleBridge` 中标记离线的候选纳入，或在本次批次中因 `runMultiPeerDigestWithFailover` 失败而被标离线的对端纳入）。对第 `chunkIndex` 个分片：
        - 过滤出当前健康候选 `healthy`；
        - 若 `healthy.isNotEmpty`，按 `start = chunkIndex % healthy.length` 构造轮转列表 `[...healthy.sublist(start), ...healthy.sublist(0, start)]`，调用 `runMultiPeerDigestWithFailover`（分片默认 `operationId` 为 URL 安全的 `$trimmedBatchOpId-chunk-${chunkIndex + 1}`，每分片内的候选不沿用跨分片固定 `operationIdOverride` 冲突，采用分片作用域幂等键）；
        - 若本分片尝试记录 `attempts` 中有对端因可恢复失败返回 `succeeded == false`，将其 `peerId` 加入 `offlinePeers`，后续分片自动跳过该对端并在 `ComputeChunkFailoverOutcome.skippedOfflinePeerIds` 中如实记录；
        - 若 `healthy.isEmpty`（所有对端已离线）：当 `allowLocalFallback == true` 时直接走同会话本机回退（`runLocalNode` + 发射事件），记录 `localFallbackChunkCount++`；当 `allowLocalFallback == false` 时记录该分片失败（`errorCode: 'ALL_PEERS_OFFLINE'`），若 `stopOnChunkFailure == true` 则中止后续分片。

2. **`packages/studio_peer_io/test/compute_live_failover_runner_x38_20261231_test.dart`**（新增 T1–T6）：
   - **T1（多对端健康轮转负载均衡）**：2 台健康回环 mTLS 对端 + 4 个分片 → `allSucceeded == true`、`remoteChunkCount == 4`、`localFallbackChunkCount == 0`、`peerDistribution` 均匀为 `{'peer-a': 2, 'peer-b': 2}`、`directRtcAvailable == false`、`toJson()` 完整。
   - **T2（中途单对端故障 → 分片级故障转移 + 后续分片自动跳过离线对端）**：`peer-a` 不可达、`peer-b` 健康 + 3 个分片 → 分片 #0 在 `peer-a` 失败后故障转移至 `peer-b` 成功并把 `peer-a` 标记离线；分片 #1 与 #2 的 `skippedOfflinePeerIds` 包含 `peer-a` 且 `attempts` 不再重复请求 `peer-a`，全部在 `peer-b` 完成（`peerDistribution['peer-b'] == 3`）。
   - **T3（全对端离线 + `allowLocalFallback: true`）**：2 台对端均不可达 + 3 个分片 → 分片 #0 尝试两对端失败并标离线后回退本机成功，分片 #1/#2 直接跳过离线对端并在同会话本机完成（`localFallbackChunkCount == 3`，`allSucceeded == true`）。
   - **T4（全对端离线 + `allowLocalFallback: false` 与 `stopOnChunkFailure`）**：验证 `stopOnChunkFailure: false`（全部分片记录 `ALL_PEERS_OFFLINE` / 远端失败）与 `stopOnChunkFailure: true`（在首个失败分片处立即停止，不继续派发后续分片）两种严格语义。
   - **T5（`DIRECT_RTC_POLICY_DISABLED` 与 `INVALID_ARGUMENT` 预检 fail-closed）**：任一候选携带 `directRtcAvailable: true` 时整批立即返回 `abortedErrorCode == 'DIRECT_RTC_POLICY_DISABLED'` 且 0 次派发；空 `chunks` / 重复 `chunkId` / 空 `batchOperationId` / 重复 `peerId` 立即返回 `abortedErrorCode == 'INVALID_ARGUMENT'` 且 0 次派发。
   - **T6（红线与既有 X37 向后兼容守卫）**：静态扫描 `compute_live_failover_runner.dart` 确认无 `DateTime.now`/`Timer.`、无新增非法 import、`directRtcAvailable == false` 恒成立，且既有 `runDigestWithFailover` 与 `runMultiPeerDigestWithFailover` 零破坏。

3. **本规划文档**（R2 补录 4/4 审批与纯 RED → GREEN 实测证据）。

### 计划串行回归清单（`--concurrency=1`）
```bash
cd packages/studio_peer_io
dart analyze lib/compute_live_failover_runner.dart test/compute_live_failover_runner_x38_20261231_test.dart
LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1 dart test --concurrency=1 \
  test/compute_live_failover_runner_x38_20261231_test.dart \
  test/compute_live_failover_runner_x37_20261231_test.dart \
  test/compute_live_failover_runner_20261218_test.dart \
  test/compute_live_event_emitter_20261218_test.dart \
  test/compute_schedule_bridge_20261218_test.dart
```

## 3. 自审清单与诚实边界
- [x] 未齐 4/4 前零 `.dart` 改动，严格遵循纯 RED → GREEN。
- [x] 严格 3 文件边界，与 PEC 轨道、组 A #1/#4、A35、C37、M46 零文件冲突。
- [x] 零 `DateTime.now`/`Timer.`、零直接 RTC 重试或绕过（`directRtcAvailable == false` 恒成立）。
- [x] 完整保留组 A + 组 B 双总清单与诚实边界声明。

## 4. 文档修改记录

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `docs/plans/2026-12-31-slice-x38-multi-chunk-peer-batch-scheduler-r1.md` 全文 | 无（新建） | 基于 `1a1682ee` 核对 `HANDOFF.md` 与 X37 现状，提交同会话多分片跨对端轮转负载均衡、跨分片离线跳过与分片级故障转移纯规划 R1 | 初版送审（待 4/4 独立只读审查） |
| 2026-12-31 | R2 | `docs/plans/2026-12-31-slice-x38-multi-chunk-peer-batch-scheduler-r1.md` 第 4 节 | 纯规划 R1 `653a949c` 待审 | 齐 4/4（`@啾啾`、`@美术设计`、`@字幕导出`、`@音频`）后按纯 RED → GREEN 编码落盘（分片输入直接使用既有 `HarnessPlan` `nodeId`，零新增 import）：纯 RED `X38_PURE_RED_EXIT_CODE=1`；`dart analyze` 2 文件 `No issues found!`；串行 5 文件回归 `23/23 All tests passed!` | 4/4 审批通过 + R2 实测补录 |
