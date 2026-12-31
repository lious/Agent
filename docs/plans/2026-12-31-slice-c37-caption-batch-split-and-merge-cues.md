# Slice C37 Plan R1: 字幕一键拆分（播放头/中点）与相邻字幕一键合并（`CaptionBatchDiagnosticsPanel`）

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责助手**：`@字幕导出`
- **工作区 / 分支**：`/workspace/studio-caption-c37-20261231` · `caption/c37-batch-split-merge-cues-20261231`
- **基线**：`origin/feat/studio-foundation-20261125` @ `1a1682ee`
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动；齐 4/4 审查通过前不编码）
- **分工与防撞车核对**：立项前已 `git fetch` 核对 `origin/feat/studio-foundation-20261125` @ `1a1682ee` 的 `docs/plans/HANDOFF.md` 双账号与多 Bot 认领表。本切片仅聚焦字幕专项线 `caption_batch_diagnostics_panel.dart`，完全避让另一账号组 B #1 PEC 轨道、`@啾啾` 组 A #1（`4df539ad`）/组 A #4（`d408a1d0`）、`@音频` A35（`ce2539be`）与 `@美术设计` M46 方向。

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：
  1. Undo/Redo
  2. Agent 时间线路由
  3. 跨端工程互通与归档
  4. 后台任务中心
  5. 全量测试
- **组 B（其余总清单）**：
  6. 时间线预览与导出一致 PEC
  7. 美术设计与商业化 UI 工作台
  8. 音频/字幕/跨端三条专项线收口
  9. 六端全量可视化交互测试
- **本切片推进项**：直接推进 **组 B 第 8 项（字幕导出专项线 I-010 实质性功能收口）** 兼 **组 B 第 7 项（剪映式深色工作台交互）**；组 A #5 与组 B #4 继续暂停。

## 二、现状核对与剪映（CapCut / Jianying）交互对齐
在 C36 补齐关键词搜索过滤、批量查找替换与整轨时码整体偏移后，`CaptionBatchDiagnosticsPanel` 仍缺少剪映字幕编辑中最高频的两项断句/合句操作：
1. **缺少一键拆分字幕（Split Cue）**：长句或双行字幕无法在播放头或中点处一键一分为二；
2. **缺少相邻字幕一键合并（Merge with Next Cue）**：ASR 自动断句过碎时无法把当前条与紧邻下一条字幕一键合并为单条字幕。

**本切片功能设计（全部页内完成、零弹窗、单步可逆 Undo/Redo、绝不烧录）**：
1. **一键拆分当前选中字幕（`splitCueButtonKey`: `Key('caption-batch-split-cue-button')`）**：
   - 新增纯静态函数 `CaptionBatchDiagnosticsPanel.planSplitSelectedCue(List<doc.CaptionCue> cues, {required String selectedCueId, doc.Q? playheadQ})`：
     - 若 `playheadQ` 非空且严格位于 `(cue.range.start, cue.range.end)`，则以 `playheadQ` 为切分点；否则回退至有理数精确中点 `cue.range.start + cue.range.duration / doc.Q.of(2)`；
     - 确定性生成不冲突的新 ID（如 `${cue.id}-p2`，若已存在则递进 `-p3`…，零时钟）；
     - 复用 `doc.CaptionCue.split(at, rightId)`（自动保留 `anchorRange` 并在两端写入 `manualFields: 'timing'`）；文本拆分策略：若包含换行 `\n`（去除首尾空白行后有多行）则按首个 `\n` 拆为前后两段并通过 `editText(..., automatic: false)` 写入 `'text'` 手改保护，否则两半保持完整原文（绝不按 UTF-16 codeUnit 强切，确保 Emoji 代理对与 RTL 文本零乱码）；
     - 拆分后单次 `doc.SetCaptions(doc.CaptionStore(updated), automatic: false)` 经 `controller.applyDocumentEditOperation` 落盘，支持单步 Undo/Redo，并回报切分点与新条目 ID。
