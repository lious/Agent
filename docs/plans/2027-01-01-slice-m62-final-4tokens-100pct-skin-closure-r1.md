# Slice M62 纯规划 R1：收官最后 4 份活跃编辑器 UI 文件（4 处静态色）实现 `studio_editor_ui/lib/` 100% M47 动态皮肤清零

- **日期 / 基线**：2027-01-01 · 基线 `d19288ca`（`origin/feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-art-m62-100pct-skin-closure-20270101` · `art/m62-100pct-skin-closure-20270101`（`origin push=DISABLED`）
- **分工核对**：已先 `git fetch origin feat/studio-foundation-20261125` 核对 `docs/plans/HANDOFF.md` 认领表，本切片严格限定以下 6 文件，与 `M61`、`X50`、`C48`、`PEC ②-c2`/`②-c3` 及共享 barrel `studio_editor_ui.dart` 零冲突。合入 `M61` + `M62` 后，整个 `packages/studio_editor_ui/lib/`（除主题定义文件 `workbench_editing_bay_theme.dart`/`workbench_visual_language.dart` 与已关闭的 `caption_source_range_crop_panel.dart` 外）将实现 **100% 静态 `EditingBayTokens` 颜色常量清零**！

## 一、总清单完整保留（不互相替代）
- **组 A（2026-12-18 五项）**：1. Undo/Redo，2. Agent 时间线路由，3. 跨端工程互通与归档，4. 后台任务中心，5. 全量测试。
- **组 B（其余主计划）**：1. 时间线预览与导出一致 PEC，2. 美术设计与商业化 UI 工作台（本切片归属），3. 音频/字幕/跨端三条专项线收口，4. 六端全量可视化交互测试（暂停至功能/UI 收口后再跑）。
- **2026-12-31 两项商业化总清单**：
  1. **全站多语言接入**：分切片将 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）接入核心界面，消除硬编码文案。
  2. **多皮肤动态令牌系统**：兼容 `EditingBayTokens` 深色视觉规范，通过 `EditingBayPalette.of(context)` 支持深色专业版 / 浅色版 / 高对比度 + 4 强调色预设（`iceBlue`/`emerald`/`amber`/`coral`），满足商业化多皮肤与无障碍合规。

