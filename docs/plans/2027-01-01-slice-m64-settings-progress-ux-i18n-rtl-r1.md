# Slice M64 纯规划 R1：设置能力中心 / 任务进度徽章 / 平台体验面板 3 块工作台核心界面 5 语种 + 阿语 RTL

> **诚实口径**：本切片设计与后续本地验收均限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭或默认导出启用 limiter。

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
1. **全站多语言接入（本切片推进项）**：分切片将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入设置中心、任务进度条与平台体验等工作台核心界面，消除硬编码中文文案。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化（已随 M47–M62 完成全包活跃源码 100% 清零）。

## 二、目标文件与严格 6 文件零冲突边界

本切片严格限定以下 **6 个文件**（与 `A48`/`A49`/`C49`/`X52`/`M63`/`PEC ②-c2-a`/`PEC ②-c3-b` 及共享 barrel `studio_editor_ui.dart` 零冲突，不改跨端协议、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试）：
1. **新增** `packages/studio_editor_ui/lib/workbench_settings_progress_ux_3panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时 100% 保持既有简体中文旧文案与公开 `Key`，零 `runtimeType.toString()`（Dart Web `--minify` 安全）。
2. **修改** `packages/studio_editor_ui/lib/settings_capability_center.dart`（清零 80 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('m64_settings_capability_technical_ltr')`，仅包裹纯技术标识，不夹带本地化说明）。
3. **修改** `packages/studio_editor_ui/lib/workbench_task_progress_badge.dart`（清零 85 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('m64_task_progress_technical_ltr')`，仅包裹纯数字/百分比进度标识）。
4. **修改** `packages/studio_editor_ui/lib/studio_platform_ux.dart`（清零 43 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('m64_platform_ux_technical_ltr')`，仅包裹纯平台/快捷键技术标识）。
5. **新增** `packages/studio_editor_ui/test/workbench_settings_progress_ux_3panels_i18n_rtl_m64_20270101_test.dart`（T1–T6 纯 RED → GREEN 守卫）。
6. **修改** `docs/plans/2027-01-01-slice-m64-settings-progress-ux-i18n-rtl-r1.md`（GREEN 后补录 R2 实测与修改记录）。

## 三、方案对比与剪映交互对齐（零内部术语外露）
- **采用方案 A**：独立强类型 5 语表 + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 3 处常驻纯技术 LTR 守卫；放弃修改共享 `studio_i18n_a11y` barrel 的方案 B，确保与并行切片零冲突。
- **剪映交互对齐**：设置能力中心、顶部任务进度胶囊与平台体验条均保持内联展开与即时反馈，零弹窗阻塞、可点控件 `>= 48×48dp`、`Material(clipBehavior: Clip.antiAlias)`；阿语 RTL 下外层布局自然镜像而纯技术标识/进度数值严格保持 LTR；全部 5 语文案自然表达，零「剪映式」等内部术语外露。

## 四、TDD 纯 RED → GREEN 验收计划（T1–T6）
1. **T1**：无 `WorkbenchLocaleScope` 时 3 块界面 100% 保持简体中文旧文案与全部公开 `Key`。
2. **T2**：逐一切换 `zhHans`/`en`/`ja`/`es`/`ar`，显式断言 3 块界面文案同步更新，且 `en`/`es`/`ar` 零汉字残留。
3. **T3**：阿语 RTL 下外层为 `TextDirection.rtl`，3 处常驻纯技术 LTR 守卫严格为 `TextDirection.ltr` 且仅含纯技术标识。
4. **T4**：阿语 RTL × `lightStudio` & `highContrastLight` × `1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出、零弹窗。
5. **T5**：静态守卫验证 3 份目标源码用户可见非注释硬编码中文清零。
6. **T6**：静态守卫验证 Web-safe、商业红线与零 `runtimeType.toString()`，并与既有设置/进度/平台测试严格串行（`--concurrency=1`）全绿。

## 五、文档修改记录
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初版纯规划：锁定设置能力中心 / 任务进度徽章 / 平台体验面板 3 块界面 208 行中文 5 语种 + 阿语 RTL 方案、严格 6 文件零冲突边界与 T1–T6 纯 RED → GREEN 验收计划；未改代码、未运行测试，待 4/4 审查 |
| R2 | 2027-01-01 | 按纯 RED（`M64_PURE_RED_EXIT_CODE=1`，`+3 -3`，零编译错误）→ GREEN 完成实现：新增 `workbench_settings_progress_ux_3panels_i18n.dart` 收口 3 份目标源码全部 208 行中文与 5 语表，补齐 3 处常驻纯技术 LTR 守卫（`m64_settings_capability_technical_ltr`、`m64_task_progress_technical_ltr`、`m64_platform_ux_technical_ltr`）与 `StudioPlatformUxSummaryStrip`；`flutter analyze --no-pub` 5 项零问题，5 套件串行 `25/25 All tests passed!`（`m64` `6/6`、`windows_web_platform_ux` `3/3`、`m56` `5/5`、`m62` `5/5`、`m3` `6/6`）。 |
| R3 | 2027-01-01 | 修复 `@啾啾` R2 独立复测发现的 1 项阻塞 + 1 项顺手改进：（1）在 `workbench_settings_progress_ux_3panels_i18n.dart` 新增 `M64SettingsCapabilityStrings.localizeBackendCapabilityNote` 覆盖 `FfmpegRenderExecutor`、`LocalWhisperAsrTranscriber`、`LocalProcessCaptionTranslator` 与 `WebRenderExecutor` 全部 5 分支的 5 语翻译并接入 `settings_capability_center.dart` `_settingsExternalText`；（2）将 `workbench_task_progress_badge.dart` 中 `WorkbenchTaskProgressList` 的操作反馈改为结构化 `_actionErrorCode`/`_actionOkKey` 在 `build()` 期实时求值支持不重按双向热切；（3）新增 T7 真实渲染 `SettingsCapabilityCenter` 并验证全部 4 类后端说明在 `en`/`es`/`ar` 下零 CJK 残留；`flutter analyze --no-pub` 5 项零问题，5 套件串行 `26/26 All tests passed!`。 |
