# Slice A26 规划 R1：`AudioEnvelopeLoudnessStrip` 剪映式深色淡入淡出包络与响度条打磨

- **日期**：2026-12-26（Asia/Shanghai UTC+8）
- **基线**：`d4f75685`（`feat/studio-foundation-20261125`）
- **独立工作区 / 分支**：`/workspace/studio-audio-a26-envelope-loudness-polish-20261226` · `audio/a26-envelope-loudness-polish-20261226`
- **定位**：直接推进 **组 B 第 3 项（音频专项线收口）+ 组 B 第 2 项（美术设计与商业化 UI 工作台）**，对桌面/移动主壳 `professional_workbench_panels.dart:386` 真实挂载的 `AudioEnvelopeLoudnessStrip`（`packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`）做剪映（Jianying/CapCut）深色混音工作台交互、五态 `liveRegion` 总览徽标、全量无障碍语义与 `>= 48×48dp` 触控热区打磨。
- **诚实口径**：本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter（`defaultExportUsesLimiter == false`）、直接 RTC 可用或任意 ASS 无损往返。

---

## 1. 长期双总清单（完整保留，不删项、不提前标完成）

### 组 A（2026-12-18 五项总清单）
1. Undo/Redo
2. Agent 时间线路由（AG19 接入后剩余未接入已注册能力 12，不标完成）
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其他剩余项总清单）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

---

## 2. 剪映（Jianying / CapCut）交互对齐设计

对标剪映桌面/移动「音频属性 → 淡入淡出 / 主总线 / 响度监测」区交互习惯：
1. **顶部一目了然的五态状态徽标（`statusBadgeKey`）**：用户切换音轨、选区或调整主总线时，首行实时显示当前所处状态，并用 `Semantics(liveRegion: true)` 播报，零弹窗打断剪辑节奏：
   - 态 1（多选歧义）：`状态：多选歧义（请单选音频片段）`（`EditingBayTokens.statusError`，Fail-Closed 阻断淡入/淡出/清除写入，不误改多段音频）；
   - 态 2（主总线静音或电平告警）：`状态：主总线已静音` / `状态：主总线电平告警`（`EditingBayTokens.statusWarn`，提示用户当前主总线静音或正增益/峰值需留意）；
   - 态 3（已含包络关键帧就绪）：`状态：已设包络 N 点（就绪）`（`EditingBayTokens.statusOk`）；
   - 态 4（单选音频片段待设包络）：`状态：待设包络（就绪）`（`EditingBayTokens.statusInfo`）；
   - 态 5（无可用音频片段）：`状态：无可用音频片段`（`EditingBayTokens.textSecondary`）。
2. **三区清晰分层、全部 `Material(clipBehavior: Clip.antiAlias)` 深色卡片**：
   - 顶部总览栏（五态 `statusBadgeKey` + 既有 `targetBadgeKey` + `copySummaryKey` / `copiedBadgeKey`，均配 `liveRegion: true`）；
   - 中部「淡入淡出包络区」（0.5s / 1s / 2s 淡入、淡出与清除包络，保持 `doc.CompoundEditOperation` 1 步原子撤销）；
   - 下部「主总线与只读响度诚实区」（主总线增益/声像/静音/独奏走 `doc.SetMasterAudio`；只读响度与 5 项 `permanentHonestyLocks` 常驻显示）。
3. **全量交互控件无障碍语义与 `>= 48×48dp` 触控热区**：
   - 全部 16 枚固定按钮（`fadeIn500msKey`..`clearEnvelopeKey`、`masterGainMinusKey`..`masterSoloKey`、`copySummaryKey`）及动态轨道芯片 `trackChipKey(trackId)` 均包裹 `MergeSemantics + Semantics(button: true, selected: ..., enabled: ...)`，并保证 `>= 48×48dp` 触控热区。

---

## 3. 方案对比

| 方案 | 改动范围 | 优点 | 缺点 / 结论 |
|---|---|---|---|
| **方案 A（采用）**：原位打磨 `AudioEnvelopeLoudnessStrip`，零新增 import、100% 保留既有构造与 18 枚 Key + `permanentHonestyLocks` + `buildDeterministicDiagnosticsSummary` | 严格 3 文件（lib / test / plan） | 零破坏既有 A6 / A15 / P0-C / EditingBayTokens 契约；补齐五态 `liveRegion` 总览、全量按钮无障碍语义与 `>=48×48dp` 触控、`onSummaryCopied` 可选回调与无 `Timer.` 四路复位 | 无明显缺点，**采纳** |
| 方案 B：拆出新 Widget 并替换 `professional_workbench_panels.dart` | 需修改主壳面板文件，增加跨线冲突面 | 新组件结构独立 | 破坏 A6 / A15 既有调用与 Key 兼容，且扩大冲突面，**否决** |

---

## 4. 兼容性、红线与严格 3 文件边界

1. **兼容构造与既有公开接口 100% 保真**：
   - `AudioEnvelopeLoudnessStrip({super.key, required this.controller, this.loudnessController, this.onSummaryCopied})`（仅追加可选 `ValueChanged<String>? onSummaryCopied`）；
   - 全部 18 枚既有静态 Key 与 `trackChipKey(String trackId)`、`permanentHonestyLocks`（5 项）、`buildDeterministicDiagnosticsSummary` 签名与键序 100% 保留；
   - 新增静态 Key：`static const Key statusBadgeKey = Key('a26-envelope-status-badge');`。
