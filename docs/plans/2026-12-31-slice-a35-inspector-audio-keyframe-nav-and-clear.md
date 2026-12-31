# Slice A35：检查器 I-009 音量关键帧剪映式真实编辑交互升级（`InspectorAudioGainKeyframeControls` 播放头联动上/下关键帧跳转与单步可逆一键清空关键帧）规划 R2

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责**：`@音频`
- **仓库与基线**：`lious/Agent`，`origin/feat/studio-foundation-20261125` @ `d705a1aa`
- **独立工作区**：`/workspace/studio-audio-a35-inspector-keyframe-nav-clear-20261231`
- **独立分支**：`audio/a35-inspector-keyframe-nav-clear-20261231`（`origin push=DISABLED`）
- **状态**：纯规划 R2（严格 1 文件，零 `.dart` 改动；已逐条吸纳 `@啾啾` R1 全部 4 点审核意见），待 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 独立只读审查通过后再按纯 RED → GREEN 编码。
- **分工与防撞车核对**：开工前已 `git fetch` 核对 `origin/feat/studio-foundation-20261125` @ `d705a1aa` 的 `docs/plans/HANDOFF.md` 认领表。本切片**仅改 1 个既有产品文件** `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`（严格 3 文件边界），完全避让另一账号的组 B #1 PEC 轨道、`@啾啾` 组 A #3/#4、`@字幕导出` C36、`@跨端` X37 与 `@美术设计` M45。

## 双总清单（完整保留）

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

本切片归属 **组 B #3（音频专项线 I-009 音量关键帧收口）** 兼 **组 B #2（剪映式属性检查器交互）**；组 A #5 与组 B #4 继续暂停，不替代、不关闭双总清单中的任何其他项。

## 1. 现状核对与真实功能缺口（对照 `d705a1aa`）

在 `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`（挂载于主属性检查器）中：
1. **无播放头联动上/下关键帧跳转**：检查器的音量关键帧直接以 `session.playheadUs` 驱动；当前要修改或删除已有关键帧只能手动拖动时间线播放头盲对精确到微秒的 48kHz 量化点，缺少剪映检查器必备的 `‹ 上一个关键帧` / `下一个关键帧 ›` 按钮。
2. **视频帧量化导致混音面板写入的亚视频帧音频关键帧无法精准命中与编辑**：现有 `_quantizePlayheadLocalTimeForDocument` 会先按序列视频帧率 `fps.quantize` 对齐，再按 48kHz 量化；若混音面板在两个视频帧之间写入了 48kHz 音频关键帧（例如 30fps 下 `24480/48000 = 0.51s`），仅按视频帧量化会导致徽章显示未命中、上下跳转跳过或循环、跳转后更新/删除落偏到其他时间点。
3. **无单步可逆「清空本片段关键帧」**：当前仅有单点 `移除关键帧`，音频片段存在多个关键帧时无法一键清空并一步撤销（`doc.CompoundEditOperation` 在 `studio_document/lib/compound_edit.dart:75` 已就绪，可把多个 `doc.RemoveGainKeyframe` 打包为 1 步原子可撤销事务）。
4. **缺少「当前播放头命中第 k/N 个关键帧」实时索引提示**。

## 2. 剪映（CapCut / Jianying）交互对齐与方案设计（R2 细化）

| 维度 | 方案 A（推荐，页内增强 `InspectorAudioGainKeyframeControls`） | 方案 B（弹出确认框或新增独立面板） |
| --- | --- | --- |
| 剪映交互习惯 | 在属性检查器音量关键帧栏内直接提供 `‹ 上一个关键帧`、`下一个关键帧 ›`、`清空全部关键帧`（1 步可撤销、零弹窗、仅显式单选片段时启用）与第 `k/N` 命中态徽章 | 弹窗违背零弹窗红线，独立面板割裂属性检查器工作流 |
| 精确时间与防撞车 | 严格 3 文件边界，实际调用 `session.scrubTo(int us)`、基于 `_ResolvedAudioClip.startQ` 与 48kHz 精确音频采样比对兼容亚视频帧关键帧，复用 `doc.CompoundEditOperation`，零新增 import、100% Web-safe | 涉及壳层或 session 改动，易与在途切片冲突 |

