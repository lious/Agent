# Slice A16 规划 R1：`AudioMixerKeyframesStrip` 时间线选中联动、轨道筛选芯片与确定性混音摘要

> **基线**：`6649ccc1`（`feat/studio-foundation-20261125`）
> **工作区 / 分支**：`/workspace/studio-audio-a16-mixer-selection-filter-summary-20261225` · `audio/a16-mixer-selection-filter-summary-20261225` · `origin push=DISABLED`
> **状态**：Plan R1（纯规划提交，齐 4/4 同伴审查前不编码、不写测试）

---

## 1. 所属总清单位置（两组总清单并行保留，一组不能顶掉另一组）

**第一组（2026-12-18 五项）**
1. Undo/Redo：本切片所有混音与关键帧写入继续沿用既有单步 `SetAudioTrackState` / `SetClipGain` / `SetGainKeyframe` / `RemoveGainKeyframe`，保持 1 步可撤销/重做。
2. Agent 时间线路由：保留，本切片不修改 Agent 路由代码。
3. 跨端工程互通与归档：保留，本切片不修改跨端归档与配对代码。
4. 后台任务中心：保留，本切片不修改后台任务中心代码。
5. 全量测试：保留；本切片仅新增云端 Linux Flutter Widget 单元测试与 A5 回归，不提前编写六端 10000+ 用例。

**第二组（其余遗留项）**
6. 时间线预览与导出一致 PEC：保留；不宣称总体预览与导出一致。
7. 美术设计与商业化 UI 工作台：本切片遵循 `EditingBayTokens` 深色分层与全量 `>=48×48dp` 触控规范。
8. 音频 / 字幕 / 跨端三条专项线收口：**本切片归属音频专项线**，聚焦桌面/移动主路径混音与 I-009 音量关键帧交互条 `AudioMixerKeyframesStrip` 的剪映对齐打磨。
9. 六端全量可视化交互测试（每端 ≥10000 条，iOS、Android、Windows、Linux、macOS、Web 各自独立计数）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

---

## 2. 现状问题与剪映交互对齐

目标文件：`packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`（737 行，100% Web-safe，当前仅依赖 `material_ui`、`studio_document`、`professional_nle_adapter`、`professional_workbench_controller`、`workbench_editing_bay_theme`）。

现存 3 处桌面/移动主路径体验缺口：
1. **未联动时间线选中音频片段（剪映对齐缺口）**：在剪映中，点击时间线某条音频片段，右侧混音与音量关键帧面板会立即锁定该片段；多选多条音频片段时不会静默改写首片段。目前 `AudioMixerKeyframesStrip` 仅读取私有 `_selectedClipId` 或回退 `audioClips.first`。
2. **多轨工程缺少快速筛选**：当视频轨、字幕轨、多条音频轨并存时，手机竖屏/横屏下难以快速聚焦音频轨（可调静音/独奏）或排查视觉/字幕轨状态。
3. **缺少头部状态摘要徽章与确定性混音摘要复制**：排障与复核音频混音状态时，缺少一眼可见的静音/独奏计数与目标片段徽章，也没有一键复制确定性纯文本摘要（含永久诚实锁）的入口。

---

## 3. 方案设计与对比

