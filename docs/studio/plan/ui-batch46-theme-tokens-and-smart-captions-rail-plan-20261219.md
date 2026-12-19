# UI Batch 46 纯文档规划 R1：硬编码 UI 颜色令牌收敛、「智能字幕」右栏占位替换与 `studio_web` 编辑台主题对齐

- **基线**：`91c7ad8f`（`origin/feat/studio-foundation-20261125`）
- **目标**：消除 `packages/studio_editor_ui/lib/` 内 6 处编辑器 UI/画布控件残留的 17 个硬编码 `Color(0x...)`、替换 `desktop_workbench_shell.dart:1032–1044` 的「智能字幕」占位文案为真实可交互字幕右栏，并将 `apps/studio_web/lib/main.dart:652` 的默认浅色靛蓝主题对齐到统一深色 `EditingBayTheme.themeData()`。

## 1. 实码锚点核对（`91c7ad8f`）

1. **`packages/studio_editor_ui/lib/desktop_workbench_shell.dart:1032–1044`**
   - 现状：`case WorkbenchRightRailKind.smartCaptions:` 仅渲染一条 `ListTile(subtitle: const Text('字幕条目面占位；不映射 qaErase。'))`；
   - 协作边界：与字幕导出侧 Caption Batch 20（`captionDeliveryDiagnosticsResolver` 构造参数）位于不同区域，无重叠。
2. **`apps/studio_web/lib/main.dart:652`**
   - 现状：`_localeA11y!.themeOr(ThemeData(colorSchemeSeed: Colors.indigo))`；
   - 协作边界：与音频/跨端/字幕在 `:122` 处向 `StudioDesktopShellApp` 注入具名参数相距 530 行，零冲突。
3. **6 份纯 UI 文件的 17 处硬编码 `Color(0x...)`**（明确**保留** 3 处合法数据/无障碍色：`locale_accessibility_panel.dart:38–43` 高对比度无障碍配色、`sequence_background_rgba_strip.dart:204` 序列画布数据色、`live_caption_overlay.dart:205` RGB 位掩码）：
   - `phase6_workbench_panels.dart:29,33,34`（4 处）→ `EditingBayTokens.accent` / `surfaceRaised` / `focusRing` / `hairline`
   - `program_compositor_monitor.dart:698,710`（2 处）→ `EditingBayTokens.canvas` / `surface`
   - `inspector_speed_curve_editor.dart:478,500,507,517`（4 处）→ `EditingBayTokens.canvas` / `hairline` / `accent` / `statusWarn`
   - `preview_3d_panel.dart:224,231,235`（3 处）→ `EditingBayTokens.canvas` / `accent` / `textPrimary`
   - `keyframe_curve_mini_graph.dart:142,205,211`（3 处）→ `EditingBayTokens.canvas`（半透明遮罩 `withValues(alpha: 0.13)`）/ `statusError`
   - `live_filter_preview.dart:92`（1 处）→ `EditingBayTokens.textPrimary`

## 2. 推荐方案 A 与备选否决

- **方案 A（推荐）**：
  1. 将 `desktop_workbench_shell.dart:1032–1044` 的 `smartCaptions` 右栏替换为内联面板：保留 `Key('shell-smart-captions-rail')`、`Key('shell-smart-captions-rail-close')`（补齐 `>= 48×48dp` 触控区）与诚实边界提示（不映射 `qaErase`、非 ASR 自动覆盖、零烧录），并在 `Expanded` 中直接复用 `ProfessionalInspector(controller: session.professional, tab: '动态字幕', captionDeliveryDiagnostics: ...)`；
  2. 将 `apps/studio_web/lib/main.dart:652` 默认回退主题替换为 `EditingBayTheme.themeData()`，仍包裹在 `_localeA11y!.themeOr(...)` 内以保留高对比度无障碍切换；
  3. 将上述 6 份纯 UI 文件的 17 处硬编码 `Color(0x...)` 全部收敛为 `Color(EditingBayTokens.*)`，零改动 `workbench_editing_bay_theme.dart` 自身数值与 `studio_editor_ui.dart` barrel。
- **方案 B（否决）**：新建独立字幕编辑器与第二套主题系统——引入重复状态与与 `ProfessionalInspector` / `CaptionDeliveryDiagnosticsDock` 的分叉。

