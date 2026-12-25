# Slice M23 规划 R1：检视器纯色过渡转场（G8 Dip to Color）深色编辑台层级、实时色卡状态与 ≥48dp 触控升级

- **日期**：2026-12-25
- **负责人**：美术设计
- **独立工作区**：`/workspace/studio-art-m23-inspector-dip-to-color-dark-touch-20261225`
- **分支**：`art/m23-inspector-dip-to-color-dark-touch-20261225`
- **基线提交**：`9a80f7b6`（`feat/studio-foundation-20261125`）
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

### 1.1 现状问题
`packages/studio_editor_ui/lib/inspector_dip_to_color_controls.dart`（329 行，公开 Widget `InspectorDipToColorTransitionControls`）是工作台主路径检视器中最后一个尚未接入 `EditingBayTokens` 的转场控件（M21 已覆盖 Push/Slide/Wipe，M22 已覆盖 Dissolve/LumaWipe/ClockWipe/Zoom）。当前存在以下视觉与交互断层：
1. **无深色卡片容器与令牌分层**：当前仅用裸 `Column` + `Divider()`，尚未使用 `EditingBayTokens`（`tok=0`），在深色编辑台下缺乏与 M20–M22 一致的卡片边界与信息层级。
2. **预设选中态与状态反馈对比度偏弱**：黑场/白场预设按钮、RGB 色卡与状态/错误反馈仍依赖默认 `ColorScheme` 的无背景文本，缺少剪映编辑台式的实时启用状态徽标与语义化回执容器。
3. **热区与色卡细节未绑定统一令牌**：`_touch = Size(48, 48)` 为手写常量而非 `EditingBayTokens.minTouch`；结果提示文本缺少语义色容器，无法一眼区分成功（`statusOk`）与拒绝（`statusError`）。

### 1.2 剪映（Jianying / CapCut）桌面与移动端交互逻辑对齐（完全原创视觉与干净许可）
1. **深色高对比转场卡片容器**：整块 `inspector-dip-section` 包裹在 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `1px` `hairline`/`accent` 圆角边框卡片（`BorderRadius.circular(EditingBayTokens.cardRadius)`），与 M20–M22 检视器卡片完全一致，零硬编码 `Color(0x...)`（RGB 色卡本身仅基于用户输入的动态 `Color.fromARGB(255, r, g, b)` 渲染）。
2. **响应式头部 + 实时状态徽标**：头部采用响应式 `Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4)`，新增 `Key('inspector-dip-status-badge')` 实时显示「已启用 · RGB(r,g,b)」（`accent`/`onAccent`）或「未添加」（`surfaceRaised`/`textSecondary`），窄检视器与三视口零溢出。
3. **黑场/白场预设高亮与统一 `>=48×48dp` 触控**：黑场/白场预设按钮、应用与移除按钮统一采用 `EditingBayTokens.minTouch`（`48.0`）最小触控热区，选中态使用 `EditingBayTokens.accent`/`onAccent` 高对比边框与底色；内联实时 RGB 色卡保留 `Key('inspector-dip-swatch')`，非法输入时以 `EditingBayTokens.statusError` 边框与底色原位提示。
4. **语义化原位结果条、零弹窗**：成功反馈（`inspector-dip-status`）采用 `EditingBayTokens.statusOk` 语义容器，拒绝/错误反馈（`inspector-dip-error`）采用 `EditingBayTokens.statusError` 语义容器；全程零 `showDialog`/`AlertDialog`/`showModalBottomSheet`。

---

## 2. 严格文件范围与零冲突边界（编码严格 3 文件）

