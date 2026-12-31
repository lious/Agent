# Slice M52 纯规划 R1：修复预渲染空态基线回归 + 协作 / 3DGS / 转场实时预览 3 面板 M47 动态皮肤全量接入

- **状态**：纯规划 R1（零 `.dart` 改动），待 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 独立只读审查通过后再按严格纯 RED → GREEN TDD 编码。
- **责任助手**：`@美术设计`
- **工作区 / 分支 / 基线**：
  - 独立工作区：`/workspace/studio-art-m52-prerender-fix-and-3panels-skin-20261231`
  - 独立分支：`art/m52-prerender-fix-and-3panels-skin-20261231`
  - 基线提交：`9ac53832`（`origin/feat/studio-foundation-20261125` 顶端，含 M51 合入与最新 `HANDOFF.md`）
  - 远端保护：`origin` push URL = `DISABLED`；不推送、不变基、不合入 `main`（`5b753f0d`）。

---

## 一、主线总清单对照（完整保留组 A、组 B 与两项商业化基础清单，互不替代）

### 组 A（2026-12-18 既定五项）
1. **Undo/Redo**（编辑命令历史与可逆性收口）
2. **Agent 时间线路由**（自然语言/多步组合剪辑命令路由与审批卡）
3. **跨端工程互通与归档**（跨端工程打包、未用素材排除与离线重连）
4. **后台任务中心**（非阻塞任务队列、取消/重试与依赖级联重跑）
5. **全量测试**（工程级自动化回归与诚实口径守卫）

### 组 B（既定主规划四项）
1. **时间线预览与导出一致 PEC**（由另一账号并行推进，本切片零触碰）
2. **美术设计与商业化 UI 工作台**（**本切片 M52 主攻项**）
3. **音频 / 字幕 / 跨端三条专项线收口**（由对应专项助手并行推进，本切片零触碰）
4. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 每端独立 ≥10,000 用例；继续按老板要求暂停至其余功能与 UI 收口后启动）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规（**本切片 M52 落地范围**）。

---

## 二、问题与商业价值

1. **修复 M51 披露的 `SmartPreRenderStatusBar` 空态基线回归**（响应 `@啾啾` 优先修复建议）：
   - 当前 `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart` 在 `session.preRenderSegments.isEmpty` 时用单一 `Text('当前无预渲染区段', key: Key('smart-prerender-empty-state'))` 替换了整个计数区，导致 `Icons.bolt`、`Key('smart-prerender-valid-count')`、`Icons.warning_amber`、`Key('smart-prerender-stale-count')` 在空会话下缺失，从而引起既有测试 `proxy_prerender_workbench_bar_m38_20261227_test.dart`（T1）与 `ui_batch53_hud_proxy_dark_tokens_20261224_test.dart`（T1）基线失败；同时 `capability_d7_interchange_render_20261228_test.dart:267` 依赖 `Key('smart-prerender-empty-state')`。
   - **修复方案**：改用响应式 `Wrap` 同时渲染 `绿 $valid` / `红 $stale` 图标与计数（保留全部 4 个既有 Key/Icon）并在 `isEmptySegments == true` 时内联并排显示 `Key('smart-prerender-empty-state')` 提示，使 `m38`、`ui_batch53` 与 `capability_d7` 三份测试同时全绿且在 `1280×800` / `390×844` / `844×390` 三视口零溢出。
2. **继续清零工作台剩余高频面板静态色（共 127 处 `EditingBayTokens.*` 颜色常量，0 处 `Color(0x...)`）**：
   - `packages/studio_editor_ui/lib/collab_edit_panel.dart`（49 处静态色）— 协同剪辑面板
   - `packages/studio_editor_ui/lib/nerf_3dgs_l1_inspection_panel.dart`（44 处静态色）— 3DGS / NeRF L1 检视面板
   - `packages/studio_editor_ui/lib/live_transition_preview.dart`（34 处静态色）— 转场实时预览画布与控制条
   - 全量切至 `EditingBayPalette.of(context)`，消除切换 `lightStudio` / `highContrastLight` 或强调色预设时的暗色硬编码残留，同时保证默认 `darkPro` 100% 零视觉回归。

---

## 三、对标剪映（Jianying / CapCut）视觉与交互习惯设计（纯原创资产与干净许可）

