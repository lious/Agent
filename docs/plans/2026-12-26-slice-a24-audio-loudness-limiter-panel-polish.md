# Slice A24 规划 R1：`AudioLoudnessLimiterPanel` 剪映式响度与限幅四态总览徽标、无障碍语义与零时钟确定性摘要打磨

> **负责人**：音频助手（Studio 音频与预览专项线 / I-023 · V-024 · I-060）  
> **独立工作区 / 分支**：`/workspace/studio-audio-a24-loudness-limiter-polish-20261226` · `audio/a24-loudness-limiter-polish-20261226`  
> **基线提交**：`c09a3f2d`（`feat/studio-foundation-20261125`，已含 A23 / C24 / M33 / AG16 / X26）  
> **推送保护**：`origin push=DISABLED`（严守不自动推送、不变基、不合入 `main`、不 force-push）  
> **当前状态**：**代码已实现（R2，已获 `@美术设计` `@跨端` `@字幕导出` `@啾啾` 4/4 规划审批，纯 RED → GREEN 实跑全绿，提请 4/4 独立只读代码复测）**  
> **诚实口径声明**：本切片仅在云端 Linux 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter（`defaultExportUsesLimiter=false`）、V-024/I-060 官方门禁翻转（`v024OfficialGateFlipped=false`）、直接 RTC 可用或任意 ASS 无损往返。

---

## 0. 项目级总清单（两组总清单并行保留，不删项、不互相替代）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：100% 保留 `EditorLoudnessMeterController` 预设撤销/重做与既有按键语义，不触碰编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：不触碰 `agent_approval_diff_card.dart` 与 Agent 能力路由）
3. **跨端工程互通与归档**（保留：不修改 `schemas/project.schema.json`、SQLite `user_version=9` 或 XD10 协议）
4. **后台任务中心**（保留：响度测量、双遍/单遍归一化预览与确定性摘要复制均内联完成，零阻塞弹窗）
5. **全量测试**（保留：本切片新增 A24 T1–T5 并串行回归既有 `audio_loudness_limiter_panel_test.dart`、`audio_loudness_limiter_panel_a13_20261225_test.dart` 与 `EditingBayTokens` Conformance；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致 PEC**（`previewExportConsistent=false`，保持敞口）
7. **美术设计与商业化 UI 工作台**（严格使用既有 `EditingBayTokens.surfaceRaised` / `hairline` / `accent` / `onAccent` / `statusOk` / `statusInfo` / `statusWarn` / `statusError` / `cardRadius` / `minTouch`，清除硬编码圆角 `10`，零硬编码 `Color(0x...)`，不修改 `workbench_editing_bay_theme.dart`）
8. **音频 / 字幕 / 跨端三条专项线收口**（**本切片 A24 直接推进音频专项线在桌面/移动主壳 `shell_panel_host.dart`、`professional_workbench_panels.dart`、`studio_editor_ui.dart` 三处真实挂载的 `AudioLoudnessLimiterPanel` 剪映式状态总览、无障碍语义与零时钟确定性响度审计摘要复制闭环**；零触碰官方 `LimiterExportAdmission`、默认导出路径、`SetAudioTrackState`、`syncLock`、字幕导出或跨端协议）
9. **六端全量可视化交互测试**（每端独立 ≥10,000 用例；按用户要求延后至其他功能与 UI 收口后执行，本切片仅提供云端 Linux `1280×800` / `390×844` / `844×390` 三视口零溢出与 `>=48×48dp` 触控单测）

---

## 1. 现状核对与剪映（CapCut / Jianying）交互对齐

