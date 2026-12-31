# Slice A29 Plan R1: AudioI023MultiRunSoakStrip 剪映式深色无障碍与多轮 Soak 门禁打磨

- **日期**：2026-12-27
- **负责助手**：`@音频`
- **独立工作区 / 分支**：`/workspace/studio-audio-a29-i023-soak-strip-polish-20261227` · `audio/a29-i023-soak-strip-polish-20261227`
- **基线**：`origin/feat/studio-foundation-20261125`（共享基线 **`fe5e2165`**）
- **状态**：实现 R2（规划 R1 `513cc9e4` 已齐 4/4 只读审查通过：`@啾啾`、`@字幕导出`、`@美术设计`、`@跨端`；已完成纯 RED → GREEN 编码与云端 Linux 本地验证，待 4/4 独立只读复测）

## 一、双总清单定位（原样保留）
- **组 A（2026-12-18 五项）**：1. Undo/Redo、2. Agent 时间线路由、3. 跨端工程互通与归档、4. 后台任务中心、5. 全量测试。
- **组 B（其余总清单）**：1. 时间线预览与导出一致 PEC、2. 美术设计与商业化 UI 工作台、3. 音频 / 字幕 / 跨端三条专项线收口、4. 六端全量可视化交互测试（每端 ≥10000 条；按 2026-12-08 要求，等其他功能工作完成后再继续编写）。
- **本切片推进项**：直接推进 **组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 B 第 3 项（音频专项线收口 — I-023 间歇 Pulse underrun 多轮启动/恢复 Soak 门禁可视化）**，服务已直挂桌面/移动端主壳（`professional_workbench_panels.dart:391` → `AudioDiagnosticsDock` → `AudioI023MultiRunSoakStrip`）的真实工作台子条。

## 二、方案对比与选型
- **方案 A（采用）**：在 `packages/studio_editor_ui/lib/audio_i023_multi_run_soak_strip.dart` 原位完成剪映式深色工作台视觉（`Material(clipBehavior: Clip.antiAlias)` 包裹保留 `EditingBayTokens.canvas` 装饰容器）、无障碍语义（`Semantics(liveRegion: true)` + `MergeSemantics + Semantics(button, enabled, selected)`）、静态公开全部既有 Key 与可选 `onSummaryCopied` 回调、以及 `>=48×48dp` 触控热区打磨，**零新增 import**、100% Web-safe、完全只读且不触碰 `syncLock` / `SetAudioTrackState` / `pa_mainloop_prepare(loop, 2000)/poll/dispatch` / `LimiterExportAdmission`。
- **方案 B（否决）**：新建平行 Soak 条或抽离公共控件文件。会扩大文件变更面并增加跨线冲突风险，故不采纳。

