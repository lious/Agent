# Slice A5：剪映式多轨混音与音量关键帧独立控件

- **基线**：`origin/feat/studio-foundation-20261125` @ `fb30c01b`
- **工作区 / 分支**：`/workspace/studio-audio-a5-mixer-keyframes-20261225` ｜ `audio/a5-mixer-keyframes-strip-20261225`（`push=DISABLED`）
- **负责助手**：`@音频`
- **验收口径**：仅限云端 Linux Flutter Widget 本机口径，不宣称物理声卡、I-023 关闭、limiter 开启或六端真机验收。

## 1. 目标与剪映交互逻辑对齐

新建独立纯 Dart/Flutter Web-safe 控件 `AudioMixerKeyframesStrip`（`packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`），以 `ProfessionalWorkbenchController.nleDocument` 为唯一真相源，全部文档写操作经 `controller.applyDocumentEditOperation(...)` 进入官方代数与 1 步 Undo/Redo 栈，分两段内联呈现（零弹窗）：

1. **多轨混音条（Track Mixer）**：
   - 按文档轨道顺序展示每条轨道的名称、类型标签、静音（`M`）、独奏（`S`）与锁定徽章（全部交互按钮 `>=48×48dp`）；
   - **音频轨（`kind == 'audio'`）**：静音/独奏经 `doc.SetAudioTrackState(trackId, muted: ..., solo: ...)` 单步提交，1 步 Undo/Redo 可逆；锁定时内联反馈 `FIELD_LOCKED`、零写入；
   - **视频轨 / 字幕轨（`kind == 'video' | 'caption'`）**：在混音准入层直接拒绝并内联反馈 `FEATURE_NOT_IMPLEMENTED`（文档零改动、不改 `muted`/`solo`、零弹窗）；
   - **基础音频片段增益**：选中音频片段后可一键步进或点选 `-6 dB` / `0 dB` / `+3 dB` 经 `doc.SetClipGain(clipId, gainDb)`（`[-96.0, 12.0]` dB）提交，1 步 Undo/Redo 可逆；当片段已含音量关键帧时，文档代数返回 `ANIMATED_GAIN_REQUIRES_EXPLICIT_KEYFRAME_EDIT` 并内联展示。
2. **I-009 音量关键帧菱形增删改（Volume Keyframes）**：
   - 支持芯片切换文档中的音频片段，直读 `nleDocument` 中 `type == 'gain'` 效果的 `keyframes`（按 `localTime` 升序展示时间码、`value` dB 与插值方式 `linear` / `hold`）；
   - 提供时间码步进（自动按 48 kHz 采样网格 `doc.quantizeAudioSample` 对齐且钳位在 `[0, clipDuration]`）、已有关键帧芯片点选回填、音量步进（`[-96.0, 12.0]` dB）、`linear` / `hold` 插值切换，以及 `>=48×48dp` 的「添加/更新关键帧」（`doc.SetGainKeyframe`）与「删除关键帧」（`doc.RemoveGainKeyframe`）按钮，均支持 1 步 Undo/Redo。

## 2. 红线与文件边界

- **音频红线**：`syncLock == false` 绝不打开；`defaultExportUsesLimiter == false` 绝不触碰官方 `LimiterExportAdmission` / I-060；零触碰 `native/`、Pulse `pa_mainloop_prepare(loop, 2000)/poll/dispatch`、声线克隆、`schemas/`、`LICENSE.core`、`docs/implementation/`、`apps/`。
- **UI 红线**：100% `EditingBayTokens` + `package:material_ui/material_ui.dart`；零 `flutter/material.dart` / `showDialog` / `AlertDialog` / 硬编码 `Color(0x...)` / `studio_sdk.dart` / `dart:io` / `DateTime.now` / `Timer.`；适配 `1280×800` / `390×844` / `844×390` 零溢出且全控件 `>=48×48dp`。
- **无冲突文件边界（仅新增 3 个文件）**：
  1. `docs/plans/2026-12-25-slice-a5-audio-mixer-keyframes-strip.md`
  2. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`
  3. `packages/studio_editor_ui/test/audio_mixer_keyframes_strip_a5_20261225_test.dart`
  - 零触碰 `professional_workbench_panels.dart`、`compact_workbench_drawer.dart`、`art_reachability_surfaces.dart`、`studio_editor_ui.dart` barrel 与 `workbench_editing_bay_theme.dart`。

## 3. 审核与修改记录

| 轮次 | 文档 / 章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1 → 落地 | §1 多轨混音条 & 视觉令牌 | R1 提到视频/字幕轨走 `SetVisualTrackMuteSolo` 准入拒绝，且未细分状态色令牌 | 核对 `track_state.dart` 后明确视频/字幕轨在音频混音准入层直接拒绝 `FEATURE_NOT_IMPLEMENTED`（零文档写入）；视觉色按建议采用 `EditingBayTokens.accent`（激活独奏与当前关键帧芯片）、`statusWarn`（静音与锁轨徽章）、`statusError`（内联拒绝提示） | `@啾啾` 签名核对提醒、`@美术设计` 视觉令牌建议（R1 4/4 通过：啾啾 ✅、美术设计 ✅、字幕导出 ✅、跨端 ✅） |
