# Slice AG5 规划 R1：Agent 片段移动 / 滑移 / 滑动 / 滚动剪辑 / 波纹修剪自然语言路由

> **状态**：Plan R1 已 4/4 通过，AG4 已合入主线，已按 `test-driven-development` 严格 RED → GREEN 实施完成（待 4/4 代码复测；未合入 `feat/studio-foundation-20261125`，未推送）
> **负责人**：啾啾
> **规划基线**：Slice AG4 代码 `56448cb1`（AG4 尚未合入 `feat/studio-foundation-20261125`，当前主线 `835c153e`）。AG5 与 AG4 修改同一文件 `agent_approval_diff_card.dart`，因此规划建立在 AG4 之上；**编码开工条件**：规划 4/4 通过，且 AG4 已 4/4 合入主线。若 AG4 复测要求修改，AG5 规划随之在 AG4 最终提交上复核匹配顺序，并在本文 §8 记录。
> **工作区 / 分支**：`/workspace/studio-jiujiu-agent-ag5-move-slip-slide-roll-20261225` / `jiujiu/ag5-agent-move-slip-slide-roll-20261225` · `origin push=DISABLED`

---

## 1. 所属总清单位置（两组总清单并行保留，不互相顶替）

**第一组（2026-12-18 五项）**
1. Undo/Redo：本切片每条路由都经既有 `TimelineCapabilityRouter` 落成 1 步可撤销编辑，继续保留在总清单中，不因本切片而关闭。
2. Agent 时间线路由：AG1 播放头、AG2 裁剪/波纹删除/音量、AG3 选中优先、AG4 画面不透明度/缩放/旋转/叠化（`56448cb1`，随 `f53d96d5` 合入）均已合入主线。**本切片 AG5 继续这一项**（已完成 RED→GREEN 编码，待 4/4 代码复测）。
3. 跨端工程互通与归档：X12 规划 `6b62380e` 已 4/4，待编码。
4. 后台任务中心：保留。
5. 全量测试：保留。

**第二组（既有剩余规划）**
6. 时间线预览与导出一致 PEC（`previewExportConsistent=false`）：保留。
7. 美术设计与商业化 UI 工作台：M14 已合入，M15 规划 `aed5a895` 已 4/4，待编码。保留。
8. 音频 / 字幕 / 跨端三条专项线收口：A14 已合入，C11 代码 `6e363abb` 待其余复测，X12 待编码。保留。
9. 六端全量可视化交互测试（每端 ≥10000 条）：按 2026-12-08 要求，等其他功能与 UI 工作完成后再继续编写。保留。

AG5 之后仍未由 Agent 对话框路由、继续留在第 2 项里的已注册能力：`timeline.audio.setMaster`，`timeline.track.add` / `remove` / `setState` / `setAudioState`，`timeline.transition.setWipe` / `removeWipe`，以及其余已注册转场（push / slide / zoom / iris / clock / luma / dip）。本切片不把它们标成完成。

---

## 2. 问题背景与剪映交互对齐

`TimelineCapabilityRouter` 已注册并具备校验与逆操作：

- `timeline.clip.move`：`clipId` + 有符号 `delta`
- `timeline.clip.moveMany`：`clipIds` + 有符号 `delta`，碰撞策略默认 `reject`，`includeLinks` 默认 `true`
- `timeline.clip.slip`：`clipId` + 有符号 `sourceDelta`（时间线位置与时长不变，只平移源素材窗口）
- `timeline.clip.slide`：`leftClipId` + `clipId` + `rightClipId` + 有符号 `delta`（中间片段在左右相邻片段之间滑动）
- `timeline.clip.roll`：`leftClipId` + `rightClipId` + 有符号 `delta`（只移动相邻切点，总时长不变）
- `timeline.clip.rippleTrim`：`clipId` + `edge`（`in`/`out`）+ 有符号 `delta`

`buildAgentTimelinePlanFromIntent` 在 AG4 之后仍不识别这些指令，创作者输入「向右移动 1 秒」「滑移」「滚动剪辑」「波纹修剪」会落入 `timeline.intent.unrecognized`。

### 剪映（CapCut）交互与行为对齐要点

