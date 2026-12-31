# Slice M44 Plan R1: LocaleAccessibilityPanel 剪映式深色无障碍与多语言/RTL 面板打磨

- **日期**：2026-12-31
- **负责助手**：`@美术设计`
- **工作区 / 分支**：`/workspace/studio-art-m44-locale-a11y-polish-20261231` · `art/m44-locale-a11y-polish-20261231`
- **基线**：`origin/feat/studio-foundation-20261125`（最新主线基线 `986e8091`）
- **状态**：代码 R2 完成（纯 RED `M44_PURE_RED_EXIT_CODE=1` → GREEN `No issues found!` + 4 文件串行回归 `18/18 All tests passed!`，待 4/4 独立只读复测）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：
  1. Undo/Redo
  2. Agent 时间线路由
  3. 跨端工程互通与归档
  4. 后台任务中心
  5. 全量测试
- **组 B（其余总清单）**：
  6. 时间线预览与导出一致 PEC
  7. 美术设计与商业化 UI 工作台
  8. 音频/字幕/跨端三条专项线收口
  9. 六端全量可视化交互测试
- **本切片推进项**：直接推进 **组 B 第 7 项（美术设计与商业化 UI 工作台）**，聚焦商业化多语言/RTL/高对比度/减少动效/字号缩放控制面板 `packages/studio_editor_ui/lib/locale_accessibility_panel.dart`（`LocaleAccessibilityPanel`），落实 2026-12-01 与 2026-12-24 剪映（CapCut / Jianying）深色控制面板、全控件无障碍语义与诚实边界对齐。

## 二、目标与剪映（CapCut / Jianying）交互对齐
对 `packages/studio_editor_ui/lib/locale_accessibility_panel.dart` 进行原位剪映式深色工作台视觉、语义无障碍与诚实边界打磨：
- **零新增 import**（维持既有 5 条 import），100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`package:studio_sdk/studio_sdk.dart`。
- **剪映深色无障碍控制面板对齐**：
  1. **100% 兼容既有构造与全部既有 Key**：完整保留 `LocaleAccessibilityPanel` 构造签名及全部既有 Key，并在 `LocaleAccessibilityPanel` 上静态公开 11 组 Key 与 2 组工厂函数：`panelKey`（`locale-accessibility-panel`）、`shortcutScopeKey`（`a11y-shortcut-scope`）、`honestyBadgeKey`（`i055-honesty-badge`）、`rtlIndicatorKey`（`i055-rtl-indicator`）、`liveRegionKey`（`a11y-live-region`）、`rtlPreviewKey`（`i055-rtl-preview`）、`highContrastKey`（`i055-high-contrast`）、`reduceMotionKey`（`i055-reduce-motion`）、`playPauseKey`（`i055-play-pause`）、`exportStatusKey`（`i055-export-status`）、`shortcutCheatsheetKey`（`i055-shortcut-cheatsheet`）、`localeKeyFor(StudioUiLocale)`（`i055-locale-${locale.bcp47}`）、`textScaleKeyFor(double)`（`i055-text-scale-$scale`）。
  2. **剪映深色抗锯齿承载与纯内联交互**：面板外层升级为 `Material(type: MaterialType.transparency, clipBehavior: Clip.antiAlias)` + `EditingBayTokens` 令牌，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
  3. **无障碍 `Semantics(liveRegion: true)`**：保留既有 `liveRegionKey`（`a11y-live-region`），并为 `honestyBadgeKey`（`i055-honesty-badge`）与 `rtlIndicatorKey`（`i055-rtl-indicator`）补齐 `Semantics(liveRegion: true)`，形成 3 处动态播报面。
  4. **统一多语言/字号/开关/快捷动作语义与触控热区**：语言切换按钮、字号缩放按钮、高对比度/减少动效开关及播控/导出状态演示按钮统一包裹 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)`（既有 Key 保留在交互控件本体上），全视口触控热区 `>=48×48dp`（`EditingBayTokens.minTouch`）。
  5. **6 项永久诚实锁与零时钟确定性摘要**：静态公开 `permanentHonestyLocks`（`i055Claimed=false`、`marketedLanguageQualityClaimed=false`、`burnsCaptionsIntoFrame=false`、`directRtcAvailable=false`、`verifiedOnCloudLinuxOnly=true`、`sixPlatformVerified=false`）与零时钟 `buildDeterministicLocaleA11ySummary(EditorLocaleA11yController controller)`，零 `DateTime.now`/`Timer.`。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/locale_accessibility_panel.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/locale_accessibility_panel_m44_20261231_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-31-slice-m44-locale-accessibility-panel-polish.md`（本规划文档）

与最新主线 `986e8091` 及在途切片（C34 `61280699` / 节目画布直接操控 `352dfa94` / PEC 音频倒放定格线）**零文件冲突**；不触碰字幕导出、音频 underrun、跨端协议/schema v9、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1**：11 组静态公开 Key + 2 组工厂函数与既有 Key 一致 + 外层 `Material(clipBehavior: Clip.antiAlias)` + 3 处 `Semantics(liveRegion: true)` 验证。
- **T2**：语言按钮、字号按钮、高对比度/减少动效开关与播控/导出状态按钮暴露 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 热区，点击后状态同步切换。
- **T3**：6 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicLocaleA11ySummary` 幂等性验证。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗。
- **T5**：静态 Web-safe、维持 5 条 import、红线（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）与 `Clip.antiAlias` / `MergeSemantics` / 6 项诚实锁守卫。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/locale_accessibility_panel_m44_20261231_test.dart`（新增）
  2. `test/locale_accessibility_panel_m12_20261225_test.dart`
  3. `test/locale_accessibility_panel_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、I-055 认证通过、商业化多语言翻译质量认证、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@美术设计` | `docs/plans/2026-12-31-slice-m44-locale-accessibility-panel-polish.md` 全文 | 无（新建文档） | 基于主线 `986e8091` 初版规划 R1：对齐剪映深色无障碍与多语言/RTL 控制面板、`Material(clipBehavior: Clip.antiAlias)`、3 处 `liveRegion`、`MergeSemantics`、`>=48×48dp` 热区、6 项诚实锁与 T1–T5 矩阵 | 初版提审（待 4/4 R1 审查） |
| 2026-12-31 | R2 | `@美术设计` | `lib/locale_accessibility_panel.dart`、`test/locale_accessibility_panel_m44_20261231_test.dart`、`docs/plans/2026-12-31-slice-m44-locale-accessibility-panel-polish.md` | R1 规划齐 4/4 通过前零代码改动 | 按纯 RED (`M44_PURE_RED_EXIT_CODE=1`) → GREEN 完成 11 组静态公开 Key + 2 组工厂函数、`Material(type: MaterialType.transparency, clipBehavior: Clip.antiAlias)`、3 处 `liveRegion`、`MergeSemantics`、`>=48×48dp` 热区、6 项诚实锁与零时钟摘要；`flutter analyze --no-pub` 零告警，4 文件串行回归 `18/18 All tests passed!` | 代码提审（待 4/4 独立只读复测） |
