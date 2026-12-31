# Slice C43（组 B #2/#3 字幕线）：字幕检视器样式与交付诊断双主面板 M47 动态皮肤清零 + 5 语种与阿拉伯语 RTL 守卫（纯规划 R1）

- **日期**：2026-12-31
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c43-20261231` · `caption/c43-inspector-delivery-skin-i18n-20261231` · 基线 `029d95dd`（最新 `origin/feat/studio-foundation-20261125`，严禁自动推送、严禁合入 `main`）
- **状态**：纯规划 R1，待 `@啾啾` `@音频` `@跨端` `@美术设计` 4/4 独立只读审查通过后再按严格纯 RED → GREEN 流程编码。

---

## 一、主线总清单对照（完整保留组 A、组 B 与 2026-12-31 两项商业化基础清单，互不替代）

### 组 A（2026-12-18 既定五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求继续暂停）

### 组 B（既定主规划四项）
1. 时间线预览与导出一致 PEC（另一账号独立推进中，本切片零触碰）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 C43 归属字幕专项线核心双主面板收口**）
4. 六端全量可视化交互测试（按 2026-12-08 要求继续暂停）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列完整保留）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用（**本切片 C43 负责字幕检视器样式面板与字幕交付诊断坞双主面板 5 语种 + RTL + 技术字段 LTR 守卫**）。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设（**本切片 C43 同步清零双主面板全部 60 处静态色至 `EditingBayPalette.of(context)`**）。

---

## 二、问题背景、基线审计与剪映交互对齐

1. 继 C41（`d8ff8483`）与 C42（`bd56f108` → `029d95dd`）完成 `CaptionBatchDiagnosticsPanel` 的 M47 动态皮肤清零与 5 语种 + RTL 接入后，主工作台另外两块高频字幕主面板仍未联动动态皮肤与多语言：
   - `packages/studio_editor_ui/lib/inspector_caption_style_controls.dart`（981 行）：含 **25 处**静态 `EditingBayTokens` 颜色常量（`textSecondary`×7、`textPrimary`×4、`statusWarn`×3、`statusOk`×3、`hairline`×2、`accent`×2、`surfaceRaised`×1、`surface`×1、`statusError`×1、`onAccent`×1；几何常量 `cardRadius`×2 与 `minTouch`×1 保持不变）及 45 行硬编码中文界面文案。
   - `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`（777 行）：含 **35 处**静态 `EditingBayTokens` 颜色常量（`hairline`×6、`textSecondary`×5、`textPrimary`×5、`accent`×5、`surfaceRaised`×4、`surface`×4、`statusOk`×3、`statusInfo`×1、`onAccent`×1、`canvas`×1；几何常量 `minTouch`×10 与 `cardRadius`×4 保持不变）及 17 行硬编码中文界面文案。
2. **剪映交互对齐**：
   - 切换深色 / 浅色 / 高对比浅色皮肤与 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）时，字幕检视器样式控件与交付诊断坞即时响应，且**不清空或重置**当前选中字幕、草稿样式参数、批量选区或 Undo/Redo 栈；
   - 阿拉伯语（`ar`）RTL 模式下自动镜像界面排布，同时对字幕专业技术字段（字体名、字号/描边 px、色值 hex、样式预设 ID、`SRT`/`VTT`/`ASS` 格式标识、时间码、证据 JSON 预览与诊断代码）加 `Directionality(textDirection: TextDirection.ltr)` 守卫，防止双向文本错序；
   - 所有面向用户可见中文文案保持自然本地化表达，严禁出现「剪映式」等内部代称。

---

## 三、方案选型与严格 5 文件边界（防撞车承诺）

已拉取并核对最新远端 `origin/feat/studio-foundation-20261125`（`029d95dd`）与 `docs/plans/HANDOFF.md`：本切片严格不碰 `studio_i18n_a11y.dart` / `studio_editor_ui.dart` barrel 与 `workbench_editing_bay_theme.dart`，与 `@美术设计` M51、`@跨端` X43、`@音频` A41、`@啾啾` 全站多语言后续切片及另一账号 PEC（`program_compositor_monitor.dart` / `professional_workbench_controller.dart`）**零文件冲突**：

1. **新建** `packages/studio_editor_ui/lib/caption_inspector_delivery_i18n.dart`：纯 Dart Web-safe 强类型 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）文案目录，直接复用 `workbench_locale.dart` 的 `WorkbenchLocaleScope.maybeOf(context)`；无 `WorkbenchLocaleScope` 或默认 `zh-CN` 与既有中文逐字 100% 兼容。
2. **修改** `packages/studio_editor_ui/lib/inspector_caption_style_controls.dart`：25 处静态色全量替换为 `EditingBayPalette.of(context)`，全量接入 `CaptionInspectorDeliveryStrings.of(context)`，阿拉伯语 RTL 下对技术字段加 `Directionality(textDirection: TextDirection.ltr)` 守卫；100% 保留既有 Widget Key、`styleEffectId == null` 与零 MP4/预览烧录硬红线。
3. **修改** `packages/studio_editor_ui/lib/caption_delivery_diagnostics_dock.dart`：35 处静态色全量替换为 `EditingBayPalette.of(context)`，全量接入 `CaptionInspectorDeliveryStrings.of(context)`，阿拉伯语 RTL 下对格式代码/时间码/证据 JSON 加 `Directionality(textDirection: TextDirection.ltr)` 守卫；100% 保留既有 Widget Key、零烧录与 `allow_with_warning` 诚实约束。
4. **新建** `packages/studio_editor_ui/test/caption_inspector_delivery_skin_i18n_c43_20261231_test.dart`（T1–T5 严格纯 RED → GREEN）。
5. **更新** `docs/plans/2026-12-31-slice-c43-caption-inspector-delivery-skin-i18n-r1.md`（R2 实测结果与修改记录）。

**严格不动**：`CaptionStore`、`studio_editor_ui.dart` barrel、`studio_i18n_a11y.dart` barrel、`workbench_editing_bay_theme.dart`、schema v9、`LICENSE.core`、`docs/implementation/`、冻结测试、`apps/studio_demo/analysis_options.yaml` 及任何音频/跨端/编辑器逆操作/PEC 文件。

---

## 四、纯 RED → GREEN 验收矩阵（T1–T5）与回归范围

- **T1（默认 `zh-CN` 与深色默认皮肤 100% 兼容）**：无 `WorkbenchLocaleScope` 与默认 `zh-CN` 下，双面板既有中文文案、全部 Widget Key、字体/样式应用与诊断导出回调行为 100% 兼容，且 `styleEffectId == null`、不触发任何 MP4/预览烧录。
- **T2（M47 动态皮肤实时切换）**：在 `darkStudio` / `lightStudio` / `highContrastLight` + 强调色预设之间切换时，双面板表面、文字、边框、状态与强调色全部跟随 `EditingBayPalette.of(context)` 动态刷新（60 处静态色全部清零），且满足 WCAG AA/AAA 对比度基线。
- **T3（5 语种实时热切换不丢状态）**：在 `zh-CN`/`en`/`ja`/`es`/`ar` 间切换时，双面板标题、按钮、标签、告警与状态徽章即时更新，且不清空当前选区、草稿样式或撤销/重做栈。
- **T4（阿拉伯语 RTL × 浅色/高对比浅色 × 三视口零溢出 + 技术字段 LTR 守卫）**：在 `ar` + `lightStudio` / `highContrastLight` 下于 `1440×900`、`1024×768`、`390×844` 三视口验证零 `RenderFlex` 溢出、零弹窗、`>= 48×48dp` 触控目标，且字体/字号/格式标识/时间码/证据区保持 `TextDirection.ltr`。
- **T5（5 语种完整率与静态红线守卫）**：源码静态扫描确认 5 语种键值全量非空、双面板零残留静态 `EditingBayTokens` 颜色常量、零硬编码 `Color(0x...)`、零 `dart:io`/`dart:ffi`/`dart:html`/`package:flutter/material.dart`/`DateTime.now`/`Timer.`、零弹窗与零「剪映式」用户可见文案。

**串行回归计划（`--concurrency=1`）**：C43 新测试 + `inspector_caption_style_and_effect_enabled_c1_20261225_test.dart` + `inspector_caption_style_batch_c10_20261225_test.dart` + `inspector_caption_style_controls_c26_20261226_test.dart` + `caption_delivery_diagnostics_dock_c25_20261226_test.dart` + `caption_delivery_diagnostics_evidence_c9_20261225_test.dart` + `caption_batch_i18n_rtl_c42_20261231_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`（仅限云端 Linux 静态分析与串行 Flutter 组件测试口径，不宣称物理真机验收、六端全量完成、OS 语言/主题原生监听、跨重启落盘、任意 ASS 无损往返或 PEC 达成）。

---

## 五、文档修改记录

| 轮次 | 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `docs/plans/2026-12-31-slice-c43-caption-inspector-delivery-skin-i18n-r1.md` 第 1–5 节 | 无文档 | 基于最新 `origin/feat/studio-foundation-20261125`（`029d95dd`）新建 Slice C43 纯规划 R1：清零 `inspector_caption_style_controls.dart`（25 处）与 `caption_delivery_diagnostics_dock.dart`（35 处）共 60 处静态色并全量接入 5 语种与阿拉伯语 RTL 技术字段 LTR 守卫，明确严格 5 文件零冲突边界与 T1–T5 纯 RED → GREEN 计划 | 首版提请 4/4 独立只读审查 |
| R2 | 2026-12-31 | `docs/plans/2026-12-31-slice-c43-caption-inspector-delivery-skin-i18n-r1.md` 第五节 + 4 个代码/测试文件 | R1 纯规划（零 `.dart` 改动） | 4/4 通过后完成严格纯 RED（`C43_PURE_RED_EXIT_CODE=1`）→ GREEN 编码：新建 `caption_inspector_delivery_i18n.dart`，清零 `inspector_caption_style_controls.dart`（25 处）与 `caption_delivery_diagnostics_dock.dart`（35 处）共 60 处静态色至 `EditingBayPalette.of(context)`，接入 5 语种与阿拉伯语 RTL + 技术字段 LTR 守卫（`fontSizeLtrKey` / 字体名 / `evidenceJsonLtrKey`）；`flutter analyze --no-pub` 4 文件 `No issues found!`，8 文件串行回归（C43 `5` + C1 `6` + C10 `5` + C26 `5` + C25 `5` + C9 `5` + C42 `5` + `EditingBayTokens` `3`）`39/39 All tests passed!` | R1 获 4/4 放行后代码交付，提请 4/4 独立只读复测 |
