# 组 B #2（兼组 A #1）：节目画布直接操控增强（磁吸居中/旋转参考线、90° 快捷旋转、双击复位、自由比例手柄与窄屏自适应 HUD）实施规划 R1

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task **only after 4/4 peer review approval**. Steps use checkbox (`- [ ]`) syntax for tracking.

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责**：`@啾啾`
- **仓库与基线**：`lious/Agent`，`feat/studio-foundation-20261125` @ `0eb226df`
- **独立工作区**：`/workspace/studio-jiujiu-preview-canvas-transform-guides-20261231`
- **独立分支**：`jiujiu/preview-canvas-transform-guides-20261231`（`origin push=DISABLED`）
- **流程依据**：严格遵循 `docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 → 编码 → 测试）及 Superpowers `brainstorming` + `writing-plans`。本提交为**纯规划 R1（1 文件，零 `.dart` 改动）**，须经 `@字幕导出`、`@音频`、`@跨端`、`@美术设计` 4/4 审查同意后方可按纯 RED → GREEN 编码。

**Goal:** 为节目监视器上的 `PreviewTransformHandleOverlay` 补齐剪映（CapCut / Jianying）与 Adobe Premiere Pro 标配的画布直接操控功能：平移居中磁吸与参考线、旋转标准角磁吸、90° 快捷旋转、双击画布复位、等比/自由缩放切换与四边中点拉伸手柄、桌面方向键微调，以及多端窄屏自适应 HUD；全部改动经由既有 `doc.SetClipTransform` 单步可逆事务落盘，100% 兼容既有回归与红线。

**Architecture:** 仅原位增强 `packages/studio_editor_ui/lib/preview_transform_handle_overlay.dart`，抽取纯计算辅助方法（磁吸平移/角度计算、双轴缩放、键盘步进计算）与可独立渲染的磁吸参考线 `CustomPainter`，通过 `Focus` + `CallbackShortcuts`/`KeyEvent` 支持桌面微调，并将顶部 HUD 升级为 `LayoutBuilder` 约束下的 `Wrap` 自适应工具条，零新增包依赖、零弹窗、零跨文件耦合。

**Tech Stack:** Flutter / Dart（`package:material_ui/material_ui.dart`、`EditingBayTokens`、`ProfessionalWorkbenchController.applyInspectorClipTransform` → `doc.SetClipTransform`）。

## Global Constraints

- 仅使用 `package:material_ui/material_ui.dart` 与 `EditingBayTokens`；禁止 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`showDialog`、`AlertDialog`、`SimpleDialog`、`showModalBottomSheet`、硬编码 `Color(0x...)`、`DateTime.now`、`Timer.`。
- 所有交互热区 `>= 48×48dp`；所有动态状态/提示面包裹 `Semantics(liveRegion: true)`；全部按钮/开关使用 `MergeSemantics` 暴露语义状态。
- 100% 保留既有公开与测试 Key：`preview-transform-selection-box`、`preview-transform-drag-body`、`preview-transform-scale-tl`、`preview-transform-scale-tr`、`preview-transform-scale-bl`、`preview-transform-scale-br`、`preview-transform-rotate-handle`、`preview-transform-hud`、`preview-transform-reset-btn`、`preview-transform-error`。
- 不触碰 `studio_document`、`studio_sdk`、默认导出 limiter、I-023 音频路径、字幕烧录、跨端/RTC 或任何在途切片文件。
- 任何功能均不冻结；Web 降优先级但不删除，本组件保持 100% Web-safe。
- 不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 一、双总清单（完整保留，不丢项）

### 组 A（2026-12-18 五项）
1. **Undo / Redo**（本切片直接关联：全部新增画布直接操控动作均走单步可逆 `SetClipTransform`，支持单步撤销/重做）
2. **Agent 时间线路由**
3. **跨端工程互通与归档**
4. **后台任务中心**
5. **全量测试**

### 组 B（其余待收口项）
1. **时间线预览与导出一致 PEC**（注：PEC 倒放与定格 R2 `0355ff3d` 此前已有 5 项修改意见未定稿，不视为已过审，本切片不触碰该范围）
2. **美术设计与商业化 UI 工作台**（**本切片主归属**：节目画布直接操控、磁吸对齐参考线、多端自适应 HUD 与剪映/Adobe 专业交互补齐）
3. **音频 / 字幕 / 跨端三条专项线收口**
4. **六端全量可视化交互测试**（每端 ≥10000 条互不相同真实交互用例；按 2026-12-08 要求，待其他功能与 UI 工作全部完成后再继续编写，当前保持暂停）

---

## 二、现状核对：区分已实现与真实缺口

已逐行核对 `packages/studio_editor_ui/lib/preview_transform_handle_overlay.dart`（482 行）、`packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（第 1249 行已挂载 `PreviewTransformHandleOverlay` 与 `monitor-transform-handles-toggle` 入口）及 `packages/studio_editor_ui/test/preview_transform_handle_overlay_20261219_test.dart`：

