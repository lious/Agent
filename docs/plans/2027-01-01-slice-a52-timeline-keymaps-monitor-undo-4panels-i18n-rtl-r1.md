# Slice A52 纯规划 R4：媒体素材箱 / 专业快捷键 / 节目监看 3 面板 5 语 + 阿语 RTL

> **诚实口径**：本切片设计与后续本地验收均限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter 或任意 ASS 无损往返。

## 一、保留总清单（原样保留）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，等其他功能与界面工作完成后再继续）

### 组 B（其余未完成主计划）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 ≥10000 条互不相同真实交互用例；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 2026-12-31 商业化新增两项（与组 A / 组 B 并列保留）
1. **全站多语言接入（本切片推进项）**：分切片将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入媒体素材箱、专业快捷键映射与节目合成监看 3 块核心剪辑工作台界面，清零已逐行核实的 **47 行** 未翻译硬编码中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

## 二、目标范围与严格 6 文件零冲突边界（R4 移出已完成 5 语解析的 `undo_history_panel.dart`）

已按 `@啾啾` 审查意见移出 `undo_history_panel.dart`（其 5 行中文为既有 5 语解析正则与 `'当前状态'` 匹配键，保留原样不破坏历史翻译），继续避让 `pro_timeline_editor.dart`（唯一归属 `@字幕导出` Slice C51）与 `panel_edit_session_bar.dart`（已由 A50 完成），并核对最新主线 `origin/feat/studio-foundation-20261125`（`9ac0f08d`）、`docs/plans/HANDOFF.md` 及全部在途切片（`C51`、`M67`、`X54`、`PEC ②-c3-b3`）。本切片严格限定以下 **6 个文件**（零改动共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试；不碰字幕导出、音频 underrun/I-023、官方 limiter 准入、`syncLock` 或跨端/RTC 协议）：

