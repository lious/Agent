# Slice M65 纯规划 R1：流式归档 / 预设缩略图网格 / 源字幕裁切诚实边界 / 皮肤切换器 4 面板 5 语种 + 阿语 RTL

> **诚实口径**：本切片设计与后续本地验收均限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter 或打开已关闭项（源字幕裁切 `ExplicitSourceCaptionCrop` 仍保持诚实拒绝边界）。

## 一、完整主线总清单（逐项原样保留，不互相替代）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余主计划）
1. 时间线预览与导出一致（PEC）
2. 美术设计与商业化 UI 工作台（本切片推进项）
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（单端 ≥10,000 用例，待其他功能/UI 收口后推进）

### 2026-12-31 商业化新增两项（与组 A / 组 B 并列保留）
1. **全站多语言接入（本切片推进项）**：分切片将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入流式归档、预设缩略图网格、源字幕裁切边界说明与皮肤切换器 4 块工作台面板，清零 101 行非注释硬编码中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

## 二、目标文件与严格 7 文件零冲突边界

本切片严格限定以下 **7 个文件**（与 `M64`/`A50`/`C49`/`X53`/`PEC ②-c2-b` 及共享 barrel `studio_editor_ui.dart` 零冲突，不改跨端协议、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试）：
1. **新增** `packages/studio_editor_ui/lib/workbench_archive_preset_crop_theme_4panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时 100% 保持既有简体中文旧文案与全部公开 `Key`，零 `runtimeType.toString()`（Dart Web `--minify` 安全）；系统错误/状态反馈在 `build()` 期响应式求值，支持操作后不重按双向热切全 5 语；用户自定义归档名/预设名/未知错误详情原样保留不被覆盖。
2. **修改** `packages/studio_editor_ui/lib/streaming_archive_panel.dart`（清零 45 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('m65_streaming_archive_technical_ltr')`，仅包裹纯格式/哈希技术标识）。
3. **修改** `packages/studio_editor_ui/lib/preset_thumbnail_preview_grid.dart`（清零 27 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('m65_preset_grid_technical_ltr')`，仅包裹纯预设 ID / 计数标识）。
4. **修改** `packages/studio_editor_ui/lib/caption_source_range_crop_panel.dart`（清零 19 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('m65_caption_crop_technical_ltr')`，仅包裹 `ExplicitSourceCaptionCrop` 等纯技术错误/命令码，不打开已关闭项）。
5. **修改** `packages/studio_editor_ui/lib/workbench_theme_switcher_panel.dart`（清零 10 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('m65_theme_switcher_technical_ltr')`，仅包裹纯令牌/对比度技术标识）。
6. **新增** `packages/studio_editor_ui/test/workbench_archive_preset_crop_theme_4panels_i18n_rtl_m65_20270101_test.dart`（T1–T6 纯 RED → GREEN 守卫）。
7. **修改** `docs/plans/2027-01-01-slice-m65-4panels-archive-preset-theme-i18n-rtl-r1.md`（GREEN 后补录 R2 实测与修改记录）。

## 三、方案对比与剪映交互对齐（零内部术语外露）
- **采用方案 A**：独立强类型 5 语表 + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 4 处常驻纯技术 LTR 守卫 + `build()` 期响应式结构化状态求值；放弃改共享 barrel 的方案 B，确保与全部并行切片零冲突。
- **剪映交互对齐**：预设缩略图网格、皮肤与强调色切换、流式归档进度与边界说明均保持内联展开与即时反馈，零弹窗阻塞、主触控 `>= 48×48dp`、`Material(clipBehavior: Clip.antiAlias)`；阿语 RTL 下外层布局自然镜像而纯技术标识严格保持 LTR；全部 5 语文案自然表达，零「剪映式」等内部术语外露。

## 四、TDD 纯 RED → GREEN 验收计划（T1–T6）
1. **T1**：无 `WorkbenchLocaleScope` 时 4 块面板 100% 保持简体中文旧文案与全部公开 `Key`。
2. **T2**：逐一切换 `zhHans`/`en`/`ja`/`es`/`ar`，覆盖含非空条目与操作后**不重按双向热切 5 语**，显式断言 4 块面板同步更新且 `en`/`es`/`ar` 零汉字残留，同时断言自定义归档名/预设名与未知错误原样保留。
3. **T3**：阿语 RTL 下外层为 `TextDirection.rtl`，4 处常驻纯技术 LTR 守卫严格为 `TextDirection.ltr` 且仅含纯技术标识。
4. **T4**：阿语 RTL × `lightStudio` & `highContrastLight` × `1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出、零弹窗。
5. **T5**：静态守卫验证 4 份目标源码用户可见非注释硬编码中文清零。
6. **T6**：静态守卫验证 Web-safe、商业红线、零 `runtimeType.toString()` 与 `ExplicitSourceCaptionCrop` 已关闭项诚实拒绝边界不退化，并与既有面板测试严格串行（`--concurrency=1`）全绿。

## 五、文档修改记录
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初版纯规划：锁定流式归档 / 预设缩略图网格 / 源字幕裁切诚实边界 / 皮肤切换器 4 面板 101 行中文 5 语种 + 阿语 RTL 方案、严格 7 文件零冲突边界、响应式双向热切与自定义名称保留约束、T1–T6 纯 RED → GREEN 验收计划；未改代码、未运行测试，待 4/4 审查 |
| R2 | 2027-01-01 | 齐 4/4 通过后按纯 RED → GREEN 完成实现：纯 RED（零 `lib/` 改动前）`M65_PURE_RED_EXIT_CODE=1`（`+2 -4`，真实 CJK/LTR/红线断言失败）；GREEN 新增 `workbench_archive_preset_crop_theme_4panels_i18n.dart` 并完成 `preset_thumbnail_preview_grid.dart`（保留公开 `const` 预设列表向后兼容 + 结构化错误状态双向热切）、`caption_source_range_crop_panel.dart`（保持已关闭项诚实拒绝边界与结构化状态热切）、`workbench_theme_switcher_panel.dart`（含 `skinMode`/`accentPreset` 全 5 语翻译与窄屏 `Wrap` 零溢出）非注释中文清零；`streaming_archive_panel.dart` 严格遵守既有 X33 T5 零新增 import 契约，将 `titleZh` 收拢入文件内 5 语 `_ArchivePanelI18n` 并补齐 `m65_streaming_archive_technical_ltr` 守卫（与其余 3 处常驻纯技术 LTR 守卫合计 4 处）；`flutter analyze --no-pub` 6 项 `No issues found!`，6 套件串行全绿（仅限云端 Linux 口径）。 |