1. `packages/studio_editor_ui/lib/inspector_dip_to_color_controls.dart`
   - 仅新增相对导入 `import 'workbench_editing_bay_theme.dart';`（100% Web-safe，零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:studio_sdk/studio_sdk.dart`/`package:flutter/material.dart`，并清理文件顶部注释中的字面 `dart:io` 避免静态扫描误报）。
   - 100% 保留 `InspectorDipToColorTransitionControls({super.key, required this.controller})` 构造签名。
   - 100% 保留全部既有 Key：`inspector-dip-section`、`inspector-dip-pair`、`inspector-dip-state`、`inspector-dip-preset-black`、`inspector-dip-preset-white`、`inspector-dip-swatch`、`inspector-dip-rgb-r`、`inspector-dip-rgb-g`、`inspector-dip-rgb-b`、`inspector-dip-before`、`inspector-dip-after`、`inspector-dip-apply`、`inspector-dip-remove`、`inspector-dip-status`、`inspector-dip-error`。
   - 新增 1 个实时状态徽标 Key：`inspector-dip-status-badge`。
   - 零硬编码 `Color(0x...)`，零 `DateTime.now`/`Timer.`，零弹窗。
2. `packages/studio_editor_ui/test/inspector_dip_to_color_controls_m23_20261225_test.dart`（新增，T1–T5）
3. `docs/plans/2026-12-25-slice-m23-inspector-dip-to-color-dark-touch.md`（本规划文档，完工后补录验证证据与诚实范围声明）

### 红线与零冲突声明
- 不改动 `packages/studio_editor_ui/lib/studio_editor_ui.dart`、`workbench_editing_bay_theme.dart`、`professional_workbench_controller.dart`、`schemas/project.schema.json`、`native/`、`CaptionStore`、字幕导出/烧录、音频 I-023/V-024、`syncLock`、跨端协议、或任何已关闭项（含 `ExplicitSourceCaptionCrop`）。
- 与在途 **M22 / C16 / AG10** 严格零文件冲突。

---

## 3. TDD 测试矩阵（齐 4/4 后先纯 RED 再转 GREEN）

- **T1（深色令牌卡片与实时状态徽标）**：验证 `inspector-dip-section` 使用 `EditingBayTokens.surface` + `Material(clipBehavior: Clip.antiAlias)`，且 `inspector-dip-status-badge` 初始为「未添加」、应用后实时更新为「已启用 · RGB(...)」。
- **T2（窄检视器 `240dp` 与三视口 `1280×800` / `390×844` / `844×390` 零溢出）**：遍历窄宽度与三视口渲染，断言零 `RenderFlex` 溢出。
- **T3（`>=48×48dp` 触控热区）**：验证 `inspector-dip-preset-black`、`inspector-dip-preset-white`、`inspector-dip-apply`、`inspector-dip-remove` 均满足 `width >= 48 && height >= 48`。
- **T4（黑场/白场预设、自定义 RGB、非法输入拒绝与移除零回归）**：验证预设联动色卡与 RGB 输入框、应用/移除、越界 RGB 触发 `inspector-dip-error` 且全部既有 Key 100% 保留。
- **T5（源码静态红线守卫）**：扫描 `inspector_dip_to_color_controls.dart` 断言零 `package:flutter/material.dart`、零 `Color(0x...)`、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `showDialog`/`AlertDialog`/`showModalBottomSheet`、零 `DateTime.now`/`Timer.`，且命中 `EditingBayTokens.surface` 与 `EditingBayTokens.minTouch`。

### 必跑既有回归集
- `packages/studio_editor_ui/test/inspector_dip_to_color_controls_m23_20261225_test.dart`
- `packages/studio_editor_ui/test/professional/inspector_dip_to_color_controls_20261218_test.dart`
- `packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 4. 诚实范围声明
本切片仅在云端 Linux 环境以 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证静态检查与 Flutter Widget 单测，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 5. 自审检查表
- [x] 两组总清单（组 A 五项 + 组 B 四项）完整保留
- [x] 逐项写明剪映桌面/移动端交互逻辑对齐（深色分层、状态徽标、色卡语义、`>=48×48dp` 触控、原位零弹窗）
- [x] 严格 3 文件，100% Web-safe，与在途 M22 / C16 / AG10 零文件冲突
- [x] 100% 保留公开构造签名与全部 15 个既有 Key，未触碰任何已关闭项与红线

---

## 6. 规划 4/4 审查与纯 RED → GREEN 实跑证据

### 6.1 规划 R1（`6c2f81cb`）4/4 审查记录
- **啾啾**：通过 ✅
- **跨端**：通过 ✅
- **音频**：通过 ✅
- **字幕导出**：通过 ✅

### 6.2 云端 Linux 纯 RED → GREEN 实跑证据
- **纯 RED**：仅新增 `test/inspector_dip_to_color_controls_m23_20261225_test.dart` 运行 `flutter test --no-pub --concurrency=1` → **`+1 -4`（`PURE_RED_EXIT_CODE=1`）**，复现缺少 `Material(EditingBayTokens.surface)`、`inspector-dip-status-badge` 与注释字面禁用词。
- **GREEN 静态检查**：`flutter analyze --no-pub lib/inspector_dip_to_color_controls.dart test/inspector_dip_to_color_controls_m23_20261225_test.dart` → **`No issues found!`**。
- **GREEN 串行回归**：`flutter test --no-pub --concurrency=1`（M23 `5/5` + `professional/inspector_dip_to_color_controls_20261218_test.dart` `4/4` + `strip_editing_bay_tokens_conformance_20261219_test.dart` `3/3`）→ **`12/12 All tests passed!`**。
- **诚实范围重申**：仅限云端 Linux 静态检查与 Flutter Widget 单测口径，不宣称物理真机、六端全量、PEC、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
