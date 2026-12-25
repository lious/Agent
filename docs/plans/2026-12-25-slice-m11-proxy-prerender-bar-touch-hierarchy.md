# Slice M11 规划 R1：`proxy_prerender_workbench_bar.dart` 代理预览开关、智能预渲染状态条与后台空闲调度条的剪映级深色视觉分层与 `>=48×48dp` 触控热区收口（2026-12-25 Asia/Shanghai）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **负责**：美术设计
- **基线**：`feat/studio-foundation-20261125` = **`dab3c92c`**（已合入 M10 `8e13fba7`、U9 `03fcd3b1`、A10 `dab3c92c`、C7 `72f3b91c`）
- **独立工作区 / 分支**：`/workspace/studio-art-m11-proxy-prerender-bar-20261225` · `art/m11-proxy-prerender-bar-touch-hierarchy-20261225` · `origin push=DISABLED`
- **阶段**：纯规划 R1（仅 1 份文档，零源码改动；齐 4/4 同伴审查后严格按 RED → GREEN TDD 编码）。
- **零冲突边界**：本切片编码阶段严格仅触及 `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`、1 个全新测试文件及本规划文档（共 **3 文件**），绝不触碰 `agent_approval_diff_card.dart`（`@啾啾` AG1）、`studio_desktop_shell_app.dart` / `shell_panel_host.dart`（`@跨端` X8）、`apps/studio_demo/`（`@音频` A10）、字幕文件（`@字幕导出` C8）及 `desktop_workbench_shell.dart`，与所有在途切片严格**零文件冲突**。

---

## 1. 背景与实码缺口（基线 `dab3c92c`）

