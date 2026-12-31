# Slice A46 纯规划 R1：4 块播控/变速/吸附/性能 HUD 面板 M47 动态皮肤清零 + 5 语种 RTL 收口

- **日期**：2027-01-01（UTC+8）
- **责任助手**：`@音频`
- **独立工作区 / 分支 / 基线**：`/workspace/studio-audio-a46-4playback-skin-i18n-20270101` · `audio/a46-4playback-skin-i18n-20270101` · 基线 `5966f3bd`
- **口径声明**：本切片全部结论限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言或主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 一、必须完整保留的项目总清单

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求，等其他功能与界面工作完成后再继续）

### 组 B（其余待收口项）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（iOS/Android/Windows/Linux/macOS/Web 每端 ≥10000 条互不相同真实交互用例；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 2026-12-31 新增商业化收口两项（李帅确认）
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

---

## 二、目标与剪映交互对齐
- **目标**：在音频 UI 已 100% 收口且与在途切片（`A45`、`M58`、`X48`、`C47`、`PEC ②-b`）零冲突的前提下，推进全站商业化多皮肤 + 5 语种 RTL 收口，清零以下 4 块播控/变速/吸附/性能 HUD 组件中全部 **11 处** 静态 `EditingBayTokens` 颜色引用，并接入 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）与阿语 RTL 技术数值 LTR 守卫：
  1. `packages/studio_editor_ui/lib/snap_controls.dart`（4 处静态色清零，零 `Color(0x`，零「剪映式」）
  2. `packages/studio_editor_ui/lib/playback_perf_hud_strip.dart`（2 处静态色清零 + 5 语种 RTL，零 `Color(0x`，零「剪映式」）
  3. `packages/studio_editor_ui/lib/studio_workbench_transport.dart`（1 处静态色清零 + 5 语种 RTL，零 `Color(0x`，零「剪映式」）
  4. `packages/studio_editor_ui/lib/inspector_speed_curve_editor.dart`（4 处静态色清零 + 5 语种 RTL，零 `Color(0x`，零「剪映式」）
- **剪映交互对齐**：遵循剪映式播控条（播放/暂停/逐帧/循环单步即达、零模态弹窗）、吸附开关与性能 HUD 非遮挡内联条、曲线变速预设单点切换与可逆编辑习惯；所有面向用户文案使用自然本地化表达，严禁出现「剪映式」字样。

---

## 三、方案对比与选型
- **方案 A（采用）**：新增轻量 Web-safe 本地化文件 `packages/studio_editor_ui/lib/playback_controls_i18n.dart`，统一承接 4 块面板的 5 语种文案（无 `WorkbenchLocaleScope` 时默认回退保持历史文案与公开 Key 100% 兼容）；4 块面板全部改由 `EditingBayPalette.of(context)` 驱动 4 皮肤 × 4 强调色，并在阿语 RTL 下对时间码/帧率/倍速/采样指标加 `Directionality(textDirection: TextDirection.ltr)` 守卫（`a46-snap-technical-ltr`、`a46-perf-hud-technical-ltr`、`a46-transport-technical-ltr`、`a46-speed-curve-technical-ltr`）。
- **方案 B（不采用）**：把文案耦合进共享 barrel 或全局大字典，会与其他在途切片产生合并冲突，且不利于局部单测与 Web-safe 边界核验。

---

## 四、严格 8 文件变更边界与前置披露
1. `packages/studio_editor_ui/lib/playback_controls_i18n.dart`（新增：5 语种本地化 helper）
2. `packages/studio_editor_ui/lib/snap_controls.dart`（4 处静态色清零 + 5 语种 RTL）
3. `packages/studio_editor_ui/lib/playback_perf_hud_strip.dart`（2 处静态色清零 + 5 语种 RTL）
4. `packages/studio_editor_ui/lib/studio_workbench_transport.dart`（1 处静态色清零 + 5 语种 RTL）
5. `packages/studio_editor_ui/lib/inspector_speed_curve_editor.dart`（4 处静态色清零 + 5 语种 RTL）
6. `packages/studio_editor_ui/test/playback_4panels_skin_i18n_a46_20270101_test.dart`（新增 T1–T6：默认无 Scope 兼容、4 皮肤 × 4 强调色实渲与 AA/AAA 对比度、5 语种热切换且英文零残留中文、阿语 RTL + 4 处技术 LTR 守卫、三视口零溢出零弹窗与 ≥48×48dp 触控区、Web-safe 红线与 4 文件零静态色残留守卫）
7. `packages/studio_editor_ui/test/studio_workbench_transport_u12_20261227_test.dart`（**前置披露**：L328 对 `studio_workbench_transport.dart` 显式导入清单做了精确列表断言，编码时仅同步补入 `import 'package:studio_editor_ui/playback_controls_i18n.dart';` 1 行）
8. `docs/plans/2027-01-01-slice-a46-4playback-skin-i18n-r1.md`（本规划文档，编码完成后追加 R2 实测实证）

