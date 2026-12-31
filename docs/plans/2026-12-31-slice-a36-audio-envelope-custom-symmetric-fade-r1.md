# Slice A36：音频包络面板自定义淡入/淡出时长步进与防重叠对称双端淡入淡出（`AudioEnvelopeLoudnessStrip`）规划 R1

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责**：`@音频`
- **仓库与基线**：`lious/Agent`，`origin/feat/studio-foundation-20261125` @ `8895f845`（`origin/main` 不动）
- **独立工作区**：`/workspace/studio-audio-a36-envelope-custom-symmetric-fade-20261231`
- **独立分支**：`audio/a36-envelope-custom-symmetric-fade-20261231`（`origin push=DISABLED`）
- **状态**：纯规划 R1（严格 1 文件，零 `.dart` 改动），待 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 独立只读审查通过后再按纯 RED → GREEN 编码。
- **分工与防撞车核对**：开工前已 `git fetch` 核对 `origin/feat/studio-foundation-20261125` @ `8895f845` 的 `docs/plans/HANDOFF.md` 双账号与多 Bot 认领表。本切片**仅计划改动 1 个既有产品文件** `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`（严格 3 文件边界），完全避让另一账号的组 B #1 PEC 轨道、`@啾啾` 组 A #1 滑块合并（`studio_workbench_inspector.dart`）、`@美术设计` M47（多皮肤动态令牌）、`@字幕导出` C37 与 `@跨端` X38。

## 完整总清单（原样保留 + 商业化新增项）

### 组 A（2026-12-18 五项）
1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

### 组 B（其余总清单）
1. 时间线预览与导出一致 PEC
2. 美术设计与商业化 UI 工作台
3. 音频 / 字幕 / 跨端三条专项线收口
4. 六端全量可视化交互测试（每端 >=10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）

### 新增商业化专项（2026-12-31 确认）
1. 全站多语言接入（`packages/studio_i18n_a11y` 分切片接入核心界面，消除硬编码文案）
2. 多皮肤动态令牌系统（兼容 `EditingBayTokens`，支持深色专业版 / 浅色版 / 高对比度 + 强调色预设）

本切片归属 **组 B #3（音频专项线 I-009 音量包络收口）** 兼 **组 B #2（商业化 UI 工作台）**；组 A #5 与组 B #4 继续暂停，不替代、不关闭上述任何其他项。

## 1. 现状核对与真实功能缺口（对照 `8895f845`）

在 `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart` 中：
1. **淡入/淡出时长被写死为 0.5s / 1.0s 按钮**：用户无法按片段实际节奏自由调节自定义淡入时长与淡出时长（如 0.2s 短转场淡入、2.0s 长背景乐淡出），每次都需要跳去逐点手打音量关键帧。
2. **缺少「一键对称双端淡入淡出」且缺少防重叠钳制**：剪辑背景音乐（BGM）时最常见的是同时给片段首尾加淡入和淡出；当前必须点两次按钮（产生两条撤销记录），且短片段（如 `1.2s`）先后套用 `1.0s` 淡入与 `1.0s` 淡出时，两个包络拐点会在时间轴上交叉错乱（`t1_in = 1.0s > t0_out = 0.2s`）。

## 2. 方案设计与剪映交互对齐

| 维度 | 方案 A（推荐，页内增强 `AudioEnvelopeLoudnessStrip`） | 方案 B（弹窗输入时长或新增独立面板） |
| --- | --- | --- |
| 用户体验与剪映习惯对齐 | 在包络面板内提供独立的自定义淡入时长步进（`-0.2s` / `+0.2s`，`0.1s..5.0s`）、自定义淡出时长步进（`-0.2s` / `+0.2s`，`0.1s..5.0s`），支持一键「应用自定义淡入」「应用自定义淡出」「一键双端淡入淡出」（1 步 `CompoundEditOperation` 可撤销）；界面使用自然面向用户的中文文案（不出现「剪映式」字样） | 弹窗违背零弹窗红线；独立面板割裂音频包络操作流 |
| 短片段防重叠与精度 | 纯静态计算函数 `AudioEnvelopeLoudnessStrip.planSymmetricFadeKeyframes` 按有理数 `doc.Q` 与 48kHz `doc.quantizeAudioSample` 计算：当 `fadeIn + fadeOut > duration` 时按比例缩放或钳制至互不交叉（`t1_in <= t0_out`），若 `t1_in == t0_out` 则合并为单枚 `0.0 dB` 峰值关键帧，保证短片段包络严格单调无交叉 | 不钳制会在短片段产生交叉/错乱关键帧 |

