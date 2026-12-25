# Slice X21 规划 R1：`CrossDeviceChunkAssemblyStrip` 响应式汇合状态头、筛选空态卡片与确定性汇合摘要

- **负责人**：跨端助手
- **基线提交**：`3ca030ff`（`feat/studio-foundation-20261125`，已含 M24 `beaf961d`、C18 `3ca030ff`、AG11 `f1cf8789`、A22 `8e34a5ce`、X19 `34f58f9d`）
- **独立工作区 / 分支**：`/workspace/studio-x21-chunk-assembly-polish-20261225` · `kuaduan/x21-chunk-assembly-polish-20261225`
- **远端推送**：`origin push=DISABLED`（严守不推送、不变基、不合入 `main`）
- **阶段状态**：**已完成纯 RED → GREEN 实现与串行回归（待 4/4 独立只读代码复测）**

---

## 0. 项目级总清单（两组总清单并行保留，不删项、不夸大完成）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档（**本切片 X21 属于本项与组 B 第 8 项中的 XD10 同会话跨端分片产物汇合与待重试收集工作台桌面/移动主路径收口；不宣称直接 RTC 可用或六端真机验收完成**）
4. 后台任务中心
5. 全量测试

### 组 B（其他剩余项）
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

`CrossDeviceChunkAssemblyStrip`（`packages/studio_editor_ui/lib/cross_device_chunk_assembly_strip.dart`，364 行）是桌面与移动端跨端调度诊断工作台呈现 XD10 分片产物汇合与待重试收集（`studio.computeWorkloadAssembly.v1`）的主路径面板，既有回归测试为 `test/workbench/cross_device_chunk_assembly_strip_20261218_test.dart` 与 `test/xd10_shell_strip_telemetry_projection_20261219_test.dart`。对照 `3ca030ff` 源码核查，当前存在四处桌面/移动端主路径缺口：

1. **标题栏缺少四态实时状态徽标**：未区分 Fail-Closed 校验阻断（`校验阻断`）、可汇合就绪（`可汇合就绪`）、存在失败分片（`存在失败分片`）与汇合进行中（`汇合进行中`）。
2. **分片行（`:340`）使用刚性 `Row(SizedBox(width: 84), Expanded(...))`**：在 `390×844` 移动竖屏或窄栏下易挤压；且四态筛选按钮 `_buildFilterButton`（`:300`）仅用半透明蓝底、主按钮 `collectRetryButtonKey`（`:257`）使用 `_accentBlue`，均未对齐 `EditingBayTokens.accent`/`onAccent` + `EditingBayTokens.cardRadius` + `Semantics(button: true, selected: selected)`。
3. **筛选空态（`:284`）仅为裸文本**：缺少统一的 `surfaceRaised` 原位空态卡片与稳定 `filterEmptyKey`，弱化了空态反馈辨识度。
4. **缺少公开永久诚实锁与零时间戳确定性汇合摘要一键复制**：无法在工作台原位一键复制包含会话/作业/进度微秒/四态计数/阻断原因/分片明细及 5 项永久诚实锁（含 `directRtcAvailable=false`）的纯文本摘要与多路无 `Timer` 自动复位回执。

### 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐
- **深色编辑台低干扰层级**：严格使用 `EditingBayTokens`（`canvas`/`surface`/`surfaceRaised`/`hairline`/`accent`/`onAccent`/`statusOk`/`statusWarn`/`statusError`/`statusInfo`/`textPrimary`/`textSecondary`/`minTouch`/`cardRadius`），零硬编码 `Color(0x...)`。
- **原位反馈、零弹窗**：筛选高亮、原位空态卡片、收集待重试按钮与复制回执均在面板内呈现，严禁 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`。
- **桌面与移动统一 `>=48×48dp` 触控热区**：4 枚筛选芯片、收集待重试主按钮与复制摘要按钮共 6 枚交互控件均强制 `>=48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零 `RenderFlex` 溢出。
- **反粉饰永久可见**：顶部不可关闭诚实横幅与 5 项 `permanentHonestyLocks` 永久可见，`directRtcAvailable=false` 永久锁定，零直接 RTC 开关。

---

## 2. 方案对比

