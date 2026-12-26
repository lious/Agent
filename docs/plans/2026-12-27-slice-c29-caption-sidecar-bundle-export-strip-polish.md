# Slice C29 Plan R1: `CaptionSidecarBundleExportStrip` 剪映式深色多格式边车打包与无障碍打磨

## 1. 范围定位与双总清单锚定

- **组 A（2026-12-18 五项总清单）**：
  1. Undo/Redo
  2. Agent 时间线路由
  3. 跨端工程互通与归档
  4. 后台任务中心
  5. 全量测试
- **组 B（其余剩余清单）**：
  1. 时间线预览与导出一致 PEC
  2. 美术设计与商业化 UI 工作台
  3. 音频 / 字幕 / 跨端三条专项线收口
  4. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

本切片直接推进 **组 B 第 3 项（字幕专项线收口）+ 组 B 第 2 项（美术设计与商业化 UI 工作台）**，聚焦桌面与移动主壳面板（`caption_delivery_diagnostics_dock.dart:701` 已挂载）中的多格式（SRT / WebVTT / ASS）边车打包导出与 ASS 字体回退覆盖审计组件 `CaptionSidecarBundleExportStrip`（`packages/studio_editor_ui/lib/caption_sidecar_bundle_export_strip.dart`）。

## 2. 方案对比与剪映交互对齐

- **方案 A（推荐，采纳）**：在 `packages/studio_editor_ui/lib/caption_sidecar_bundle_export_strip.dart` 原位打磨（已含 `package:flutter/services.dart`，**零新增 import**，100% Web-safe），逐条对齐剪映导出条「深色高对比、主状态徽标一眼可读、多格式一键勾选/取消、单格式阻断不拖垮其他就绪格式、只读审计与零弹窗内联提示、随时一键复制确定性诊断摘要」的交互习惯：
  1. **100% 保留兼容接口与既有语义**：保留全部既有构造参数（仅追加可选 `ValueChanged<String>? onSummaryCopied`）、全部既有 `ValueKey`（`caption_bundle_status_badge` / `caption_bundle_copied_badge` / `caption_bundle_preview_button` / `caption_bundle_export_button` / `caption_bundle_copy_summary` / `caption_bundle_chip_<format>` / 逐格式复制 Key），以及 `exportCaptionSidecarBundle` / `auditAssFontFallbackCoverage` 的逐格式阻断隔离语义。
  2. **公开 6 项永久诚实锁常量**：新增 `static const List<String> permanentHonestyLocks`（`sidecarOnly=true`、`burnedIntoMp4=false`、`burnedIntoPreview=false`、`arbitraryAssLosslessClaimed=false`、`previewExportConsistent=false`、`silentOverwriteManualEdits=false`），并在零时钟 `buildDeterministicBundleSummaryText` 中由该常量驱动输出，绝不偷偷把字幕或标记烧进 MP4 或预览帧，绝不宣称任意 ASS 无损往返。
  3. **静态公开 Key 与 `Semantics(liveRegion: true)` 升级**：公开 `statusBadgeKey`、`copiedBadgeKey`、`previewButtonKey`、`exportButtonKey`、`copySummaryButtonKey`、`emptyFormatHintKey` 与 `formatChipKey(format)`；为 `statusBadgeKey`（全就绪 / 部分就绪 / 全部阻断 / 未选格式四态，全量 `EditingBayTokens` 语义色）、`copiedBadgeKey` 与空格式提示横幅 `emptyFormatHintKey` 补齐 `Semantics(liveRegion: true)`。
  4. **剪映式深色触控与全量按钮语义**：3 枚格式切换芯片（SRT / WebVTT / ASS）、3 枚顶部操作按钮（生成打包预览 / 导出就绪边车 / 复制打包审计摘要）与逐格式正文复制按钮统一补齐 `MergeSemantics + Semantics(button: true, selected: ..., enabled: ...)` 与 `>=48×48dp` 触控热区，三视口（1280×800、390×844、844×390）零 `RenderFlex` 溢出。
  5. **深色卡片表面规范与多路径无 `Timer.` 复位**：外层容器、逐格式结果卡片与 ASS 字体审计卡片统一采用 `Material(color: ..., shape: RoundedRectangleBorder(...), clipBehavior: Clip.antiAlias)`，全量使用 `EditingBayTokens`；点击复制摘要同步触发 `onSummaryCopied`；切换格式、点击预览、点击导出或 `didUpdateWidget`（`document` / `fontPolicy` / `includeMotion` 变化）四路无 `Timer.` 自动复位 `_copiedNotice`。
