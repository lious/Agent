# XD10 Batch 24 纯文档规划：同会话跨端计算节点隔离退避与安全重准入规划器（`ComputeSessionPeerQuarantinePlanner`）

> **For agentic workers:** REQUIRED SUB-SKILL: Use `test-driven-development` and `verification-before-completion` when implementing after 4/4 peer approval. Steps use checkbox (`- [ ]`) syntax for tracking.

- **日期**：2026-12-19（UTC+8）
- **责任助手**：跨端
- **基线提交**：`9ba0c638`（`feat/studio-foundation-20261125`，已含 XD10 Batch 23 `92b619cc`）
- **状态**：纯文档规划（待四方审核 4/4 ✅ 后另开独立编码分支按先红后绿 TDD 实现）
- **目标**：在 Batch 23 `ComputeSessionLeaseWatchdog` 的心跳/分片租约过期裁决之后，补齐**无状态、纯 Dart Web-safe、确定性单调时钟驱动的节点隔离退避、试用期降额重准入（Probation）与人工阻断（Manual Hold）规划器**，防止抖动节点（flapping peer）在单次心跳恢复后立刻重新抢占满额分片导致租约震荡。

---

## 一、现状与痛点（对照主线 `9ba0c638` 实码）

主线 `9ba0c638` 已落地：
- `packages/studio_peer_ui/lib/compute_session_lease_watchdog.dart`（Batch 23）：产出 `ComputeSessionLeaseWatchdogReport`（含 `sessionId`、`workloadId`、`nowMs`、`peerVerdicts`、`evacuatedPeerIds`、`expiredLeaseJobIds`、`drainPlan`、`watchdogSha256`）与 `ComputePeerWatchdogVerdict`（`peerId`、`health: ComputePeerLeaseHealth`、`heartbeatAgeMs`、`expiredJobIds`、`shouldEvacuate`）；
- `packages/studio_peer_ui/lib/compute_capability_router.dart`：提供 `ComputePeerCapabilityProfile`（含 `peerId`、`online`、`acceptsRemoteJobs`、`hasLgplHardwareLane`、`hasLgplCpuLane`、`gplBlocked`、`activeJobs`、`maxConcurrentJobs`、`realDeviceVerified`）；
- `packages/studio_peer_ui/lib/compute_session_peer_drain_planner.dart`（Batch 18）与 `compute_session_multi_workload_scheduler.dart`（Batch 19）：直接消费 `List<ComputePeerCapabilityProfile>` 进行分片排程与改派。

**当前缺口**：
1. 看门狗触发驱逐（`shouldEvacuate == true`）后，若同一台移动/桌面设备因 Wi-Fi 抖动或温控降频反复掉线又迅速补发一次心跳，现有调度层缺少**指数退避冷却（Exponential Backoff Cooldown）**与**试用期并发上限裁剪（Probation Cap）**；
2. 连续多次被驱逐的异常节点缺少**人工阻断锁定（`manualHold`）**，容易在会话内持续制造无效改派与本地回退抖动；
3. 需要保持纯函数无状态（零 `DateTime.now()`、零 `Timer`、零可变全局状态），通过显式输入 `priorHistories` → 输出 `nextHistories` 与 `schedulablePeers` + `quarantineSha256`，直接串联 Batch 23 与 Batch 14/18/19 调度器。

---

## 二、方案对比与选型

| 维度 | 方案 A（推荐）：独立纯 Dart 子库 `compute_session_peer_quarantine_planner.dart` | 方案 B：直接修改 `compute_session_lease_watchdog.dart`（Batch 23）追加状态机 |
|---|---|---|
| 改动与回归风险 | 仅新增 1 个独立纯 Dart 子库 + 1 个 TDD 测试文件，不动 `studio_peer_ui.dart` barrel，零改动已验收 Batch 14–23 文件 | 改动刚合入的 Batch 23 文件，扩大既有 33/33 看门狗测试的回归与冲突面 |
| 职责边界 | 看门狗专职「单拍心跳/租约违约检测 + 排空」，隔离规划器专职「跨拍退避冷却 + 试用期降额 + 人工阻断 + 可调度节点裁剪」 | 单文件耦合租约检测、排空与多拍退避策略，接口膨胀 |
| Web-safe 与确定性 | 严格沿用 Batch 23 的显式单调时钟 `watchdogReport.nowMs` 与纯整数指数退避，零浮点误差 | 同左 |

