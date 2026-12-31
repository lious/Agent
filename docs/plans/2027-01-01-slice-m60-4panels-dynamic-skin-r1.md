# Slice M60 纯规划 R1：4 块工作台检视器/面板宿主/曲线小图/动效语言文件（16 处静态色）M47 动态皮肤清零

- **日期 / 基线**：2027-01-01 · 基线 `1cede131`（`origin/feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-art-m60-4panels-dynamic-skin-20270101` · `art/m60-4panels-dynamic-skin-20270101`（`origin push=DISABLED`）
- **分工核对**：已先 `git fetch origin feat/studio-foundation-20261125` 核对 `docs/plans/HANDOFF.md` 认领表，本切片严格限定以下 6 文件，与 `M59`、`A46`、`X49`、`C47`、`PEC ③-b`/`②-c` 及共享 barrel `studio_editor_ui.dart` 零冲突。

## 一、总清单完整保留（不互相替代）
- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（其余主计划）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台（本切片归属），3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试（暂停至功能/UI 收口后再跑）。
- **2026-12-31 两项商业化总清单**：
  1. **全站多语言接入**：分切片将 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入核心界面，消除硬编码文案。
  2. **多皮肤动态令牌系统**：兼容 `EditingBayTokens` 深色视觉规范，通过 `EditingBayPalette.of(context)` 支持深色专业版 / 浅色版 / 高对比度 + 4 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`），满足商业化多皮肤与无障碍合规。

## 二、目标范围与严格 6 文件边界（合计 16 处静态色清零）
1. `packages/studio_editor_ui/lib/studio_workbench_inspector.dart`（4 处静态色清零至 `EditingBayPalette.of(context)`）
2. `packages/studio_editor_ui/lib/shell_panel_host.dart`（4 处静态色清零）
3. `packages/studio_editor_ui/lib/keyframe_curve_mini_graph.dart`（4 处静态色清零；`CustomPainter` 支持可选 `EditingBayPalette? palette` 动态传入，默认回退 `darkPro`）
4. `packages/studio_editor_ui/lib/workbench_motion_language.dart`（4 处静态色清零）
5. `packages/studio_editor_ui/test/workbench_inspector_host_curve_motion_skin_m60_20270101_test.dart`（新增 T1–T5 纯 RED → GREEN 守卫）
6. `docs/plans/2027-01-01-slice-m60-4panels-dynamic-skin-r1.md`（本规划文档）

## 三、剪映交互对齐与设计约束（仅借鉴层级与手感，严禁抄袭素材/品牌）
- **检视器/曲线/面板宿主视觉层级**：画布底色 `palette.canvas`、卡片面 `palette.surface`、浮层/曲线区 `palette.surfaceRaised`、分隔线 `palette.hairline` 与强调色 `palette.accent` 随 4 皮肤 × 4 强调色实时联动，默认 `darkPro` 保持 100% 兼容。
- **内联优先与触控合规**：零新增弹窗，交互触控区 `>= 48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零溢出，用户可见文案自然且不含「剪映式」等内部术语。
- **无障碍对比度**：`lightStudio` ≥ 4.5:1（WCAG AA），`highContrastDark`/`highContrastLight` ≥ 7.0:1（AAA）。

## 四、TDD 验收计划（T1–T5，齐 4/4 后严格纯 RED → GREEN）
- **T1**：默认 `darkPro` 渲染 M60 组件零回归。
- **T2**：4 皮肤 × 4 强调色动态联动实渲颜色 + WCAG AA/AAA 对比度校验。
- **T3**：`lightStudio` 与 `highContrastLight` 在三视口零溢出。
- **T4**：4 份源码零残留静态 `EditingBayTokens.*` 颜色常量。
- **T5**：Web-safe 与商业红线守卫（零 `package:flutter/material.dart`、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零弹窗、零 `Color(0x`、零「剪映式」）。

## 五、诚实声明
本切片验收限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行或六端全量完成。

## 六、文档修改记录
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初版纯规划：锁定 4 份工作台检视器/面板宿主/曲线小图/动效语言文件 16 处静态色动态皮肤清零范围与 T1–T5 纯 RED → GREEN 方案 |

## 七、R2 实施与实测记录（云端 Linux 口径）
- **日期**：2027-01-01（`art/m60-4panels-dynamic-skin-20270101`）
- **纯 RED 实证**：未改 `lib/` 前实跑 `workbench_inspector_host_curve_motion_skin_m60_20270101_test.dart` → `M60_PURE_RED_EXIT_CODE=1`（`+1 -4`，T4 检出 4 份源码残留静态 `EditingBayTokens.*` 颜色）。
- **GREEN 实证**：
  - 4 份文件（`studio_workbench_inspector.dart` 5 含 `focusRing`、`shell_panel_host.dart` 4、`keyframe_curve_mini_graph.dart` 4、`workbench_motion_language.dart` 4）合计 **17/17 处静态色清零**，统一接入 `EditingBayPalette.of(context)`（`KeyframeCurvePainter` 与 `MotionLanguageLegend.colorForChannel/colorForTransition` 均支持可选 `EditingBayPalette? palette` 动态传入，默认回退 `darkPro`）。
  - `flutter analyze --no-pub` 5 项 → **`No issues found!`**。
  - 严格串行回归（`--concurrency=1`）：`m60` `5/5` + 3 份既有曲线/动效测试全绿。
- **诚实声明**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行或六端全量完成。

### R2 修改记录追加
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R2 | 2027-01-01 | 完成 4 份工作台文件 17/17 静态色 M47 动态皮肤清零与纯 RED → GREEN 串行回归验证 |
