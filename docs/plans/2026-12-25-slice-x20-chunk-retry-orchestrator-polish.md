# Slice X20 规划 R1：`CrossDeviceChunkRetryOrchestratorStrip` 响应式重试编排头、三态改派筛选空态与确定性重试摘要

- **负责人**：跨端助手
- **基线提交**：`f1cf8789`（`feat/studio-foundation-20261125`，已含 X19 `34f58f9d`、A22 `8e34a5ce`、AG11 `f1cf8789`、C17 `2b37f190`、A21 `50e55c63`、M23 `e5d973f5`）
- **独立工作区 / 分支**：`/workspace/studio-x20-chunk-retry-polish-20261225` · `kuaduan/x20-chunk-retry-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**编码与验证完成（R2，已齐 4/4 规划审查并完成纯 RED → GREEN，提请 4/4 代码独立复测）**

---

## 0. 项目级总清单（完整保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档（**本切片 X20 属于本项与组 B 第 8 项中的 XD10 同会话跨端失败分片重试与故障节点避让编排工作台桌面/移动主路径收口；不宣称直接 RTC 可用或六端真机验收完成**）
4. 后台任务中心
5. 全量测试

### 组 B（其他剩余项）
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`CrossDeviceChunkRetryOrchestratorStrip`（`packages/studio_editor_ui/lib/cross_device_chunk_retry_orchestrator_strip.dart`，359 行）负责在桌面与移动端跨端调度诊断工作台内呈现 XD10 Batch 16 失败分片重试与故障节点避让编排计划（`studio.computeChunkRetryPlan.v1`），既有回归测试为 `test/workbench/cross_device_chunk_retry_orchestrator_strip_20261218_test.dart` 与 `test/xd10_shell_strip_telemetry_projection_20261219_test.dart`。对照 `f1cf8789` 源码核查，当前存在四处桌面/移动端主路径缺口：

1. **标题栏缺少四态实时状态徽标**：未区分 Fail-Closed 校验阻断（`校验阻断`）、存在永久阻断分片（`存在永久阻断`）、已排期重试（`已排期重试`）与无待重试分片（`无待重试分片`）。
2. **分片重排行（`:338`）使用刚性 `Row(SizedBox(width: 96), Expanded(...))`**：在 `390×844` 移动竖屏或窄栏中易挤压；且策略切换按钮 `_policyButton`（`:216`）仅用半透明蓝底，未对齐 `EditingBayTokens.accent`/`onAccent` + `EditingBayTokens.cardRadius` + `Semantics(button: true, selected: selected)`。
3. **缺少重试分配三态筛选与原位空态**：当同时存在远端节点改派与本地兜底升级时，无法原位筛选「全部重排 / 改派远端节点 / 本地兜底重排」，且无匹配项时缺少清晰原位空态卡片。
4. **缺少公开永久诚实锁与零时间戳确定性重试计划摘要一键复制**：无法在工作台原位一键复制包含会话/作业/策略参数/改派明细/永久阻断分片及 5 项永久诚实锁（含 `directRtcAvailable=false`）的纯文本摘要与多路无 `Timer` 自动复位回执。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格使用 `EditingBayTokens`（`canvas`/`surface`/`surfaceRaised`/`hairline`/`accent`/`onAccent`/`statusOk`/`statusWarn`/`statusError`/`statusInfo`/`textPrimary`/`textSecondary`/`minTouch`/`cardRadius`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：策略按钮高亮、三态筛选高亮、原位空态与复制回执均在面板内呈现，严禁 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：4 枚既有策略按钮、3 枚筛选芯片与复制摘要按钮均强制 `>=48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出。
- **反粉饰永久可见**：顶部不可关闭诚实横幅与 5 项 `permanentHonestyLocks` 永久可见，`directRtcAvailable=false` 永久锁定，零直接 RTC 开关。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `cross_device_chunk_retry_orchestrator_strip.dart` 内原位升级：标题栏升级响应式 `Wrap` + `statusBadgeKey`、`_buildAssignmentRow` 刚性 `Row` 升级 `Wrap`、策略按钮对齐 `EditingBayTokens.accent`/`onAccent` + `Semantics(selected)` + `cardRadius`、新增三态重排筛选与原位空态、公开 5 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicRetryPlanSummary(plan)` + 一键复制与多路无 `Timer` 自动复位；100% 保留构造签名与全部 6 个既有静态 Key | 严格 3 文件边界；100% Web-safe；与主线 `f1cf8789` 及在途 C18 / M24 严格零文件冲突 | 轻量自包含 | **选用** |
| 方案 B | 修改 `studio_peer_ui/compute_chunk_retry_orchestrator.dart` 增加摘要方法 | 跨包复用 | 扩大跨包回归面，非 UI 必需 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 构造签名不变：`CrossDeviceChunkRetryOrchestratorStrip({super.key, required this.partitionPlan, required this.assemblyReport, required this.localRole, required this.availablePeers, this.initialPolicy = const ComputeChunkRetryPolicy()})`。
- 完整保留全部 6 个既有静态 Key：`honestyBannerKey`、`failClosedBlockKey`、`toggleExcludeFailedKey`、`toggleLocalFallbackKey`、`decreaseAttemptsKey`、`increaseAttemptsKey`，以及不可关闭诚实横幅与零直接 RTC 开关边界。

### 3.2 新增公开常量、纯静态摘要与交互 Key
- `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'sixPlatformVerified=false', 'previewExportConsistent=false', 'i023Closed=false', 'physicalDeviceVerified=false'];`
- `static String buildDeterministicRetryPlanSummary(ComputeChunkRetryPlan plan)`：
  - 纯静态函数、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：`schema=studio.computeChunkRetryPlan.v1`、`sessionId`、`workloadId`、`kind`、`localRole`、`skippedCompleted`、`skippedPending`、`reassignedPeerCount`、`localFallbackRetryCount`、`permanentlyBlockedChunkIds`、逐条重排明细（`chunkIndex`/`jobId`/`nextAttemptNumber`/`target`/`excludedPeerIds`/`finalLocalEscalation`）及全部 5 项 `permanentHonestyLocks`。
- 新增稳定 Key（同步暴露 `static const Key`）：
  - `statusBadgeKey = Key('xd10_retry_orch_status_badge')`：四态实时状态徽标（Fail-Closed 显示 `校验阻断`，否则按永久阻断 / 已排期重试 / 无待重试分片展示）。
  - 三态重排筛选芯片（全 `>=48×48dp` + `Semantics(button: true, selected: ...)` + `EditingBayTokens.accent`/`onAccent` + `cardRadius`；Fail-Closed 错误态隐藏）：
    - `filterAllKey = Key('xd10_retry_orch_filter_all')`：`全部重排 (<total>)`
    - `filterReassignedKey = Key('xd10_retry_orch_filter_reassigned')`：`远端改派 (<reassigned>)`
    - `filterLocalKey = Key('xd10_retry_orch_filter_local')`：`本地兜底 (<local>)`
  - `filterEmptyKey = Key('xd10_retry_orch_filter_empty')`：筛选无匹配项时的原位空态卡片。
  - `copySummaryKey = Key('xd10_retry_orch_copy_summary')`：`>=48×48dp` 一键复制按钮（Fail-Closed 错误态隐藏）。
  - `copiedBadgeKey = Key('xd10_retry_orch_copied_badge')`：原位「已复制重试编排摘要」回执，支持**多路无 `Timer` 自动复位**：切换避让故障节点/本地兜底策略、增减最大尝试次数、切换筛选芯片、或 `didUpdateWidget` 变更输入参数时自动复位；Fail-Closed 错误态隐藏。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/cross_device_chunk_retry_orchestrator_strip.dart`
