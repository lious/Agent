# UI Batch 41 纯文档规划 R1：时间线核心编辑台（`pro_timeline_editor` / `pointer_timeline` / `snap_controls`）统一接入 `EditingBayTokens`

- **日期**：2026-12-19（UTC+8）
- **基线**：`5172096a`（`origin/feat/studio-foundation-20261125`）
- **分支**：`art/ui-batch41-timeline-tokens-plan-20261219`（纯文档规划，零代码改动）
- **验证口径**：仅限云端 Linux 本机静态门禁、`dart analyze` 与 `flutter test --no-pub`；不宣称六端真机或商店发行验收。

---

## 1. 背景与实码缺口（基于 `5172096a` 只读核验）

按深色剪辑台统一视觉语言规范，`packages/studio_editor_ui/lib/` 的 UI chrome 颜色应统一收口至 `EditingBayTokens`（`workbench_editing_bay_theme.dart:93`，WCAG AA ≥ 4.5:1 已审计），消除裸 `Color(0x...)` 散落。

对 `5172096a` 实码扫描发现，时间线核心三件套仍残留 **23 处**裸 `Color(0x...)`：
1. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：**12 处**（行 53, 54, 66, 109, 111, 112, 380, 386, 413, 761, 767, 780），涵盖 `FilmstripPainter`、`AudioWaveformPainter`、切点徽标、吸附参考线（`timeline-snap-guide`）与时间标尺；
2. `packages/studio_editor_ui/lib/pointer_timeline.dart`：**7 处**（行 651, 665, 672, 710, 712, 713, 741），涵盖 `_PointerPainter` 的文字、底板、网格线、幽灵轮廓、选中/未选中片段及吸附目标线；
3. `packages/studio_editor_ui/lib/snap_controls.dart`：**4 处**（行 108, 131, 135, 137），涵盖 `_SnapRuler` 的基准轴线、请求偏移线、吸附目标线与落点结果线。

已核验 `packages/studio_editor_ui/test/` 中无任何单测硬编码锁定上述 23 处十六进制色值（`NO_TEST_HEX_PINNING`）。

---

## 2. 方案 A（推荐）：原位替换至 `EditingBayTokens` 实码常量

不改动 `workbench_editing_bay_theme.dart` 既有令牌数值与 `contrastPairs` 矩阵，不改任何公开 API、构造函数签名或时间线业务/吸附/几何逻辑，仅将三份文件内的 23 处裸 `Color(0x...)` 映射为 `Color(EditingBayTokens.*)`：

### 2.1 `pro_timeline_editor.dart`（12 → 0）
| 实码行号 | 视觉元素 | 替换令牌（实码符号） |
| --- | --- | --- |
| 53–54 | `FilmstripPainter` 缩略条渐变起止色 | `Color(EditingBayTokens.surface)` / `Color(EditingBayTokens.surfaceRaised)` |
| 66 | `FilmstripPainter` 波形/轮廓折线 | `Color(EditingBayTokens.hairline)` |
| 109 / 111 / 112 | `AudioWaveformPainter` 静音 / 削波(`>=0.98`) / 正常峰值 | `Color(EditingBayTokens.disabled)` / `Color(EditingBayTokens.statusError)` / `Color(EditingBayTokens.statusOk)` |
| 380 / 386 | 切点徽标（`'切点'`）底色与前景文字 | `Color(EditingBayTokens.surfaceRaised)` / `Color(EditingBayTokens.textPrimary)` |
| 413 | `timeline-snap-guide` 吸附参考线 | `Color(EditingBayTokens.focusRing)` |
| 761 / 767 / 780 | 时间标尺刻度线 / 秒数刻度字 / 播放头与标记线 | `Color(EditingBayTokens.hairline)` / `Color(EditingBayTokens.textSecondary)` / `Color(EditingBayTokens.statusWarn)` |

### 2.2 `pointer_timeline.dart`（7 → 0）
| 实码行号 | 视觉元素 | 替换令牌（实码符号） |
| --- | --- | --- |
| 651 | `_PointerPainter._text` 标签文字 | `Color(EditingBayTokens.textPrimary)` |
| 665 | 画布底板 | `Color(EditingBayTokens.canvas)` |
| 672 | 纵向网格线 | `Color(EditingBayTokens.hairline)` |
| 710 / 712 / 713 | 幽灵拖拽框 / 选中片段 / 未选中片段 | `Color(EditingBayTokens.focusRing)` / `Color(EditingBayTokens.accent)` / `Color(EditingBayTokens.surfaceRaised)` |
| 741 | 吸附目标辅助线 | `Color(EditingBayTokens.statusWarn)` |

### 2.3 `snap_controls.dart`（4 → 0）
| 实码行号 | 视觉元素 | 替换令牌（实码符号） |
| --- | --- | --- |
| 108 | `_SnapRuler` 水平基准线 | `Color(EditingBayTokens.hairline)` |
| 131 | `requestedDelta` 原始请求位置线 | `Color(EditingBayTokens.statusError)` |
| 135 | `decision.target` 吸附目标线 | `Color(EditingBayTokens.statusWarn)` |
| 137 | `decision.delta` 最终落点线 | `Color(EditingBayTokens.accent)` |

---

## 3. 严格先红后绿 TDD 与回归矩阵

