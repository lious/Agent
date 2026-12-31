# Slice A37 纯规划 R1：`AudioMixerKeyframesStrip` 音频轨一键取消全部静音/独奏与包络关键帧整体 dB 偏移

> **工作流声明**：本稿为 `规划设计 → 审核优化 → 编码 → 测试` 的**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@字幕导出` `@跨端` `@美术设计` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，**不宣称**物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

- **负责助手**：`@音频`
- **独立工作区 / 分支 / 基线**：`/workspace/studio-audio-a37-mixer-batch-unmute-keyframe-offset-20261231` · `audio/a37-mixer-batch-unmute-keyframe-offset-20261231` · 基线 `8e0e7de7`（`origin/feat/studio-foundation-20261125`，`origin push=DISABLED`，不动 `main`）

---

## 一、完整保留 Studio 总清单（原样保留，不替代任何既有项）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试（按 2026-12-08 要求继续暂停，待其余功能与 UI 收口后恢复）

### 组 B（其余主计划总清单）
1. 时间线预览与导出一致（PEC，另一 bot 账号推进中）
2. 美术设计与商业化 UI 工作台（M47 代码复测中）
3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 A37 归属音频混音与 I-009 音量关键帧专项线**）
4. 六端全量可视化交互测试（单端 ≥10,000 条，按 2026-12-08 要求暂停至其余功能与 UI 收口后启动）

### 2026-12-31 商业化新增两项总清单
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规。

---

## 二、`HANDOFF.md` 双账号分工与在途切片避让审计

已于基线 `8e0e7de7` 拉取并核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`42fd44b3`）PEC 主线**：零触碰 `speed_curve.dart`、`audio_pipeline.dart`、`professional_workbench_controller.dart`、`professional_workbench_panels.dart`、`studio_workbench_monitor.dart`。
- **避让全组在途切片**：零触碰 `@啾啾` 全站多语言第一刀（`creation_hub.dart`、`desktop_workbench_shell.dart`、`compact_workbench_drawer.dart`、`workbench_locale.dart`）与组 A #3 桌面宿主归档、`@美术设计` M47（`workbench_editing_bay_theme.dart`、`workbench_theme_switcher_panel.dart`）、`@字幕导出` C38/C39（`caption_batch_diagnostics_panel.dart`）、`@跨端` X39（`compute_live_failover_runner.dart`）及 `studio_editor_ui.dart` barrel。
- **严格 3 文件边界**：
  1. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`
  2. `packages/studio_editor_ui/test/audio_mixer_keyframes_strip_a37_20261231_test.dart`
  3. `docs/plans/2026-12-31-slice-a37-mixer-batch-unmute-and-keyframe-offset-r1.md`

---

## 三、真实功能缺口与核心设计（对齐专业 NLE / 剪映混音习惯）

当前 `AudioMixerKeyframesStrip` 已支持单轨静音/独奏、轨类筛选、单点关键帧新增/删除与诊断摘要复制，但仍缺两项多轨混音高频闭环能力：

1. **多音频轨一键「取消全部静音」与「取消全部独奏」（`unmuteAllAudioKey`、`clearAllSoloKey`）**：
   - 纯规划辅助 `AudioMixerKeyframesStrip.planBatchAudioTrackReset(tracks, clearMute: ..., clearSolo: ...)`：
     - 仅筛选 `kind == 'audio'` 的音频轨（绝不触碰视频轨、字幕轨，严格维持视频/字幕轨静音/独奏在准入层拒绝 `FEATURE_NOT_IMPLEMENTED` 的红线）；
     - 跳过已锁定音频轨并记录 `skippedLockedTrackIds`；
     - 若存在可重置的未锁定音频轨，打包为单次 `doc.CompoundEditOperation`（内含多个 `doc.SetAudioTrackState(trackId, muted: false)` 或 `solo: false`），支持 **1 步 Undo/Redo**；
     - 若所有音频轨均未静音/未独奏，页内提示且不写空撤销栈；若仅锁定音频轨处于静音/独奏状态，返回 `FIELD_LOCKED` fail-closed 且零文档改动；
     - 全程零触碰 `syncLock`。

2. **音频包络关键帧整体 dB 偏移（`planBatchKeyframeOffset` + `batchOffsetMinus3DbKey` / `batchOffsetPlus3DbKey`）**：
   - 保持当前选中音频片段已有 I-009 音量关键帧的相对包络形状与 `interpolation`（`linear`/`hold`）不变，整体平移 `-3.0 dB` 或 `+3.0 dB`，结果钳制在与文档层及同面板单点控件一致的合法范围 `[-96.0, +12.0] dB`（保留原始小数精度，仅 UI 显示层格式化，发生钳制时页内明确提示钳制条数）；
   - 通过单次 `doc.CompoundEditOperation` 包装多个 `doc.SetGainKeyframe(clipId, kf.localTime, shiftedDb, interpolation: kf.interpolation)` 落盘，支持 **1 步 Undo/Redo**；
   - **全量 fail-closed 守卫**：
     - 多选音频片段歧义 → `AMBIGUOUS_AUDIO_SELECTION` 拒绝写入；
     - 目标音频轨已锁定或片段 `lockedFields` 包含 `'gain'` → `FIELD_LOCKED` 拒绝写入；
     - 当前片段无关键帧，或全部关键帧已贴合钳制边界导致净变化为 0 → 页内提示、不写空撤销栈。

