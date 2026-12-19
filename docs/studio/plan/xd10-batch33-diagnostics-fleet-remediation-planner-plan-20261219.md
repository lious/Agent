# XD10 Batch 33 纯文档规划：多端诊断车队处置规划器（`ComputeSessionDiagnosticsFleetRemediationPlanner`）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development and superpowers:verification-before-completion when implementing after 4/4 peer approval.

- **日期 / 基线**：2026-12-19 / `27ca134c`（已含 XD10 Batch 30 `56725be7`、Batch 31 `234899c8`、Batch 32 `830957f6`、UI Batch 34 `5e8375d0`、PEC G35 `27ca134c`）
- **责任域**：跨端（`packages/studio_peer_ui/` 纯 Dart Web 安全独立子库，只读消费 Batch 32 `ComputeSessionDiagnosticsFleetSummary`，不改动既有 `compute_session_diagnostics_*` 文件与 barrel）
- **验证口径**：仅限云端 Linux 本机 Dart/Flutter 单测与静态门禁口径；不宣称 Web/macOS/Windows/iOS/Android 六端真机验收；`I-016～I-019` 保持 `planned`、`I-020` 保持 `partial`；`directRtcAvailable == false`（托管网络策略下直接 RTC 候选不可用）永久锁定。

---

## 1. 目标与背景
XD10 Batch 25 → 29 → 30 → 31 → 32 已形成完整的同会话多端诊断纯 Dart Web 安全链路：
- 本地诊断快照（`ComputeSessionDiagnosticsAdapter`）→ 遥测发射（`ComputeSessionTelemetryEmitter`）→ 线协议编码与 SHA-256 防篡改校验（`ComputeSessionDiagnosticsWireCodec`）→ 多发送方单调防重放接收（`ComputeSessionDiagnosticsRemoteReceiver`）→ 车队健康度与活性聚合（`ComputeSessionDiagnosticsFleetAggregator` → `ComputeSessionDiagnosticsFleetSummary`）。

当前缺少的是**消费 `ComputeSessionDiagnosticsFleetSummary` 并输出确定性、可审计、fail-closed 的处置规划层**：当车队出现 `policyViolationCount > 0`（如伪造 `directRtcAvailable == true`）、`receiverClosed == true`、节点 `clockSkewed` 或 `stale` 时，协调器与未来主壳 UI 需要统一、可哈希验真的处置动作清单与就绪态判定，而不是让各调用方各自散落 `if/else` 解释。

本批（XD10 Batch 33）新增纯 Dart Web 安全独立子库 `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_remediation_planner.dart`，零副作用、零系统时钟依赖、零触碰既有文件。

---

## 2. 方案对比

| 方案 | 做法 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（推荐）** | 新增纯 Dart Web 安全独立子库 `packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_remediation_planner.dart`，提供 `ComputeSessionFleetRemediationPlanner` 与不可变 `ComputeSessionFleetRemediationPlan`（含 canonical JSON + SHA-256 `planDigest`），只读消费 `ComputeSessionDiagnosticsFleetSummary` | 单一职责、纯函数可复现、零改动 Batch 32 及 `studio_peer_ui.dart` barrel，可直接供协调器与后续 UI 条只读消费 | 新增 1 个子库与 1 份单测 | **采纳** |
| **方案 B** | 直接在 `compute_session_diagnostics_fleet_aggregator.dart` 中塞入处置规划逻辑 | 少 1 个文件 | 混淆「聚合观测」与「策略处置」，且改动已合入的 Batch 32 稳定文件，增加回归风险 | 拒绝 |
| **方案 C** | 在 `studio_peer_io/` 中结合真实 socket/timer 自动驱逐节点 | 看似一步到位 | 破坏纯 Dart Web 安全边界、引入 `dart:io`/`Timer.`，且在无真机多端网络条件下无法诚实验证 | 拒绝 |

---

## 3. 详细设计与公开契约（方案 A）

