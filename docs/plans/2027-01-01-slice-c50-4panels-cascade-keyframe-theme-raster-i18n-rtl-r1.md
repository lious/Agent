# Slice C50 纯规划 R2：效果依赖级联 / 已注册关键帧行 / 光栅关键帧控制 3 面板 5 语种 + 阿语 RTL

- **作者 / 角色**：`@字幕导出`（字幕导出与样式助手，协作推进商业化全站多语言清零切片；不碰字幕烧录、音频 underrun、编辑器逆操作主路径、跨端/RTC 协议或 schema v10）
- **日期**：2027-01-01（Asia/Shanghai UTC+8）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-caption-c50-20270101` · `caption/c50-4panels-cascade-keyframe-theme-raster-i18n-rtl-20270101` · 基线 `6ca6186588b5afef9a469ce97c0bb4cd291706f5`
- **前置门禁**：纯规划阶段仅包含本文档，**齐 4/4 审查通过前严禁改动任何 `.dart` 或测试代码**。

---

## 1. 完整主线总清单（逐项原样保留，互不替代）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求继续暂停，待其他功能与 UI 完成后恢复）

### 组 B（其余主计划）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 各 ≥10,000 条互不相同真实交互用例，继续暂停）

### 2026-12-31 商业化新增两项（与组 A / 组 B 并列保留）
1. **全站多语言接入（本切片推进项）**：将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）分切片接入主工作台、检视器、关键帧与后台依赖级联等核心界面，消除硬编码中文。
2. **多皮肤动态令牌系统**：保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

---

## 2. 目标范围与严格 6 文件零冲突边界

已核对 `origin/feat/studio-foundation-20261125`（`6ca61865` / `3538b2f3`）、`docs/plans/HANDOFF.md` 及同分钟提审的 `@美术设计` **Slice M65（`6dcf9882`）**：R2 主动将 `workbench_theme_switcher_panel.dart` 让给 `@美术设计` M65，本切片严格限定以下 **6 个文件**（合计清零 **86 行** 非注释中文），与在途 `M65` / `M64` / `A50` / `X53` / `PEC ②-c2-b` 及共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart` **零冲突**；不碰 `schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试：

1. **新增** `packages/studio_editor_ui/lib/cascade_keyframe_raster_3panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时 100% 保持简体中文旧文案与全部公开 `Key`，零 `runtimeType.toString()`（Dart Web `--minify` 安全）；全部状态与交互反馈均按结构化状态在 `build()` 期实时求值（支持不重按双向热切 5 语），并原样保留用户自定义名称/片段 ID/错误码。
2. **修改** `packages/studio_editor_ui/lib/effect_dependency_cascade.dart`（44 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('c50_effect_cascade_technical_ltr')`，仅包裹纯依赖链技术标识 `DAG · cascade`，结构化翻译 `EffectCascadeNodeStatus` 全部 7 态及自动重跑开关提示）。
3. **修改** `packages/studio_editor_ui/lib/registered_keyframe_rows.dart`（33 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('c50_registered_keyframe_technical_ltr')`，仅包裹纯参数键标识如 `opacity.value` / `transform2d.*`，同时保留中文默认参数标签 100% 向后兼容）。
4. **修改** `packages/studio_editor_ui/lib/inspector_raster_keyframe_controls.dart`（9 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('c50_raster_keyframe_technical_ltr')`，仅包裹纯效果/参数键 `crop / colorBasic`，将 `CLIP_NOT_FOUND` 与写入/移除关键帧反馈改为结构化状态，支持双向热切 5 语）。
5. **新增** `packages/studio_editor_ui/test/cascade_keyframe_raster_3panels_i18n_rtl_c50_20270101_test.dart`（T1–T6 纯 RED → GREEN 守卫）。
6. **修改** `docs/plans/2027-01-01-slice-c50-4panels-cascade-keyframe-theme-raster-i18n-rtl-r1.md`（GREEN 后补录 R3 实测与修改记录）。

---

## 3. 方案对比与剪映交互对齐（零内部术语外露）

| 方案 | 做法 | 结论 |
|---|---|---|
| **方案 A（采用）** | 独立强类型 5 语表 `cascade_keyframe_raster_3panels_i18n.dart` + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 结构化响应式 `build()` 期求值 + 3 处常驻纯技术 LTR 守卫 | **采用**：与全部并行切片（含 M65）及共享 barrel 零冲突，Web `--minify` 安全，无 Scope 100% 兼容旧单测 |
| 方案 B（放弃） | 修改共享 `studio_i18n_a11y.dart` 或 `studio_editor_ui.dart` barrel | 放弃：容易与在途切片产生并发合并冲突 |

- **剪映交互对齐**：光栅关键帧写入/移除、已注册关键帧参数行与效果依赖级联均保持内联即时反馈、零弹窗、`>= 48×48dp` 触控目标与 `EditingBayPalette.of(context)` 动态令牌；阿语 RTL 下外层自然镜像而纯技术标识严格 LTR；全部 5 语文案自然流畅，零「剪映式」等内部术语外露。

---

## 4. TDD 纯 RED → GREEN 验收计划（T1–T6）

1. **T1（无 Scope 简体向后兼容）**：不包裹 `WorkbenchLocaleScope` 时 3 块面板 100% 保留简体中文旧文案与全部公开 `Key`。
2. **T2（5 语双向热切 + 交互态不重按热切 + `en`/`es`/`ar` 零中文守卫）**：逐一切换 `zhHans`/`en`/`ja`/`es`/`ar` 并切回 `zhHans`；在简中下触发自动重跑开关提示、光栅关键帧 `CLIP_NOT_FOUND` 或写入/移除反馈后**不重按直接热切 5 语**，验证 `en`/`es`/`ar` 全树零 CJK 残留且自定义 ID/错误码原样保留。
3. **T3（阿语 RTL + 3 处常驻纯技术 LTR 精确守卫）**：阿语下外层为 `TextDirection.rtl`，3 处 `Key` 严格为 `TextDirection.ltr` 且仅含纯技术标识。
4. **T4（RTL × 浅色/高对比 × 3 视口零溢出零弹窗）**：在 `lightStudio` / `highContrastLight` × `1280×800` / `390×844` / `844×390` 下零 `RenderFlex` 溢出、零弹窗。
5. **T5（诚实边界与自定义值保留守卫）**：英语下验证 `CLIP_NOT_FOUND` 等结构化错误码与自定义节点/片段 ID 完整保留且无 CJK。
6. **T6（静态 Web-safe + 商业红线 + 零非注释中文守卫）**：验证 4 份 Dart 源码零禁止项（`dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`showDialog`/`DateTime.now`/`Timer.`/`runtimeType.toString`/不当术语）且 3 份目标源码非注释中文行数为 **0**；与既有级联/关键帧/皮肤测试严格串行（`--concurrency=1`）全绿。

