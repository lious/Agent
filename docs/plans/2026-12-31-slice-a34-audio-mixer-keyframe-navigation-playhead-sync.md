# Slice A34：I-009 音量关键帧剪映式真实编辑交互升级（`AudioMixerKeyframesStrip` 上/下关键帧跳转、播放头对齐、列表直点载入与 0 dB 复位）规划 R1

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责**：`@音频`
- **仓库与基线**：`lious/Agent`，`origin/feat/studio-foundation-20261125` @ `c16afdac`
- **独立工作区**：`/workspace/studio-audio-a34-mixer-keyframe-nav-20261231`
- **独立分支**：`audio/a34-mixer-keyframe-nav-20261231`（`origin push=DISABLED`）
- **状态**：纯规划 R1（1 文件，零 `.dart` 改动），待 `@啾啾` `@字幕导出` `@跨端` `@美术设计` 4/4 独立只读审查通过后再按纯 RED → GREEN 编码。
- **分工与避让核对**：开工前已 `git fetch` 并核对 `origin/feat/studio-foundation-20261125` @ `c16afdac` 的 `docs/plans/HANDOFF.md` 认领表。本切片**仅改 1 个既有产品文件**（`packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`），完全避让另一 bot 账号的组 B #1 PEC 轨道（`studio_audio_dsp` / `program_audio_*` / `audio_pipeline` / `product_shell_program_audio_evaluator` / `studio_workbench_monitor`）以及 `@啾啾` 在途的组 A #1/#2/#3 文件。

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

本切片归属 **组 B #3（音频专项线 I-009 音量关键帧收口）** 兼 **组 B #2（剪映式工作台交互）**；组 A #5 与组 B #4 继续暂停，本切片不替代、不关闭双总清单中的任何其他项。

## 1. 现状核对与真实功能缺口（对照 `c16afdac`）

在 `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart` 中：
1. **无上/下关键帧跳转**：目前仅提供 `_stepTime(±1)` 按 `±0.5s` 盲调 `_keyframeTime`，多关键帧音频片段无法直接跳转到前一个/后一个既有关键帧并回填其 `valueDb` 与 `interpolation`。
2. **无播放头局部时间对齐**：`_readAudioClips`（`:269-273`）只读取了 `timelineRange['duration']` 而未读取 `timelineRange['start']`，也未接入 `widget.controller.session.playheadUs`，用户在时间线拖到某位置后无法一键对齐播放头写入或编辑关键帧。
3. **关键帧列表行不可点选载入**：下方已排序关键帧列表仅做只读文本展示，用户要修改或删除非 0.5s 整数倍（如 48kHz 量化后的任意时刻）关键帧时无法点击载入。
4. **缺少 0 dB 一键复位与命中既有关键帧提示**：调节增益后需多次点击 `±3 dB` 才能回到 `0.0 dB`，且当前 `_keyframeTime` 是否已命中既有关键帧缺少直观状态反馈。

## 2. 剪映（CapCut / Jianying）交互对齐与方案对比

| 维度 | 方案 A（推荐，页内增强 `AudioMixerKeyframesStrip`） | 方案 B（新开独立弹窗/独立面板） |
| --- | --- | --- |
| 剪映交互习惯 | 在混音与关键帧编辑条内直接提供 `上一个关键帧` / `下一个关键帧`、`对齐播放头`、关键帧行直点载入、`0 dB 复位` 与命中态提示，零弹窗 | 弹窗打断时间线预览与多轨对照，违背项目零弹窗红线 |
| 架构与防撞车 | 严格 3 文件边界，复用 `doc.SetGainKeyframe` / `doc.RemoveGainKeyframe` 与 `controller.applyDocumentEditOperation`，零新增 import、100% Web-safe | 需要改壳层挂载，容易与组 A #1/#2/#3 冲突 |

