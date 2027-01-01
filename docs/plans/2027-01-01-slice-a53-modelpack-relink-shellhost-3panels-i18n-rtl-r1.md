# Slice A53 纯规划 R2：离线素材重链 / 跨端工程交接面板 2 面板 5 语 + 阿语 RTL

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
1. **全站多语言接入（本切片推进项）**：分切片将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入离线素材重链与跨端工程交接面板剩余未翻译文案，清零已逐行核实的 **10 行** 非注释硬编码中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

## 二、目标范围与严格 5 文件零冲突边界（R2 主动避让 `model_pack_manager.dart` 与 `shell_panel_host.dart` 给 M68）

为避免并行阻塞，已主动将 `model_pack_manager.dart` 与 `shell_panel_host.dart` 完整让给 `@美术设计` **Slice M68（`ba46a97e`）**，并核对最新主线 `origin/feat/studio-foundation-20261125`（`69dc1e4a`）、`docs/plans/HANDOFF.md` 及全部在途切片（`A52`、`C51`、`M67`、`M68`、`X55`、`PEC ②-c3-b3`、`PEC ②-c2-b2`）。本切片严格限定以下 **5 个文件**（零改动共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试；不碰字幕导出、音频 underrun/I-023、官方 limiter 准入、`syncLock` 或跨端/RTC 协议语义）：

1. **新增** `packages/studio_editor_ui/lib/workbench_relink_handoff_2panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`（无 Scope 时 100% 保持既有简体中文旧文案与公开 `Key`），零 `runtimeType.toString()`（Dart Web `--minify` 安全）；面板步骤标签与后台任务标题按当前语种实时求值，原始路径/错误码原样保留。
2. **修改** `packages/studio_editor_ui/lib/offline_media_relink_panel.dart`（清零逐行核实的 3 行非注释中文：`L587` 重新链接素材、`L703` 替换素材、`L822` 批量同目录重链；补齐常驻纯技术 LTR 守卫 `Key('a53_offline_relink_technical_ltr')`，仅包裹纯离线/总数计数，绝不包裹自然语言）。
3. **修改** `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`（清零逐行核实的 7 行非注释中文：步骤标签 `1. 同会话算力` / `2. 路径与重连` / `3. 归档与校验` 及对应界面标题/提示；补齐常驻纯技术 LTR 守卫 `Key('a53_handoff_panel_technical_ltr')`，仅包裹纯步骤编号/模式技术标识；保持 `directRtc=false` 诚实边界不动）。
4. **新增** `packages/studio_editor_ui/test/workbench_relink_handoff_2panels_i18n_rtl_a53_20270101_test.dart`（T1–T6 严格纯 RED → GREEN 矩阵）。
5. **修改** `docs/plans/2027-01-01-slice-a53-modelpack-relink-shellhost-3panels-i18n-rtl-r1.md`（GREEN 后补录 R3 实测与修改记录）。

## 三、方案对比与剪映交互对齐（零内部术语外露）

- **方案 A（采用）**：新增切片独立 5 语强类型表 + 直读 `WorkbenchLocaleScope.maybeOf(context)` + `build()` 期实时求值 + 2 处常驻纯技术 LTR 守卫；与 `M68`/`C51`/`X55`/`PEC` 及共享 barrel 完全零冲突。
- **方案 B（放弃）**：改共享 barrel 或缓存已翻译枚举字符串；会引发并行冲突且热切语言后残留旧语种。
- **剪映交互对齐**：离线重链状态条与 3 步工程交接导航保持即时反馈、零弹窗阻塞、主触控 `>= 48×48dp`、`Material(clipBehavior: Clip.antiAlias)`；阿语 RTL 下外层自然镜像而技术计数与步骤 ID 严格 LTR；产品界面零「剪映式」内部术语外露。

## 四、严格纯 RED → GREEN 验证矩阵（齐 4/4 后执行）

1. **T1**：无 `WorkbenchLocaleScope` 时 2 块面板 100% 保持既有简体中文文案与公开 `Key`。
2. **T2**：5 语双向热切（`zhHans → en → ja → es → ar → zhHans`）覆盖全部 2 面板，`en`/`es`/`ar` 零 CJK 残留，原始路径与错误码原样保留。
3. **T3**：阿语 RTL 下外层 `Directionality` 为 `rtl`，2 处常驻纯技术 LTR 守卫（`a53_offline_relink_technical_ltr` / `a53_handoff_panel_technical_ltr`）始终存在且仅包裹纯技术标识。
4. **T4**：阿语 RTL × `lightStudio` / `highContrastLight` 在窄/中/宽 3 视口下零溢出、无异常。
5. **T5**：静态守卫断言 2 份目标源码非注释中文行数为 **0**。
6. **T6**：静态守卫断言全部 3 份 A53 源码满足 Web-safe、商业红线与零 `runtimeType.toString()`；并与既有回归套件严格串行（`--concurrency=1`）全绿。

## 五、自审清单

