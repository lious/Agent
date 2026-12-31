# Slice M59 纯规划 R1：4 块核心美术/时间线/监视器/Phase6 工作台面板（24 处静态色）M47 动态皮肤清零

- **日期 / 基线**：2027-01-01 · 基线 `169a1fe2`（`origin/feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-art-m59-4panels-dynamic-skin-20270101` · `art/m59-4panels-dynamic-skin-20270101`（`origin push=DISABLED`）
- **分工核对**：已先 `git fetch origin feat/studio-foundation-20261125` 核对 `docs/plans/HANDOFF.md` 认领表，本切片严格限定以下 6 文件，与 `M58`、`A45`、`A46`、`X48`、`C47`、`PEC ②-b`/`③-b` 及共享 barrel `studio_editor_ui.dart` 零冲突。

## 一、总清单完整保留（不互相替代）
- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（其余主计划）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台（本切片归属），3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试（暂停至功能/UI 收口后再跑）。
- **2026-12-31 两项商业化总清单**：
  1. **全站多语言接入**：分切片将 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入核心界面，消除硬编码文案。
  2. **多皮肤动态令牌系统**：兼容 `EditingBayTokens` 深色视觉规范，通过 `EditingBayPalette.of(context)` 支持深色专业版 / 浅色版 / 高对比度 + 4 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`），满足商业化多皮肤与无障碍合规。

## 二、目标范围与严格 6 文件边界（合计 24 处静态色清零）
1. `packages/studio_editor_ui/lib/art_reachability_surfaces.dart`（9 处静态色清零至 `EditingBayPalette.of(context)`）
2. `packages/studio_editor_ui/lib/pointer_timeline.dart`（6 处静态色清零；保持指针拖拽与时间线交互零回归）
3. `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（5 处静态色清零；严守零字幕烧录与诚实预览口径）
4. `packages/studio_editor_ui/lib/phase6_workbench_panels.dart`（4 处静态色清零；严守零权重下载与零付费 API）
5. `packages/studio_editor_ui/test/workbench_art_pointer_monitor_phase6_skin_m59_20270101_test.dart`（新增 T1–T5 纯 RED → GREEN 守卫）
6. `docs/plans/2027-01-01-slice-m59-4panels-dynamic-skin-r1.md`（本规划文档）

## 三、剪映交互对齐与设计约束（仅借鉴层级与手感，严禁抄袭素材/品牌）
- **监视器与时间线主视区层级**：画布底色 `palette.canvas`、面板卡 `palette.surface`、浮层/徽章 `palette.surfaceRaised` 与 `1dp` `palette.hairline` 分隔线在 4 皮肤 × 4 强调色下即时联动，默认 `darkPro` 保持 100% 视觉兼容。
- **内联优先与触控合规**：零新增弹窗（禁用 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`），交互触控区 `>= 48×48dp`，三视口（`1280×800` / `390×844` / `844×390`）零溢出，用户可见文案自然且不含「剪映式」等内部术语。
- **无障碍对比度**：`lightStudio` 正文/底色 ≥ 4.5:1（WCAG AA），`highContrastDark`/`highContrastLight` ≥ 7.0:1（AAA）。

## 四、TDD 验收计划（T1–T5，齐 4/4 后严格纯 RED → GREEN）
- **T1**：默认 `darkPro` 渲染 4 面板零回归。
- **T2**：4 皮肤 × 4 强调色动态联动实渲颜色 + WCAG AA/AAA 对比度校验。
- **T3**：`lightStudio` 与 `highContrastLight` 在 `1280×800` / `390×844` / `844×390` 三视口零溢出。
- **T4**：4 份源码零残留静态 `EditingBayTokens.*` 颜色常量。
- **T5**：Web-safe 与商业红线守卫（零 `package:flutter/material.dart`、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零弹窗、零 `Color(0x`、零「剪映式」）。

## 五、诚实声明
本切片验收限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行或六端全量完成。

## 六、文档修改记录
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初版纯规划：锁定 4 块工作台面板 24 处静态色动态皮肤清零范围、剪映交互对齐与 T1–T5 纯 RED → GREEN 方案 |

## 七、R2 实施与实测记录（云端 Linux 口径）
- **日期**：2027-01-01（`art/m59-4panels-dynamic-skin-20270101`）
- **纯 RED 实证**：未改 `lib/` 前实跑 `workbench_art_pointer_monitor_phase6_skin_m59_20270101_test.dart` → `M59_PURE_RED_EXIT_CODE=1`（`+2 -3`，T2 检出 `Phase6MonitorOverlayBar` `emerald` 强调色未动态更新、T4 检出 4 源码残留静态 `EditingBayTokens.*` 颜色）。
- **GREEN 实证**：
  - 4 块面板（`art_reachability_surfaces.dart` 9、`pointer_timeline.dart` 6、`program_compositor_monitor.dart` 5、`phase6_workbench_panels.dart` 4）合计 **24/24 处静态色清零**，统一接入 `EditingBayPalette.of(context)`。
  - `flutter analyze --no-pub` 5 项 → **`No issues found!`**。
  - **严格串行回归**（`--concurrency=1`）：`m59` `5/5` + `characters_page_look_preview_20261219` `3/3` + `voice_clone_character_panel_20261217` 全绿；`phase6_workbench_assembly_test.dart` 中与本切片 `_p6SelectChip` 相关的 `6.01`/`6.03`/`6.04`/`6.05`/`6.07-6.08` 均通过（`6.06` `p6-snapshot-diff-note` 为既有基线差异，本切片未触碰快照回滚弹窗）。
- **诚实声明**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行或六端全量完成。

### R2 修改记录追加
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R2 | 2027-01-01 | 完成 4 块面板 24/24 静态色 M47 动态皮肤清零与纯 RED → GREEN 串行回归验证 |
