# Slice A41（组 B #2/#3 音频线）：音频主操作双面板全量接入 5 语种与阿拉伯语 RTL 布局守卫（纯规划 R1）

- **日期**：2026-12-31
- **分支 / 基线**：`audio/a41-panels-5locale-rtl-i18n-20261231`（基线 `ffd47ca7` / `origin/feat/studio-foundation-20261125`，严禁推送、严禁合入 `main`）
- **状态**：纯规划 R1，待 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 独立只读审查通过后再按严格纯 RED → GREEN TDD 编码。

---

## 一、主线总清单对照（完整保留组 A、组 B 与 2026-12-31 两项商业化基础清单，互不替代）

### 组 A（2026-12-18 既定五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，待其余功能与 UI 工作完成后继续）

### 组 B（既定主规划四项）
1. 时间线预览与导出一致 PEC（另一账号推进中，本切片不触碰）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 >=10000 条互不相同真实交互用例；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 2026-12-31 新增两项商业化基础清单（与组 A / 组 B 并列长期保留）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用（**本切片 A41 落地音频主操作双面板**）。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规（音频全 4 面板已于 A39/A40 100% 清零静态色，本切片保持零回退）。

---

## 二、问题背景与剪映交互对齐
- 音频主操作双面板 `AudioMixerKeyframesStrip`（混音与批量关键帧条）和 `InspectorAudioGainKeyframeControls`（检视器音量关键帧与跨片段包络复制/粘贴）已完成 M47 动态皮肤清零，但所有界面标签、按钮文案、状态徽章与错误反馈仍硬编码中文，在主工作台切换英文/日文/西班牙语/阿拉伯语时不会联动。
- **剪映交互对齐**：
  1. 切换界面语言时，所有音频音量操作按钮、批量插值与包络复制/粘贴标签即时刷新，且**绝不中断或清空**当前选中片段、剪贴板包络草稿、未提交数值或 Undo/Redo 历史栈；
  2. 阿拉伯语（`ar`）RTL 布局下，面板操作排布自然镜像，但**专业音频技术数值与标识符**（如 `-6.0 dB`、`0.0 dB`、`-96.0 dB`、精确秒数/时码、轨道/片段 ID、`SetAudioTrackState`、`syncLock=false`）强制保持 `Directionality(textDirection: TextDirection.ltr)`，避免符号翻转导致误读；
  3. 界面可见文案全部使用自然中文/本地化表达，严禁出现「剪映式」字样。

---

## 三、方案对比与选型
- **方案 A（采用）**：新建独立纯 Dart 目录 `packages/studio_editor_ui/lib/audio_workbench_i18n.dart`，直接复用既有 `workbench_locale.dart` 的 `WorkbenchLocaleScope.maybeOf(context)` 与 `WorkbenchLocaleStore.shared`，提供强类型 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）文案映射，默认无 Scope 或 `zh-CN` 与既有中文逐字 100% 一致；不触碰共享 barrel（`studio_i18n_a11y.dart` / `studio_editor_ui.dart`），与全站多语言第四刀、C42、M51、X43 及另一账号 PEC 零文件冲突。
- **方案 B（否决）**：直接修改 `packages/studio_i18n_a11y/lib/studio_i18n_a11y.dart` 共享导出文件，易与主线并发多语言切片发生合并冲突。

---

## 四、严格 5 文件变更边界（零冲突承诺）
1. `packages/studio_editor_ui/lib/audio_workbench_i18n.dart`（新建）：纯 Dart Web-safe 强类型 5 语种音频面板文案目录，复用 `WorkbenchLocaleScope.maybeOf(context)`。
2. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`：接入 `AudioWorkbenchStrings.of(context)`，保留全部既有 Widget Key、`zh-CN` 默认文案、A39 批量插值/归零/清空与 5 层 fail-closed、M47 动态皮肤及 `SetAudioTrackState`/`syncLock` 红线，阿拉伯语下对 dB 数值与技术状态区加 LTR 隔离。
3. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`：接入 `AudioWorkbenchStrings.of(context)`，保留全部既有 Widget Key、`zh-CN` 默认文案、A38 跨片段包络复制/粘贴与零净变化保 Redo 栈、M47 动态皮肤，阿拉伯语下对 dB/时码/片段 ID 加 LTR 隔离。
4. `packages/studio_editor_ui/test/audio_panels_i18n_rtl_a41_20261231_test.dart`（新建）：严格纯 RED → GREEN 契约测试（T1–T5）：
   - **T1**：默认无 Scope 与 `zh-CN` 下双面板 100% 兼容既有中文文案与 Widget Key；
   - **T2**：5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）即时热切换，不污染文档、不清空包络剪贴板与 Undo/Redo 栈；
   - **T3**：阿拉伯语 RTL 下界面方向切换为 RTL，且 dB 数值、时码、片段/轨道技术字段强制保持 `TextDirection.ltr`；
   - **T4**：阿拉伯语 RTL × `lightStudio` / `highContrastLight` × 三视口（`1440×900`、`1024×768`、`390×844`）零 `RenderFlex` 溢出、零弹窗、`>=48×48dp` 触控目标；
   - **T5**：5 语种词条完整性、Web-safe 红线（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/弹窗/`DateTime.now`/`Timer.`/`剪映式`）及零残留静态 `EditingBayTokens` 色值常量守卫。
5. `docs/plans/2026-12-31-slice-a41-audio-panels-5locale-rtl-i18n-r1.md`（本规划文档）。

---