**采用方案 A**。

---

## 三、全局约束与红线（不可违背）

1. **纯 Dart Web-safe**：新增子库仅允许导入 `dart:convert`、`dart:math`（仅 `min`）、`package:crypto/crypto.dart`、`package:studio_peer_ui/compute_capability_router.dart`、`package:studio_peer_ui/compute_session_lease_watchdog.dart`；严禁出现 `dart:io`、`dart:ffi`、`package:flutter/`、`studio_peer_io`、`studio_editor_ui`、`DateTime.now`、`Timer.`；
2. **文件边界**：仅新增：
   - `packages/studio_peer_ui/lib/compute_session_peer_quarantine_planner.dart`
   - `packages/studio_peer_ui/test/compute_session_peer_quarantine_planner_20261219_test.dart`
   - 更新本规划文档（追加编码阶段 R2 实测记录）
   严禁改动 `packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、Batch 14–23 既有文件、`packages/studio_peer_io/`、`packages/studio_editor_ui/`、字幕、音频、`native/`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试，零新依赖；
3. **三项不可关闭诚实锁**（固定常量 getter 并写入 `toJson()`）：
   - `directRtcAvailable == false`（托管网络策略下直接 RTC 不可用，绝不重试或绕过）
   - `verifiedOnLinuxOnly == true`（仅限云端 Linux 本机纯 Dart 验证）
   - `sixPlatformHardwareVerified == false`（未完成六端真机或实网验收，不宣称全平台完成）。

---

## 四、核心数据结构与确定性状态机设计

### 4.1 数据类型（`packages/studio_peer_ui/lib/compute_session_peer_quarantine_planner.dart`）

1. **`enum ComputePeerAdmissionState`**：
   - `eligible`：正常可调度，保留节点原始 `maxConcurrentJobs`；
   - `probation`：冷却期结束后的观察试用态，可重新参与调度，但并发上限被裁剪为 `min(peer.maxConcurrentJobs, policy.probationMaxConcurrentJobs)`，需连续达到 `requiredHealthyHeartbeatsForReadmission` 次健康心跳后恢复 `eligible`；
   - `quarantined`：处于指数退避冷却期内，禁止参与调度（`effectiveMaxConcurrentJobs == 0`），不出现在 `schedulablePeers`；
   - `manualHold`：连续驱逐次数达到 `maxEvacuationsBeforeManualHold`，锁定人工介入态（`effectiveMaxConcurrentJobs == 0`），**即便后续心跳健康也不得自动解除**。

2. **`final class ComputePeerQuarantinePolicy`**：
   - `final int baseCooldownMs`（必须 `> 0`）
   - `final int maxCooldownMs`（必须 `>= baseCooldownMs`）
   - `final int requiredHealthyHeartbeatsForReadmission`（必须 `>= 1`）
   - `final int maxEvacuationsBeforeManualHold`（必须 `>= 1`）
   - `final int probationMaxConcurrentJobs`（必须 `>= 1`）
   - 提供 `toJson()`。

3. **`final class ComputePeerQuarantineHistory`**（跨拍纯函数状态载体）：
   - `final String peerId`
   - `final int consecutiveEvacuations`（`>= 0`）
   - `final int consecutiveHealthyHeartbeats`（`>= 0`）
   - `final int? quarantinedUntilMs`（`null` 或 `>= 0`）
   - `final int? lastEvacuatedAtMs`（`null` 或 `>= 0`）
   - 提供 `toJson()`。

4. **`final class ComputePeerAdmissionDecision`**（按 `peerId` 字典序排列）：
   - `final String peerId`
   - `final ComputePeerAdmissionState state`
   - `final int consecutiveEvacuations`
   - `final int consecutiveHealthyHeartbeats`
   - `final int? quarantinedUntilMs`
   - `final int remainingCooldownMs`（`>= 0`）
   - `final int effectiveMaxConcurrentJobs`（`>= 0`）
   - 提供 `toJson()`。

5. **`final class ComputeSessionPeerQuarantineReport`**：
   - `static const String schemaId = 'studio.computeSessionPeerQuarantineReport.v1'`
   - `final String sessionId`、`final String workloadId`、`final int nowMs`、`final String sourceWatchdogSha256`
   - `final ComputePeerQuarantinePolicy policy`
   - `final List<ComputePeerAdmissionDecision> decisions`（不可变，按 `peerId` 升序）
   - `final List<ComputePeerQuarantineHistory> nextHistories`（不可变，按 `peerId` 升序，供下一拍原样回灌）
   - `final List<String> eligiblePeerIds`、`final List<String> probationPeerIds`、`final List<String> quarantinedPeerIds`、`final List<String> manualHoldPeerIds`（均不可变升序）
   - `final List<ComputePeerCapabilityProfile> schedulablePeers`（不可变，按 `peerId` 升序；仅包含 `eligible` 与 `probation` 节点，且 `probation` 节点的 `maxConcurrentJobs` 替换为 `effectiveMaxConcurrentJobs`，其余能力/合规/在线字段原样保留、绝不伪造）
   - `final String quarantineSha256`（64 位小写 hex，覆盖规范 JSON 载荷与三项诚实锁）
   - 三项不可关闭诚实锁 getter + `toJson()`。

### 4.2 Fail-Closed 输入校验

`ComputeSessionPeerQuarantinePlanner.evaluate({required ComputeSessionLeaseWatchdogReport watchdogReport, required List<ComputePeerCapabilityProfile> peers, List<ComputePeerQuarantineHistory> priorHistories = const <ComputePeerQuarantineHistory>[], required ComputePeerQuarantinePolicy policy})`：
- `policy` 任一阈值非法（`baseCooldownMs <= 0`、`maxCooldownMs < baseCooldownMs`、`requiredHealthyHeartbeatsForReadmission < 1`、`maxEvacuationsBeforeManualHold < 1`、`probationMaxConcurrentJobs < 1`）→ 抛 `ArgumentError`；
- `peers` 为空、含空/空白 `peerId`、重复 `peerId` 或 `maxConcurrentJobs < 0` → 抛 `ArgumentError`；
- `watchdogReport.peerVerdicts` 中出现未注册于 `peers` 的 `peerId` → 抛 `ArgumentError`；
- `priorHistories` 中含空/重复/未知 `peerId`、负计数值/负时间戳、或 `lastEvacuatedAtMs != null && lastEvacuatedAtMs > watchdogReport.nowMs`（时钟倒流）→ 抛 `ArgumentError`。

### 4.3 逐节点确定性状态转移规则（按 `peerId` 升序）

记 `nowMs = watchdogReport.nowMs`，`prior` 为该节点的历史记录（缺省全 0 / `null`），`verdict` 为 `watchdogReport.peerVerdicts` 中对应裁决：

1. **已处于 `manualHold`**（`prior.consecutiveEvacuations >= policy.maxEvacuationsBeforeManualHold`）：
   - 保持 `manualHold`，`effectiveMaxConcurrentJobs = 0`，`quarantinedUntilMs = null`，`remainingCooldownMs = 0`，`nextHealthy = 0`；
   - 若本拍 `verdict?.shouldEvacuate == true`，`nextEvacuations = prior.consecutiveEvacuations + 1` 且 `lastEvacuatedAtMs = nowMs`；否则保留原值。
2. **本拍触发驱逐**（`verdict?.shouldEvacuate == true`）：
   - `nextEvacuations = prior.consecutiveEvacuations + 1`，`nextHealthy = 0`，`lastEvacuatedAtMs = nowMs`；
   - 若 `nextEvacuations >= policy.maxEvacuationsBeforeManualHold`：进入 `manualHold`，`quarantinedUntilMs = null`，`remainingCooldownMs = 0`，`effectiveMaxConcurrentJobs = 0`；
   - 否则进入 `quarantined`：采用安全防溢出整数指数退避计算 `cooldownMs = min(policy.maxCooldownMs, policy.baseCooldownMs * 2^(nextEvacuations - 1))`（逐次翻倍并在达到 `maxCooldownMs` 时立即截断，避免位运算溢出），`quarantinedUntilMs = nowMs + cooldownMs`，`remainingCooldownMs = cooldownMs`，`effectiveMaxConcurrentJobs = 0`。
3. **本拍未触发驱逐**（`verdict == null || !verdict.shouldEvacuate`）：
   - **仍在冷却期内**（`prior.quarantinedUntilMs != null && nowMs < prior.quarantinedUntilMs!`）：
     - 保持 `quarantined`，`remainingCooldownMs = prior.quarantinedUntilMs! - nowMs`，`nextEvacuations = prior.consecutiveEvacuations`，`nextHealthy = 0`（冷却期内收到的健康心跳不计入试用期毕业），`effectiveMaxConcurrentJobs = 0`。
   - **无活动冷却期**（`prior.quarantinedUntilMs == null || nowMs >= prior.quarantinedUntilMs!`）：
     - 若 `prior.consecutiveEvacuations == 0`：保持 `eligible`，`nextEvacuations = 0`，`nextHealthy = (verdict?.health == ComputePeerLeaseHealth.healthy) ? prior.consecutiveHealthyHeartbeats + 1 : prior.consecutiveHealthyHeartbeats`，`quarantinedUntilMs = null`，`remainingCooldownMs = 0`，`effectiveMaxConcurrentJobs = peer.maxConcurrentJobs`；
     - 若 `prior.consecutiveEvacuations > 0`（刚走出冷却期或已在试用期）：
       - 仅当 `verdict?.health == ComputePeerLeaseHealth.healthy` 时 `nextHealthy = prior.consecutiveHealthyHeartbeats + 1`，否则保留 `prior.consecutiveHealthyHeartbeats`；
       - 若 `nextHealthy >= policy.requiredHealthyHeartbeatsForReadmission`：**试用期毕业**，恢复 `eligible`，`nextEvacuations = 0`，`nextHealthy = 0`，`quarantinedUntilMs = null`，`remainingCooldownMs = 0`，`effectiveMaxConcurrentJobs = peer.maxConcurrentJobs`；
       - 否则：进入/维持 `probation`，`nextEvacuations = prior.consecutiveEvacuations`，`quarantinedUntilMs = null`，`remainingCooldownMs = 0`，`effectiveMaxConcurrentJobs = min(peer.maxConcurrentJobs, policy.probationMaxConcurrentJobs)`。

---

## 五、先红后绿 TDD 测试矩阵（T1–T4）

编码阶段将在 `packages/studio_peer_ui/test/compute_session_peer_quarantine_planner_20261219_test.dart` 严格先写红灯测试再实现最小代码转绿：

- [ ] **T1（正常全健康基线 + 确定性 SHA-256 + 三项诚实锁）**：
  - 所有节点在 Batch 23 看门狗报告中为 `healthy` 且无历史驱逐；
  - 断言全部节点为 `eligible`，`schedulablePeers` 保留原始 `maxConcurrentJobs` 与能力字段，重复调用 `quarantineSha256` 完全一致，三项诚实锁（`directRtcAvailable == false`、`verifiedOnLinuxOnly == true`、`sixPlatformHardwareVerified == false`）完整且 `toJson()` 字段精确。
- [ ] **T2（单次驱逐 → 冷却期封锁 → 冷却结束进入 `probation` 降额 → 连续健康心跳毕业恢复 `eligible`）**：
  - 第 1 拍（`nowMs = 10000`）：`peer-a`（`maxConcurrentJobs = 4`）因心跳超时被驱逐 → 进入 `quarantined`，`quarantinedUntilMs = 20000`，从 `schedulablePeers` 剔除；
  - 第 2 拍（`nowMs = 15000`）：即便 `peer-a` 心跳恢复 `healthy`，因仍在冷却期，保持 `quarantined`（`remainingCooldownMs = 5000`，`consecutiveHealthyHeartbeats = 0`）；
  - 第 3 拍（`nowMs = 20000`）：冷却期满且收到第 1 次健康心跳（`requiredHealthyHeartbeatsForReadmission = 2`）→ 进入 `probation`，出现在 `schedulablePeers` 但 `maxConcurrentJobs` 被裁剪为 `probationMaxConcurrentJobs = 1`；
  - 第 4 拍（`nowMs = 25000`）：收到第 2 次连续健康心跳 → 毕业恢复 `eligible`，`consecutiveEvacuations` 清零，`schedulablePeers` 恢复原始 `maxConcurrentJobs = 4`。
- [ ] **T3（抖动节点指数退避翻倍上限 + 达阈值锁定 `manualHold` 且健康心跳无法自动解锁）**：
  - 配置 `baseCooldownMs = 10000`、`maxCooldownMs = 15000`、`maxEvacuationsBeforeManualHold = 3`；
  - 第 1 次驱逐 `cooldownMs = 10000`；第 2 次驱逐翻倍受 `maxCooldownMs` 截断为 `15000`；第 3 次驱逐进入 `manualHold`（`effectiveMaxConcurrentJobs = 0`）；
  - 后续在 `nowMs` 前进后连续输入多次 `healthy` 心跳，断言 `peer-a` 始终维持 `manualHold` 且不出现在 `schedulablePeers`。
- [ ] **T4（Fail-Closed 输入校验全覆盖）**：
  - 非法 `policy`（`baseCooldownMs <= 0`、`maxCooldownMs < baseCooldownMs`、`probationMaxConcurrentJobs < 1`）；
  - 空 `peers`、重复 `peerId`、未知 `priorHistory.peerId`、负计数/时钟倒流（`lastEvacuatedAtMs > watchdogReport.nowMs`）；
  - 均精确抛出 `ArgumentError`。

---

## 六、验证与验收计划（仅限云端 Linux 本地纯 Dart）

编码完成后须执行并附实测输出：
1. 静态边界扫描 `rg 'dart:io|dart:ffi|package:flutter/|studio_peer_io|studio_editor_ui|DateTime\.now|Timer\.'` 新增 2 个文件：**0 命中**；
2. `dart analyze` 新增 2 个文件：**`No issues found!`**；
3. `packages/studio_peer_ui` 下 `flutter test --no-pub test/compute_session_*.dart` 全量回归通过（含 Batch 24 T1–T4）；
4. 核验 `git status` 干净、`remote.origin.pushurl = DISABLED`、未推送、不动 `studio_peer_ui.dart` barrel。

---

## 七、自审修改记录

- **R1（2026-12-19 02:42 UTC+8，跨端自审）**：
  - 对照主线 `9ba0c638` 实码核对 `ComputePeerCapabilityProfile` 字段名确认为 `maxConcurrentJobs`（而非 `maxConcurrentChunks`），统一全文档命名为 `probationMaxConcurrentJobs` / `effectiveMaxConcurrentJobs`；
  - 补充防溢出整数指数退避计算规则（逐次翻倍并在达到 `maxCooldownMs` 时截断），消除大驱逐次数下的位移溢出风险；
  - 明确冷却期内健康心跳不计入 `consecutiveHealthyHeartbeats`，且 `manualHold` 不可通过自动健康心跳解除，消除状态机二义性；
  - 扫描全文档零占位符（无 TBD/TODO），纯文档单文件提交，未触碰任何产品或测试代码。
- **R2（2026-12-19 02:55 UTC+8，编码与实测落地）**：
  - 按四方 4/4 ✅ 审核通过的方案 A 及 @啾啾 非阻塞建议，基于最新主线 `9ba0c638` 独立编码分支 `kuaduan/cross-platform-batch24-20261219` 按先红后绿 TDD 完成落地：
    1. 新增 `packages/studio_peer_ui/lib/compute_session_peer_quarantine_planner.dart`（纯 Dart Web-safe，零新依赖，不动 `studio_peer_ui.dart` barrel）；
    2. 新增 `packages/studio_peer_ui/test/compute_session_peer_quarantine_planner_20261219_test.dart`（T1–T4 全覆盖，并补齐同拍重复评估幂等性与 `probation` 写回 `schedulablePeers` 时保留其余能力字段断言）；
  - 云端 Linux 本地实测实证（仅限云端 Linux 本机纯 Dart 验证，直接 RTC 仍不可用，不宣称六端真机或实网验收）：
    - 先红后绿 TDD：编码前运行测试确认因缺失产品文件编译失败 RED；
    - 静态扫描 `dart:io|dart:ffi|package:flutter/|studio_peer_io|studio_editor_ui|DateTime\.now|Timer\.`：**0 命中**；
    - `dart analyze` 新增 2 个 `.dart` 文件：**`No issues found!`**；
    - `packages/studio_peer_ui` 下 `flutter test --no-pub test/compute_session_*.dart`：**37/37 全部通过**（含 Batch 24 T1–T4）。
