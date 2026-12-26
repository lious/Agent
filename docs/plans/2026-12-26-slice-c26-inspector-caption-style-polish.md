# Slice C26 规划 R1：`InspectorCaptionStyleControls` 剪映式字幕样式检查器五态总览徽标、无障碍语义与零时钟确定性摘要打磨

> **日期**：2026-12-26  
> **负责助手**：字幕导出  
> **工作区 / 分支 / 基线**：`/workspace/studio-caption-c26-20261226` · `caption/c26-inspector-caption-style-polish-20261226` · 基线 `8b60bb20`（`origin push=DISABLED`）  
> **诚实口径声明**：本切片仅在云端 Linux CPU 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；零 MP4/预览烧录（`burnInToMp4OrPreview=false`、`styleEffectId` 始终为 `null`），手改字幕受保护不被 ASR 覆盖。

---

## 0. 全局路线图对齐（保留组 A / 组 B 双总清单）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：继续严格经由 `controller.applyDocumentEditOperation` 走官方单步 `SetCaptionStyle` / `RemoveCaptionStyle` / `CompoundEditOperation` 撤销重做栈，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：与 AG16 `timeline.caption.setStyle` 预设词表与 `studio.caption_style.v1` 结构保持 100% 一致，不改 Agent 路由代码）
3. **跨端工程互通与归档**（保留：100% Web-safe，不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`）
4. **后台任务中心**（保留：本切片不涉及后台任务中心）
5. **全量测试**（保留：本切片新增 C26 T1–T5 并串行回归 `inspector_caption_style_and_effect_enabled_c1_20261225_test.dart`、`inspector_caption_style_batch_c10_20261225_test.dart`、`caption_timeline_delivery_mount_c5_20261225_test.dart`、`caption_qa_bilingual_mount_c8_20261225_test.dart` 与 `EditingBayTokens` Conformance；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致（PEC）**（保留：`previewExportConsistent=false` 诚实锁不变，零 MP4/预览烧录）
7. **美术设计与商业化 UI 工作台**（保留：严格复用 `EditingBayTokens`，零硬编码 `Color(0x...)`，零弹窗，`>=48×48dp` 触控）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 C26 直接推进字幕专项线在桌面/移动主壳检查器 `professional_workbench_panels.dart` L425 真实挂载的核心面板 `InspectorCaptionStyleControls` 的剪映式五态总览、无障碍语义与零时钟确定性样式摘要闭环**；零触碰音频、跨端协议、barrel 或 schema）
9. **六端全量可视化交互测试**（保留：本切片仅限云端 Linux 静态与 Widget 单测，不宣称六端真机完成）

---

## 1. 现状核对与剪映（CapCut / Jianying）交互对齐

核对基线 `8b60bb20` 上 `packages/studio_editor_ui/lib/inspector_caption_style_controls.dart`（737 行，真实挂载于 `professional_workbench_panels.dart` L425），已完整实现 `studio.caption_style.v1` 预设（干净白字 / 黑底白字 / 黑描边黄字 / 粗体强调）、字号步进、启停、恢复默认、描边/底色、应用到全部/重置全部与 `fontRefs` 切换，但对照剪映「文本 → 样式」深色专业检查器习惯与已落地的 C20–C25 存在五处明确缺口：

1. **顶部缺少剪映式五态语义总览徽标 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：剪映检查器顶部始终用一眼可读的状态徽标反馈当前选中字幕的样式态与锁定态，当前仅有纯标题文本，无法第一时间区分「无字幕（空态）/ 字幕轨已锁定（FIELD_LOCKED）/ 默认样式（未写入）/ 样式已停用 / 样式已启用」。
2. **全部选择与操作按钮缺少 `MergeSemantics + Semantics(button: true, selected, enabled)` 无障碍语义**：字幕选择、4 枚预设、字号加减、启停样式、恢复默认、3 枚描边、底色开关、应用到全部/重置全部及 `fontRefs` 按钮均为裸 `OutlinedButton`，未向读屏暴露 `selected` / `enabled`；锁定提示横幅与操作结果行亦缺少 `Semantics(liveRegion: true)`。
3. **缺少公开 `permanentHonestyLocks`（6 项）与零时钟确定性样式摘要 `buildDeterministicStyleSummary` + 一键复制闭环**：字幕验收/排障时无法一键导出当前文档字幕样式的确定性快照；空态（无字幕）须 Fail-Closed 隐藏复制按钮，复制反馈 `copiedNoticeKey`（`liveRegion`）须在切字幕、提交修改或切换 `controller` 时无 `Timer` 自动复位。
4. **`didUpdateWidget` 未在切换 `controller` 时重置陈旧状态**：宿主更换 `widget.controller` 时，旧 `_selectedCaptionId`、`_lastOutcome`、`_copiedNoticeVisible` 会跨工程残留。
5. **顶部标题行需响应式 `Wrap` 防窄屏溢出**：确保在 `360×640`、`768×1024`、`1440×900` 三视口下标题、五态徽标与复制按钮均零溢出且触控尺寸 `>=48×48dp`。

---

## 2. 编码边界与接口设计（齐 4/4 后实施，严格 3 文件）

### 2.1 允许变更文件清单（与主线 `8b60bb20` 及在途 C25 / A24 / X28 / AG17 / M34 零文件冲突）
1. `packages/studio_editor_ui/lib/inspector_caption_style_controls.dart`
2. `packages/studio_editor_ui/test/inspector_caption_style_controls_c26_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-c26-inspector-caption-style-polish.md`（R2 补录审批与 RED → GREEN 证据）

### 2.2 兼容签名、新增 Key 与纯静态方法
- **兼容构造签名**：`const InspectorCaptionStyleControls({super.key, required this.controller, this.onSummaryCopied});`（`final ValueChanged<String>? onSummaryCopied;` 可选，100% 兼容既有调用）。
- **100% 保留全部既有 Key 与行为**：`inspector-caption-style-section`、`inspector-caption-style-redline-note`、`inspector-caption-style-empty`、`inspector-caption-style-select-<id>`、`inspector-caption-style-summary`、`inspector-caption-style-locked-banner`、`inspector-caption-style-preset-<id>`、`inspector-caption-style-fontsize-dec`/`value`/`inc`、`inspector-caption-style-toggle-enabled`、`inspector-caption-style-remove`、`inspector-caption-style-outline-<w>`、`inspector-caption-style-bg-toggle`、`inspector-caption-style-apply-all`、`inspector-caption-style-remove-all`、`inspector-caption-style-font-default`/`<id>`、`inspector-caption-style-outcome`。
- **新增公开静态 Key / 常量 / 方法**：
  - `static const Key statusBadgeKey = Key('inspector-caption-style-status-badge');`
  - `static const Key copySummaryKey = Key('inspector-caption-style-copy-summary');`
  - `static const Key copiedNoticeKey = Key('inspector-caption-style-copied-notice');`
  - `static const List<String> permanentHonestyLocks = <String>['burnInToMp4OrPreview=false', 'styleEffectIdIsNull=true', 'asrNeverOverwritesManualEdits=true', 'arbitraryAssLosslessRoundtrip=false', 'previewExportConsistent=false', 'verifiedOnLinuxCpuOnly=true'];`
  - `static String buildDeterministicStyleSummary(Map<String, dynamic> projectJson, {String? activeCaptionId})`：纯静态、零时钟确定性多行摘要（`activeCaptionId`、`trackLocked`、`styleState`、`presetId`、`fontSize`、`outlineWidth`、`backgroundOpacity`、`fontRef`、`captionCount`、`unlockedCaptionCount`、`styledUnlockedCount` 及全部 6 项 `permanentHonestyLocks`）。
- **五态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
  1. 空态（无字幕）→ `无文档字幕`（`EditingBayTokens.textSecondary`）
  2. 轨道已锁定（`isTrackLocked`）→ `字幕轨已锁定（FIELD_LOCKED）`（`EditingBayTokens.statusWarn`）
  3. 当前字幕未写入样式（`currentStyle == null`）→ `默认样式 · 未写入`（`EditingBayTokens.textSecondary`）
  4. 当前字幕样式已停用（`!styleEnabled`）→ `样式已停用 · ${activeFontSize}px`（`EditingBayTokens.statusWarn`）
  5. 当前字幕样式已启用（`styleEnabled`）→ `样式已启用 · ${activePresetId ?? 'custom'} · ${activeFontSize}px`（`EditingBayTokens.statusOk`）
- **无障碍与多路复位**：
  - 全部交互按钮外包 `MergeSemantics + Semantics(button: true, selected: ..., enabled: ...)`，`locked-banner`、`outcome`、`copiedNoticeKey` 均包 `Semantics(liveRegion: true)`。
  - 空态 Fail-Closed 隐藏 `copySummaryKey`；点击 `copySummaryKey` 写入 `Clipboard.setData`、回调 `onSummaryCopied`、展示 `copiedNoticeKey`；切换选中字幕、`_commit` 任意样式操作、`didUpdateWidget` 切换 `controller` 三路径无 `Timer` 自动复位 `_copiedNoticeVisible = false`（切换 `controller` 同时复位 `_selectedCaptionId` 与 `_lastOutcome`）。
- **红线守卫**：仅新增 `package:flutter/services.dart`（100% Web-safe）；禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。

---

## 3. 纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（既有 Key 保真 + 五态 `statusBadgeKey` `liveRegion` + 空态 Fail-Closed 隐藏复制）**：覆盖空工程、默认样式、启用样式、停用样式、锁定字幕轨五态徽标文案与 `Semantics(liveRegion: true)`，验证空工程隐藏 `copySummaryKey`。
- **T2（`MergeSemantics + Semantics(button, selected, enabled)` 无障碍语义验证）**：断言字幕选择、样式预设、描边、底色、启用切换、字体按钮及禁用态批量按钮的 `flagsCollection`（`isButton`、`isSelected`、`isEnabled`），以及 `locked-banner` / `outcome` `liveRegion`。
- **T3（零时钟确定性摘要 `buildDeterministicStyleSummary` + 一键剪贴板复制 + 三路径无 `Timer` 自动复位 + `didUpdateWidget` 跨控制器复位）**：验证摘要确定性输出（含全部 6 项 `permanentHonestyLocks`）、点击 `copySummaryKey` 写剪贴板并回调 `onSummaryCopied`、显示 `copiedNoticeKey`（`liveRegion`），以及切字幕 / 执行样式编辑 / 切换 `controller` 三路径自动复位。
- **T4（三视口响应零溢出与 `>=48×48dp` 触控）**：在 `360×640`、`768×1024`、`1440×900` 视口下断言新增与既有交互控件均 `>=48×48dp`、零溢出、零弹窗。
- **T5（静态 Web-safe、红线与 6 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/inspector_caption_style_controls.dart`（过滤注释行）断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零时钟/`Timer.`，并校验 6 项 `permanentHonestyLocks` 完整。

