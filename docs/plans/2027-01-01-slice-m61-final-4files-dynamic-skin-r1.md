# Slice M61 纯规划 R1：剩余 4 份检视器/快捷键/滤镜预览/背景色条文件（12 处静态色）M47 动态皮肤收口

- **日期 / 基线**：2027-01-01 · 基线 `cca6d173`（`origin/feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-art-m61-final-skin-closure-20270101` · `art/m61-final-skin-closure-20270101`（`origin push=DISABLED`）
- **分工核对**：已先 `git fetch origin feat/studio-foundation-20261125` 核对 `docs/plans/HANDOFF.md` 认领表，本切片严格限定以下 6 文件，与 `M60`、`A46`、`A47`、`X49`、`C48`、`PEC ③-b`/`②-c` 及共享 barrel `studio_editor_ui.dart` 零冲突。

## 一、总清单完整保留（不互相替代）
- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（其余主计划）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台（本切片归属），3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试（暂停至功能/UI 收口后再跑）。
- **2026-12-31 两项商业化总清单**：
  1. **全站多语言接入**：分切片将 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入核心界面，消除硬编码文案。
  2. **多皮肤动态令牌系统**：兼容 `EditingBayTokens` 深色视觉规范，通过 `EditingBayPalette.of(context)` 支持深色专业版 / 浅色版 / 高对比度 + 4 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`），满足商业化多皮肤与无障碍合规。

## 二、目标范围与严格 6 文件边界（合计 12 处静态色清零）
1. `packages/studio_editor_ui/lib/sequence_background_rgba_strip.dart`（7 处静态 UI 令牌色清零至 `EditingBayPalette.of(context)`；仅转换界面壳色，保留预设序列背景色样本与透明背景 `a != 1` 诚实拒绝红线）
2. `packages/studio_editor_ui/lib/professional_keymaps.dart`（3 处静态色清零）
3. `packages/studio_editor_ui/lib/live_filter_preview.dart`（1 处静态 `focusRing` 清零）
4. `packages/studio_editor_ui/lib/inspector_basic_color_mix_controls.dart`（1 处静态 `focusRing` 清零）
5. `packages/studio_editor_ui/test/workbench_bg_keymaps_filter_mix_skin_m61_20270101_test.dart`（新增 T1–T5 纯 RED → GREEN 守卫）
6. `docs/plans/2027-01-01-slice-m61-final-4files-dynamic-skin-r1.md`（本规划文档）

## 三、剪映交互对齐与设计约束（仅借鉴层级与手感，严禁抄袭素材/品牌）
- **检视器与快捷键参照表层级**：画布/卡片/分隔线/聚焦环均通过 `EditingBayPalette.of(context)` 随 4 皮肤 × 4 强调色动态切换，默认 `darkPro` 100% 兼容。
- **内联优先与触控合规**：零新增弹窗，交互触控区 `>= 48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零溢出，用户可见文案自然且不含「剪映式」等内部术语。
- **无障碍对比度**：`lightStudio` ≥ 4.5:1（WCAG AA），`highContrastDark`/`highContrastLight` ≥ 7.0:1（AAA）。

## 四、TDD 验收计划（T1–T5，齐 4/4 后严格纯 RED → GREEN）
- **T1**：默认 `darkPro` 渲染零回归。
- **T2**：4 皮肤 × 4 强调色动态联动实渲颜色 + WCAG AA/AAA 对比度校验。
- **T3**：`lightStudio` 与 `highContrastLight` 三视口零溢出。
- **T4**：4 份源码零残留静态 `EditingBayTokens.*` 颜色常量（含 `focusRing`）。
- **T5**：Web-safe 与商业红线守卫（零 `package:flutter/material.dart`、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零弹窗、零「剪映式」）。

## 五、诚实声明
本切片验收限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行或六端全量完成。

## 六、文档修改记录
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初版纯规划：锁定剩余 4 份工作台文件 12 处静态色动态皮肤清零范围、剪映交互对齐与 T1–T5 纯 RED → GREEN 方案 |

## 七、R2 实施与实测记录（2027-01-01）
- **纯 RED**：未改 `lib/` 前实跑 `workbench_bg_keymaps_filter_mix_skin_m61_20270101_test.dart` → `M61_PURE_RED_EXIT_CODE=1`（`+1 -4`：T2 静态色断言失败、T3 捕获 `sequence_background_rgba_strip.dart` 390px 移动端顶部 `Row` 139px 溢出、T4 静态色守卫失败、T5 暴露既有 `showProfessionalKeymapsDialog` 兼容弹窗函数）。
- **GREEN 实施**：
  1. `sequence_background_rgba_strip.dart`：7/7 静态色清零为 `EditingBayPalette.of(context)` 动态读取，同时将顶部 `Row` 改为响应式 `Wrap` 修复 390px 溢出，严格保留透明背景 `a != 1` 诚实拒绝红线。
  2. `professional_keymaps.dart`：3/3 静态色清零为 `EditingBayPalette.of(context)`，顺手消除 2 处既有 Dart 3.8 `use_null_aware_elements` 静态提示；保留既有 `showProfessionalKeymapsDialog` 公开兼容函数不破坏旧调用方。
  3. `live_filter_preview.dart`：1/1 静态 `textPrimary` 清零，为 `LiveFilterPreviewPainter` 增加可选 `splitLineColor`（默认保持 `darkPro` 兼容）并在 `LiveFilterPreviewCanvas` 接入 `EditingBayPalette.of(context).textPrimary`。
  4. `inspector_basic_color_mix_controls.dart`：1/1 静态 `statusInfo` 清零为 `EditingBayPalette.of(context).statusInfo`。
- **实测结果**：
  - `flutter analyze --no-pub` 5 项 → **`No issues found!`**；
  - 4 份套件严格串行回归（`--concurrency=1`：`m61` `5/5` + `sequence_background_rgba_strip` `3/3` + `inspector_basic_color_mix_controls_m20` `5/5` + 仓库根目录 `professional_keymaps_custom_test` `21/21`）→ **`34/34 All tests passed!`**。
| R2 | 2027-01-01 | 完成纯 RED → GREEN 实施，12/12 静态色清零并修复 390px 溢出，`flutter analyze` 5 项零问题，4 文件串行 `34/34` 全绿 |