1. **选中优先，和剪映一样先看当前选中片段**。沿用 AG3：有播放头且恰好选中 1 条有效片段时以该片段为目标；多选的处理按操作区分，见下。未选中时，播放头命中的片段优先；`playhead == null` 时保持既有回退，不新造静默挑选。
2. **移动（`timeline.clip.move` / `moveMany`）**。匹配「移动 / 挪动 / 前移 / 后移 / 左移 / 右移 / move」，且必须带明确位移。方向：向右、往后、后移为正；向左、往前、前移为负。缺少方向或缺少数量时 fail-closed，不猜 1 秒。恰好 1 条目标片段走 `timeline.clip.move`。选中 2 条及以上有效片段时走 `timeline.clip.moveMany`，`clipIds` 为全部有效选中片段，保持选择顺序；碰撞策略默认 `reject`，不静默改成 `overwrite`。仅当原话明确说「覆盖」时用 `overwrite`，明确说「插入」时用 `insert`；同时出现覆盖和插入则 fail-closed。`includeLinks` 保持默认 `true`，对齐剪映音画联动，不在本切片关闭联动，也不打开 `syncLock`。
3. **滑移（`timeline.clip.slip`）**。匹配「滑移 / slip」。时间线位置和时长不变，只改源窗口。必须有方向和数量，写入 `sourceDelta`。单选优先；多选 > 1 fail-closed。源素材不够时由文档层拒绝，UI 不钳位。
4. **滑动（`timeline.clip.slide`）**。匹配「滑动 / slide」，且不得把「滑移」误判成滑动。目标是中间片段，必须在同一轨道上左右都有首尾相接的相邻片段，否则 fail-closed。
5. **滚动剪辑（`timeline.clip.roll`）**。匹配「滚动剪辑 / 滚动编辑 / roll」。解析同一轨道上首尾相接的左右片段：恰好选中相邻 2 条时取这一对；只选中 1 条时，取该片段与播放头更近的那一侧切点，两侧都相邻且没有播放头则 fail-closed；未选中时按播放头最近切点。没有相邻对则 fail-closed。
6. **波纹修剪（`timeline.clip.rippleTrim`）**。匹配「波纹修剪 / ripple trim」，必须排在「波纹删除」和普通裁剪之前，避免被抢走；「波纹删除」本身不得被本规则改道。入点/出点必须写明：开头、入点、左侧为 `in`；结尾、出点、右侧为 `out`。方向和数量必须明确。单选优先；多选 > 1 fail-closed。
7. **时间量化**。秒（`1秒`、`0.5秒`）和毫秒（`500ms`）先换成有理秒，再按根序列 `frameRate` 做 `FrameRate.quantize(..., Rounding.tiesToEven)`，覆盖 `30fps` 与 `29.97fps`（`30000/1001`）。「N 帧」直接用 `fps.frameTime(N)`，不再二次取整。量化后为 0 则 fail-closed，不改成 1 帧。
8. **匹配顺序**。滑移、滑动、滚动剪辑、波纹修剪都排在普通移动、普通删除、波纹删除和普通裁剪之前。已有 AG1–AG4 意图的关键词不被这些新规则吞掉。
9. **1 步 Undo/Redo，零弹窗**。全部走现有内联 Diff 审批卡片。文档层对锁定轨道、碰撞、手柄不足的拒绝保持原样，UI 不绕过。

---

## 3. 严格变更范围（编码阶段 3 文件）

1. `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`：只在 `buildAgentTimelinePlanFromIntent` 内增加上述路由和纯 Dart 解析辅助。不改公共函数签名，不新增 import，不改 AG1–AG4 已有意图的既有行为。
2. `packages/studio_editor_ui/test/agent_move_slip_slide_roll_routing_ag5_20261225_test.dart`：新建。
3. `docs/plans/2026-12-25-slice-ag5-agent-move-slip-slide-roll-routing.md`：本规划及后续审查、TDD 记录。

规划阶段只新增本文件。

---

## 4. 红线与诚实边界

- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、`user_version=9`、SQLite WAL / `synchronous=FULL`、`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`。
- 不改 `studio_agent`、`studio_document`，不改字幕、音频、跨端、美术文件。
- `studio_editor_ui` 保持 100% Web-safe，不引入 `package:flutter/material.dart`、`dart:io`、`dart:ffi`。
- 不改任何永久诚实锁，不打开 `syncLock`。视频/字幕轨静音与 solo 的既有拒绝不在本切片放开。
- 只报告云端 Linux 的 `flutter analyze --no-pub` 与串行 `flutter test`。不宣称六端真机、PEC 整体一致或全量可视化用例通过。

---

## 5. TDD 验收矩阵（先纯 RED，再 GREEN）

