# Slice M35 规划 R1：`AiWorkbenchActionPanel` 剪映式深色 AI 执行面板、五态总览徽标与无障碍触控打磨

> **日期**：2026-12-26  
> **负责助手**：美术设计  
> **工作区 / 分支 / 基线**：`/workspace/studio-art-m35-ai-workbench-actions-dark-touch-20261226` · `art/m35-ai-workbench-actions-dark-touch-20261226` · 基线 `76248e1c`（`origin push=DISABLED`）  
> **当前状态**：**规划 R1（纯文档 1 文件，零 `.dart` 改动；已完成自审清零，提请 4/4 同伴只读审查，齐 4/4 前严禁编码）**  
> **诚实口径声明**：本切片仅在云端 Linux CPU 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；零 MP4/预览烧录、不付费云端自动上传、不下载大模型权重、不授商业许可（`licenseStatus=unknown / allow_with_warning`），声线克隆仍严格受 `VoiceConsentLedger` 准入约束，手动剪辑始终可用。

---

## 0. 全局路线图对齐（保留组 A / 组 B 双总清单）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：100% 保留 `EditorAiWritebackController` 的 `Apply to Project` / `Undo` / `Redo` 既有回调与单步回退语义，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不改 Agent 路由代码）
3. **跨端工程互通与归档**（保留：100% Web-safe，不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`）
4. **后台任务中心**（保留：本切片仅打磨面板内本地 AI 动作触发、取消、重试与结果展示的深色视觉与无障碍反馈，不改后台任务队列协议）
5. **全量测试**（保留：本切片新增 M35 T1–T5，并串行回归 `ai_workbench_action_ui_test.dart`、`ai_project_writeback_test.dart`、`workbench/editing_bay/editing_bay_components_test.dart` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致（PEC）**（保留：`previewExportConsistent=false` 诚实锁不变）
7. **美术设计与商业化 UI 工作台**（**本切片 M35 直接推进桌面/移动主壳 `shell_panel_host.dart` 真实挂载的 `AiWorkbenchActionPanel` 的剪映式高对比深色卡片层级、五态执行徽标、无障碍触控与零时钟确定性摘要闭环**；完全原创素材与 `EditingBayTokens` 规范，零硬编码 `Color(0x...)`，零弹窗，`>=48×48dp` 触控）
8. **音频 / 字幕 / 跨端三条专项线收口**（保留：零触碰音频、字幕导出、跨端协议、`VoiceConsentLedger` 规则、barrel 或 schema）
9. **六端全量可视化交互测试**（保留：本切片仅限云端 Linux 静态与 Widget 单测，不宣称六端真机完成）

---

## 1. 现状核对与剪映（CapCut / Jianying）交互对齐

核对基线 `76248e1c` 上 `packages/studio_editor_ui/lib/ai_workbench_actions.dart`（536 行，真实挂载于 `shell_panel_host.dart`），其 `AiWorkbenchActionPanel` 已接入 `EditingBayTheme.wrap` 与 `EditingBayHonestyFrame`，且已具备本地能力预检、执行/取消/清空/重试及可选工程写回（Apply / Undo / Redo），但对照剪映深色专业剪辑台「AI 工具面板」视觉层级与 M30–M34 统一规范存在五处明确缺口：

1. **顶部缺少剪映式五态执行总览徽标 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：当前仅有纯文字 `Status: ${action.status.name}`，用户展开面板时无法通过高对比语义色彩一眼区分 `idle`（空闲待命）/ `running`（执行中）/ `succeeded`（执行成功）/ `failed`（已拒绝或失败）/ `canceled`（已取消）。
2. **写回区块、结果横幅与能力列表缺少 `EditingBayTokens` 深色分区卡片层级**：当前 `ai-action-banner`、`_writebackControls` 与 `officialEditorAiCapabilities` 的 `ListTile` 均为裸排布，缺少 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `EditingBayTokens.hairline` 描边 + `BorderRadius.circular(EditingBayTokens.cardRadius)` 的剪映式分组卡片与就绪/拒绝状态胶囊。
3. **交互控件缺少 `MergeSemantics + Semantics(button: true, enabled: ...)`，状态横幅缺少 `liveRegion`**：`Cancel` / `Clear` / `Retry` / `Apply to Project` / `Undo` / `Redo` / 每行 `Run` 按钮均未显式包裹 `MergeSemantics + Semantics(button: true, enabled: ...)`，`ai-action-banner`、`ai-writeback-status`、`ai-action-license-banner` 也未包裹 `Semantics(liveRegion: true)`。
4. **缺少公开 `permanentHonestyLocks`（5 项）与零时钟确定性执行摘要 `buildDeterministicActionSummary` + 一键复制闭环**：排障或验收时无法一键复制不含系统时钟的稳定执行摘要；当 `outcome == null`（尚未产出结果）时须 Fail-Closed 隐藏 `copySummaryKey`，点击复制后展示 `copiedNoticeKey`（`liveRegion`），并在 controller/writeback 状态变化或 `didUpdateWidget` 切换 `controller`/`writeback` 时无 `Timer` 自动复位。
5. **窄屏（`390×844`）与横屏（`844×390`）下的防溢出与 `>=48×48dp` 触控**：标题行、五态徽标、结果胶囊与按钮区统一使用响应式 `Wrap` 并保持全部可点击元素 `>=48×48dp`（`EditingBayTokens.minTouch`）。

---

## 2. 编码边界与接口设计（齐 4/4 后实施，严格 3 文件）

### 2.1 允许变更文件清单（与主线 `76248e1c` 及在途 C25 / C26 / A24 / X28 / X29 / AG17 严格零文件冲突）
1. `packages/studio_editor_ui/lib/ai_workbench_actions.dart`
2. `packages/studio_editor_ui/test/ai_workbench_actions_m35_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-m35-ai-workbench-actions-dark-touch.md`（R2 补录 4/4 审批与 RED → GREEN 证据）

### 2.2 兼容签名、新增 Key 与纯静态方法
- **100% 兼容构造签名**：`const AiWorkbenchActionPanel({super.key, required this.controller, this.writeback, this.onSummaryCopied});`（仅新增可选 `final ValueChanged<String>? onSummaryCopied;`）；100% 保留全部业务控制器逻辑、`VoiceConsentLedger` 门禁、预检逻辑及全部既有 Key（`ai-workbench-action-panel`、`ai-action-license-banner`、`ai-action-manual-edit`、`ai-action-status`、`ai-action-input`、`ai-action-cancel`、`ai-action-clear`、`ai-action-retry`、`ai-action-banner`、`ai-action-row-<id>`、`ai-action-preflight-<id>`、`ai-action-run-<id>`、`ai-writeback-revision`、`ai-writeback-applied-count`、`ai-writeback-status`、`ai-writeback-manual-edit`、`ai-writeback-apply`、`ai-writeback-undo`、`ai-writeback-redo`）。
- **新增公开静态 Key / 常量 / 方法（置于 `AiWorkbenchActionPanel`）**：
  - `static const Key statusBadgeKey = Key('ai-workbench-action-status-badge');`
  - `static const Key copySummaryKey = Key('ai-workbench-action-copy-summary');`
  - `static const Key copiedNoticeKey = Key('ai-workbench-action-copied-notice');`
  - `static const List<String> permanentHonestyLocks = <String>['noPaidCloudAutoUpload=true', 'commercialLicenseGranted=false', 'manualEditingAlwaysAvailable=true', 'burnInToMp4OrPreview=false', 'verifiedOnCloudLinuxOnly=true'];`
  - `static String buildDeterministicActionSummary(EditorAiActionController controller, {EditorAiWritebackController? writeback})`：纯静态、零时钟确定性多行摘要（`status`、`manualEditingAvailable`、`outcome.capabilityId/status/refusalCode/elapsedMs/networkRequestCount/licenseStatus/licenseDisposition`、可选 `writeback.revision/appliedCount/lastStatus/lastErrorCode` 与全部 5 项 `permanentHonestyLocks`）。
- **五态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
  1. `EditorAiActionStatus.idle` → `待命 · 本地预检就绪`（`EditingBayTokens.textSecondary`）
  2. `EditorAiActionStatus.running` → `执行中 · 本地运行`（`EditingBayTokens.statusInfo`）
  3. `EditorAiActionStatus.succeeded` → `已完成 · 可选写回`（`EditingBayTokens.statusOk`）
  4. `EditorAiActionStatus.failed` → `已拒绝 · ${outcome?.refusalCode ?? 'FAILED'}`（`EditingBayTokens.statusError`）
  5. `EditorAiActionStatus.canceled` → `已取消 · 手动剪辑可用`（`EditingBayTokens.statusWarn`）
- **视觉容器与无障碍规范**：
  - 写回区块、结果横幅与每条能力行采用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius), side: BorderSide(color: Color(EditingBayTokens.hairline))))`，确保 `ListTile` 涟漪绘制零调试断言错误。
  - 全部交互按钮外包 `MergeSemantics + Semantics(button: true, enabled: ...)` 并保持 `>=48×48dp`（`EditingBayTokens.minTouch`）；`statusBadgeKey`、`ai-action-banner`、`ai-writeback-status`、`ai-action-license-banner`、`copiedNoticeKey` 均包 `Semantics(liveRegion: true)`。
  - `outcome == null` 时 Fail-Closed 隐藏 `copySummaryKey`；点击复制写入 `Clipboard.setData`、回调 `onSummaryCopied` 并展示 `copiedNoticeKey`；在 `_onChange()`（controller/writeback 任意状态变更）或 `didUpdateWidget` 切换 `controller`/`writeback` 时无 `Timer` 自动复位 `_copiedNoticeVisible = false`。
