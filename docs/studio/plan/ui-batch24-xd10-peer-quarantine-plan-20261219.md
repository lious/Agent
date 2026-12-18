# Studio P0 UI Batch 24 纯文档规划：XD10 同会话节点隔离退避与观察期准入工作台（`CrossDevicePeerQuarantineStrip`）

- **日期**：2026-12-19（Asia/Shanghai）
- **责任助手**：美术设计
- **基线**：`7d396c34`（`origin/feat/studio-foundation-20261125`，已含跨端 XD10 Batch 24 `64dace64`：`packages/studio_peer_ui/lib/compute_session_peer_quarantine_planner.dart`）
- **隔离工作区 / 分支**：`/workspace/studio-art-ui-batch24-plan-20261219` / `art/ui-batch24-xd10-peer-quarantine-plan-20261219`（`push=DISABLED`，纯文档零代码）

---

## 一、目标与现状对齐

跨端 XD10 Batch 24（`64dace64`）已在 `packages/studio_peer_ui/lib/compute_session_peer_quarantine_planner.dart` 提供纯 Dart、Web-safe 的无状态隔离退避与观察期准入规划器：
- `ComputePeerAdmissionState`：`eligible` / `probation` / `quarantined` / `manualHold`；
- `ComputePeerQuarantinePolicy(baseCooldownMs, maxCooldownMs, requiredHealthyHeartbeatsForReadmission, maxEvacuationsBeforeManualHold, probationMaxConcurrentJobs)`；
- `ComputePeerQuarantineHistory(peerId, consecutiveEvacuations, consecutiveHealthyHeartbeats, quarantinedUntilMs, lastEvacuatedAtMs)`；
- `ComputePeerAdmissionDecision(peerId, state, consecutiveEvacuations, consecutiveHealthyHeartbeats, quarantinedUntilMs, remainingCooldownMs, effectiveMaxConcurrentJobs)`；
- `ComputeSessionPeerQuarantineReport`（`schemaId = 'studio.computeSessionPeerQuarantineReport.v1'`，含 `sessionId`、`workloadId`、`nowMs`、`sourceWatchdogSha256`、`policy`、`decisions`、`nextHistories`、`eligiblePeerIds`、`probationPeerIds`、`quarantinedPeerIds`、`manualHoldPeerIds`、`schedulablePeers`、`quarantineSha256`，以及 3 项不可关闭诚实锁 getter）；
- `ComputeSessionPeerQuarantinePlanner.evaluate({required watchdogReport, required peers, priorHistories, required policy})`（对非法策略或节点不匹配抛 `ArgumentError`）。

当前 `packages/studio_editor_ui/` 尚未提供对应的深色工作台内联面板，用户无法在页面内直观查看四态准入分布、退避冷却倒计时、观察期并发上限、`schedulablePeers` 可调度节点清单与 64-hex `quarantineSha256` / `sourceWatchdogSha256` 摘要链。

---

## 二、方案对比与选型

- **方案 A（采用）**：在 `packages/studio_editor_ui/lib/` 新增独立、纯 Flutter/Dart（`package:material_ui/material_ui.dart`）内联组件 `cross_device_peer_quarantine_strip.dart`，直接导入 `package:studio_peer_ui/compute_session_peer_quarantine_planner.dart`（不动 `studio_peer_ui.dart` 与 `studio_editor_ui.dart` barrel），全量内联交互，零弹窗、零外部 IO/FFI。
- **方案 B（否决）**：合入 Batch 23 `CrossDeviceLeaseWatchdogStrip`——会耦合看门狗与退避准入两套报告结构并扩大既有已验收组件变更面。

---

## 三、交互与视觉设计（剪映级高对比深色工作台，100% 原创）

- **主色板**：底板 `#12151C`、卡片 `#1B202B`、描边 `#2B3344`、主文字 `#F3F4F6`、次文字 `#9CA3AF`、可调度绿 `#22C55E`、观察期蓝 `#38BDF8`、隔离退避琥珀 `#F59E0B`、人工冻结红 `#EF4444`。
- **构造入口**：
  - `CrossDevicePeerQuarantineStrip({required watchdogReport, required peers, List<ComputePeerQuarantineHistory> priorHistories = const [], required policy, ValueChanged<ComputeSessionPeerQuarantineReport>? onReportReady, ValueChanged<String>? onSelectPeer})`
  - 内部调用 `ComputeSessionPeerQuarantinePlanner.evaluate(...)`；捕获 `ArgumentError` 时 Fail-Closed 渲染内联阻断卡 `xd10_peer_quarantine_error_card`（保留 3 项不可关闭诚实锁徽章）。