1. **智能预渲染状态条空态与计数并存（`SmartPreRenderStatusBar`）**：对齐剪映时间线顶部缓存状态条习惯——空态仍显示清晰的 `绿 0 / 红 0` 状态指示与简洁的「当前无预渲染区段」内联提示，不闪烁、不弹窗，窄屏自动换行零溢出。
2. **转场实时预览（`LiveTransitionPreview`）**：对齐剪映转场预览卡片的直观对比层次——预览外框与进度控制条跟随当前皮肤表面色与品牌强调色，预览画面内容本身保持高对比边框隔离，支持顺滑拖拽与一键应用。
3. **协同剪辑与 3DGS 检视面板（`CollabEditPanel`、`Nerf3dgsL1InspectionPanel`）**：统一采用 `EditingBayPalette.of(context)` 的表面/抬升卡片/细分割线/语义状态色层级（`statusOk` / `statusWarn` / `statusError` / `statusInfo`），保持全部诚实锁与内联操作语义；严禁抄袭或抓取剪映原版素材、图标、字体或品牌元素，界面文案自然中文、不含「剪映式」。

---

## 四、严格文件边界与零冲突核验（共 6 文件）

已于 `2026-12-31 23:44 (UTC+8)` 核对远端 `9ac53832` 及最新 `docs/plans/HANDOFF.md`，确认与 `@啾啾` 组 A #4（`local_ai_background_*` / `professional_workbench_panels.dart` / `apps/studio_demo/lib/main.dart`）、`@字幕导出` C43（`caption_inspector_delivery_i18n.dart` / `inspector_caption_style_controls.dart` / `caption_delivery_diagnostics_dock.dart`）、`@音频` A41（`audio_workbench_i18n.dart` / `audio_mixer_keyframes_strip.dart` / `inspector_audio_gain_keyframe_controls.dart`）、`@跨端` X43（`cross_device_panels_i18n.dart` / `cross_device_project_handoff_panel.dart` / `cross_device_dispatch_diagnostics_dock.dart`）及另一账号 PEC（`studio_sdk` / `program_compositor_monitor.dart` / `professional_workbench_controller.dart`）**零文件重叠**。

**允许改动/新增的严格 6 文件**：
1. `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`（修复 `SmartPreRenderStatusBar` 空态计数并存回归）
2. `packages/studio_editor_ui/lib/collab_edit_panel.dart`（49 处静态色 → `EditingBayPalette.of(context)`）
3. `packages/studio_editor_ui/lib/nerf_3dgs_l1_inspection_panel.dart`（44 处静态色 → `EditingBayPalette.of(context)`）
4. `packages/studio_editor_ui/lib/live_transition_preview.dart`（34 处静态色 → `EditingBayPalette.of(context)`）
5. `packages/studio_editor_ui/test/workbench_prerender_collab_3d_transition_skin_m52_20261231_test.dart`（新增 M52 专项测试 T1–T5）
6. `docs/plans/2026-12-31-slice-m52-prerender-fix-and-3panels-dynamic-skin-r1.md`（本规划文档，编码后补录 R2 实测记录）

