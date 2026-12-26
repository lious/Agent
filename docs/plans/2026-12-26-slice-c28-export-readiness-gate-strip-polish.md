# Slice C28 规划 R1：`CaptionExportReadinessGateStrip` 剪映式深色外挂字幕导出准入门禁条、五态总览徽标与全量无障碍打磨

> **日期**：2026-12-26  
> **负责助手**：字幕导出  
> **工作区 / 分支 / 基线**：`/workspace/studio-caption-c28-20261226` · `caption/c28-export-readiness-gate-strip-polish-20261226` · 基线 `d4f75685`（`origin push=DISABLED`）  
> **当前状态**：**R2 已完成纯 RED → GREEN 实现与云端 Linux 自测（`flutter analyze --no-pub` 0 issues，6 文件串行回归 `23/23 All tests passed!`），提请 4/4 独立只读复测**  
> **诚实口径声明**：本切片仅在云端 Linux CPU 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub -j 1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返（`arbitraryAssLosslessClaimed=false`）；严守 **外挂侧车导出、绝不烧录字幕进 MP4/预览**（`burnInToMp4OrPreview=false`）、**ASR 绝不覆盖手改**（`asrNeverOverwritesManual=true`）、零 `CaptionStore` 写入与零弹窗。

---

## 0. 全局路线图对齐（完整保留组 A / 组 B 双总清单，两组均未清零）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片为只读外挂字幕导出准入门禁诊断条，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不改 Agent 路由代码）
3. **跨端工程互通与归档**（保留：零新增 import、100% Web-safe，不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`）
4. **后台任务中心**（保留：不改后台任务队列协议）
5. **全量测试**（保留：本切片新增 C28 T1–T5 并串行回归 5 份既有相关测试；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致（PEC）**（保留：`previewExportConsistent=false` 永久诚实锁不变）
7. **美术设计与商业化 UI 工作台**（保留：使用既有 `EditingBayTokens` 语义色，零硬编码 `Color(0x...)`，不改 `workbench_editing_bay_theme.dart`）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 C28 直接推进 I-010 字幕专项线核心主壳门禁条 `CaptionExportReadinessGateStrip`（挂载于 `caption_delivery_diagnostics_dock.dart:692`）的剪映式五态总览、全量无障碍语义、6 项永久诚实锁与四路无 `Timer` 自动复位闭环**）
9. **六端全量可视化交互测试**（保留：本切片仅限云端 Linux 静态检查与 Widget 单测，不宣称六端真机完成）

---

## 1. 现状核查与剪映（CapCut / Jianying）交互逻辑对齐

核查新主线 `d4f75685` 上 `packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart`（598 行，真实挂载于 `CaptionDeliveryDiagnosticsDock`）：已具备 SRT / WebVTT / ASS 多格式外挂导出准入门禁计算、`blockOnOverlapConflicts` 重叠阻塞策略开关、4 枚格式状态筛选芯片、按格式导出回调与 `package:flutter/services.dart` 零时钟摘要复制（**零新增 import**）。

对照剪映（CapCut）专业深色工作台「外挂字幕导出前准入核验（SRT / VTT / ASS）」交互习惯与 C24–C27 统一打磨规范，逐项列出当前五处缺口与对齐逻辑：
1. **剪映式顶部五态总览徽标（`statusBadgeKey` + `Semantics(liveRegion: true)`）**：剪映在字幕导出门禁顶部以高对比语义色一眼区分「校验失败（Fail-Closed）/ 存在阻塞格式 / 全格式可导出（含警告）/ 全格式可导出 / 空载（无待导出格式）」，而当前仅有 2 态且无 `liveRegion`，在输入校验失败时甚至未渲染状态徽标。
2. **剪映式全量控件无障碍语义（`MergeSemantics + Semantics(button: true, selected, enabled)`）**：当前 `caption_readiness_block_overlap_toggle`、`caption_readiness_copy_summary` 与各格式导出按钮 `caption_readiness_export_<format>` 均缺少 `MergeSemantics + Semantics(button, selected/enabled)`；4 枚筛选芯片虽有 `Semantics`，但未包 `MergeSemantics` 且 Key 落在内层 `InkWell` 上，读屏器聚焦时语义与触控节点分离。
3. **关键提示与报错横幅即时播报（`Semantics(liveRegion: true)`）**：`copiedBadgeKey`、校验失败提示（`validationErrorKey`）与筛选空态提示（`filterEmptyKey`）均缺少 `Semantics(liveRegion: true)`。
4. **6 项永久诚实锁（`permanentHonestyLocks`）统一暴露**：在 100% 保留既有 4 枚诚实芯片与 `buildDeterministicReadinessSummaryText` 既有键序的基础上，新增公开 `permanentHonestyLocks` 常量并追加至确定性摘要尾部，确保跨切片口径一致。
5. **剪映式四路无 `Timer` 自动复位与可选复制回调**：补齐「重叠阻塞切换 / 筛选芯片切换 / 点击格式导出按钮 / `didUpdateWidget` 输入变化」四路零时钟无 `Timer` 自动复位 `_copiedSummary`，并新增向后兼容的可选 `onSummaryCopied` 回调。

---

## 2. 方案对比

| 方案 | 结论与理由 |
| --- | --- |
| **A. 原位打磨 `CaptionExportReadinessGateStrip`（兼容构造签名 + 保留全部既有 Key 与门禁计算逻辑）** | **选用**。零破坏 `CaptionDeliveryDiagnosticsDock` 挂载与既有 Batch 16 / C13 / Compact 测试；零新增 import（100% Web-safe），一次收口五态 `liveRegion` 徽标、全量按钮语义、6 项 `permanentHonestyLocks` 与四路无 `Timer` 自动复位。 |
| B. 重写 `evaluateCaptionExportReadinessGate` 或新建独立 Strip | 不选。文档层门禁计算逻辑已稳定，新建 Strip 会造成主壳双份维护。 |

---

## 3. 详细设计

### 3.1 兼容签名、公开静态 Key 别名与既有不变量（100% 保留）
- **向后兼容构造签名**：保留原有必填/可选参数不变，仅追加可选 `final ValueChanged<String>? onSummaryCopied;`。
- **保留全部既有 Key 字符串并公开静态常量**（零破坏任何既有测试）：
  - `static const Key statusBadgeKey = Key('caption_readiness_status_badge');`
  - `static const Key copiedBadgeKey = Key('caption_readiness_copied_badge');`
  - `static const Key blockOverlapToggleKey = Key('caption_readiness_block_overlap_toggle');`
  - `static const Key copySummaryKey = Key('caption_readiness_copy_summary');`
  - `static const Key filterAllKey = Key('caption_readiness_filter_all');`
  - `static const Key filterReadyKey = Key('caption_readiness_filter_ready');`
  - `static const Key filterWarningKey = Key('caption_readiness_filter_warning');`
  - `static const Key filterBlockedKey = Key('caption_readiness_filter_blocked');`
  - 新增 2 枚语义横幅 Key：`validationErrorKey = Key('caption_readiness_validation_error')`、`filterEmptyKey = Key('caption_readiness_filter_empty')`。
- **保留全部既有 4 枚诚实芯片文案**（`绝不烧录字幕`、`不宣称任意 ASS 无损`、`ASR 绝不覆盖手改`、`仅云端 Linux 验证`）与每格式导出按钮 Key `Key('caption_readiness_export_${item.format.name}')`。

### 3.2 五态总览徽标（`statusBadgeKey`，`Semantics(liveRegion: true)`）
全部使用 `EditingBayTokens` 语义色（零硬编码 `Color(0x...)`），并保持既有 `'全格式可导出'` / `'存在阻塞格式'` 子串兼容：
1. **输入校验失败（Fail-Closed）**（`_validationError != null || report == null`）：`校验失败（Fail-Closed）`（`EditingBayTokens.statusError`），且 Fail-Closed 隐藏 `copySummaryKey`。
2. **存在阻塞格式**（`report.blockedFormats.isNotEmpty`）：`存在阻塞格式`（`EditingBayTokens.statusError`）。
3. **全格式可导出 · 含警告**（`report.warningFormats.isNotEmpty`）：`全格式可导出（含警告）`（`EditingBayTokens.statusWarn`）。
4. **全格式可导出**（`report.readyFormats.isNotEmpty`）：`全格式可导出`（`EditingBayTokens.statusOk`）。
5. **空载无待导出格式**（`report.formats.isEmpty`）：`空载（无待导出格式）`（`EditingBayTokens.textSecondary`）。

### 3.3 全量无障碍语义、6 项永久诚实锁与四路无 `Timer` 复位
- **全量交互控件 `MergeSemantics + Semantics(button: true, selected/enabled)` + `>= EditingBayTokens.minTouch`（48×48dp）**：
  1. `blockOverlapToggleKey`（`selected: _blockOnOverlapConflicts`）
  2. `copySummaryKey`（`selected: _copiedSummary`）
  3. 4 枚筛选芯片 `filterAllKey` / `filterReadyKey` / `filterWarningKey` / `filterBlockedKey`（`selected: _filter == value`，Key 置于 `MergeSemantics`）
  4. 各格式导出按钮 `Key('caption_readiness_export_${item.format.name}')`（`enabled: item.canExport`，Key 置于 `MergeSemantics`）
- **`Semantics(liveRegion: true)`**：覆盖 `statusBadgeKey`、`copiedBadgeKey`、`validationErrorKey` 与 `filterEmptyKey`。
- **6 项永久诚实锁（`permanentHonestyLocks`）**：
  - `asrNeverOverwritesManual=true`
  - `burnInToMp4OrPreview=false`
  - `arbitraryAssLosslessClaimed=false`
  - `verifiedOnCloudLinuxOnly=true`
  - `sixPlatformVerified=false`
  - `previewExportConsistent=false`
  - 并在 `buildDeterministicReadinessSummaryText` 保留全部既有字段后追加 `; honestyLocks=[...]` 确定性尾段（严格零时钟，禁用 `DateTime.now` / `Timer.`）。
- **四路无 `Timer` 自动复位**：触发重叠阻塞开关、切换 4 枚筛选芯片、点击任意可导出格式按钮或 `didUpdateWidget` 输入变化时，立即置 `_copiedSummary = false`。

---

## 4. 文件边界（严格 3 文件，齐 4/4 后实施）

1. `packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart`（**零新增 import**，100% Web-safe）
2. `packages/studio_editor_ui/test/caption_export_readiness_gate_c28_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-c28-export-readiness-gate-strip-polish.md`（编码后补录 R2 审批与 RED → GREEN 实证）

- 与最新主线 `d4f75685` 及在途切片（A25 / M37 / X31）**严格零文件冲突**。
- 绝不触碰 `CaptionStore`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、音频/I-023、跨端协议、编辑器逆操作、schema 或共享检出 `/workspace/agent-foundation-20261125`。

---

## 5. 纯 RED → GREEN 验收矩阵与串行回归集

- **T1（既有 Key 保真 + 五态 `liveRegion` `statusBadgeKey` + 校验失败 Fail-Closed 隐藏复制）**：依次覆盖校验失败、存在阻塞格式、全格式可导出（含警告）、全格式可导出与空载 5 态，断言 `statusBadgeKey` 文案与 `isLiveRegion == true`，并验证校验失败态隐藏 `copySummaryKey` 且 `validationErrorKey` 为 `liveRegion`。
- **T2（全量 6 枚控制按钮 + 导出按钮 `MergeSemantics + Semantics(button, selected/enabled)` 与横幅 `liveRegion`）**：逐一断言 `blockOverlapToggleKey`、`copySummaryKey`、4 枚筛选芯片的 `isButton == true` 与点击前后 `isSelected`（`Tristate.isFalse` ↔ `Tristate.isTrue`），断言可导出/已阻塞格式按钮 `isEnabled` 准确反映 `canExport`，并断言 `copiedBadgeKey` 与 `filterEmptyKey` 为 `liveRegion`。
- **T3（零时钟确定性摘要 + `onSummaryCopied` + 四路无 `Timer` 自动复位）**：验证 `buildDeterministicReadinessSummaryText` 同输入字节级恒等且包含既有键序与全部 6 项 `permanentHonestyLocks`；点击 `copySummaryKey` 写入剪贴板、触发 `onSummaryCopied` 并展示 `copiedBadgeKey`；分别经切换筛选芯片、点击格式导出按钮、切换重叠阻塞开关及 `didUpdateWidget` 更新输入四路径立即复位 `_copiedSummary`。
- **T4（三视口零溢出 + `>= 48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口下渲染无 `RenderFlex` 溢出、零弹窗，且全部交互控件满足 `>= EditingBayTokens.minTouch`。
- **T5（静态 Web-safe、红线与 6 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/caption_export_readiness_gate_strip.dart`（过滤注释行）断言零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`/`Color(0x`/`showDialog`/`AlertDialog`/`SimpleDialog`/`Dialog(`/ `showModalBottomSheet`/`DateTime.now`/`Timer.`/`CaptionStore`，并校验 6 项 `permanentHonestyLocks`。