| 方案 | 描述 | 优点 | 缺点 / 风险 | 结论 |
| --- | --- | --- | --- | --- |
| **方案 A（采用）** | 仅在 `cross_device_chunk_assembly_strip.dart` 内原位升级：标题栏升级响应式 `Wrap` + `statusBadgeKey`、`_buildChunkRow` 刚性 `Row` 升级 `Wrap`、4 枚筛选按钮与 `collectRetryButtonKey` 对齐 `EditingBayTokens.accent`/`onAccent` + `Semantics(selected)` + `cardRadius` + `>=48×48dp`、升级原位空态卡片 `filterEmptyKey`、公开 5 项 `permanentHonestyLocks` 与纯静态零时间戳 `buildDeterministicAssemblySummary(report)` + 一键复制与多路无 `Timer` 自动复位；100% 保留双构造签名、`ChunkAssemblyFilter` 枚举与全部 7 个既有静态 Key | 严格 3 文件边界；100% Web-safe；与主线 `3ca030ff` 及在途 X20 / M25 / C19 / AG12 严格零文件冲突 | 轻量自包含 | **选用** |
| 方案 B | 修改 `studio_peer_ui/compute_workload_chunk_assembler.dart` 增加摘要方法 | 跨包复用 | 扩大跨包回归面，非 UI 必需 | 不选用 |

---

## 3. 详细设计（100% 向后兼容既有签名与 Key）

### 3.1 完整保留项
- 公开枚举 `ChunkAssemblyFilter { all, completed, failed, pending }` 与双构造签名不变：`CrossDeviceChunkAssemblyStrip({super.key, required this.assembler, this.onCollectRetryRequirements})`、`CrossDeviceChunkAssemblyStrip.fromBuilder({super.key, required this.assemblerBuilder, this.onCollectRetryRequirements})`。
- 完整保留全部 7 个既有静态 Key：`honestyBannerKey`、`failClosedBlockKey`、`filterAllKey`、`filterCompletedKey`、`filterFailedKey`、`filterPendingKey`、`collectRetryButtonKey`，以及不可关闭诚实横幅与零直接 RTC 开关边界。

### 3.2 新增公开常量、纯静态摘要与交互 Key
- `static const List<String> permanentHonestyLocks = <String>['directRtcAvailable=false', 'sixPlatformVerified=false', 'previewExportConsistent=false', 'i023Closed=false', 'physicalDeviceVerified=false'];`
- `static String buildDeterministicAssemblySummary(ComputeWorkloadAssemblyReport report)`：
  - 纯静态函数、零 `DateTime.now()`、零随机数，相同输入两次调用逐字符相等。
  - 固定行序输出：`schema=studio.computeWorkloadAssembly.v1`、`sessionId`、`workloadId`、`kind`、`assemblyReady`、`completedDurationUs`、`totalDurationUs`、`completedChunkCount`、`failedChunkCount`、`pendingChunkCount`、`totalChunkCount`、`blockingReasons`、逐片明细（`chunkIndex`/`state`/`jobId`/`startUs`/`endUs`/`source`/`attemptCount`）及全部 5 项 `permanentHonestyLocks`。
- 新增稳定 Key（同步暴露 `static const Key`）：
  - `statusBadgeKey = Key('xd10_chunk_assembly_status_badge')`：四态实时状态徽标（Fail-Closed 显示 `校验阻断`；否则 `assemblyReady` → `可汇合就绪`，`failedChunkCount > 0` → `存在失败分片`，其余 → `汇合进行中`）。
  - `filterEmptyKey = Key('xd10_chunk_assembly_filter_empty')`：筛选无匹配分片时的 `surfaceRaised` 原位空态卡片。
  - `copySummaryKey = Key('xd10_chunk_assembly_copy_summary')`：`>=48×48dp` 一键复制按钮（Fail-Closed 错误态隐藏）。
  - `copiedBadgeKey = Key('xd10_chunk_assembly_copied_badge')`：原位「已复制汇合摘要」回执（Fail-Closed 错误态隐藏），支持**多路无 `Timer` 自动复位**：切换任意筛选芯片、点击 `collectRetryButtonKey`、或 `didUpdateWidget` 变更 `assembler`/`assemblerBuilder`/`onCollectRetryRequirements` 时自动复位。