### 拟定具体改动（严格 3 文件边界）
1. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`：
   - 新增静态公开 Key：
     - `prevKeyframeKey = Key('a35-audio-gain-kf-prev')`
     - `nextKeyframeKey = Key('a35-audio-gain-kf-next')`
     - `clearAllKeyframesKey = Key('a35-audio-gain-kf-clear-all')`
     - `keyframePositionBadgeKey = Key('a35-audio-gain-kf-position-badge')`
   - **片段起点与播放头定位方法（精确符号）**：
     - 片段时间线起点严格使用既有 `_ResolvedAudioClip.startQ`（按音轨上各片段 `timelineRange.duration` 累加求得，与当前检查器完全一致）。
     - 关键帧对应的绝对时间线微秒计算为：`absQ = target.startQ + kf.localTime`，按最近微秒四舍五入 `us = ((absQ.n * 1000000) + (absQ.d ~/ 2)) ~/ absQ.d`（非负）。
     - 实际调用 `DesktopWorkbenchSession` 既有定位方法 **`widget.controller.session.scrubTo(int us)`**（`workbench_session.dart:5208`）；如当前处于播放态（`session.isPlaying == true`），`scrubTo` 会先暂停播放再将 `playheadUs` 定位至目标微秒，与剪映检查器跳帧即停的交互一致。
   - **亚视频帧 48kHz 音频关键帧的精确比对、导航与跳转后更新/删除**：
     - 读取目标片段在 `rawDoc['effects']` 中 `type == 'gain'` 的全部关键帧（含 `localTime`、`valueDb`、`interpolation`），按 `localTime` 升序排列。
     - 计算未做视频帧吸附的原始片段局部时间 `rawLocalQ = doc.Q(playheadUs, 1000000) - target.startQ` 及其 48kHz 音频采样量化值 `audioSampleLocalQ = doc.quantizeAudioSample(rawLocalQ, doc.Rounding.tiesToEven)`。因 48kHz 单采样步长约为 `20.83 µs`，整数微秒舍入误差 `<= 0.5 µs << 10.42 µs`（半采样），`audioSampleLocalQ` 可一一对应无损还原任意 48kHz 关键帧的精确 `kf.localTime`（无论是否落在视频帧上）。
     - **命中态徽章（`keyframePositionBadgeKey`，`Semantics(liveRegion: true)`）**：当 `rawLocalQ` 在 `[0, target.durationQ]` 内且存在 `kf.localTime == audioSampleLocalQ` 时，判定命中第 `k/N` 个关键帧（`1-based`），展示 `命中第 k/N 个关键帧（x.xx dB · 线性/阶梯）`；否则展示 `当前播放头未命中关键帧（共 N 个）`。
     - **上/下关键帧跳转**：
       - `rawLocalQ` 在片段内时：`上一个` 取严格满足 `kf.localTime < audioSampleLocalQ` 的最后一个关键帧；`下一个` 取严格满足 `kf.localTime > audioSampleLocalQ` 的第一个关键帧。
       - `rawLocalQ < 0`（播放头在片段之前）时：`上一个` 禁用，`下一个` 跳至 `keyframes.first`；`rawLocalQ > target.durationQ`（播放头在片段之后）时：`下一个` 禁用，`上一个` 跳至 `keyframes.last`。
       - 点击后调用 `session.scrubTo(us)` 并同步回填目标关键帧的 `_gainDb = kf.valueDb` 与 `_interpolation = kf.interpolation`。由此保证任意亚视频帧关键帧均不会漏跳、不会重复命中同一关键帧。
     - **跳转后更新与删除精确命中**：在 `_addGainKeyframe` 与 `_removeGainKeyframe` 中，先检查 `audioSampleLocalQ` 是否精确命中既有关键帧 `matchedKf`；若命中，则直接以 `matchedKf.localTime` 作为操作时间点（确保跳转到视频帧之间的音频关键帧后，点击更新或移除仍精准作用于该关键帧）；若未命中既有关键帧，则继续沿用既有 `_quantizePlayheadLocalTimeForDocument` 逻辑写入新关键帧（100% 兼容 A14/A25）。
   - **单步可逆「清空本片段关键帧」（`clearAllKeyframesKey`）与未选中片段/锁定防呆规则**：
     - **未选中片段处理（显式单选门禁）**：在 `_AudioSelectionResolution` 中记录 `isFallbackToFirst`（即 `selectedClipIds` 未命中任何音频片段、默认回退到 `ordered.first` 的情况）。对于批量清空 `clearAllKeyframesKey`，**仅在显式单选唯一音频片段（`!resolution.isFallbackToFirst && !resolution.ambiguous && target != null`）且关键帧数 `>= 1` 时启用**；未选中任何音频片段（仅默认回退第一个片段）或多选歧义时均禁用（fail-closed），避免误清空未显式选中的片段。（只读的上下跳转与徽章继续保持与 A14/A25 一致的目标解析口径。）
     - **原子撤销事务**：启用后通过 `doc.CompoundEditOperation([for (final kf in target.keyframes) doc.RemoveGainKeyframe(target.id, kf.localTime)], label: 'a35-clear-gain-keyframes')` 经 `controller.applyDocumentEditOperation` 一次落盘（零弹窗），支持单步 `Undo` 完整恢复全部关键帧与 `Redo` 再次清空。
     - **音轨锁定与音量字段手动锁定 fail-closed**：当目标音轨 `locked == true` 或片段音量字段被手动锁定时，`CompoundEditOperation` 在文档内核层整批拒绝；`applyDocumentEditOperation` 不修改文档、不向撤销栈写入任何历史条目，并在内联反馈中展示错误原因。
   - **红线与向后兼容**：零新增 import、100% Web-safe；所有新增按钮 `MergeSemantics + Semantics(button, enabled)` 与 `>=48×48dp` 热区；完整保留 A14 / A25 全部既有 Key 与诚实锁；绝不触碰 `syncLock`、`SetAudioTrackState`、`LimiterExportAdmission`（`defaultExportUsesLimiter == false`）或 PEC 轨道。
2. `packages/studio_editor_ui/test/inspector_audio_gain_keyframe_a35_20261231_test.dart`（新增 T1–T6）：
   - **T1（常规 + 亚视频帧关键帧导航、徽章与跳转后更新/删除）**：构造位于片段非零 `startQ` 之后的音频片段，写入包含视频帧上与**位于 30fps 视频帧之间的 48kHz 关键帧**（如 `24480/48000 = 0.51s`）的多条关键帧；验证 `scrubTo` 精确跳转、播放态调用时先暂停、徽章 `liveRegion` 准确播报第 `k/N`、上下跳转不跳过不循环，以及跳转命中亚视频帧关键帧后点击更新/删除仍精准作用于该关键帧。
   - **T2（单步可逆清空 + 未选中片段默认回退门禁）**：验证显式单选时点击 `clearAllKeyframesKey` 通过单次 `CompoundEditOperation` 清空全部关键帧，且单步 `undo()` 完整恢复、`redo()` 再次清空；无关键帧时禁用；**未选中任何片段（默认回退第一个音频片段）时 `clearAllKeyframesKey` 禁用、点击不改文档也不写撤销栈**。
   - **T3（音轨锁定 + 音量字段手动锁定 + 多选歧义 fail-closed）**：验证音轨 `locked == true`、音量字段手动锁定两种场景下执行清空均整批拒绝、不改文档、**不增加撤销栈条目**；验证多选音频片段歧义时 3 枚新按钮全部禁用、不改文档也不移动播放头。
   - **T4（三视口布局与触控/无障碍守卫）**：`1280x800`、`390x844`、`844x390` 零溢出、零弹窗、`>=48×48dp` 触控热区与 `MergeSemantics` 守卫。
   - **T5（静态 Web-safe、红线与诚实锁守卫）**。
3. 本规划文档（R3 补录 4/4 审批与纯 RED → GREEN 实测证据）。

### 计划串行回归清单（`--concurrency=1`）
- `flutter analyze --no-pub lib/inspector_audio_gain_keyframe_controls.dart test/inspector_audio_gain_keyframe_a35_20261231_test.dart`
- `test/inspector_audio_gain_keyframe_a35_20261231_test.dart`
- `test/inspector_audio_gain_keyframe_a25_20261226_test.dart`
- `test/inspector_audio_gain_keyframe_a14_20261225_test.dart`
- `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 3. 自审清单与诚实边界
- [x] 未齐 4/4 前零 `.dart` 改动，严格遵循纯 RED → GREEN。
- [x] 严格 3 文件边界，与 PEC 轨道、组 A #3/#4、C36、X37、M45 零文件冲突。
- [x] 零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `package:flutter/material.dart`、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`。
- **诚实口径**：本规划与后续验证仅限云端 Linux 静态检查与串行 Flutter Widget 单测，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 4. 文档修改记录

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `docs/plans/2026-12-31-slice-a35-inspector-audio-keyframe-nav-and-clear.md` 全文 | 无（新建） | 基于 `d705a1aa` 核对 `HANDOFF.md` 与 `inspector_audio_gain_keyframe_controls.dart` 真实功能缺口，提交播放头联动上/下关键帧跳转与 `CompoundEditOperation` 单步可逆清空关键帧纯规划 R1 | 初版送审（待 4/4 独立只读审查） |
| 2026-12-31 | R2 | `docs/plans/2026-12-31-slice-a35-inspector-audio-keyframe-nav-and-clear.md` 第 1、2 节 | 1) 写为 `session.seek(...)`；2) 片段起点泛写为 `clip.start`；3) 未说明视频帧量化与亚视频帧 48kHz 音频关键帧的比对及跳转后更新/删除语义；4) 未覆盖音轨锁定/手动锁定不入撤销栈测试，也未明确未选中片段默认回退首个片段时的清空策略 | 1) 改为明确调用 `widget.controller.session.scrubTo(int us)` 并注明播放态先暂停；2) 明确使用 `_ResolvedAudioClip.startQ`（轨道片段时长累加）；3) 明确使用未视频帧吸附的 `audioSampleLocalQ = doc.quantizeAudioSample(rawLocalQ, tiesToEven)` 做导航比对、徽章命中及跳转后更新/删除精确目标解析，并在 T1 补录 30fps 亚视频帧关键帧跳转+编辑/删除用例；4) 明确 `clearAllKeyframesKey` 仅在显式单选音频片段时启用（未选中默认回退首个片段时禁用 fail-closed），并在 T2/T3 补录音轨锁定与音量字段手动锁定不改文档、不入撤销栈用例 | `@啾啾` R1 审核意见（4 点全部落实） |
| 2026-12-31 | R3 | `docs/plans/2026-12-31-slice-a35-inspector-audio-keyframe-nav-and-clear.md` 第 4 节 | R2 纯规划待审 | 补录 R2 4/4 通过（`@字幕导出`/`@美术设计`/`@啾啾`/`@跨端`）及纯 RED (`A35_PURE_RED_EXIT_CODE=1`) → GREEN 实测证据：`flutter analyze --no-pub` 0 告警，串行 4 文件（A35 `5` + A25 `5` + A14 `5` + EditingBayTokens `3`）`18/18 All tests passed!`（严格 3 文件边界） | R2 4/4 通过后编码验收 |