## 三、剪映（CapCut / Jianying）交互逻辑对齐明细
1. **既有接口与 Key 100% 兼容并静态公开**：保留既有构造签名（仅追加可选 `VoidCallback? onSummaryCopied`）与全部 11 枚既有 Key，并以静态常量公开：`stripKey`（`audio_i023_multi_run_soak_strip`）、`honestyBannerKey`（`i023_soak_honesty_banner`）、`statusBadgeKey`（`a19-i023-soak-status-badge`）、`rerunButtonKey`（`i023_soak_rerun_btn`）、`copySummaryButtonKey`（`a19-i023-soak-copy-summary`）、`copiedBadgeKey`（`a19-i023-soak-copied-badge`）、`failClosedCardKey`（`i023_soak_fail_closed_error_card`）、`filterAllKey`（`a19-i023-soak-filter-all`）、`filterIssuesKey`（`a19-i023-soak-filter-issues`）、`filterCleanKey`（`a19-i023-soak-filter-clean`）、`filterEmptyKey`（`a19-i023-soak-filter-empty`）及 `phaseItemKey(I023PulseLifecyclePhase)`。
2. **剪映深色内联承载**：外层面板升级为 `Material(clipBehavior: Clip.antiAlias)` 包裹保留 `EditingBayTokens.canvas` 装饰容器，内部卡片与胶囊全部采用 `EditingBayTokens` 令牌，零硬编码 `Color(0x...)`、零模态弹窗（无 `showDialog`/`AlertDialog`/`SimpleDialog`/`showModalBottomSheet`）。
3. **无障碍实时播报（`Semantics(liveRegion: true)`）**：为 `statusBadgeKey`、`honestyBannerKey`、`copiedBadgeKey`、`failClosedCardKey`、`filterEmptyKey` 5 处状态/告警区补齐 `Semantics(liveRegion: true)`。
4. **统一按钮与筛选芯片语义及热区**：3 枚阶段筛选芯片（`filterAllKey`、`filterIssuesKey`、`filterCleanKey`）以及 `rerunButtonKey`、`copySummaryButtonKey` 统一 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)` 与 `>=48×48dp`（`EditingBayTokens.minTouch`）触控热区。
5. **5 项永久诚实锁与零时钟确定性摘要**：原样保留 5 项 `permanentHonestyLocks`（`clockSource=pulse-service-noninterpolated`、`physicalPresentationVerified=false`、`i023Closed=false`、`verifiedOnLinuxNullSinkOnly=true`、`singleRunPassIsSufficient=false`）及 `buildDeterministicSoakSummary`；复制摘要触发 `Clipboard.setData` + `onSummaryCopied?.call()`，并在切换筛选、重跑评估或 `didUpdateWidget` 输入变更时无 `Timer.` 自动复位 `_copiedSummary = false`。

## 四、严格 3 文件边界与零冲突声明
1. `packages/studio_editor_ui/lib/audio_i023_multi_run_soak_strip.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/audio_i023_multi_run_soak_strip_a29_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-a29-i023-multi-run-soak-polish.md`（本规划文档）

与已合入主线 `fe5e2165` 及在途切片（A28 / C31 / M40 / X34）**零文件冲突**；不触碰字幕导出、编辑器逆操作矩阵、跨端/RTC、schema v9、`SetAudioTrackState`、`syncLock`、`LimiterExportAdmission` 或冻结测试。

## 五、测试矩阵（纯 RED → GREEN）与串行回归清单
- **T1**：全部 11 枚静态公开 Key 兼容 + `statusBadgeKey` / `honestyBannerKey` / `failClosedCardKey` / `filterEmptyKey` `Semantics(liveRegion: true)`。
- **T2**：3 枚阶段筛选芯片（全部 / 有故障 / 全干净）与 `rerunButtonKey` / `copySummaryButtonKey` 的 `MergeSemantics + Semantics(button, enabled, selected)` 语义验证。
- **T3**：零时钟 `buildDeterministicSoakSummary` 幂等、5 项 `permanentHonestyLocks`、`Clipboard` 复制 + `onSummaryCopied` 回调 + `copiedBadgeKey` `liveRegion` 与无 `Timer.` 自动复位。
- **T4**：三视口（`1280×800`、`390×844`、`844×390`）零 `RenderFlex` 溢出、零弹窗、全部交互控件 `>=48×48dp`。
- **T5**：静态 Web-safe、红线（零 `dart:io`/`dart:ffi`/`package:flutter/material.dart`/`Color(0x`/`DateTime.now`/`Timer.`/弹窗）、`Clip.antiAlias`、`MergeSemantics`、`liveRegion` 与 5 项 `permanentHonestyLocks` 守卫。
- **串行回归（`--concurrency=1`，路径均已核实存在）**：
  1. `test/audio_i023_multi_run_soak_strip_a29_20261227_test.dart`（新增）
  2. `test/audio_i023_multi_run_soak_strip_a19_20261225_test.dart`
  3. `test/audio_diagnostics_dock_a23_20261226_test.dart`
  4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 六、自审清单与诚实边界声明
- [x] 纯文档 1 文件提交，零 `.dart` 改动，齐 4/4 前不编码；
- [x] 组 A / 组 B 双总清单原样保留，剪映交互对齐明细写入文档；
- [x] 一次测试全绿绝不等于 I-023 间歇启动/恢复 underrun 已修好；不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 七、修改记录
- **R1（2026-12-27）**：首次创建 `docs/plans/2026-12-27-slice-a29-i023-multi-run-soak-polish.md` 全文（基线 `fe5e2165`），提请 4/4 只读审查。
- **R2（2026-12-31）**：
  - 改前：`状态` 标为规划 R1 待 4/4 审批，无纯 RED → GREEN 实现实证。
  - 改后：更新 `状态` 为实现 R2 并补录 4/4 审批记录（`@啾啾`、`@字幕导出`、`@美术设计`、`@跨端`）及云端 Linux 纯 RED → GREEN 实证（与当前主线 `afb40671` 零文件冲突）：
    - 纯 RED（零 `lib/` 改动）：`A29_PURE_RED_EXIT_CODE=1`；
    - GREEN 静态检查：`flutter analyze --no-pub lib/audio_i023_multi_run_soak_strip.dart test/audio_i023_multi_run_soak_strip_a29_20261227_test.dart` → `No issues found!`；
    - GREEN 串行 4 文件回归（`--concurrency=1`）：A29 `5` + `audio_i023_multi_run_soak_strip_a19_20261225_test` `5` + `audio_diagnostics_dock_a23_20261226_test` `5` + `strip_editing_bay_tokens_conformance_20261219_test` `3` → `18/18 All tests passed!`。
  - 对应审核轮次：规划 R1 4/4 审批通过后进入纯 RED → GREEN 实现。
