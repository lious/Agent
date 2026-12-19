# P2-2 UI Batch 33 纯文档规划：Windows 独立平台配置与 Web 响应式补充（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划（零产品代码、零测试代码，待四方审阅齐 4/4 后再基于届时最新主线开独立编码分支进入先红后绿 TDD 编码）。
> **基线**：`56725be7`（规划提交 `e3f95df3` 实际父提交 `55f592a2`，编码基线已同步至 `56725be7`）（`feat/studio-foundation-20261125`）。隔离工作区 `/workspace/studio-art-ui-batch33-p2-windows-web-ux-plan-20261219`，分支 `art/ui-batch33-p2-windows-web-ux-plan-20261219`，`remote.origin.pushurl = DISABLED`，未推送、未合入。
> **来源**：`docs/studio/plan/global-art-ui-gap-audit-20261219.md` §5 与 §7 P2 第 9 项（Windows 独立平台配置；Web 响应式补充，低优先级但不删除）。
> **诚实口径**：仅限云端 Linux 本机 Flutter Widget / 单元测试验证口径（通过 `TargetPlatform.windows` / `isWeb: true` / 视口宽度覆盖参数进行确定性逻辑与布局验证）；**不宣称** Windows / Web / macOS / iOS / Android 真机验收、直接 RTC 可用或商店发行完成。

---

## 1. 现状与缺口（基于 `a23838ea` 实码核实）

1. **Windows 桌面复用 `linuxDesktop` 配置（`packages/studio_editor_ui/lib/studio_platform_ux.dart:10–15, 211–261`）**：
   - `StudioPlatformUxKind` 当前仅有 4 个枚举值：`macOSDesktop`、`linuxDesktop`、`webDesktop`、`mobileCompact`。
   - `StudioPlatformUxProfile.resolve` 在 `target == TargetPlatform.windows` 时落入 `StudioPlatformUxKind.linuxDesktop`，导致：
     - `studioPlatformForUx`（`packages/studio_editor_ui/lib/phase7_model_runtime_settings.dart:11–17`）把 Windows 误映射为 `runtime.StudioPlatform.linux`（丢弃了 `runtime.StudioPlatform.windows` 的 `AcceleratorProfile`）；
     - `ClosedItemsPlatformX.resolve`（`packages/studio_editor_ui/lib/closed_items_entry_shell.dart:38–64`）必须依赖额外 `targetPlatform` 旁路才能区分 Windows 与 Linux；
     - 缺少 Windows 独立平台视觉/交互差异配置（如平台显示标签、窗口控制区与快捷键修饰符语义 `Ctrl` vs `⌘`、菜单栏/工具栏间距密度与 `DesktopInteractionPlatform.windows` 一致性）。
2. **Web 窄屏 / 中屏响应式补充缺失（`packages/studio_editor_ui/lib/studio_platform_ux.dart:205–298`）**：
   - 当 `isWeb == true` 且视口宽度 `< mobileCompactBreakpoint`（720px，如浏览器半屏/移动端浏览器）时，`resolve` 直接退化为 `StudioPlatformUxKind.mobileCompact`，导致 `showWebBrowserDraftBanner` 变为 `false`、`draftStorageLabel` 退化为 `'本机草稿'`，丢失了「浏览器草稿（IndexedDB）」的诚实存储提示；
   - Web 在 `narrow`（720–960px）与 `medium`（960–1280px）视口下缺少显式的响应式分栏/提示条适配辅助属性，低优先级但不可删除 Web 支持。

---

## 2. 方案对比与选型

