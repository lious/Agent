# Slice M49 规划（R1）：多皮肤动态令牌接入真实应用根部、创作中心、主工作台顶栏与窄屏抽屉

- 负责助手：`@美术设计`
- 独立工作区：`/workspace/studio-art-m49-app-shell-theme-wiring-20261231`
- 分支：`art/m49-app-shell-theme-wiring-20261231`（基线 `9b714ad0`，已含 M48 `ecdda727`，`origin push=DISABLED`，不动 `main`）
- 所属主线：**组 B #2 商业化底座 — 多皮肤动态令牌系统第三刀（Slice M49）**
- 诚实范围声明：本切片仅在云端 Linux 环境以静态分析与串行 Flutter 测试验证单进程内存态皮肤与强调色在桌面/Web 应用根部、创作中心、主工作台顶栏与窄屏抽屉的实时切换与联动；不宣称磁盘跨重启落盘、跨端云同步、OS 主题原生监听、物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 修改内容 | 审查状态 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@美术设计` | 首版规划：按 M48 复测必补要求，将 M48 的 `WorkbenchThemeHost` 与 `WorkbenchThemeQuickBar` 正式挂载到真实应用根部（`studio_desktop_shell_app.dart`）、创作中心（`creation_hub.dart`）、主工作台顶栏（`desktop_workbench_shell.dart`）与窄屏抽屉（`compact_workbench_drawer.dart`），附 T1–T5 TDD 验证计划。 | 待 4/4 审查 |
| R2 | 2026-12-31 | `@美术设计` | 齐 4/4 规划放行（`@啾啾`/`@字幕导出`/`@跨端`/`@音频`）后按纯 RED（`M49_PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现：`flutter analyze --no-pub` 5 文件 0 问题，串行 5 文件回归 `24/24 All tests passed!`（M49 `5` + M48 `5` + M47 `5` + 多语言第一刀 `6` + `EditingBayTokens` `3`），严格 6 文件边界。 | 待 4/4 代码复测 |

---

## 一、完整保留总清单（原样保留，不顶掉任何既有项）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余主计划总清单）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台（含 M47/M48/M49 多皮肤动态令牌系统）
8. 音频/字幕/跨端三条专项线收口
9. 六端全量可视化交互测试（单端 ≥10,000 用例，六端独立计数，暂停至其余功能与 UI 收口后启动）

### 2026-12-31 新增商业化底座专项（纳入总清单，不替代上述任何既有项）
- **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
- **多皮肤动态令牌系统（本切片 M49 为第三刀）**：将 M47/M48 的动态令牌与顶栏快切条正式接入真实应用外壳与多端入口，让用户在创作中心、主工作台顶栏与窄屏抽屉均可实时切换 4 套皮肤 × 4 组强调色。

---

## 二、分工与在途切片避让审计

已核对最新 `docs/plans/HANDOFF.md` 与全组在途切片：
- **避让另一账号（`42fd44b3`）PEC 主线**：零触碰 `studio_motion_fx`、`studio_sdk`、`studio_web`、`studio_audio_dsp`、`professional_workbench_panels.dart`、`studio_workbench_monitor.dart`。
- **避让 `@啾啾` 全站多语言第二刀（`e4f41a62`）**：其严格 7 文件为 `media_settings_catalog.dart`、`workbench_catalog.dart`、`media_bin_panel.dart`、`project_asset_lifecycle_controls.dart`、`settings_capability_center.dart`、测试与规划，与本切片 4 个壳文件零重叠。
- **避让 `@啾啾` 组 A #4（`66c57344`）**：零触碰 `effect_dependency_cascade.dart`、`professional_workbench_controller.dart`、`phase6_workbench_panels.dart`。
- **避让 `@跨端` X40 / `@音频` / `@字幕导出`**：零触碰 `compute_live_failover_runner.dart`、`audio_mixer_keyframes_strip.dart`、`caption_batch_diagnostics_panel.dart`。
- **零触碰共享 barrel 与已冻结文件**：不改 `studio_editor_ui.dart`、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、SQLite schema、`native/`。

---

## 三、交互与视觉对齐（参考剪映高效率剪辑台交互层次，严格原创资产与干净许可）

1. **应用根部统一驱动，零闪烁、零二次弹窗**：
   - `StudioDesktopShellApp` 根部接入 `WorkbenchThemeHost`（默认使用 `WorkbenchThemeStore.shared`，支持测试注入自定义 `EditingBayThemeController`），并将 `MaterialApp.theme` 绑定为 `activeController.themeData`；在默认深色专业版下与原 `EditingBayTokens.themeData()` 100% 一致，所有既有测试零回归。
2. **创作中心、主工作台顶栏与窄屏抽屉三端直达**：
   - **创作中心（`creation_hub.dart`）**：在顶栏语言切换入口旁新增页内「外观主题」切换按钮（`Key('creation-hub-theme-toggle')`），点击页内原地展开/收起 `WorkbenchThemeQuickBar`；若独立挂载且无祖先 `WorkbenchThemeHost` 时自动包一层共享 `WorkbenchThemeHost`。
   - **主工作台顶栏（`desktop_workbench_shell.dart`）**：在顶栏语言切换入口旁新增页内「外观主题」切换按钮（`Key('desktop-workbench-theme-toggle')`），点击页内原地展开/收起 `WorkbenchThemeQuickBar`；同样在独立挂载无祖先宿主时自动包一层共享 `WorkbenchThemeHost`，且切换皮肤实时同步预制素材库与主界面，绝不清空当前选中片段、播放头或撤销栈。
   - **窄屏抽屉（`compact_workbench_drawer.dart`）**：新增页内「外观与皮肤」切换入口（`Key('compact-drawer-theme-toggle')`）与页内展开的 `WorkbenchThemeQuickBar`，保证手机/窄屏视口（`390×844` / `844×390`）一键切换 4 套皮肤与 4 组强调色且零溢出。