- **核心信息层级与内联控件（所有可交互触控目标 `>= 48×48dp`）**：
  1. **顶栏**：会话 ID + 负载 ID + 时钟 `nowMs` + 策略摘要徽章（基础冷却 / 上限冷却 / 观察期并发上限 / 人工冻结阈值）；
  2. **4 项 KPI 摘要条**：`可调度（eligible）`、`观察期（probation）`、`隔离中（quarantined）`、`人工冻结（manualHold）` 计数，并标注 `schedulablePeers.length`；
  3. **可折叠 64-hex `quarantineSha256` + `sourceWatchdogSha256` 摘要条**（`xd10_peer_quarantine_hash_toggle`）；
  4. **5 态准入筛选条**：`全部` / `可调度` / `观察期` / `隔离中` / `人工冻结`（`xd10_peer_quarantine_filter_*`）；
  5. **节点准入决策卡片列表**：展示 `peerId`、`ComputePeerAdmissionState` 中文徽章、连续撤离/健康心跳计数、`remainingCooldownMs`、`quarantinedUntilMs`（可空兜底「无冷却截止」）与 `effectiveMaxConcurrentJobs` 有效并发上限，点击触发 `onSelectPeer`；
  6. **底部 3 项不可关闭诚实锁徽章**：`直接 RTC 不可用（托管网络策略）`、`仅限云端 Linux 本机验证`、`未完成六端真机验收`。

---

## 四、TDD 测试矩阵（编码阶段先红后绿）

新增 `packages/studio_editor_ui/test/cross_device_peer_quarantine_strip_20261219_test.dart`：
- **T1（四态混排 + 筛选 + 摘要展开 + 回调 + 触控目标）**：构造覆盖 `eligible`、`probation`、`quarantined`、`manualHold` 四态的节点历史与看门狗报告，验证 4 项 KPI、状态筛选、摘要展开显示 64-hex `quarantineSha256` 与 `sourceWatchdogSha256`、所有交互控件 `>= 48×48dp`、`onReportReady` / `onSelectPeer` 回调及 3 项不可关闭诚实锁。
- **T2（冷却截止可空兜底与有效并发上限）**：验证 `quarantinedUntilMs == null` 按缺省文案兜底，且观察期节点显示受限后的 `effectiveMaxConcurrentJobs`。
- **T3（Fail-Closed + 窄屏零溢出）**：传入非法策略（如 `baseCooldownMs <= 0` 或空 `peers`）时 Fail-Closed 渲染 `xd10_peer_quarantine_error_card`（保留 3 项诚实锁）；`360×800` 窄屏正常渲染零溢出。

---

## 五、边界与诚实口径

- 仅新增 `packages/studio_editor_ui/lib/cross_device_peer_quarantine_strip.dart` 与对应测试；不动 `studio_editor_ui.dart` barrel、`studio_peer_ui`、`studio_document`、`studio_sdk`、音频/字幕链路、schema v9、`native/` 或任何已关闭项。
- 严格纯 Flutter/Dart，零 `dart:io` / `dart:ffi` / `studio_sdk` / `flutter/material.dart` / `Dialog`。
- 验证范围仅限云端 Linux 本机 Flutter/Dart Widget 测试；直接 RTC 仍不可用，不宣称六端真机验收。

---

## 六、修改记录

- **R1（2026-12-19）**：基于 `7d396c34` 起草 P0 UI Batch 24 纯文档规划，对齐 `compute_session_peer_quarantine_planner.dart` 全部真实符号与 3 项诚实锁，送四方审核。
- **R2（2026-12-19，基于最新主线 `10b2be1c` 独立分支落地）**：
  - 新增 `packages/studio_editor_ui/lib/cross_device_peer_quarantine_strip.dart`（纯 Flutter/Dart，`package:material_ui/material_ui.dart`，直接导入 `compute_session_peer_quarantine_planner.dart`，`quarantinedUntilMs == null` 按「无冷却截止」兜底，展示四态准入与观察期并发上限，捕获 `ArgumentError` Fail-Closed 渲染 `xd10_peer_quarantine_error_card`）；
  - 新增 `packages/studio_editor_ui/test/cross_device_peer_quarantine_strip_20261219_test.dart`（先红后绿 TDD T1–T3）；
  - 静态边界扫描 **0 命中**，`dart analyze` 2 文件 **`No issues found!`**，`flutter test --no-pub test/cross_device_*.dart` **24/24 全部通过**（仅限云端 Linux 本机 Flutter/Dart Widget 验证，直接 RTC 仍不可用，不宣称六端真机验收）。