### 拟定具体改动（严格 3 文件边界）
1. `packages/studio_editor_ui/lib/audio_mixer_keyframes_strip.dart`：
   - `_AudioClipEntry` 新增 `final doc.Q start;`（从 `timelineRange['start']` 解析，缺省 `doc.Q.of(0)`）。
   - 新增静态公开 Key：
     - `prevKeyframeKey = ValueKey<String>('a34-kf-prev')`
     - `nextKeyframeKey = ValueKey<String>('a34-kf-next')`
     - `snapToPlayheadKey = ValueKey<String>('a34-kf-snap-playhead')`
     - `resetGain0DbKey = ValueKey<String>('a34-kf-gain-reset-0db')`
     - `keyframeMatchBadgeKey = ValueKey<String>('a34-kf-match-badge')`
     - `static Key keyframeRowKey(int index) => ValueKey<String>('a34-kf-row-$index');`
   - **上/下关键帧跳转**：基于按 `localTime` 升序排列的 `clip.keyframes` 查找严格早于/晚于 `_keyframeTime` 的最近关键帧；跳转后同步更新 `_keyframeTime`、`_keyframeGainDb`、`_interpolation` 并输出明确页内反馈；该方向无关键帧或多选歧义时禁用（fail-closed，不静默写文档）。
   - **对齐当前播放头**：按 `playheadQ = doc.Q(BigInt.from(widget.controller.session.playheadUs), BigInt.from(1000000))` 计算 `localQ = playheadQ - clip.start`，夹紧至 `[0, clip.duration]` 并以 `doc.quantizeAudioSample` 量化；若该量化时刻已命中既有关键帧则回填其 `valueDb` 与 `interpolation`；若播放头超出片段范围则明确在页内反馈横幅说明已夹紧至起点或终点。
   - **关键帧列表行直点载入**：每条关键帧行升级为 `>=48×48dp` 可点击项（`MergeSemantics + Semantics(button, enabled, selected)`），点击即载入该关键帧的 `localTime` / `valueDb` / `interpolation` 并高亮选中态，可直接修改覆盖或删除。
   - **0 dB 一键复位与命中态徽章**：新增 `0 dB` 复位按钮；当 `_keyframeTime` 命中当前片段的既有关键帧时，在 `keyframeMatchBadgeKey`（`Semantics(liveRegion: true)`）清晰提示「已命中既有关键帧（保存将更新）」，否则提示「新关键帧位置」。
   - **硬边界不变**：零新增 import，100% Web-safe；完整保留既有 A5 / A16 / A27 全部 Key、多选歧义 `AMBIGUOUS_AUDIO_SELECTION` fail-closed 拦截、5 项 `permanentHonestyLocks` 与 `syncLock` 不触碰、`LimiterExportAdmission`（`defaultExportUsesLimiter == false`）不触碰。
2. `packages/studio_editor_ui/test/audio_mixer_keyframes_strip_a34_20261231_test.dart`（新增 T1–T5）：
   - **T1**：上/下关键帧跳转（含边界禁用态、跳转同步回填 `valueDb`/`interpolation`、命中态徽章 `liveRegion` 切换）。
   - **T2**：对齐播放头（片段内精确量化并命中回填、播放头早于片段起点/晚于片段终点时安全夹紧并提示）。
   - **T3**：关键帧列表行直点载入任意非 0.5s 倍数时刻关键帧并完成更新与删除（验证 `nleDocument` 持久化与 Undo/Redo 闭环）。
   - **T4**：`0 dB` 一键复位 + 多选歧义 `AMBIGUOUS_AUDIO_SELECTION` fail-closed 守卫。
   - **T5**：三视口（`1280x800`、`390x844`、`844x390`）零溢出、零弹窗、`>=48×48dp` 热区与静态 Web-safe / 红线 / 5 项诚实锁守卫。
3. 本规划文档（R2 记录审核结论与纯 RED → GREEN 实测证据）。