2. `packages/studio_editor_ui/test/cross_device_chunk_retry_orchestrator_strip_x20_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-x20-chunk-retry-orchestrator-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与主线 `f1cf8789` 及在途 **C18 / M24** 严格零文件冲突。

---

## 5. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 6 Key、四态状态徽标、策略按钮 `Semantics(selected)` 与 Fail-Closed 拦截）**：覆盖 `已排期重试`、`存在永久阻断`、`无待重试分片` 与 Fail-Closed 校验阻断，断言全部 6 个既有 Key、`statusBadgeKey` 与诚实横幅完整保留，Fail-Closed 时隐藏复制按钮与回执。
- **T2（三态重排筛选芯片与原位空态）**：验证远端改派/本地兜底混合场景下 `all`/`reassigned`/`local` 实时计数与筛选准确；零本地兜底时切至「本地兜底 (0)」渲染 `xd10_retry_orch_filter_empty`，切回「全部重排」恢复列表。
- **T3（确定性重试摘要、一键复制与多路无 `Timer` 自动复位）**：验证 `buildDeterministicRetryPlanSummary` 两次调用逐字符相等、零时间戳、含全部 5 项 `permanentHonestyLocks`；点击 `xd10_retry_orch_copy_summary` 写入 mock 剪贴板并显示 `xd10_retry_orch_copied_badge`；策略切换、最大尝试次数调整、切换筛选芯片及 `didUpdateWidget` 均自动复位。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言三视口零 `RenderFlex` 溢出，且 4 枚策略按钮 + 3 枚筛选芯片 + 复制按钮共 8 枚交互控件均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：过滤注释扫描 `lib/cross_device_chunk_retry_orchestrator_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 5 项 `permanentHonestyLocks` 完整存在。