- **方案 A（仅改 UI 样式，不接时间线选中与多选 fail-closed）**：改动小，但未补齐剪映「点选即编辑、多选不猜」的核心习惯。
- **方案 B（采用，剪映对齐 + 零破坏向后兼容）**：
  1. **时间线选中音频片段自动联动 + 多选歧义 fail-closed**：
     - 监听 `widget.controller.session` 的选中 ID 集合签名；每当时间线选中集合变化时，复位面板手工覆盖 `_selectedClipId = null` 并复位 `_copiedSummary = false`。
     - 当 `_selectedClipId != null`（用户在面板内显式点了某枚 `clipChipKey`）→ 直接操作该芯片对应音频片段（100% 保留 A5 既有行为）。
     - 当 `_selectedClipId == null` 时检查 `widget.controller.session.selected` 命中的有效音频片段：
       - 命中 **`>1` 条音频片段**：进入多选歧义态，点击静态增益预设或添加/删除关键帧时 fail-closed 内联报错 `AMBIGUOUS_AUDIO_SELECTION`（零文档写入，零弹窗）；
       - 命中 **`1` 条音频片段**：自动锁定该音频片段（单选即编辑，支持 1 步 Undo/Redo）；
       - 命中 **`0` 条音频片段**：保持 A5 既有回退 `audioClips.first`。
  2. **3 枚 `>=48×48dp` 轨道筛选芯片（默认 `全部`，100% 兼容 A5）**：
     - `Key('a16-mixer-filter-all')`（`全部`）、`Key('a16-mixer-filter-audio')`（`音频轨`）、`Key('a16-mixer-filter-visual')`（`视频与字幕轨`），选中态用 `EditingBayTokens.accent` / `onAccent` 高亮；
     - 筛选结果为空时展示原位空态 `Key('a16-mixer-filter-empty')`，不弹窗；
     - 音频轨 M/S 继续走官方 `SetAudioTrackState`，视频/字幕轨 M/S 继续在准入处原位拒绝 `FEATURE_NOT_IMPLEMENTED`。
  3. **响应式头部状态徽章 + 确定性混音摘要复制**：
     - 头部改响应式 `Wrap`，新增状态徽章 `Key('a16-mixer-status-badge')`（展示音频轨静音/独奏计数、目标片段或 `多选歧义`、关键帧数）；
     - 新增公开常量 `permanentHonestyLocks`（5 项永久诚实锁）与纯静态方法 `AudioMixerKeyframesStrip.buildDeterministicMixerSummary(...)`（零时间戳、零随机数，包含轨道列表状态、目标片段/多选歧义态、静态增益与关键帧数、全部 5 项永久诚实锁及 `syncLockUntouched=true; sixPlatformVerified=false`）；
     - 新增 `>=48×48dp` 复制按钮 `Key('a16-copy-mixer-summary')`（`复制混音摘要`）与原位回执 `Key('a16-copied-mixer-summary-badge')`（`已复制混音摘要`），切换筛选、切换片段或执行任何混音/关键帧操作自动复位，零弹窗。

---

## 4. 严格变更范围（编码阶段 ≤ 3 文件，零冲突）

1. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`（仅新增 1 条 `import 'package:flutter/services.dart';`，100% Web-safe）。
2. `packages/studio_editor_ui/test/audio_mixer_keyframes_strip_a16_20261225_test.dart`（新建，T1–T5，严格先纯 RED 后 GREEN）。
3. `docs/plans/2026-12-25-slice-a16-audio-mixer-selection-filter-summary.md`（本规划文档 §7 补录审阅与实跑记录）。

**冲突核对**：与最新主线 `6649ccc1` 及在途 **U10（`desktop_workbench_shell.dart`）**、**M17（`qa_erase_workbench_panel.dart`）**、**X14（`offline_media_relink_panel.dart`）**、**C13（`caption_export_readiness_gate_strip.dart`）** 严格零文件冲突。

---

## 5. 自审与红线核对清单

- 官方 I-023 Pulse 路径（`prepare/poll/dispatch`）与官方 limiter 导出门禁（`defaultExportUsesLimiter == false`）零触碰；
- 视频/字幕轨静音/solo 继续在准入处拒绝 `FEATURE_NOT_IMPLEMENTED`；音频轨静音/solo 继续走 `SetAudioTrackState`；绝不打开或改写 `syncLock`；
- 100% Web-safe：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `Color(0x...)` / 弹窗（`showDialog`/`AlertDialog`/`showModalBottomSheet`） / `DateTime.now` / `Timer.`；
- 全部交互按钮与筛选芯片满足 `>=48×48dp`（`EditingBayTokens.minTouch`）；
- 云端 Linux 局部单测口径诚实声明：不宣称真机硬件、I-023 关闭、默认导出启用 limiter 或六端真机验收。

---

## 6. 测试矩阵（严格先纯 RED 后 GREEN）

- **T1（时间线单选联动与面板手工覆盖）**：时间线单选第 2 条音频片段自动锁定并写入关键帧，1 步 Undo/Redo 生效；面板内点选其他片段芯片可显式覆盖；再次切换时间线选中集合自动跟随新选中项。
- **T2（多选歧义 fail-closed 与轨道筛选芯片）**：时间线多选 2 条音频片段后点击静态增益/添加关键帧原位报错 `AMBIGUOUS_AUDIO_SELECTION` 且零写入；切换 `全部` / `音频轨` / `视频与字幕轨` 芯片正确过滤并保持视频/字幕轨 M/S 拒绝 `FEATURE_NOT_IMPLEMENTED`。
- **T3（确定性混音摘要复制与自动复位）**：连续两次调用 `buildDeterministicMixerSummary` 字节级一致且包含全部 5 项永久诚实锁、`syncLockUntouched=true`、`sixPlatformVerified=false`；点击 `a16-copy-mixer-summary` 写入模拟 `Clipboard` 并显示 `a16-copied-mixer-summary-badge`，切换筛选或触发混音操作后自动复位。
- **T4（三视口响应与触控热区）**：`1280×800`、`390×844`、`844×390` 零 `RenderFlex` 溢出、零弹窗，新增筛选芯片与复制按钮均 `>=48×48dp`。
- **T5（静态 Web-safe 与音频红线守卫）**：过滤 `//` 注释行扫描 `lib/audio_mixer_keyframes_strip.dart`，确认零禁用 import/硬编码色值/弹窗/时钟/官方门禁引用，且包含全部 5 项永久诚实锁。
- **回归**：串行回归既有 `test/audio_mixer_keyframes_strip_a5_20261225_test.dart`。

---

## 7. 修改记录

- **2026-12-25（R1 初稿与自审，基线 `6649ccc1`）**：
  - 改前：尚无 Slice A16 规划；`AudioMixerKeyframesStrip` 未联动时间线选中音频片段，缺少多选歧义保护、轨道筛选芯片、状态徽章与确定性混音摘要复制。
  - 改后：新建本规划文档，明确剪映交互对齐、3 文件范围、T1–T5 测试矩阵、两组总清单与音频红线；提交 `Studio开发` 请 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 审查，齐 4/4 前不编码。
- **2026-12-25（4/4 规划通过 + RED → GREEN 编码落实）**：
  - 改前：规划 R1（`63699be1`）齐 4/4（`@字幕导出`、`@美术设计`、`@啾啾`、`@跨端`），尚未编写测试与实现。
  - 改后：
    1. 严格先纯 RED 编写 `packages/studio_editor_ui/test/audio_mixer_keyframes_strip_a16_20261225_test.dart`（T1–T5），确认 `PURE_RED_EXIT_CODE=1`；
    2. 采纳 `@啾啾` 两条非阻塞提示实现 `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`：仅当 `controller.session.selected` 的 clip ID 集合签名发生变化时才清除面板手工覆盖 `_selectedClipId`；5 项 `permanentHonestyLocks` 直接沿用 A15 原文；
    3. 云端 Linux 本地实跑 `flutter analyze --no-pub lib/audio_mixer_keyframes_strip.dart test/audio_mixer_keyframes_strip_a16_20261225_test.dart` → `No issues found!`，串行 `flutter test --no-pub --concurrency=1` 跑 A16（`5/5`）+ A5（`6/6`）= **`11/11 All tests passed!`**（口径仅限云端 Linux 静态检查与 Widget 单元测试，不宣称真机硬件、I-023 关闭、默认导出启用 limiter 或六端验收）。
