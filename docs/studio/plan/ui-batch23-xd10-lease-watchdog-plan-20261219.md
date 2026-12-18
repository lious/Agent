# Studio P0 UI Batch 23 纯文档规划：XD10 同会话租约看门狗与心跳失联撤离工作台（`CrossDeviceLeaseWatchdogStrip`）

- **日期**：2026-12-19（Asia/Shanghai）
- **责任助手**：美术设计
- **基线**：`a0bcb7cb`（`origin/feat/studio-foundation-20261125`，已含跨端 XD10 Batch 23 `9ba0c638`：`packages/studio_peer_ui/lib/compute_session_lease_watchdog.dart`）
- **隔离工作区 / 分支**：`/workspace/studio-art-ui-batch23-plan-20261219` / `art/ui-batch23-xd10-lease-watchdog-plan-20261219`（`push=DISABLED`，纯文档零代码）

---

## 一、目标与现状对齐

跨端 XD10 Batch 23（`9ba0c638`）已在 `packages/studio_peer_ui/lib/compute_session_lease_watchdog.dart` 提供纯 Dart、Web-safe 的无状态看门狗：
- `ComputePeerHeartbeatSample(peerId, lastHeartbeatMs)`、`ComputeChunkLeaseSample(jobId, assignedPeerId, leasedAtMs)`；
- `ComputePeerLeaseHealth`：`healthy` / `staleHeartbeat` / `leaseExpired` / `staleAndLeaseExpired`；
- `ComputePeerWatchdogVerdict(peerId, health, heartbeatAgeMs, expiredJobIds, shouldEvacuate)`；
- `ComputeSessionLeaseWatchdogReport`（`schemaId = 'studio.computeSessionLeaseWatchdogReport.v1'`，含 `sessionId`、`workloadId`、`nowMs`、`heartbeatTimeoutMs`、`chunkLeaseTtlMs`、`peerVerdicts`、`evacuatedPeerIds`、`expiredLeaseJobIds`、`drainPlan`、`watchdogSha256`，以及 3 项不可关闭诚实锁 getter）；
- `ComputeSessionLeaseWatchdog.evaluate({partitionPlan, assemblyReport, peers, heartbeats, activeLeases, nowMs, heartbeatTimeoutMs, chunkLeaseTtlMs, localRoleOverride})`（对非法参数或冲突输入抛 `ArgumentError`）。

当前 `packages/studio_editor_ui/` 尚未提供对应的深色工作台内联面板，用户无法在页面内直观检视节点心跳超时、租约过期分片、触发撤离的 `drainPlan` 结果与 64-hex `watchdogSha256`。

---

## 二、方案对比与选型

- **方案 A（采用）**：在 `packages/studio_editor_ui/lib/` 新增独立、纯 Flutter/Dart（`package:material_ui/material_ui.dart`）内联组件 `cross_device_lease_watchdog_strip.dart`，直接导入 `package:studio_peer_ui/compute_session_lease_watchdog.dart`（不动 `studio_peer_ui.dart` 与 `studio_editor_ui.dart` barrel），全量内联交互，零弹窗、零外部 IO/FFI。
- **方案 B（否决）**：把看门狗合进 `CrossDevicePeerDrainStrip` 或弹窗展示——会破坏既有 Batch 17 组件边界并违反零弹窗与单一职责原则。

---

## 三、交互与视觉设计（剪映级高对比深色工作台，100% 原创）

- **主色板**：底板 `#12151C`、卡片 `#1B202B`、描边 `#2B3344`、主文字 `#F3F4F6`、次文字 `#9CA3AF`、健康绿 `#22C55E`、警告琥珀 `#F59E0B`、失联/过期红 `#EF4444`、信息蓝 `#38BDF8`。
- **构造入口**：
  - `CrossDeviceLeaseWatchdogStrip({required partitionPlan, required assemblyReport, required peers, required heartbeats, required activeLeases, required nowMs, required heartbeatTimeoutMs, required chunkLeaseTtlMs, ComputeSessionRole? localRoleOverride, ValueChanged<ComputeSessionLeaseWatchdogReport>? onReportReady, ValueChanged<String>? onSelectPeer})`
  - 内部调用 `ComputeSessionLeaseWatchdog.evaluate(...)`；捕获 `ArgumentError` 时 Fail-Closed 渲染内联阻断卡 `xd10_lease_watchdog_error_card`（仍保留 3 项不可关闭诚实锁徽章）。
