# Slice M21 规划 R1：`inspector_file_lut_push_controls.dart`（LUT 调色与推/滑/擦转场检视器）深色编辑台层级、剪映方向选择与 `>=48dp` 触控

- **日期**：2026-12-25
- **分支 / 工作区**：`art/m21-inspector-file-lut-transitions-dark-touch-20261225`（`/workspace/studio-art-m21-inspector-file-lut-transitions-dark-touch-20261225`），基线 `b3024985`
- **归属**：美术设计助手（仅 UI 视觉层级、参数状态回显与桌面/移动触控，不改控制器、命令栈、底层滤镜/转场内核或跨线模块）

---

## 1. 全量总清单（两组并存，严禁互相替代）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo（撤回/重做）
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总规划）
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台（**本切片 M21 所属**）
8. 音频/字幕/跨端三条专项线收口
9. 六端全量可视化交互测试（按总指示暂缓至其他功能与 UI 收口后统一跑满每端 >=10,000 用例）

---

## 2. 本切片目标与剪映（Jianying / CapCut）高频检视器交互对齐

`packages/studio_editor_ui/lib/inspector_file_lut_push_controls.dart`（801 行，100% Web-safe）承载桌面与移动端检视器中高频的 4 组效果与转场控件：
- `InspectorFileLutControls`（`.cube` 文件 LUT 调色）
- `InspectorPushTransitionControls`（推动转场 Push）
- `InspectorSlideTransitionControls`（滑动转场 Slide）
- `InspectorWipeTransitionControls`（擦除转场 Wipe）
- 共用 `_FourDirectionSelector`（上/下/左/右四向方向选择器）

当前尚未接入 `EditingBayTokens`，仍使用通用 `ColorScheme` 灰底，缺少实时状态徽标与统一 `>=48×48dp` 触控目标。本切片对齐剪映检视器体验（全部原创视觉与干净许可）：
1. **高对比深色卡片分组**：4 组控件统一使用 `Material(color: Color(EditingBayTokens.surface), clipBehavior: Clip.antiAlias)` + `hairline` 1px 描边 + `EditingBayTokens.cardRadius`，零硬编码 `Color(0x...)`、零弹窗。
2. **头部实时参数状态徽标**：每组标题旁提供实时状态胶囊（`inspector-file-lut-status-badge`、`inspector-push-status-badge`、`inspector-slide-status-badge`、`inspector-wipe-status-badge`），直观回显 LUT 加载/锁定状态及 Push/Slide/Wipe 当前选中方向与启用状态。
3. **剪映式四向方向选择器与 `>=48×48dp` 触控**：`_FourDirectionSelector` 及所有导入/清空/应用/移除/前后切点按钮统一通过 `EditingBayTokens.minTouch`（`>=48×48dp`）约束并用响应式 `Wrap` 排布，确保桌面 `1280×800`、手机竖屏 `390×844`、手机横屏 `844×390` 均零溢出且单指易点。
4. **语义化状态与错误提示条**：使用 `surfaceRaised` + `statusInfo`/`statusWarn`/`statusError` 语义边框呈现状态回显与校验提示，100% 保留全部 27+ 个既有 `inspector-*` 与 `$keyPrefix-$dir` Key 及全部 4 个公开 Widget 构造签名。

---

## 3. 严格 3 文件边界与零冲突声明

1. `packages/studio_editor_ui/lib/inspector_file_lut_push_controls.dart`（仅新增相对导入 `workbench_editing_bay_theme.dart`，100% Web-safe，零 `dart:io`/`dart:ffi`/barrel）
2. `packages/studio_editor_ui/test/inspector_file_lut_push_controls_m21_20261225_test.dart`
3. `docs/plans/2026-12-25-slice-m21-inspector-file-lut-transitions-dark-touch.md`

- **严守已关闭项与跨线边界**：不改 `studio_editor_ui.dart` barrel、不改 `workbench_editing_bay_theme.dart`、不改控制器/命令栈、不碰 `ExplicitSourceCaptionCrop`、字幕烧录、直接 RTC、`syncLock`、`SetAudioTrackState`、I-023、V-024 limiter 或 `schemas/`。
- **零文件冲突**：与在途 **M20 / X16 / AG8 / A18 / C15** 严格零文件重叠。