## 3. 先红后绿 TDD 矩阵（仅限云端 Linux 本机组件单测口径）

新增 `packages/studio_editor_ui/test/workbench/ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart`：
- **T1**：`DesktopWorkbenchShell` 打开 `WorkbenchRightRailKind.smartCaptions` 后，在 `390×844` 与 `1280×800` 均渲染 `shell-smart-captions-rail`、移除「字幕条目面占位」文案、直接露出 `pro-inspector-动态字幕`（含 `pro-caption-export-srt`）与 `>= 48×48dp` 关闭按钮，零溢出零 `AlertDialog`；
- **T2**：静态源码扫描断言 6 份目标纯 UI 文件的硬编码 `Color(0x...)` 命中数为 `0`，同时合法无障碍/数据色文件未被误改；
- **T3**：验证 `EditingBayTheme.themeData()` 在 `LocaleAccessibilityController.themeOr(...)` 默认关闭与高对比度开启两种状态下分别返回深色编辑台主题与高对比度主题，且 `apps/studio_web/lib/main.dart` 不再残留 `colorSchemeSeed: Colors.indigo`；
- **T4**：`390×844` 渲染 `KeyframeCurveMiniGraph`、`ProgramCompositorMonitor` 与 `Phase6` 选项卡，确认零溢出、零异常且视觉令牌生效。

## 4. 严格边界与诚实口径

- 零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_document`/`studio_sdk`/`studio_peer_*`/`native/`、字幕导出算法、音频域、跨端/RTC、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；
- 仅限云端 Linux 本机 `dart analyze` 与 `flutter test --no-pub` 口径，不宣称六端真机验收或关闭任何已关闭项。

## R2 严格先红后绿 TDD 证据（云端 Linux 本机）

1. **基线**：`f335c172`（UI Batch 45 合入后本地主线），分支 `art/ui-batch46-theme-tokens-and-smart-captions-rail-code-20261219`（`push=DISABLED`）。
2. **先红（RED）**：新增 `packages/studio_editor_ui/test/workbench/ui_batch46_theme_tokens_and_smart_captions_rail_20261219_test.dart`（T1–T4），未改源码前运行 `flutter test --no-pub`，实测 `CLEAN_RED_EXIT=1`：
   - T1 在旧占位 `字幕条目面占位；不映射 qaErase。` 处断言失败；
   - T2 在缺失 `Key('caption-delivery-diagnostics-dock')` 处断言失败。
3. **转绿（GREEN）与验证**：
   - `desktop_workbench_shell.dart`：`smartCaptions` 右栏替换为内联 `Column` + `>=48×48dp` 关闭钮 + 诚实说明 + `ProfessionalInspector(controller: session.professional, tab: '动态字幕', captionDeliveryDiagnostics: controllers.captionDeliveryDiagnostics)`（采纳 `@字幕导出` 与 `@啾啾` 建议透传诊断数据）；
   - `apps/studio_web/lib/main.dart`：`theme` 对齐 `EditingBayTokens.themeData()` 并保留 `_localeA11y?.themeOr(...)` 无障碍切换；
   - 6 份纯 UI 文件（`phase6_workbench_panels.dart`、`program_compositor_monitor.dart`、`inspector_speed_curve_editor.dart`、`preview_3d_panel.dart`、`keyframe_curve_mini_graph.dart`、`live_filter_preview.dart`）共 17 处硬编码 `Color(0x...)` 全部收敛至 `EditingBayTokens`；
   - `dart analyze` 全部 9 份改动/新增文件 `No issues found!`；
   - `flutter test --no-pub --concurrency=1`：`ui_batch46`（4/4）+ `ui_batch45`（4/4）+ `compact_responsive_drawer`（4/4）共 `12/12 All tests passed!`，`preview_3d_panel_test.dart` `4/4 All tests passed!`；
   - 静态与边界门禁：`B46_6FILES_COLOR_GATE=0_HITS`、`B46_PLACEHOLDER_GATE=0_HITS`、`B46_WEB_THEME_GATE=0_HITS`、`B46_TEST_PURITY_GATE=0_HITS`、`B46_BOUNDARY_GATE=0_HITS`。
   - 验证口径：仅限云端 Linux 本机组件单测与静态分析，未完成六端真机验收。