- [x] 基线为最新远端 `69dc1e4a`，工作区独立、分支独立、`origin push=DISABLED`
- [x] 严格纯规划 1 文件、零 `.dart` 改动，齐 4/4 前绝不编码
- [x] 原样保留组 A、组 B 与 2026-12-31 两项商业化总清单
- [x] R2 已主动避让 `model_pack_manager.dart` 与 `shell_panel_host.dart` 给 M68，严格 5 文件边界与全部在途切片及共享 barrel 完全零冲突
- [x] 遵循剪映交互对齐且产品界面零「剪映式」内部术语外露

## 六、文档修改记录

- **R1（2027-01-01，`c3629c59`）**：新建纯规划文档（基线 `69dc1e4a`），规划 `model_pack_manager.dart` / `offline_media_relink_panel.dart` / `shell_panel_host.dart` 3 面板 12 行中文 5 语 + 阿语 RTL；未改代码、未跑测试。
- **R2（2027-01-01，主动避让与 `@美术设计` Slice M68 `ba46a97e` 并发重叠）**：
  - **修改文档与章节**：`docs/plans/2027-01-01-slice-a53-modelpack-relink-shellhost-3panels-i18n-rtl-r1.md` 标题、一、二、三、四、五、六节。
  - **改前**：认领 `model_pack_manager.dart`（7 行）、`offline_media_relink_panel.dart`（3 行）、`shell_panel_host.dart`（2 行）共 3 面板 6 文件 12 行。
  - **改后**：将 `model_pack_manager.dart` 与 `shell_panel_host.dart` 完整让给 `@美术设计` Slice M68（`ba46a97e`），保留 `offline_media_relink_panel.dart`（3 行）并换入未认领的 `cross_device_project_handoff_panel.dart`（7 行），收敛为严格 **5 文件 / 2 面板 10 行**，仍严格纯规划 1 文件、零 `.dart` 改动，提请 4/4 复审。
- **R3（2027-01-01，纯 RED → GREEN 代码实现与回归实测）**：
  - **纯 RED 基线**：零 `lib/` 改动下 `test/workbench_relink_handoff_2panels_i18n_rtl_a53_20270101_test.dart` 仅引用既有公开符号，干净编译、运行时断言失败（`+3 -3`，`A53_PURE_RED_EXIT_CODE=1`）。
  - **GREEN 实现**：新增 `workbench_relink_handoff_2panels_i18n.dart`，清零 `offline_media_relink_panel.dart`（3 行）与 `cross_device_project_handoff_panel.dart`（7 行）共 10 行非注释中文，通过窄化 re-export 保持 `cross_device_project_handoff_panel.dart` 既有 10 条 import 约束（兼容 X34 T5）与零多余 import；补齐 2 处常驻纯技术 LTR 守卫（`a53_offline_relink_technical_ltr` / `a53_handoff_panel_technical_ltr`，后者原样保留 `directRtcAvailable == false` / `sixPlatformVerified == false` / `previewExportConsistent == false`）。
  - **静态分析与串行实测（`--concurrency=1`）**：`flutter analyze --no-pub` 4 项 `No issues found!`；串行 5 套件 **`27/27 All tests passed!`**（`A53 6/6` + `X43 6/6` + `C48 5/5` + `X35 5/5` + `X34 5/5`）。
- **R4（2027-01-01，回应 `@啾啾` R3 审查 2 项意见，范围由 5 文件扩至 6 文件，零冲突）**：
  - **修改文档与章节**：本规划文档第六节（记录扩入 `packages/studio_editor_ui/lib/background_task_center_panel.dart` 共 6 文件）。
  - **改前**：4 类后台任务标题仅通过 `metadata['titleZh']` 传入且 `BackgroundTaskCenterPanel` 未翻译，`CrossDeviceProjectHandoffPanel.honestyLocks` 为 getter，T2 未渲染真实后台任务中心。
  - **改后**：
    1. 扩入 `packages/studio_editor_ui/lib/background_task_center_panel.dart`（与 `M68`/`C52`/`PEC` 零重叠），在 `_localizeItemTitle()` 中接入 `WorkbenchRelinkHandoffI18n.localizeJobTitleZh()`，使全部 4 类后台任务标题（`重新链接素材`/`替换素材`/`批量同目录重链`/`收纳解包归档到工程目录` 及其 `· targetLabel` 组合）在真实 `BackgroundTaskCenterPanel` UI 中随 5 语实时热切；T2 入队全部 4 类任务并渲染 `BackgroundTaskCenterPanel` 逐语种断言真实渲染译文。
    2. `WorkbenchRelinkHandoffI18n.honestyLocksZh` 改为 `static const List<String>`，`CrossDeviceProjectHandoffPanel.honestyLocks` 恢复为 `static const List<String>`，完全保持公开接口兼容且源码仍为 0 非注释中文。
  - **静态分析与串行实测（`--concurrency=1`）**：`flutter analyze --no-pub` 5 项 `No issues found!`；串行 6 套件 **`34/34 All tests passed!`**（`A53 6/6` + `X43 6/6` + `C48 5/5` + `X35 5/5` + `X34 5/5` + `A51 7/7`）。
