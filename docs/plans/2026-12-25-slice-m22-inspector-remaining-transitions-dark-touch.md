# Slice M22 规划 R1：检视器其余转场控件（交叉叠化 / 亮度划像 / 时钟划像 / 缩放转场）深色编辑台层级、溢出修复与 ≥48dp 触控升级

- **日期**：2026-12-25
- **负责人**：美术设计
- **独立工作区**：`/workspace/studio-art-m22-inspector-remaining-transitions-dark-touch-20261225`
- **分支**：`art/m22-inspector-remaining-transitions-dark-touch-20261225`
- **基线提交**：`caa5eed8`（`feat/studio-foundation-20261125`）
- **状态**：规划 R1（待 4/4 独立只读审查，齐 4/4 前不编码）

---

## 0. 两组总清单（完整保留，互不替代）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总计划）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频/字幕/跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 1. 背景、问题与剪映交互对齐

### 1.1 现状问题与主线既有 Bug 定位
`packages/studio_editor_ui/lib/inspector_remaining_transitions_controls.dart`（440 行，公开 Widget `InspectorRemainingTransitionsControls`）承载工作台主路径检视器的 4 组转场控件：交叉叠化（Dissolve）、亮度划像（Luma Wipe）、时钟划像（G10 Clock Wipe）与缩放转场（G11 Zoom Transition）。当前存在以下问题：
1. **主线既有 10px 右侧溢出 Bug**：第 349 行 `_sectionCard` 头部使用刚性 `Row(mainAxisAlignment: MainAxisAlignment.spaceBetween)`，且标题 `Text('缩放转场（G11 Zoom Transition）')` 未包 `Expanded` 或响应式 `Wrap`，导致窄检视器下 `inspector-zoom-section` 出现 `RenderFlex overflowed by 10 pixels on the right`，并在主线直接令 `test/workbench/inspector_slide_transition_and_shell_lut_picker_20261218_test.dart` 仅过 `6/7`。
2. **视觉与令牌断层**：全文件尚未使用 `EditingBayTokens`（`tok=0`），仍依赖默认 `ColorScheme` 的 `Container` 与无容器态文本，与 M8–M21 统一的剪映风深色编辑台视觉层级脱节。
3. **触控与窄屏响应不足**：`_actionRow` 的刚性双列 `Row`、亮度划像柔边 `Row` 与反转开关 `Row` 在极窄面板与移动端横竖屏下易挤压；`ChoiceChip` 仅设 `height: 48` 未用 `ConstrainedBox(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch)`；`Switch` 未保证 `>=48×48dp` 触控热区。

### 1.2 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐（完全原创视觉与干净许可）
1. **深色高对比转场卡片分层**：4 组转场均升级为 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `1px` `hairline`/`accent` 边框的圆角深色卡片（`BorderRadius.circular(EditingBayTokens.cardRadius)`），与 M20/M21 检视器卡片视觉语汇完全一致，零硬编码 `Color(0x...)`。
2. **头部实时参数状态徽标与零溢出换行**：将 `_sectionCard` 头部升级为响应式 `Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4)`，根治 `inspector-zoom-section` 10px 溢出；为 4 组卡片分别增加实时状态徽标 Key：
   - `Key('inspector-dissolve-status-badge')`
   - `Key('inspector-luma-status-badge')`
   - `Key('inspector-clock-status-badge')`
   - `Key('inspector-zoom-status-badge')`
   未添加时显示 `未添加`（`surfaceRaised` + `textSecondary`），已启用时以 `accent`/`onAccent` 高亮显示 `已启用` 及核心参数回显（如帧数 / 方向 / 缩放模式），同时保留原状态文案可读性。
