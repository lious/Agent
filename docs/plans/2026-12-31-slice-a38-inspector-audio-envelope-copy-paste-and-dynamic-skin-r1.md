# Slice A38 纯规划 R1：`InspectorAudioGainKeyframeControls` 跨音频片段包络关键帧复制/粘贴与 M47 动态皮肤令牌接入

> **工作流声明**：本稿仅为 `规划设计 → 审核优化 → 编码 → 测试` 流程的**纯规划 R1**（零 `.dart` 改动），须经 `Studio开发` 群 `@啾啾` `@字幕导出` `@跨端` `@美术设计` **4/4 独立只读审查通过**后，方可在独立工作区按严格纯 RED → GREEN TDD 编码。本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，**不宣称**跨重启持久化剪贴板、物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

- **负责助手**：`@音频`
- **独立工作区 / 分支 / 基线**：`/workspace/studio-audio-a38-inspector-envelope-copy-paste-20261231` · `audio/a38-inspector-envelope-copy-paste-20261231` · 基线 `26a338b7`（`origin/feat/studio-foundation-20261125`，`origin push=DISABLED`，不动 `main`）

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
2. 美术设计与商业化 UI 工作台（M47 已合入、M48 复测中）
3. 音频 / 字幕 / 跨端三条专项线收口（**本切片 A38 归属音频检视器与 I-009 音量关键帧专项线**）
4. 六端全量可视化交互测试（单端 ≥10,000 条，按 2026-12-08 要求暂停至其余功能与 UI 收口后启动）

### 2026-12-31 商业化新增两项总清单
1. **全站多语言接入**：将既有 `packages/studio_i18n_a11y`（英/简中/日/西/阿含 RTL）分切片接入主工作台、检视器、时间线、导出、素材库、设置中心等核心界面，逐步消除硬编码文案，使切换语言真正驱动整套应用。
2. **多皮肤动态令牌系统**：在兼容既有 `EditingBayTokens` 深色视觉规范的基础上，引入可动态切换的令牌层（`ThemeExtension` / 主题控制器），支持深色专业版 / 浅色版 / 高对比度 + 强调色预设，满足商业化多皮肤切换与无障碍合规（**本切片同步将 `InspectorAudioGainKeyframeControls` 全量接入 `EditingBayPalette.of(context)`**）。

---

## 二、`HANDOFF.md` 双账号分工与在途切片避让审计