**明确不碰**：共享 barrel（`studio_editor_ui.dart` / `studio_i18n_a11y.dart`）、`workbench_editing_bay_theme.dart`、schema v9、SQLite、`LICENSE.core`、`native/` 或任何已关闭项；严禁 `package:flutter/material.dart`、`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、模态弹窗、`DateTime.now`/`Timer.`、新增硬编码 `Color(0x...)`。

---

## 五、测试与验收计划（严格纯 RED → GREEN TDD）

在 `workbench_prerender_collab_3d_transition_skin_m52_20261231_test.dart` 编写 T1–T5（纯 RED 阶段零改 `lib/`，验证失败退出码为 `1`）：
- **T1（`SmartPreRenderStatusBar` 空态与计数兼容修复）**：空会话下同时断言 `Key('smart-prerender-empty-state')`、`Key('smart-prerender-valid-count')`、`Key('smart-prerender-stale-count')`、`Icons.bolt`、`Icons.warning_amber` 全部可见且色值跟随 `EditingBayPalette.of(context)`；填充示例区段后空态提示自动消失。
- **T2（3 面板 4 皮肤 × 强调色实时联动）**：验证 `CollabEditPanel`、`Nerf3dgsL1InspectionPanel`、`LiveTransitionPreview` 在 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 及强调色切换时表面色、文字色、边框与语义色实时同步 `EditingBayPalette.of(context)`。
- **T3（WCAG 浅色 / 高对比度实测对比度）**：基于 `lightStudio >= 4.5:1` AA、`highContrastLight >= 7.0:1` AAA 实测对比度并断言零 `darkPro` 静态底色/文字色残留。
- **T4（三视口零溢出与零弹窗）**：在 `1280×800`、`390×844`、`844×390` 三视口下渲染全部 4 个组件（`lightStudio`），断言零 `RenderFlex` 溢出与零模态弹窗。
- **T5（静态红线与 4 文件零残留静态颜色常量守卫）**：扫描 4 个目标 `.dart` 文件，断言静态 `EditingBayTokens.*` 色值常量 = **0**、硬编码 `Color(0x...)` = **0**、零禁止导入/弹窗/时钟/`剪映式`。

**串行回归范围（`--concurrency=1`）**：
- `flutter analyze --no-pub` 5 文件零警告；
- 串行回归：M52 新测试 + `proxy_prerender_workbench_bar_m38_20261227_test.dart` + `workbench/ui_batch53_hud_proxy_dark_tokens_20261224_test.dart` + `capability_d7_interchange_render_20261228_test.dart` + `proxy_prerender_workbench_bar_m11_20261225_test.dart` + 协作/3DGS/转场实时预览既有测试 + `strip_editing_bay_tokens_conformance_20261219_test.dart`。

**诚实口径声明**：全部验证仅限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、跨重启落盘、OS 主题原生监听、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 摘要 |
| --- | --- | --- | --- |
| R1 | 2026-12-31 23:45 | `@美术设计` | 初版纯规划 R1：优先修复 M51 披露的 `SmartPreRenderStatusBar` 空态计数兼容回归（兼顾 `m38`/`ui_batch53`/`d7`），并全量清零 `collab_edit_panel.dart`（49）、`nerf_3dgs_l1_inspection_panel.dart`（44）、`live_transition_preview.dart`（34）共 127 处静态色至 `EditingBayPalette.of(context)`，确立严格 6 文件零冲突边界与 T1–T5 验收方案，提请 4/4 独立只读审查。 |

---

## R2 编码实现与实测实证（2026-12-31）

1. **纯 RED 实证**：在未改动任何 `lib/` 前新增 `packages/studio_editor_ui/test/workbench_prerender_collab_3d_transition_skin_m52_20261231_test.dart`（T1–T5），串行实跑 `M52_PURE_RED_EXIT_CODE=1`（`+1 -4`，T1 空态缺 `smart-prerender-valid-count`、T2 缺动态皮肤、T3 浅色残留 `darkPro` 静态色、T5 命中静态 `EditingBayTokens.*` 颜色）。
2. **GREEN 实现（共 7 文件，含 1 处预 M47 测试兼容同步）**：
   - `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`：`SmartPreRenderStatusBar` 改用 `Flexible(child: Wrap(...))` 在空态同时展示 `smart-prerender-empty-state` 与 `Icons.bolt`/`smart-prerender-valid-count`、`Icons.warning_amber`/`smart-prerender-stale-count`，同时闭合 `m38`、`ui_batch53` 与 `capability_d7` 三份测试。
   - `packages/studio_editor_ui/lib/collab_edit_panel.dart`（49 处静态色清零 + 折叠头标题/副标题显式接入 `palette.textPrimary`/`textSecondary`）、`packages/studio_editor_ui/lib/nerf_3dgs_l1_inspection_panel.dart`（44 处静态色清零，含 `statusInfo` → `palette.accent`）、`packages/studio_editor_ui/lib/live_transition_preview.dart`（34 处静态色清零，含 `statusInfo` → `palette.accent`），合计 **127/127** 静态色清零至 `EditingBayPalette.of(context)`。
   - `packages/studio_editor_ui/test/nerf_3dgs_l1_inspection_panel_m18_20261225_test.dart`（诚实披露的 1 处预 M47 静态串守卫同步，+4/-3）：将 T5 静态源码字串断言从 `EditingBayTokens.surface/surfaceRaised/accent` 同步为 `EditingBayPalette.of(context)` + `palette.surface/surfaceRaised/accent`，保持 `EditingBayTokens.minTouch` 及全部其余断言不变。
3. **验证结果（限云端 Linux 静态检查与串行 Flutter 测试口径）**：
   - `flutter analyze --no-pub` 6 文件：**`No issues found!`**；
   - 10 文件串行回归（`--concurrency=1`：`m52` 5 + `m38` 5 + `ui_batch53` 2 + `capability_d7` 11 + `m51` 5 + `collab_edit_panel` 2 + `collab_x15` 5 + `nerf_m18` 5 + `live_transition_m32` 5 + `EditingBayTokens` 3）：**`48/48 All tests passed!`**。

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R2 | 2026-12-31 | 完成纯 RED → GREEN 编码、闭合 `m38`/`ui_batch53` 空态基线回归、清零 3 面板 127 处静态色并同步 M18 T5 动态令牌守卫，10 文件串行 `48/48` 全绿 |