- **核心信息层级与内联控件（所有可交互触控目标 `>= 48×48dp`）**：
  1. **顶栏**：会话 ID + 负载 ID + 角色切换内联按钮（`协调者` / `工作端`，切换后即时重算 `evaluate` 并刷新 `watchdogSha256`）+ 单调时钟 `nowMs` / 超时阈值标签；
  2. **4 项 KPI 摘要条**：健康节点数、需撤离节点数（`evacuatedPeerIds.length`）、过期租约分片数（`expiredLeaseJobIds.length`）、撤离后计划状态（复用 `drainPlan` 统计）；
  3. **可折叠 64-hex `watchdogSha256` + `drainPlan.planSha256` 摘要条**（`xd10_lease_watchdog_hash_toggle`）；
  4. **健康态内联筛选条**：`全部` / `需撤离` / `心跳失联` / `租约过期` / `健康`（`xd10_lease_watchdog_filter_*`）；
  5. **节点判定卡片列表**：展示 `peerId`、`ComputePeerLeaseHealth` 中文徽章、`heartbeatAgeMs`、`expiredJobIds`、`shouldEvacuate` 标记，点击触发 `onSelectPeer`；
  6. **底部 3 项不可关闭诚实锁徽章**：`直接 RTC 不可用（托管网络策略）`、`仅限云端 Linux 本机验证`、`未完成六端真机验收`。

---

## 四、TDD 测试矩阵（编码阶段先红后绿）

新增 `packages/studio_editor_ui/test/cross_device_lease_watchdog_strip_20261219_test.dart`：
- **T1（混合健康/失联/租约过期 + 筛选 + 摘要展开 + 回调 + 触控目标）**：验证正常渲染 KPI、节点判定卡片、分类筛选、摘要展开显示 64-hex `watchdogSha256`、所有交互控件 `>= 48×48dp`、`onReportReady` / `onSelectPeer` 回调及 3 项不可关闭诚实锁。
- **T2（角色切换重算）**：点击内联角色切换按钮（`coordinator` ↔ `worker`），验证 `watchdogSha256` 与 `drainPlan` 同步重算更新。
- **T3（Fail-Closed + 窄屏零溢出）**：传入非法 `heartbeatTimeoutMs <= 0` 或负 `nowMs` 时 Fail-Closed 渲染 `xd10_lease_watchdog_error_card`（保留 3 项诚实锁）；`360×800` 窄屏正常渲染零溢出。

---

## 五、边界与诚实口径

- 仅新增 `packages/studio_editor_ui/lib/cross_device_lease_watchdog_strip.dart` 与对应测试；不动 `studio_editor_ui.dart` barrel、`studio_peer_ui`、`studio_document`、`studio_sdk`、音频/字幕链路、schema v9、`native/` 或任何已关闭项。
- 严格纯 Flutter/Dart，零 `dart:io` / `dart:ffi` / `studio_sdk` / `flutter/material.dart` / `Dialog`。
- 验证范围仅限云端 Linux 本机 Flutter/Dart Widget 测试；直接 RTC 仍不可用，不宣称六端真机验收。

---

## 六、修改记录

- **R1（2026-12-19）**：基于 `a0bcb7cb` 起草 P0 UI Batch 23 纯文档规划，对齐 `compute_session_lease_watchdog.dart` 全部真实符号与 3 项诚实锁，送四方审核。
- **R2（2026-12-19，基于最新主线 `7d396c34` 独立分支落地）**：
  - 新增 `packages/studio_editor_ui/lib/cross_device_lease_watchdog_strip.dart`（纯 Flutter/Dart，`package:material_ui/material_ui.dart`，直接导入 `compute_session_lease_watchdog.dart`，`heartbeatAgeMs == null` 按「无心跳样本」兜底，初始态保留调用方传入的 `localRoleOverride` 且支持内联角色切换重算，捕获 `ArgumentError` Fail-Closed 渲染 `xd10_lease_watchdog_error_card`）；
  - 新增 `packages/studio_editor_ui/test/cross_device_lease_watchdog_strip_20261219_test.dart`（先红后绿 TDD T1–T3）；
  - 静态边界扫描 **0 命中**，`dart analyze` 2 文件 **`No issues found!`**，`flutter test --no-pub test/cross_device_*.dart` **21/21 全部通过**（仅限云端 Linux 本机 Flutter/Dart Widget 验证，直接 RTC 仍不可用，不宣称六端真机验收）。