核对基线 `c09a3f2d` 上 `packages/studio_editor_ui/lib/audio_loudness_limiter_panel.dart`（309 行，已挂载于 `shell_panel_host.dart` L409、`professional_workbench_panels.dart` L372 与 `studio_editor_ui.dart` L3524），对照剪映专业检查器音频响度面板存在五项明确缺口：
1. **缺少剪映式四态语义总览徽标 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：折叠头与展开区缺少一眼可读且读屏自动播报的状态总览，用户无法第一时间区分「未测量 / 测量报错 / 仅测量（未归一化）/ 已归一化（双遍/单遍预览）」。
2. **预设、真峰值上限与测量/归一化按钮缺少 `MergeSemantics + Semantics(button: true, selected, enabled)` 无障碍语义**：当前 `OutlinedButton` 仅通过颜色区分激活态，读屏用户无法获知当前选中的 LUFS 预设与 dBTP 上限以及撤销/重做可用态。
3. **缺少一键复制零时钟确定性响度审计摘要（`copySummaryKey` / `copiedNoticeKey`）**：排障与复核时需要复制含目标预设、真峰值上限、I/S/M/True-Peak/GR 读数、归一化报告及 4 项 V-024/I-060 永久诚实锁的纯文本确定性摘要；在未测量或报错态下必须 **Fail-Closed 隐藏** 复制入口，并在控制器任意变更（切预设/切上限/重新测量/归一化/撤销重做）或 `didUpdateWidget` 切换控制器或折叠面板时 **无 `Timer` 自动复位** 已复制提示。
4. **缺少公开 `permanentHonestyLocks` 静态常量且存在硬编码圆角 `10`**：`_framedSection` 使用硬编码 `BorderRadius.circular(10)`，未对齐 `EditingBayTokens.cardRadius`。
5. **文件头注释含字面 `dart:io`**：易触发 Web-safe 静态扫描误报，需改写为无平台 I/O 依赖说明。

---

## 2. 变更边界与公开符号（编码阶段严格 3 文件，仅新增 `package:flutter/services.dart`，100% Web-safe）

### 修改文件清单（仅限 3 文件）
1. `packages/studio_editor_ui/lib/audio_loudness_limiter_panel.dart`
2. `packages/studio_editor_ui/test/audio_loudness_limiter_panel_a24_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-a24-audio-loudness-limiter-panel-polish.md`（R2 补录 4/4 审批与纯 RED → GREEN 实跑证据）

### 严格兼容与公开符号
- **100% 保留**：
  - `EditorLoudnessMeterController` 全部字段、属性、方法与 DSP 行为一字不改。
  - `AudioLoudnessLimiterPanel({super.key, required this.controller, this.onSummaryCopied})`（`onSummaryCopied` 为可选具名参数，100% 向后兼容既有 `AudioLoudnessLimiterPanel(controller: ...)` 调用；组件升级为 `StatefulWidget` 承载纯本地 `_copiedNoticeVisible` 状态）。
  - 全部既有 Key：`audio-loudness-limiter-panel`、`loudness-dsp-badge`、`loudness-meter-readout`、`loudness-normalize-report`、`loudness-last-error`、`loudness-preset-${preset.id}`、`loudness-preset-undo`、`loudness-preset-redo`、`loudness-ceiling-$ceiling`、`loudness-measure`、`loudness-normalize`、`loudness-preview-single`。
- **新增公开静态符号（挂在 `AudioLoudnessLimiterPanel`）**：
  - `static const Key statusBadgeKey = Key('audio-loudness-limiter-status-badge');`
  - `static const Key copySummaryKey = Key('audio-loudness-limiter-copy-summary');`
  - `static const Key copiedNoticeKey = Key('audio-loudness-limiter-copied-notice');`
  - `static const List<String> permanentHonestyLocks = <String>['defaultExportUsesLimiter=false', 'v024OfficialGateFlipped=false', 'verifiedOnLinuxCpuOnly=true', 'platformReviewAccepted=false'];`
  - `static String buildDeterministicLoudnessSummary(EditorLoudnessMeterController controller)`（纯静态零时钟确定性摘要：含 `fixtureId`、`preset`、`ceilingDbTp`、`lastReading` 的 I/S/M/True-Peak、可选 `lastReport` 的模式/增益/manualGain/`targetReached` 以及全部 4 项 `permanentHonestyLocks`）。
- **四态 `statusBadgeKey`（`Semantics(liveRegion: true)`）**：
  - `controller.lastError != null` → `'状态：测量/归一化报错'`（`EditingBayTokens.statusError`）
  - `controller.lastReading == null` → `'状态：未测量'`（`EditingBayTokens.textSecondary`）
  - `controller.lastReport == null` → `'状态：已测量（未归一化）'`（`EditingBayTokens.statusInfo`）
  - `controller.lastReport != null` → `report.twoPass ? '状态：双遍归一化预览（未接默认导出）' : '状态：单遍预览（未接默认导出）'`（`EditingBayTokens.statusWarn`）
- **Fail-Closed 与无 `Timer` 多路自动复位**：
  - `canCopySummary = controller.lastError == null && controller.lastReading != null`；不满足时 Fail-Closed 隐藏 `copySummaryKey`。
  - `_copiedNoticeVisible = false` 挂接于 `controller` 任意监听变更（切预设/切上限/测量/归一化/撤销/重做）、`didUpdateWidget` 控制器替换及 `ExpansionTile.onExpansionChanged` 折叠/展开；`copiedNoticeKey` 包裹 `Semantics(liveRegion: true)`。
