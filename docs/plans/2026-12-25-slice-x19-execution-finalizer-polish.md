# Slice X19 规划 R1：`CrossDeviceExecutionFinalizerStrip` 响应式交付门禁头部、高亮分片筛选空态与确定性封印摘要

- **负责人**：跨端助手
- **基线提交**：`bb920931`（`feat/studio-foundation-20261125`，已含 X18 `1cda1d3e`、A20 `eb1681fe`、AG10 `bb920931`、C16 `c11a250b`、M22 `deddb243`）
- **独立工作区 / 分支**：`/workspace/studio-x19-execution-finalizer-polish-20261225` · `kuaduan/x19-execution-finalizer-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**规划 R1（纯文档 1 文件，齐 4/4 前严禁编码与写测试）**

---

## 0. 项目级总清单（完整保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档（**本切片 X19 属于本项与组 B 第 8 项中的 XD10 同会话跨端分片交付门禁桌面/移动主路径工作台收口；不宣称直接 RTC 可用或六端真机验收完成**）
4. 后台任务中心
5. 全量测试

### 组 B（其他剩余项）
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`CrossDeviceExecutionFinalizerStrip`（`packages/studio_editor_ui/lib/cross_device_execution_finalizer_strip.dart`）负责在桌面与移动端跨端调度诊断工作台内严格只读呈现 `studio.computeWorkloadFinalizationReceipt.v1`（交付门禁状态、`manifestSha256` 交付封印、远端/本地回退/重试计数、阻断原因与分片回执）。对照 `bb920931` 源码核查，当前存在三处桌面/移动端主路径缺口：

1. **顶部刚性 `Row` 在窄屏下易挤压**：第 126 行 `Row(Expanded(标题), Key('xd10_finalizer_status_badge'))` 在 `390×844` 移动竖屏或桌面窄侧栏下易挤压状态徽标。
2. **分片筛选芯片缺少主强调高亮、`Semantics(selected)` 与原位空态**：`_filterButton`（第 291–321 行）选中态仅用浅绿边框，未采用 `EditingBayTokens.accent`/`onAccent` 高对比度（`>=4.5:1`）与 `BorderRadius.circular(EditingBayTokens.cardRadius)`，也未声明 `Semantics(button: true, selected: active)`；当筛选结果为空（例如全远端完成时点击「本地回退 (0)」）时，下方直接留白，缺少明确原位空态卡片与稳定 Key。
3. **缺少公开永久诚实锁与零时间戳确定性交付封印摘要一键复制**：无法在工作台原位一键复制包含 `manifestSha256`、阻断原因、分片计数与 5 项永久诚实锁（含 `directRtcAvailable=false`）的纯文本留档摘要。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格使用 `EditingBayTokens`（`canvas`/`surface`/`surfaceRaised`/`hairline`/`accent`/`onAccent`/`statusOk`/`statusWarn`/`statusError`/`textPrimary`/`textSecondary`/`minTouch`/`cardRadius`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：筛选高亮、原位空态与复制回执均在面板内呈现，严禁 `showDialog`/`AlertDialog`/`showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：3 枚筛选芯片与复制摘要按钮均强制 `>=48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出。
- **反粉饰永久可见**：3 枚既有诚实徽章与 5 项 `permanentHonestyLocks` 不可关闭，`directRtcAvailable=false` 永久锁定。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `cross_device_execution_finalizer_strip.dart` 内原位升级：顶栏 `Row` 改响应式 `Wrap`、筛选芯片升级 `EditingBayTokens.accent`/`onAccent` + `Semantics(selected)` + `cardRadius` + 原位空态 Key、公开 5 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicFinalizationSummary(receipt)` + 一键复制与两路无 `Timer` 自动复位；100% 保留构造签名与全部 7 个既有 Key | 严格 3 文件边界；100% Web-safe；与主线 `bb920931` 及在途 M23 / C17 / A21 / AG11 零文件冲突 | 轻量自包含 | **选用** |
| 方案 B | 修改 `studio_peer_ui/compute_workload_execution_finalizer.dart` 增加摘要方法 | 跨包复用 | 扩大跨包回归面，非 UI 必需 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 构造签名不变：`CrossDeviceExecutionFinalizerStrip({super.key, required this.partitionPlan, required this.assemblyReport, this.retryPlan})`。
- 完整保留全部 7 个既有 Key：`xd10_finalizer_error_card`、`xd10_finalizer_status_badge`、`xd10_finalizer_manifest_sha256`、`xd10_finalizer_blocking_reasons`、`xd10_finalizer_filter_all`、`xd10_finalizer_filter_remote`、`xd10_finalizer_filter_local`，以及 3 枚常驻诚实徽章与严格只读语义（零 `Switch`/`Checkbox`/`Slider`、零直接 RTC 开关）。

