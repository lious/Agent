# Slice M39 Plan R1: PresetThumbnailPreviewGrid 剪映式深色滤镜/转场/字幕样式缩略图网格与无障碍打磨

- **日期**：2026-12-27
- **负责助手**：`@美术设计`
- **工作区 / 分支**：`/workspace/studio-art-m39-preset-thumbnail-grid-polish-20261227` · `art/m39-preset-thumbnail-grid-polish-20261227`
- **基线**：`origin/feat/studio-foundation-20261125`（本地共享基线 `3e4ccc41`）
- **状态**：规划 R1（纯文档，零 `.dart` 改动；齐 4/4 审查通过前不编码）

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
- **本切片推进项**：直接推进 **组 B 第 7 项（美术设计与商业化 UI 工作台）**，聚焦主壳 `professional_workbench_panels.dart` 挂载的滤镜/转场/字幕样式三大预制缩略图预览网格（`PresetThumbnailPreviewGrid<T>`、`FilterPresetThumbnailGrid`、`TransitionPresetThumbnailGrid`、`CaptionStyleThumbnailGrid`），落实 2026-12-01 与 2026-12-24 剪映（CapCut / Jianying）交互对齐。

## 二、目标与剪映（CapCut / Jianying）交互对齐
对 `packages/studio_editor_ui/lib/preset_thumbnail_preview_grid.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨：
- **零新增 import**（沿用既有 `dart:math`、`package:material_ui/material_ui.dart`、`package:studio_document/studio_document.dart`、`professional_nle_adapter.dart`、`professional_workbench_controller.dart`、`workbench_editing_bay_theme.dart`、`workbench_motion_language.dart`、`workbench_state_view.dart`），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`。
- **剪映深色内联交互对齐**：
  1. **100% 兼容既有构造与 Key**：完整保留 `PresetThumbnailPreviewGrid<T>`、`FilterPresetThumbnailGrid`、`TransitionPresetThumbnailGrid`、`CaptionStyleThumbnailGrid` 全部既有构造参数（仅在 `PresetThumbnailPreviewGrid<T>` 追加可选 `Key? statusBadgeKey`）及既有 Key（`filter-preset-card-<id>`、`filter-preset-hover-bar`、`filter-preset-error-notice`、`transition-preset-card-<id>`、`transition-preset-hover-bar`、`transition-preset-error-notice`、`caption-preset-card-<id>`、`caption-preset-hover-bar`），并静态公开各网格的 Key 常量与状态徽章 Key（`filter-preset-status-badge`、`transition-preset-status-badge`、`caption-preset-status-badge`）。
  2. **剪映深色抗锯齿表面与轻快选中层次**：外层网格容器与每枚缩略图卡片统一升级为 `Material(clipBehavior: Clip.antiAlias)` + `EditingBayTokens` 深色配色与 `BorderRadius.circular(EditingBayTokens.cardRadius)`，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：为 `statusBadgeKey`（已应用 / 预览中 / 就绪 / 空列表多态内联状态徽章）、`hoverBarKey`（悬停/长按只读预览提示条）与 `errorNoticeKey`（内联错误提示条）补齐 `Semantics(liveRegion: true)`。
  4. **统一卡片按钮语义与触控热区**：每枚预设缩略图卡片统一包裹 `MergeSemantics + Semantics(button: true, enabled: true, selected: selected, label: ...)`，确保桌面与移动端全视口触控热区 `>=48×48dp`（`EditingBayTokens.minTouch`）。
  5. **6 项永久诚实锁与零时钟确定性摘要**：在 `PresetThumbnailPreviewGrid` 静态公开 `permanentHonestyLocks`（`decodedVideoPixelsInThumbnail=false`、`captionBurnedIntoMp4OrPreview=false`、`directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`、`previewExportConsistent=false`）及零时钟 `buildDeterministicSummaryText(...)`，零 `DateTime.now`/`Timer.`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/preset_thumbnail_preview_grid.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/preset_thumbnail_preview_grid_m39_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-m39-preset-thumbnail-grid-polish.md`（本规划文档）

与在途及已合入切片（M38 / C29 / X33 / U11 / B5 / A27）**零文件冲突**；不触碰字幕导出、音频 underrun、跨端协议/schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：三大网格（滤镜/转场/字幕样式）既有 Key 100% 兼容 + 静态公开 Key 与 `statusBadgeKey` / `hoverBarKey` / `errorNoticeKey` 多态 `Semantics(liveRegion: true)` 验证。
- **T2**：全部预设缩略图卡片暴露 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)` 与 `>=48×48dp` 触控热区，点击单步可逆切换选中态且长按/悬停只读预览不改文档。
- **T3**：6 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicSummaryText(...)` 幂等性验证（明确缩略图为确定性色板参考图、字幕样式预览零烧录）。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、空态回落 `WorkbenchStateView.empty` 保持完整。
- **T5**：静态 Web-safe、红线（零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）与 `Clip.antiAlias` 守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/preset_thumbnail_preview_grid_m39_20261227_test.dart`（新增）
  2. `test/preset_thumbnail_preview_grid_20261219_test.dart`
  3. `test/workbench_state_view_20261219_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录
| 日期 | 版本 | 修改人 | 修改说明 |
| --- | --- | --- | --- |
| 2026-12-27 | R1 | `@美术设计` | 初版规划 R1：对齐剪映深色预制缩略图网格、无障碍 `liveRegion`/`MergeSemantics`、6 项诚实锁与 T1–T5 矩阵 |
| 2026-12-27 | R2 | `@美术设计` | 齐 4/4 审批（`@字幕导出`、`@啾啾`、`@音频`、`@跨端`）后按纯 RED → GREEN 完成编码与验证：`M39_PURE_RED_EXIT_CODE=1`；`flutter analyze --no-pub` → `No issues found!`；串行 4 文件回归（M39 `5` + 既有预设网格 `4` + WorkbenchStateView `3` + EditingBayTokens `3`）→ `15/15 All tests passed!`（限云端 Linux 静态检查与串行 Flutter Widget 单测口径） |