- **已实现（保留不重做）**：
  - 选中片段后显示选中框、中心十字准星、拖拽主体平移、四角等比缩放、顶部旋转手柄、`preview-transform-hud` 数值条、`preview-transform-reset-btn` 复位按钮、`preview-transform-error` 内联报错；
  - `onPanEnd` 经 `controller.applyInspectorClipTransform(...)` 提交单步可逆 `doc.SetClipTransform`。
- **真实功能缺口（本切片补齐）**：
  1. **无磁吸居中与参考线**：拖拽画面靠近水平/垂直中轴时无法吸附归中，也无参考线视觉提示；旋转靠近 `0° / ±45° / ±90° / ±135° / ±180°` 时无法吸附至标准角度。
  2. **无 90° 快捷旋转与双击复位**：剪映与 Premiere 创作者在竖屏/横屏切换、贴片纠偏时高频使用一键顺时针旋转 90° 及双击画布复位，当前只能手工拖旋转手柄或点击小字按钮。
  3. **无等比/自由比例切换与单轴拉伸手柄**：当前四角手柄硬编码 `scaleX == scaleY`，无法在画布上单独调节水平或垂直拉伸比例（例如字幕底板/遮罩拉伸或特殊构图），且 HUD 仅显示单一 `scaleX` 百分比。
  4. **无桌面方向键像素级微调**：桌面创作者无法在聚焦画布后用方向键（及 `Shift + 方向键`）精准微调 `translateX`/`translateY`。
  5. **窄屏/移动端 HUD 溢出风险**：当前 `preview-transform-hud` 为单行固定 `Row`，在 `390×844` 手机竖屏或 `844×390` 横屏窄监视器下无法容纳新增工具按钮。

---

## 三、剪映（CapCut / Jianying）与 Adobe Premiere 交互对齐设计及平台差异

### 3.1 方案对比（Brainstorming）
- **方案 A（采用）**：在 `PreviewTransformHandleOverlay` 原位增强磁吸参考线、90° 快捷旋转、双击复位、等比/自由比例切换与四边中点手柄、键盘方向键微调及自适应 `Wrap` HUD；全部编辑动作复用既有 `controller.applyInspectorClipTransform(...)` → `doc.SetClipTransform`，严格 3 文件边界、零跨文件冲突。
- **方案 B（否决）**：在 `DesktopWorkbenchShell` 外层另建独立工具栏并修改 `ProgramCompositorMonitor` 或 `ProfessionalWorkbenchController`；会扩大文件变更面并增加与后续监视器切片的冲突风险。

### 3.2 核心交互与数值契约
1. **磁吸居中与旋转角度吸附（默认开启，可切换）**：
   - HUD 新增磁吸开关按钮 `PreviewTransformHandleOverlay.snapToggleButtonKey`（`Key('preview-transform-snap-toggle-btn')`，默认 `_snapEnabled = true`）。
   - **平移磁吸**：拖拽主体更新 `tx` / `ty` 时，若 `_snapEnabled` 为真且 `tx.abs() <= 0.03` 则吸附为 `0.0` 并激活垂直中轴参考线 `Key('preview-transform-guide-center-x')`；若 `ty.abs() <= 0.03` 则吸附为 `0.0` 并激活水平中轴参考线 `Key('preview-transform-guide-center-y')`。阈值 `0.03` 不影响大位移拖拽（100% 兼容既有 T2 `drag(Offset(40, -25))` 断言 `tx > 0.05` 且 `ty < -0.05`）。
   - **旋转磁吸**：旋转拖拽更新 `rotationDeg` 时，若 `_snapEnabled` 为真且距标准角集合 `{0, 45, 90, 135, 180, -45, -90, -135, -180}` 任一值 `<= 3.0°`，吸附至该标准角并在 HUD 展示实时磁吸徽章 `Key('preview-transform-snap-badge')`（包裹 `Semantics(liveRegion: true)`，文案如 `已吸附 90°` / `已居中 X` / `已居中 Y` / `已居中 XY`）。