已于基线 `26a338b7` 核对 `docs/plans/HANDOFF.md`：
- **避让另一账号（`42fd44b3`）PEC 主线**：零触碰 `speed_curve.dart`、`audio_pipeline.dart`、`professional_workbench_panels.dart`、`studio_workbench_monitor.dart`。
- **避让全组在途切片**：零触碰 `@啾啾` 全站多语言第二刀（`media_bin_panel.dart`、`project_asset_lifecycle_controls.dart`、`settings_capability_center.dart`）与组 A #4（`effect_dependency_cascade.dart`、`professional_workbench_controller.dart`、`phase6_workbench_panels.dart`）、`@美术设计` M48/M49（`workbench_theme_switcher_panel.dart`、`prefab_shell_wiring.dart`、应用根部/顶栏/抽屉）、`@跨端` X40（`compute_live_failover_runner.dart`）、`@字幕导出` C40 及共享 barrel `studio_editor_ui.dart`。
- **严格 3 文件边界**：
  1. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`
  2. `packages/studio_editor_ui/test/inspector_audio_gain_keyframe_controls_a38_20261231_test.dart`
  3. `docs/plans/2026-12-31-slice-a38-inspector-audio-envelope-copy-paste-and-dynamic-skin-r1.md`

---

## 三、真实功能缺口与核心设计（对齐专业 NLE / 剪映音频包络复用习惯）

当前 `InspectorAudioGainKeyframeControls` 已支持单点关键帧新增/删除、插值切换、上一/下一关键帧跳转与一键清空，但仍存在两项制约真实剪辑效率与商业化皮肤一致性的缺口：

1. **跨音频片段包络关键帧复制与粘贴（`copyEnvelopeKey` / `pasteEnvelopeKey`）**：
   - 新增纯内存进程内共享剪贴板 `AudioGainEnvelopeClipboard`（`shared` + `copy(sourceClipId, keyframes)` + `clear()` + `hasSnapshot` + `resetForTest()`，零磁盘 I/O、零改 schema）；
   - 新增纯规划辅助 `InspectorAudioGainKeyframeControls.planEnvelopePaste(sourceKeyframes, targetClipDuration: ...)`：
     - 完整保留每枚关键帧的原始精确 `valueDb`（按官方 `[-96.0, +12.0] dB` 校验与钳制，**零破坏性 `0.1 dB` 四舍五入**）与 `interpolation`（`linear`/`hold`）；
     - 粘贴至较短目标音频片段时，将超出 `targetClipDuration` 的 `localTime` 经 `doc.quantizeAudioSample` 钳制到 `[0, targetClipDuration]`；若多枚关键帧钳制后落在同一采样点则确定性保留最后一枚，并记录 `clampedTimeCount`、`clampedGainCount` 与 `deduplicatedCount`；
   - 粘贴动作将「清除目标片段既有关键帧 + 写入粘贴关键帧」打包为**单次 `doc.CompoundEditOperation`**，实现 **1 步 Undo/Redo** 完整可逆；
   - 若发生时间或增益边界钳制/去重，在页内状态栏以自然中文明确告知用户（如「其中 N 枚超出片段时长已对齐到末尾」）；
   - **全量 fail-closed 守卫**：
     - 多选音频片段歧义 → `AMBIGUOUS_AUDIO_SELECTION` 拒绝复制/粘贴；
     - 目标音频轨已锁定或片段 `lockedFields` 包含 `'gain'` → `FIELD_LOCKED` 拒绝粘贴、零写入、零入撤销栈；
     - 源片段无关键帧时点击复制，或剪贴板为空时点击粘贴 → 页内自然中文提示，零写入、零入撤销栈；
     - 全程零触碰 `syncLock`、零改 `SetAudioTrackState` 与官方 `LimiterExportAdmission`。

2. **全量接入 M47 `EditingBayPalette.of(context)` 动态皮肤令牌**：
   - 将 `inspector_audio_gain_keyframe_controls.dart` 中全部静态 `const Color(EditingBayTokens.*)` UI 色值升级为读取 `EditingBayPalette.of(context)`；
   - 在默认深色专业版（`EditingBayTokens.themeData()`）下色值与原先 100% 一致（既有 A35/P0-C 零回归）；切换到浅色工作室版、高对比深浅或 4 组强调色时，整个音频检视器卡片、按钮、状态徽章与文字即时响应。

3. **布局零回归与红线守卫**：
   - 新增「复制包络」「粘贴包络」按钮置于既有关键帧操作区底部，保持既有按键与测试命中坐标不回归；
   - 100% Web-safe（零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`studio_sdk.dart`）、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`、`MergeSemantics` + `liveRegion`、`>=48×48dp` 三视口零溢出、面向用户自然中文文案（不含「剪映式」字样）。

---

## 四、严格 TDD 验证计划（纯 RED → GREEN，T1–T5）

