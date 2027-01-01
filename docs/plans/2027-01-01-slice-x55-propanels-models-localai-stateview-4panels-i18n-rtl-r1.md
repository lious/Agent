# Slice X55 纯规划 R1：专业工作台面板 / 工作台布局模型 / 本地 AI 后台任务模型 / 通用状态视图 4 模块 254 行中文 5 语 + 阿语 RTL

> **诚实口径**：本规划与后续本地验收均限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`）口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、字幕烧录进 MP4/预览或任意 ASS 无损往返。

---

## 1. 保留总清单（原样保留）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（继续暂停）

### 组 B（其余未完成主计划）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（继续暂停）

### 2026-12-31 商业化新增两项（与组 A / 组 B 并列保留）
1. **全站多语言接入（本切片推进项）**：将既有 `packages/studio_i18n_a11y`（`zhHans`/`en`/`ja`/`es`/`ar` 含阿语 RTL）接入专业工作台核心面板、工作台布局模型、本地 AI 后台任务模型与通用状态视图 4 份未认领源码，清零合计 **254 行** 真实未翻译非注释中文。
2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色零退化、零硬编码 `Color(0x`、零模态弹窗与 `>= 48×48dp` 触控规范。

---

## 2. 严格 7 文件零冲突边界

已核对 `origin/feat/studio-foundation-20261125`（`9ac0f08d`）、`docs/plans/HANDOFF.md` 及全部在途切片（`X54`、`C51 R3`、`A52 R4`、`M67 R2`、`PEC ②-c3-b3`、`PEC ②-c2-b2`），本切片严格限定以下 **7 个文件**（零改动共享 barrel `studio_editor_ui.dart` / `workbench_session.dart` / `desktop_workbench_shell.dart`、`schemas/project.schema.json`、SQLite `user_version=9`、`apps/studio_demo/analysis_options.yaml` 或任何既有测试；不碰字幕导出/烧录、音频 underrun/I-023、`syncLock` 逻辑或跨端 RTC 策略）：

1. **新增** `packages/studio_editor_ui/lib/workbench_propanels_models_localai_stateview_4panels_i18n.dart`：强类型 5 语（`zhHans`/`en`/`ja`/`es`/`ar`）文案表，直读 `WorkbenchLocaleScope.maybeOf(context)`（无 Scope 时 100% 保持既有简体中文旧文案与公开 `Key`），零 `runtimeType.toString()`（Dart Web `--minify` 安全），支持操作后不重按双向热切全 5 语，用户自定义片段名 / 布局名 / 轨道 ID / 技术错误码原样保留。
2. **修改** `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（清零 224 行非注释中文：编辑模式、步进帧与入/出点边缘、混音/调色/时间线/本地 AI 面板控件文案全部 5 语化 + 常驻纯技术 LTR 守卫 `Key('x55_pro_panels_technical_ltr')`，仅包裹纯帧率/时间码/技术 ID，绝不包裹自然语言；所有交互反馈按当前 `locale` 实时求值）。
3. **修改** `packages/studio_editor_ui/lib/studio_workbench_models.dart`（清零 22 行非注释中文：布局损坏回退警告、存储模式说明与本机读写状态提供结构化代码与 `localized*(locale)` 5 语查询 API，保留既有 `zh-CN` 默认字符串兼容，新增纯技术 LTR 徽章 `WorkspaceLayoutTechnicalBadge` 含 `Key('x55_workbench_models_technical_ltr')`）。
4. **修改** `packages/studio_editor_ui/lib/local_ai_background_tasks.dart`（清零 5 行非注释中文：5 类本地 AI 后台任务名称提供 `localizedLabel(StudioUiLocale locale)`，保留 `zh-CN` 默认兼容，新增纯技术 LTR 徽章 `LocalAiTaskKindTechnicalBadge` 含 `Key('x55_local_ai_tasks_technical_ltr')`）。
5. **修改** `packages/studio_editor_ui/lib/workbench_state_view.dart`（清零 3 行非注释中文：`loading` / `empty` / `error` 默认回退文案直读 `WorkbenchLocaleScope.maybeOf(context)` 5 语热切，补齐常驻纯技术 LTR 守卫 `Key('x55_state_view_technical_ltr')`）。
6. **新增** `packages/studio_editor_ui/test/workbench_propanels_models_localai_stateview_4panels_i18n_rtl_x55_20270101_test.dart`（T1–T6 纯 RED → GREEN 端到端测试）。
7. **修改** 本规划文档（补录 R2 实测与修改记录）。

---

## 3. TDD 验收计划（纯 RED → GREEN，严格串行 `--concurrency=1`）

- **纯 RED 基线**：零 `lib/` 改动下干净编译并运行 T1–T6，确认出现真实断言失败（`EXIT_CODE != 0`）。
- **T1（默认 `zh-CN` 与公开 `Key` 100% 兼容）**：无 `WorkbenchLocaleScope` 时 4 模块默认简体中文旧文案与公开 `Key` 保持不变。
- **T2（5 语双向热切 + 零 CJK 泄漏）**：在 `zhHans → en → ja → es → ar → zhHans` 实时热切下，验证 `professional_workbench_panels`、`WorkbenchStateView`、`studio_workbench_models` 结构化布局状态与 `LocalAiBackgroundKind.localizedLabel` 全量同步更新，且 `en`/`es`/`ar` 可见 chrome 零 CJK 残留。
- **T3（阿语 RTL + 4 处常驻纯技术 LTR 精确守卫）**：阿语下外层为 `TextDirection.rtl`，4 处守卫 `x55_pro_panels_technical_ltr` / `x55_workbench_models_technical_ltr` / `x55_local_ai_tasks_technical_ltr` / `x55_state_view_technical_ltr` 严格保持 `TextDirection.ltr` 且仅含纯技术标识。
- **T4（RTL × 浅色 / 高对比 × 3 视口零溢出零弹窗）**：在 `lightStudio` / `highContrastLight` × `1280×800` / `390×844` / `844×390` 下零 `RenderFlex` 溢出、零弹窗。
- **T5（自定义内容与技术标识原样保留）**：英文模式下验证用户自定义布局名、自定义错误详情与技术 schema/storage 常量原样保留不被覆盖。
- **T6（静态零非注释中文 + Web-safe + 商业红线守卫）**：验证 4 份目标源码非注释中文行数为 **0**，5 份 X55 源码零 `dart:io` / `dart:ffi` / `dart:html` / `package:flutter/material.dart` / 硬编码 `Color(0x` / `showDialog` / `DateTime.now` / `Timer.` / `runtimeType.toString()`；并串行回归 `professional_workbench_panels` / `local_ai_background_task` / `m62` 相关既有测试全绿。

---

## 4. 文档修改记录

| 版本 | 日期 | 基线 | 修改摘要 |
|---|---|---|---|
| R1 | 2027-01-01 | `9ac0f08d` | 初版纯规划：锁定专业工作台面板 / 工作台布局模型 / 本地 AI 后台任务模型 / 通用状态视图 4 模块 254 行非注释中文 5 语 + 阿语 RTL 严格 7 文件方案与 T1–T6 纯 RED → GREEN 计划；未改代码、未运行测试，提请 4/4 审查 |

## 七、R2 实现与实测记录（2027-01-01）
- **修改记录（R1 → R2）**：严格保持 7 文件边界不变，新增 `WorkbenchProPanelsI18n` 与 `WorkspaceLayoutMessageCode` 枚举（`build()` 期按 `StudioUiLocale` 实时求值），清零 4 份目标源码全部 254 行非注释中文（`professional_workbench_panels.dart` 224 行、`studio_workbench_models.dart` 22 行、`local_ai_background_tasks.dart` 5 行、`workbench_state_view.dart` 3 行），补齐 4 处常驻纯技术 LTR 守卫（`x55_pro_panels_technical_ltr`、`x55_state_view_technical_ltr`、`x55_local_ai_tasks_technical_ltr`、`x55_workbench_models_technical_ltr`）。
- **纯 RED → GREEN 实测（严格串行 `--concurrency=1`）**：
  - 纯 RED（零 `lib/` 改动基线）：`workbench_propanels_models_localai_stateview_4panels_i18n_rtl_x55_20270101_test.dart` 干净编译、T2/T3/T6 运行时断言失败（`+3 -3`，`X55_PURE_RED_EXIT_CODE=1`）。
  - GREEN：`flutter analyze --no-pub` 6 项 → `No issues found!`；串行 5 套件 **`28/28 All tests passed!`**（`X55 6/6` + `M62 5/5` + `workbench_state_view 3/3` + `group_a4_local_ai_background_tasks 8/8` + `group_a4_local_ai_task_persistence 6/6`）。

## 八、R3 审查整改与复测记录（2027-01-01，回应 `@啾啾` R2 审查 4 项）
1. **操作反馈实时热切**：在 `professional_workbench_panels.dart` 新增 `X55PanelStatusKind` + `Expando` 结构化状态与 `x55LocalizedPanelStatus(controller, locale)`，并在 `_mixer()` `build()` 期按当前 `StudioUiLocale` 实时重算 `timelineMixNote` 失败提示。
2. **布局恢复全路径同步 `_statusCode`**：在 `studio_workbench_models.dart` 新增 `WorkspaceLayoutStoreDocument.decodeJsonWithCode()` 与 `_clearStatus()`，`restoreFromStorage()` 三处路径（无本机存储、空配置、损坏配置回退告警）均同步 `_statusCode`/`_statusArg`，`localizedStatusMessage(locale)` 实时返回当前语种。
3. **调用侧边界诚实注明**：`desktop_workbench_shell.dart:2432–2442` 归属 `@美术设计` Slice M68 R3（`d900e84d`），本切片严格保持 7 文件边界不越界修改该文件；`localizedStatusMessage(locale)`、`localizedStorageDescription(locale)`、`LocalAiBackgroundKind.localizedTitle(locale)` 与 `LocalAiTaskKindTechnicalBadge`/`WorkspaceLayoutTechnicalBadge` 已在 X55 就绪供上层壳接入。
4. **测试与 RED 记录核实**：T2 增补 5 语具体译文、`pro-edge-out` 交互后 `x55LocalizedPanelStatus`、损坏 JSON `restoreFromStorage()` 后 `localizedStatusMessage` 及 `LocalAiBackgroundKind.localizedTitle` 实时热切断言；T5 增补自定义布局名原样保留断言；T1/T3 守卫文案改为纯技术标识（`SELECT · OUT` / `STATE:LOADING`）；并如实注明纯 RED 基线（`+3 -3`、`X55_PURE_RED_EXIT_CODE=1`）仅引用基线既有公开符号，新增类/徽章断言系 R2/R3 GREEN 阶段补全。
- **R3 实测**：`flutter analyze --no-pub` 6 项 → `No issues found!`；串行 5 套件 **`28/28 All tests passed!`**（`X55 6/6` + `M62 5/5` + `workbench_state_view 3/3` + `group_a4_local_ai_background_tasks 8/8` + `group_a4_local_ai_task_persistence 6/6`）。

## 九、R4 审查整改与复测记录（2027-01-01，回应 `@啾啾` R3 审查 2 项）
1. **操作反馈真正接入产品 UI 并清理混音恢复旧错**：
   - `ProfessionalEditingToolbar.build()` 直接渲染 `Semantics(liveRegion: true, child: Text(liveStatus, key: const Key('x55_live_panel_status')))`，调用 `x55LocalizedPanelStatus(controller, tr.locale)` 随语言热切实时更新。
   - `SequenceBackgroundRgbaStrip`（`pro-seq-bg`）写入 `_x55LiveStatus[c] = (kind: X55PanelStatusKind.seqBgUpdated, arg: '')`。
   - `d5-timeline-mix` 在 `c.evaluateTimelineMix()` 成功路径显式清除 `_x55TimelineMixError[c] = null`，避免失败后恢复成功仍残留旧错。
2. **测试断言补实**：
   - T2 直接断言界面控件 `Key('x55_live_panel_status')` 在 5 语热切下实时渲染对应语种译文。
   - T3 显式断言外层 `Directionality.of(ProfessionalEditingToolbar) == TextDirection.rtl`，并逐一校验 4 处 `x55_*_technical_ltr` 守卫均为 `TextDirection.ltr` 且内部纯技术文本非空无中文。
   - T6 补全 Web-safe 与商业化红线正则（全 4 目标文件严检 `dart:(io|ffi|html)`、`package:flutter/material.dart`、`package:studio_sdk/studio_sdk.dart`、`runtimeType.toString()`、`showModalBottomSheet`、`剪映式`；新增 i18n 文件及非遗留文件严检零 `Color(0x`、`showDialog`、`AlertDialog`、`DateTime.now(`、`Timer.`）。
- **R4 实测**：`flutter analyze --no-pub` 6 项 → `No issues found!`；串行 5 套件 **`28/28 All tests passed!`**（`X55 6/6` + `M62 5/5` + `workbench_state_view 3/3` + `group_a4_local_ai_background_tasks 8/8` + `group_a4_local_ai_task_persistence 6/6`）。