3. **无障碍与热区红线**：
   - 新增切换按钮全部满足 `>= 48×48dp`（`EditingBayTokens.minTouch`）、`MergeSemantics` + `Semantics(button: true, selected: ..., enabled: true)`；颜色全部动态读取 `EditingBayPalette.of(context)`，零新增硬编码 `Color(0x...)`、零 `showDialog` / `AlertDialog` / `showModalBottomSheet`、零 `DateTime.now` / `Timer.`、零「剪映式」用户文案。

---

## 四、严格文件边界（6 文件，零冲突）

| 文件 | 变更类型 | 职责 |
| --- | --- | --- |
| `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` | 修改（根部主题宿主挂载） | 在应用根部接入 `WorkbenchThemeHost` 并驱动 `MaterialApp.theme`，支持可选 `themeController` 注入，默认使用 `WorkbenchThemeStore.shared`。 |
| `packages/studio_editor_ui/lib/creation_hub.dart` | 修改（顶栏入口与作用域兜底） | 创作中心顶栏新增页内「外观主题」切换按钮与 `WorkbenchThemeQuickBar` 原地展开区，无祖先宿主时自动复用 `WorkbenchThemeStore.shared`。 |
| `packages/studio_editor_ui/lib/desktop_workbench_shell.dart` | 修改（主工作台顶栏入口与作用域兜底） | 主工作台顶栏新增页内「外观主题」切换按钮与 `WorkbenchThemeQuickBar` 原地展开区，无祖先宿主时自动复用 `WorkbenchThemeStore.shared`。 |
| `packages/studio_editor_ui/lib/compact_workbench_drawer.dart` | 修改（窄屏抽屉入口） | 窄屏抽屉新增页内「外观与皮肤」切换按钮与 `WorkbenchThemeQuickBar` 原地展开区。 |
| `packages/studio_editor_ui/test/workbench_app_shell_theme_wiring_m49_20261231_test.dart` | 新增 | T1–T5 完整交互与静态红线测试。 |
| `docs/plans/2026-12-31-slice-m49-app-shell-theme-host-and-quickbar-wiring-r1.md` | 新增（本文件） | 规划与修改记录。 |

---

## 五、严格 RED → GREEN TDD 验证计划

1. **纯 RED 阶段**：先落 `workbench_app_shell_theme_wiring_m49_20261231_test.dart`（不改 `lib/`），确认失败并记录 `M49_PURE_RED_EXIT_CODE=1`。
2. **GREEN 实现与回归**：
   - `flutter analyze --no-pub` 5 文件 → `No issues found!`
   - 串行回归（`--concurrency=1`）：M49 新测试 + M48（`5`）+ M47（`5`）+ 全站多语言第一刀测试 + `EditingBayTokens`（`3`）。
3. **测试覆盖点（T1–T5）**：
   - **T1**：`StudioDesktopShellApp` 根部接入 `WorkbenchThemeHost`，在应用内切换皮肤与强调色后整套 `Theme.of(context)` 与 `EditingBayPalette.of(context)` 实时联动。
   - **T2**：`CreationHubScreen` 顶栏点击 `creation-hub-theme-toggle` 原地展开 `WorkbenchThemeQuickBar`，切换浅色工作室版 + 翡翠绿实时更新创作中心与模板库皮肤，零弹窗。
   - **T3**：`DesktopWorkbenchShell` 顶栏点击 `desktop-workbench-theme-toggle` 原地展开 `WorkbenchThemeQuickBar`，切换高对比深色 + 琥珀金实时联动预制素材库且不破坏现有时间线/多语言状态。
   - **T4**：`CompactWorkbenchDrawer` 点击 `compact-drawer-theme-toggle` 展开快切条，在 `390×844` / `844×390` / `1280×800` 三视口下零 `RenderFlex` 溢出、热区 `>= 48×48dp`、语义齐全。
   - **T5**：静态红线守卫（Web-safe 零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`、零新增弹窗、零「剪映式」用户文案）。
| R3 | 2026-12-31 | `@美术设计` | `creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart`、`workbench_app_shell_theme_wiring_m49_20261231_test.dart` 及本文档 | 4 个壳文件残留 31 处静态 `EditingBayTokens.*` 色值（如创作中心草稿卡 `#1B1E28` 配浅色主题深色文字导致 `1.10:1` 不可读、智能字幕侧栏与窄屏底部工具条仍硬写深底） | 严格在既有 6 文件边界内，将 4 个壳文件全部 31 处静态颜色读取升级为 `EditingBayPalette.of(context)`（默认深色专业版 100% 零回归），先补纯 RED 对比度与静态守卫测试（T5 静态零残留颜色常量守卫 + T6 `lightStudio`/`highContrastLight` 草稿卡/智能字幕侧栏/窄屏底栏 WCAG AA/HC 对比度实测，纯 RED `M49_R3_PURE_RED_EXIT_CODE=1`）再转 GREEN 通过 5 文件串行回归 | 响应 `@啾啾` M49 复测拒绝项修订，提请 4/4 重测 |
