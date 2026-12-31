# Slice M50 纯规划 R1：核心工程/调色/转场检视器 M47 动态皮肤令牌全量接入

> **工作流声明**：本稿为 `规划设计 → 审核优化 → 编码 → 测试` 流程的**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@字幕导出` `@音频` `@跨端` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行 Flutter 测试口径，**不宣称**物理真机验收、跨重启落盘、OS 主题原生监听、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

**Goal:** 紧接 M47/M48/M49 将应用根壳与主工作台接入动态皮肤后，打通用户高频使用的 **5 个核心检视器与调色/转场面板**（`project_inspector.dart`、`inspector_basic_color_mix_controls.dart`、`inspector_file_lut_push_controls.dart`、`inspector_dip_to_color_controls.dart`、`inspector_iris_wipe_controls.dart`），将其全部 **173 处**静态 `EditingBayTokens.*` 颜色引用升级为动态 `EditingBayPalette.of(context)`，彻底消除切换 `lightStudio` / `highContrastDark` / `highContrastLight` + 4 种强调色时的深色残片与文字对比度失效问题，同时保持默认 `darkPro` 100% 零视觉回归。

**Architecture:** 纯展示层动态令牌升级，零改动文档命令、撤销栈、调色/转场参数算法、schema v9 或任何控制器状态流。在 5 个面板内统一通过 `final palette = EditingBayPalette.of(context);` 读取背景、卡片、描边、文字、状态色与强调色；保留全部既有 Widget Key、语义回调、热区（`>=48×48dp`）与非颜色尺寸令牌（`minTouch` / `cardRadius` / `iconSize`）。

**Tech Stack:** Flutter / Dart（`packages/studio_editor_ui`）、`package:material_ui/material_ui.dart`、M47 `EditingBayPalette.of(context)`、M48 `WorkbenchThemeHost`、`WorkbenchVisualAuditor.contrastRatio`。

---

## 一、全量总清单保留（互不替代）

- **组 A（2026-12-18 五项总清单，完整保留）**：
  1. Undo/Redo
  2. Agent 时间线路由（组 A #2 多步组合剪辑编排器开发中）
  3. 跨端工程互通与归档（已合入）
  4. 后台任务中心（已合入）
  5. 全量测试（按 2026-12-08 指示继续暂停）
- **组 B（其余主计划总清单，完整保留）**：
  1. 时间线预览与导出一致（PEC，另一账号并行推进）
  2. 美术设计与商业化 UI 工作台（**本切片 M50 归属本项**）
  3. 音频 / 字幕 / 跨端三条专项线收口
  4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 各 `>= 10,000` 条独立真实交互用例，按 2026-12-08 指示继续暂停）
- **2026-12-31 新增两项商业化总清单（与组 A/B 并列完整保留）**：
  1. 全站多语言接入（第一、二刀已合入，第三刀 `584a26b5` 复测中）
  2. 多皮肤动态令牌系统（M47/M48/M49 已合入；**本切片 M50 将工程检视器、基础调色、LUT 滤镜、叠黑/叠色转场与虹膜擦除转场 5 个高频面板全量接入 `EditingBayPalette.of(context)`**）

---

## 二、防撞车与严格 7 文件边界

已核对 `origin/feat/studio-foundation-20261125`（基线 `42e06d8f`）及最新 `docs/plans/HANDOFF.md`，与另一账号 PEC 主线（`studio_sdk`、`studio_audio_dsp`、`professional_workbench_panels.dart`、`studio_workbench_monitor.dart` 等）、`@啾啾` 组 A #2（`art_reachability_surfaces.dart` / `agent_approval_diff_card.dart` / `agent_multistep_composer.dart`）与全站多语言第三刀（`undo_history_panel.dart` / `export_rail_taskbar.dart` / `background_task_center_panel.dart`）、`@字幕导出` C41（`caption_batch_diagnostics_panel.dart`）、`@音频` A39（`audio_mixer_keyframes_strip.dart`）、`@跨端` X41/X42（`studio_peer_io`）**零文件冲突**：

1. `packages/studio_editor_ui/lib/project_inspector.dart`（33 处静态色升级）
2. `packages/studio_editor_ui/lib/inspector_basic_color_mix_controls.dart`（36 处静态色升级）
3. `packages/studio_editor_ui/lib/inspector_file_lut_push_controls.dart`（36 处静态色升级）
4. `packages/studio_editor_ui/lib/inspector_dip_to_color_controls.dart`（35 处静态色升级）
5. `packages/studio_editor_ui/lib/inspector_iris_wipe_controls.dart`（33 处静态色升级）
6. `packages/studio_editor_ui/test/inspector_color_transition_dynamic_skin_m50_20261231_test.dart`（新建 T1–T5 真实交互、WCAG 对比度与静态红线测试）
7. `docs/plans/2026-12-31-slice-m50-inspector-color-transition-dynamic-skin-r1.md`（本规划与修改记录）

**严禁触碰**：`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`docs/implementation/`、`apps/studio_demo/analysis_options.yaml` 及任何其他助手认领文件。