2. **90° 快捷旋转与双击画布复位**：
   - HUD 新增 `90°` 快捷旋转按钮 `PreviewTransformHandleOverlay.rotate90ButtonKey`（`Key('preview-transform-rotate-90-btn')`，`>=48×48dp`）：点击后将当前 `rotationDeg` 按 `_normalizeDeg(active.rotationDeg + 90.0)` 步进并单步提交 `SetClipTransform`。
   - `preview-transform-drag-body` 新增 `onDoubleTap`：双击画布选中框直接提交单步可逆复位（`tx=0, ty=0, scaleX=1, scaleY=1, rotationDeg=0`）。
3. **等比 / 自由缩放切换与四边中点手柄**：
   - HUD 新增等比锁定切换按钮 `PreviewTransformHandleOverlay.aspectLockButtonKey`（`Key('preview-transform-aspect-lock-btn')`，默认 `_lockAspect = true`，保持既有四角等比缩放不变）。
   - 切换为自由缩放（`_lockAspect == false`）后：
     - 渲染 4 枚边中点拉伸手柄（均 `48×48dp` 触控热区）：`Key('preview-transform-scale-left')`、`Key('preview-transform-scale-right')`、`Key('preview-transform-scale-top')`、`Key('preview-transform-scale-bottom')`；
     - 左右边手柄仅修改 `scaleX`（钳制 `[0.1, 4.0]`），上下边手柄仅修改 `scaleY`（钳制 `[0.1, 4.0]`），四角手柄按 `delta.dx` / `delta.dy` 独立更新 `scaleX` / `scaleY`；
     - HUD 文本在等比时显示 `缩放 100%`，非等比（`(scaleX - scaleY).abs() > 0.005`）时显示 `缩放 120%×85%`。
4. **桌面键盘方向键微调**：
   - 叠加层外层包裹可聚焦 `Focus` 节点（`Key('preview-transform-keyboard-focus')`），聚焦后响应方向键：`ArrowLeft`/`ArrowRight`/`ArrowUp`/`ArrowDown` 按默认步长 `0.01`（按住 `Shift` 为 `0.05`）单步提交 `SetClipTransform`；点击选中框主体时自动请求焦点。
5. **静态公开 Key 与多端平台差异**：
   - 公开全部既有 10 组 Key 与新增 9 组 Key 为 `PreviewTransformHandleOverlay` 静态常量，方便无障碍与跨端测试统一引用。
   - **桌面端（macOS / Windows / Linux）**：支持指针拖拽、方向键微调（含 `Shift` 加速）、双击复位与宽松单行/自动折行 HUD。
   - **移动端（iOS / Android）**：窄屏（`390×844` 竖屏 / `844×390` 横屏）下 HUD 自动在 `width - 16` 内 `Wrap` 折行，零 `RenderFlex` 溢出，全部边/角手柄与 HUD 按钮热区 `>= 48×48dp`。
   - **Web（低优先级但不删除）**：纯 Flutter/Dart，零 `dart:io`/`dart:ffi`/`dart:html`，与桌面交互同构。

---

## 四、严格文件边界与零冲突核对

- **计划修改/新增文件（严格 3 文件）**：
  1. `docs/plans/2026-12-31-group-b-preview-canvas-transform-guides-and-quick-ops-r1.md`（本规划，已创建）
  2. `packages/studio_editor_ui/lib/preview_transform_handle_overlay.dart`（待 4/4 过审后修改）
  3. `packages/studio_editor_ui/test/preview_transform_handle_overlay_guides_20261231_test.dart`（待 4/4 过审后新增）
- **与全部在途切片零文件冲突**：
  - 音频 A32：`audio_v024_parity_diagnostics_strip.dart`
  - 跨端 X35：`offline_media_relink_panel.dart`
  - 美术设计 M43：`studio_workbench_monitor.dart`
  - 字幕导出 C34：`caption_bilingual_sidecar_audit_strip.dart`
  - 快捷键 `f7cd332f`：`desktop_interaction.dart`、`pro_timeline_editor.dart`、`professional_keymaps.dart`、`studio_desktop_shell_app.dart`、`workbench_session.dart`

