# XD10 Batch 41 纯文档规划 R1：`ComputeSessionFleetChaosRegressionSuite`（纯 Dart Web 安全多场景混沌演练批量回归套件与基线漂移比对器，2026-12-19 Asia/Shanghai）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development and superpowers:verification-before-completion when implementing this plan after 4/4 peer approval.
> **状态**：R1 纯文档规划（零代码改动），基于主线 `f3632c32`（已合入 XD10 Batch 40），提请 Studio开发 四方（啾啾 / 字幕导出 / 音频 / 美术设计）4/4 审阅。

**Goal:** 在 `packages/studio_peer_ui/` 新增纯 Dart Web 安全子库 `compute_session_fleet_chaos_regression_suite.dart`，基于 Batch 40 `ComputeSessionFleetChaosScenarioRunner` 提供声明式多场景回归清单（`ComputeSessionFleetChaosSuiteManifest`，含内置 3 套标准多设备故障原型预设 + JSON 往返）、批量确定性执行报告（`ComputeSessionFleetChaosSuiteReport`，带规范 64 位小写 SHA-256 `suiteDigest`），以及基线/候选漂移比对器（`ComputeSessionFleetChaosRegressionSuite.compare` → `ComputeSessionFleetChaosSuiteDiff`，带 `diffDigest` 与步进回归标记），全程零 `Timer`、零 `DateTime.now`、常驻三大永久 `false` 诚实锁。

**Architecture:** `ComputeSessionFleetChaosRegressionSuite` 为无状态静态编排与比对入口：`run(manifest)` 按 `scenarioId` 字典序依次调用 Batch 40 `ComputeSessionFleetChaosScenarioRunner.run(scenario)`（由 Batch 40 的 `try/finally` 保证每场景资源独立零泄漏回收），汇总每场景摘要与全套件 `suiteDigest`；`compare(baseline:, candidate:)` 纯同步比对两份 `ComputeSessionFleetChaosSuiteReport`，产出增删场景、摘要漂移、步进成功回归与拒绝/分区丢弃差值，供 CI 回归门禁及后续只读 UI 诊断条直接消费。

**Tech Stack:** Dart SDK `^3.14.0`（`packages/studio_peer_ui`，纯 Dart Web 安全，仅依赖 `dart:convert`、`package:crypto/crypto.dart` 与同包 Batch 40 `compute_session_fleet_chaos_scenario_runner.dart`）。

