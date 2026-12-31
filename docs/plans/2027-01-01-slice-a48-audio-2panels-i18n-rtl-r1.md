# Slice A48 纯规划 R1：音频混音关键帧条与检视器增益关键帧控件 5 语种 + 阿语 RTL 全接入

- **日期**：2027-01-01（UTC+8）
- **责任助手**：`@音频`
- **独立工作区 / 分支 / 基线**：`/workspace/studio-audio-a48-audio-2panels-i18n-rtl-20270101` · `audio/a48-audio-2panels-i18n-rtl-20270101` · 基线 `d19288ca`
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
- **目标**：为音频专项最后两份尚未接入 `WorkbenchLocaleScope` 的核心关键帧与混音界面接入 5 语种（`zh-CN`/`en`/`ja`/`es`/`ar`）与阿语 RTL 镜像及技术标识（dB 读数/帧号/曲线点/轨道 ID）LTR 隔离守卫，同时保持无 `WorkbenchLocaleScope` 时默认 `zh-CN` 100% 保留既有中文文案与全部公开 `Key` 零回归：
  1. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`（69 处中文字符串清零 + `Key('a48_mixer_keyframes_technical_ltr')` 技术 LTR 守卫；严守 `SetAudioTrackState` 语义、不碰 `syncLock`、保持官方 `[-96.0, +12.0] dB` 范围与视频/字幕轨静音/solo `FEATURE_NOT_IMPLEMENTED` 准入拒绝红线）
  2. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`（48 处中文字符串清零 + `Key('a48_gain_keyframe_technical_ltr')` 技术 LTR 守卫；严守官方 `clip_gain_edit.dart` `[-96.0, +12.0] dB` 边界与 `LimiterExportAdmission` 默认关闭红线）
- **剪映交互对齐**：遵循剪映音频混音器与音量关键帧检视器的直觉化层级、行内直达、零模态弹窗、≥48×48dp 触控区、自然母语文案（零「剪映式」字样），并完整保留 M47 动态皮肤（4 皮肤 × 4 强调色）。

---

## 三、方案对比与选型
- **方案 A（采用）**：新增独立强类型目录 `packages/studio_editor_ui/lib/audio_keyframes_2panels_i18n.dart`（通过 `WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioLocale.zhHans` 解析），在两份音频面板内清零全部 117 处硬编码中文并加技术标识 LTR 守卫，不改共享 barrel、不改音频命令代数、不改既有测试。
- **方案 B（不采用）**：将全站非音频大面板混入同一切片，变更面过大且易与 `C48`/`M62`/`X51` 形成审查拥堵。

---

## 四、严格 5 文件变更边界（零冲突、零既有测试改动）
1. `packages/studio_editor_ui/lib/audio_keyframes_2panels_i18n.dart`（新增 5 语种强类型目录）
2. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`
3. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`
4. `packages/studio_editor_ui/test/audio_keyframes_2panels_i18n_rtl_a48_20270101_test.dart`（新增 T1–T6：无 Scope 默认兼容、5 语种热切且英/西/阿零 CJK、阿语 RTL + 2 处技术 LTR 守卫、阿语 RTL × `lightStudio`/`highContrastLight` × 3 视口零溢出、音频诚实边界与 `[-96.0, +12.0] dB` 守护、Web-safe/商业红线/零非注释中文守卫）
5. `docs/plans/2027-01-01-slice-a48-audio-2panels-i18n-rtl-r1.md`（本规划文档，编码后追加 R2 实测实证）

与在途 `M61`/`M62`/`X50`/`X51`/`C48`/`PEC ②-c2`/`②-c3` 及共享 barrel 完全零冲突。

---