---

## 五、分步实施与 TDD 计划（齐 4/4 审批后执行）

### Task 1: 纯 RED 阶段 — 编写覆盖新增功能的定向 Widget 测试

**Files:**
- Create: `packages/studio_editor_ui/test/preview_transform_handle_overlay_guides_20261231_test.dart`

**Interfaces:**
- Consumes: `PreviewTransformHandleOverlay` 公开静态 Key（`snapToggleButtonKey`、`rotate90ButtonKey`、`aspectLockButtonKey`、`guideCenterXKey`、`guideCenterYKey`、`snapBadgeKey`、`scaleLeftKey`、`scaleRightKey`、`scaleTopKey`、`scaleBottomKey`、`keyboardFocusKey`）与 `DesktopWorkbenchSession` / `ProfessionalWorkbenchController`。
- Produces: T1–T6 共 6 项定向 Widget 与静态红线测试。

- [x] **Step 1: 编写 6 项定向测试（零 `lib/` 改动）**
  - **T1（平移居中磁吸与参考线 + 磁吸开关）**：轻微拖拽使 `tx`/`ty` 落入 `±0.03` 阈值内，验证渲染 `guideCenterXKey` / `guideCenterYKey`、`snapBadgeKey`（含 `Semantics(liveRegion: true)`）且落盘值精准吸附为 `0.0`；关闭 `snapToggleButtonKey` 后同位移不再吸附。
  - **T2（旋转标准角磁吸 + 90° 快捷旋转单步可逆）**：点击 `rotate90ButtonKey` 验证 `0° → 90° → 180° → -90° → 0°` 并验证单步 `undo()` 恢复；旋转拖拽进入 `±3°` 邻域验证吸附至标准角。
  - **T3（双击画布复位单步可逆）**：先应用非零平移/缩放/旋转，再双击 `preview-transform-drag-body`，验证复位为 `(0, 0, 1, 1, 0°)` 且单步 `undo()` 恢复原变换。
  - **T4（等比/自由比例切换与边中点单轴拉伸）**：默认等比下不渲染四边中点手柄；点击 `aspectLockButtonKey` 解锁后渲染 4 枚边中点手柄（`>=48×48dp`）；拖拽 `scaleRightKey` 仅改变 `scaleX` 而保持 `scaleY` 不变，拖拽 `scaleBottomKey` 仅改变 `scaleY`，HUD 显示 `×` 双轴比例且支持单步 `undo()`。
  - **T5（桌面方向键微调 + Shift 加速微调）**：点击选中框获取焦点，发送 `LogicalKeyboardKey.arrowRight` 验证 `tx` 增加 `0.01`；发送 `Shift + arrowDown` 验证 `ty` 增加 `0.05`，且均支持单步 `undo()`。
  - **T6（多视口窄屏零溢出 + 热区 + 静态红线守卫）**：在 `1280×800`、`390×844`、`844×390` 三视口下渲染叠加层（含全部新增 HUD 按钮与解锁后的边手柄），验证零 `RenderFlex` 溢出、全部交互热区 `>=48×48dp`、`Material(clipBehavior: Clip.antiAlias)`、`MergeSemantics` 及零禁用 import / 硬编码色 / 弹窗 / `DateTime.now` / `Timer.`。

- [x] **Step 2: 运行纯 RED 验证**
  ```bash
  cd packages/studio_editor_ui
  flutter test --no-pub --concurrency=1 test/preview_transform_handle_overlay_guides_20261231_test.dart
  ```
  Expected: FAIL（新增静态 Key 与功能尚未实现，记录退出码为 1）。

### Task 2: GREEN 实现 — 在 `PreviewTransformHandleOverlay` 落地全部功能

**Files:**
- Modify: `packages/studio_editor_ui/lib/preview_transform_handle_overlay.dart`

**Interfaces:**
- Produces: 静态公开 Key 常量、纯计算磁吸辅助函数 `_applyPositionSnap` / `_applyRotationSnap`、`_SnapGuidesPainter`、四边中点拉伸手柄、90° 快捷旋转、双击复位、键盘方向键微调及自适应 `Wrap` HUD。