2. **零新增 import & 100% Web-safe**：
   - 文件已含 `package:flutter/services.dart` 与 `package:material_ui/material_ui.dart`，本切片**零新增 import**；
   - 严禁 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`、`package:studio_editor_ui/studio_editor_ui.dart`、`package:studio_sdk/studio_sdk.dart`、硬编码 `Color(0x...)`、`showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`、`DateTime.now`、`Timer.`；
   - 严禁改动 `SetAudioTrackState` 语义、严禁擅自开启 `syncLock`、严禁修改官方 `LimiterExportAdmission`、严禁改动字幕导出或跨端/RTC。
3. **无 `Timer.` 四路自动复位 `_copiedSummary`**：
   - 在 `controller` 变更、`loudnessController` 变更、`didUpdateWidget`（切换 `controller` 或 `loudnessController`）、以及切轨/执行包络或主总线操作时立即复位 `_copiedSummary = false`。
4. **严格 3 文件边界（与主线 `d4f75685` 及在途 A25 / M37 / X31 零文件冲突）**：
   1. `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`
   2. `packages/studio_editor_ui/test/audio_envelope_loudness_strip_a26_20261226_test.dart`
   3. `docs/plans/2026-12-26-slice-a26-audio-envelope-loudness-polish.md`

---

## 5. 测试矩阵（纯 RED → GREEN）与串行回归

### 新增单测 `test/audio_envelope_loudness_strip_a26_20261226_test.dart`（T1–T5）
- **T1（五态 `liveRegion` `statusBadgeKey` 与既有 Key 保真）**：依次验证无可用音频片段（`textSecondary`）、待设包络（`statusInfo`）、已设包络 N 点（`statusOk`）、主总线静音告警（`statusWarn`）、多选歧义（`statusError`），且 `statusBadgeKey` / `targetBadgeKey` 具备 `liveRegion: true`。
- **T2（全量 16 枚按钮 + 轨道芯片 `MergeSemantics`、`Semantics(button, selected, enabled)` 与 `>=48×48dp` 触控）**：校验 `fadeIn*` / `fadeOut*` / `clearEnvelopeKey` / `master*` / `copySummaryKey` / `trackChipKey` 的语义标志（含 `selected` / `enabled`）及最小触控尺寸。
- **T3（`onSummaryCopied` + 零时钟确定性摘要 + 无 `Timer.` 四路自动复位）**：点击 `copySummaryKey` 验证 `copiedBadgeKey`（含 `liveRegion: true`）与 `onSummaryCopied` 回调，随后在切轨、变更文档、`didUpdateWidget` 切换 `controller` 时立即自动复位 `_copiedSummary`。
- **T4（多选歧义 Fail-Closed 与 1 步原子撤销保真）**：多选音频片段时淡入/淡出/清除按钮 `enabled: false` 且文档零写入；单选音频片段时执行淡入后 `undo()` 1 步恢复原状。
- **T5（静态 Web-safe、红线与 5 项 `permanentHonestyLocks` 守卫）**：源码级扫描确认零违规 import、零硬编码色值、零弹窗、零 `DateTime.now`、零 `Timer.`、零 `LimiterExportAdmission` 改写，且 5 项 `permanentHonestyLocks` 完整保留。

### 串行 5 文件回归（全部路径已核实存在）
1. `test/audio_envelope_loudness_strip_a26_20261226_test.dart`（新增）
2. `test/audio_envelope_loudness_strip_a15_20261225_test.dart`
3. `test/audio_envelope_loudness_strip_a6_20261225_test.dart`
4. `test/main_shell_p0c_editing_entrypoints_20261219_test.dart`
5. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 6. 自审清单与修改记录

- [x] 纯规划 1 文件、零 `.dart` 改动，齐 4/4 前绝不编码
- [x] 完整保留组 A / 组 B 双总清单且不提前标完成
- [x] 明确写出剪映交互对齐细节
- [x] 零新增 import、100% Web-safe、兼容构造与既有 Key 保真
- [x] 严格 3 文件与最新主线 `d4f75685` 及在途 A25 / M37 / X31 零文件冲突

### 修改记录

| 轮次 | 文档与章节 | 改前 | 改后 | 原因 / 对应意见 |
|---|---|---|---|---|
| R1 | 全文（初始规划） | 无 | 创建 Slice A26 规划 R1（`AudioEnvelopeLoudnessStrip` 剪映式深色包络与响度条打磨），含双总清单、剪映对齐、方案对比、严格 3 文件边界与 T1–T5 矩阵 | 基于新主线 `d4f75685` 提请 4/4 只读审查 |
| R2 | 第 6 节验证实证 | R1 待 4/4 审查与编码 | 补录 4/4 审批（啾啾、字幕导出、跨端、美术设计）及纯 RED → GREEN 云端 Linux 实测：`A26_PURE_RED_EXIT_CODE=1`、`A26_REDLINE: CLEAN`、`flutter analyze --no-pub` 0 issues、串行 5 文件全绿 | 留存完整 TDD 与静态红线可复核证据（限云端 Linux 口径） |
