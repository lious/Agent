# Slice A27 Plan R1: `AudioMixerKeyframesStrip` 剪映式深色混音器与 I-009 音量关键帧打磨

## 1. 范围定位与双总清单锚定

- **组 A（2026-12-18 五项总清单）**：
  1. Undo/Redo
  2. Agent 时间线路由
  3. 跨端工程互通与归档
  4. 后台任务中心
  5. 全量测试
- **组 B（其余剩余清单）**：
  1. 时间线预览与导出一致 PEC
  2. 美术设计与商业化 UI 工作台
  3. 音频 / 字幕 / 跨端三条专项线收口
  4. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

本切片直接推进 **组 B 第 3 项（音频专项线收口）+ 组 B 第 2 项（美术设计与商业化 UI 工作台）**，聚焦桌面与移动主壳面板（`professional_workbench_panels.dart` 已挂载）中的多轨混音与 I-009 音量关键帧原位组件 `AudioMixerKeyframesStrip`（`packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`）。

## 2. 方案对比与剪映交互对齐

- **方案 A（推荐，采纳）**：在 `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart` 原位打磨（零新增 import，100% Web-safe），对齐剪映「深色高对比、主状态一眼可读、选轨筛选/静音独奏/音量关键帧步进均在面板内一步完成、多选歧义 Fail-Closed 拒写、非音频轨 Mute/Solo 准入层 `FEATURE_NOT_IMPLEMENTED` 零弹窗提示、单次写操作 1 步原子 Undo」的交互习惯：
  1. **100% 保留兼容接口与既有语义**：保留全部既有构造参数（仅追加可选 `ValueChanged<String>? onSummaryCopied`）、16 枚静态 Key 与 `muteKey`/`soloKey`/`clipChipKey`/`keyframeChipKey`、5 项 `permanentHonestyLocks`、音频轨 Mute/Solo 走 `SetAudioTrackState`、视频/字幕轨 Mute/Solo 准入拒绝 `FEATURE_NOT_IMPLEMENTED`、`syncLock` 永不自动开启、官方 `LimiterExportAdmission` 不触碰。
  2. **无障碍 `Semantics(liveRegion: true)` 升级**：为 `statusBadgeKey`（五态：多选歧义 / 已设关键帧 / 待设关键帧 / 无音频片段 / 当前筛选无轨）、`copiedBadgeKey`、`feedbackBannerKey`、`filterEmptyKey` 全部补齐 `Semantics(liveRegion: true)`。
  3. **剪映式深色触控与全量按钮语义**：`_touchButton` 统一外包 `MergeSemantics + Semantics(button: true, selected: active, enabled: true)`，确保全部 12 枚固定按钮（筛选 3 枚 + 复制摘要 1 枚 + 时间步进 2 枚 + 增益步进 2 枚 + 插值 2 枚 + 添加/移除关键帧 2 枚）及动态轨 Mute/Solo、片段/关键帧芯片满足 `>=48×48dp` 触控热区与精确 `selected` 状态。
  4. **深色卡片表面规范**：外层总卡片与子卡片统一采用 `Material(color: ..., shape: RoundedRectangleBorder(...), clipBehavior: Clip.antiAlias)`，全量使用 `EditingBayTokens`，零硬编码 `Color(0x...)`。
  5. **同步复制回调与多路径无 `Timer.` 自动复位**：点击 `copySummaryKey` 同步触发 `onSummaryCopied`；在 `initState` / `didUpdateWidget` / `dispose` 监听 `widget.controller.session`，结合筛选切换、轨操作、关键帧写入与 controller 替换实现全路径无 `Timer.` 自动复位 `_copiedSummary`。
- **方案 B（否决）**：新建独立混音面板并弃用 `AudioMixerKeyframesStrip`。违背 2025-12-25「原位挂入主壳、不堆孤立面板」原则且会破坏 A5 / A16 既有测试。

## 3. 严格 3 文件边界与红线

1. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`（原位打磨，零新增 import，100% Web-safe）
2. `packages/studio_editor_ui/test/audio_mixer_keyframes_strip_a27_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-a27-audio-mixer-keyframes-polish.md`（本规划与 R2 实证记录）

- **红线**：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_editor_ui/studio_editor_ui.dart` / `package:studio_sdk/studio_sdk.dart` / `Color(0x` / `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.` / `LimiterExportAdmission`；不触碰 `SetAudioTrackState` 协议、`syncLock`、字幕导出、编辑器逆操作、跨端/RTC、schema v9、冻结测试或任何在途切片（A26 / AG20 / U11 / B5 / C28 / X32）。

## 4. TDD 测试矩阵（纯 RED → GREEN，限云端 Linux 口径）

- **T1**：`statusBadgeKey` / `feedbackBannerKey` / `filterEmptyKey` 全部具备 `Semantics(liveRegion: true)`，校验多选歧义、已设关键帧、待设关键帧与筛选切换状态。
- **T2**：全量 12 枚固定按钮与动态轨 Mute/Solo 芯片具备 `MergeSemantics`、`button`/`selected` 语义标志与 `>=48×48dp` 触控热区，三视口（1280×800、390×844、844×390）零溢出。
- **T3**：`onSummaryCopied` 同步回调、`copiedBadgeKey` `liveRegion: true`，以及外部 session 变更 / 筛选切换 / `didUpdateWidget` 多路径无 `Timer.` 自动复位 `_copiedSummary`。
- **T4**：视频/字幕轨 Mute/Solo 仍内联 `FEATURE_NOT_IMPLEMENTED` 零写入；多选音频片段 Fail-Closed 零写入；单音频片段关键帧添加 1 步原子 Undo，`syncLock` 保持 false。
- **T5**：静态 Web-safe、红线、`Clip.antiAlias` 与 5 项 `permanentHonestyLocks` 守卫。

- **既有串行回归（4 份）**：
  1. `test/audio_mixer_keyframes_strip_a27_20261227_test.dart`
  2. `test/audio_mixer_keyframes_strip_a16_20261225_test.dart`
  3. `test/audio_mixer_keyframes_strip_a5_20261225_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 5. 自审清单

- [x] 纯规划 1 文件提交，零 `.dart` 改动，齐 4/4 审查前不进入编码
- [x] 基于最新主线 `0b55e7e2`，独立工作区与分支，`origin push=DISABLED`
- [x] 目标文件 `lib/audio_mixer_keyframes_strip.dart` 存在且零新增 import
- [x] 完整保留组 A / 组 B 双总清单与剪映交互对齐说明
- [x] 与全部在途切片（A26 / AG20 / U11 / B5 / C28 / X32）零文件冲突
- [x] 诚实口径：仅限云端 Linux 静态检查与串行 Flutter Widget 单测，不宣称物理真机验收、六端完成、PEC、I-023 关闭或官方 limiter 启用

## 6. 修改记录

| 轮次 | 涉及文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1 | `docs/plans/2026-12-27-slice-a27-audio-mixer-keyframes-polish.md` 全文 | 无 | 新增 Slice A27 规划 R1（`AudioMixerKeyframesStrip` 剪映式深色与无障碍打磨） | 初版提交，提请 4/4 只读审查 |
| R2 | 第 6 节验证实证 | R1 待 4/4 审查与编码 | 补录 4/4 审批（跨端、啾啾、字幕导出、美术设计）及纯 RED → GREEN 云端 Linux 实测：`A27_PURE_RED_EXIT_CODE=1`、`A27_REDLINE: CLEAN`、`flutter analyze --no-pub` 0 issues、串行 4 文件全绿 | 留存完整 TDD 与静态红线可复核证据（限云端 Linux 口径） |