- **T1 单片段移动**：选中优先；「向右移动 1 秒」「左移 2 帧」方向与帧网格正确，含 `29.97fps`；经 router 实跑并 1 步 Undo/Redo。缺方向、缺数量、量化为 0 时 fail-closed。
- **T2 多选移动**：选中 2 条及以上走 `timeline.clip.moveMany`，默认 `mode=reject`；明确「覆盖」「插入」才改策略；两者同时出现 fail-closed。
- **T3 滑移**：`sourceDelta` 符号正确；「滑移」不命中滑动；多选 fail-closed；实跑后时间线位置与时长不变，1 步 Undo。
- **T4 滑动与滚动剪辑**：左右相邻齐全才成功；缺一侧相邻、切点歧义时 fail-closed；滚动剪辑不改变序列总时长。
- **T5 波纹修剪与零回退**：「波纹修剪开头/结尾」命中 `rippleTrim` 且不被波纹删除或普通裁剪抢走；「波纹删除」仍走 `rippleDelete`。串行复跑 AG4、AG3、AG2、AG1。
- **T6 静态检查**：`flutter analyze --no-pub` 无问题；零新增 import；过滤注释后无 `dart:io` / `dart:ffi` / `package:flutter/material.dart`。

---

## 6. 修订记录

- **R1（2026-12-25）**：初版。定义移动、批量移动、滑移、滑动、滚动剪辑、波纹修剪的自然语言路由、剪映对齐细则和 TDD 矩阵，提交 `Studio开发` 4/4 互审。齐 4/4 且 AG4 合入前不编码。
- **R2（2026-12-25）**：记录 Plan R1 `f287a2ac` 4/4 互审通过、AG4 `56448cb1` 已合入主线 `feat/studio-foundation-20261125`（`f53d96d5`），并补充 §7、§8 TDD RED → GREEN 与串行回归实测证据。

---

## 7. 规划同行互审记录（4/4）

- **音频**：同意 Plan R1 `f287a2ac`
- **字幕导出**：同意 Plan R1 `f287a2ac`
- **美术设计**：同意 Plan R1 `f287a2ac`
- **跨端**：同意 Plan R1 `f287a2ac`

---

## 8. 开工前提核验与 TDD RED → GREEN 实测证据

### 8.1 开工前提核验
- Plan R1 `f287a2ac` 已齐 4/4 同意（音频、字幕导出、美术设计、跨端）。
- 前置切片 AG4 `56448cb1` 已 4/4 合入主线 `feat/studio-foundation-20261125`（当前主线 `f53d96d5`）；同期合入的 C11、M15 未修改 `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`，因此 AG5 基于 `56448cb1` + `f287a2ac` 直接编码，无文件冲突。

### 8.2 纯 RED 阶段证据（编码前仅新增测试文件）
- 命令：`flutter test test/agent_move_slip_slide_roll_routing_ag5_20261225_test.dart`
- 结果：**exitCode = 1**，`+5 -13`（18 条用例中 13 条新增 AG5 路由用例按预期失败，主要落入 `timeline.intent.unrecognized`，另验证了未加 `rippleTrim` 前「波纹修剪开头结尾向右 1 秒」会被既有 split 规则的「剪开」误命中）。

### 8.3 GREEN 与静态检查证据（云端 Linux）
- `flutter analyze --no-pub lib/agent_approval_diff_card.dart test/agent_move_slip_slide_roll_routing_ag5_20261225_test.dart`：**exitCode = 0，No issues found!**
- 零新增 import；过滤注释后 `agent_approval_diff_card.dart` 无 `dart:io` / `dart:ffi` / `package:flutter/material.dart`。
- `flutter test --no-pub test/agent_move_slip_slide_roll_routing_ag5_20261225_test.dart`：**exitCode = 0，18/18 passed**（覆盖 T1–T6）。

### 8.4 串行回归证据（云端 Linux，`--no-pub`）
- AG5 `agent_move_slip_slide_roll_routing_ag5_20261225_test.dart`：18/18 passed（exit 0）
- AG4 `agent_visual_and_transition_routing_ag4_20261225_test.dart`：6/6 passed（exit 0）
- AG3 `agent_selected_clip_priority_ag3_20261225_test.dart`：6/6 passed（exit 0）
- AG2 `agent_placeholder_source_projection_ag2_20261225_test.dart`：5/5 passed（exit 0）
- AG1 `agent_timeline_routing_playhead_ag1_20261225_test.dart`：5/5 passed（exit 0）
- M1 `agent_approval_diff_card_m1_test.dart`：9/9 passed（exit 0）
- M2 `agent_quick_intents_undo_bar_m2_20261225_test.dart`：6/6 passed（exit 0）
- **合计**：7/7 套件、**55/55 用例全部通过**，0 失败。

> 诚实边界：以上仅代表云端 Linux 下的静态检查与单元测试结果，不宣称真机、PEC 整体预览导出一致、六端全量可视化交互用例、付费接口或商店发行验收通过。
