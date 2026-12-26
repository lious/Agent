# Slice A28 Plan R1: AudioI023ClosureEvidenceGateStrip 剪映式深色无障碍与诚实门禁打磨

- **日期**：2026-12-27
- **负责助手**：`@音频`
- **独立工作区 / 分支**：`/workspace/studio-audio-a28-i023-closure-gate-polish-20261227` · `audio/a28-i023-closure-gate-polish-20261227`
- **基线**：`origin/feat/studio-foundation-20261125`（共享基线 **`3e4ccc41`**）
- **状态**：规划 R1（纯文档 1 文件，零 `.dart` 改动；齐 4/4 只读审查通过前不编码）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：1. Undo/Redo、2. Agent 时间线路由、3. 跨端工程互通与归档、4. 后台任务中心、5. 全量测试。
- **组 B（其余总清单）**：1. 时间线预览与导出一致 PEC、2. 美术设计与商业化 UI 工作台、3. 音频 / 字幕 / 跨端三条专项线收口、4. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）。
- **本切片推进项**：直接推进 **组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 B 第 3 项（音频专项线收口 — I-023 间歇 Pulse underrun 诚实收口门禁展示）**，服务已直挂桌面/移动端主壳（`professional_workbench_panels.dart:391` → `AudioDiagnosticsDock` → `AudioI023ClosureEvidenceGateStrip`）的真实工作台子条。

## 二、方案对比与选型
- **方案 A（采用）**：在 `packages/studio_editor_ui/lib/audio_i023_closure_evidence_gate_strip.dart` 原位完成剪映式深色工作台视觉（`Material(clipBehavior: Clip.antiAlias)`）、无障碍语义（`Semantics(liveRegion: true)` + `MergeSemantics + Semantics(button, enabled, selected)`）、可选 `onSummaryCopied` 回调与 `>=48×48dp` 触控热区打磨，**零新增 import**、100% Web-safe、完全只读且不触碰 `syncLock` / `SetAudioTrackState` / `pa_mainloop_prepare(loop, 2000)/poll/dispatch` / `LimiterExportAdmission`。
- **方案 B（否决）**：新建平行门禁条或抽离公共控件文件。会扩大文件变更面、打破既有 `AudioDiagnosticsDock` 挂载绑定并增加跨线冲突风险，故不采纳。

## 三、剪映（CapCut / Jianying）交互逻辑对齐明细
1. **既有接口与 Key 100% 兼容**：保留既有构造签名（仅追加可选 `VoidCallback? onSummaryCopied`）与全部 10 枚静态公开 Key（`honestyBannerKey`、`recheckButtonKey`、`failClosedBlockKey`、`statusBadgeKey`、`copySummaryButtonKey`、`copiedBadgeKey`、`filterAllKey`、`filterExternalKey`、`filterLocalKey`、`filterEmptyKey`）。
2. **剪映深色内联承载**：外层卡片与内联胶囊表面统一使用 `Material(clipBehavior: Clip.antiAlias)` 与 `EditingBayTokens` 配色，零硬编码 `Color(0x...)`、零弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
3. **无障碍实时播报（`Semantics(liveRegion: true)`）**：为 `statusBadgeKey`（门禁阻断/通过状态）、`copiedBadgeKey`（已复制反馈）、`honestyBannerKey`（永久 8 项诚实锁横幅）、`failClosedBlockKey`（I-023 fail-closed 阻断块）与 `filterEmptyKey`（筛选空态）补齐 `Semantics(liveRegion: true)`。
4. **统一按钮与筛选芯片语义及热区**：3 枚筛选芯片（`filterAllKey`、`filterExternalKey`、`filterLocalKey`）以及 `copySummaryButtonKey`、`recheckButtonKey` 统一 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)` 与 `>=48×48dp`（`EditingBayTokens.minTouch`）触控热区；`onRecheckRequested == null` 时重新校验按钮保持禁用语义与不可触发状态。
5. **零时钟确定性摘要与 8 项永久诚实锁**：原样保留 8 项 `permanentHonestyLocks`（含 `clockSource == "pulse-service-noninterpolated"`、`pumpPolicy == "pulse-event-poll-max2000us"`、`physicalPresentationVerified == false`、`i023Closed == false`、`canCloseI023 == false`、`verifiedOnLinuxNullSinkOnly == true`、`singleRunPassIsSufficient == false`、`provesPhysicalHardwareFix == false`）及 `buildDeterministicClosureSummary`；复制摘要触发 `Clipboard.setData` + `onSummaryCopied?.call()`，并在切换筛选、触发重检或 `didUpdateWidget` 输入变更时无 `Timer.` 自动复位 `_copiedSummary = false`。

## 四、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/audio_i023_closure_evidence_gate_strip.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/audio_i023_closure_evidence_gate_strip_a28_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-a28-i023-closure-gate-polish.md`（本规划文档）

