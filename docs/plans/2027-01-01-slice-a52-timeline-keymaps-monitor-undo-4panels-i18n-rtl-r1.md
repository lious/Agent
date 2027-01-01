# Slice A52 纯规划 R3：媒体素材箱 / 专业快捷键 / 节目监看 / 撤销历史 4 面板 5 语 + 阿语 RTL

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
1. **全站多语言接入（本切片推进项）**：分切片将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入媒体素材箱、专业快捷键映射、节目合成监看与撤销历史面板 4 块核心剪辑工作台界面，清零 **52 行** 非注释硬编码中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

## 二、目标范围与严格 7 文件零冲突边界（R3 同步避让 `pro_timeline_editor.dart` 与 `panel_edit_session_bar.dart`）

已避让 `pro_timeline_editor.dart`（归 `@字幕导出` Slice C51 `5d8d00f9`）及 `panel_edit_session_bar.dart`（归 `@美术设计` Slice M67 `b7fc1b9c`），并核对最新主线 `origin/feat/studio-foundation-20261125`（`2d1fba8e`）、`docs/plans/HANDOFF.md` 及全部在途切片（`C51`、`M66`、`M67`、`X54`、`PEC ②-c3-b3`），本切片严格限定以下 **7 个文件**（零改动共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试；不碰字幕导出、音频 underrun/I-023、官方 limiter 准入、`syncLock` 或跨端/RTC 协议）：

1. **新增** `packages/studio_editor_ui/lib/workbench_mediabin_keymaps_monitor_undo_4panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`（无 Scope 时 100% 保持既有简体中文旧文案与公开 `Key`），零 `runtimeType.toString()`（Dart Web `--minify` 安全）；所有素材箱筛选/空态提示、快捷键反馈、监看读数与撤销/重做状态均在 `build()` 期实时求值，支持操作后不重按双向热切全 5 语；用户自定义素材名、快捷键 `actionId` 与未知自定义详情原样保留不被覆盖。
2. **修改** `packages/studio_editor_ui/lib/media_bin_panel.dart`（清零剩余 5 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('a52_media_bin_technical_ltr')`，仅包裹纯素材计数/编码分辨率或时长技术读数，绝不包裹已翻译自然语言）。
3. **修改** `packages/studio_editor_ui/lib/professional_keymaps.dart`（清零 37 行非注释中文 + 5 语快捷键名称/分类/重置反馈，保持 `actionId` 与键帽符号为纯技术标识）。
4. **修改** `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（清零剩余 5 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('a52_program_monitor_technical_ltr')`，仅包裹纯分辨率/帧率/时间码读数）。
5. **修改** `packages/studio_editor_ui/lib/undo_history_panel.dart`（清零剩余 5 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('a52_undo_history_technical_ltr')`，仅包裹纯步数/修订号技术读数）。
6. **新增** `packages/studio_editor_ui/test/workbench_mediabin_keymaps_monitor_undo_4panels_i18n_rtl_a52_20270101_test.dart`（T1–T6 严格纯 RED → GREEN 矩阵）。
7. **修改** `docs/plans/2027-01-01-slice-a52-timeline-keymaps-monitor-undo-4panels-i18n-rtl-r1.md`（GREEN 后补录 R4 实测与修改记录）。

## 三、方案对比与剪映交互对齐（零内部术语外露）

- **方案 A（采用）**：新增切片独立 5 语强类型表 + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 结构化状态 `build()` 期实时求值 + 3 处常驻纯技术 LTR 守卫；与 `C51`/`M66`/`M67`/`X54`/`PEC ②-c3-b3` 及共享 barrel 完全零冲突。
- **方案 B（放弃）**：改共享 barrel 或缓存已翻译字符串到状态字段；会引发并行冲突且热切语言后需重按按钮。
- **剪映交互对齐**：媒体素材箱的快速检索与拖入反馈、节目监看画布与时间码读数、快捷键重置内联反馈与撤销历史列表均保持即时反馈、零弹窗阻塞、主触控 `>= 48×48dp`、`Material(clipBehavior: Clip.antiAlias)`；阿语 RTL 下外层自然镜像而时间码/帧率/键帽/素材时长与修订计数严格 LTR；产品界面零「剪映式」等内部术语外露。