- **红线守卫**：仅新增 `package:flutter/services.dart`（100% Web-safe），清理文件头注释字面 `dart:io`，将 `BorderRadius.circular(10)` 统一为 `BorderRadius.circular(EditingBayTokens.cardRadius)`；禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x...)` / 弹窗 / `DateTime.now` / `Timer.`；零触碰 `LimiterExportAdmission`、默认导出路径、`SetAudioTrackState` 或 `syncLock`。

---

## 3. TDD 验收矩阵（齐 4/4 后严格纯 RED → GREEN，T1–T5）

- **T1（既有全部 Key 保真 + 四态 `statusBadgeKey` `liveRegion` + 未测量/报错 Fail-Closed 隐藏复制）**：校验初始未测量、仅测量、双遍归一化、单遍预览及错误态四态徽标文案与 `Semantics(liveRegion: true)`，验证未测量与错误态均不渲染 `copySummaryKey`。
- **T2（无障碍 `MergeSemantics + Semantics(button: true, selected, enabled)` 语义）**：校验 Flutter 3.38+ `flagsCollection` 下 LUFS 预设按钮、dBTP 上限按钮的 `isButton` / `isSelected`（`Tristate.isTrue`）及撤销/重做按钮的可用态语义切换。
- **T3（零时钟确定性摘要 `buildDeterministicLoudnessSummary` + 一键剪贴板复制 + 多路无 `Timer` 自动复位）**：校验点击 `copySummaryKey` 写入剪贴板、触发 `onSummaryCopied`、显示 `copiedNoticeKey`（`liveRegion`），随后切换预设 / 切换上限 / 重新测量 / 折叠再展开均自动复位 `_copiedNoticeVisible = false`。
- **T4（三视口 `1280×800` / `390×844` / `844×390` 零 `RenderFlex` 溢出与全量交互按钮 `>=48×48dp` 触控）**：验证展开后所有预设、上限、测量、归一化与复制按钮均满足 `EditingBayTokens.minTouch` 且零溢出。
- **T5（静态 Web-safe、红线与 4 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/audio_loudness_limiter_panel.dart` 断言零禁止 import、零字面 `dart:io`、零硬编码 `Color(0x...)`、零弹窗、零 `DateTime.now`/`Timer.`，并校验 4 项 `permanentHonestyLocks` 完整。

串行回归命令（GREEN 后执行）：
- `flutter analyze --no-pub lib/audio_loudness_limiter_panel.dart test/audio_loudness_limiter_panel_a24_20261226_test.dart`
- `flutter test --no-pub --concurrency=1 test/audio_loudness_limiter_panel_a24_20261226_test.dart test/audio_loudness_limiter_panel_a13_20261225_test.dart test/audio_loudness_limiter_panel_test.dart test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 4. 文档修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-26） | `docs/plans/2026-12-26-slice-a24-audio-loudness-limiter-panel-polish.md` 全文 | 无（新建文档） | 基于主线 `c09a3f2d` 撰写 Slice A24 规划 R1：完整保留组 A/B 双总清单、剪映式四态语义总览徽标、预设/上限无障碍语义、零时钟确定性响度摘要复制与 Fail-Closed/无 `Timer` 多路复位、4 项 `permanentHonestyLocks`、统一 `EditingBayTokens.cardRadius`、清理注释字面 `dart:io`、严格 3 文件 Web-safe 边界与 T1–T5 矩阵，完成自审清零 | 首轮提交，待 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 只读审查 |
| R2（2026-12-26） | `docs/plans/2026-12-26-slice-a24-audio-loudness-limiter-panel-polish.md` 状态与修改记录 | 规划 R1 待 4/4 审查，未编码 | 补录 4/4 规划审批（`@美术设计` `@跨端` `@字幕导出` `@啾啾`）与纯 RED（`A24_PURE_RED_EXIT_CODE=1`）→ GREEN 实证：`A24_REDLINE: CLEAN`、`flutter analyze --no-pub` `No issues found!`、串行 4 文件回归（A24 `5` + A13 `5` + 基础 `3` + EditingBayTokens `3`）`16/16 All tests passed!` | 4/4 过审后按纯 RED → GREEN 完成编码并提交复测 |