### 计划串行回归清单（`--concurrency=1`）
- `flutter analyze --no-pub lib/audio_mixer_keyframes_strip.dart test/audio_mixer_keyframes_strip_a34_20261231_test.dart`
- `test/audio_mixer_keyframes_strip_a34_20261231_test.dart`
- `test/audio_mixer_keyframes_strip_a27_20261227_test.dart`
- `test/audio_mixer_keyframes_strip_a16_20261225_test.dart`
- `test/audio_mixer_keyframes_strip_a5_20261225_test.dart`
- `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 3. 自审清单与诚实边界
- [x] 未齐 4/4 前零 `.dart` 改动，严格遵循纯 RED → GREEN。
- [x] 仅触碰 `audio_mixer_keyframes_strip.dart`，与 PEC 轨道、组 A #1/#2/#3、字幕线、跨端线、美术线零文件冲突。
- [x] 零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`、零 `package:flutter/material.dart`、零弹窗、零硬编码 `Color(0x...)`、零 `DateTime.now`/`Timer.`。
- [x] 绝不触碰 `syncLock`、`SetAudioTrackState` 语义、`LimiterExportAdmission`（`defaultExportUsesLimiter == false`）或 I-023 Pulse `prepare/poll/dispatch` 主路径。
- **诚实口径**：本规划与后续验证仅限云端 Linux 静态检查与串行 Flutter Widget 单测，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 4. 文档修改记录

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `docs/plans/2026-12-31-slice-a34-audio-mixer-keyframe-navigation-playhead-sync.md` 全文 | 无（新建） | 基于 `c16afdac` 核对 `HANDOFF.md` 与 `audio_mixer_keyframes_strip.dart` 真实功能缺口，提交 I-009 音量关键帧剪映式上/下跳转、播放头局部时间对齐、列表行直点载入与 0 dB 复位纯规划 R1 | 初版送审（待 4/4 独立只读审查） |

## 5. R2 实施与本地实测证据（2026-12-31，UTC+8）

- **规划 R1（`1500f86c`）4/4 审查通过**：`@啾啾`、`@跨端`、`@字幕导出`、`@美术设计` 均已独立只读审查通过。
- **严格纯 RED（零改 `lib/`）**：新增 `packages/studio_editor_ui/test/audio_mixer_keyframes_strip_a34_20261231_test.dart`（T1–T5），`flutter test --no-pub --concurrency=1` 返回 `A34_PURE_RED_EXIT_CODE=1`（仅缺失 6 组新增 A34 静态 Key）。
- **GREEN 实测（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）**：
  - `flutter analyze --no-pub lib/audio_mixer_keyframes_strip.dart test/audio_mixer_keyframes_strip_a34_20261231_test.dart` → **`No issues found!`**；
  - 串行 5 文件回归（`--concurrency=1`）：
    - `test/audio_mixer_keyframes_strip_a34_20261231_test.dart` → `5/5 All tests passed!`
    - `test/audio_mixer_keyframes_strip_a27_20261227_test.dart` → `5/5 All tests passed!`
    - `test/audio_mixer_keyframes_strip_a16_20261225_test.dart` → `5/5 All tests passed!`
    - `test/audio_mixer_keyframes_strip_a5_20261225_test.dart` → `6/6 All tests passed!`
    - `test/strip_editing_bay_tokens_conformance_20261219_test.dart` → `3/3 All tests passed!`
    - 合计 **`24/24 All tests passed!`**。

| 日期 | 轮次 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R2 | `docs/plans/2026-12-31-slice-a34-audio-mixer-keyframe-navigation-playhead-sync.md` 第 5 节 | R1 纯规划无实施证据 | 补齐 4/4 规划通过记录、纯 RED（`A34_PURE_RED_EXIT_CODE=1`）及 GREEN（`flutter analyze` 0 issues + 串行 5 文件 24/24）实测证据 | 规划 R1 4/4 通过后完成代码实现并提请 4/4 独立只读复测 |