---

## 4. 文档修改记录

| 轮次 / 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-26） | `docs/plans/2026-12-26-slice-c26-inspector-caption-style-polish.md` 全文 | 无（新建文档） | 基于主线 `8b60bb20` 撰写 Slice C26 规划 R1：完整保留组 A/B 双总清单、剪映「文本 → 样式」检查器交互对齐、五态 `statusBadgeKey`、`MergeSemantics + Semantics(button, selected, enabled)`、6 项 `permanentHonestyLocks`、零时钟确定性 `buildDeterministicStyleSummary` + 空态 Fail-Closed 隐藏 + 三路径无 `Timer` 复位 + `didUpdateWidget` 跨控制器复位、严格 3 文件仅增 `package:flutter/services.dart` Web-safe 边界与 T1–T5 矩阵，完成自审清零 | 首轮提交，待 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 只读审查 |
| R2（2026-12-26） | `docs/plans/2026-12-26-slice-c26-inspector-caption-style-polish.md` 第 4 节 | 规划 R1 待审 | 补录 4/4 同伴审批（`@啾啾` `@跨端` `@美术设计` `@音频`）与纯 RED → GREEN 实证：`C26_PURE_RED_EXIT_CODE=1` → `C26_REDLINE: CLEAN`、`flutter analyze --no-pub` `No issues found!`、6 文件串行回归（C26 `5` + C1 `6` + C10 `5` + C5 挂载 `5` + C8 挂载 `5` + EditingBayTokens `3`）`29/29 All tests passed!` | 规划 R1 齐 4/4 后实施，提交代码待 4/4 独立只读复测 |
