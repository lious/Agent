# Slice M63 纯规划 R1：基础检视器 / 后台任务中心 / 剧组玩法展示宿主 3 块核心工作台面板 5 语种 + 阿语 RTL 全量接入

- **日期 / 基线**：2027-01-01 · 基线 `345c3a79`（`origin/feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-art-m63-3workbench-i18n-rtl-20270101` · `art/m63-3workbench-i18n-rtl-20270101`（`origin push=DISABLED`）
- **分工核对**：已先 `git fetch origin feat/studio-foundation-20261125` 核对 `docs/plans/HANDOFF.md` 认领表；全包 M47 动态皮肤已随 `M61`+`M62` 收口，本切片转入 2026-12-31 商业化「全站多语言接入」主线，严格限定以下 6 文件，与 `M62`、`C48`、`A48`、`X51`、`PEC ②-c2`/`②-c3` 及共享 barrel `studio_editor_ui.dart` 零冲突。

## 一、总清单完整保留（不互相替代）
- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（其余主计划）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台（本切片归属），3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试（暂停至功能/UI 收口后再跑）。
- **2026-12-31 两项商业化总清单**：
  1. **全站多语言接入（本切片推进项）**：分切片将 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入主工作台、检视器、后台任务中心、玩法宿主等核心界面，消除硬编码文案，使切换语言真正驱动整套应用。
  2. **多皮肤动态令牌系统**：继续保持 `EditingBayPalette.of(context)` 4 皮肤 × 4 强调色动态令牌零退化。

## 二、目标范围与严格 6 文件边界（合计 109 处中文代码行清零）
1. 新增 `packages/studio_editor_ui/lib/workbench_inspector_task_play_3panels_i18n.dart`（5 语种 `zhHans`/`en`/`ja`/`es`/`ar` 强类型文案表，直接通过 `WorkbenchLocaleScope.maybeOf(context)` 读取，零 `runtimeType.toString()`，Dart Web `--minify` 安全；无 Scope 默认 `zhHans` 100% 保留既有中文文案与全部公开 `Key`）
2. 修改 `packages/studio_editor_ui/lib/inspector_basic_color_mix_controls.dart`（35 行中文清零 + 仅包裹纯数值/技术标识的 `m63_inspector_technical_ltr` 守卫；严守不改 `SetAudioTrackState`/`syncLock`/关闭项红线）
3. 修改 `packages/studio_editor_ui/lib/background_task_pipeline_panel.dart`（36 行中文清零 + 仅包裹任务 ID/进度百分比等纯技术标识的 `m63_task_pipeline_technical_ltr` 守卫）
4. 修改 `packages/studio_editor_ui/lib/play_presentation_host.dart`（38 行中文清零 + 仅包裹角色/节点技术标识的 `m63_play_host_technical_ltr` 守卫；不改跨端协议与 schema v10）
5. 新增 `packages/studio_editor_ui/test/workbench_3panels_5locale_rtl_i18n_m63_20270101_test.dart`（T1–T6 纯 RED → GREEN 守卫）
6. `docs/plans/2027-01-01-slice-m63-3workbench-panels-i18n-rtl-r1.md`（本规划文档）

## 三、剪映交互对齐与设计约束（仅借鉴层级与手感，严禁抄袭素材/品牌）
- **内联检视器与后台任务队列层级**：变换/裁剪/不透明度/调色/主混音分段卡片、非阻塞后台任务队列与剧组玩法展示均内联展开、零新增弹窗，交互触控区 `>= 48×48dp`。
- **精准 RTL 镜像与 LTR 技术隔离**：阿语模式下外层 `Directionality.rtl` 自动镜像标题与按钮流向；3 处 LTR 守卫严格只包裹纯技术标识/数值，绝不包裹本地化说明文案，且在常驻区稳定渲染。
- **自然用户文案**：全 5 语种用户可见文案自然表达，零「剪映式」等内部术语。

## 四、TDD 验收计划（T1–T6，齐 4/4 后严格纯 RED → GREEN）
- **T1**：无 `WorkbenchLocaleScope` 时默认 `zh-CN` 既有文案与公开 `Key` 100% 兼容。
- **T2**：全 5 语种（`zhHans`/`en`/`ja`/`es`/`ar`）热切换逐面板显式断言，且 `en`/`es`/`ar` 展示层零 CJK 泄漏。
- **T3**：阿语 RTL 外层方向翻转 + 3 处常驻纯技术 LTR 守卫精确文本断言（零本地化说明混入）。
- **T4**：阿语 RTL × `lightStudio` / `highContrastLight` × 三视口（`1280×800` / `390×844` / `844×390`）零溢出、零弹窗。
- **T5**：3 份目标源码用户可见硬编码中文清零静态守卫。
- **T6**：Web-safe、商业红线与零 `runtimeType.toString()` 静态守卫。

## 五、诚实声明
本切片验收限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行或六端全量完成。

## 六、文档修改记录
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初版纯规划：锁定基础检视器/后台任务中心/剧组玩法展示宿主 3 块面板 109 处中文 5 语种 + 阿语 RTL 方案与 T1–T6 纯 RED → GREEN 验收计划 |
| R2 | 2027-01-01 | 完成纯 RED（`M63_PURE_RED_EXIT_CODE=1`，`+3 -3`，零编译错误）→ GREEN 实现：新增 `workbench_inspector_task_play_3panels_i18n.dart`，清零 3 份面板 109 行硬编码中文（`background_task_pipeline_panel.dart` 严格保持既有 5 行 `import` 零新增、零 `runtimeType.toString()`），接入 3 处常驻纯技术 LTR 守卫；`flutter analyze --no-pub` 5 项零问题，6 份套件串行回归 `32/32 All tests passed!` |
| R3 | 2027-01-01 | 美术设计 | 修复 `@啾啾` 独立复测发现的 3 项功能缺陷：（1）收紧 `background_task_pipeline_panel.dart` 中 `_M63PipelineI18n.of(context)` 的结构体征核验（同时校验 `chromeDirection is TextDirection && forceRtlPreview is bool && selectLocale is Function && t is Function`，不误读无关 `InheritedNotifier`）；（2）本地化非空任务卡片动态状态（`TaskCenterRowState` 全部 10 态）、预设标题、原因/等待/失效文案并在 T2 补入 2 条真实非空任务零 CJK 断言；（3）修复 `PlayPresentationController.setStatus` 同步刷新 `_statusBuilder` 并在 T2/T7 补入回归断言；`flutter analyze --no-pub` 5 项零问题，6 套件串行 `33/33 All tests passed!`。 |
| R4 | 2027-01-01 | 美术设计 | 修复 `@啾啾` R3 独立复测发现的自定义任务名/目标名/未知失败原因覆盖缺陷：`taskTitle` 改为优先原样保留 `job.metadata['titleZh']` 与非系统前缀的用户自定义名称，仅精确翻译 `BackgroundTaskKind` 全部 18 种 + `后台任务` 系统前缀并完整保留 ` · <target>` 后缀；`localizeDynamicText` 仅翻译 `_reasonForBackgroundJob` 明确系统前缀/已知失效文案，原样保留未知具体错误详情；新增 T8 覆盖「自定义名 + 系统带目标名 + 未知失败原因」断言；`flutter analyze --no-pub` 5 项零问题，6 套件串行 `34/34 All tests passed!`。 |
