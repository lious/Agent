# Slice A51 纯规划 R1：后台任务管线 / 任务中心残留 / 草稿保存状态条 / 紧凑工作台抽屉 4 面板 5 语 + 阿语 RTL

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
1. **全站多语言接入（本切片推进项）**：分切片将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入后台任务管线、后台任务中心、草稿保存状态条与紧凑工作台抽屉 4 块工作台面板，清零 **135 行** 非注释硬编码中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

## 二、目标范围与严格 7 文件零冲突边界

已核对最新主线 `origin/feat/studio-foundation-20261125`（`3538b2f3`）、`docs/plans/HANDOFF.md` 及全部在途切片（`A50`、`M64`、`M65`、`C50`、`X53`、`PEC ②-c2-b`），本切片严格限定以下 **7 个文件**（零改动共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试；不碰字幕导出、音频 underrun/I-023、官方 limiter 准入、`syncLock` 或跨端/RTC 协议）：

1. **新增** `packages/studio_editor_ui/lib/workbench_task_pipeline_chrome_4panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时 100% 保持既有简体中文旧文案与全部公开 `Key`；零 `runtimeType.toString()`（Dart Web `--minify` 安全）；所有系统状态/等待原因/陈旧原因/操作反馈采用结构化状态并在 `build()` 期实时求值，支持交互后不重按双向热切全 5 语；用户自定义任务名、依赖任务 ID 与未知自定义详情原样保留不被覆盖。
2. **修改** `packages/studio_editor_ui/lib/background_task_pipeline_panel.dart`（清零 110 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('a51_task_pipeline_technical_ltr')`，仅包裹 DAG/资源锁/任务 ID 等纯技术读数，绝不包裹已翻译自然语言）。
3. **修改** `packages/studio_editor_ui/lib/background_task_center_panel.dart`（清零剩余 9 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('a51_task_center_technical_ltr')`，实现后台任务中心 100% 5 语收口）。
4. **修改** `packages/studio_editor_ui/lib/draft_save_status_pill.dart`（清零剩余 8 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('a51_draft_save_pill_technical_ltr')`）。
5. **修改** `packages/studio_editor_ui/lib/compact_workbench_drawer.dart`（清零剩余 8 行非注释中文 + 常驻纯技术 LTR 守卫 `Key('a51_compact_drawer_technical_ltr')`）。
6. **新增** `packages/studio_editor_ui/test/workbench_task_pipeline_chrome_4panels_i18n_rtl_a51_20270101_test.dart`（T1–T6 严格纯 RED → GREEN 矩阵）。
7. **修改** `docs/plans/2027-01-01-slice-a51-task-pipeline-chrome-4panels-i18n-rtl-r1.md`（GREEN 后补录 R2 实测与修改记录）。

## 三、方案对比与剪映交互对齐（零内部术语外露）

- **方案 A（采用）**：新增切片独立 5 语强类型表 + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 结构化状态 `build()` 期实时求值 + 4 处常驻纯技术 LTR 守卫；与全部在途并行切片及共享 barrel 零冲突。
- **方案 B（放弃）**：改共享 barrel 或在状态字段中缓存已翻译字符串；会导致并行冲突且切换语言后需重按按钮才刷新。
- **剪映交互对齐**：后台任务管线与队列进度、自动草稿静默保存条及紧凑端底部工具抽屉均保持内联即时展开与状态反馈、零弹窗阻塞、主触控 `>= 48×48dp`、`Material(clipBehavior: Clip.antiAlias)`；阿语 RTL 下外层自然镜像而纯技术标识严格 LTR；全部 5 语文案自然表达，产品界面零「剪映式」等内部术语外露。

## 四、严格纯 RED → GREEN 验证矩阵（齐 4/4 后执行）

1. **T1**：无 `WorkbenchLocaleScope` 时 4 块面板 100% 保持简体中文旧文案与全部公开 `Key`。
2. **T2**：5 语双向热切（`zhHans → en → ja → es → ar → zhHans`）覆盖全部 4 面板与任务管线交互后不重按实时刷新，`en`/`es`/`ar` 零 CJK 残留，用户自定义任务名/未知自定义原因原样保留。
3. **T3**：阿语 RTL 下外层 `Directionality` 为 `rtl`，4 处常驻纯技术 LTR 守卫（`a51_task_pipeline_technical_ltr` / `a51_task_center_technical_ltr` / `a51_draft_save_pill_technical_ltr` / `a51_compact_drawer_technical_ltr`）始终存在且保持 `ltr` 且仅包裹纯技术标识。
4. **T4**：阿语 RTL × `lightStudio` / `highContrastLight` 在窄/中/宽 3 视口下零溢出、无截断报错。
5. **T5**：静态守卫断言 4 份目标源码非注释中文行数为 **0**。
6. **T6**：静态守卫断言全部 5 份 A51 源码满足 Web-safe、商业红线与零 `runtimeType.toString()`；并与既有后台任务/草稿/紧凑抽屉回归测试严格串行（`--concurrency=1`）全绿。