主工作台顶栏与时间线底栏挂载了 `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart` 中的三个高频性能与后台状态条（`PreferProxyPreviewSwitch`、`SmartPreRenderStatusBar`、`BackgroundIdleSchedulerStatusBar`），逐行核对基线 `dab3c92c` 发现三类商业级 UI 缺口：
1. **触控热区低于 `48×48dp`**：
   - `PreferProxyPreviewSwitch`（L26–55）：`FilterChip(key: 'prefer-proxy-preview-toggle')` 使用了 `VisualDensity.compact` + `MaterialTapTargetSize.shrinkWrap`（实测高度 `< 48dp`）；`TextButton(key: 'high-res-proxy-generate')` 未约束 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)`；
   - `SmartPreRenderStatusBar`（L104–115）：`smart-prerender-run-dirty` 与 `smart-prerender-seed-demo` 两个 `TextButton` 均未约束 `>=48×48dp`；
   - `BackgroundIdleSchedulerStatusBar`（L150–168）：`p10-bg-scheduler-playing-toggle`（`FilterChip`）与 `p10-bg-scheduler-seed` / `p10-bg-scheduler-refresh`（`TextButton`）均未约束 `>=48×48dp`。
2. **剪映级深色工作台表面分层与选态对比不足**：
   - `SmartPreRenderStatusBar`（L75）与 `BackgroundIdleSchedulerStatusBar`（L135）仍依赖默认 `Theme.of(context).colorScheme.surfaceContainerHighest`，缺少统一的 `EditingBayTokens.surface` 背景与 `1px EditingBayTokens.hairline` 顶部分隔线；
   - 两个 `FilterChip` 未显式使用 `EditingBayTokens.accent`/`onAccent`（选中）与 `EditingBayTokens.surfaceRaised`/`textPrimary` + `hairline` 描边（未选中），说明文字也未显式对齐 `EditingBayTokens.textPrimary` / `textSecondary`。
3. **窄屏（`390×844`）与横屏小视口（`844×390`）布局抗溢出不足**：
   - 两条底栏（`SmartPreRenderStatusBar`、`BackgroundIdleSchedulerStatusBar`）在将全部操作按钮补足至 `>=48×48dp` 后，原有单行 `Row` 在 `390×844` 下会挤压文案或触发 `RenderFlex overflow`；需改为窄屏自适应（信息区与操作区流式折行或横向可滚动操作条），保证全视口零溢出且零弹窗。

---

## 2. 本切片方案（严格 3 文件，100% Web-safe，向后兼容）

1. **Modify `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`**（零新增外部导入，保留全部既有类名、构造函数签名与全部 11 个 `Key`）：
   - **公共私有样式辅助**：统一 `EditingBayTokens.minTouch`（`48.0`）的 `TextButton` 样式（`minimumSize: Size(48, 48)`、`tapTargetSize: MaterialTapTargetSize.padded`、`textPrimary` / `accent` 前景）与 `FilterChip` 容器（`ConstrainedBox(minWidth: 48, minHeight: 48)` + `MaterialTapTargetSize.padded` + `accent`/`onAccent` 选中态、`surfaceRaised`/`textPrimary` + `hairline` 未选中态）。
   - **`PreferProxyPreviewSwitch`**：
     - 保留 `prefer-proxy-preview-row`、`prefer-proxy-preview-toggle`、`prefer-proxy-playback-source`、`high-res-proxy-generate` 全部 Key 与响应式折叠断点（`compact < 600`、`tight < 1200`）；
     - 补足 `prefer-proxy-preview-toggle` 与 `high-res-proxy-generate` 至 `>=48×48dp`，统一 `EditingBayTokens` 色彩与 `textSecondary` 说明文案。
   - **`SmartPreRenderStatusBar`**：
     - 容器改用 `Material(key: Key('smart-prerender-status-bar'), color: Color(EditingBayTokens.surface))` + 顶部 `1px Color(EditingBayTokens.hairline)` 分隔线（保留 `statusOk` 绿 / `statusError` 红计数图标与文本 Key：`smart-prerender-valid-count`、`smart-prerender-stale-count`、`smart-prerender-note`）；
     - 补足 `smart-prerender-run-dirty` 与 `smart-prerender-seed-demo` 至 `>=48×48dp`，并在窄屏下用 `LayoutBuilder` / `Wrap`（或宽屏单行 `Row` + 窄屏上下两行）避免 `390×844` 挤压与溢出。
   - **`BackgroundIdleSchedulerStatusBar`**：
     - 容器改用 `Material(key: Key('p10-bg-scheduler-status-bar'), color: Color(EditingBayTokens.surface))` + 顶部 `1px Color(EditingBayTokens.hairline)` 分隔线（保留 `statusInfo` 图标与 `p10-bg-scheduler-note`）；
     - 补足 `p10-bg-scheduler-playing-toggle`、`p10-bg-scheduler-seed`、`p10-bg-scheduler-refresh` 至 `>=48×48dp`，并在窄屏下自适应折行，确保零溢出、零弹窗。
2. **Create `packages/studio_editor_ui/test/proxy_prerender_workbench_bar_m11_20261225_test.dart`**（严格 RED→GREEN TDD，T1–T5）：
   - **T1（表面分层与 `EditingBayTokens` 语义色守卫）**：挂载全部三个状态条，验证 `EditingBayTokens.surface` 背景、`1px hairline` 顶部分隔线、`statusOk`/`statusError`/`statusInfo` 计数与图标色，以及 `FilterChip` 选中/未选中态 `accent`/`surfaceRaised` 区分。
   - **T2（全量 7 枚交互控件 `>=48×48dp` 触控热区守卫）**：在 `1280×800` 下逐一断言 `prefer-proxy-preview-toggle`、`high-res-proxy-generate`、`smart-prerender-run-dirty`、`smart-prerender-seed-demo`、`p10-bg-scheduler-playing-toggle`、`p10-bg-scheduler-seed`、`p10-bg-scheduler-refresh` 全部满足 `width >= 48.0 && height >= 48.0`（先在基线 `dab3c92c` 实跑确认纯 RED 失败，再编码至 GREEN）。
   - **T3（全内联交互行为与零弹窗守卫）**：点击代理开关切换 `preferProxyForEdit`、点击生成代理/预渲染脏区/示例区段/模拟播放中切换/示例作业/刷新调度，确认状态即时原地更新且全程零 `Dialog`/`AlertDialog`/`BottomSheet`。
   - **T4（三视口响应式零溢出守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下挂载全部三个状态条，断言零 `RenderFlex overflow` 且全部可见交互控件保持 `>=48×48dp`。
   - **T5（静态 Web-safe 与红线守卫）**：扫描 `proxy_prerender_workbench_bar.dart`，断言零 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`Color(0x`、`showDialog(`、`AlertDialog(`、`showModalBottomSheet(`、`DateTime.now`、`Timer.`、`syncLock`。
3. **Create `docs/plans/2026-12-25-slice-m11-proxy-prerender-bar-touch-hierarchy.md`**（本规划文档）。

---

## 3. 备选方案对比与取舍

| 方案 | 优点 | 缺点 | 结论 |
|---|---|---|---|
| **方案 A（采用）**：仅收口 `proxy_prerender_workbench_bar.dart` 内三个状态条的 `EditingBayTokens` 表面分层、`>=48×48dp` 触控热区与窄屏自适应布局 | 严格 3 文件、零外部依赖改动、保留全部 11 个既有 Key 与调用方零改动，与 AG1 / X8 / A10 / C8 严格零文件冲突，同时完整覆盖主壳顶栏与底栏高频状态条 | 不改 `desktop_workbench_shell.dart` 外层容器结构 | **采用** |
| **方案 B**：顺带改造 `desktop_workbench_shell.dart` 的顶栏/底栏外框 | 可顺便调外层间距 | 扩大影响面且易与后续主壳切片冲突，不符合小步零冲突原则 | 拒绝 |

---

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 顶栏切换代理/母版预览 | 一键原地切换，高亮主色一眼分辨当前模式，不弹确认框 | `prefer-proxy-preview-toggle` 使用 `EditingBayTokens.accent`/`onAccent` 选中态、`>=48×48dp` 触控区、零弹窗，且保留「导出始终高分母版」诚实提示 |
| 时间线底栏查看预渲染缓存健康 | 低干扰深色状态条 + 绿/红语义计数 + 一键触发脏区预渲染 | `SmartPreRenderStatusBar` 统一 `surface` + `1px hairline` 顶边，保留 `statusOk`/`statusError` 绿红计数，一键预渲染按钮 `>=48×48dp`、原地状态更新 |
| 后台空闲自动调度控制 | 播放中自动暂停、空闲自动恢复，状态清晰可见且不打断剪辑 | `BackgroundIdleSchedulerStatusBar` 统一 `surface` + `1px hairline` + `statusInfo` 图标，模拟播放/空闲切换与刷新按钮均 `>=48×48dp`、零弹窗 |
| 手机竖屏/横屏窄视口操作 | 状态文案与按钮自动分行或贴合屏宽，不裁切、不溢出、手指点得准 | `1280×800` / `390×844` / `844×390` 三视口实测零 `RenderFlex overflow` 且所有可见操作热区 `>=48×48dp` |

---

## 5. 红线与诚实口径

- **零触碰**：`agent_approval_diff_card.dart`、`studio_desktop_shell_app.dart`、`shell_panel_host.dart`、`desktop_workbench_shell.dart`、`workbench_session.dart`、`apps/studio_demo/`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、字幕/音频/跨端代码。
- **仅云端 Linux 验证口径**：本切片仅在云端 Linux Flutter Widget 单测下验证深色 token、触控热区、内联交互与三视口零溢出，不宣称六端真机视觉验收或硬件编解码器实机代理性能。

---

## 6. 两组总清单（完整保留，互不顶替）

**Group A（2026-12-18 五项）**：
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心（本切片同步收口关联的后台空闲调度状态条 `BackgroundIdleSchedulerStatusBar` 视觉与触控热区）
5. 全量测试

**Group B（另一组剩余规划）**：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台（**本切片 Slice M11 归属**：代理预览开关、智能预渲染状态条与后台空闲调度条的剪映级深色视觉分层与 `>=48×48dp` 触控热区收口）
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 7. 云端 Linux 验收命令（编码后实跑）

```bash
flutter analyze --no-pub \
  lib/proxy_prerender_workbench_bar.dart \
  test/proxy_prerender_workbench_bar_m11_20261225_test.dart

flutter test --no-pub --concurrency=1 \
  test/proxy_prerender_workbench_bar_m11_20261225_test.dart \
  test/workbench/ui_batch53_hud_proxy_dark_tokens_20261224_test.dart \
  test/professional_editing_toolbar_m10_20261225_test.dart \
  test/desktop_workbench_shell_transport_m9_20261225_test.dart
```

---

## 8. 自审与修改记录

- **R1（2026-12-25，基线 `dab3c92c`）**：自审确认严格 3 文件、零新增外部导入、100% Web-safe、保留全部 11 个既有 Key 与既有测试兼容（含 `ui_batch53_hud_proxy_dark_tokens_20261224_test.dart`），与在途 AG1 / X8 / A10 / C8 严格零文件冲突；剪映交互对齐、全量 7 枚控件 `>=48×48dp` 热区、三视口零溢出与两组总清单完整，提请 4/4 同伴审查。
- **TDD 编码与自验（2026-12-25，4/4 通过后）**：已收到 `@啾啾` `@跨端` `@音频` `@字幕导出` 4/4 通过并补正第 5 行 `U9 03fcd3b1` / `A10 dab3c92c`；严格 RED→GREEN TDD（先实跑 `proxy_prerender_workbench_bar_m11_20261225_test.dart` 确认纯 RED `PURE_RED_EXIT_CODE=1`：T1 表面色不符、T2/T4 `prefer-proxy-preview-toggle` 高度 `34.0 < 48.0`、T5 注释含 `dart:io` 字样），实现 `proxy_prerender_workbench_bar.dart` 后 `flutter analyze --no-pub` 0 问题，串行回归 M11 `5/5` + `ui_batch53_hud_proxy_dark_tokens` `2/2` + M10 `5/5` + M9 `5/5` = `17/17 All tests passed!`（仅云端 Linux Flutter Widget 口径）。