---

## 4. 纯 RED → GREEN 测试矩阵（T1–T5）

- **T1（深色卡片、4 组实时状态徽标与既有 Key 保留）**：选中片段渲染全部 4 组控件，验证 4 个新增 `inspector-*-status-badge` 与既有 `inspector-file-lut-*`、`inspector-push-*`、`inspector-slide-*`、`inspector-wipe-*` Key 完整，切换方向选择器时状态徽标实时更新。
- **T2（空选中折叠与官方转场/LUT 按钮连线）**：空选中时片段作用域控件安全折叠无异常；选中片段后点击四向方向与应用/移除按钮无异常。
- **T3（三视口零溢出与 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口渲染，断言零 RenderFlex overflow 且全部方向按钮、LUT 与转场主/次按钮尺寸 `>=48×48dp`。
- **T4（已关闭项边界守卫）**：静态断言源码不含 `ExplicitSourceCaptionCrop`、`syncLock`、`SetAudioTrackState`。
- **T5（Web-safe 与 `EditingBayTokens` 红线守卫）**：静态断言零 `Color(0x...)`、零弹窗、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`studio_sdk.dart`/`DateTime.now`/`Timer.`，且已接入 `EditingBayTokens`、`EditingBayTokens.minTouch`、`EditingBayTokens.cardRadius`。

---

## 5. 诚实范围声明

- 本切片仅覆盖云端 Linux 静态分析（`flutter analyze --no-pub`）与 Flutter Widget 串行单测（`flutter test --no-pub --concurrency=1`），不宣称物理真机、六端全量交互、PEC 闭环、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。

---

## 6. 实现与验证证据（2026-12-25）

- **纯 RED 阶段**：先落盘 `packages/studio_editor_ui/test/inspector_file_lut_push_controls_m21_20261225_test.dart`（T1–T5），未改源码前运行串行测试，`T1`（缺少 `inspector-file-lut-status-badge`）与 `T5`（缺少 `EditingBayTokens`）实测失败，`PURE_RED_EXIT_CODE=1`。
- **GREEN 阶段**：改造 `packages/studio_editor_ui/lib/inspector_file_lut_push_controls.dart`（仅新增相对导入 `workbench_editing_bay_theme.dart`，100% Web-safe），4 组检视器卡片统一采用 `EditingBayTokens` + `Material(..., clipBehavior: Clip.antiAlias)` 深色编辑台层级、新增 4 个实时状态徽标、`_FourDirectionSelector` 与全部 LUT/转场按钮统一 `EditingBayTokens.minTouch`（`>=48×48dp`）及响应式 `Wrap`，100% 保留全部既有 `inspector-*` Key 与 4 个公开 Widget 构造签名。
- **静态分析（云端 Linux）**：
  - `flutter analyze --no-pub lib/inspector_file_lut_push_controls.dart test/inspector_file_lut_push_controls_m21_20261225_test.dart` → `No issues found!`
- **串行 Widget 单测（云端 Linux，`--no-pub --concurrency=1`）**：
  - `test/inspector_file_lut_push_controls_m21_20261225_test.dart`（5/5）+ `test/workbench/inspector_file_lut_and_push_transition_20261217_test.dart`（11/11）+ `test/professional/inspector_wipe_transition_controls_20261218_test.dart`（3/3）+ `test/strip_editing_bay_tokens_conformance_20261219_test.dart`（3/3）→ **`22/22 All tests passed!`**
  - 另诚实记录：`test/workbench/inspector_slide_transition_and_shell_lut_picker_20261218_test.dart` 中 6/7 通过，唯 `passes fileLutCubeTextPicker` 因**基线既有**的 `inspector_remaining_transitions_controls.dart:349`（`inspector-zoom-section` 右侧 10px 溢出，已在未改动的共享主线复现 `MAINLINE_EXIT=1`）失败，与本切片无关，计划在后续 M22 单独收敛。

## 7. 诚实范围声明

- 以上仅覆盖云端 Linux 静态检查与 Flutter Widget 单测，不宣称物理真机、六端全量交互、PEC 闭环、I-023 关闭、默认导出启用 limiter 或直接 RTC 可用。
