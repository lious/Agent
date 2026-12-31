# Slice A35：检查器 I-009 音量关键帧剪映式真实编辑交互升级（`InspectorAudioGainKeyframeControls` 播放头联动上/下关键帧跳转与单步可逆一键清空关键帧）规划 R1

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责**：`@音频`
- **仓库与基线**：`lious/Agent`，`origin/feat/studio-foundation-20261125` @ `d705a1aa`
- **独立工作区**：`/workspace/studio-audio-a35-inspector-keyframe-nav-clear-20261231`
- **独立分支**：`audio/a35-inspector-keyframe-nav-clear-20261231`（`origin push=DISABLED`）
- **状态**：纯规划 R1（1 文件，零 `.dart` 改动），待 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 独立只读审查通过后再按纯 RED → GREEN 编码。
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
1. **无播放头联动上/下关键帧跳转**：检查器的音量关键帧直接以 `session.playheadUs` 驱动；当前要修改或删除已有关键帧只能手动拖动时间线播放头盲对精确到微秒的 48kHz 量化点，缺少剪映检查器必备的 `‹ 上一个关键帧` / `下一个关键帧 ›` 按钮（点击即把时间线播放头直接定位到该关键帧对应的时间线微秒位置，并回填该关键帧的 `valueDb` 与 `interpolation`）。
2. **无单步可逆「清空本片段关键帧」**：当前仅有单点 `移除关键帧`，音频片段存在多个关键帧时无法一键清空并一步撤销（`doc.CompoundEditOperation` 在 `studio_document/lib/compound_edit.dart:75` 已就绪，可把多个 `doc.RemoveGainKeyframe` 打包为 1 步原子可撤销事务）。
3. **缺少「当前播放头命中第 k/N 个关键帧」实时索引提示**：用户在多关键帧间跳转时，缺少清晰的第 `k/N` 命中态播报。

## 2. 剪映（CapCut / Jianying）交互对齐与方案设计

| 维度 | 方案 A（推荐，页内增强 `InspectorAudioGainKeyframeControls`） | 方案 B（弹出确认框或新增独立面板） |
| --- | --- | --- |
| 剪映交互习惯 | 在属性检查器音量关键帧栏内直接提供 `‹ 上一个关键帧`、`下一个关键帧 ›`、`清空全部关键帧`（1 步可撤销，零弹窗）与第 `k/N` 命中态徽章 | 弹窗违背零弹窗红线，独立面板割裂属性检查器工作流 |
| 架构与防撞车 | 严格 3 文件边界，复用 `session.seek(...)` / `controller.applyDocumentEditOperation` 与 `doc.CompoundEditOperation`，零新增 import、100% Web-safe | 涉及壳层或 session 改动，易与在途切片冲突 |

### 拟定具体改动（严格 3 文件边界）
1. `packages/studio_editor_ui/lib/inspector_audio_gain_keyframe_controls.dart`：
   - 新增静态公开 Key：
     - `prevKeyframeKey = Key('a35-audio-gain-kf-prev')`
     - `nextKeyframeKey = Key('a35-audio-gain-kf-next')`
     - `clearAllKeyframesKey = Key('a35-audio-gain-kf-clear-all')`
     - `keyframePositionBadgeKey = Key('a35-audio-gain-kf-position-badge')`
   - **播放头联动上/下关键帧跳转**：基于目标音频片段按 `localTime` 升序排列的既有关键帧列表，计算当前播放头对应的片段局部量化时间 `localQ`；查找严格早于 / 晚于 `localQ` 的最近关键帧，点击后通过既有会话播放头定位方法跳转到 `clip.start + kf.localTime` 对应的微秒位置，并同步回填该关键帧的 `valueDb` 与 `interpolation` 到检查器（无目标方向、无音频片段或多选歧义时禁用，fail-closed）。
   - **单步可逆「清空本片段关键帧」**：当且仅当唯一目标音频片段存在 `>= 1` 条音量关键帧时启用；通过 `doc.CompoundEditOperation([for (final kf in kfs) doc.RemoveGainKeyframe(clipId, kf.localTime)], label: 'a35-clear-gain-keyframes')` 经 `controller.applyDocumentEditOperation` 一次原子落盘，支持单步 `Undo` 完整恢复全部关键帧与 `Redo` 再次清空（零弹窗；无关键帧或多选歧义时禁用 fail-closed）。
   - **命中位置实时徽章**：`keyframePositionBadgeKey`（`Semantics(liveRegion: true)`）展示「命中第 k/N 个关键帧」或「当前播放头无关键帧（共 N 个）」。
   - **红线与向后兼容**：零新增 import、100% Web-safe；所有新增按钮 `MergeSemantics + Semantics(button, enabled)` 与 `>=48×48dp` 热区；完整保留 A14 / A25 全部既有 Key 与诚实锁；绝不触碰 `syncLock`、`SetAudioTrackState`、`LimiterExportAdmission`（`defaultExportUsesLimiter == false`）或 PEC 轨道。
2. `packages/studio_editor_ui/test/inspector_audio_gain_keyframe_a35_20261231_test.dart`（新增 T1–T5）：
   - **T1**：上/下关键帧跳转联动 `session.playheadUs` 精确对齐 `clip.start + localTime`、同步回填 `valueDb`/`interpolation`、边界禁用与 `keyframePositionBadgeKey` `liveRegion` 切换。
   - **T2**：「清空全部关键帧」通过单次 `CompoundEditOperation` 移除全部关键帧，且单步 `session.undo()` 完整恢复、`session.redo()` 再次清空；无关键帧时禁用。
   - **T3**：多选音频片段歧义 fail-closed（3 枚新按钮全部禁用、不改文档也不移动播放头）。
   - **T4**：三视口（`1280x800`、`390x844`、`844x390`）零溢出、零弹窗、`>=48×48dp` 触控热区与 `MergeSemantics` 守卫。
   - **T5**：静态 Web-safe、红线与诚实锁守卫。
3. 本规划文档（R2 补录 4/4 审批与纯 RED → GREEN 实测证据）。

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