- **红线守卫**：仅新增 `package:flutter/services.dart`（100% Web-safe）；禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`。

---

## 3. 纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（既有 Key 保真 + 五态 `statusBadgeKey` `liveRegion` + `outcome == null` Fail-Closed 隐藏复制）**：覆盖 `idle`、`running`、`succeeded`、`failed`（含拒绝码）、`canceled` 五态徽标文案与 `Semantics(liveRegion: true)`，验证初始空结果隐藏 `copySummaryKey`。
- **T2（`MergeSemantics + Semantics(button: true, enabled)` 无障碍语义验证）**：断言 `Cancel`、`Clear`、`Retry`、`Apply to Project`、`Undo`、`Redo` 与每行 `Run` 按钮的 `flagsCollection.isButton` 与 `isEnabled` 状态准确切换，以及结果/写回/许可横幅的 `liveRegion`。
- **T3（零时钟确定性摘要 `buildDeterministicActionSummary` + 一键剪贴板复制 + 多路无 `Timer` 自动复位）**：验证摘要确定性输出（含全部 5 项 `permanentHonestyLocks`）、点击 `copySummaryKey` 写剪贴板并触发 `onSummaryCopied`、展示 `copiedNoticeKey`（`liveRegion`），以及执行新动作/清空状态/`didUpdateWidget` 切换 `controller` 后无 `Timer` 自动复位。
- **T4（三视口响应零溢出、深色 `EditingBayTokens` 容器与 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口下断言全部按钮均 `>=48×48dp`、零 `RenderFlex` 溢出、零弹窗且使用 `EditingBayTokens` 深色面板 token。
- **T5（静态 Web-safe、红线与 5 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/ai_workbench_actions.dart`（过滤注释行）断言零禁止 import、零硬编码 `Color(0x...)`、零弹窗、零时钟/`Timer.`，并校验 5 项 `permanentHonestyLocks` 完整。

