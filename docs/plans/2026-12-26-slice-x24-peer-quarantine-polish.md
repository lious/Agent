# Slice X24 规划 R1：`CrossDevicePeerQuarantineStrip` 五态准入健康徽标、剪映深色触控筛选与确定性隔离退避摘要

- **负责人**：跨端助手
- **基线提交**：`7a22b589`（`feat/studio-foundation-20261125`，已含 X23 `7a22b589`、M28 `f62c4a45`、AG14 `56906c2f`）
- **独立工作区 / 分支**：`/workspace/studio-x24-peer-quarantine-polish-20261226` · `kuaduan/x24-peer-quarantine-polish-20261226`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**编码已完成（规划 R1 `796273e3` 已 4/4 通过，纯 RED → GREEN 实测通过，提请 4/4 独立只读复测）**
- **诚实口径声明**：本切片仅在云端 Linux 环境进行静态分析与串行 Flutter Widget 单测验证，**不宣称**物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 0. 项目级总清单（两组总清单并行保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档（**本切片 X24 属于本项与组 B 第 8 项中的 XD10 同会话节点隔离退避与观察期准入工作台桌面/移动主路径收口；不宣称直接 RTC 可用或六端真机验收完成**）
4. 后台任务中心
5. 全量测试

### 组 B（其他剩余项）
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`CrossDevicePeerQuarantineStrip`（`packages/studio_editor_ui/lib/cross_device_peer_quarantine_strip.dart`，570 行）紧邻 `CrossDeviceLeaseWatchdogStrip` 挂载于 `CrossDeviceDispatchDiagnosticsDock`（`:1251`），是桌面与移动端跨端调度诊断工作台呈现 XD10 同会话节点隔离退避、观察期并发上限与人工冻结准入判定的核心主路径面板；既有回归覆盖 `test/cross_device_peer_quarantine_strip_20261219_test.dart`、`test/xd10_shell_strip_telemetry_projection_20261219_test.dart` 与 `test/strip_editing_bay_tokens_conformance_20261219_test.dart`。对照 `7a22b589` 源码核查，当前存在四处桌面/移动端主路径缺口：