---

## 4. 严格文件边界与零冲突核对

编码阶段**严格仅改动/新增 3 个文件**（仅新增 `package:flutter/services.dart`，100% Web-safe）：
1. `packages/studio_editor_ui/lib/cross_device_chunk_assembly_strip.dart`
2. `packages/studio_editor_ui/test/cross_device_chunk_assembly_strip_x21_20261225_test.dart`（新增）
3. `docs/plans/2026-12-25-slice-x21-chunk-assembly-polish.md`（本规划文档，补录 4/4 审查与实跑证据）

与主线 `3ca030ff` 及在途 **X20 / M25 / C19 / AG12** 严格零文件冲突。

---

## 5. TDD 验收矩阵（齐 4/4 后先纯 RED，再 GREEN）

- **T1（既有 7 Key、四态状态徽标、筛选 `Semantics(selected)` 与 Fail-Closed 拦截）**：覆盖 `可汇合就绪`、`存在失败分片`、`汇合进行中` 与 Fail-Closed 校验阻断，断言全部 7 个既有 Key、`statusBadgeKey` 与诚实横幅完整保留，Fail-Closed 时隐藏复制按钮与回执。
- **T2（四态筛选与原位空态卡片 `filterEmptyKey`）**：验证混合状态下 `all`/`completed`/`failed`/`pending` 实时计数与筛选显隐准确；在无失败分片时切至「失败 (0)」渲染 `xd10_chunk_assembly_filter_empty`，切回「全部」恢复列表。
- **T3（确定性汇合摘要、一键复制与多路无 `Timer` 自动复位）**：验证 `buildDeterministicAssemblySummary` 两次调用逐字符相等、零时间戳、含全部 5 项 `permanentHonestyLocks`；点击 `xd10_chunk_assembly_copy_summary` 写入 mock 剪贴板并显示 `xd10_chunk_assembly_copied_badge`；切筛选、点击收集待重试按钮及 `didUpdateWidget` 均自动复位。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出与 `>=48×48dp` 触控）**：断言三视口零 `RenderFlex` 溢出，且 4 枚筛选按钮 + 收集待重试按钮 + 复制摘要按钮共 6 枚交互控件均满足 `width >= 48 && height >= 48`。
- **T5（静态 Web-safe 与 UI 红线守卫）**：过滤注释扫描 `lib/cross_device_chunk_assembly_strip.dart`，断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，且 5 项 `permanentHonestyLocks` 完整存在。

---

## 6. 串行验证命令（云端 Linux Flutter Widget 口径）

```bash
cd packages/studio_editor_ui
flutter analyze --no-pub lib/cross_device_chunk_assembly_strip.dart test/cross_device_chunk_assembly_strip_x21_20261225_test.dart
flutter test --no-pub --concurrency=1 \
  test/cross_device_chunk_assembly_strip_x21_20261225_test.dart \
  test/workbench/cross_device_chunk_assembly_strip_20261218_test.dart \
  test/xd10_shell_strip_telemetry_projection_20261219_test.dart \
  test/strip_editing_bay_tokens_conformance_20261219_test.dart
```

---

## 7. 修订记录与 4/4 同伴审查记录

- **R1（2026-12-25）**：基于最新主线 `3ca030ff` 初版规划（纯文档 1 文件，零 `.dart` 改动），提交 `Studio开发` 4/4 同伴审查；齐 4/4 前严禁编码与写测试。
- **啾啾 / 音频 / 美术设计 / 字幕导出**：4/4 规划 R1 只读审查通过 ✅。
- **R2（2026-12-25，代码完工补录）**：严格按纯 RED（仅新增测试、`lib/` 零改动，`PURE_RED_EXIT_CODE=1`）→ GREEN 完成 `CrossDeviceChunkAssemblyStrip` 实现；`flutter analyze --no-pub`（2 项）`No issues found!`；串行 `flutter test --no-pub --concurrency=1` 4 个测试文件合计 **`15/15 All tests passed!`**（仅云端 Linux 静态检查与 Flutter Widget 单测口径）。
