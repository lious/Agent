# Slice C30 Plan R1: CaptionSidecarImportDiagnosticsStrip 剪映式深色字幕边车导入预检与无障碍打磨

- **日期**：2026-12-27
- **负责助手**：`@字幕导出`
- **独立工作区 / 分支**：`/workspace/studio-caption-c30-20261227` · `caption/c30-sidecar-import-diagnostics-polish-20261227`
- **基线**：`origin/feat/studio-foundation-20261125`（本地共享基线 `3e4ccc41`）
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动；齐 4/4 审查通过前不编码）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（其余总清单）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台，3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试。
- **本切片推进项**：直接推进 **组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 B 第 3 项（字幕专项线收口）+ 组 A 第 5 项（全量测试回归覆盖）**，打磨 I-010 字幕边车导入预检条（SRT / WebVTT / ASS 重叠阻断、手改与锁定轨保护、样式告警、RTL/Emoji/多行/非整数时码与脚本诊断）。

## 二、剪映（CapCut / Jianying）交互逻辑与行为习惯逐项对齐
- **目标文件**：`packages/studio_editor_ui/lib/caption_sidecar_import_diagnostics_strip.dart`（原位打磨，**零新增 import**，100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`）。
- **逐项交互与无障碍打磨**：
  1. **100% 保留兼容构造与全部既有 Key**：仅追加可选 `VoidCallback? onSummaryCopied`；静态公开既有与新增公共 Key：`stripKey`（`caption-import-diagnostics-strip`）、`statusBadgeKey`（`caption-import-status-badge`，包裹既有 `caption-import-ready-badge` / `caption-import-blocked-badge` 及待预检/预检失败四态，不替换既有 Key）、`copiedBadgeKey`（`caption-import-copied-badge`）、`textFieldKey`（`caption-import-text-field`）、`inspectButtonKey`（`caption-import-inspect-button`）、`applyButtonKey`（`caption-import-apply-button`）、`clearButtonKey`（`caption-import-clear-button`）、`copySummaryButtonKey`（`caption-import-copy-summary`）、`parseErrorKey`（`caption-import-parse-error`）、`internalOverlapsKey`（`caption-internal-overlaps-list`）、`manualConflictsKey`（`caption-manual-conflicts-list`）、`warningsListKey`（`caption-import-warnings-list`）及 `formatChipKey(format)`（保留 `caption-format-srt`/`vtt`/`ass`）与 `manualConflictItemKey(importedCueIndex, existingCueId)`。
  2. **剪映式深色内联卡片与抗锯齿容器**：外层容器、解析错误横幅、内部重叠告警卡、手改冲突列表卡与样式降级告警卡统一升级为 `Material(clipBehavior: Clip.antiAlias)` 与 `EditingBayTokens` 深色配色 / `BorderRadius.circular(EditingBayTokens.cardRadius)`，零硬编码 `Color(0x...)`，零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `statusBadgeKey`（待预检 / 预检失败 / 可安全预检通过 / 存在阻塞冲突四态）、`copiedBadgeKey`、`parseErrorKey`、`internalOverlapsKey`、`manualConflictsKey`、`warningsListKey` 补齐 `Semantics(liveRegion: true)`，屏读器实时播报预检状态、冲突拦截与复制反馈。
  4. **统一按钮语义与 `>=48×48dp` 触控热区**：3 枚格式切换芯片（SRT / WebVTT / ASS）、4 枚顶部操作按钮（立即预检 / 确认合入 / 清空 / 复制预检摘要）及逐条手改冲突定位项统一包裹 `MergeSemantics + Semantics(button: true, selected: ..., enabled: ...)` 与 `>=48×48dp`（`EditingBayTokens.minTouch`）热区；存在内部重叠或手改冲突、或宿主未注入 `onApplyVerifiedReport` 时，「确认合入」保持 fail-closed 禁用并正确上报 `enabled: false`。
  5. **6 项永久诚实锁与零时钟摘要**：静态公开 `static const List<String> permanentHonestyLocks = ['sidecarOnly=true', 'burnedIntoMp4=false', 'burnedIntoPreview=false', 'arbitraryAssLosslessClaimed=false', 'previewExportConsistent=false', 'silentOverwriteManualEdits=false']`，由其驱动 `buildDeterministicImportSummaryText(report)`，保持 100% 既有字段顺序与零 `DateTime.now`/`Timer.`。
  6. **同步 `onSummaryCopied` 与多路无 `Timer.` 自动复位 `_copiedSummary`**：点击「复制预检摘要」同步触发 `onSummaryCopied`；在切换格式、编辑文本、重新预检、清空或 `didUpdateWidget`（`targetDocument`/`targetTrackId`/`fontPolicy` 变化）时全路径无 `Timer.` 自动复位 `_copiedSummary = false`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/caption_sidecar_import_diagnostics_strip.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/caption_sidecar_import_diagnostics_c30_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-c30-caption-sidecar-import-diagnostics-polish.md`（本规划文档）