## 五、自审清单与硬红线守卫
- [x] 不触碰 I-023 `pa_mainloop_prepare(loop, 2000)/poll/dispatch` 官方路径，不宣称 I-023 关闭；
- [x] 不触碰 `defaultExportUsesLimiter == false`、`LimiterExportAdmission`、`SetAudioTrackState` 语义、非音频轨静音/solo `FEATURE_NOT_IMPLEMENTED` 拒绝或 `syncLock`；
- [x] 不触碰字幕导出、编辑器逆操作矩阵、跨端/RTC、schema v9、`LICENSE.core`、`docs/implementation/` 或冻结测试；
- [x] 仅限云端 Linux 静态检查与串行 Flutter 组件测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 达成、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 文档修改记录
- **R1（2026-12-31）**：新建 `docs/plans/2026-12-31-slice-a41-audio-panels-5locale-rtl-i18n-r1.md`（第 1–5 节）；改前无文档，改后确立 Slice A41 纯规划基线（严格 5 文件边界，待 4/4 审查通过后按纯 RED → GREEN 开工）。

---

## R2 实施与云端 Linux 实测记录（2026-12-31）
- **修改记录**：
  - 对应轮次：R1（`53b8b931`）获 4/4（`@啾啾`、`@跨端`、`@字幕导出`、`@美术设计`）放行后，按严格纯 RED → GREEN TDD 实施，并采纳 `@啾啾` 建议将 A38/A39 既有测试纳入串行回归。
  - 修改文件与内容（严格 5 文件）：
    1. `packages/studio_editor_ui/lib/audio_workbench_i18n.dart`（新建）：纯 Dart Web-safe 强类型 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）目录，复用 `WorkbenchLocaleScope.maybeOf(context)`，默认 `zh-CN` 逐字兼容既有中文文案，不触碰共享 barrel。
    2. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`：接入 `AudioWorkbenchStrings.of(context)` 实现 5 语种热切换，并为技术状态徽章区增加 `Directionality(key: Key('a41-mixer-technical-ltr'), textDirection: TextDirection.ltr)` 守卫；保留全部既有 Widget Key、A39 批量操作、M47 动态皮肤及 `SetAudioTrackState`/`syncLock` 红线。
    3. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`：接入 `AudioWorkbenchStrings.of(context)` 实现 5 语种热切换，并为 dB/时码/片段 ID 摘要区增加 `Directionality(key: Key('a41-inspector-technical-ltr'), textDirection: TextDirection.ltr)` 守卫；保留全部既有 Widget Key、A38 包络复制/粘贴与 M47 动态皮肤。
    4. `packages/studio_editor_ui/test/audio_panels_i18n_rtl_a41_20261231_test.dart`（新建）：T1–T5 覆盖默认 `zh-CN` 兼容、5 语种热切保选中与 Undo/Redo 栈、阿拉伯语 RTL + 技术字段 LTR 守卫、RTL × 浅色/高对比浅色 × 三视口零溢出及 Web-safe / 零静态色红线守卫。
    5. `docs/plans/2026-12-31-slice-a41-audio-panels-5locale-rtl-i18n-r1.md`：补录本 R2 实测与修改记录。
- **验证实证（仅限云端 Linux 静态检查与串行 Flutter 测试口径）**：
  - 纯 RED（零改 `lib/`）：`A41_PURE_RED_EXIT_CODE=1`（`+2 -3`）；
  - `flutter analyze --no-pub` 4 文件：`No issues found!`；
  - 串行 5 文件回归（`--concurrency=1`）：A41 (`5/5`) + A40 (`5/5`) + A39 (`6/6`) + A38 (`6/6`) + `strip_editing_bay_tokens_conformance` (`3/3`) = **`25/25 All tests passed!`**。

---

## R3 修订与云端 Linux 实测记录（响应 `@啾啾` 复测意见，2026-12-31）
- **对应审查意见**：闭合 `@啾啾` 对 `177ee0e3` 指出的显示层残留中文问题（混音条 `_filterLabel`、筛选空态、`_feedbackMessage`，检视器状态徽章、「0 dB 复原」/「-96 dB 静音」预设按钮与复制/粘贴错误反馈）。
- **修改记录**：
  1. `packages/studio_editor_ui/lib/audio_workbench_i18n.dart`：新增 5 语种显示层翻译方法 `emptyFilterState`、`localizePresetLabel`、`localizeStatusBadge`、`localizeFeedback`（默认 `zh-CN` 逐字原样返回，非中文语种保留 `AMBIGUOUS_AUDIO_SELECTION`、`FIELD_LOCKED`、`FEATURE_NOT_IMPLEMENTED`、`CLIP_NOT_FOUND`、`PLAYHEAD_OUT_OF_CLIP`、`SELECTION_REQUIRED` 等规范错误码）。
  2. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`：改前筛选标签、筛选空态与 `_feedbackMessage` 直接渲染硬编码中文；改后全部在显示层经 `i18n` 翻译。
  3. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`：改前状态徽章、增益预设按钮与 `_inlineFeedback` 直接渲染硬编码中文；改后全部在显示层经 `i18n` 翻译。
  4. `packages/studio_editor_ui/test/audio_panels_i18n_rtl_a41_20261231_test.dart`：新增 **T6**（`en` 语种下断言筛选标签、状态徽章、`0 dB Reset`/`-96 dB Mute` 预设按钮及空剪贴板粘贴错误反馈均无残留中文）。
  5. `docs/plans/2026-12-31-slice-a41-audio-panels-5locale-rtl-i18n-r1.md`：补录本 R3 修改与实测记录。
- **R3 验证实证**：`flutter analyze --no-pub` 4 文件 **`No issues found!`**；5 文件串行回归（A41 `6` + A40 `5` + A39 `6` + A38 `6` + `EditingBayTokens` `3`）→ **`26/26 All tests passed!`**。