- **方案 B（否决）**：新建独立打包导出面板替代 `CaptionSidecarBundleExportStrip`。违背「原位挂入主壳、不堆孤立面板」原则且会破坏 C14 与 `workbench/caption_sidecar_bundle_export_strip_20261218_test.dart` 既有回归。

## 3. 严格 3 文件边界与红线

1. `packages/studio_editor_ui/lib/caption_sidecar_bundle_export_strip.dart`（原位打磨，零新增 import，100% Web-safe）
2. `packages/studio_editor_ui/test/caption_sidecar_bundle_export_strip_c29_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-c29-caption-sidecar-bundle-export-strip-polish.md`（本规划与 R2 实证记录）

- **红线**：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_editor_ui/studio_editor_ui.dart` / `package:studio_sdk/studio_sdk.dart` / `Color(0x` / `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.`；不触碰 `styleEffectId`（保持 `null`）、不烧录字幕进 MP4/预览、不改 `CaptionStore` / `schemas/project.schema.json` / SQLite `user_version = 9` / 音频 / 跨端 / 编辑器逆操作 / 冻结测试，与在途 C28 / A26 / A27 / AG20 / U11 / B5 / X32 零文件冲突。

## 4. TDD 测试矩阵（纯 RED → GREEN，限云端 Linux 口径）

- **T1**：`statusBadgeKey` 与 `emptyFormatHintKey` 具备 `Semantics(liveRegion: true)`，验证全就绪 / 部分就绪 / 全部阻断 / 未选格式四态文本与语义更新。
- **T2**：3 枚格式芯片、3 枚顶部操作按钮及逐格式复制按钮具备 `MergeSemantics`、`button`/`selected`/`enabled` 语义标志与 `>=48×48dp` 触控热区，三视口（1280×800、390×844、844×390）零溢出。
- **T3**：`onSummaryCopied` 同步回调、`copiedBadgeKey` `liveRegion: true`，以及切换格式 / 点击导出 / `didUpdateWidget` 多路径无 `Timer.` 自动复位 `_copiedNotice`。
- **T4**：单格式阻断隔离与 `onExportBundle` 回调保持不变，ASS 字体回退审计只读展示无弹窗。
- **T5**：静态 Web-safe、红线、`Clip.antiAlias` 与 6 项 `permanentHonestyLocks` 守卫。

- **既有串行回归（4 份，均已核实存在）**：
  1. `test/caption_sidecar_bundle_export_strip_c29_20261227_test.dart`
  2. `test/caption_sidecar_bundle_export_c14_20261225_test.dart`
  3. `test/workbench/caption_sidecar_bundle_export_strip_20261218_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 5. 自审清单

- [x] 纯规划 1 文件提交，零 `.dart` 改动，齐 4/4 审查前不进入编码
- [x] 基于最新主线 `0b55e7e2`，独立工作区与分支，`origin push=DISABLED`
- [x] 目标文件 `lib/caption_sidecar_bundle_export_strip.dart` 存在且已含 `flutter/services.dart`（零新增 import）
- [x] 完整保留组 A / 组 B 双总清单与剪映交互对齐说明
- [x] 与全部在途切片（C28 / A26 / A27 / AG20 / U11 / B5 / X32）零文件冲突
- [x] 诚实口径：仅限云端 Linux 静态检查与串行 Flutter Widget 单测，不宣称物理真机验收、六端全量完成、PEC 达成或任意 ASS 无损往返

## 6. 修改记录

| 轮次 | 涉及文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1 | `docs/plans/2026-12-27-slice-c29-caption-sidecar-bundle-export-strip-polish.md` 全文 | 无 | 新增 Slice C29 规划 R1（`CaptionSidecarBundleExportStrip` 剪映式深色与无障碍打磨） | 初版提交，提请 4/4 只读审查 |
| R2 | `docs/plans/2026-12-27-slice-c29-caption-sidecar-bundle-export-strip-polish.md` 第 6 节 | 仅含 R1 初版规划 | 补录 4/4 审批（啾啾、美术设计、跨端、音频）与纯 RED → GREEN 实证：纯 RED（零 `lib/` 改动，仅新增 `test/caption_sidecar_bundle_export_strip_c29_20261227_test.dart`）`+1 -4`、`C29_PURE_RED_EXIT_CODE=1`；GREEN 实现后 `flutter analyze --no-pub` → `No issues found!`，串行 4 文件回归（C29 `5` + C14 `5` + workbench `3` + EditingBayTokens `3`）→ `16/16 All tests passed!`（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）。 | 齐 4/4 审批后完成纯 RED → GREEN 实现，提请 4/4 独立只读复测 |