| 方案 | 做法 | 优缺点 | 结论 |
|---|---|---|---|
| **方案 A（选定）** | 1) 在 `StudioPlatformUxKind` 新增 `windowsDesktop`，在 `StudioPlatformUxProfile.resolve` 显式匹配 `TargetPlatform.windows -> StudioPlatformUxKind.windowsDesktop`（绑定 `ix.DesktopInteractionPlatform.windows`、`usesMetaModifier: false`、独立平台标签与窗口控制侧边语义），并同步补全仓库内全部 3 处 `switch`（`studio_platform_ux.dart`、`closed_items_entry_shell.dart`、`phase7_model_runtime_settings.dart`）；<br>2) 在 `StudioPlatformUxProfile` 补充 `isWebHost` 与 Web 响应式辅助属性（`isWeb == true` 且宽度 `< 720` 时仍保持 `mobileCompact` 触控布局，同时保留 `showWebBrowserDraftBanner: true` 与 `draftStorageLabel: '浏览器草稿（IndexedDB）'`），并新增轻量纯 Flutter 组件 `WebResponsiveStatusBanner`（纯 `EditingBayTokens`、内联零弹窗、`>= 48×48dp` 触控区、仅在 `showWebBrowserDraftBanner == true` 时显示且附带诚实口径提示）。 | 零破坏既有 4 平台配置与所有旧测试；3 处 `switch` 全覆盖无遗漏；与 P2-1 UI Batch 32（`ae5a5320`）、XD10 Batch 30、PEC G33/G34 零文件交集。 | **采用** |
| 方案 B | 不加 `StudioPlatformUxKind.windowsDesktop`，继续在各处散落 `if (targetPlatform == TargetPlatform.windows)` 补丁。 | 仍无法解决 `studioPlatformForUx` 与 `forKind` 失真问题，后续多端维护成本高。 | 拒绝 |

---

## 3. 详细设计与边界（仅编码阶段修改，本提交零代码）

### 3.1 `packages/studio_editor_ui/lib/studio_platform_ux.dart`
- `StudioPlatformUxKind` 新增枚举值 `windowsDesktop`（保留原 4 项不变）。
- `StudioPlatformUxProfile` 新增只读字段（全部提供安全默认值，不破坏既有构造调用）：
  - `bool isWebHost`（默认 `false`；`webDesktop` 或 `resolve(isWeb: true)` 时为 `true`）；
  - `String platformDisplayLabel`（`macOSDesktop`: `'macOS 桌面'`，`windowsDesktop`: `'Windows 桌面'`，`linuxDesktop`: `'Linux 桌面'`，`webDesktop`: `'Web 桌面'`，`mobileCompact`: `isWebHost ? 'Web 紧凑视口' : '移动端紧凑'`）；
  - `bool windowControlsOnTrailingEdge`（`macOSDesktop`: `false` 左侧交通灯；`windowsDesktop`/`linuxDesktop`/`webDesktop`/`mobileCompact`: `true`）。
- `StudioPlatformUxProfile.resolve`：
  - `compactOs || compactWidth` -> `StudioPlatformUxKind.mobileCompact`（当 `web == true` 时显式透传 `isWebHost: true`，保持 `showWebBrowserDraftBanner: true`、`draftStorageLabel: '浏览器草稿（IndexedDB）'` 与 `showLocalDraftDirectory: false`）；
  - 否则 `web` -> `StudioPlatformUxKind.webDesktop`；
  - 否则 `target == TargetPlatform.macOS` -> `StudioPlatformUxKind.macOSDesktop`；
  - 否则 `target == TargetPlatform.windows` -> `StudioPlatformUxKind.windowsDesktop`；
  - 否则 -> `StudioPlatformUxKind.linuxDesktop`。
- `StudioPlatformUxProfile.forKind(StudioPlatformUxKind.windowsDesktop)`：
  - `interactionPlatform: interaction ?? ix.DesktopInteractionPlatform.windows`；
  - `usesMetaModifier: false`（`primaryModifierLabel == 'Ctrl'`）；
  - `showDesktopPointerSplitters: true`、`showShortcutBadges: true`、`showBottomNavigation: false`、`useLargeTouchCtas: false`、`showLocalDraftDirectory: true`、`showLocalModelAndHardwareCapabilities: true`、`showWebBrowserDraftBanner: false`、`showCrossDeviceHandoff: true`、`stowNativeOnlyCapabilitiesInSettings: false`、`draftStorageLabel: '本地草稿目录'`、`windowControlsOnTrailingEdge: true`。

