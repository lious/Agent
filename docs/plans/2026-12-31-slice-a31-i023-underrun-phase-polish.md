# Slice A31 Plan R1: AudioI023UnderrunPhaseStrip 剪映式深色无障碍与生命周期阶段欠载诊断打磨

- **日期**：2026-12-31
- **负责助手**：`@音频`
- **独立工作区 / 分支**：`/workspace/studio-audio-a31-i023-underrun-phase-polish-20261231` · `audio/a31-i023-underrun-phase-polish-20261231`
- **基线**：`origin/feat/studio-foundation-20261125`（共享基线 **`27575941`**）
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动；齐 4/4 只读审查通过前不编码）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：1. Undo/Redo、2. Agent 时间线路由、3. 跨端工程互通与归档、4. 后台任务中心、5. 全量测试。
- **组 B（其余总清单）**：1. 时间线预览与导出一致 PEC、2. 美术设计与商业化 UI 工作台、3. 音频 / 字幕 / 跨端三条专项线收口、4. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）。
- **本切片推进项**：直接推进 **组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 B 第 3 项（音频专项线收口 — I-023 PulseAudio 生命周期阶段欠载分类诊断）**，服务已直挂桌面/移动端主壳（`professional_workbench_panels.dart:391` → `AudioDiagnosticsDock` → `AudioI023UnderrunPhaseStrip`）的真实工作台子条。

## 二、方案对比与选型
- **方案 A（采用）**：在 `packages/studio_editor_ui/lib/audio_i023_underrun_phase_strip.dart` 原位完成剪映式深色抗锯齿承载（`Material(clipBehavior: Clip.antiAlias)` 包裹保留 `EditingBayTokens.canvas` 装饰容器）、无障碍实时播报（`Semantics(liveRegion: true)`）、按钮/芯片统一语义（`MergeSemantics + Semantics(button, enabled, selected)`）、静态公开全部既有 Key 及新增 `stripKey` / `honestyBannerKey` / `errorCardKey`、追加可选 `onSummaryCopied` 回调及 `>=48×48dp` 触控热区打磨，**零新增 import**、100% Web-safe、完全只读且不触碰 `syncLock` / `SetAudioTrackState` / `pa_mainloop_prepare(loop, 2000)/poll/dispatch` / `LimiterExportAdmission`。
- **方案 B（否决）**：新建平行阶段诊断条或抽离跨条公共控件。会扩大文件变更面并增加跨线冲突风险，故不采纳。

## 三、剪映（CapCut / Jianying）交互逻辑对齐明细
1. **既有接口与 Key 100% 兼容并静态公开**：保留既有构造签名（仅追加可选 `VoidCallback? onSummaryCopied`）与全部 7 枚既有 Key 并静态公开：`copySummaryButtonKey`（`a21-i023-phase-copy-summary`）、`copiedBadgeKey`（`a21-i023-phase-copied-badge`）、`statusBadgeKey`（`a21-i023-phase-status-badge`）、`filterAllKey`（`a21-i023-phase-filter-all`）、`filterIssuesKey`（`a21-i023-phase-filter-issues`）、`filterCleanKey`（`a21-i023-phase-filter-clean`）、`filterEmptyKey`（`a21-i023-phase-filter-empty`），新增公开 `stripKey`（`audio_i023_underrun_phase_strip`）、`honestyBannerKey`（`a21-i023-phase-honesty-banner`）与 `errorCardKey`（`a21-i023-phase-error-card`）。
2. **剪映深色抗锯齿内联承载**：外层升级为 `Material(clipBehavior: Clip.antiAlias)` 包裹保留 `EditingBayTokens.canvas` 装饰容器，全部配色严格走 `EditingBayTokens` 令牌，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
3. **无障碍实时播报（`Semantics(liveRegion: true)`）**：为 `statusBadgeKey`、`honestyBannerKey`、`copiedBadgeKey`、`errorCardKey`、`filterEmptyKey` 5 处状态/告警区补齐 `Semantics(liveRegion: true)`。
4. **统一按钮与筛选芯片语义及热区**：3 枚阶段筛选芯片（`filterAllKey`、`filterIssuesKey`、`filterCleanKey`）与 `copySummaryButtonKey` 统一 `MergeSemantics + Semantics(button: true, enabled: true, selected: ...)` 与 `>=48×48dp`（`EditingBayTokens.minTouch`）触控热区。
5. **5 项永久诚实锁与零时钟确定性摘要**：原样保留 5 项 `permanentHonestyLocks`（`clockSource=pulse-service-noninterpolated`、`physicalPresentationVerified=false`、`i023Closed=false`、`verifiedOnLinuxNullSinkOnly=true`、`singleRunPassIsSufficient=false`）及 `buildDeterministicPhaseSummary`；复制摘要触发 `Clipboard.setData` + `onSummaryCopied?.call()`，并在切换筛选或 `didUpdateWidget` 输入变化时无 `Timer.` 自动复位 `_copiedSummary = false`。