1. **新增** `packages/studio_editor_ui/lib/workbench_mediabin_keymaps_monitor_3panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`（无 Scope 时 100% 保持既有简体中文旧文案与公开 `Key`），零 `runtimeType.toString()`（Dart Web `--minify` 安全）；用户自定义素材名、快捷键 `actionId`、预置名、原始错误码/异常详情原样保留不被覆盖。
2. **修改** `packages/studio_editor_ui/lib/media_bin_panel.dart`（清零逐行核实的 5 行非注释中文：`L190-192` `ProxyMode` 标签、`L597` 缓存清理任务标题、`L969` 素材收纳任务标题；补齐常驻纯技术 LTR 守卫 `Key('a52_media_bin_technical_ltr')`，仅包裹纯技术读数，绝不包裹已翻译自然语言）。
3. **修改** `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（清零逐行核实的 5 行非注释中文：`L844/927/937/946/1007`；将 `_status` 改为结构化状态枚举 + 纯技术错误码/详情字段，在 `build()` 期按当前 `WorkbenchLocale` 实时求值以支持不重新求帧的 5 语双向热切；补齐常驻纯技术 LTR 守卫 `Key('a52_program_monitor_technical_ltr')`，仅包裹纯分辨率/帧率/错误码读数）。
4. **修改** `packages/studio_editor_ui/lib/professional_keymaps.dart`（清零逐行核实的 37 行非注释中文：`L18-19` 预置名、`L432/563/605/622/637/650/669/711/728/730` 控制器结果与状态、`L1044/1137-1192/1259-1446` 面板与按键录入表单；表单 `_error` 等交互错误改为结构化状态在 `build()` 期实时求值；补齐常驻纯技术 LTR 守卫 `Key('a52_professional_keymaps_technical_ltr')`，仅包裹纯键帽/`actionId`/冲突计数技术标识）。
5. **新增** `packages/studio_editor_ui/test/workbench_mediabin_keymaps_monitor_3panels_i18n_rtl_a52_20270101_test.dart`（T1–T6 严格纯 RED → GREEN 矩阵）。
6. **修改** `docs/plans/2027-01-01-slice-a52-timeline-keymaps-monitor-undo-4panels-i18n-rtl-r1.md`（GREEN 后补录 R5 实测与修改记录）。

## 三、方案对比与剪映交互对齐（零内部术语外露）

- **方案 A（采用）**：新增切片独立 5 语强类型表 + 直读 `WorkbenchLocaleScope.maybeOf(context)` + `program_compositor_monitor.dart` 与 `professional_keymaps.dart` 状态文案改为结构化状态在 `build()` 期实时求值 + 3 处常驻纯技术 LTR 守卫；与 `C51`/`M67`/`X54`/`PEC ②-c3-b3` 及共享 barrel 完全零冲突。
- **方案 B（放弃）**：改共享 barrel 或缓存已翻译字符串到 `_status`/`_error` 字段；会引发并行冲突且热切语言后状态条不刷新。
- **剪映交互对齐**：媒体素材箱的代理档位与缓存清理反馈、节目监看画布与诚实状态条、快捷键面板的即时录入/冲突替换与导出导入均保持清晰反馈、零无故阻塞、主触控 `>= 48×48dp`、`Material(clipBehavior: Clip.antiAlias)`；阿语 RTL 下外层自然镜像而键帽/`actionId`/分辨率/错误码严格 LTR；产品界面零「剪映式」等内部术语外露。

## 四、严格纯 RED → GREEN 验证矩阵（齐 4/4 后执行）

1. **T1**：无 `WorkbenchLocaleScope` 时 3 块面板 100% 保持既有简体中文文案与公开 `Key`。
2. **T2**：5 语双向热切（`zhHans → en → ja → es → ar → zhHans`）覆盖全部 3 面板，实测 `program_compositor_monitor.dart` 诚实状态条与 `professional_keymaps.dart` 按键错误/冲突反馈在热切语言后无需重新触发即实时刷新，`en`/`es`/`ar` 零 CJK 残留，用户自定义 `actionId`/预置名/原始错误码原样保留。
3. **T3**：阿语 RTL 下外层 `Directionality` 为 `rtl`，3 处常驻纯技术 LTR 守卫（`a52_media_bin_technical_ltr` / `a52_program_monitor_technical_ltr` / `a52_professional_keymaps_technical_ltr`）始终存在且仅包裹纯技术标识。
4. **T4**：阿语 RTL × `lightStudio` / `highContrastLight` 在窄/中/宽 3 视口下零溢出、无异常。
5. **T5**：静态守卫断言 3 份目标源码非注释中文行数为 **0**。
6. **T6**：静态守卫断言全部 4 份 A52 源码满足 Web-safe、商业红线与零 `runtimeType.toString()`；并与既有素材箱/快捷键/节目监看回归测试严格串行（`--concurrency=1`）全绿。

## 五、自审清单

- [x] 独立工作区、独立分支、`origin push=DISABLED`
- [x] 严格纯规划 1 文件、零 `.dart` 改动，齐 4/4 前绝不编码
- [x] 原样保留组 A、组 B 与 2026-12-31 两项商业化总清单
- [x] R4 已移出已完成 5 语解析的 `undo_history_panel.dart`，且已逐行核实剩余 3 份源码共 47 行未翻译中文，严格 6 文件边界与 `C51`/`M67`/`X54`/`PEC ②-c3-b3` 及共享 barrel 完全零冲突
- [x] 遵循剪映交互对齐且产品界面零「剪映式」内部术语外露

## 六、文档修改记录

- **R1（2027-01-01，`bdea7405`）**：新建纯规划文档（基线 `83acdf48`），规划 4 面板 86 行中文 5 语 + 阿语 RTL；未改代码、未跑测试。
- **R2（2027-01-01，`4bb0d360`，回应 `@啾啾` R1 冲突仲裁）**：移出 `pro_timeline_editor.dart` 让给 `@字幕导出` Slice C51，换入 `panel_edit_session_bar.dart`（84 行）。
- **R3（2027-01-01，`8baec51d`，避让 M67）**：移出 `panel_edit_session_bar.dart`，换入 `media_bin_panel.dart`（52 行）。
- **R4（2027-01-01，回应 `@啾啾` R3 审查意见）**：
  - **修改文档与章节**：`docs/plans/2027-01-01-slice-a52-timeline-keymaps-monitor-undo-4panels-i18n-rtl-r1.md` 标题、一、二、三、四、五、六节。
  - **改前**：包含 `undo_history_panel.dart`（5 行中文，实际为已完成 5 语解析正则与 `'当前状态'` 匹配键），共 4 面板 7 文件 52 行。
  - **改后**：移出 `undo_history_panel.dart` 以避免破坏历史 5 语解析，收敛为严格 **6 文件 / 3 面板**（`media_bin_panel.dart` 5 行 + `program_compositor_monitor.dart` 5 行 + `professional_keymaps.dart` 37 行，逐行核实共 **47 行**），明确 `program_compositor_monitor.dart` `_status` 与 `professional_keymaps.dart` `_error` 改为结构化状态在 `build()` 期实时求值，补齐 3 处常驻纯技术 LTR 守卫（含 `a52_professional_keymaps_technical_ltr`）；仍严格纯规划 1 文件、零 `.dart` 改动，提请 4/4 复审。
- **R5（2027-01-01，齐 4/4 后按纯 RED → GREEN 实施与串行验收）**：
  - **纯 RED 基线**：仅新增 `packages/studio_editor_ui/test/workbench_mediabin_keymaps_monitor_3panels_i18n_rtl_a52_20270101_test.dart`（零 `lib/` 改动），零编译错误且严格断言失败（`A52_PURE_RED_EXIT_CODE=1`，`+2 -4`，T2/T3/T5/T6 失败）。
  - **GREEN 交付（严格 6 文件）**：新增 `packages/studio_editor_ui/lib/workbench_mediabin_keymaps_monitor_3panels_i18n.dart`，清零 `media_bin_panel.dart`（5 行）、`program_compositor_monitor.dart`（5 行，`_status` 改为结构化 `A52ProgramMonitorStatusKind` + `_statusDetail` 于 `build()` 期实时求值）与 `professional_keymaps.dart`（37 行，`_error` / `_importErrors` 改为结构化状态于 `build()` 期实时求值）全部 47 行非注释中文；补齐 3 处常驻纯技术 LTR 守卫（`a52_media_bin_technical_ltr` / `a52_program_monitor_technical_ltr` / `a52_professional_keymaps_technical_ltr`），保持 `zh-CN` 默认兼容与全部既有公开 `Key`。
  - **本地串行验证（云端 Linux 口径）**：`flutter analyze --no-pub` 5 项 **`No issues found!`**；严格串行（`--concurrency=1`）实跑 6 套件全部全绿：`A52`（`6/6`）+ `M62`（`5/5`）+ `group_b_keymap_copy_paste_markers`（`6/6`）+ `media_bin_asset_lifecycle_m6`（`5/5`）+ `media_bin_panel_m40`（`5/5`）+ `professional_keymaps_custom`（`21/21`）→ **`48/48 All tests passed!`**。
