# UI Batch 53 规划（R1）：预渲染状态栏与回放性能 HUD 暗色语义令牌收敛（`EditingBayTokens`）

> 范围口径：仅限云端 Linux 本机静态分析与组件单测验证；不宣称六端真机验收或全平台通过；不改 barrel、主题文件、跨端/字幕/音频域及关闭项边界。

## 1. 背景与实码锚点（基于 `cd531be7`）
全包扫描 `packages/studio_editor_ui/lib/` 非 barrel UI 控件，仅余以下 2 个文件存在 7 处浅色系 `Colors.*.shade700` 硬编码状态色（在深色剪辑台 `EditingBayTokens.surface` / `surfaceRaised` 背景上对比度不足 WCAG AA 4.5:1）：
1. `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`（5 处）：
   - L79 `Icon(Icons.bolt, ...)` 与 L84 `smart-prerender-valid-count`：`Colors.green.shade700` → `const Color(EditingBayTokens.statusOk)`
   - L87 `Icon(Icons.warning_amber, ...)` 与 L92 `smart-prerender-stale-count`：`Colors.red.shade700` → `const Color(EditingBayTokens.statusError)`
   - L139 `Icon(Icons.schedule, ...)`：`Colors.blue.shade700` → `const Color(EditingBayTokens.statusInfo)`
2. `packages/studio_editor_ui/lib/playback_perf_hud_strip.dart`（2 处）：
   - L67 `Icon(Icons.speed, ...)`：`Colors.teal.shade700` → `const Color(EditingBayTokens.accent)`
   - L145 `playback-perf-hud-prerender`：`Colors.green.shade700` → `const Color(EditingBayTokens.statusOk)`

（注：`professional_workbench_panels.dart` 中的波形示波器/RGB Parade 与字幕预览色块属视频数据可视化颜色，保持不动。）

## 2. 推荐方案 A（最小可逆，零交互/逻辑变更）
- 仅在 `proxy_prerender_workbench_bar.dart` 与 `playback_perf_hud_strip.dart` 导入 `workbench_editing_bay_theme.dart` 并将上述 7 处 `Colors.*.shade700` 替换为对应 `const Color(EditingBayTokens.*)` 高对比深色语义令牌；不改任何 Key、文案、布局结构、状态逻辑或业务回调。

## 3. 先红后绿 TDD 与验收标准
- 新增 `packages/studio_editor_ui/test/workbench/ui_batch53_hud_proxy_dark_tokens_20261224_test.dart`（使用 `package:material_ui/material_ui.dart`）：
  - **T1**：`SmartPrerenderStatusBar` 与 `BackgroundSchedulerStatusBar` 在 `EditingBayTokens.themeData()` 下 `1280×800` 与 `390×844` 零溢出，校验 5 处图标/文字精确使用 `statusOk` / `statusError` / `statusInfo`；
  - **T2**：`PlaybackPerfHudStrip` 在 `EditingBayTokens.themeData()` 下 `1280×800` 与 `390×844` 零溢出，校验 `Icons.speed` 使用 `accent`、`playback-perf-hud-prerender` 使用 `statusOk`。
- **RED**：未改生产代码前运行 T1–T2 必红（断言捕获旧 `shade700` 色值）。
- **GREEN**：替换 7 处令牌后，`dart analyze` 3 文件 `No issues found!`，T1–T2 全绿，且全包 `studio_editor_ui/lib/` 非 barrel 零 `.shade700` 硬编码。

## 4. 自审结论
- 零触碰 `studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`studio_peer_*`、`apps/`、`native/`、`schemas/`、`docs/implementation/` 与冻结测试；
- 与 PEC G49 及其他在研批次零文件重叠，随时可独立合入或回滚。

## 5. 编码阶段先红后绿实测留证（仅限云端 Linux 本机口径）
- **严格先红（RED）**：未改生产代码前运行 `ui_batch53_hud_proxy_dark_tokens_20261224_test.dart`，实测 `RUNTIME_RED_EXIT=1`（`+0 -2`，T1/T2 均在旧 `shade700` 色值断言失败）。
- **最小实现转绿（GREEN）**：
  - `proxy_prerender_workbench_bar.dart`（5 处）与 `playback_perf_hud_strip.dart`（2 处）替换为 `EditingBayTokens` 深色语义令牌；
  - `dart analyze`（3 文件）→ **`No issues found!`**；
  - `flutter test --no-pub --concurrency=1` 运行 `ui_batch53_hud_proxy_dark_tokens_20261224_test.dart` → **`2/2 All tests passed!`**（`1280×800` 与 `390×844` 零溢出）；
  - 全包非 barrel `B53_NON_BARREL_SHADE700=0_HITS`、`B53_DIFF_PURITY=0_HITS`。