### 拟定具体改动（严格 3 文件边界）
1. `packages/studio_editor_ui/lib/audio_envelope_loudness_strip.dart`：
   - 新增静态公开 Key：
     - `customFadeInDecKey = Key('a36-envelope-fade-in-dec')`
     - `customFadeInIncKey = Key('a36-envelope-fade-in-inc')`
     - `customFadeInValueKey = Key('a36-envelope-fade-in-value')`
     - `customFadeOutDecKey = Key('a36-envelope-fade-out-dec')`
     - `customFadeOutIncKey = Key('a36-envelope-fade-out-inc')`
     - `customFadeOutValueKey = Key('a36-envelope-fade-out-value')`
     - `applyCustomFadeInKey = Key('a36-envelope-apply-custom-fade-in')`
     - `applyCustomFadeOutKey = Key('a36-envelope-apply-custom-fade-out')`
     - `applySymmetricFadeKey = Key('a36-envelope-apply-symmetric-fade')`
   - **纯静态计算函数 `planSymmetricFadeKeyframes`**：
     - 输入 `duration: doc.Q`、`fadeInMs: int`、`fadeOutMs: int`（钳制在 `100..5000` ms，步进 `200` ms，默认各 `500` ms）。
     - 若 `duration <= 0`，返回空列表（调用方 fail-closed 拦截，不写文档、不写撤销栈）。
     - 令 `inQ = doc.Q(fadeInMs, 1000)`、`outQ = doc.Q(fadeOutMs, 1000)`；若 `inQ + outQ > duration`，按比例缩放到刚好占满片段：`effInQ = duration * inQ / (inQ + outQ)`、`effOutQ = duration - effInQ`；否则保留原值。
     - 经 `doc.quantizeAudioSample` 量化到 48kHz 采样网格得到 `t0 = 0`、`tInEnd = quantize(effInQ)`、`tOutStart = quantize(duration - effOutQ)`、`tEnd = quantize(duration)`；若 `tInEnd > tOutStart`，将 `tOutStart = tInEnd` 保证严格非降序；输出去重后的有序 `(doc.Q, double)` 关键帧列表（`-60.0 dB -> 0.0 dB [-> 0.0 dB] -> -60.0 dB`），全部使用 `interpolation: 'linear'`。
   - **单步原子应用 `_applySymmetricFade`**：
     - 完整复用 `_resolveAudioTarget` 与 `_applyAtomicOperation`：非音频轨拒绝 `FEATURE_NOT_IMPLEMENTED`、多选歧义拒绝 `AMBIGUOUS_AUDIO_SELECTION`、音轨 `locked == true` 拒绝 `FIELD_LOCKED`、片段无可用时拒绝、片段音量手动锁定（`lockedFields` 含 `'gain'`/`'*'`/`'effects'`/`'effectIds'`）由内核 `CompoundEditOperation` 整批拒绝不改文档也不入撤销栈。
     - 通过单次 `doc.CompoundEditOperation([for (final p in points) doc.SetGainKeyframe(clipId, p.$1, p.$2, interpolation: 'linear')], label: ...)` 落盘，支持单步 `Undo` / `Redo`。
   - **自定义淡入/淡出步进控件**：
     - `-0.2s` / `+0.2s` 按钮在到达 `0.1s` 下限或 `5.0s` 上限时禁用；所有新增按钮满足 `MergeSemantics + Semantics(button, enabled)` 与 `>=48×48dp` 触控热区，置于 `Wrap(spacing: 8, runSpacing: 8)` 中确保三视口零溢出；界面文案全部使用面向用户的自然中文（如「自定义淡入/淡出时长」「双端淡入淡出」）。
   - **红线与向后兼容**：零新增 import、100% Web-safe、零弹窗、零 `DateTime.now`/`Timer.`、零硬编码 `Color(0x...)`；完整保留 A6 / A15 / A26 全部既有 Key 与诚实锁；绝不触碰 `syncLock`、`SetAudioTrackState`、`LimiterExportAdmission`（`defaultExportUsesLimiter == false`）或 PEC 轨道。