## 二、目标范围与严格 6 文件边界（合计最后 4 处静态色清零）
1. `packages/studio_editor_ui/lib/inspector_dip_to_color_controls.dart`（1 处静态 `surface` 清零）
2. `packages/studio_editor_ui/lib/inspector_iris_wipe_controls.dart`（1 处静态 `surface` 清零）
3. `packages/studio_editor_ui/lib/pointer_timeline.dart`（1 处静态 `focusRing` 清零）
4. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`（1 处静态 `focusRing` 清零）
5. `packages/studio_editor_ui/test/workbench_final_4tokens_skin_closure_m62_20270101_test.dart`（新增 T1–T5 纯 RED → GREEN 守卫 + 全包静态色清零守卫）
6. `docs/plans/2027-01-01-slice-m62-final-4tokens-100pct-skin-closure-r1.md`（本规划文档）

## 三、剪映交互对齐与设计约束（仅借鉴层级与手感，严禁抄袭素材/品牌）
- **转场检视器与时间线聚焦环一致性**：转场颜色卡片底色与时间线键盘/指针焦点环均动态跟随 `EditingBayPalette.of(context)`（4 皮肤 × 4 强调色），默认 `darkPro` 100% 兼容零回归。
- **内联优先与触控合规**：零新增弹窗，三视口（`1280×800` / `390×844` / `844×390`）零溢出，用户可见文案不含「剪映式」等内部术语。
- **无障碍对比度**：`lightStudio` ≥ 4.5:1（WCAG AA），`highContrastDark`/`highContrastLight` ≥ 7.0:1（AAA）。

## 四、TDD 验收计划（T1–T5，齐 4/4 后严格纯 RED → GREEN）
- **T1**：默认 `darkPro` 渲染零回归。
- **T2**：4 皮肤 × 4 强调色动态更新色卡底色与焦点环颜色 + WCAG AA/AAA 对比度校验。
- **T3**：`lightStudio` 与 `highContrastLight` 三视口零溢出。
- **T4**：4 份源码零残留静态 `EditingBayTokens.*` 颜色常量（含 `surface`/`focusRing`）。
- **T5**：Web-safe 与商业红线守卫（零 `package:flutter/material.dart`、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零新增弹窗、零「剪映式」）。

## 五、诚实声明
本切片验收限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 主题原生监听、跨重启落盘、付费接口、模型权重下载、商店发行或六端全量完成。

## 六、文档修改记录
| 版本 | 日期 | 修改摘要 |
| --- | --- | --- |
| R1 | 2027-01-01 | 初版纯规划：锁定 `studio_editor_ui/lib/` 最后 4 份活跃文件的 4 处静态色清零方案，实现全包 M47 动态皮肤 100% 收口 |

## 七、R2 实施与实测记录（2027-01-01）
- **纯 RED**：未改 `lib/` 前运行 `workbench_final_4tokens_skin_closure_m62_20270101_test.dart` → `M62_PURE_RED_EXIT_CODE=1`（`+4 -1`：T4 捕获 `pointer_timeline.dart` 与 `pro_timeline_editor.dart` 代码行静态 `EditingBayTokens.focusRing` 常量，零编译错）。
- **GREEN 实施（实际改动严格 4 文件）**：
  1. `packages/studio_editor_ui/lib/pointer_timeline.dart`：L713 ghost 片段 `const Color(EditingBayTokens.focusRing)` → `Color(palette.focusRing)`。
  2. `packages/studio_editor_ui/lib/pro_timeline_editor.dart`：L628 `timeline-snap-guide` `const Color(EditingBayTokens.focusRing)` → `Color(EditingBayPalette.of(context).focusRing)`。
  3. 诚实披露：`inspector_dip_to_color_controls.dart` 与 `inspector_iris_wipe_controls.dart` 仅在 L1 注释中含有 `EditingBayTokens.surface`（为兼容既有的 M23/M25 静态文本守卫测试），代码行早已 0 处静态色，因此无需改动这两份源码。
- **实测结果**：
  - `flutter analyze --no-pub` 4 项 → **`No issues found!`**；
  - 3 份套件严格串行回归（`--concurrency=1`：`m62` `5/5` + `m23` `5/5` + `m25` `5/5`）→ **`15/15 All tests passed!`**。
| R2 | 2027-01-01 | 完成纯 RED → GREEN 实施，清零最后 2 处代码行静态 `focusRing`（连同 M61 实现 `studio_editor_ui/lib/` 活跃代码 100% 动态皮肤清零），`flutter analyze` 零问题，3 文件串行 `15/15` 全绿 |

## 八、R3 复测修正与真正 100% 全包清零实测（2027-01-01，基线 `345c3a79`）
- **响应 `@啾啾` 复测意见（采用方案 A）**：
  1. 将工作区刷新至已合入 M61+X50 的主线基线 `345c3a79`。
  2. 将 T4 升级为**支持跨行的全包活跃文件扫描**（正则 `EditingBayTokens\s*\.\s*(canvas|...|focusRing)\b`，扫描 `packages/studio_editor_ui/lib/` 下全部 `.dart` 活跃源码，仅排除主题定义 `workbench_editing_bay_theme.dart`/`workbench_visual_language.dart` 与已关闭项 `caption_source_range_crop_panel.dart`）。
  3. **纯 RED 复现**：未改 `lib/` 前运行 `m62` → `M62_R2_PURE_RED_EXIT_CODE=1`（`+4 -1`），精确报出全包剩余全部 4 处跨行/单行静态色：`media_bin_panel.dart`（`textPrimary`、`textSecondary`）、`pointer_timeline.dart`（`focusRing`）、`pro_timeline_editor.dart`（`focusRing`）。
  4. **GREEN 实施（严格 5 文件）**：清零 `media_bin_panel.dart` L1520–1521/L1534–1535 2 处跨行静态色 + `pointer_timeline.dart` L713 + `pro_timeline_editor.dart` L628。
- **实测结果**：
  - `flutter analyze --no-pub` 5 项 → **`No issues found!`**；
  - 严格串行回归（`m62` `5/5` + `m23` `5/5` + `m25` `5/5` + `media_bin` 既有回归）全部通过，全包活跃源码静态 `EditingBayTokens` 颜色常量真正达成 **100% 清零**。
| R3 | 2027-01-01 | 响应 `@啾啾` 复测采用方案 A：刷新基线 `345c3a79`，补清 `media_bin_panel.dart` 2 处跨行静态色并升级 T4 为跨行全包扫描，真正实现 `studio_editor_ui/lib/` 活跃源码 100% M47 动态皮肤清零 |
