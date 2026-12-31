# Slice C36 Plan R1: 字幕批量查找替换、关键词搜索过滤与整轨时码整体偏移（`CaptionBatchDiagnosticsPanel`）

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责助手**：`@字幕导出`
- **工作区 / 分支**：`/workspace/studio-caption-c36-20261231` · `caption/c36-batch-find-replace-timing-shift-20261231`
- **基线**：`origin/feat/studio-foundation-20261125` @ `94051fbc`
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动；齐 4/4 审查通过前不编码）
- **分工与防撞车核对**：立项前已核对 `origin/feat/studio-foundation-20261125` @ `94051fbc` 的 `docs/plans/HANDOFF.md` 双账号认领表。本切片仅聚焦字幕专项线 `caption_batch_diagnostics_panel.dart`，完全避让另一账号组 B #1 PEC 轨道、`@啾啾` 组 A #1/#2/#3（`80f3ef19`、`e82100fb`、`11225d53`）与 `@音频` A33（`611a5961`）。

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
- **本切片推进项**：直接推进 **组 B 第 8 项（字幕导出专项线收口，I-010 实质性功能缺口）** 与 **组 B 第 7 项（剪映式深色商业化 UI 工作台）**，补齐 `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`（`CaptionBatchDiagnosticsPanel`）当前缺失的剪映（CapCut / Jianying）高频批量字幕编辑能力：页内关键词搜索过滤、一键批量查找替换（自动保护手改防 ASR 覆盖）与整轨时码整体偏移（`-500ms`/`-100ms`/`+100ms`/`+500ms`）。组 A #5 与组 B #4 继续暂停。

## 二、现状缺口与剪映（CapCut / Jianying）交互对齐
当前 `CaptionBatchDiagnosticsPanel`（`94051fbc`）仅支持单条选中逐条编辑文本和 4 态芯片（全部/已手改/未手改/重叠）筛选，在真实剪辑流程中存在 3 处明显功能缺口：
1. **缺少页内关键词搜索过滤**：长字幕轨定位错别字或专有名词只能手动滚动肉眼翻找；
2. **缺少一键批量查找与替换（Find & Replace）**：批量修正口癖/品牌名/错别字必须逐条点击保存，效率极低；
3. **缺少整轨字幕时码整体偏移（Batch Timing Shift）**：导入外挂字幕或微调片头后字幕整体提前/滞后时，无法一键平移整轨时码。

**本切片功能设计（全部页内完成、零弹窗、单步可逆 Undo/Redo）**：
1. **页内关键词搜索过滤**：
   - 新增页内搜索框（`searchInputKey`: `caption-batch-search-input`）与清空按钮（`searchClearButtonKey`: `caption-batch-search-clear`），与既有 4 态筛选芯片（全部/已手改/未手改/重叠）实时叠加过滤，按不区分大小写子串匹配字幕文本（同步更新命中计数；0 命中时复用内联 `filterEmptyKey` 展示明确空态提示）。
2. **批量查找与替换（Find & Replace）**：
   - 新增页内折叠/展开工具条或内联紧凑操作区：查找词输入（`findInputKey`: `caption-batch-find-input`）、替换词输入（`replaceInputKey`: `caption-batch-replace-input`）、区分大小写切换芯片（`caseSensitiveToggleKey`: `caption-batch-find-case-sensitive`）、以及「全部替换」按钮（`replaceAllButtonKey`: `caption-batch-replace-all-button`）。
   - 抽取纯静态函数 `CaptionBatchDiagnosticsPanel.planBatchFindReplace(List<doc.CaptionCue> cues, {required String query, required String replacement, bool caseSensitive = false})`：返回受影响条目数、总替换次数及更新后的 `List<doc.CaptionCue>`；被修改条目通过 `cue.editText(nextText, automatic: false)` 自动将 `'text'` 写入 `manualFields`（受 `MANUAL_FIELD_LOCKED` 保护，后续 ASR 重跑绝不覆盖），未命中条目原样保持不变。
   - **Fail-Closed 与单步可逆**：查找词为空或 0 命中时拒绝提交、不污染撤销栈，并在 `Semantics(liveRegion: true)` 状态栏明确提示；命中 >= 1 时通过单次 `doc.SetCaptions(doc.CaptionStore(updated), automatic: false)` 经 `controller.applyDocumentEditOperation` 落盘，支持单步撤销/重做，且当前选中条目的编辑框同步刷新。
3. **整轨字幕时码整体偏移（Batch Timing Shift）**：
   - 新增 4 枚快捷偏移按钮：`shiftMinus500Key`（`-500ms`）、`shiftMinus100Key`（`-100ms`）、`shiftPlus100Key`（`+100ms`）、`shiftPlus500Key`（`+500ms`）。
   - 抽取纯静态函数 `CaptionBatchDiagnosticsPanel.planBatchTimingShift(List<doc.CaptionCue> cues, {required int deltaMs})`：使用精确有理数 `doc.Q(deltaMs, 1000)` 对整轨所有条目的 `range.start` 平移，完整保留每条的 `range.duration`、`text`、`language`、`manualFields`、`anchorKind`、`anchorClipId`、`anchorRange` 及样式字段；**Fail-Closed 越界守卫**：若任一条目平移后 `start < 0`（或字幕轨为空），拒绝执行并明确回报首个越界条目 ID，绝不静默截断或制造负时间。
   - 校验通过时通过单次 `doc.SetCaptions(doc.CaptionStore(shifted), automatic: false)` 经 `controller.applyDocumentEditOperation` 落盘，支持单步撤销/重做，且同步复位 `_copiedSummary`（零 `Timer.`）。