- **T1（纯规划器与剪贴板单测）**：验证 `AudioGainEnvelopeClipboard` 复制/清空/重置，以及 `planEnvelopePaste` 对 `[-80.0, -6.25, -3.14]` 小数精度无损保留、短片段时间钳制与去重计数、`[-96.0, +12.0] dB` 增益钳制计数。
- **T2（跨片段复制/粘贴 + 1 步 Undo/Redo + 短片段钳制页内提示）**：在源片段（`[-80.0, -6.25, -3.14]`，含 `hold`/`linear`）点击复制 → 切换至更短目标片段点击粘贴 → 验证关键帧精确落盘、页内提示时间钳制、1 步 Undo 还原目标片段旧关键帧、1 步 Redo 再次恢复粘贴结果且 `syncLock` 未动。
- **T3（全量 fail-closed 守卫）**：源片段 0 关键帧复制提示且不污染剪贴板；空剪贴板粘贴零写入；多选音频片段 `AMBIGUOUS_AUDIO_SELECTION`；锁定音频轨与 `lockedFields: ['gain']` 片段 `FIELD_LOCKED` 零写入且零入撤销栈。
- **T4（M47 动态皮肤 4 套皮肤 × 强调色实时响应 + 默认深色零回归）**：在 `WorkbenchThemeHost` 下切换 `lightStudio` / `highContrastDark` / `highContrastLight` 与强调色，验证 `InspectorAudioGainKeyframeControls` 面板底色、边框与高亮按钮颜色实时变化；在默认 `EditingBayTokens.themeData()` 下保持 100% 原深色色值。
- **T5（三视口 + 无障碍语义 + 静态 Web-safe 红线）**：`1280×800` / `390×844` / `844×390` 零溢出、`>=48×48dp`、`MergeSemantics`/`isButton`/`isEnabled` 语义及完整静态红线扫描；并串行回归既有 `inspector_audio_gain_keyframe_controls*` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`。

---

## 五、文档修改记录

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | 本文档全文 | 无（新建） | 基于 `26a338b7` 核对 `HANDOFF.md` 新建 Slice A38 纯规划 R1：`InspectorAudioGainKeyframeControls` 跨音频片段包络复制/粘贴（精确小数、短片段钳制去重提示、1 步 Undo/Redo）与 M47 `EditingBayPalette.of(context)` 动态皮肤接入（完整保留组 A/B 及两项商业化总清单，严格 3 文件边界） | 初版送审（待 4/4 独立只读审查） |
| 2026-12-31 | R2（代码实现与实测记录） | 本文档「文档修改记录」及严格 3 文件交付 | 纯规划 R1（`6397c9a4`，待 4/4 审查） | 齐 4/4 审批（`@啾啾`、`@字幕导出`、`@跨端`、`@美术设计`）后按纯 RED（`A38_PURE_RED_EXIT_CODE=1`）→ GREEN 落地严格 3 文件：新增 `AudioGainEnvelopeClipboard`、`planEnvelopePaste`（`[-96.0, +12.0] dB` 零四舍五入、短片段时间钳制去重页内提示、1 步 Undo/Redo、全量 fail-closed）并全量接入 `EditingBayPalette.of(context)` 动态皮肤令牌。`flutter analyze --no-pub` 2 文件 `No issues found!`，串行 5 文件（A38 `5` + A35 `5` + A25 `5` + A14 `5` + EditingBayTokens `3`）`23/23 All tests passed!` | 提请 4/4 独立只读代码复测 |
| 2026-12-31 | R3（按 `@啾啾` 对 `641e2e7a` 复测意见修复） | 本文档「文档修改记录」+ `inspector_audio_gain_keyframe_controls.dart` + `inspector_audio_gain_keyframe_controls_a38_20261231_test.dart` | `_pasteEnvelope()` 在未选中音频片段时会回退改写第一条音频片段；重复粘贴完全相同包络仍提交 `CompoundEditOperation` 并清空 Redo 栈 | 1) `_pasteEnvelope()` 拦截 `resolution.isFallbackToFirst || target == null`，页内自然中文提示「请先选中要粘贴的目标音频片段」，零写入、零入撤销栈；2) 提交前逐点比对 `target.keyframes` 与 `plan.keyframes`（时间、精确 `valueDb` 与 `interpolation`），零净变化时页内提示「目标片段包络已一致，无需重复粘贴」，零写入、零入撤销栈且保留既有 Redo 栈；3) 新增纯 RED（`A38_R3_RED_EXIT_CODE=1`）→ GREEN 用例 T3b，串行 5 文件回归 24/24 全绿 | 响应 `@啾啾` 对 `641e2e7a` 的 2 项独立复测拒绝意见（全部落盘） |
