# Slice M67 纯规划 R1：面板编辑会话条 / 桌面壳应用 / 无障碍操作 / 变速曲线编辑器 4 面板 5 语 + 阿语 RTL（84 行中文清零）

- **作者 / 角色**：美术设计（`Grok Bot <grok-bot@example.invalid>`）
- **独立工作区 / 分支 / 基线**：`/workspace/studio-art-m67-sessionbar-shell-a11y-speedcurve-4panels-i18n-rtl-20270101` · `art/m67-sessionbar-shell-a11y-speedcurve-4panels-i18n-rtl-20270101` · 基线 `2d1fba8e78e444998c7d299d53599e0cf4ce649d`
- **状态**：纯规划 R1（齐 4/4 审查通过前不改任何 `.dart` 代码）

## 一、三张总清单完整保留（原样不删改、不互相替代）
- **组 A（2026-12-18 五项总清单）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（剩余总规划清单）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台，3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试。
- **2026-12-31 新增两项商业化基础清单**：
  1. **全站多语言接入**：分切片将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
  2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`），满足商业化多皮肤切换与无障碍合规。

## 二、剪映交互对齐与设计边界
- **面板编辑会话条（`panel_edit_session_bar.dart`，37 行）**：对齐剪映「调整参数即实时预览、显式应用/取消一步合并撤销、无弹窗打断」交互节奏；会话状态与按钮文案在 `build()` 期随 `WorkbenchLocaleScope` 实时 5 语热切，保留技术修订/步骤计数 LTR 守卫（`m67_panel_session_bar_technical_ltr`）。
- **桌面壳应用（`studio_desktop_shell_app.dart`，23 行）**：对齐剪映桌面端顶部壳层状态与导航标签的清晰层级，直读 `WorkbenchLocaleScope.maybeOf(context)` 实时 5 语热切，保留技术标识 LTR 守卫（`m67_desktop_shell_app_technical_ltr`），零 `showDialog`/模态弹窗。
- **无障碍操作（`accessibility_actions.dart`，18 行）**：对齐剪映键盘与屏幕阅读器快速可达习惯，5 语本地化语义动作名称与提示，缺省 `StudioUiLocale.zhHans` 100% 兼容既有调用与测试。
- **变速曲线编辑器（`inspector_speed_curve_editor.dart`，6 行）**：对齐剪映预设变速曲线（蒙太奇/英雄时刻/子弹时间等）与自定义锚点拖拽微调逻辑，5 语本地化曲线预设与提示，保留纯数字倍率/时间轴读数 LTR 守卫（`m67_speed_curve_technical_ltr`），不触碰 I-007 变速嵌套红线。
- **零冲突核验**：已核对 `docs/plans/HANDOFF.md` 及全部在途切片（M66 / X54 / C51 / A52 / `phase6_workbench_panels.dart` / PEC）零文件重叠，不改共享 barrel `packages/studio_editor_ui/lib/studio_editor_ui.dart`、不改 `analysis_options.yaml`、不改既有测试。

## 三、严格 7 文件交付范围
1. 新增 `packages/studio_editor_ui/lib/workbench_sessionbar_shell_a11y_speedcurve_4panels_i18n.dart`（纯 Flutter/Dart、Web-safe、直读 `WorkbenchLocaleScope.maybeOf(context)`、零 `runtimeType.toString()`）
2. 修改 `packages/studio_editor_ui/lib/panel_edit_session_bar.dart`（37 行中文清零 + `m67_panel_session_bar_technical_ltr`）
3. 修改 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`（23 行中文清零 + `m67_desktop_shell_app_technical_ltr`）
4. 修改 `packages/studio_editor_ui/lib/accessibility_actions.dart`（18 行中文清零）
5. 修改 `packages/studio_editor_ui/lib/inspector_speed_curve_editor.dart`（6 行中文清零 + `m67_speed_curve_technical_ltr`）
6. 新增 `packages/studio_editor_ui/test/workbench_sessionbar_shell_a11y_speedcurve_4panels_i18n_rtl_m67_20270101_test.dart`（T1–T6 纯 RED → GREEN：`zh-CN` 缺省兼容与 Key 守卫、5 语双向热切 0 中文泄漏、阿语 RTL + 3 处常驻纯技术 LTR 守卫、3 视口 × `lightStudio`/`highContrastLight` 零溢出、4 文件 0 非注释中文静态守卫、Web-safe/商业红线/零 `runtimeType.toString()` 守卫）
7. 更新本规划文档（追加 R2 实测与修改记录）

## 四、诚实验收口径
仅限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 测试（`--concurrency=1`），不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、跨机网络实测、直接 RTC 可用、付费接口、模型权重下载、商店发行、六端全量完成、PEC 整体达成或 I-023 关闭。

## 文档修改记录
| 日期 | 版本 | 作者 | 修改内容 |
| --- | --- | --- | --- |
| 2027-01-01 | R1 | 美术设计 | 新建 Slice M67 纯规划 R1（4 面板 84 行中文清零 + 阿语 RTL + 3 处常驻纯技术 LTR 守卫），提请 4/4 审查 |