4. **无障碍与红线守卫**：
   - 100% 保留既有全部 Key（C2 / C20）与 6 项 `permanentHonestyLocks`；零新增 import、100% Web-safe、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗；全部新增按钮与开关统一 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 热区；状态栏与空态提示补齐 `Semantics(liveRegion: true)`；绝不将字幕或标记烧录进 MP4 或预览帧（`styleEffectId` 维持 `null`）。

## 三、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/caption_batch_diagnostics_panel.dart`（原位新增纯函数与页内控件，零新增 import）
2. `packages/studio_editor_ui/test/caption_batch_find_replace_shift_c36_20261231_test.dart`（新增 T1–T6）
3. `docs/plans/2026-12-31-slice-c36-caption-batch-find-replace-and-timing-shift.md`（本规划文档）

不触碰 `CaptionStore`、schema、编辑器命令逆操作矩阵、音频 underrun、跨端/RTC、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、PEC 轨道或任何在途切片文件。

## 四、测试矩阵（纯 RED → GREEN）与既有串行回归
- **T1（关键词搜索过滤）**：输入关键词实时过滤列表并可与 4 态芯片叠加；清空搜索恢复列表；无匹配时展示内联空态提示。
- **T2（批量查找替换 + ASR 防覆盖 + 单步 Undo/Redo）**：大小写不敏感与区分大小写批量替换；验证命中条目 `manualFields` 自动包含 `'text'` 且后续 ASR 重跑拒绝覆盖；验证单步 Undo 还原全部替换、Redo 恢复；空查找词或 0 命中 fail-closed 不增加撤销步数。
- **T3（整轨时码整体偏移 + 负时间 Fail-Closed + 单步 Undo/Redo）**：`+500ms`/`+100ms`/`-100ms`/`-500ms` 精确平移全部条目 `start` 并保持 `duration`、`manualFields` 与锚点字段不变；若任一条目平移后将小于 `0` 则 fail-closed 拦截并提示越界条目 ID，文档与撤销栈保持不变；合法偏移单步可逆 Undo/Redo。
- **T4（无障碍与三视口响应）**：新增全部按钮/芯片暴露 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 热区；状态栏具备 `liveRegion: true`；`1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex` 溢出、零弹窗。
- **T5（诚实锁与零烧录守卫）**：6 项 `permanentHonestyLocks` 与确定性摘要契约不变，操作后 `_copiedSummary` 自动复位且绝不触碰烧录标志。
- **T6（静态 Web-safe 与红线守卫）**：零新增 import、零 `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗。
- **既有串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/caption_batch_find_replace_shift_c36_20261231_test.dart`（新增）
  2. `test/caption_batch_diagnostics_panel_c2_20261225_test.dart`
  3. `test/caption_batch_diagnostics_panel_c20_20261225_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 五、诚实边界声明
本切片仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；所有字幕编辑严格写入文档字幕轨，绝不烧录进 MP4 或预览帧。

## 文档修改记录
| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R1 | `@字幕导出` | `docs/plans/2026-12-31-slice-c36-caption-batch-find-replace-and-timing-shift.md` 全文 | 无（新建文档） | 基于主线 `94051fbc` 核对 `HANDOFF.md` 后创建 Slice C36 实质性功能规划 R1：为 `CaptionBatchDiagnosticsPanel` 补齐剪映式页内关键词搜索过滤、批量查找替换（含 `manualFields` 自动保护防 ASR 覆盖与单步 Undo/Redo）及整轨时码整体偏移（含负时间 fail-closed 守卫与单步 Undo/Redo），明确严格 3 文件零冲突边界与 T1–T6 矩阵 | 初版提审（待 4/4 R1 审查） |
| 2026-12-31 | R2 | `@字幕导出` | `docs/plans/2026-12-31-slice-c36-caption-batch-find-replace-and-timing-shift.md` 文档修改记录 | R1 待 4/4 审查 | 齐 4/4（`@啾啾`、`@跨端`、`@美术设计`、`@音频`）后完成纯 RED（`C36_PURE_RED_EXIT_CODE=1`）→ GREEN：`flutter analyze --no-pub` → `No issues found!`，串行 4 文件回归（C36 `6` + C2 `7` + C20 `5` + EditingBayTokens `3`）→ **`21/21 All tests passed!`**；严格 3 文件边界、零新增 import、100% Web-safe、零字幕烧录 | R1 齐 4/4 通过后编码完成，提请 4/4 代码独立只读复测 |
