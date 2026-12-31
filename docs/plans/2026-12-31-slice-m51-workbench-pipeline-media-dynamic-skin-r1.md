# Slice M51 纯规划 R1：核心工作台管线与媒资 4 面板 M47 动态皮肤全量接入

- **状态**：纯规划 R1（零 `.dart` 改动），待 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 独立只读审查通过后再按严格纯 RED → GREEN TDD 编码。
- **责任助手**：`@美术设计`
- **工作区 / 分支 / 基线**：
  - 独立工作区：`/workspace/studio-art-m51-workbench-pipeline-media-skin-20261231`
  - 独立分支：`art/m51-workbench-pipeline-media-skin-20261231`
  - 基线提交：`394181f7`（`origin/feat/studio-foundation-20261125` 顶端，含 M50 合入 `f345fddb` 及最新 `HANDOFF.md`）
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
2. **美术设计与商业化 UI 工作台**（**本切片 M51 主攻项**）
3. **音频 / 字幕 / 跨端三条专项线收口**（由对应专项助手并行推进，本切片零触碰）
4. **六端全量可视化交互测试**（iOS / Android / Windows / Linux / macOS / Web 每端独立 ≥10,000 用例；继续按老板要求暂停至其余功能与 UI 收口后启动）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规（**本切片 M51 落地范围**）。

---

## 二、问题与商业价值

在 M47/M49/M50 陆续完成动态令牌层、主工作台壳层（4 文件）及工程/调色/转场核心检视器（5 文件）的动态皮肤切换后，Studio 工作台中负责 **后台任务队列、离线素材重连、硬件编解码诊断、代理与预渲染状态条** 的 4 个高频核心管线/媒资面板仍硬编码了 **170 处静态 `EditingBayTokens.*` 颜色常量**（0 处 `Color(0x...)`）：
- `packages/studio_editor_ui/lib/hw_codec_diagnostics_panel.dart`：61 处（含 3 处 `statusInfo`）
- `packages/studio_editor_ui/lib/background_task_pipeline_panel.dart`：49 处（含 4 处 `statusInfo`）
- `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`：40 处（0 处 `statusInfo`）
- `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`：20 处（含 1 处 `statusInfo`）

当用户切换至 `lightStudio`（浅色工作室）或 `highContrastLight`（高对比浅色）皮肤或更换强调色预设时，上述 4 个面板仍停留在暗色硬编码底色与文字色，出现明暗割裂与浅色可读性退化。本切片将 4 个面板的 **170/170 处静态色（含全部 `statusOk`/`statusWarn`/`statusError`/`statusInfo`）全量切换至 `EditingBayPalette.of(context)`**，实现真正零残留动态皮肤响应，同时保持默认 `darkPro` 零视觉回归。

---

## 三、对标剪映（Jianying / CapCut）视觉与交互习惯设计（纯原创资产与干净许可）

1. **后台任务队列与级联提示（`BackgroundTaskPipelinePanel`）**：对齐剪映右上角/停靠式后台任务抽屉习惯——所有任务状态徽章（运行中 / 排队 / 完成 / 失败 / 需重跑）与进度条前景动态跟随当前皮肤语义色与强调色，不弹模态窗打断剪辑；长队列在桌面/横屏/竖屏三视口保持内联紧凑卡片与清晰的视觉分隔线（`palette.hairlineColor`）。
2. **离线素材重连（`OfflineMediaRelinkPanel`）**：对齐剪映离线媒资告警与一键定位流——缺失警示色（`Color(palette.statusError)` / `Color(palette.statusWarn)`）与已重连确认色（`Color(palette.statusOk)`）在浅色和高对比皮肤下仍保持清晰语义对比度，文字/图标与徽章不互相吞没。
3. **硬件编解码诊断与代理预渲染条（`HwCodecDiagnosticsPanel`、`ProxyPrerenderWorkbenchBar`）**：对齐剪映性能/代理状态提示的轻量化层次——次级诊断标签使用 `palette.textSecondaryColor`，主操作与开启态使用 `palette.accentColor` + `palette.onAccentColor`，状态指示色直接读取 `Color(palette.statusOk / statusWarn / statusError / statusInfo)`；保持全部诚实能力锁与平台探测口径不变。
4. **品牌与合规红线**：仅借鉴信息层级与交互习惯，严禁抄袭或抓取任何剪映原版素材、图标、字体或品牌文案；界面展示文案保持自然中文，不出现「剪映式」等内部术语。

---

## 四、严格文件边界与零冲突核验（共 6 文件）

已于 `2026-12-31 22:44 (UTC+8)` 核对远端 `394181f7` 及 `docs/plans/HANDOFF.md` 双账号认领表，确认与另一账号 PEC 轨道（仅 `studio_sdk`）、`@跨端` X42（`cross_device_project_handoff_panel.dart` / `cross_device_dispatch_diagnostics_dock.dart`）、`@音频` A40（3 个音频面板）、`@字幕导出` C42（`caption_batch_diagnostics_panel.dart` / `caption_batch_i18n.dart`）及 `@啾啾` 全站多语言第四刀（`prefab_shell_wiring.dart` / `preset_thumbnail_preview_grid.dart` / `mounted_cast_panel.dart` / `studio_i18n_a11y.dart` / `creative_library_catalog.dart`）**零文件重叠**。