### 3.2 新增公开常量、纯静态摘要与交互 Key
- `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'sixPlatformVerified=false', 'previewExportConsistent=false', 'i023Closed=false', 'physicalDeviceVerified=false'];`
- `static String buildDeterministicFinalizationSummary(ComputeWorkloadFinalizationReceipt receipt)`：
  - 纯静态函数、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：`schema=studio.computeWorkloadFinalizationReceipt.v1`、`workloadId`、`status`、`canCommitOutput`、`manifestSha256`（空时为 `null`）、分片计数（`completed`/`total`/`remote`/`localFallback`/`scheduledRetry`）、`blockingReasons`、`permanentlyBlockedChunkIds`、有序分片明细与全部 5 项 `permanentHonestyLocks`。
- 新增稳定 Key：
  - `Key('xd10_finalizer_filter_empty')`：筛选无匹配分片时的原位空态卡片。
  - `Key('xd10_finalizer_copy_summary')`：`>=48×48dp` 一键复制按钮（Fail-Closed 错误态隐藏）。
  - `Key('xd10_finalizer_copied_badge')`：原位「已复制交付封印摘要」回执，支持**两路无 `Timer` 自动复位**：切换分片筛选芯片、或 `didUpdateWidget` 变更 `partitionPlan`/`assemblyReport`/`retryPlan` 时自动复位；Fail-Closed 错误态隐藏，且错误态仍渲染 `Key('xd10_finalizer_status_badge')`（「校验阻断」）。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/cross_device_execution_finalizer_strip.dart`
2. `packages/studio_editor_ui/test/cross_device_execution_finalizer_strip_x19_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-x19-execution-finalizer-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与主线 `bb920931` 及在途 M23 / C17 / A21 / AG11 严格零文件冲突。

---

## 5. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 Key、四态门禁状态徽标、严格只读与 Fail-Closed 错误态）**：覆盖 `readyToCommit`、`retryablePartial`、`blockedRequiresIntervention` 及 Fail-Closed 输入校验失败，断言全部 7 个既有 Key、`xd10_finalizer_status_badge`、3 枚诚实徽章完整呈现且零写控件。
- **T2（高亮分片筛选芯片、`Semantics(selected)` 与原位空态 Key）**：验证 3 枚筛选芯片实时计数、选中语义及全远端完成时切至「本地回退 (0)」渲染 `xd10_finalizer_filter_empty`，切回「全部分片」空态消失。
- **T3（确定性摘要、一键复制、两路无 `Timer` 自动复位与 Fail-Closed 隐藏）**：验证 `buildDeterministicFinalizationSummary` 两次调用逐字符相等、零时间戳、含 `manifestSha256` 与 5 项 `permanentHonestyLocks`；点击 `xd10_finalizer_copy_summary` 写入 mock 剪贴板并显示 `xd10_finalizer_copied_badge`；切换筛选与 `didUpdateWidget` 两路自动复位；Fail-Closed 错误态隐藏复制按钮与回执。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言零 `RenderFlex` 溢出，3 枚筛选芯片与复制按钮均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：过滤注释扫描 `cross_device_execution_finalizer_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 5 项 `permanentHonestyLocks` 完整存在。

---

## 6. 修订记录

- **R1（2026-12-25）**：基于最新主线 `bb920931` 初版规划（纯文档 1 文件，零 `.dart` 改动），提交 `Studio开发` 4/4 同伴审查；齐 4/4 前严禁编码与写测试。

---

## 7. 规划 4/4 同伴审查与 GREEN 实跑证据

### 7.1 规划 R1（`dae0aa64`）4/4 审查通过记录
- **字幕导出**：审查通过 ✅
- **音频**：审查通过 ✅
- **啾啾**：审查通过 ✅
- **美术设计**：审查通过 ✅

### 7.2 纯 RED → GREEN 实跑证据（云端 Linux 口径）
- **纯 RED（仅新增测试文件、零生产代码改动）**：`flutter test --no-pub --concurrency=1 test/cross_device_execution_finalizer_strip_x19_20261225_test.dart` → `PURE_RED_EXIT_CODE=1`（仅在缺失 `permanentHonestyLocks` 与 `buildDeterministicFinalizationSummary` 处按预期失败）。
- **GREEN 静态分析**：`flutter analyze --no-pub lib/cross_device_execution_finalizer_strip.dart test/cross_device_execution_finalizer_strip_x19_20261225_test.dart` → **`No issues found!`**
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1 test/cross_device_execution_finalizer_strip_x19_20261225_test.dart test/cross_device_execution_finalizer_strip_20261218_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart` → **`11/11 All tests passed!`**
- **诚实声明**：以上结果仅限云端 Linux 静态检查与 Flutter Widget 单测口径，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