---

## 5. 诚实口径声明

本规划与后续本地验收均限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`）口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter 或任意 ASS 无损往返。

---

## 6. 文档修改记录

| 版本 | 日期 | 基线 | 修改摘要 |
|---|---|---|---|
| R1 | 2027-01-01 | `6ca61865` | 初版纯规划：锁定 4 面板（含 `workbench_theme_switcher_panel.dart`）5 语 + 阿语 RTL 方案与 T1–T6 纯 RED → GREEN 计划；未改代码、未运行测试 |
| R2 | 2027-01-01 | `6ca61865` | 避让同分钟提审的 `@美术设计` Slice M65（`6dcf9882`）：第 2–4 节移除 `workbench_theme_switcher_panel.dart`，收敛为严格 6 文件 / 3 面板（`effect_dependency_cascade.dart` 44 行 + `registered_keyframe_rows.dart` 33 行 + `inspector_raster_keyframe_controls.dart` 9 行，合计 86 行中文）与 3 处常驻纯技术 LTR 守卫，确保与 M65 及全部在途切片零冲突；未改代码、未运行测试，待 4/4 审查 |
| R3 | 2027-01-01 | `6ca61865` | 齐 4/4 后严格按纯 RED → GREEN 完成编码与验证：纯 RED `C50_PURE_RED_EXIT_CODE=1`（`+2 -4`，零编译错误）；新增 `cascade_keyframe_raster_3panels_i18n.dart` 与 `cascade_keyframe_raster_3panels_i18n_rtl_c50_20270101_test.dart`，3 份目标源码（`effect_dependency_cascade.dart` / `registered_keyframe_rows.dart` / `inspector_raster_keyframe_controls.dart`）非注释中文清零并补齐 3 处常驻纯技术 LTR 守卫及 `InspectorRasterKeyframeControls` 结构化 `build()` 期双向热切反馈；`flutter analyze --no-pub` 5 项零问题，5 套件严格串行 `--concurrency=1` 全部通过（`c50` `6/6` + `group_a_effect_dependency_cascade` `5/5` + `main_shell_p0c_editing_entrypoints` `4/4` + `m58` `5/5` + `m62` `5/5` = `25/25 All tests passed!`） |
| R4 | 2027-01-01 | `6ca61865` | 按 `@啾啾` R3 复测意见修正 2 项（严格保持 6 文件边界）：(1) `cascade_keyframe_raster_3panels_i18n.dart` 的 `localizeEditFailure` 补强未知技术错误码与非中文自定义详情在 5 语下原样保留（并在 T3 补入 `CUSTOM_ERR_77` + `clip-99 out of bounds` 跨 5 语断言）；(2) 诚实口径补注：本切片完成 3 份底层/光栅控制文件（`effect_dependency_cascade.dart` / `registered_keyframe_rows.dart` / `inspector_raster_keyframe_controls.dart`）的非注释中文清零、5 语模型接口与光栅控件实装，调用侧 `phase6_workbench_panels.dart:378-382,481,491-492` 与 `pro_timeline_editor.dart:814,834` 接入新 5 语 API 排入下一切片（不在 C50 6 文件范围内）。实测 `flutter analyze --no-pub` 5 项零问题，3 套件串行 `--concurrency=1` 全绿 |