---

## 三、核心设计与剪映/商业化交互对齐

1. **即时无闪切肤体验（对齐剪映 / DaVinci / Premiere 外观切换预期）**：
   - 用户在创作中心或工作台顶栏/抽屉切换 4 套皮肤（`darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight`）× 4 套品牌强调色时，右侧工程检视器、基础调色、LUT 滤镜与两种转场参数卡片原地刷新底色、边框、文字与主强调色，不重置滑块输入焦点、不丢失未提交编辑态、不入撤销栈、零弹窗。
2. **浅色与高对比浅色可读性硬保障（吸收 M49 R3 经验）**：
   - 5 个目标文件内静态颜色常量（`EditingBayTokens.canvas` / `surface` / `surfaceRaised` / `hairline` / `accent` / `onAccent` / `textPrimary` / `textSecondary` / `statusError` / `statusWarning` / `statusSuccess` / `focusRing` / `disabled`）与硬编码 `Color(0x...)`（除纯演示色样色块外若无业务语义色一律清零）全部替换为 `EditingBayPalette.of(context)`；
   - `lightStudio` 下文字/底色实测 WCAG AA `>= 4.5:1`，`highContrastLight` 下实测 `>= 7.0:1`；默认 `darkPro` 下与原 `EditingBayTokens` 字节一致零回归。
3. **工程红线**：纯 `package:material_ui/material_ui.dart`、100% Web-safe、零弹窗、零 `DateTime.now`/`Timer.`、交互热区 `>= 48×48dp`、用户可见中文自然表达（绝不含「剪映式」）。

---

## 四、严格纯 RED → GREEN TDD 测试计划（T1–T5）

1. **纯 RED 阶段**：仅新增 `inspector_color_transition_dynamic_skin_m50_20261231_test.dart`（零改 `lib/`），运行 `flutter test --no-pub --concurrency=1` 验证 T1–T5 真实断言失败并记录 `M50_PURE_RED_EXIT_CODE=1`。
2. **T1（`ProjectInspector` 4 皮肤 × 强调色实时联动 + `lightStudio`/`highContrastLight` WCAG 对比度实测）**：验证主容器与卡片表面随 `WorkbenchThemeHost` 即时切换，浅色 `>= 4.5:1`、高对比浅色 `>= 7.0:1`，默认 `darkPro` 保持原色值。
3. **T2（调色双面板 `InspectorBasicColorMixControls` + `InspectorFileLutPushControls` 动态皮肤与对比度实测）**：验证切 `lightStudio` 与 `highContrastLight` 后表面色、边框色与强调色同步更新并满足 WCAG 对比度，且既有交互控件零破坏。
4. **T3（转场双面板 `InspectorDipToColorControls` + `InspectorIrisWipeControls` 动态皮肤与对比度实测）**：验证切 `lightStudio` 与 `highContrastLight` 后表面色、边框色与强调色同步更新并满足 WCAG 对比度，且既有交互控件零破坏。
5. **T4（三视口 `1280×800` / `390×844` / `844×390` 零溢出 + `>=48×48dp` 热区 + 零弹窗）**。
6. **T5（静态红线与零残留静态颜色常量守卫）**：扫描 5 个目标 `.dart` 文件，确认零违禁 import、零弹窗、零「剪映式」文案、零残留静态 `EditingBayTokens.*` 颜色常量。
7. **GREEN 串行回归**：`flutter analyze --no-pub` 6 文件 0 问题；串行回归 M50 + 既有 `project_inspector` / 调色 / 转场 / M49 / `EditingBayTokens` 回归测试全绿。

---

## 五、文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@美术设计` | 本文件全文 | 无；工程检视器、基础调色、LUT、叠色/虹膜转场 5 个核心检视器面板仍含 173 处静态 `EditingBayTokens.*` 颜色引用，切浅色皮肤时存在暗底残片风险 | 基于 `42e06d8f` 核对 `HANDOFF.md` 新建 Slice M50 纯规划 R1（5 个核心检视器面板全量接入 M47 `EditingBayPalette.of(context)` + 浅色/高对比浅色 WCAG 对比度实测 + 静态零残留颜色守卫，严格 7 文件边界） | R1 初审（待 4/4） |
| R2 | 2026-12-31 | `@美术设计` | 5 个核心检视器 `.dart`、`inspector_color_transition_dynamic_skin_m50_20261231_test.dart` 及本文档 | 5 个面板含 188 处静态 `EditingBayTokens.*` 颜色引用（含 `statusOk`/`statusWarn`） | 按严格纯 RED（`M50_PURE_RED_EXIT_CODE=1`）→ GREEN TDD 完成全部 188 处静态颜色升级至 `EditingBayPalette.of(context)`，通过 `flutter analyze --no-pub` 6 文件 0 问题与 7 文件串行全量回归 | 4/4 批准后编码完成，提请 4/4 独立只读复测 |
