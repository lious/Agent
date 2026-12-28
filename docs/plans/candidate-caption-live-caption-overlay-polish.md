# 候选规划 R1：LiveCaptionOverlay 剪映式深色字幕叠加与无障碍打磨

- **日期**：2026-12-28
- **负责助手**：`@字幕导出`
- **基线**：`origin/feat/studio-foundation-20261125` = `6c25c604`
- **状态**：候选草稿。纯文档，零 `.dart` 改动。未送审，齐 4/4 审查通过前不编码。
- **编号**：不使用 C31。C31 在另一个账号的记录里已经齐 4/4，原文未进入本仓库。

## 一、双总清单定位（原样保留）

- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（其余总清单）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台，3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试。
- **本切片推进项**：组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 B 第 3 项（字幕专项线收口）。只打磨监视器上的实时字幕叠加和检查器里的预览文字控件，不宣称预览与导出一致，不宣称烧录完成。

## 二、现状（对照 `6c25c604` 源码）

目标文件：`packages/studio_editor_ui/lib/live_caption_overlay.dart`（290 行）。

- `LiveCaptionOverlay` 挂在 `studio_workbench_monitor.dart` 的节目监视器，以及 `default_workbench_live_preview.dart` 的示意图分支。
- `LiveCaptionPreviewControls` 挂在 `studio_workbench_inspector.dart` 的字幕页。
- 文件已声明不导入 `dart:io`，不嵌入字体，不宣称 burn-in 或 I-055 完成。
- 既有 Key：`live-caption-overlay`、`live-caption-overlay-audit`、`live-caption-text`、`live-caption-style-label`、`live-caption-contrast-status`、`live-caption-safe-status`。
- 叠加层已有 `Semantics` 标签，但文件内没有 `liveRegion`。
- 对比度状态和安全区状态是普通 `Text`，变化时不会作为实时区域播报。
- 文件没有使用 `EditingBayTokens`。`_hex` 把样式里的颜色字符串转成 `Color`，这是字幕样式数据，不是主题色，打磨时保留这条解析，不把它改成固定主题色。
- 审计角标使用 `Theme.of(context).textTheme.labelSmall`，没有接到编辑台深色令牌。

## 三、打磨范围

1. 保留全部既有构造参数和上述 6 枚 Key，不改字幕样式数据、不改叠加位置算法。
2. 给 `live-caption-overlay`、`live-caption-overlay-audit`、`live-caption-contrast-status`、`live-caption-safe-status` 补 `Semantics(liveRegion: true)`，保留现有标签语义。
3. 审计角标和预览控件的说明文字改用 `EditingBayTokens` 深色文字色。叠加底板继续使用样式自身的颜色。
4. 预览文字输入框保持页内编辑，不新开弹窗。
5. 零新增会引入 `dart:io`、`dart:ffi`、`dart:html` 或 `package:flutter/material.dart` 的 import。若要使用 `EditingBayTokens`，只允许新增对既有 `workbench_editing_bay_theme.dart` 的引用，并在审核时确认这不会破坏现有导入边界。
6. 不接入 `CaptionMotionSampler`，不按时间码切换 cue，不把静态叠加写成完整字幕轨播放，不宣称烧录或 PEC 完成。

## 四、文件边界

1. `packages/studio_editor_ui/lib/live_caption_overlay.dart`
2. `packages/studio_editor_ui/test/live_caption_overlay_candidate_20261228_test.dart`（新增，文件名待编号确定后改）
3. 本规划文档

不改 `studio_workbench_monitor.dart`、`default_workbench_live_preview.dart`、`studio_workbench_inspector.dart`、字幕存储和导出烧录。

## 五、测试矩阵

- **T1**：6 枚既有 Key 仍在。叠加层、审计角标、对比度状态、安全区状态具备 `liveRegion`。
- **T2**：对比度通过/失败、安全区通过/警告的原文保持不变。
- **T3**：样式颜色仍由 `_hex` 从样式字段解析，不被主题色替换。
- **T4**：`1280×800`、`390×844`、`844×390` 零溢出、零弹窗。
- **T5**：不宣称 burn-in、I-055 或预览导出一致。静态检查无 `dart:io`。
- **既有回归**：
  1. `packages/studio_editor_ui/test/workbench/live_preview/workbench_live_preview_ui_test.dart`
  2. `packages/studio_editor_ui/test/default_workbench_live_preview_m31_20261226_test.dart`

## 六、诚实边界

只限云端 Linux 静态检查和串行 Widget 单测。不把结果标成真机、六端或商店验收。不宣称时间线预览与导出已经一致。