## Global Constraints
- 工作仅在云端 Linux 电脑与已授权仓库 `lious/Agent`（功能分支 `feat/studio-foundation-20261125`）之间进行，不读取、同步或改动用户 Mac 工程。
- 不自动推送、不合并 `main`、不 force-push、`remote.origin.pushurl = DISABLED`、不改 git 身份。
- 直接 RTC 候选因托管网络策略不可用，三大诚实锁永久为 `false`：`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`。
- 纯 Dart Web 安全静态门禁：新增源码零 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/` / `studio_peer_io` / `studio_editor_ui` / `DateTime.now` / `Timer.`。
- 严格不触碰边界：零触碰 `studio_peer_ui.dart` barrel、Batch 36–40 既有文件、`studio_editor_ui`、`studio_peer_io`、`studio_document`/`studio_sdk`、字幕导出、音频域、schema v9、`LICENSE.core`、`docs/implementation/`（`DOCS_IMPL_0_HITS`）与任何冻结测试。
- 所有测试结果仅限云端 Linux 本机纯 Dart 单测口径，不宣称六端真机验收或预览/导出一致。

---

## 1. 背景与现状核验（基于 `f3632c32` 实码）

1. **已合入能力（Batch 40，`f3632c32`）**：
   - `ComputeSessionFleetChaosScenario`（`scenarioId`、`sessionId`、`peerIds`、`steps`、`maxHeldPerRoute`、`maxAuditEntriesPerPeer`、`toJson()`/`fromJson()`）；
   - `ComputeSessionFleetChaosScenarioRunner.run(scenario)` → `Future<ComputeSessionFleetChaosReport>`（含 `stepResults`、`peerSummaries`、`meshSnapshot`、`meshClosedAfterRun`、`reportDigest`、`toJson()` 与三大诚实锁）。
2. **现存缺口**：
   - Batch 40 每次仅执行单个混沌场景；跨设备回归矩阵、预设演练包以及「基线报告 vs 候选报告」的确定性漂移审计尚无统一封装与规范摘要，不利于后续只读工作台诊断条一键展示回归矩阵状态或 CI 自动化比对。

---

## 2. 方案对比与选型（Brainstorming）

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| :--- | :--- | :--- | :--- | :--- |
| **方案 A（选用）** | 在 `packages/studio_peer_ui/lib/` 新增独立文件 `compute_session_fleet_chaos_regression_suite.dart`，提供清单（含 3 套标准预设）、套件报告与基线漂移比对器 | 零改动 Batch 36–40 既有文件与 barrel；纯 Dart Web 安全、顺序无关确定性 `suiteDigest` / `diffDigest`；同时服务纯 Dart 回归测试与后续 UI 只读诊断条 | 新增 1 份独立子库文件 | **选用**：单一职责、契约稳定、零耦合既有代码 |
| 方案 B | 在 `compute_session_fleet_chaos_scenario_runner.dart` 中直接追加套件与比对类 | 少一个文件 | 需修改已合入的 Batch 40 文件，且单文件体积突破 1200 行 | 否决 |
| 方案 C | 仅在测试中手写多场景循环 | 实现快 | 无可复用的标准预设清单、无结构化 `SuiteReport`/`SuiteDiff` 与规范 `suiteDigest`/`diffDigest` | 否决 |

---

## 3. 详细 API 与语义设计

### 3.1 新增文件清单（仅新增 2 份代码/测试文件 + 1 份计划文档）
- **新增源码**：`packages/studio_peer_ui/lib/compute_session_fleet_chaos_regression_suite.dart`
- **新增单测**：`packages/studio_peer_ui/test/compute_session_fleet_chaos_regression_suite_test.dart`
- **计划文档**：`docs/studio/plan/xd10-batch41-fleet-chaos-suite-plan-20261219.md`（编码后追加 R2 实证）

### 3.2 公开类型与契约

1. **`ComputeSessionFleetChaosSuiteManifest`（不可变回归清单，支持 `toJson()` / `fromJson()`）**：
   - 常量：`static const int schemaVersion = 1;`
   - 字段：`suiteId`（非空）、`scenarios`（至少 1 个场景、按 `scenarioId` 去重并字典序排序的不可变列表；空列表或重复 `scenarioId` 均 fail-closed 抛 `ArgumentError`）；
   - 静态预设工厂：`static ComputeSessionFleetChaosSuiteManifest standardPreset({String suiteId = 'xd10-standard-chaos-suite-v1'})`，内置 3 套标准多设备故障原型：
     1. `preset-2peer-hold-reorder`（2 节点暂存队列 + 逆序冲刷 + 控制周期）
     2. `preset-3peer-partition-isolate-recovery`（3 节点全双工隔离 + 恢复 + 单向分区 + 逆序冲刷 + 全节点控制周期）
     3. `preset-3peer-drop-detach`（3 节点暂存丢弃 + `detachPeer` 停止投递 + 剩余节点收敛）

2. **`ComputeSessionFleetChaosSuiteScenarioEntry`（单场景汇总条目，支持 `toJson()`）**：
   - 字段：`scenarioId`、`sessionId`、`peerCount`、`stepCount`、`allStepsSucceeded`、`totalAcceptedInboundFrames`、`totalRejectedInboundFrames`、`droppedByPartitionCount`、`reorderedFlushCount`、`meshClosedAfterRun`、`reportDigest`、`report`（完整 `ComputeSessionFleetChaosReport`）。

3. **`ComputeSessionFleetChaosSuiteReport`（不可变套件报告，支持 `toJson()`）**：
   - 常量：`static const int schemaVersion = 1;`
   - 字段：`suiteId`、`entries`（按 `scenarioId` 排序的不可变列表）、`scenarioCount`、`allScenariosSucceeded`、`totalStepCount`、`totalRejectedInboundFrames`、`suiteDigest`（规范键排序 JSON + 64 位小写 `sha256`）；
   - 三大永久诚实锁：`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`。

4. **`ComputeSessionFleetChaosScenarioDrift`（单场景漂移明细，支持 `toJson()`）**：
   - 字段：`scenarioId`、`baselineDigest`、`candidateDigest`、`baselineAllStepsSucceeded`、`candidateAllStepsSucceeded`、`rejectedInboundDelta`（`candidate - baseline`）、`droppedByPartitionDelta`（`candidate - baseline`）。

5. **`ComputeSessionFleetChaosSuiteDiff`（不可变基线漂移报告，支持 `toJson()`）**：
   - 常量：`static const int schemaVersion = 1;`
   - 字段：`baselineSuiteId`、`candidateSuiteId`、`baselineSuiteDigest`、`candidateSuiteDigest`、`isIdentical`（定义为场景级完全一致：`addedScenarioIds.isEmpty && removedScenarioIds.isEmpty && driftedScenarios.isEmpty`）、`addedScenarioIds`、`removedScenarioIds`、`driftedScenarios`、`unchangedScenarioIds`、`hasStepSuccessRegression`（任一漂移场景出现 `baselineAllStepsSucceeded && !candidateAllStepsSucceeded`）、`diffDigest`（规范键排序 JSON + 64 位小写 `sha256`）；
   - 三大永久诚实锁：`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`。

6. **`ComputeSessionFleetChaosRegressionSuite`（无状态编排与比对入口）**：
   - `static Future<ComputeSessionFleetChaosSuiteReport> run(ComputeSessionFleetChaosSuiteManifest manifest)`
   - `static ComputeSessionFleetChaosSuiteDiff compare({required ComputeSessionFleetChaosSuiteReport baseline, required ComputeSessionFleetChaosSuiteReport candidate})`

---

## 4. 严格先红后绿 TDD 矩阵（云端 Linux 本机口径）

- **T1（`standardPreset()` 3 场景全链路执行与摘要/诚实锁验证）**：
  - 运行 `ComputeSessionFleetChaosSuiteManifest.standardPreset()`，验证 `scenarioCount == 3`、`entries` 按 `scenarioId` 排序、全部 `allStepsSucceeded == true` 且 `meshClosedAfterRun == true`、`suiteDigest` 匹配 `^[0-9a-f]{64}$`、三大诚实锁恒 `false`。
- **T2（JSON 往返与输入顺序无关的逐字节确定性 `suiteDigest`）**：
  - 将清单场景顺序打乱构造，再经 `jsonEncode(toJson())` → `fromJson(jsonDecode(...))` 往返；验证两次运行的 `suiteDigest` 与 `jsonEncode(report.toJson())` 逐字节完全一致。
- **T3（基线漂移比对器：`isIdentical` + 增删场景 + 摘要漂移与差值）**：
  - 同一套件两次运行对比验证 `isIdentical == true`、`diffDigest` 稳定；修改某一场景步骤并增删场景后对比，精确验证 `addedScenarioIds`、`removedScenarioIds`、`driftedScenarios`、`unchangedScenarioIds`、`rejectedInboundDelta`、`droppedByPartitionDelta` 与三大诚实锁恒 `false`。
- **T4（严格 fail-closed 校验）**：
  - 拒绝空 `suiteId`、空 `scenarios`、重复 `scenarioId` 以及 `fromJson` 中的错误 `schemaVersion` 或非列表 `scenarios`（均抛 `ArgumentError`）。
- **T5（静态门禁、`dart analyze` 与 XD10 全量回归）**：
  - 静态门禁 `0 hits`、`dart analyze` 新增 2 文件 `No issues found!`、`flutter test --no-pub test/compute_session*test.dart` 全量回归全绿。

---

## 5. 自审修改记录（R1）与诚实边界声明

- **R1 自审记录（2026-12-19）**：
  1. 逐一核对 `f3632c32` 中 Batch 40 公开符号与字段（`ComputeSessionFleetChaosScenario`、`ComputeSessionFleetChaosScenarioRunner.run`、`ComputeSessionFleetChaosReport`、`meshSnapshot` 计数键 `droppedByPartitionCount` / `reorderedFlushCount`），确认完全吻合零臆造。
  2. 明确 `ComputeSessionFleetChaosSuiteDiff.isIdentical` 为场景级一致语义（`added/removed/drifted` 均为空），并与 `baselineSuiteDigest == candidateSuiteDigest` 区分，消除跨 `suiteId` 比对歧义。
  3. 确认纯文档 1 文件、零代码改动、`DOCS_IMPL_0_HITS`，待四方 4/4 审阅通过后再切独立编码工作区按严格先红后绿 TDD 实施。
- **诚实边界声明**：仅限云端 Linux 本机纯 Dart 单测与静态门禁口径；直接 RTC 候选因托管网络策略不可用（无绕过）；不宣称六端真机验收或预览/导出一致性完成。

---

## 7. R2 编码与云端 Linux 本机实证记录（2026-12-19 Asia/Shanghai）
- **基线与隔离**：基于最新主线 `4116170e`，独立工作区 `/workspace/studio-xd10-batch41-fleet-chaos-suite-code-20261219`，分支 `xd10/batch41-fleet-chaos-suite-code-20261219`，`remote.origin.pushurl=DISABLED`，作者 `Grok Bot <grok-bot@example.invalid>`，未推送。
- **严格先红后绿 TDD**：
  - **RED**：仅写入 `packages/studio_peer_ui/test/compute_session_fleet_chaos_regression_suite_test.dart`（T1–T4），运行 `flutter test --no-pub test/compute_session_fleet_chaos_regression_suite_test.dart` 实测 `CLEAN_RED_EXIT=1`（缺失实现文件 `lib/compute_session_fleet_chaos_regression_suite.dart`）。
  - **GREEN**：实现 `packages/studio_peer_ui/lib/compute_session_fleet_chaos_regression_suite.dart`（含 `ComputeSessionFleetChaosSuiteManifest`、`standardPreset()` 3 套预设、`ComputeSessionFleetChaosSuiteEntry`、`ComputeSessionFleetChaosSuiteReport`、`ComputeSessionFleetChaosScenarioDrift`、`ComputeSessionFleetChaosSuiteDiff`、`ComputeSessionFleetChaosRegressionSuite.run` / `compare`，三大诚实锁永久 `false`）。
- **静态门禁与回归实证**：
  - `STATIC_GATE_HITS=0`（零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/`/`studio_peer_io`/`studio_editor_ui`/`DateTime.now`/`Timer.`）；
  - `FORBIDDEN_TOUCHES=0`、`DOCS_IMPL_HITS=0`（零触碰 `studio_peer_ui.dart` barrel、`studio_editor_ui`、字幕/音频域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试）；
  - `dart analyze lib/compute_session_fleet_chaos_regression_suite.dart test/compute_session_fleet_chaos_regression_suite_test.dart` → **`No issues found!`**；
  - `flutter test --no-pub test/compute_session_fleet_chaos_regression_suite_test.dart` → **`4/4 All tests passed!`**；
  - `flutter test --no-pub test/compute_session*test.dart` → **`99/99 All tests passed!`**。
- **诚实口径**：仅限云端 Linux 本机纯 Dart 单元测试；`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`；不宣称六端真机验收或直接 RTC 可用。