### 3.1 目标文件
- 新增：`packages/studio_peer_ui/lib/compute_session_diagnostics_fleet_remediation_planner.dart`
- 新增测试：`packages/studio_peer_ui/test/compute_session_diagnostics_fleet_remediation_planner_20261219_test.dart`
- 绝不改动：`packages/studio_peer_ui/lib/studio_peer_ui.dart` barrel、`compute_session_diagnostics_fleet_aggregator.dart`、`packages/studio_editor_ui/`、`packages/studio_peer_io/`、`studio_document/`、`studio_sdk/`、`native/`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/` 及冻结测试。

### 3.2 公开枚举与不可变模型
1. **`ComputeFleetRemediationReadiness`**：
   - `idle`：`summary.fleetHealth == empty` 且 `!summary.receiverClosed`（零伪造动作）
   - `ready`：`summary.fleetHealth == healthy` 且 `!summary.receiverClosed` 且 `summary.policyViolationCount == 0`（动作列表为空）
   - `actionRequired`：存在 `stale` / `clockSkewed` / `receiverClosed` 等非策略违例退化项
   - `blockedByPolicy`：`summary.policyViolationCount > 0` 或任意节点 `peer.hasPolicyViolation == true`（fail-closed 最高优先阻断）
2. **`ComputeFleetRemediationSeverity`**：
   - `critical`（权重 3）、`warning`（权重 2）、`info`（权重 1）
3. **`ComputeFleetRemediationActionKind`**：
   - `quarantinePolicyViolator`（`critical`，原因码 `POLICY_VIOLATION`）：节点 `hasPolicyViolation == true`（含伪造 `directRtcAvailable == true`）时触发，fail-closed 隔离并禁止调度，不绕过托管网络策略；
   - `rebuildReceiver`（`critical`，原因码 `RECEIVER_CLOSED`）：会话级动作（`targetPeerId: null`），当 `summary.receiverClosed == true` 时触发；
   - `resyncPeerClock`（`warning`，原因码 `CLOCK_SKEWED`）：节点 `liveness == clockSkewed` 时触发；
   - `evictOrProbeStalePeer`（`warning`，原因码 `PEER_STALE`）：节点 `liveness == stale` 时触发，给出无副作用的探活/驱逐建议（对应远端接收器 `evictSender` 契约，不直接修改状态）。
4. **`ComputeFleetRemediationAction`**（`final class`）：
   - 字段：`actionKind`、`severity`、`reasonCode`、`targetPeerId`（`String?`，会话级动作时为 `null`）、`observedSequenceNumber`（`int?`）、`observedAgeMs`（`int?`）、`recommendedDirective`（纯文本确定性指令码，如 `QUARANTINE_AND_REJECT_DISPATCH` / `REBUILD_REMOTE_RECEIVER` / `RECALIBRATE_MONOTONIC_CLOCK` / `PROBE_OR_EVICT_STALE_SENDER`）
   - `toJson()`：固定键序输出。
5. **`ComputeSessionFleetRemediationPlan`**（`final class`）：
   - `static const String schemaId = 'studio.computeSessionFleetRemediationPlan.v1';`
   - 字段：`schemaVersion`、`sessionId`、`sourceSummaryDigest`（绑定输入 `summary.summaryDigest`）、`evaluatedAtMs`（直接继承 `summary.evaluatedAtMs`，零 `DateTime.now()`）、`readiness`、`directRtcAvailable`（硬锁 `bool get directRtcAvailable => false;`）、`criticalActionCount`、`warningActionCount`、`totalActionCount`、`actions`（`List.unmodifiable`）、`planDigest`（canonical JSON 体的 SHA-256 hex）
   - `toJson()`：包含全部规范字段 + `planDigest`。

### 3.3 规划器方法与确定性排序规则
`final class ComputeSessionDiagnosticsFleetRemediationPlanner`（无状态 `const` 构造）：
- `ComputeSessionFleetRemediationPlan plan(ComputeSessionDiagnosticsFleetSummary summary)`
- **确定性动作排序**：
  1. `severity` 降序（`critical` → `warning` → `info`）；
  2. `targetPeerId` 字典序升序（会话级 `null` 排在非空 `peerId` 之前，确保会话级 `RECEIVER_CLOSED` 位置确定）；
  3. `actionKind.name` 字典序升序。
- **防篡改与一致性校验**：
  - 若同一节点同时 `hasPolicyViolation == true` 且 `liveness == stale`（或 `clockSkewed`），两条动作均显式保留（`quarantinePolicyViolator` 排在前面），不静默吞掉次级退化信号；
  - `readiness` 在任意 `policyViolationCount > 0` 或任意 `peer.hasPolicyViolation` 时一律 fail-closed 为 `blockedByPolicy`；即使 `summary.fleetHealth` 为 `empty`，只要 `summary.receiverClosed == true`，仍输出 `rebuildReceiver` 并将 `readiness` 置为 `actionRequired`（绝不误报 `idle`）。

---

## 4. 严格先红后绿 TDD 与验证计划

测试文件：`packages/studio_peer_ui/test/compute_session_diagnostics_fleet_remediation_planner_20261219_test.dart`

- **T1（空态、健康态与 `receiverClosed` 边界）**：
  - `empty` 且 `!receiverClosed` → `readiness == idle`、`actions` 为空、`directRtcAvailable == false`、`sourceSummaryDigest == summary.summaryDigest`；
  - `empty` 但 `receiverClosed == true` → `readiness == actionRequired`、输出 1 条 `rebuildReceiver`（`targetPeerId == null`、`reasonCode == 'RECEIVER_CLOSED'`）；
  - 多节点 `healthy` → `readiness == ready`、`actions` 为空、`totalActionCount == 0`。
- **T2（`stale` / `clockSkewed` / `receiverClosed` 混合退化与确定性排序）**：
  - 基于真实 `ComputeSessionDiagnosticsFleetAggregator.aggregate(...)` 构造含 `fresh`、`stale`、`clockSkewed` 且 `receiverClosed == true` 的摘要；
  - 验证排序严格遵守「`severity` 降序 → `targetPeerId`（`null` 优先后字典序）→ `actionKind.name`」，计数与 `planDigest` 跨次调用逐字节一致。
- **T3（fail-closed 策略违例阻断）**：
  - 构造含 `directRtcAvailable: true` 伪造申报节点（`hasPolicyViolation == true`、`policyViolationCount == 1`）且同时 `stale` 的摘要；
  - 验证 `readiness == blockedByPolicy`、顶层 `plan.directRtcAvailable == false`、`quarantinePolicyViolator`（`critical` / `POLICY_VIOLATION`）与 `evictOrProbeStalePeer`（`warning` / `PEER_STALE`）均显式保留且顺序确定。
- **T4（SHA-256 `planDigest` 与 canonical JSON 契约）**：
  - 验证 `schemaVersion == 'studio.computeSessionFleetRemediationPlan.v1'`、`planDigest` 为 64 位小写 hex 且与独立计算 `sha256(utf8.encode(jsonEncode(body)))` 完全一致，输入任一字段变化必然导致 `planDigest` 改变。
- **T5（静态门禁 + 分析 + 回归）**：
  - 静态门禁扫描新增子库与测试：零命中 `dart:io`、`dart:ffi`、`package:flutter/`、`studio_peer_io`、`studio_editor_ui`、`DateTime.now`、`Timer.`；
  - `dart analyze` 新增 2 文件 `No issues found!`；
  - `flutter test --no-pub` 运行 Batch 33 + 32 + 31 + 30 + 29 + 25 全量测试全绿。

---

## 5. 边界与不变量（自审清单）
- [x] 纯文档规划阶段零代码、未推送、`remote.origin.pushurl = DISABLED`；
- [x] 严格纯 Dart Web 安全：零 `dart:io`、`dart:ffi`、`package:flutter/`、`studio_peer_io`、`studio_editor_ui`、`DateTime.now`、`Timer.`；
- [x] 零触碰 `studio_peer_ui.dart` barrel、既有 `compute_session_diagnostics_*` 实现、`packages/studio_editor_ui/`、字幕导出/音频/编辑器逆操作主路径、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；
- [x] 诚实声明仅限云端 Linux 本机 Dart/Flutter 单测口径，`directRtcAvailable == false` 永久锁定。

---

## 6. 修改记录
- **R1（2026-12-19 初稿自审）**：对照主线 `27ca134c` 中 `ComputeSessionDiagnosticsFleetSummary` 与 `ComputePeerDiagnosticsSummary` 公开字段逐项核对，补充「`empty` 且 `receiverClosed == true` 不得误报 `idle`」以及「同节点同时存在 `POLICY_VIOLATION` 与 `stale`/`clockSkewed` 时双动作并存、不静默吞掉次级退化」两条边界规则，零占位符，提交四方审阅。
- **R2（2026-12-19 编码与云端 Linux 本机验证实证）**：
  - 严格先红后绿：`CLEAN_RED_EXIT=1`（仅因 `compute_session_diagnostics_fleet_remediation_planner.dart` 尚未实现失败）→ 实现后 T1–T4 4/4 全绿；
  - 静态门禁（T5）：`T5_ZERO_HITS`（零 `dart:io`/`dart:ffi`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`）；
  - `dart analyze` 新增 2 文件：`No issues found!`；
  - `flutter test --no-pub` 6 套件（Batch 33 + 32 + 31 + 30 + 29 + 25）全绿；仅限云端 Linux 本机 Dart/Flutter 单测口径，`directRtcAvailable == false` 永久锁定。
