# Slice C35 Plan R1: CaptionSidecarImportMergeStrip 剪映式深色无障碍与旁路导入合并预检打磨

- **日期**：2026-12-31
- **负责助手**：`@字幕导出`
- **工作区 / 分支**：`/workspace/studio-caption-c35-20261231` · `caption/c35-sidecar-import-merge-polish-20261231`
- **基线**：`origin/feat/studio-foundation-20261125`（最新主线基线 `986e8091`）
- **状态**：规划 R1（`48b75117`）已齐 4/4 审查通过（`@啾啾`、`@跨端`、`@音频`、`@美术设计`）；已完成纯 RED → GREEN 实施与 4 文件串行回归（R2 提请 4/4 代码独立只读复测）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：
  1. Undo/Redo
  2. Agent 时间线路由
  3. 跨端工程互通与归档
  4. 后台任务中心
  5. 全量测试
- **组 B（其余总清单）**：
  6. 时间线预览与导出一致 PEC
  7. 美术设计与商业化 UI 工作台
  8. 音频/字幕/跨端三条专项线收口
  9. 六端全量可视化交互测试
- **本切片推进项**：直接推进 **组 B 第 8 项（字幕导出专项线收口，I-010）** 与 **组 B 第 7 项（剪映式深色商业化 UI 工作台）**，聚焦已挂载在 `CaptionDeliveryDiagnosticsDock`（第 755 行）的核心旁路导入合并预检面板 `packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart`（`CaptionSidecarImportMergeStrip`），落实剪映（CapCut / Jianying）深色侧栏与无障碍交互对齐（保护手改字幕、Fail-Closed 阻断与零烧录边界）。

## 二、目标与剪映（CapCut / Jianying）交互对齐
对 `packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨：
- **零新增 import**（沿用既有 4 条 import），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`，零 `CaptionStore` 直接写入，零 MP4 或预览字幕烧录。
- **剪映深色旁路字幕导入合并预检面板对齐**：
  1. **100% 兼容既有构造与全部既有 Key**：完整保留 `CaptionSidecarImportMergeStrip` 既有构造签名（仅追加可选 `ValueChanged<String>? onSummaryCopied` 回调），100% 保留全部既有 Key 字符串与既有控件挂点，并在类上静态公开 `stripKey`（`caption-sidecar-import-merge-strip`）、`statusBadgeKey`（`caption-merge-status-badge`）、`separateFeaturesNoteKey`（`caption-merge-separate-features-note`）、`sourceInputKey`（`caption-merge-source-input`）、`runButtonKey`（`caption-merge-run-button`）、`applyButtonKey`（`caption-merge-apply-button`）、`clearButtonKey`（`caption-merge-clear-button`）、`copySummaryButtonKey`（`caption-merge-copy-summary-button`）、`copiedBadgeKey`（`caption-merge-copied-badge`）、`planCardKey`（`caption-merge-plan-card`）、`countImportedKey`（`caption-merge-count-imported`）、`countPreservedKey`（`caption-merge-count-preserved`）、`countSkippedKey`（`caption-merge-count-skipped`）、`countDroppedKey`（`caption-merge-count-dropped`）、`filterAllKey`（`caption-merge-filter-all`）、`filterBlockingKey`（`caption-merge-filter-blocking`）、`filterWarningsKey`（`caption-merge-filter-warnings`）、`filterEmptyKey`（`caption-merge-filter-empty`）、`blockingListKey`（`caption-merge-blocking-list`），以及动态辅助 `formatToggleKey(format)`（`caption-merge-format-{srt|vtt|ass}`）与 `modeToggleKey(mode)`（`caption-merge-mode-{replaceUnlocked|appendNonOverlapping|strictNonOverlapping}`）。
  2. **剪映深色抗锯齿承载与纯内联交互**：外层升级为 `Material(type: MaterialType.transparency, clipBehavior: Clip.antiAlias, borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius))` 包裹 `EditingBayTokens.canvas` 装饰容器；全部子卡与徽章严格使用 `EditingBayTokens` 令牌，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `statusBadgeKey`、`copiedBadgeKey`、`filterEmptyKey`、`separateFeaturesNoteKey` 与空输入提示（`_emptyHint`）5 处动态状态/回执/诚实声明面补齐 `Semantics(liveRegion: true)`。
  4. **统一按钮与芯片语义及触控热区**：格式切换（SRT/VTT/ASS）、合并策略切换（保留手改并替换未锁定 / 仅追加无重叠 / 严格无重叠）、生成预检、应用合并、清空、复制摘要与 3 枚问题筛选芯片统一包裹 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)`（既有 Key 保持直挂交互控件本体以兼容既有测试），确保全视口触控热区 `>=48×48dp`（`EditingBayTokens.minTouch`）。
  5. **完整保留诚实锁、零时钟确定性摘要与无 `Timer.` 多路复位**：原样保留 7 项 `permanentHonestyLocks`、4 项 `honestyScopeNotes`、`separateFeaturesNotice` 与零时钟 `buildDeterministicMergePlanSummaryText(plan)`；复制摘要写入 `Clipboard` 并触发 `onSummaryCopied`，在切换格式、切换合并策略、重跑/清空/输入文本变更、切换筛选或 `didUpdateWidget` 文档变更时自动复位 `_copiedSummary`，零 `DateTime.now`/`Timer.`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/caption_sidecar_import_merge_strip.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/caption_sidecar_import_merge_c35_20261231_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-31-slice-c35-caption-sidecar-import-merge-polish.md`（本规划文档）

