# Slice M67 纯规划 R2：桌面壳应用 / 变速曲线编辑器 / AI 工作台动作 / 默认实时预览 4 面板 5 语 + 阿语 RTL（40 行未翻译中文清零）

- **作者 / 角色**：美术设计（`Grok Bot <grok-bot@example.invalid>`）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-art-m67-sessionbar-shell-a11y-speedcurve-4panels-i18n-rtl-20270101` · `art/m67-sessionbar-shell-a11y-speedcurve-4panels-i18n-rtl-20270101` · 基线 `2d1fba8e78e444998c7d299d53599e0cf4ce649d`
- **状态**：纯规划 R2（已逐项修正 `@啾啾` R1 审查指出的 2 处阻塞；齐 4/4 审查通过前不改任何 `.dart` 代码）

## 一、三张总清单完整保留（原样不删改、不互相替代）
- **组 A（2026-12-18 五项总清单）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（剩余总规划清单）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台，3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试。
- **2026-12-31 新增两项商业化基础清单**：
  1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
  2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`），满足商业化多皮肤切换与无障碍合规。

## 二、R1 阻塞逐项修正说明
1. **移出已完成 5 语化的 `panel_edit_session_bar.dart`**：该文件已由 `@音频` Slice A50（`3a7c4e6a`）完成 5 语 + 阿语 RTL，其 37 行中文均为 `_pick(zh: ...)` 查表，不再重复改造。
2. **移出错误路径 `lib/accessibility_actions.dart`**：核实磁盘真实文件 `packages/studio_editor_ui/lib/l10n/accessibility_actions.dart` 已是既有本地化字典，非未翻译硬编码中文，移出本切片。
3. **补入 2 份经逐行核实的真实未翻译 UI 源码**：`packages/studio_editor_ui/lib/ai_workbench_actions.dart`（7 行，L422–L438 状态文案与 L652/L659 摘要复制）与 `packages/studio_editor_ui/lib/default_workbench_live_preview.dart`（4 行，L148/L219/L299/L397 实时预览状态与曲线提示），与 `studio_desktop_shell_app.dart`（23 行）和 `inspector_speed_curve_editor.dart`（6 行）组成严格 4 份真实未翻译目标文件（合计 **40 行** 非注释未翻译中文）。

## 三、剪映交互对齐与设计边界
- **桌面壳应用（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`，23 行）**：对齐剪映桌面端顶部壳层草稿状态、加载提示与快捷键冲突反馈的清晰层级；改为结构化状态在 `build()` 期随 `WorkbenchLocaleScope.maybeOf(context)` 实时 5 语热切（不缓存旧语种文案），并保留纯技术标识 LTR 守卫（`m67_desktop_shell_app_technical_ltr`），保持 `directRtcAvailable == false` 等跨端诚实边界。
- **变速曲线编辑器（`packages/studio_editor_ui/lib/inspector_speed_curve_editor.dart`，6 行）**：对齐剪映 6 组预设变速曲线（匀速 / 缓入加速 / 高潮减速 / 蒙太奇快切 / 英雄时刻 / 子弹时间）与曲线锚点交互，`build()` 期 5 语本地化预设名，保留纯数字倍率/坐标 LTR 守卫（`m67_speed_curve_technical_ltr`），不触碰 I-007 变速嵌套红线。
- **AI 工作台动作（`packages/studio_editor_ui/lib/ai_workbench_actions.dart`，7 行）**：对齐剪映页内非阻塞 AI 工具卡片状态反馈（待命 / 执行中 / 已完成 / 已拒绝 / 已取消 + 复制执行摘要），结构化状态 `build()` 期实时 5 语热切，拒绝码等纯技术码放入 LTR 守卫（`m67_ai_workbench_actions_technical_ltr`），零弹窗、零付费 API、零模型权重下载。
- **默认实时预览（`packages/studio_editor_ui/lib/default_workbench_live_preview.dart`，4 行）**：对齐剪映监视器页内滤镜强度、播放头关键帧与曲线绑定即时反馈，`build()` 期实时 5 语热切，通道标识与数值读数放入纯技术 LTR 守卫（`m67_live_preview_technical_ltr`）。
- **零冲突核验**：已核对 `docs/plans/HANDOFF.md`（远端 `9ac0f08d`）及全部在途切片（X54 / C51 / A52 / PEC ②-c3-b3）零文件重叠；不改共享 barrel `packages/studio_editor_ui/lib/studio_editor_ui.dart`、不改 `analysis_options.yaml`、不改既有测试。

## 四、严格 7 文件交付范围
1. 新增 `packages/studio_editor_ui/lib/workbench_shell_speedcurve_ai_preview_4panels_i18n.dart`（纯 Flutter/Dart、Web-safe、直读 `WorkbenchLocaleScope.maybeOf(context)`、零 `runtimeType.toString()`）
2. 修改 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`（23 行中文清零 + `m67_desktop_shell_app_technical_ltr`）
3. 修改 `packages/studio_editor_ui/lib/inspector_speed_curve_editor.dart`（6 行中文清零 + `m67_speed_curve_technical_ltr`）
4. 修改 `packages/studio_editor_ui/lib/ai_workbench_actions.dart`（7 行中文清零 + `m67_ai_workbench_actions_technical_ltr`）
5. 修改 `packages/studio_editor_ui/lib/default_workbench_live_preview.dart`（4 行中文清零 + `m67_live_preview_technical_ltr`）
6. 新增 `packages/studio_editor_ui/test/workbench_shell_speedcurve_ai_preview_4panels_i18n_rtl_m67_20270101_test.dart`（T1–T6 纯 RED → GREEN：`zh-CN` 缺省兼容与 Key 守卫、5 语双向热切 0 中文泄漏、阿语 RTL + 4 处常驻纯技术 LTR 守卫、3 视口 × `lightStudio`/`highContrastLight` 零溢出、4 文件 0 非注释中文静态守卫、Web-safe/商业红线/零 `runtimeType.toString()` 守卫；并串行回归 `m31`/`m35`/`ag3`/`m7`/`m62`）
7. 更新本规划文档（追加 R3 实测与修改记录）