### 3.2 同步补全其余 2 处 `StudioPlatformUxKind` 穷尽分支
- `packages/studio_editor_ui/lib/closed_items_entry_shell.dart`：`ClosedItemsPlatformX.resolve` 中 `StudioPlatformUxKind.windowsDesktop => ClosedItemsPlatform.windows`。
- `packages/studio_editor_ui/lib/phase7_model_runtime_settings.dart`：`studioPlatformForUx` 中 `StudioPlatformUxKind.windowsDesktop => runtime.StudioPlatform.windows`。

### 3.3 新增 `packages/studio_editor_ui/lib/web_responsive_status_banner.dart`（纯 Flutter/Dart，Web 安全）
- 仅在 `profile.showWebBrowserDraftBanner == true` 时渲染内联精简条（否则返回 `SizedBox.shrink()`）：
  - 展示 `profile.platformDisplayLabel` + `profile.draftStorageLabel`（`浏览器草稿（IndexedDB）`）+ 当前响应式宽度档位（`layoutWidthFor(width)`：`宽屏`/`中屏`/`窄屏`/`紧凑`）；
  - 提供可折叠展开按钮（`>= 48×48dp`、`Semantics` 语义标签、内联展开零弹窗），展开后展示 Web 浏览器本地能力边界与诚实口径（非本地文件系统直写、未完成六端真机验收）；
  - 全量使用 `EditingBayTokens`，零硬编码 `Color(0x...)`，零 `dart:io`/`dart:ffi`/`package:studio_sdk/studio_sdk.dart`/`package:flutter/material.dart`（仅 `package:material_ui/material_ui.dart`）。