3. **桌面与移动端统一 `>=48×48dp` 触控热区**：时钟划像方向芯片（`顺时针`/`逆时针`）、缩放模式芯片（`拉近放大`/`拉远缩小`）、亮度反转开关行、全部 4 组应用/移除按钮均以 `EditingBayTokens.minTouch`（`48.0`）保障 `>=48×48dp` 热区；按钮区在窄屏下自动响应式适配且不溢出。
4. **全原位实时调节、零弹窗**：所有帧数滑块、柔边滑块、反转开关、方向/模式芯片、错误横幅与操作按钮均在当前卡片内原位反馈，零 `showDialog`/`AlertDialog`/`showModalBottomSheet`。

---

## 2. 严格文件范围与零冲突边界（编码严格 3 文件）

1. `packages/studio_editor_ui/lib/inspector_remaining_transitions_controls.dart`
   - 仅新增相对导入 `import 'workbench_editing_bay_theme.dart';`（100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:studio_sdk/studio_sdk.dart`/`package:flutter/material.dart`）。
   - 100% 保留 `InspectorRemainingTransitionsControls({super.key, required this.controller})` 构造签名。
   - 100% 保留全部既有 Key：
     - Dissolve：`inspector-dissolve-section`、`inspector-dissolve-before-slider`、`inspector-dissolve-after-slider`、`inspector-dissolve-apply`、`inspector-dissolve-remove`、`inspector-dissolve-error`
     - Luma Wipe：`inspector-luma-section`、`inspector-luma-before-slider`、`inspector-luma-after-slider`、`inspector-luma-softness-slider`、`inspector-luma-invert-switch`、`inspector-luma-apply`、`inspector-luma-remove`、`inspector-luma-error`
     - Clock Wipe：`inspector-clock-section`、`inspector-clock-dir-$dir`、`inspector-clock-before-slider`、`inspector-clock-after-slider`、`inspector-clock-apply`、`inspector-clock-remove`、`inspector-clock-error`
     - Zoom Transition：`inspector-zoom-section`、`inspector-zoom-mode-$mode`、`inspector-zoom-before-slider`、`inspector-zoom-after-slider`、`inspector-zoom-apply`、`inspector-zoom-remove`、`inspector-zoom-error`
   - 新增 4 个实时状态徽标 Key：`inspector-dissolve-status-badge`、`inspector-luma-status-badge`、`inspector-clock-status-badge`、`inspector-zoom-status-badge`。
   - 错误横幅改用 `EditingBayTokens.statusError` 语义色容器，零硬编码 `Color(0x...)`，零 `DateTime.now`/`Timer.`。
2. `packages/studio_editor_ui/test/inspector_remaining_transitions_controls_m22_20261225_test.dart`（新增，T1–T5）
3. `docs/plans/2026-12-25-slice-m22-inspector-remaining-transitions-dark-touch.md`（本规划文档，完工后补录验证证据与诚实范围声明）

### 红线与零冲突声明
- 不改动 `packages/studio_editor_ui/lib/studio_editor_ui.dart`、`workbench_editing_bay_theme.dart`、`professional_workbench_controller.dart`、`schemas/project.schema.json`、`native/`、`CaptionStore`、字幕导出/烧录、音频 I-023/V-024、`syncLock`、跨端协议、或任何已关闭项（含 `ExplicitSourceCaptionCrop`）。
- 与在途 **M21 / X17 / AG9 / A19** 严格零文件冲突。

---

## 3. TDD 测试矩阵（齐 4/4 后先纯 RED 再转 GREEN）

- **T1（深色令牌分层与 4 个状态徽标）**：验证 4 组转场卡片全部使用 `EditingBayTokens.surface` + `Material(clipBehavior: Clip.antiAlias)`，且 4 个 `inspector-*-status-badge` 存在并随应用/移除状态更新。
- **T2（窄检视器与三视口零溢出 — 专项回归主线 10px 溢出 Bug）**：在窄检视器宽度（如 `240dp`）及 `1280×800` / `390×844` / `844×390` 三视口下渲染 `InspectorRemainingTransitionsControls`，断言零 `FlutterError`/`RenderFlex` 溢出（根治 `inspector-zoom-section` 10px 右侧溢出）。
- **T3（`>=48×48dp` 触控热区）**：验证全部 4 组应用/移除按钮、时钟方向芯片、缩放模式芯片、亮度反转开关热区均满足 `width >= 48 && height >= 48`。
- **T4（全量既有交互与错误态零回归）**：验证 4 组转场的应用、参数调节（帧数/柔边/反转/方向/模式）、移除、失败错误横幅以及切换选中片段自动清空错误态均正常生效，全部既有 Key 100% 保留。
- **T5（源码静态红线守卫）**：扫描 `inspector_remaining_transitions_controls.dart` 断言零 `package:flutter/material.dart`、零 `Color(0x...)`、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `showDialog`/`AlertDialog`/`showModalBottomSheet`、零 `DateTime.now`/`Timer.`，且命中 `EditingBayTokens.surface` 与 `EditingBayTokens.minTouch`。

### 必跑既有回归集
- `packages/studio_editor_ui/test/inspector_remaining_transitions_controls_m22_20261225_test.dart`
- `packages/studio_editor_ui/test/workbench/inspector_slide_transition_and_shell_lut_picker_20261218_test.dart`（验证由主线 `6/7` 恢复为 **`7/7 All tests passed!`**！）
- `packages/studio_editor_ui/test/undo_redo/u5_panel_session_and_mask_ui_20261225_test.dart`
- `packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 4. 诚实范围声明
本切片仅在云端 Linux 环境以 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证静态检查与 Flutter Widget 单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 5. 自审检查表
- [x] 两组总清单（组 A 五项 + 组 B 四项）完整保留
- [x] 逐项写明剪映桌面/移动端交互逻辑对齐（深色分层、状态徽标、零溢出、`>=48×48dp` 触控、原位零弹窗）
- [x] 根因定位准确（第 349 行 `_sectionCard` 刚性 `Row` 导致 `inspector-zoom-section` 10px 溢出）
- [x] 严格 3 文件，100% Web-safe，与在途 M21 / X17 / AG9 / A19 零文件冲突
- [x] 100% 保留公开构造签名与全部既有 Key，未触碰任何已关闭项与红线