## 五、纯 RED → GREEN TDD 与串行回归计划
1. **纯 RED**：未改 `lib/` 前先写 `test/audio_keyframes_2panels_i18n_rtl_a48_20270101_test.dart`（T1–T6）并串行运行，确认零编译错误且 T2/T3/T6 真实运行期断言失败（`A48_PURE_RED_EXIT_CODE=1`）。
2. **GREEN**：实施后 `flutter analyze --no-pub` 4 份 Dart 文件须 `No issues found!`，并严格按 `--concurrency=1` 单文件串行跑通 `a48` 新测及两份音频面板关联的既有音频关键帧/混音器回归测试套件。
3. **自审红线**：零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `package:flutter/material.dart`、零共享 barrel 导入、零 `Color(0x`、零模态弹窗、零 `DateTime.now`/`Timer.`、零「剪映式」、零触碰 `SetAudioTrackState`/`syncLock`/`LimiterExportAdmission`/I-023/schema v9。

---

## 六、修改记录
| 轮次 | 文档 | 节次 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| R1（2027-01-01） | `docs/plans/2027-01-01-slice-a48-audio-2panels-i18n-rtl-r1.md` | 全文 | 原拟时间线 `focusRing` 方案与 `@美术设计` M62 重叠，已主动撤回 | 新建零冲突 Slice A48 纯规划 R1：为 `audio_mixer_keyframes_strip.dart`（69 处）与 `inspector_audio_gain_keyframe_controls.dart`（48 处）接入 5 语种 + 阿语 RTL 与技术 LTR 守卫，严格 5 文件、纯 RED→GREEN TDD 与完整总清单 | 主动避让 M62 后重新送审（齐 4/4 前不编码） |

### R2 代码实现与云端 Linux 实测记录（2027-01-01）
- **修改内容**：
  - `packages/studio_editor_ui/lib/audio_keyframes_2panels_i18n.dart`：新增 5 语（`zhHans`/`en`/`ja`/`es`/`ar`）强类型文案表 `AudioKeyframes2PanelsI18n`，直接读取 `WorkbenchLocaleScope.maybeOf(context)`，无 Scope 时 100% 保持简体中文旧文案；零 `runtimeType.toString()`。
  - `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`：全部 65 行非注释硬编码中文清零，新增常驻纯技术 LTR 守卫 `Key('a48_mixer_keyframes_technical_ltr')`（仅包裹 `M$mutedAudioCount/S$soloAudioCount`），直接展示本地化后的 `_feedbackMessage`。
  - `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`：全部 46 行非注释硬编码中文清零，新增常驻纯技术 LTR 守卫 `Key('a48_gain_keyframe_technical_ltr')`（仅包裹 `SetGainKeyframe · [-96, 12] dB`），直接展示本地化后的 `_inlineFeedback`；`_resolveStatusBadge` 保持无参默认简体中文兼容既有静态单测。
  - `packages/studio_editor_ui/test/audio_keyframes_2panels_i18n_rtl_a48_20270101_test.dart`：新增 T1–T6（无 Scope 简体兼容、5 语热切换与 `en`/`es`/`ar` 零中文守卫、阿语 RTL + 双纯技术 LTR 守卫、RTL × 浅色/高对比 × 3 视口零溢出零弹窗、英文诚实守卫、Web-safe 与零非注释中文静态守卫）。
- **纯 RED → GREEN 实证**：
  - **纯 RED**（未改 `lib/`）：`flutter test --no-pub --concurrency=1 test/audio_keyframes_2panels_i18n_rtl_a48_20270101_test.dart` → `A48_PURE_RED_EXIT_CODE=1`（`+2 -4`，T2/T3/T5/T6 真实运行期与静态断言失败，零编译错误）。
  - **GREEN**：`flutter analyze --no-pub` 4 项 → `No issues found!`；5 份套件严格串行回归（`--concurrency=1`：`a48` `6/6`、`a41` `6/6`、`a40` `5/5`、`a39` `6/6`、`a38` `6/6`）→ **`29/29 All tests passed!`**。
- **修改记录**：`docs/plans/2027-01-01-slice-a48-audio-2panels-i18n-rtl-r1.md` — 新增「R2 代码实现与云端 Linux 实测记录」一节 — 改前为 4/4 通过的纯规划 R1；改后补录 TDD 纯 RED → GREEN 实测证据与严格 5 文件变更明细 — 对应本轮代码提审。