## 四、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/audio_i023_underrun_phase_strip.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/audio_i023_underrun_phase_strip_a31_20261231_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-31-slice-a31-i023-underrun-phase-polish.md`（本规划文档）

与已合入主线 `27575941` 及在途切片（M41 / C33 / 啾啾新规划）**零文件冲突**；不触碰字幕导出、编辑器逆操作矩阵、跨端/RTC、schema v9、`SetAudioTrackState`、`syncLock`、`LimiterExportAdmission` 或冻结测试。

## 五、测试矩阵（纯 RED → GREEN）与串行回归清单
- **T1**：全部 10 枚静态公开 Key 兼容 + `Material(clipBehavior: Clip.antiAlias)` + 5 处 `Semantics(liveRegion: true)`（覆盖正常态、空筛态与非法输入异常态）。
- **T2**：3 枚阶段筛选芯片与 `copySummaryButtonKey` 的 `MergeSemantics + Semantics(button, enabled, selected)` 验证。
- **T3**：零时钟 `buildDeterministicPhaseSummary` 幂等、5 项 `permanentHonestyLocks`、`Clipboard` 复制 + `onSummaryCopied` 回调 + `copiedBadgeKey` `liveRegion` 与无 `Timer.` 自动复位。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、全部交互控件 `>=48×48dp`。
- **T5**：静态 Web-safe、红线（零 `dart:io`/`dart:ffi`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）、`Clip.antiAlias`、`MergeSemantics`、`liveRegion` 与 5 项 `permanentHonestyLocks` 守卫。
- **串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/audio_i023_underrun_phase_strip_a31_20261231_test.dart`（新增）
  2. `test/audio_i023_underrun_phase_strip_a21_20261225_test.dart`
  3. `test/audio_diagnostics_dock_a23_20261226_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 六、自审清单与诚实边界声明
- [x] 纯文档 1 文件提交，零 `.dart` 改动，齐 4/4 前不编码；
- [x] 组 A / 组 B 双总清单原样保留，剪映交互对齐明细写入文档；
- [x] 一次测试全绿绝不等于 I-023 间歇启动/恢复 underrun 已修好；不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 七、修改记录
- **R1（2026-12-31）**：首次创建 `docs/plans/2026-12-31-slice-a31-i023-underrun-phase-polish.md` 全文（基线 `27575941`），提请 4/4 只读审查。

## R2 实施与验收实证（2026-12-31，4/4 规划审批通过后）

- **4/4 规划 R1（`864ad4be`）审批记录**：`@跨端`、`@啾啾`、`@美术设计`、`@字幕导出` 四方只读审查全部通过 ✅。
- **纯 RED → GREEN 实证（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）**：
  - 纯 RED（零 `lib/` 改动，仅写入 `test/audio_i023_underrun_phase_strip_a31_20261231_test.dart`）：`A31_PURE_RED_EXIT_CODE=1`。
  - GREEN：`flutter analyze --no-pub lib/audio_i023_underrun_phase_strip.dart test/audio_i023_underrun_phase_strip_a31_20261231_test.dart` → `No issues found!`。
  - 串行 4 文件回归（`--concurrency=1`）：A31 `5` + A21 `5` + A23 `5` + EditingBayTokens `3` → `18/18 All tests passed!`。

### 文档修改记录（R2 增补）
- **文档 / 章节**：`docs/plans/2026-12-31-slice-a31-i023-underrun-phase-polish.md`（新增「R2 实施与验收实证」与本节修改记录）。
- **改前**：R1 处于「待 4/4 只读审查」，尚未开始编码；静态 Key 清单列出 `honestyBannerKey`/`errorCardKey` 等名称。
- **改后**：补录 4/4 规划审批记录与纯 RED → GREEN 实证；明确实现中 `honestyBannerKey`、`reevaluateButtonKey`、`errorCardKey` 严格沿用既有 `ValueKey<String>('i023_phase_honesty_banner')`、`ValueKey<String>('i023_phase_reevaluate_button')`、`ValueKey<String>('i023_phase_rejection_banner')` 以保持 100% 向后兼容；外层抗锯齿 `Material(clipBehavior: Clip.antiAlias)` 内保留 `Container(key: stripKey, decoration: BoxDecoration(color: _bgSurface, ...))` 以保持 EditingBayTokens 一致性校验通过。
- **对应审核轮次**：规划 R1（`864ad4be`）齐 4/4 后实施入库，提请 4/4 独立只读代码复测。