## 四、严格纯 RED → GREEN 验证矩阵（齐 4/4 后执行）

1. **T1**：无 `WorkbenchLocaleScope` 时 4 块面板 100% 保持既有简体中文文案与公开 `Key`。
2. **T2**：5 语双向热切（`zhHans → en → ja → es → ar → zhHans`）覆盖全部 4 面板与快捷键反馈不重按实时刷新，`en`/`es`/`ar` 零 CJK 残留，用户自定义素材名与 `actionId` 原样保留。
3. **T3**：阿语 RTL 下外层 `Directionality` 为 `rtl`，3 处常驻纯技术 LTR 守卫（`a52_media_bin_technical_ltr` / `a52_program_monitor_technical_ltr` / `a52_undo_history_technical_ltr`）始终存在且仅包裹纯技术标识。
4. **T4**：阿语 RTL × `lightStudio` / `highContrastLight` 在窄/中/宽 3 视口下零溢出、无异常。
5. **T5**：静态守卫断言 4 份目标源码非注释中文行数为 **0**。
6. **T6**：静态守卫断言全部 5 份 A52 源码满足 Web-safe、商业红线与零 `runtimeType.toString()`；并与既有素材箱/快捷键/监看/撤销历史回归测试严格串行（`--concurrency=1`）全绿。

## 五、自审清单

- [x] 独立工作区、独立分支、`origin push=DISABLED`
- [x] 严格纯规划 1 文件、零 `.dart` 改动，齐 4/4 前绝不编码
- [x] 原样保留组 A、组 B 与 2026-12-31 两项商业化总清单
- [x] R3 已同步避让 `pro_timeline_editor.dart`（C51）与 `panel_edit_session_bar.dart`（M67），换入未认领的 `media_bin_panel.dart`，严格 7 文件边界与全部在途切片及共享 barrel 完全零冲突
- [x] 遵循剪映交互对齐且产品界面零「剪映式」内部术语外露

## 六、文档修改记录

- **R1（2027-01-01，`bdea7405`）**：新建纯规划文档（基线 `83acdf48`），规划 `pro_timeline_editor.dart` / `professional_keymaps.dart` / `program_compositor_monitor.dart` / `undo_history_panel.dart` 4 面板 86 行中文 5 语 + 阿语 RTL；未改代码、未跑测试。
- **R2（2027-01-01，`4bb0d360`，回应 `@啾啾` R1 冲突仲裁）**：移出 `pro_timeline_editor.dart` 让给 `@字幕导出` Slice C51，换入 `panel_edit_session_bar.dart`（84 行）。
- **R3（2027-01-01，主动避让与 `@美术设计` Slice M67 `b7fc1b9c` 同分钟并发认领）**：
  - **修改文档与章节**：`docs/plans/2027-01-01-slice-a52-timeline-keymaps-monitor-undo-4panels-i18n-rtl-r1.md` 标题、一、二、三、四、五、六节。
  - **改前**：第 2 个目标文件为 `packages/studio_editor_ui/lib/panel_edit_session_bar.dart`（37 行，合计 84 行），对应文案表 `workbench_sessionbar_keymaps_monitor_undo_4panels_i18n.dart`、测试 `workbench_sessionbar_keymaps_monitor_undo_4panels_i18n_rtl_a52_20270101_test.dart` 与守卫 `a52_panel_session_bar_technical_ltr`。
  - **改后**：将 `panel_edit_session_bar.dart` 完整让给 `@美术设计` Slice M67（`b7fc1b9c`），换入未认领的 `packages/studio_editor_ui/lib/media_bin_panel.dart`（5 行，4 面板合计 52 行），同步更新文案表为 `workbench_mediabin_keymaps_monitor_undo_4panels_i18n.dart`、测试为 `workbench_mediabin_keymaps_monitor_undo_4panels_i18n_rtl_a52_20270101_test.dart` 与守卫 `a52_media_bin_technical_ltr`；仍严格纯规划 1 文件、零 `.dart` 改动，提请 4/4 复审。