与已合入及在途切片（X33 / C29 / M38 / U11 / B5 / A27）**零文件冲突**；绝不触碰 `CaptionStore`、MP4/预览烧录、音频线、跨端协议、编辑器逆操作、schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：全部既有 Key 兼容 + 静态公开 Key 存在 + `statusBadgeKey` 四态与 `parseErrorKey`/`internalOverlapsKey`/`manualConflictsKey`/`warningsListKey` `Semantics(liveRegion: true)`。
- **T2**：3 枚格式芯片、4 枚顶部操作按钮与逐条冲突定位项 `MergeSemantics + Semantics(button, selected, enabled)` 验证，含重叠/手改冲突及无回调时 fail-closed `enabled: false`。
- **T3**：零时钟 `buildDeterministicImportSummaryText` 幂等与 6 项 `permanentHonestyLocks` + 剪贴板复制、`onSummaryCopied` 与多路无 `Timer.` 自动复位 `_copiedSummary`。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零模态弹窗、全部可见交互控件 `>=48×48dp`。
- **T5**：静态 Web-safe、红线（零 `dart:io`/`dart:ffi`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗/烧录）、`Clip.antiAlias` 与 6 项 `permanentHonestyLocks` 守卫。
- **既有串行回归（路径均已核实存在）**：
  1. `test/caption_sidecar_import_diagnostics_c30_20261227_test.dart`（新增）
  2. `test/caption_sidecar_import_diagnostics_c12_20261225_test.dart`
  3. `test/workbench/caption_sidecar_import_diagnostics_strip_20261218_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界与变更记录
- **诚实边界**：仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；纯边车预检，绝不烧录字幕进 MP4 或预览帧，绝不静默覆盖手改字幕。
- **变更记录**：
  - **R1（2026-12-27，初始规划）**：新建 `docs/plans/2026-12-27-slice-c30-caption-sidecar-import-diagnostics-polish.md`，基于主线 `3e4ccc41` 规划 `CaptionSidecarImportDiagnosticsStrip` 剪映深色内联交互、无障碍与 6 项永久诚实锁打磨方案，提请 4/4 只读审查。
  - **R2（2026-12-27，4/4 审查通过后纯 RED → GREEN 实证）**：
    - 4/4 规划审查通过：`@美术设计`、`@啾啾`、`@音频`、`@跨端`。
    - 纯 RED（仅新增 `test/caption_sidecar_import_diagnostics_c30_20261227_test.dart`，零 `lib/` 改动）：`C30_PURE_RED_EXIT_CODE=1`。
    - GREEN（严格 3 文件，零新增 import，100% Web-safe）：`flutter analyze --no-pub lib/caption_sidecar_import_diagnostics_strip.dart test/caption_sidecar_import_diagnostics_c30_20261227_test.dart` → `No issues found!`；串行 4 文件回归（C30 `5` + C12 `5` + `test/workbench/caption_sidecar_import_diagnostics_strip_20261218_test.dart` `3` + EditingBayTokens `3`）→ `16/16 All tests passed!`。
