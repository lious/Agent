# Slice X22 规划 R1：`CrossDeviceWorkloadPartitionStrip` 响应式分片路由头、三态分配筛选空态与确定性分片摘要

- **负责人**：跨端助手
- **基线提交**：`d8f418f9`（`feat/studio-foundation-20261125`，已含 X21 `d8f418f9`、C19 `26bebf0c`、AG12 `8c2b41e2`、X20 `c815006f`、M25 `4be839b0`）
- **独立工作区 / 分支**：`/workspace/studio-x22-workload-partition-polish-20261225` · `kuaduan/x22-workload-partition-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**代码已实现并完成云端 Linux 静态分析与串行 Widget 回归验证（待 4/4 独立只读复测）**

---

## 0. 项目级总清单（两组总清单并行保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档（**本切片 X22 属于本项与组 B 第 8 项中的 XD10 同会话跨端算力分片与槽位路由规划工作台桌面/移动主路径收口；不宣称直接 RTC 可用或六端真机验收完成**）
4. 后台任务中心
5. 全量测试

### 组 B（其他剩余项）
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`CrossDeviceWorkloadPartitionStrip`（`packages/studio_editor_ui/lib/cross_device_workload_partition_strip.dart`，533 行）是桌面与移动端跨端调度诊断工作台呈现 XD10 算力分片与槽位路由规划（`studio.computeWorkloadPartition.v1`）的首段主路径面板，既有回归测试为 `test/workbench/cross_device_workload_partition_strip_20261218_test.dart` 与 `test/xd10_shell_strip_telemetry_projection_20261219_test.dart`。对照 `d8f418f9` 源码核查，当前存在四处桌面/移动端主路径缺口：

1. **标题栏（`:185`）与分片明细行（`:468`）均使用刚性 `Row`**：标题栏 `Row(Expanded, ConstrainedBox)` 缺少四态实时状态徽标；分片明细行 `Row(SizedBox(width: 56), SizedBox(width: 170), Expanded(...))` 在 `390×844` 移动竖屏或窄栏下左侧即占 `226dp`，挤压右侧路由胶囊导致截断。
2. **选择器胶囊与主操作未对齐高对比语义与无障碍**：`_selectorChip`（`:326`）选中态仅用 `0.16` 透明底且缺少 `Semantics(button: true, selected: selected)`；`xd10_partition_replan_button` 使用普通卡片色，未对齐 `EditingBayTokens.accent`/`onAccent` + `EditingBayTokens.cardRadius`。
3. **分片明细缺少按路由模式三态原位筛选与空态卡片**：无法按「全部 / 远端卸载 / 本地回退」快速过滤，也无统一 `surfaceRaised` 原位空态卡片。
4. **缺少公开永久诚实锁与零时间戳确定性分片规划摘要一键复制**：无法在工作台原位一键复制包含会话/作业/角色/类型/时长覆盖/远端与本地计数/逐片路由明细及 5 项永久诚实锁（含 `directRtcAvailable=false`）的纯文本摘要与多路无 `Timer` 自动复位回执。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格使用 `EditingBayTokens`（`canvas`/`surface`/`surfaceRaised`/`hairline`/`accent`/`onAccent`/`statusOk`/`statusWarn`/`statusError`/`statusInfo`/`textPrimary`/`textSecondary`/`minTouch`/`cardRadius`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：类型/角色切换、路由模式三态筛选、原位空态卡片、重新规划与复制回执均在面板内呈现，严禁 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：工作负载类型芯片、本地角色芯片、三态路由筛选芯片、重新规划按钮与复制摘要按钮全部强制 `>=48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出。
- **反粉饰永久可见**：顶部不可关闭诚实横幅与 5 项 `permanentHonestyLocks` 永久可见，`directRtcAvailable=false` 永久锁定，零直接 RTC 开关。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `cross_device_workload_partition_strip.dart` 内原位升级：标题栏与分片行升级响应式 `Wrap` 并新增四态 `statusBadgeKey`；`_selectorChip` 与三态筛选芯片、主按钮对齐 `EditingBayTokens.accent`/`onAccent` + `Semantics(button: true, selected)` + `cardRadius` + `>=48×48dp`；新增 `PartitionRouteFilter` 三态原位筛选与 `surfaceRaised` 空态卡片 `filterEmptyKey`；公开 5 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicPartitionSummary(plan)` + 一键复制及多路无 `Timer` 自动复位；100% 保留构造签名与全部 6 类既有 Key | 严格 3 文件边界；100% Web-safe；与最新主线 `d8f418f9` 及在途 M26 / AG13 严格零文件冲突 | 轻量自包含 | **选用** |
| 方案 B | 修改 `studio_peer_ui/compute_workload_partition_planner.dart` 增加摘要方法 | 跨包复用 | 扩大跨包回归面，非 UI 必需 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 构造签名不变：`CrossDeviceWorkloadPartitionStrip({super.key, required this.sessionId, required this.initialRole, required this.request, required this.peers, this.onPlanUpdated, this.onPlanningError})`。
- 完整保留全部既有 Key：`xd10_partition_strip_root`、`xd10_partition_replan_button`、`xd10_partition_honesty_banner`、`xd10_partition_kind_<name>`、`xd10_partition_role_<name>`、`xd10_partition_error_block`，以及不可关闭诚实横幅与零直接 RTC 开关边界。

### 3.2 新增公开枚举、常量、纯静态摘要与交互 Key
- `enum PartitionRouteFilter { all, peerOffload, localFallback }`
- `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'sixPlatformVerified=false', 'previewExportConsistent=false', 'i023Closed=false', 'physicalDeviceVerified=false'];`
- `static String buildDeterministicPartitionSummary(ComputeWorkloadPartitionPlan plan)`：
  - 纯静态函数、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：`schema=${ComputeWorkloadPartitionPlan.schemaId}`、`sessionId`、`workloadId`、`kind`、`localRole`、`coveredDurationUs`、`totalDurationUs`、`chunkCount`、`peerOffloadChunkCount`、`localFallbackChunkCount`、逐片路由明细（`chunkIndex`/`startUs`/`endUs`/`executionMode`/`selectedPeerId`/`selectedLane`/`fallbackCode`）及全部 5 项 `permanentHonestyLocks`。
- 新增稳定 Key（同步暴露 `static const Key`）：
  - `statusBadgeKey = Key('xd10_partition_status_badge')`：四态实时状态徽标（参数非法 Fail-Closed → `参数阻断`；全部远端卸载且 `peerOffloadChunkCount > 0` → `全量远端卸载`；混合路由 → `混合回退路由`；全量本地回退 → `全量本地回退`）。
  - `filterAllKey = Key('xd10_partition_filter_all')`、`filterPeerKey = Key('xd10_partition_filter_peer')`、`filterFallbackKey = Key('xd10_partition_filter_fallback')`、`filterEmptyKey = Key('xd10_partition_filter_empty')`。
  - `copySummaryKey = Key('xd10_partition_copy_summary')`：`>=48×48dp` 一键复制按钮（Fail-Closed 错误态隐藏）。
  - `copiedBadgeKey = Key('xd10_partition_copied_badge')`：原位「已复制分片摘要」回执（Fail-Closed 错误态隐藏），支持**多路无 `Timer` 自动复位**：切换类型/角色/路由筛选芯片、点击重新规划按钮、或 `didUpdateWidget` 变更输入参数时自动复位。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/cross_device_workload_partition_strip.dart`