---

## 五、纯 RED → GREEN TDD 与串行回归计划
1. **纯 RED**：未改 `lib/` 前先写 `test/playback_4panels_skin_i18n_a46_20270101_test.dart`（T1–T6）并串行运行，确认真实运行时断言失败（`A46_PURE_RED_EXIT_CODE=1`）。
2. **GREEN**：实施上述改动后，`flutter analyze --no-pub` 7 份 Dart 文件须 `No issues found!`，并严格按 `--concurrency=1` 单文件串行跑通 `a46` 新测 + `timeline_editing_bay_tokens_20261219_test.dart` + `ui_batch53_hud_proxy_dark_tokens_20261224_test.dart` + `studio_workbench_transport_u12_20261227_test.dart` + `inspector_speed_curve_editor_20261217_test.dart` + `strip_editing_bay_tokens_conformance_20261219_test.dart`。
3. **自审红线**：零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `package:flutter/material.dart`、零共享 barrel 导入、零 `Color(0x`、零模态弹窗、零 `DateTime.now`/`Timer.`、零触碰 `SetAudioTrackState`/`syncLock`/`LimiterExportAdmission`/I-023/schema v9。

---

## 六、修改记录
| 轮次 | 文档 | 节次 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1（2027-01-01） | `docs/plans/2027-01-01-slice-a46-4playback-skin-i18n-r1.md` | 全文 | 无 | 新建 Slice A46 纯规划 R1：明确 4 块播控/变速/吸附/性能 HUD 面板 11 处静态色清零 + 5 语种 RTL 方案、前置披露 `u12` 测试导入清单 1 行同步、严格 8 文件边界、纯 RED→GREEN TDD 与完整总清单 | 初稿送审（齐 4/4 前不编码） |

---

## R2 实施与串行复验实证记录（2027-01-01，UTC+8）
- **改动文件（严格 8 文件）**：
  1. `packages/studio_editor_ui/lib/playback_controls_i18n.dart`（新增：5 语种 `zh-CN`/`en`/`ja`/`es`/`ar` helper；无 Scope 时默认回退兼容历史文案与公开 Key）
  2. `packages/studio_editor_ui/lib/snap_controls.dart`（4/4 处静态色清零，`_SnapRuler` 动态接收 `EditingBayPalette.of(context)`）
  3. `packages/studio_editor_ui/lib/playback_perf_hud_strip.dart`（2/2 处静态色清零，接入 5 语种与 `a46-perf-hud-technical-ltr` 守卫）
  4. `packages/studio_editor_ui/lib/studio_workbench_transport.dart`（1/1 处静态色清零，保留 `cardRadius` 与 6 项诚实锁，接入 5 语种与 `a46-transport-technical-ltr` 守卫）
  5. `packages/studio_editor_ui/lib/inspector_speed_curve_editor.dart`（4/4 处静态色清零，`_SpeedCurvePainter` 动态接收 `EditingBayPalette.of(context)`，接入 5 语种与 `a46-speed-curve-technical-ltr` 守卫）
  6. `packages/studio_editor_ui/test/playback_4panels_skin_i18n_a46_20270101_test.dart`（新增 T1–T6）
  7. `packages/studio_editor_ui/test/studio_workbench_transport_u12_20261227_test.dart`（按 R1 前置披露在 L328 同步补入 `playback_controls_i18n.dart` 1 行）
  8. `docs/plans/2027-01-01-slice-a46-4playback-skin-i18n-r1.md`（追加本节 R2 记录）
- **纯 RED 实证**：未改 `lib/` 前实跑 `a46` 测试 → `A46_PURE_RED_EXIT_CODE=1`（`+2 -4`，T2/T3/T4/T6 真实断言失败）。
- **GREEN 与串行回归实证**：
  - `flutter analyze --no-pub` 7 项 → `No issues found!`
  - 6 份测试文件严格串行（`--concurrency=1`）：`a46` `6/6` + `u12` `5/5` + `timeline_editing_bay_tokens` `2/2` + `ui_batch53` `2/2` + `inspector_speed_curve_editor` `7/7` + `strip_editing_bay_tokens_conformance` `3/3` → **`25/25 All tests passed!`**
- **口径声明**：限云端 Linux 静态检查与串行 Flutter 测试口径，不宣称物理真机验收、OS 语言/主题原生监听、跨重启落盘、付费接口、商店发行、六端全量完成、PEC 整体达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