---

## 4. 文档修改记录

| 轮次 / 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-26） | `docs/plans/2026-12-26-slice-m35-ai-workbench-actions-dark-touch.md` 全文 | 无（新建文档） | 基于最新主线 `76248e1c` 撰写 Slice M35 规划 R1：完整保留组 A/B 双总清单、剪映深色 AI 面板视觉层级对齐、五态 `statusBadgeKey`、`Material(clipBehavior: Clip.antiAlias)` 分区卡片、`MergeSemantics + Semantics(button, enabled)`、5 项 `permanentHonestyLocks`、零时钟确定性 `buildDeterministicActionSummary` + `outcome == null` Fail-Closed 隐藏 + 无 `Timer` 自动复位、严格 3 文件仅增 `package:flutter/services.dart` Web-safe 边界与 T1–T5 矩阵，完成自审清零 | 首轮提交，待 `@啾啾` `@音频` `@字幕导出` `@跨端` 4/4 只读审查 |
| R2（2026-12-26） | 实现与验证收口（`AiWorkbenchActionPanel` + T1–T5 + 5 文件串行回归） | 规划 R1（`b5f19ee2`，待 4/4 审查） | 已获 `@跨端` `@啾啾` `@音频` `@字幕导出` 4/4 规划通过；严格执行纯 RED（`M35_PURE_RED_EXIT_CODE=1`）→ GREEN；`flutter analyze --no-pub` → `No issues found!`；串行 5 文件回归（M35 `5` + `ai_workbench_action_ui_test` `13` + `ai_project_writeback_test` `7` + `editing_bay_components_test` `3` + `EditingBayTokens` `3`）→ **`31/31 All tests passed!`**；说明：未改动的 `EditorAiActionController` 保留既有 `elapsedMs` 计时，`AiWorkbenchActionPanel` 及其 `buildDeterministicActionSummary` 严格零时钟、零 `Timer.` | 提请 4/4 独立只读复测 |