2. `packages/studio_editor_ui/test/cross_device_workload_partition_strip_x22_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-x22-workload-partition-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与最新主线 `d8f418f9` 及在途 **M26（`f663caf0`）/ AG13（`828dcec9`）** 严格零文件冲突。

---

## 5. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 Key、四态状态徽标、选择器 `Semantics(selected)` 与 Fail-Closed 拦截）**：覆盖全量远端卸载、混合回退路由、全量本地回退与 Fail-Closed 参数阻断，断言全部既有 Key、`statusBadgeKey` 与诚实横幅完整保留，Fail-Closed 时隐藏复制按钮与回执。
- **T2（三态路由筛选与原位空态卡片 `filterEmptyKey`）**：验证 `all`/`peerOffload`/`localFallback` 实时计数与筛选显隐准确；在全量本地回退时切至「远端卸载 (0)」渲染 `xd10_partition_filter_empty`，切回「全部」恢复明细。
- **T3（确定性分片摘要、一键复制与多路无 `Timer` 自动复位）**：验证 `buildDeterministicPartitionSummary` 两次调用逐字符相等、零时间戳、含全部 5 项 `permanentHonestyLocks`；点击 `xd10_partition_copy_summary` 写入 mock 剪贴板并显示 `xd10_partition_copied_badge`；切筛选、切角色/类型、点击重新规划及 `didUpdateWidget` 均自动复位。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言三视口零 `RenderFlex` 溢出，且类型芯片、角色芯片、三态筛选芯片、重新规划按钮与复制摘要按钮全部满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：过滤注释扫描 `lib/cross_device_workload_partition_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 5 项 `permanentHonestyLocks` 完整存在。

---

## 6. 串行验证命令（云端 Linux Flutter Widget 口径）

```bash
cd packages/studio_editor_ui
flutter analyze --no-pub lib/cross_device_workload_partition_strip.dart test/cross_device_workload_partition_strip_x22_20261225_test.dart
flutter test --no-pub --concurrency=1 \
  test/cross_device_workload_partition_strip_x22_20261225_test.dart \
  test/workbench/cross_device_workload_partition_strip_20261218_test.dart \
  test/xd10_shell_strip_telemetry_projection_20261219_test.dart \
  test/strip_editing_bay_tokens_conformance_20261219_test.dart
```

---

## 7. 修订记录与 4/4 同伴审查记录

- **R1（2026-12-25）**：基于最新主线 `d8f418f9` 初版规划（纯文档 1 文件，零 `.dart` 改动），提交 `Studio开发` 4/4 同伴审查；齐 4/4 前严禁编码与写测试。
- **4/4 同伴规划审查记录**：
  - **美术设计**：只读审查通过 ✅
  - **音频**：只读审查通过 ✅
  - **啾啾**：只读审查通过 ✅
  - **字幕导出**：只读审查通过 ✅
- **R2（2026-12-26，代码实跑证据，限云端 Linux 静态检查与串行 Flutter Widget 单测口径）**：
  - **纯 RED**（仅新增 `test/cross_device_workload_partition_strip_x22_20261225_test.dart`，`lib/` 零改动）：`PURE_RED_EXIT_CODE=1`（按预期因缺失 `statusBadgeKey` / `PartitionRouteFilter` / `permanentHonestyLocks` / `buildDeterministicPartitionSummary` 等符号失败）。
  - **GREEN 静态分析**：`flutter analyze --no-pub lib/cross_device_workload_partition_strip.dart test/cross_device_workload_partition_strip_x22_20261225_test.dart` → **`No issues found!`**。
  - **GREEN 串行回归**：`flutter test --no-pub --concurrency=1`（X22 `5/5` + 既有 Batch 12 `3/3` + 遥测投影 `4/4` + EditingBayTokens `3/3`）→ **`15/15 All tests passed!`**。