- 在 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart` 仅在 `profile.showWebBrowserDraftBanner` 启用处挂载 `WebResponsiveStatusBanner`（不影响桌面端 macOS / Windows / Linux 与移动端原生布局）。

### 3.4 红线与零交集声明
- 零触碰：`packages/studio_editor_ui/lib/studio_editor_ui.dart` barrel、`professional_workbench_panels.dart`（与 P2-1 UI Batch 32 `ae5a5320` 零文件冲突）、28 个既有 strip、音频域、字幕导出域（外挂零烧录/`CaptionStore`）、跨端域（XD10 Batch 30）、PEC G33/G34、`schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/` 与冻结测试。

---

## 4. 先红后绿 TDD 测试矩阵（编码阶段执行，纯云端 Linux 本机口径）

新增 `packages/studio_editor_ui/test/windows_web_platform_ux_20261219_test.dart`：
- **T1（Windows 独立平台解析与三处映射）**：`StudioPlatformUxProfile.resolve(targetPlatform: TargetPlatform.windows, isWeb: false, width: 1280)` 返回 `windowsDesktop`、`DesktopInteractionPlatform.windows`、`usesMetaModifier == false`、`primaryModifierLabel == 'Ctrl'`、`windowControlsOnTrailingEdge == true`；`studioPlatformForUx(windowsDesktop) == StudioPlatform.windows`；`ClosedItemsPlatformX.fromUx(windowsDesktop) == ClosedItemsPlatform.windows`。
- **T2（Web 宽屏 / 窄屏 / 紧凑视口响应式与诚实草稿标签）**：`resolve(isWeb: true, width: 1280)` -> `webDesktop` + `isWebHost == true` + `showWebBrowserDraftBanner == true`；`resolve(isWeb: true, width: 390)` -> `mobileCompact` + `isWebHost == true` + `showWebBrowserDraftBanner == true` + `draftStorageLabel == '浏览器草稿（IndexedDB）'` + `useLargeTouchCtas == true`；`WebResponsiveStatusBanner` 在 390×844 / 800×600 / 1280×800 下零溢出且交互按钮 `>= 48×48dp`。
- **T3（桌面端 macOS / Linux / Windows 零干扰）**：在 `macOSDesktop`、`windowsDesktop`、`linuxDesktop` 下 `WebResponsiveStatusBanner` 返回空占位（`SizedBox.shrink`），且既有 `EditingBayTokens` / 断点逻辑不变。
- **T4（静态门禁与既有回归）**：新增文件及 diff 新增行零 `Color(0x...)`、零 `dart:io`/`dart:ffi`、零 `studio_sdk.dart`、零 `flutter/material.dart`、零弹窗/抽屉；`dart analyze` 零告警；回归既有平台/紧凑壳测试（`compact_responsive_drawer_20261219_test.dart`、`closed_items_wiring_test.dart` 等）。

---

## 5. 自审清单

- [x] 已实码核验 `studio_platform_ux.dart`、`closed_items_entry_shell.dart`、`phase7_model_runtime_settings.dart` 全部 3 处 `StudioPlatformUxKind` 分支，零虚构接口。
- [x] 仅限云端 Linux 本机 Widget / 单元测试口径，不宣称 Windows/Web 六端真机验收或直接 RTC 可用。
- [x] 与 P2-1 UI Batch 32（`ae5a5320`）、XD10 Batch 30（`a5a71b64`）、PEC G33/G34、barrel、schema v9 与冻结测试零文件交集。
- [x] 本提交纯文档、零代码、`push=DISABLED`、未推送。

---

## 6. 修改记录

- **R1（2026-12-19 规划初版）**：基于 `a23838ea` 起草 P2-2 UI Batch 33 纯文档规划（Windows 独立平台配置 + Web 响应式补充），送四方审阅。

## 6. R2 编码与实证记录（2026-12-19，基线 `56725be7`）

- **隔离工作区 / 分支 / 基线**：`/workspace/studio-art-ui-batch33-p2-windows-web-ux-code-20261219` / `art/ui-batch33-p2-windows-web-ux-code-20261219` / `56725be7`（`remote.origin.pushurl = DISABLED`，未推送）。
- **先红后绿 TDD**：
  - **RED**：先提交 `packages/studio_editor_ui/test/windows_web_platform_ux_20261219_test.dart`（T1–T3），执行 `flutter test --no-pub test/windows_web_platform_ux_20261219_test.dart` 确证因缺少 `windowsDesktop`、`isWebHost`、`windowControlsOnTrailingEdge`、`platformDisplayLabel` 及 `web_responsive_status_banner.dart` 编译先红失败（`RED_EXIT=1`）；
  - **GREEN**：实现 `studio_platform_ux.dart`、`closed_items_entry_shell.dart`、`phase7_model_runtime_settings.dart`、`web_responsive_status_banner.dart` 与 `studio_desktop_shell_app.dart` 最小挂载（并在 `WebResponsiveStatusBanner` 使用 `'存储：${widget.profile.draftStorageLabel}'` 避免与 `CreationHubScreen` 既有 `creation-hub-web-banner` 精确文本冲突）。
- **云端 Linux 本机复测结果（仅限云端 Linux 本机 Flutter Widget/单测口径；不宣称 Windows / macOS / Web / iOS / Android 真机验收）**：
  - **T4 静态门禁**：`web_responsive_status_banner.dart` 与 `windows_web_platform_ux_20261219_test.dart` 对 `dart:io`/`dart:ffi`/`package:studio_sdk/studio_sdk.dart`/`Color(0x`/`showDialog`/`AlertDialog`/`\bDialog\b`/`showModalBottomSheet`/`package:flutter/material.dart` 均为 **`STATIC_GATE_0_HITS`**；
  - **`dart analyze`**（本次改动及新增全部 6 个 `.dart` 文件）：**`No issues found!`**；
  - **`flutter test --no-pub`**（本批 `windows_web_platform_ux_20261219_test.dart` + `studio_platform_ux_test.dart` + `compact_responsive_drawer_20261219_test.dart` + `phase7_ai_runtime_assembly_test.dart` + `catalog_scenario_0621_web_test.dart`）：**32/32 全绿（`+32: All tests passed!`）**。
- **边界核实**：零触碰 `studio_editor_ui.dart` barrel、`EditingBayTokens` 数值与对比度矩阵、`studio_document/`、`studio_sdk/`、`studio_peer_*`、`native/`、音频域、字幕导出域、schema v9、`LICENSE.core`、`docs/implementation/` 及冻结测试。