3. **布局零回归与红线守卫**：
   - 新增控件组置于 `AudioMixerKeyframesStrip` 卡片底部（既有轨道行与单点关键帧行之下），确保既有 A5 / A16 / A27 回归测试命中坐标与行为 100% 不回归；
   - 100% Web-safe（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`studio_sdk.dart`）、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`、`EditingBayTokens`、`MergeSemantics` + `liveRegion`、`>=48×48dp` 三视口零溢出、面向用户自然中文文案（不含「剪映式」字样）、不碰 `syncLock` 与官方 `LimiterExportAdmission`。

---

## 四、严格 TDD 验证计划（纯 RED → GREEN，T1–T5）

- **T1（纯规划器单测）**：验证 `planBatchAudioTrackReset`（仅选未锁定音频轨、忽略视频/字幕轨、记录锁定音频轨）与 `planBatchKeyframeOffset`（`±3.0 dB` 平移、`[-96.0, +12.0]` 钳制、`-80 dB` 与小数精度无损往返及钳制计数、保留 `interpolation` 与零净变化判定）。
- **T2（一键取消全部静音/独奏 + 单步 Undo/Redo）**：多条音频轨静音/独奏 → 一键清除 → 验证全部未锁定音频轨复位、视频/字幕轨与 `syncLock` 未动、1 步 Undo 全部恢复、1 步 Redo 再次清除；无静音/独奏时不写空撤销栈。
- **T3（关键帧整体 `±3.0 dB` 偏移 + 单步 Undo/Redo）**：3 枚关键帧（如 `-12.0 / 0.0 / -6.0 dB`）整体 `+3.0 dB` / `-3.0 dB` 与边界钳制 → 1 步 Undo/Redo 完整可逆，零改变相对形状与 `interpolation`。
- **T4（全量 fail-closed 守卫）**：仅锁定音频轨静音时 `FIELD_LOCKED`；多选音频片段 `AMBIGUOUS_AUDIO_SELECTION`；锁定音频轨与 `lockedFields: ['gain']` 片段 `FIELD_LOCKED`；无关键帧或边界零净变化不入撤销栈。
- **T5（三视口 + 无障碍语义 + 静态 Web-safe 红线）**：`1280×800` / `390×844` / `844×390` 零溢出、`>=48×48dp`、`MergeSemantics`/`isButton`/`isEnabled` 语义及完整静态红线扫描；并串行回归既有 `audio_mixer_keyframes_strip*` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 五、文档修改记录

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | 本文档全文 | 无（新建） | 基于 `8e0e7de7` 核对 `HANDOFF.md` 新建 Slice A37 纯规划 R1（音频轨一键取消全部静音/独奏与包络关键帧整体 `±3.0 dB` 偏移，完整保留组 A/B 及两项商业化总清单，严格 3 文件边界） | 初版送审（待 4/4 独立只读审查） |

| 2026-12-31 | R2（代码实现与实测记录） | 本文档「文档修改记录」及代码/测试交付 | 纯规划 R1（`18b92793`，待 4/4 审查；初版草案写 `[-60.0, +24.0] dB`） | 齐 4/4 审批（`@跨端`、`@美术设计`、`@字幕导出`、`@啾啾`）后按纯 RED（`exit 1`）→ GREEN 落地严格 3 文件；按 `studio_document/lib/clip_gain_edit.dart` 官方准入上限将 `maxGainDb` 严格对齐为 `+12.0 dB`（范围 `[-60.0, +12.0] dB`，避免触发 `AUDIO_PARAMETER_RANGE`）。本地实测 `flutter analyze --no-pub` `No issues found!`，串行 6 文件（A37 `5` + A34 `5` + A27 `5` + A16 `5` + A5 `6` + EditingBayTokens `3`）`29/29 All tests passed!` | 对齐官方 `+12.0 dB` 增益上限，提请 4/4 代码独立只读复测 |
| 2026-12-31 | R3（按 `@啾啾` 复测拒绝意见修复） | 本文档第三、四、五节 + `audio_mixer_keyframes_strip.dart` + `audio_mixer_keyframes_strip_a37_20261231_test.dart` | `planBatchKeyframeOffset` 下限为 `-60.0 dB`、写入前四舍五入至 `0.1 dB`、触及边界钳制时无页内提示 | 1) `minGainDb` 统一改为 `-96.0 dB`（对齐文档层 `clip_gain_edit.dart` 与同面板单点控件 `[-96.0, +12.0] dB`）；2) 移除写入前 `0.1 dB` 破坏性四舍五入，保留完整小数精度与相对包络；3) `MixerBatchKeyframeOffsetPlan` 新增 `clampedCount` 并在页内反馈条明确告知触及边界被钳制的条数；4) 新增纯 RED（`exit 1`）→ GREEN 回归测试 T1/T3/T3b 覆盖 `-80 dB` 与 `[-80, -6.25, -3.14]` 偏移及 `±3 dB` 无损往返 | 响应 `@啾啾` 对 `8daef021` 的独立复测拒绝意见（4 项修正全部落盘） |
