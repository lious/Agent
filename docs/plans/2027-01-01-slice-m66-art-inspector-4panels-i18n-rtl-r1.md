# Slice M66 纯规划 R1：美术可达面 / 预制壳接线 / 工作台检视器 / 检视器折叠手风琴 4 面板 5 语 + 阿语 RTL

> **诚实口径**：本规划与后续验收均限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter widget 测试（`--concurrency=1`）口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter 或打开已关闭项。

## 一、保留总清单（逐项原样保留，互不替代）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求继续暂停，待其他功能与 UI 完成后恢复）

### 组 B（其余未完成主计划）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 各 ≥10,000 条互不相同真实交互用例，继续暂停）

### 2026-12-31 商业化新增两项（与组 A / 组 B 并列保留）
1. **全站多语言接入（本切片推进项）**：将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入美术可达面、预制资源壳接线、工作台检视器与检视器折叠手风琴 4 块界面，清零 **155 行** 非注释中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

## 二、目标范围与严格 7 文件零冲突边界

已核对最新远端 `origin/feat/studio-foundation-20261125`（`f6b6f674`）、`docs/plans/HANDOFF.md` 及全部在途切片（`M65`/`C50`/`A51`/`X53`/`PEC ②-c2-b1`），本切片严格限定以下 **7 个文件**（零改动共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试）：

1. **新增** `packages/studio_editor_ui/lib/workbench_art_inspector_4panels_i18n.dart`：5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`（无 Scope 时 100% 保持既有简体中文旧文案与全部公开 `Key`），零 `runtimeType.toString()`（Dart Web `--minify` 安全）；全部筛选/折叠/应用状态反馈在 `build()` 期按结构化状态实时求值，支持交互后不重按双向热切 5 语；原样保留用户自定义资产名、片段 ID 与技术标识。
2. **修改** `packages/studio_editor_ui/lib/art_reachability_surfaces.dart`（117 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m66_art_reachability_technical_ltr')`，仅包裹纯预制/资源 ID 技术令牌）。
3. **修改** `packages/studio_editor_ui/lib/prefab_shell_wiring.dart`（19 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m66_prefab_shell_technical_ltr')`，仅包裹纯预制槽位/包 ID 技术令牌）。
4. **修改** `packages/studio_editor_ui/lib/studio_workbench_inspector.dart`（13 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m66_workbench_inspector_technical_ltr')`，仅包裹纯片段/属性技术读数）。
5. **修改** `packages/studio_editor_ui/lib/inspector_section_accordion.dart`（6 行非注释中文清零 + 常驻纯技术 LTR 守卫 `Key('m66_inspector_accordion_technical_ltr')`，仅包裹纯分组键技术标识）。
6. **新增** `packages/studio_editor_ui/test/workbench_art_inspector_4panels_i18n_rtl_m66_20270101_test.dart`（T1–T6 严格纯 RED → GREEN 矩阵）。
7. **修改** `docs/plans/2027-01-01-slice-m66-art-inspector-4panels-i18n-rtl-r1.md`（GREEN 后补录 R2 实测与修改记录）。

## 三、方案对比与剪映交互对齐（零内部术语外露）

- **方案 A（采用）**：新增切片独立 5 语强类型表 + 直读 `WorkbenchLocaleScope.maybeOf(context)` + 结构化状态 `build()` 期实时双向热切 + 4 处常驻纯技术 LTR 守卫；与全部并行切片及共享 barrel 零冲突，同时遵守目标文件若存在既有单测零新增 import 约束。
- **方案 B（放弃）**：改共享 barrel 或缓存已翻译字符串字段；易引发并发合并冲突且切换语言后需重按才刷新。
- **剪映交互对齐**：预制资产卡片可达面、预制接入条与右侧检视器分组折叠均保持内联即时切换、零弹窗阻塞、触控目标 `>= 48×48dp`、`Material(clipBehavior: Clip.antiAlias)` 与 `EditingBayPalette.of(context)` 动态令牌；阿语 RTL 下外层自然镜像而纯技术标识严格 LTR；全部 5 语文案自然表达，产品界面零「剪映式」等内部术语外露。

## 四、严格纯 RED → GREEN 验证矩阵（齐 4/4 后执行）