与最新主线 `986e8091` 及在途切片（C34 `61280699` / 节目画布直接操控 `352dfa94`）**零文件冲突**；不触碰 `CaptionStore`、MP4/预览烧录、编辑器命令逆操作、音频 underrun、跨端协议/schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：全部既有 Key 兼容 + 静态公开 Key（含 `formatToggleKey`/`modeToggleKey`）+ 外层 `Material(clipBehavior: Clip.antiAlias)` + 5 处 `Semantics(liveRegion: true)` 验证（含正常态、空提示态、复制回执态与空筛态）。
- **T2**：格式切换、合并策略切换、生成预检、应用合并（含禁用/可用 `enabled` 语义态）、清空、复制摘要与 3 枚问题筛选芯片暴露 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 触控热区。
- **T3**：7 项 `permanentHonestyLocks`、4 项 `honestyScopeNotes`、`separateFeaturesNotice`、零时钟 `buildDeterministicMergePlanSummaryText` 幂等性、`Clipboard` + `onSummaryCopied` 回调与无 `Timer.` 多路复位。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、全按钮 `>=48×48dp` 触控热区。
- **T5**：静态 Web-safe、零新增 import（维持 4 条）、红线（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）与 `Clip.antiAlias` / `MergeSemantics` / `liveRegion` 守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/caption_sidecar_import_merge_c35_20261231_test.dart`（新增）
  2. `test/caption_sidecar_import_merge_c19_20261225_test.dart`
  3. `test/workbench/caption_sidecar_import_merge_strip_20261218_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；旁路字幕导入合并预检面板绝不将字幕或标记烧录进 MP4 或预览帧，且严格保护手改字幕不被覆盖。


## 六、纯 RED → GREEN 验证实证（R2）
- **纯 RED（零 `lib/` 改动）**：先落盘 `test/caption_sidecar_import_merge_c35_20261231_test.dart`，运行 `flutter test --no-pub --concurrency=1 test/caption_sidecar_import_merge_c35_20261231_test.dart` → `C35_PURE_RED_EXIT_CODE=1`（缺少公开静态 Key 与 `onSummaryCopied`）。
- **GREEN 静态分析**：`flutter analyze --no-pub lib/caption_sidecar_import_merge_strip.dart test/caption_sidecar_import_merge_c35_20261231_test.dart` → **`No issues found!`**。
- **GREEN 串行 4 文件回归（`--concurrency=1`）**：
  - `test/caption_sidecar_import_merge_c35_20261231_test.dart`（`5`）
  - `test/caption_sidecar_import_merge_c19_20261225_test.dart`（`5`）
  - `test/workbench/caption_sidecar_import_merge_strip_20261218_test.dart`（`3`）
  - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（`3`）
  - 合计：**`16/16 All tests passed!`**。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@字幕导出` | `docs/plans/2026-12-31-slice-c35-caption-sidecar-import-merge-polish.md` 全文 | 无（新建文档） | 基于主线 `986e8091` 初版规划 R1：对齐剪映深色旁路字幕导入合并预检面板、`Material(clipBehavior: Clip.antiAlias)`、5 处 `liveRegion`、`MergeSemantics`、`>=48×48dp` 热区、7 项诚实锁与 T1–T5 矩阵 | 初版提审（待 4/4 R1 审查） |
| 2026-12-31 | R2 | `@字幕导出` | `docs/plans/2026-12-31-slice-c35-caption-sidecar-import-merge-polish.md` 状态与第六节 | R1 纯规划待审状态 | 补录 R1 齐 4/4 审批、纯 RED（`C35_PURE_RED_EXIT_CODE=1`）→ GREEN（`No issues found!`、4 文件串行回归 `16/16 All tests passed!`）实证，提请 4/4 代码独立只读复测 | R2 代码提审（待 4/4 代码复测） |