---

## 6. 串行验证命令（云端 Linux Flutter Widget 口径）

```bash
cd packages/studio_editor_ui
flutter analyze --no-pub lib/cross_device_chunk_retry_orchestrator_strip.dart test/cross_device_chunk_retry_orchestrator_strip_x20_20261225_test.dart
flutter test --no-pub --concurrency=1 \
  test/cross_device_chunk_retry_orchestrator_strip_x20_20261225_test.dart \
  test/workbench/cross_device_chunk_retry_orchestrator_strip_20261218_test.dart \
  test/xd10_shell_strip_telemetry_projection_20261219_test.dart \
  test/strip_editing_bay_tokens_conformance_20261219_test.dart
```

---

## 7. 修订记录与 4/4 同伴审查记录

- **R1（2026-12-25，`48bf6db7`）**：基于最新主线 `f1cf8789` 初版规划（纯文档 1 文件，零 `.dart` 改动），提交 `Studio开发` 4/4 同伴审查。
  - **4/4 规划审查通过**：音频 ✅ / 美术设计 ✅ / 啾啾 ✅ / 字幕导出 ✅。
- **R2（2026-12-25，代码交付）**：严格执行纯 RED（仅新增测试、`lib/` 零改动，`PURE_RED_EXIT_CODE=1`）→ GREEN TDD 实现（严格 3 文件，100% Web-safe）。
  - **云端 Linux 静态分析**：`flutter analyze --no-pub lib/cross_device_chunk_retry_orchestrator_strip.dart test/cross_device_chunk_retry_orchestrator_strip_x20_20261225_test.dart` → **`No issues found!`**
  - **云端 Linux 串行单测**：`flutter test --no-pub --concurrency=1`（X20 `5/5` + `workbench/cross_device_chunk_retry_orchestrator_strip_20261218_test.dart` `3/3` + `xd10_shell_strip_telemetry_projection_20261219_test.dart` `4/4` + `strip_editing_bay_tokens_conformance_20261219_test.dart` `3/3`）→ **`15/15 All tests passed!`**
  - **诚实口径**：仅限云端 Linux 静态检查与 Flutter Widget 单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