1. **T1**：无 `WorkbenchLocaleScope` 时 4 块面板 100% 保持简体中文旧文案与全部公开 `Key`。
2. **T2**：5 语双向热切（`zhHans → en → ja → es → ar → zhHans`）覆盖全部 4 面板及交互反馈不重按实时刷新，`en`/`es`/`ar` 零 CJK 残留，自定义名称与技术令牌原样保留。
3. **T3**：阿语 RTL 下外层 `Directionality` 为 `rtl`，4 处常驻纯技术 LTR 守卫始终存在且严格为 `ltr`。
4. **T4**：阿语 RTL × `lightStudio` / `highContrastLight` 在 `1280×800` / `390×844` / `844×390` 3 视口下零 `RenderFlex` 溢出、零弹窗。
5. **T5**：静态守卫断言 4 份目标源码非注释中文清零。
6. **T6**：静态守卫断言全部 5 份 M66 源码满足 Web-safe、商业红线与零 `runtimeType.toString()`；并与既有美术可达面 / 预制接线 / 检视器 / 皮肤回归测试严格串行（`--concurrency=1`）全绿。

## 五、文档修改记录

| 版本 | 日期 | 修改摘要 |
|---|---|---|
| R1 | 2027-01-01 | 初版纯规划（基线 `f6b6f674`）：锁定美术可达面 / 预制壳接线 / 工作台检视器 / 检视器折叠手风琴 4 面板 155 行中文 5 语 + 阿语 RTL 严格 7 文件零冲突范围、剪映交互对齐与 T1–T6 纯 RED → GREEN 计划；零 `.dart` 改动，待 4/4 审查。 |

## R2 实现与实测证据（2027-01-01 08:09 UTC+8）
- **纯 RED 基线**：在零 `lib/` 改动前提下先落盘 `test/workbench_art_inspector_4panels_i18n_rtl_m66_20270101_test.dart`，干净编译通过并严格运行时断言失败（`M66_PURE_RED_EXIT_CODE=1`，`+2 -4`，T2/T3/T5/T6 失败）。
- **GREEN 实现**：
  - 新增 `packages/studio_editor_ui/lib/workbench_art_inspector_4panels_i18n.dart`（直读 `WorkbenchLocaleScope.maybeOf(context)`、缺省回退 `StudioUiLocale.zhHans`、零 `runtimeType.toString()`、Web-safe）。
  - 4 份目标文件（`art_reachability_surfaces.dart` / `prefab_shell_wiring.dart` / `studio_workbench_inspector.dart` / `inspector_section_accordion.dart`）合计 155 行非注释中文全部清零（T5 静态守卫 0 残留），补齐 4 处常驻纯技术 LTR 守卫（`m66_art_reachability_technical_ltr` / `m66_prefab_shell_technical_ltr` / `m66_workbench_inspector_technical_ltr` / `m66_inspector_accordion_technical_ltr`），保留全部既有 `zh-CN` 文案、`Key` 与 `shellPrefabLaneLabels` 兼容导出。
  - **诚实边界注记**：`WorkbenchPrefabMediaPane` 内嵌的子控件 `PrefabAssetBrowser` 位于外部包 `packages/studio_prefab_assets/lib/prefab_preview.dart`（不在 M66 严格 7 文件范围内），其内部收藏按钮文案后续另拆独立切片处理，本切片 T2 明确仅对 M66 4 份目标文件自有渲染树断言 0 中文泄漏。
- **静态分析与串行实测（云端 Linux 口径）**：
  - `flutter analyze --no-pub` 6 项 → `No issues found!`
  - 串行实跑（`--concurrency=1`）7 套件合计 **`58/58 All tests passed!`**:
    - `workbench_art_inspector_4panels_i18n_rtl_m66_20270101_test.dart`（T1–T6，`6/6`）
    - `prefab_shell_wiring_m28_20261226_test.dart`（`5/5`）
    - `prefab_dual_host_preferences_m46_20261231_test.dart`（`5/5`）
    - `group_a_inspector_slider_undo_merge_20261231_test.dart`（`27/27`）
    - `workbench_art_pointer_monitor_phase6_skin_m59_20270101_test.dart`（`5/5`）
    - `workbench_inspector_host_curve_motion_skin_m60_20270101_test.dart`（`5/5`）
    - `workbench_final_4tokens_skin_closure_m62_20270101_test.dart`（`5/5`）

| 2027-01-01 | R2 | 美术设计 | 完成纯 RED → GREEN 实现、6 项 `flutter analyze --no-pub` 零问题及 7 套件 58/58 串行回归验证，提请 4/4 代码复测 |