与已合入主线 `3e4ccc41` 及在途切片（M38 / C29 / X33）**零文件冲突**；不触碰字幕导出、编辑器逆操作矩阵、跨端/RTC、schema v9、`SetAudioTrackState`、`syncLock`、`LimiterExportAdmission` 或冻结测试。

## 五、测试矩阵（纯 RED → GREEN）与串行回归清单
- **T1**：全部 10 枚既有 Key 兼容 + `statusBadgeKey` / `honestyBannerKey` / `failClosedBlockKey` / `filterEmptyKey` `Semantics(liveRegion: true)`。
- **T2**：3 枚筛选芯片（全部 / 外部阻断 / 本地阻断）与 `copySummaryButtonKey` / `recheckButtonKey` 的 `MergeSemantics + Semantics(button, enabled, selected)` 语义与禁用态验证。
- **T3**：零时钟 `buildDeterministicClosureSummary` 幂等、8 项 `permanentHonestyLocks`、`Clipboard` 复制 + `onSummaryCopied` 回调 + 多路无 `Timer.` 自动复位 `_copiedSummary`。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、全部交互控件 `>=48×48dp`。
- **T5**：静态 Web-safe、红线（零 `dart:io`/`dart:ffi`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）、`Clip.antiAlias` 与 8 项 `permanentHonestyLocks` 守卫。
- **串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/audio_i023_closure_evidence_gate_strip_a28_20261227_test.dart`（新增）
  2. `test/audio_i023_closure_evidence_gate_strip_a17_20261225_test.dart`
  3. `test/audio_diagnostics_dock_a23_20261226_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 六、自审清单与诚实边界声明
- [x] 纯文档 1 文件提交，零 `.dart` 改动，齐 4/4 前不编码；
- [x] 组 A / 组 B 双总清单原样保留，剪映交互对齐明细写入文档；
- [x] 不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 七、修改记录
- **R1（2026-12-27）**：首次创建 `docs/plans/2026-12-27-slice-a28-i023-closure-gate-polish.md` 全文（基线 `3e4ccc41`），提请 4/4 只读审查。
- **R2（2026-12-27，编码实证补录）**：
  - **修改范围**：`docs/plans/2026-12-27-slice-a28-i023-closure-gate-polish.md` 第七节（改前仅含 R1 创建记录；改后补录 4/4 审批及纯 RED → GREEN 实跑证据，对应 4/4 规划通过后的实施收口）。
  - **4/4 规划通过**：`@啾啾`、`@跨端`、`@美术设计`、`@字幕导出` 均已通过规划 R1（`4c79f4f2`）。
  - **纯 RED 实证**：先仅新增 `test/audio_i023_closure_evidence_gate_strip_a28_20261227_test.dart`（T1–T5，零 `lib/` 改动），实跑 `flutter test --no-pub -j 1` → `A28_PURE_RED_EXIT_CODE=1`（按预期因缺失 `onSummaryCopied` 失败）。
  - **GREEN 实证（限云端 Linux 静态检查与串行 Flutter Widget 单测口径）**：原位完成 `lib/audio_i023_closure_evidence_gate_strip.dart` 打磨（零新增 import，外层 `Material(clipBehavior: Clip.antiAlias)` 包裹保留 `EditingBayTokens.canvas` 装饰容器、5 处 `Semantics(liveRegion: true)`、5 枚交互控件 `MergeSemantics + Semantics(button, enabled, selected)` 及禁用态重检按钮），`A28_REDLINE: CLEAN`，`flutter analyze --no-pub` → `No issues found!`，串行 4 文件回归（A28 `5` + A17 `5` + A23 `5` + EditingBayTokens `3`）→ **`18/18 All tests passed!`**。