新增单测文件 `packages/studio_editor_ui/test/workbench/pro_timeline/timeline_editing_bay_tokens_20261219_test.dart`：
- **T1（静态令牌洁净度门禁测试）**：测试校验目标三份文件（`pro_timeline_editor.dart`、`pointer_timeline.dart`、`snap_controls.dart`）零残留 `Color(0x...)`（RED 阶段因当前 23 处裸色立即红灯；GREEN 阶段转绿）；
- **T2（`FilmstripPainter` & `AudioWaveformPainter` 渲染与对比度）**：在 `1280×800` 与 `390×844` 下渲染无溢出，正常/静音/削波三种波形分支均可无异常绘制，且所引用令牌均为 `EditingBayTokens` 合法常量；
- **T3（`_SnapRuler` / `SnapControls` 与 `PointerTimeline` 渲染回归）**：渲染 `SnapControls` 与 `PointerTimeline`（含普通片段、选中片段、吸附计划），验证零异常与零溢出；
- **T4（既有时间线套件全量回归）**：
  - `test/workbench/pro_timeline/pro_timeline_test.dart`
  - `test/workbench/pro_timeline/media_cache_wiring_test.dart`
  - `test/workbench/visual_track_mute_solo_header_20261217_test.dart`
  - `dart analyze` 4 份目标文件零问题；
  - 静态门禁（`Color(0x` / `Dialog` / `showModalBottomSheet` / `dart:io` / `dart:ffi` / `studio_sdk` / `DateTime.now` / `Timer.`）对 3 份目标源码 **`0 hits`**。

---

## 4. 边界声明与 R1 自审记录

- **零触碰边界**：不改 `workbench_editing_bay_theme.dart` 既有令牌值、不改 `studio_editor_ui.dart` barrel、不改 `studio_peer_ui`/`studio_peer_io`、`studio_document`/`studio_sdk`、音频/字幕导出域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；不触碰任何已关闭项（I-007 变速嵌套、烧录字幕、直连 RTC、`syncLock` 等）。
- **R1 自审修正**：
  1. 逐行对照 `5172096a` 核实了 23 处 `Color(0x...)` 精确行号与 `EditingBayTokens` 精确符号名（`statusOk` / `statusWarn` / `statusError` / `focusRing` / `hairline` / `surfaceRaised` / `disabled`）；
  2. 核实 `studio_editor_ui/test/` 无任何十六进制色值锁定（`NO_TEST_HEX_PINNING`），避免回归误伤；
  3. T1 使用纯 Widget + 文件静态门禁前确认测试文件本身用 `package:material_ui/material_ui.dart`（不引入 deprecated `package:flutter/material.dart`），并保证被测 `lib/` 保持零 `dart:io`。

---

## R2 编码交付与实证记录（2026-12-19，基线 `9633b679`）

### 4/4 边界确认补充记录
- 因 `pointer_timeline.dart` 与 `snap_controls.dart` 为 `part of 'studio_editor_ui.dart';`，经四方（跨端、啾啾、音频、字幕导出）4/4 同意，仅在 `packages/studio_editor_ui/lib/studio_editor_ui.dart` 新增 **1 行内部 `import 'workbench_editing_bay_theme.dart';`**（零改动任何 `export`、公开 API 与其他逻辑）。

### 严格 RED → GREEN TDD 实证（云端 Linux 本机口径）
1. **行为 RED**：新增 `packages/studio_editor_ui/test/workbench/pro_timeline/timeline_editing_bay_tokens_20261219_test.dart`（T1–T2），未改 `lib/` 前运行 `flutter test --no-pub` 测得干净行为 RED（`BEHAVIORAL_RED_EXIT=1`，T1 精确列出全部 23 处裸 `Color(0x...)`）。
2. **GREEN**：将 `pro_timeline_editor.dart`（12 处）、`pointer_timeline.dart`（7 处）、`snap_controls.dart`（4 处）共计 **23 处**裸 `Color(0x...)` 全部收口至 `EditingBayTokens` 既有实码常量（零改动 `workbench_editing_bay_theme.dart` 数值与 `contrastPairs` 矩阵，零改动公开 API 与时间线几何/吸附逻辑）。
3. **静态门禁与回归实证（云端 Linux 本机）**：
   - 静态门禁（3 份时间线源码零 `Color(0x` / `Dialog` / `showModalBottomSheet` / `dart:io` / `dart:ffi` / `studio_sdk` / `DateTime.now` / `Timer.`）：**`STATIC_GATE_0_HITS`**；
   - `dart analyze` 全部 5 份改动/新增 `.dart` 文件：**`No issues found!`**；
   - `flutter test --no-pub`（`timeline_editing_bay_tokens_20261219_test` + `media_cache_wiring_test` + `visual_track_mute_solo_header_20261217_test`）：**`5/5 All tests passed!`**；
   - `pro_timeline_test.dart`：**`20/21` 通过**；诚实注明第 255 行 `hub start uses current-draft LUT transition caption and keyframe previews` 在未改动的基线 `9633b679` 上存在既有失败（`Found 0 widgets with type "LiveFilterPreviewCanvas"`），与本批颜色令牌替换无关，不越界改动该测试或 CreationHub 逻辑（留作独立批次排查）；
   - `DOCS_IMPL_0_HITS`，零触碰 `workbench_editing_bay_theme.dart`、`studio_peer_ui`/`studio_peer_io`、`studio_document`/`studio_sdk`、音频/字幕导出域、schema v9、`LICENSE.core`、`docs/implementation/` 与冻结测试；仅限云端 Linux 本机口径，不宣称六端真机或商店发行验收。