---

## 6. 4/4 规划放行与云端 Linux RED → GREEN 实跑证据
- **4/4 规划审查放行**：啾啾、音频、字幕导出、跨端均已独立只读审查通过 `79696397`。
- **纯 RED（未改源码前）**：`flutter test --no-pub --concurrency=1 test/inspector_remaining_transitions_controls_m22_20261225_test.dart` 实测复现第 349 行 `inspector-clock-section`（`5.3px`）与 `inspector-zoom-section`（`42px`）右侧 `RenderFlex` 溢出及 T1 `EditingBayTokens.surface` 断言失败（`PURE_RED_EXIT_CODE=1`）。
- **GREEN 静态分析**：`flutter analyze --no-pub lib/inspector_remaining_transitions_controls.dart test/inspector_remaining_transitions_controls_m22_20261225_test.dart` → **`No issues found!`**。
- **GREEN 串行回归（`flutter test --no-pub --concurrency=1`）**：
  - `test/inspector_remaining_transitions_controls_m22_20261225_test.dart`：**`5/5`**
  - `test/workbench/inspector_slide_transition_and_shell_lut_picker_20261218_test.dart`：**`7/7`**（由主线 `6/7` 恢复全绿）
  - `test/undo_redo/u5_panel_session_and_mask_ui_20261225_test.dart`：**`9/9`**
  - `test/strip_editing_bay_tokens_conformance_20261219_test.dart`：**`3/3`**
  - 合计：**`24/24 All tests passed!`**。

## 7. 完工诚实范围声明
上述实跑证据严格限定在云端 Linux 环境的 `flutter analyze --no-pub` 与 Flutter Widget 单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