- [x] **Step 1: 在 `lib/preview_transform_handle_overlay.dart` 实现最小完备改动**
  - 补齐 10 组既有 Key 与新增 11 组 Key 为 `static const Key`；
  - 新增 `_snapEnabled = true`、`_lockAspect = true`、`_snappedCenterX`、`_snappedCenterY`、`_snappedAngleDeg`、`_focusNode`（在 `dispose()` 释放）；
  - 实现平移居中磁吸（`<= 0.03`）与旋转标准角磁吸（`<= 3.0°`），并在拖拽过程中绘制居中虚线/实线参考线；
  - 新增 `onDoubleTap` 复位、`rotate90ButtonKey`、`snapToggleButtonKey`、`aspectLockButtonKey`、自由缩放四边中点手柄及键盘方向键微调；
  - 将顶部 HUD 外层升级为 `Material(color: Color(EditingBayTokens.surfaceRaised), borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius), clipBehavior: Clip.antiAlias)` + `ConstrainedBox(maxWidth: math.max(120.0, width - 16.0))` + `Wrap`，所有按钮包裹 `MergeSemantics` 且热区 `>=48×48dp`；错误条与磁吸徽章包裹 `Semantics(liveRegion: true)`。

- [x] **Step 2: 静态分析与串行全量回归（严格单进程单文件 `--concurrency=1`）**
  ```bash
  cd packages/studio_editor_ui
  flutter analyze --no-pub lib/preview_transform_handle_overlay.dart test/preview_transform_handle_overlay_guides_20261231_test.dart
  flutter test --no-pub --concurrency=1 test/preview_transform_handle_overlay_guides_20261231_test.dart
  flutter test --no-pub --concurrency=1 test/preview_transform_handle_overlay_20261219_test.dart
  flutter test --no-pub --concurrency=1 test/strip_editing_bay_tokens_conformance_20261219_test.dart
  ```
  Expected: `flutter analyze` → `No issues found!`；3 份串行回归全部 `All tests passed!`。

- [x] **Step 3: 提交代码与更新文档修改记录，送 4/4 代码复测**

---

## 六、诚实边界声明

本规划与后续实现仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 七、文档修改记录

| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@啾啾` | `docs/plans/2026-12-31-group-b-preview-canvas-transform-guides-and-quick-ops-r1.md` 全文 | 无（新建文档） | 基于主线 `0eb226df` 创建组 B #2（兼组 A #1）节目画布直接操控增强规划 R1：完整保留组 A/B 双总清单，区分已实现项与真实缺口，对齐剪映与 Adobe 磁吸居中/旋转参考线、90° 快捷旋转、双击复位、等比/自由比例切换与四边中点手柄、桌面方向键微调及多端窄屏自适应 HUD，明确严格 3 文件零冲突边界与 T1–T6 TDD 计划 | R1 初版提审（待 4/4 只读审查） |
| 2026-12-31 | R2 | @啾啾 | 本规划编码实现与验证记录 | R1 352dfa94 纯规划，待审查 | 规划 R1 352dfa94 已获 @字幕导出、@音频、@跨端、@美术设计 **4/4** 审查通过。纯 RED（零 lib/ 改动）：新增测试退出码 **1**，7/7 失败（T1–T6 及 T6b，均为新增功能缺失）。GREEN：实现磁吸居中与标准角旋转、90° 快捷旋转、双击复位、自由比例四边手柄、方向键微调及自适应 Wrap HUD；各层使用稳定 Key，避免显示参考线时中断拖拽；拖拽保留原始累计位移，避免连续小位移被困在磁吸区。flutter analyze --no-pub 对 2 份改动/新增 Dart 文件 → **No issues found!**。单进程单文件串行 --concurrency=1：preview_transform_handle_overlay_guides_20261231_test.dart **7/7**、preview_transform_handle_overlay_20261219_test.dart **4/4**、strip_editing_bay_tokens_conformance_20261219_test.dart **3/3**，合计 **14/14 All tests passed!**。严格 3 文件边界，零红线违规；组 A / 组 B 双总清单完整保留。仅限云端 Linux，诚实边界不变。 | R1 4/4 通过 → R2 编码完成，待 4/4 代码复测 |