1. **标题栏与错误卡片缺少五态实时准入健康徽标**：`_buildHeader`（`:217`）与 `_buildErrorCard`（`:169`）缺少统一 `statusBadgeKey` 与 `Semantics(liveRegion: true)`，无法一眼区分「校验阻断 / 存在人工冻结 / 隔离退避中 / 观察期受限 / 全员可调度」。
2. **五态筛选芯片与交互项未对齐剪映高对比语义与无障碍**：`_buildFilterChip`（`:428`）仍使用低对比 `0.18` 透明底且缺少 `Semantics(button: true, selected)`，其内层 `Container(alignment: Alignment.center)` 易在窄屏或宽松约束下撑宽；SHA-256 展开/收起按钮（`:307`）与节点准入卡片（`:496`）缺少 `Semantics(button: true)` 与统一 `EditingBayTokens.cardRadius`。
3. **空筛选态卡片层级偏平且缺少稳定 Key**：`:140` 零命中筛选空态仅使用 `_bgCard` 且无稳定 `filterEmptyKey`，未对齐 `EditingBayTokens.surfaceRaised` 深色层级。
4. **缺少公开 5 项永久诚实锁与零时钟确定性隔离准入摘要一键复制**：无法原位一键复制包含会话/负载/时钟/策略参数/四类准入计数/SHA-256 封签/逐节点准入明细与 5 项 `permanentHonestyLocks`（锁定 `directRtcAvailable=false`）的确定性纯文本摘要及多路无 `Timer` 自动复位回执。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级与 `EditingBayTokens` 契约保持**：严格使用 `EditingBayTokens`（`canvas`/`surface`/`surfaceRaised`/`hairline`/`accent`/`onAccent`/`statusOk`/`statusWarn`/`statusError`/`statusInfo`/`textPrimary`/`textSecondary`/`minTouch`/`cardRadius`），零硬编码 `Color(0x...)`；外层 `Container` 完整保留 `BoxDecoration(color: Color(EditingBayTokens.canvas), border: Border.all(color: Color(EditingBayTokens.hairline)))`，100% 兼容 `strip_editing_bay_tokens_conformance_20261219_test.dart`。
- **原位反馈、零弹窗**：五态节点筛选、SHA-256 封签展开/收起、原位空态卡片与一键复制回执均在面板内呈现，严禁 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：复制摘要按钮、SHA-256 展开按钮、五态筛选芯片与节点准入卡片全部强制 `>=48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出。
- **反粉饰永久可见**：底部 3 项不可关闭诚实胶囊与 5 项 `permanentHonestyLocks` 永久保留，`directRtcAvailable=false` 永久锁定。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `cross_device_peer_quarantine_strip.dart` 内原位升级：标题栏与错误卡片新增五态 `statusBadgeKey` + `Semantics(liveRegion: true)`；五态筛选芯片对齐 `EditingBayTokens.accent`/`onAccent` + `surfaceRaised` + `Semantics(button: true, selected)` + `cardRadius` + `Row(mainAxisSize: MainAxisSize.min)` 紧凑防撑宽；空态卡片升级 `surfaceRaised` + `filterEmptyKey`；公开 5 项 `permanentHonestyLocks` 与纯静态零时钟 `buildDeterministicQuarantineSummary(report)` + 一键复制 `copySummaryKey` 及多路无 `Timer` 自动复位 `copiedBadgeKey`（Fail-Closed 错误态隐藏）；100% 保留构造签名与全部既有 Key | 严格 3 文件边界；100% Web-safe；与最新主线 `7a22b589` 及在途 C21 / M29 / AG15 严格零文件冲突 | 轻量自包含 | **选用** |
| 方案 B | 修改 `studio_peer_ui/compute_session_peer_quarantine_planner.dart` 增加摘要方法 | 跨包复用 | 扩大跨包回归面，非 UI 必需 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 构造签名不变：`CrossDevicePeerQuarantineStrip({super.key, required this.watchdogReport, required this.peers, this.priorHistories = const <ComputePeerQuarantineHistory>[], required this.policy, this.onReportReady, this.onSelectPeer})`。
- 完整保留全部既有 Key：`xd10_peer_quarantine_strip`、`xd10_peer_quarantine_error_card`、`xd10_peer_quarantine_hash_toggle`、`xd10_peer_quarantine_filter_all`、`xd10_peer_quarantine_filter_eligible`、`xd10_peer_quarantine_filter_probation`、`xd10_peer_quarantine_filter_quarantined`、`xd10_peer_quarantine_filter_manual_hold`、`xd10_peer_quarantine_peer_<peerId>`，以及底部 3 项不可关闭诚实锁胶囊（`直接 RTC 不可用（托管网络策略）`、`仅限云端 Linux 本机验证`、`未完成六端真机验收`）。

### 3.2 新增公开常量、纯静态摘要与稳定 Key
- `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'sixPlatformVerified=false', 'previewExportConsistent=false', 'i023Closed=false', 'physicalDeviceVerified=false'];`
- `static String buildDeterministicQuarantineSummary(ComputeSessionPeerQuarantineReport report)`：
  - 纯静态函数、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：`sessionId`、`workloadId`、`nowMs`、策略参数（`baseCooldownMs`/`maxCooldownMs`/`requiredHealthyHeartbeatsForReadmission`/`maxEvacuationsBeforeManualHold`/`probationMaxConcurrentJobs`）、准入计数（`schedulablePeers`/`eligiblePeerIds`/`probationPeerIds`/`quarantinedPeerIds`/`manualHoldPeerIds`）、`quarantineSha256`、`sourceWatchdogSha256`、逐节点准入明细（`peerId`/`state`/`effectiveMaxConcurrentJobs`/`consecutiveEvacuations`/`consecutiveHealthyHeartbeats`/`quarantinedUntilMs`/`remainingCooldownMs`）及全部 5 项 `permanentHonestyLocks`。
- 新增稳定 Key（同步暴露 `static const Key`）：
  - `statusBadgeKey = Key('xd10_peer_quarantine_status_badge')`：五态实时状态徽标（Fail-Closed 错误态 → `校验阻断`；`manualHoldPeerIds.isNotEmpty` → `存在人工冻结`；`quarantinedPeerIds.isNotEmpty` → `隔离退避中`；`probationPeerIds.isNotEmpty` → `观察期受限`；其余 → `全员可调度`），外包 `Semantics(liveRegion: true)`。
  - `filterEmptyKey = Key('xd10_peer_quarantine_filter_empty')`：零命中原位 `surfaceRaised` 空态卡片。
  - `copySummaryKey = Key('xd10_peer_quarantine_copy_summary')`：`>=48×48dp` 一键复制按钮（Fail-Closed 错误态隐藏，外包 `Semantics(button: true)`）。
  - `copiedBadgeKey = Key('xd10_peer_quarantine_copied_badge')`：原位「已复制隔离准入摘要」回执（Fail-Closed 错误态隐藏），支持**多路无 `Timer` 自动复位**：切换五态筛选、切换 SHA-256 展开/收起、或 `didUpdateWidget` 变更输入参数时自动复位。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/cross_device_peer_quarantine_strip.dart`