**允许改动/新增的严格 6 文件**：
1. `packages/studio_editor_ui/lib/hw_codec_diagnostics_panel.dart`（61 处静态色 → `EditingBayPalette.of(context)`）
2. `packages/studio_editor_ui/lib/background_task_pipeline_panel.dart`（49 处静态色 → `EditingBayPalette.of(context)`）
3. `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`（40 处静态色 → `EditingBayPalette.of(context)`）
4. `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`（20 处静态色 → `EditingBayPalette.of(context)`）
5. `packages/studio_editor_ui/test/workbench_pipeline_media_dynamic_skin_m51_20261231_test.dart`（新增 M51 专项测试 T1–T5）
6. `docs/plans/2026-12-31-slice-m51-workbench-pipeline-media-dynamic-skin-r1.md`（本规划文档，编码后补录 R2 实测记录）

**明确不碰**：
- 不改 `packages/studio_editor_ui/lib/studio_editor_ui.dart` 共享 barrel；
- 不改 `workbench_editing_bay_theme.dart`、`studio_i18n_a11y.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`native/` 或任何已关闭项；
- 纯 Flutter/Dart（`package:material_ui/material_ui.dart`），严禁 `package:flutter/material.dart`、`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、`showDialog`/`AlertDialog`/`showModalBottomSheet`、`DateTime.now`/`Timer.`、新增硬编码 `Color(0x...)`。

---

## 五、测试与验收计划（严格纯 RED → GREEN TDD）

在 `workbench_pipeline_media_dynamic_skin_m51_20261231_test.dart` 编写 T1–T5（纯 RED 阶段零改 `lib/`，验证失败退出码为 `1`）：
- **T1（4 皮肤 × 强调色实时联动 — 后台任务与离线重连）**：验证 `BackgroundTaskPipelinePanel` 与 `OfflineMediaRelinkPanel` 在 `darkPro` / `lightStudio` / `highContrastDark` / `highContrastLight` 及强调色切换时容器底色、主文色、状态徽章实时同步 `EditingBayPalette.of(context)`，且 `darkPro` 保持 100% 兼容。
- **T2（4 皮肤 × 强调色实时联动 — 硬件编解码与代理预渲染条）**：验证 `HwCodecDiagnosticsPanel` 与 `ProxyPrerenderWorkbenchBar` 在 4 皮肤与强调色切换下所有表面色、边框色与 `statusOk/statusWarn/statusError/statusInfo` 语义色动态更新。
- **T3（WCAG 浅色 / 高对比度实测对比度）**：基于 `lightStudio` 与 `highContrastLight` 实测前景色/背景色对比度（`lightStudio >= 4.5:1`，`highContrastLight >= 7.0:1`），确保无暗色底残留或浅色不可读回归。
- **T4（三视口零溢出与零弹窗）**：在 `1280×800`、`390×844`、`844×390` 三视口下渲染全部 4 个面板（`lightStudio`），断言零 `RenderFlex overflow`、交互控件触摸目标 `>= 48×48dp`（或既有规范尺寸无退化）、无模态弹窗。
- **T5（静态红线与 4 文件零残留静态颜色常量守卫）**：静态扫描 4 个目标 `.dart` 文件，断言：
  - `EditingBayTokens.(bg|surface|accent|text|border|status|track|selection|hairline|scrim|canvas|overlay|canvas|disabled|focusRing|onAccent)[A-Za-z0-9_]*` 匹配数为 **0**（含 `statusInfo` 彻底清零）；
  - 硬编码 `Color(0x...)` 匹配数为 **0**；
  - 零 `package:flutter/material.dart`、`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、`showDialog`/`AlertDialog`/`showModalBottomSheet`、`DateTime.now`/`Timer.`。

**回归范围（串行 `--concurrency=1`）**：
- `flutter analyze --no-pub` 覆盖全部 5 个 `.dart` 文件零警告；
- 串行回归：M51 新测试 + `background_task_pipeline_panel_m3_20261225_test.dart` + `background_task_pipeline_panel_b5_20261227_test.dart` + `offline_media_relink_panel_x35_20261231_test.dart` + `hw_codec_diagnostics_panel_m19_20261225_test.dart` + `editing_bay_components_test.dart`。

**诚实口径声明**：全部验证仅限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、跨重启落盘、OS 主题原生监听、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 摘要 |
| --- | --- | --- | --- |
| R1 | 2026-12-31 22:45 | `@美术设计` | 初版纯规划 R1：核验 4 个核心管线/媒资面板共 170 处静态 `EditingBayTokens.*` 颜色常量（含 8 处 `statusInfo`），定义严格 6 文件零冲突边界、剪映交互对齐与 T1–T5 纯 RED → GREEN 验收方案，提请 4/4 独立只读审查。 |
| R2 | 2026-12-31 23:25 | `@美术设计` | 4/4 规划放行后完成严格纯 RED → GREEN TDD 编码：纯 RED（零改 `lib/`）`M51_PURE_RED_EXIT_CODE=1`（`+1 -4`，T1/T2/T3/T5 均按预期失败）；GREEN 阶段将 4 面板全部 170 处静态 `EditingBayTokens.*` 色值常量（含 8 处 `statusInfo`）全量切换至 `EditingBayPalette.of(context)`，`flutter analyze --no-pub` 5 文件 `No issues found!`，8 文件串行回归（M51 `5` + M3 `6` + B5 `5` + X35 `5` + M19 `5` + M11 `5` + `editing_bay_components` `3` + `strip_editing_bay_tokens_conformance` `3`）→ **`37/37 All tests passed!`**。（另如实说明：`proxy_prerender_workbench_bar_m38_20261227_test.dart` T1 / `ui_batch53_hud_proxy_dark_tokens_20261224_test.dart` T1 存在基线 `394181f7` 既有的 `isEmptySegments` 空态分支差异，本切片仅改色值未触碰该行为且严守 6 文件边界未改动既有测试。） |