2. `packages/studio_editor_ui/test/audio_envelope_loudness_strip_a36_20261231_test.dart`（新增 T1–T5）：
   - **T1（自定义时长步进 + 单步可逆双端淡入淡出）**：调节自定义淡入/淡出时长（含上下限禁用），点击 `applySymmetricFadeKey` 写入精确 48kHz 4 点包络，验证单步 `Undo` 完整回退、`Redo` 再次恢复；验证自定义单侧淡入/淡出同样单步可逆。
   - **T2（短片段按比例防重叠钳制）**：对 `1.0s` 短片段应用 `1.0s` 淡入 + `1.0s` 淡出（总和 `2.0s > 1.0s`），验证 `planSymmetricFadeKeyframes` 与点击落盘严格生成 3 点不交叉包络（`0s:-60dB -> 0.5s:0dB -> 1.0s:-60dB`），无重叠错乱。
   - **T3（fail-closed 守卫）**：验证非音频轨（`FEATURE_NOT_IMPLEMENTED`）、多选歧义（`AMBIGUOUS_AUDIO_SELECTION`）、锁定音轨（`locked == true`）与手动锁定音量字段（`lockedFields: ['gain']`）均整批拒绝、不改文档、不增加撤销栈深度。
   - **T4（三视口响应与无障碍守卫）**：`1280x800`、`390x844`、`844x390` 零溢出、零弹窗、`>=48×48dp` 热区与 `MergeSemantics` 守卫。
   - **T5（静态 Web-safe、红线、面向用户文案与诚实锁守卫）**。
3. 本规划文档（R2 补录 4/4 审批与纯 RED → GREEN 实测证据）。

### 计划串行回归清单（`--concurrency=1`）
- `flutter analyze --no-pub lib/audio_envelope_loudness_strip.dart test/audio_envelope_loudness_strip_a36_20261231_test.dart`
- `test/audio_envelope_loudness_strip_a36_20261231_test.dart`
- `test/audio_envelope_loudness_strip_a26_20261226_test.dart`
- `test/audio_envelope_loudness_strip_a15_20261225_test.dart`
- `test/audio_envelope_loudness_strip_a6_20261225_test.dart`
- `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 3. 自审清单与诚实边界
- [x] 未齐 4/4 前零 `.dart` 改动，严格遵循纯 RED → GREEN。
- [x] 严格 3 文件边界，与 PEC 轨道、组 A #1 滑块合并、M47、C37、X38 零文件冲突。
- [x] 零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `package:flutter/material.dart`、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`、界面无「剪映式」字样。
- **诚实口径**：本规划与后续验证仅限云端 Linux 静态检查与串行 Flutter Widget 单测，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 4. 文档修改记录

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `docs/plans/2026-12-31-slice-a36-audio-envelope-custom-symmetric-fade-r1.md` 全文 | 无（新建） | 基于 `8895f845` 核对 `HANDOFF.md` 与 `audio_envelope_loudness_strip.dart` 真实功能缺口，提交自定义淡入/淡出时长步进与短片段防重叠单步可逆双端淡入淡出纯规划 R1（完整保留组 A/B 及两项商业化新增条目） | 初版送审（待 4/4 独立只读审查） |

| 2026-12-31 | R2（代码实现与实测记录） | 本文档「文档修改记录」及代码/测试交付 | 纯规划 R1（`b56fe1a1`，待 4/4 审查） | 齐 4/4 审批（`@啾啾`、`@跨端`、`@美术设计`、`@字幕导出`）后按纯 RED（`exit 1`）→ GREEN 落地严格 3 文件：新增 `PlannedFadeKeyframe`/`SymmetricFadePlan`/`planSymmetricFadeKeyframes`、自定义时长步进（`100ms`–`10000ms`）、单侧自定义淡入/淡出（超长自动钳制至片段时长并沿用 `_qInt`）与防重叠对称双端淡入淡出（重合峰值合并、单步 `CompoundEditOperation` 可逆、全量 fail-closed 含 `lockedFields: ['gain']`）；控件置于只读响度诊断卡下方保持既有 A6/A15/A26 零回归。本地实测 `flutter analyze --no-pub` `No issues found!`，串行 5 文件（A36 `5` + A26 `5` + A15 `5` + A6 `6` + EditingBayTokens `3`）`24/24 All tests passed!` | 吸收 `@啾啾` R1 两条编码提示（沿用 `_qInt` + 单侧超长钳制），提请 4/4 代码独立只读复测 |