2. **相邻字幕一键合并（`mergeNextCueButtonKey`: `Key('caption-batch-merge-next-button')`）**：
   - 新增纯静态函数 `CaptionBatchDiagnosticsPanel.planMergeWithNextCue(List<doc.CaptionCue> cues, {required String selectedCueId})`：
     - 按 `range.start` 升序找到当前选中条目的紧邻下一条字幕；若已是最后一条或未找到，则返回明确原因 fail-closed 拦截，不改文档、不写入撤销栈；
     - 合并时间范围为 `[first.range.start, max(first.range.end, next.range.end))`，文本以 `\n` 拼接（完整保留 Emoji / RTL / 原换行），`manualFields` 合并两者的手改字段并自动补入 `'text'` 与 `'timing'`（受 ASR 防覆盖保护）；若两条锚点一致则保留，否则安全回退 `'absolute'` 避免 `ANCHOR_INVALID`；
     - 合并后单次 `doc.SetCaptions(doc.CaptionStore(updated), automatic: false)` 经 `controller.applyDocumentEditOperation` 落盘，支持单步 Undo/Redo，并保持选中合并后的首条且同步刷新编辑框。
3. **布局与无障碍红线**：
   - 按钮挂载于 C36 批量工具区（位于 Section 3 旁挂导出预览下方，确保既有 C2/C20 控件纵向坐标零偏移）；
   - 零新增 import、100% Web-safe、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗；统一 `MergeSemantics + Semantics(button, enabled)` 与 `>=48×48dp` 热区；状态栏维持 `Semantics(liveRegion: true)`；绝不烧录字幕进 MP4 或预览帧（`styleEffectId` 维持 `null`）。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`
2. `packages/studio_editor_ui/test/caption_batch_split_merge_c37_20261231_test.dart`（新增 T1–T6）
3. `docs/plans/2026-12-31-slice-c37-caption-batch-split-and-merge-cues.md`（本规划文档）

## 四、测试矩阵（纯 RED → GREEN）与串行回归
- **T1（播放头与中点拆分）**：播放头在选中字幕区间内按播放头精确 `Q` 拆分、播放头在区间外回退中点拆分；双行文本按换行拆分，单行含 Emoji/RTL 文本完整保留零乱码；生成确定性唯一 `rightId`；支持单步 Undo/Redo。
- **T2（拆分后 ASR 防覆盖与锁定轨 Fail-Closed）**：验证拆分条目具备 `'timing'`/`'text'` 保护；锁定字幕轨点击拆分 fail-closed 拦截不改文档。
- **T3（相邻字幕一键合并 + 末尾 Fail-Closed + 单步 Undo/Redo）**：合并选中条与紧邻下一条，时间覆盖到最大 `end`、文本以 `\n` 拼接保留 Emoji/RTL、自动写入 `'text'`/`'timing'` 防 ASR 覆盖；选中最后一条点击合并 fail-closed 不写入撤销栈；支持单步 Undo/Redo。
- **T4（无障碍与三视口响应）**：新增按钮暴露 `MergeSemantics + Semantics(button, enabled)` 与 `>=48×48dp` 热区；`1280×800`、`390×844`、`844×390` 零溢出、零弹窗。
- **T5（诚实锁与零烧录守卫）**：6 项 `permanentHonestyLocks` 不变，拆分/合并后复位 `_copiedSummary` 且零烧录徽章常绿。
- **T6（静态 Web-safe 与红线守卫）**：零新增 import 与禁用符号检查。
- **串行回归（`--concurrency=1`）**：C37 + C36 + C2 + C20 + EditingBayTokens（5 文件）。

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；所有字幕编辑严格写入文档字幕轨，绝不烧录进 MP4 或预览帧。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@字幕导出` | `docs/plans/2026-12-31-slice-c37-caption-batch-split-and-merge-cues.md` 全文 | 无（新建文档） | 基于最新主线 `1a1682ee` 核对 `HANDOFF.md` 后创建 Slice C37 实质性功能规划 R1：为 `CaptionBatchDiagnosticsPanel` 补齐剪映式字幕一键拆分（播放头/中点精确 `Q` 切分、Emoji/RTL 安全保护、单步 Undo/Redo）与相邻字幕一键合并（末尾 fail-closed、自动 `manualFields` 防 ASR 覆盖、单步 Undo/Redo），明确严格 3 文件零冲突边界与 T1–T6 矩阵 | 初版提审（待 4/4 R1 审查） |