## 五、自审清单

- [x] 基线为最新远端 `3538b2f3`，工作区独立、分支独立、`origin push=DISABLED`
- [x] 严格纯规划 1 文件、零 `.dart` 改动，齐 4/4 前绝不编码
- [x] 原样保留组 A、组 B 与 2026-12-31 两项商业化总清单
- [x] 严格 7 文件边界，与 `A50`/`M64`/`M65`/`C50`/`X53`/`PEC ②-c2-b` 及共享 barrel 零冲突
- [x] 遵循剪映交互对齐且产品界面零「剪映式」内部术语外露

## 六、文档修改记录

- **R1（2027-01-01）**：新建纯规划文档 `docs/plans/2027-01-01-slice-a51-task-pipeline-chrome-4panels-i18n-rtl-r1.md`（基线 `3538b2f3`），锁定后台任务管线 / 后台任务中心残留 / 草稿保存状态条 / 紧凑工作台抽屉 4 面板 135 行非注释中文 5 语 + 阿语 RTL 的严格 7 文件范围、方案对比、剪映交互对齐与 T1–T6 纯 RED → GREEN 矩阵；未改代码、未跑测试，提请 4/4 审查。
- **R2（2027-01-01）**：按齐 4/4 规划完成严格纯 RED → GREEN 实现 — （1）纯 RED（零 `lib/` 改动前）：`A51_PURE_RED_EXIT_CODE=1`（`+2 -4`，零编译错误，真实 T2/T3/T5/T6 断言失败）；（2）新增 `packages/studio_editor_ui/lib/workbench_task_pipeline_chrome_4panels_i18n.dart`（直读 `WorkbenchLocaleScope.maybeOf(context)`、零 `runtimeType.toString()`、Web-safe），经 `background_task_center_panel.dart` 定向 `export ... show A51TaskPipelineStrings` 保持 `background_task_pipeline_panel.dart` 原 5 条 import 与 B5 T5 契约零破坏；（3）4 份目标源码（`background_task_pipeline_panel.dart`、`background_task_center_panel.dart`、`draft_save_status_pill.dart`、`compact_workbench_drawer.dart`）非注释中文清零，补齐 4 处常驻纯技术 LTR 守卫（`a51_task_pipeline_technical_ltr` / `a51_task_center_technical_ltr` / `a51_draft_save_pill_technical_ltr` / `a51_compact_drawer_technical_ltr`）；（4）GREEN 实测：`flutter analyze --no-pub` 6 项 `No issues found!`；8 套件严格串行（`--concurrency=1`：`a51` `6/6`、`b5` `5/5`、`m3` `6/6`、`m37` `5/5`、`m63` `8/8`、`x1` `4/4`、`a45` `6/6`、`m62` `5/5`）→ `45/45 All tests passed!` — 提请 4/4 代码独立只读复测。
- **R3（2027-01-01）**：响应 `@啾啾` R2 复测全部 5 项意见，均在已批 7 文件边界内修正 — （1）`background_task_center_panel.dart` 接入 `A51TaskPipelineStrings(locale).localizeDynamicText(item.reasonZh!, fallbackKind: 'reason')`，消除非中文下任务失败/失效/暂停原因残留中文；（2）`workbench_task_pipeline_chrome_4panels_i18n.dart` 补全 `task_center_view_model.dart` 与 `SchedulerThrottleReason` 全部系统原因映射（导出脏区重排/导出失败/智能缓存命中/闭环后缀「；请返回原功能重新触发」/全量暂停与节流原因/「等待依赖失败：…」及依赖类型与资源槽位名称翻译），未知自定义文案保持原样；（3）`draft_save_status_pill.dart` 接入 `A51DraftSavePillStrings.localizeDetailOrNotice` 翻译桌面端全部系统保存详情与跨端迁移提示，保留未知自定义文本；（4）收窄 `a45-draft-pill-technical-ltr` 仅包裹纯数字时钟 `HH:MM:SS`（已翻译前缀移出 LTR），并移除 `background_task_center_panel.dart` 不确定进度自然语言文案的强制 LTR；（5）`A51DraftSavePillStrings.stateForText` 恢复精确原中文分类语义，移除宽泛英文 `error` 子串匹配以免误伤含 `error.mp4` 的文件名；（6）新增 T7 覆盖上述全部 5 项阻塞。实测：`flutter analyze --no-pub` 6 项 `No issues found!`；8 套件严格串行（`--concurrency=1`：`a51` `7/7`、`b5` `5/5`、`m3` `6/6`、`m37` `5/5`、`m63` `8/8`、`x1` `4/4`、`a45` `6/6`、`m62` `5/5`）→ `46/46 All tests passed!` — 重提 4/4 代码独立只读复测。