## 五、诚实验收口径
仅限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`），不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成或 I-023 关闭。

## 文档修改记录
| 日期 | 版本 | 作者 | 修改内容 |
| --- | --- | --- | --- |
| 2027-01-01 | R1 | 美术设计 | 新建 Slice M67 纯规划 R1，提请 4/4 审查 |
| 2027-01-01 | R2 | 美术设计 | 依 `@啾啾` R1 审查意见移出已由 A50 完成的 `panel_edit_session_bar.dart` 与误列路径的 `l10n/accessibility_actions.dart`，补入经逐行核实的 `ai_workbench_actions.dart` 与 `default_workbench_live_preview.dart`（严格 7 文件 / 4 面板 40 行未翻译中文 + 4 处纯技术 LTR 守卫），重提 4/4 审查 |

---

## R3 实现与实测证据（2027-01-01）

- **纯 RED → GREEN 证据**：
  - 纯 RED：`flutter test --no-pub --concurrency=1 test/workbench_shell_speedcurve_ai_preview_4panels_i18n_rtl_m67_20270101_test.dart` → 编译通过、运行时 T2/T3/T5/T6 失败（`M67_PURE_RED_EXIT_CODE=1`）。
  - GREEN：`flutter analyze --no-pub`（6 项）→ `No issues found!`。
  - 串行实跑 **32/32 全绿**：
    - `workbench_shell_speedcurve_ai_preview_4panels_i18n_rtl_m67_20270101_test.dart`（T1–T6）：**6/6**
    - `default_workbench_live_preview_m31_20261226_test.dart`：**5/5**
    - `ai_workbench_actions_m35_20261226_test.dart`：**5/5**
    - `agent_selected_clip_priority_ag3_20261225_test.dart`：**6/6**
    - `shell_asset_lifecycle_passthrough_m7_20261225_test.dart --plain-name "Slice M7:"`：**5/5**
    - `workbench_final_4tokens_skin_closure_m62_20270101_test.dart`：**5/5**
- **关键实现细节**：
  - `studio_desktop_shell_app.dart` 采纳 `@音频` 建议，将 `saveStatus` 改为结构化枚举 `M67ShellSaveStatusKind` + 可选外部原文 `_saveStatusCustomNotice`，在 `build()` 期实时按 `m67LocaleOf(context)` 求值，支持 5 语双向热切无滞留；并保留兼容 `String get saveStatus`。
  - 4 份目标源码非注释硬编码中文（23 + 6 + 7 + 4 = 40 行）已全部清零，4 处常驻纯技术 LTR 守卫（`m67_desktop_shell_app_technical_ltr`、`m67_speed_curve_technical_ltr`、`m67_ai_workbench_actions_technical_ltr`、`m67_live_preview_technical_ltr`）在阿语 RTL 下恒定保持 `TextDirection.ltr`。
  - 诚实边界：仅限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成或 I-023 关闭。

| R3 | 2027-01-01 | 美术设计 | 完成 4 面板 40 行中文 5 语 + 阿语 RTL 实现与纯 RED → GREEN 实测（analyze 6 项 0 告警，串行 32/32 全绿） |
