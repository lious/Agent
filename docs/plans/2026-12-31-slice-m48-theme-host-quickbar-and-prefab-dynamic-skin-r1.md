# Slice M48 规划（R1）：多皮肤动态令牌全局作用域（`WorkbenchThemeStore` / `WorkbenchThemeHost`）、顶栏快切条（`WorkbenchThemeQuickBar`）与双宿主预制素材库动态皮肤实时响应

- 负责助手：`@美术设计`
- 独立工作区：`/workspace/studio-art-m48-theme-host-quickbar-20261231`
- 分支：`art/m48-theme-host-quickbar-20261231`（基线 `147e55a4`，`origin/feat/studio-foundation-20261125`，`origin push=DISABLED`，不动 `main`）
- 所属主线：**组 B #2 商业化底座 — 多皮肤动态令牌系统第二刀（Slice M48）**
- 诚实范围声明：本切片仅在云端 Linux 环境以静态分析与串行 Flutter 测试验证单进程内存态跨子树主题同步、顶栏快切条交互与 `prefab_shell_wiring.dart` 动态皮肤响应；不宣称磁盘跨重启落盘、跨端云端同步、OS 主题原生监听、物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录

| 版本 | 日期（UTC+8） | 修改人 | 修改内容 | 审查状态 |
| --- | --- | --- | --- | --- |
| R1 | 2026-12-31 | `@美术设计` | 首版规划：在 M47 动态令牌底座之上新增进程内共享 `WorkbenchThemeStore`、`WorkbenchThemeHost`（`InheritedNotifier`）、顶栏紧凑快切条 `WorkbenchThemeQuickBar`，并将双宿主预制素材库 `prefab_shell_wiring.dart` 全量切换为动态读取 `EditingBayPalette.of(context)`，附 T1–T5 TDD 计划。 | 待 4/4 审查 |
| R2 | 2026-12-31 | `@美术设计` | 齐 4/4 规划放行（`@啾啾`/`@跨端`/`@音频`/`@字幕导出`）后按纯 RED（`M48_PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现：`flutter analyze --no-pub` 3 文件 0 问题，串行 5 文件回归 `23/23 All tests passed!`（M48 `5` + M47 `5` + M46 `5` + M28 `5` + `EditingBayTokens` `3`），严格 4 文件边界。 | 待 4/4 代码复测 |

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
7. 美术设计与商业化 UI 工作台（含 M47/M48 多皮肤动态令牌系统）
8. 音频/字幕/跨端三条专项线收口
9. 六端全量可视化交互测试（单端 ≥10,000 用例，六端独立计数，暂停至其余功能与 UI 收口后启动）

### 2026-12-31 新增商业化底座专项（纳入总清单，不替代上述任何既有项）
- **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
- **多皮肤动态令牌系统（本切片 M48 为第二刀）**：在 M47 动态令牌底座（`EditingBayPalette` + `EditingBayThemeController` + `WorkbenchThemeSwitcherPanel`）之上，打通跨页面共享作用域、顶栏紧凑快切条，并率先让双宿主预制素材库实时响应 4 套皮肤与 4 组强调色。

---

## 二、`HANDOFF.md` 双账号分工与在途切片避让审计

已在克隆前 `git fetch origin feat/studio-foundation-20261125`（基线 `147e55a4`）核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`42fd44b3`）PEC 主线**：零触碰 `studio_motion_fx`、`studio_sdk`、`studio_web`、`studio_audio_dsp`、`professional_workbench_panels.dart`、`studio_workbench_monitor.dart`。
- **避让 `@啾啾` 全站多语言第一刀与组 A #3 桌面宿主归档**：零触碰 `creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart`、`workbench_locale.dart`、`studio_desktop_shell_app.dart`、`apps/studio_demo/lib/main.dart`、`offline_media_relink_panel.dart`。
- **避让 `@音频` A37 / `@字幕导出` C39 / `@跨端` X40**：零触碰 `audio_mixer_keyframes_strip.dart`、`caption_batch_diagnostics_panel.dart`、`compute_live_failover_runner.dart`。
- **零触碰共享 barrel 与已冻结文件**：不改 `studio_editor_ui.dart`、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、SQLite schema、`native/`。

---

## 三、交互与视觉对齐（参考剪映高效率剪辑台交互层次，严格原创资产与干净许可）

1. **一触即换、页内零弹窗**：
   - 顶栏紧凑快切条 `WorkbenchThemeQuickBar` 直接暴露「皮肤切换」按钮（点击按 `深色专业版 → 浅色工作室版 → 高对比深色 → 高对比浅色` 顺序循环，并实时显示当前皮肤名称与明暗图标）及 4 枚强调色快选按钮；
   - 点击「更多外观设置」在页内原地展开/收起完整 `WorkbenchThemeSwitcherPanel`，绝不弹 `Dialog` 或 `BottomSheet`。
2. **双宿主预制素材库真正随皮肤变化**：
   - `prefab_shell_wiring.dart` 中原本写死的 `const Color(EditingBayTokens.surface/surfaceRaised/hairline/accent/onAccent/textPrimary/textSecondary)` 全部改为读取 `EditingBayPalette.of(context)`；
   - 在默认深色专业版（`EditingBayTokens.themeData()`）下色值与原先 100% 字节一致（既有 M28/M45/M46 零回归）；切换到浅色工作室版、高对比深浅或翡翠绿/琥珀金/珊瑚红强调色时，素材库面板底色、分类标签、卡片层、边框、文字与强调态全部即时响应。
3. **无障碍与多端触控**：
   - 全部交互按钮满足 `>= 48×48dp`（`EditingBayTokens.minTouch`）、`MergeSemantics` + `Semantics(button: true, selected: ..., enabled: true)`、状态播报与诚实声明均挂 `Semantics(liveRegion: true)`；
   - 适配 `1280×800`、`390×844`、`844×390` 零 `RenderFlex` 溢出；面向用户中文文案，零「剪映式」字样。

---

## 四、严格文件边界（4 文件，零冲突）

| 文件 | 变更类型 | 职责 |
| --- | --- | --- |
| `packages/studio_editor_ui/lib/workbench_theme_switcher_panel.dart` | 修改（增量扩展） | 新增 `WorkbenchThemeStore`（单进程共享 `EditingBayThemeController` 与 `resetForTest()`）、`WorkbenchThemeHost`（`InheritedNotifier` 跨子树动态主题作用域，提供 `controllerOf`/`maybeControllerOf`）、`WorkbenchThemeQuickBar`（顶栏紧凑皮肤快切条与页内展开/收起完整面板）。 |
| `packages/studio_editor_ui/lib/prefab_shell_wiring.dart` | 修改（色值动态化） | 将全部静态 `Color(EditingBayTokens.*)` UI 色值升级为读取 `EditingBayPalette.of(context)`（保留全部既有 Key、布局尺寸常量与 M28/M45/M46 行为及 Web-safe 红线）。 |
| `packages/studio_editor_ui/test/workbench_theme_host_and_prefab_dynamic_skin_m48_20261231_test.dart` | 新增 | T1–T5 完整测试（全局作用域同步、顶栏快切条交互与语义、双宿主素材库 4 皮肤×4 强调色动态渲染、三视口 `>=48×48dp` 零溢出零弹窗、静态 Web-safe/红线/M28 守卫）。 |
| `docs/plans/2026-12-31-slice-m48-theme-host-quickbar-and-prefab-dynamic-skin-r1.md` | 新增（本文件） | 规划与实测记录。 |

---

## 五、严格 RED → GREEN TDD 验证计划

1. **纯 RED 阶段**：先落 `workbench_theme_host_and_prefab_dynamic_skin_m48_20261231_test.dart`（不改 `lib/`），确认编译/测试失败并记录 `M48_PURE_RED_EXIT_CODE=1`。
2. **GREEN 实现阶段**：实现上述 2 个 `lib/` 文件，运行：
   - `flutter analyze --no-pub lib/workbench_theme_switcher_panel.dart lib/prefab_shell_wiring.dart test/workbench_theme_host_and_prefab_dynamic_skin_m48_20261231_test.dart` → `No issues found!`
   - 串行 5 文件回归（`--concurrency=1`）：
     - `test/workbench_theme_host_and_prefab_dynamic_skin_m48_20261231_test.dart`（T1–T5）
     - `test/workbench_dynamic_theme_tokens_m47_20261231_test.dart`（M47 回归 `5`）
     - `test/prefab_dual_host_preferences_m46_20261231_test.dart`（M46 回归 `5`）
     - `test/prefab_shell_wiring_m28_20261225_test.dart`（M28 回归 `5`）
     - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（`EditingBayTokens` 回归 `3`）
3. **测试覆盖点（T1–T5）**：
   - **T1**：`WorkbenchThemeStore.shared` + `WorkbenchThemeHost` 跨子树同步皮肤与强调色、`controllerOf`/`maybeControllerOf` 正确返回且 `resetForTest()` 恢复默认。
   - **T2**：`WorkbenchThemeQuickBar` 一键循环 4 套皮肤、4 枚强调色快选、页内展开/收起完整 `WorkbenchThemeSwitcherPanel`（零弹窗）、`MergeSemantics` + `Semantics(button, selected, enabled)` + `liveRegion`。
   - **T3**：`prefab_shell_wiring.dart` 在 `WorkbenchThemeHost` 下实时响应 `lightStudio` / `highContrastDark` / `highContrastLight` 与自定义强调色，并在传统 `EditingBayTokens.themeData()` 下保持 100% 原深色专业版色值。
   - **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、`>=48×48dp` 触控热区、零弹窗。
   - **T5**：静态红线守卫（Web-safe 零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`studio_sdk.dart`、零 `DateTime.now`/`Timer.`、零 `showDialog`/`AlertDialog`/`showModalBottomSheet`、零硬编码 `Color(0x...)`、零「剪映式」用户界面文案、不可关闭诚实声明）。