2. `packages/studio_editor_ui/test/cross_device_peer_quarantine_strip_x24_20261226_test.dart`（新增）
3. `docs/plans/2026-12-26-slice-x24-peer-quarantine-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与最新主线 `7a22b589` 及在途 **C21（`b962713b`）/ M29（`3c43aabc`）/ AG15** 严格零文件冲突；零触碰音频/I-023/V-024/`syncLock`、字幕导出/`CaptionStore`、编辑器逆操作矩阵或 `schemas/project.schema.json`。

---

## 5. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 Key、五态状态徽标、筛选 `Semantics(selected)` 与 Fail-Closed 拦截）**：覆盖全员可调度、观察期受限、隔离退避中、存在人工冻结与 Fail-Closed 校验阻断五态，断言全部既有 Key、`statusBadgeKey` 与诚实锁保留，Fail-Closed 态隐藏 `copySummaryKey` 与 `copiedBadgeKey`。
- **T2（五态筛选高对比选中态与 `filterEmptyKey` 原位空态卡片）**：验证五态筛选实时计数、选中态 `Semantics(button: true, selected)` 与零命中时渲染 `xd10_peer_quarantine_filter_empty`，切回「全部」恢复节点卡片。
- **T3（确定性隔离准入摘要、一键复制与多路无 `Timer` 自动复位）**：验证 `buildDeterministicQuarantineSummary` 两次调用逐字符相等、含 `quarantineSha256`/`sourceWatchdogSha256` 与 5 项 `permanentHonestyLocks`；点击 `copySummaryKey` 写入 mock 剪贴板并显示 `copiedBadgeKey`；切换筛选、切换 SHA-256 展开及 `didUpdateWidget` 均自动复位。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言三视口零 `RenderFlex` 溢出，且复制摘要、SHA-256 展开、五态筛选芯片与节点卡片全部满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：过滤注释扫描 `lib/cross_device_peer_quarantine_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 5 项 `permanentHonestyLocks` 完整存在。

---

## 6. 串行验证命令（云端 Linux Flutter Widget 口径）

```bash
cd packages/studio_editor_ui
flutter analyze --no-pub lib/cross_device_peer_quarantine_strip.dart test/cross_device_peer_quarantine_strip_x24_20261226_test.dart
flutter test --no-pub --concurrency=1 \
  test/cross_device_peer_quarantine_strip_x24_20261226_test.dart \
  test/cross_device_peer_quarantine_strip_20261219_test.dart \
  test/xd10_shell_strip_telemetry_projection_20261219_test.dart \
  test/strip_editing_bay_tokens_conformance_20261219_test.dart
```

---

## 7. 文档修改记录

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-26 | 基于最新主线 `7a22b589` 初版规划（纯文档 1 文件，零 `.dart` 改动），对齐剪映深色五态准入健康徽标、`>=48×48dp` 触控与零时钟确定性摘要复制，提交 `Studio开发` 4/4 同伴审查；齐 4/4 前严禁编码与写测试 |
| R2 | 2026-12-26 | 规划 R1（`796273e3`）齐 4/4（啾啾 + 音频 + 美术设计 + 字幕导出）后按纯 RED（`PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现：`flutter analyze --no-pub` → `No issues found!`，`X24_REDLINE: CLEAN`，串行 `flutter test --no-pub --concurrency=1`（X24 `5/5` + Batch 24 `3/3` + 遥测投影 `4/4` + EditingBayTokens `3/3`）→ `15/15 All tests passed!`（仅云端 Linux 口径） |