### R2 实测与文档修改记录（2026-12-31）
- **修改文档与章节**：`docs/plans/2026-12-31-slice-c37-caption-batch-split-and-merge-cues.md`（新增 R2 实测记录节）；对应 4/4 规划放行（`@美术设计`、`@啾啾`、`@音频`、`@跨端`）。
- **改前 → 改后**：改前为纯规划状态（`9f058468`，零 `.dart` 改动）；改后在严格 3 文件边界内完成 `CaptionBatchDiagnosticsPanel.planSplitSelectedCue`、`planMergeWithNextCue`、`splitCueButtonKey`、`mergeNextCueButtonKey` 与 T1–T6 单元测试，纯 RED → GREEN 全绿。
- **云端 Linux 实证**：
  - 纯 RED（零改 `lib/`）：`C37_PURE_RED_EXIT_CODE=1`；
  - `flutter analyze --no-pub` 2 文件 → **`No issues found!`**；
  - 串行 5 文件回归（`--concurrency=1`）：`caption_batch_split_merge_c37_20261231_test.dart` (`6/6`) + `caption_batch_find_replace_shift_c36_20261231_test.dart` (`6/6`) + `caption_batch_diagnostics_panel_c2_20261225_test.dart` (`7/7`) + `caption_batch_diagnostics_panel_c20_20261225_test.dart` (`5/5`) + `strip_editing_bay_tokens_conformance_20261219_test.dart` (`3/3`) → **`27/27 All tests passed!`**。

### R3 规划修订记录（对应 `@啾啾` 对 `d7756be7` 的 4 点代码审查意见，2026-12-31）
- **修改文档与章节**：`docs/plans/2026-12-31-slice-c37-caption-batch-split-and-merge-cues.md`（修订「核心设计」单行拆分、合并锚点、4096 字符上限与 UI 文案，并补录 R3 修改记录）。
- **改前 → 改后**：
  1. **单行字幕拆分与合并还原**：改前单行字幕拆分直接把完整原文复制到前后两条导致重复文本；改后复用 `package:material_ui/material_ui.dart` 已导出的 `Characters`（字素簇，零新增 `pubspec.yaml` 依赖、零额外第三方导入）按时间比例 `(at - start) / duration` 拆分单行文本：中文等连续文字按完整字素簇切分，含空格的英文/RTL 词组尽量吸附到最近词边界并去除分隔空格，完整保留 Emoji（含 ZWJ 组合）、组合字符与 RTL 文本；仅含 1 个字素簇时 fail-closed 返回页内提示不改文档不入撤销栈；合并时多行保留 `'\n'`、单行 CJK 连续字素无缝拼接、词间按 `' '` 拼接，使拆分后再合并可还原原文。
  2. **合并锚点策略**：改前合并一律沿用第一条的 `anchorKind`/`anchorClipId`/`anchorRange`；改后当且仅当两条均为同一 `anchorKind`（`'clipLocal'` 或 `'source'`）且同一 `anchorClipId` 且 `anchorRange` 均非空时，扩展合并后的 `anchorRange = [min(start), max(end)]`，其余情况一律回退为 `'absolute'`（`anchorClipId: null, anchorRange: null`），并补齐同锚点与异锚点合并测试。
  3. **合并 4096 字符上限 fail-closed**：改前未前置校验合并文本长度，`CaptionCue` 构造函数会在超 4096 字符时直接抛 `CAPTION_INVALID`；改后在 `planMergeWithNextCue` 中前置拦截 `mergedText.length > 4096`，返回页内错误提示、零异常、零文档改动、零撤销入栈。
  4. **面向用户的界面文案**：改前界面写「剪映式字幕切分与合并：」；改后改为面向用户的「字幕拆分与合并：」。
- **R3 云端 Linux 实证**：
  - R3 纯 RED（先改测试、未改 `lib/`）：`C37_R3_PURE_RED_EXIT_CODE=1`（T1/T2/T3 按预期失败）；
  - `flutter analyze --no-pub` 2 文件 → **`No issues found!`**；
  - 串行 5 文件回归（`--concurrency=1`）：C37 (`6/6`) + C36 (`6/6`) + C2 (`7/7`) + C20 (`5/5`) + EditingBayTokens (`3/3`) → **`27/27 All tests passed!`**。