### 串行回归集（实施后实跑，已逐一核实路径存在）
1. `test/caption_export_readiness_gate_c28_20261226_test.dart`（新增）
2. `test/caption_export_readiness_gate_strip_20261218_test.dart`
3. `test/caption_export_readiness_gate_c13_20261225_test.dart`
4. `test/caption_export_readiness_gate_strip_compact_20261224_test.dart`
5. `test/caption_delivery_diagnostics_dock_c25_20261226_test.dart`
6. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 6. 文档修改记录

| 轮次 / 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1 / 2026-12-26 | `docs/plans/2026-12-26-slice-c28-export-readiness-gate-strip-polish.md` 全文 | 无（新建文档） | 基于最新主线 `d4f75685` 撰写 Slice C28 规划 R1：完整保留组 A/B 双总清单，对齐剪映外挂字幕导出准入门禁习惯，规划 `CaptionExportReadinessGateStrip` 五态 `liveRegion` `statusBadgeKey`、全量按钮与导出按钮 `MergeSemantics + Semantics(button, selected/enabled)`、`liveRegion` 横幅、6 项 `permanentHonestyLocks`、四路无 `Timer` 自动复位、严格 3 文件零新增 import Web-safe 边界与 T1–T5 矩阵，完成自审清零 | 首轮提交，待 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 只读审查 |
| R2 / 2026-12-26 | `docs/plans/2026-12-26-slice-c28-export-readiness-gate-strip-polish.md` 状态与第 6 节；`packages/studio_editor_ui/lib/caption_export_readiness_gate_strip.dart`；`packages/studio_editor_ui/test/caption_export_readiness_gate_c28_20261226_test.dart` | R1 纯规划（1 文件 `+126`） | 齐 4/4 审查通过（`@啾啾`、`@音频`、`@跨端`、`@美术设计`）后按纯 RED（`C28_PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现：为 100% 兼容冻结 C13 T1/T2 断言，含警告态 `statusBadgeKey` 采用双 `Text`（`'全格式可导出'` + `' · 含警告'`，`Semantics(liveRegion: true, label: '全格式可导出（含警告）')`），筛选芯片与导出按钮 `Key` 保留在 `InkWell` / `FilledButton.icon` 上并由外层 `MergeSemantics + Semantics(button, selected/enabled)` 包裹；实跑 `flutter analyze --no-pub` → `No issues found!`，串行 6 文件回归（C28 `5` + Batch 16 `3` + C13 `5` + Batch 22 `2` + C25 `5` + EditingBayTokens `3`）→ **`23/23 All tests passed!`** | 4/4 审查通过后实施完成，提请 4/4 独立只读复测 |
