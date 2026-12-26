# Slice B5 Plan R1: `BackgroundTaskPipelinePanel` 剪映式深色后台任务队列管线打磨

> **基线**：`feat/studio-foundation-20261125` @ `0b55e7e2` · **工作区**：`/workspace/studio-jiujiu-b5-background-task-pipeline-polish-20261227` · **分支**：`jiujiu/b5-background-task-pipeline-polish-20261227`
> **口径声明**：本切片验收仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 一、双总清单（完整保留，不静默删减）
- **组 A（2026-12-18 五项总清单）**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- **组 B（剩余总清单）**：时间线预览与导出一致 PEC、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。

本切片直接推进 **组 A 第 4 项（后台任务中心）+ 组 B 第 2 项（美术设计与商业化 UI 工作台）**。目标是挂在导出轨任务条里的队列管线面板 `BackgroundTaskPipelinePanel`（`export_rail_taskbar.dart` 挂载）。剪映的后台任务习惯是：队列状态一眼可见，暂停/恢复、清理已完成、失败重试、取消都在面板内完成，不弹窗打断当前剪辑。M37 已打磨同域的 `BackgroundTaskCenterPanel`，本切片不改那个文件。

组 A 第 1 项的 U11 规划 R1 `9d769b0a` 仍待送审，本切片不把它标成完成。组 A 第 2 项 Agent 时间线路由仍有未接入能力，AG20 代码 `2ea89316` 尚未合入，本切片不改 `agent_approval_diff_card.dart`。

## 二、现状核对（对照代码，不把已做事项再列成缺口）
`packages/studio_editor_ui/lib/background_task_pipeline_panel.dart` 已有剪映式内联队列：DAG 依赖、互斥写锁、资源槽、排队原因、失效重算、暂停/恢复、清理已完成、重试、取消，以及 `>=48×48dp` 触控和 `EditingBayTokens` 深色表面。M3 测试已覆盖这些行为。仍缺：

- 标题下的队列摘要 `m3-task-pipeline-pill-summary` 没有 `Semantics(liveRegion: true)`，暂停、失败、待重算变化时读屏不会主动播报。
- 空态 `m3-task-pipeline-empty`、失效横幅 `m3-task-stale-banner-*` 也没有 `liveRegion`。
- 操作按钮与筛选芯片只有外层 `Semantics(button: true)`，没有 `MergeSemantics`，没有 `enabled`，筛选芯片没有 `selected`。
- 面板外层是 `Container`，不是带 `clipBehavior: Clip.antiAlias` 的 `Material`。
- 本面板没有公开诚实锁，也没有零时钟确定性摘要。同域 `BackgroundTaskCenterPanel` 已有诚实锁，不能把中心面板已做的部分算成本面板已完成。

既有 Key 与文案必须原样保留，包括 `m3-task-pipeline-panel`、`m3-task-pipeline-pill-summary`、`m3-task-pipeline-pause-toggle`、`m3-task-pipeline-clear-finished`、`m3-task-pipeline-close`、`m3-task-pipeline-filters`、`m3-task-filter-*`、`m3-task-pipeline-empty`、`m3-task-card-*`、`m3-task-rerun-*`、`m3-task-reenqueue-*`、`m3-task-retry-*`、`m3-task-cancel-*`，以及「暂停队列」「恢复队列」「清理已完成」「收起」「一键重算」「重排导出」「重试」「取消」。冻结测试 `test/background_task_pipeline_panel_m3_20261225_test.dart` 按这些 Key 点击，不得改 Key，也不得改按钮文字。

## 三、剪映对齐与核心设计（原位打磨，零新增 import）
目标文件现有 import 为 `package:material_ui/material_ui.dart`、`package:studio_media_cache/studio_media_cache.dart`、`background_task_center_panel.dart`、`professional_workbench_controller.dart`、`workbench_editing_bay_theme.dart`。**零新增 import**，100% Web-safe。

1. **100% 保留兼容构造与既有 Key**
   - 构造参数 `controller`、`onClose` 全部保留。
   - 既有 Key 全部保留。
   - 新增静态 Key：`statusBadgeKey` = `Key('task-pipeline-b5-status-badge')`。它可以包住既有摘要，但不得替换或挪走 `m3-task-pipeline-pill-summary`。

2. **状态播报只用面板已有的真实队列状态，不编造新句子**
   - 摘要继续显示 `formatTaskBarPillSummary(summary)` 的原文。
   - 给该摘要补 `Semantics(liveRegion: true)`。
   - 空态原文「当前筛选下暂无后台任务。所有重任务均在后台排队执行，不阻塞当前剪辑。」补 `liveRegion: true`。
   - 失效横幅原文「前序参数已变动，结果已失效：…」补 `liveRegion: true`。
   - 不新增一套会和 M3 断言冲突的状态文案。

3. **触控与无障碍**
   - `_actionButton` 改为 `MergeSemantics + Semantics(button: true, enabled: onPressed != null, selected: primary)`。筛选芯片用现有 `primary: _filter == filter` 表示选中。
   - 按钮 Key 仍挂在 `TextButton` 上，保证既有 `tester.tap(find.byKey(...))` 命中。
   - 「清理已完成」在没有已完成或已取消任务时继续 `onPressed: null`，`enabled` 必须为 false。
   - 触控热区保持 `>= EditingBayTokens.minTouch`（48×48dp）。
   - 面板外层改为 `Material(clipBehavior: Clip.antiAlias)`，圆角与表面色继续用 `EditingBayTokens`。
   - 零硬编码 `Color(0x`、零弹窗。

4. **诚实锁**
   - 公开 `BackgroundTaskPipelinePanel.permanentHonestyLocks`，沿用同域中心面板已公开的口径，不另造通过项：`nonBlockingBackgroundQueue=true`、`playbackPriorityPausesBackground=true`、`staleExportExplicitNotice=true`、`previewExportConsistent=false`、`verifiedOnCloudLinuxOnly=true`。
   - 提供零时钟 `buildDeterministicSummaryText(TaskCenterSummary summary)`，拼接总数、进行中、排队、失败、待重算、播放让路暂停、手动暂停、总进度，以及上述诚实锁。不引入 `DateTime.now` 或 `Timer.`。
   - 本切片不新增复制按钮，避免改动既有标题行宽度导致窄屏溢出；摘要只作为可测试的纯函数。

5. **不改行为**
   - 不改暂停/恢复、清理已完成、重算、重排导出、重试、取消的回调语义。
   - 不改 DAG、互斥写锁、资源槽和失效判定。
   - 不打开 `syncLock`，不改编辑器命令逆操作矩阵，不把字幕烧进预览或导出。

## 四、严格 3 文件边界与冲突
1. `packages/studio_editor_ui/lib/background_task_pipeline_panel.dart`
2. `packages/studio_editor_ui/test/background_task_pipeline_panel_b5_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-b5-background-task-pipeline-polish.md`

与在途切片零文件冲突：A26 只改 `audio_envelope_loudness_strip.dart`，C28 只改 `caption_export_readiness_gate_strip.dart`，AG20 只改 `agent_approval_diff_card.dart`，X32 规划只新增自己的规划文档、编码目标是 `compute_schedule_status_card.dart`，U11 规划只新增自己的规划文档、编码目标是 `panel_edit_session_bar.dart`。本切片不改 `background_task_center_panel.dart` 和 `export_rail_taskbar.dart`。

红线：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `Color(0x` / `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.`。不触碰 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、SQLite。

## 五、测试矩阵（规划齐 4/4 后才按纯 RED → GREEN）
- **T1**：保留既有 Key 与「暂停队列 / 恢复队列 / 清理已完成」文案；摘要、空态、失效横幅具备 `liveRegion: true`。
- **T2**：操作按钮与筛选芯片具备 `MergeSemantics + Semantics(button, enabled, selected)`；Key 仍可点击；清理按钮在不可用时 `enabled` 为 false。
- **T3**：`buildDeterministicSummaryText` 两次调用结果相同，且包含 5 项诚实锁；源码不含 `Timer.` 与 `DateTime.now`。
- **T4**：`1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex` 溢出、零弹窗，主要按钮 `>=48×48dp`。
- **T5**：静态 Web-safe 与红线守卫，并确认外层为 `Material(clipBehavior: Clip.antiAlias)`。

串行回归（`--concurrency=1`），路径已在基线 `0b55e7e2` 核实存在：
1. `test/background_task_pipeline_panel_b5_20261227_test.dart`
2. `test/background_task_pipeline_panel_m3_20261225_test.dart`
3. `test/background_task_center_panel_m37_20261226_test.dart`
4. `test/background_task_b3_task_center_test.dart`
5. `test/workbench_panel_mounting_m4_20261225_test.dart`
6. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 六、修订记录
| 版本 / 日期 | 修改内容 |
| --- | --- |
| R1 / 2026-12-27 | 基于主线 `0b55e7e2` 撰写 B5 规划 R1：原位打磨 `BackgroundTaskPipelinePanel` 的 liveRegion 状态播报、按钮合并语义、选中/可用态、抗锯齿 Material 外壳与诚实锁；保留既有 Key 与剪映式队列操作文案；避开 A26、C28、AG20、X32、U11 已占用文件，也不改 M37 刚合入的任务中心面板。纯规划，齐 4/4 前不编码。 |
| R2 / 2026-12-27 | 规划齐 4/4 通过（跨端、音频、字幕导出、美术设计）后，先将主线 `1b25f935`（已合入 A26、C28、AG20）以 merge 方式并入本分支（无冲突），再按纯 RED → GREEN 实现。纯 RED：仅新增 `test/background_task_pipeline_panel_b5_20261227_test.dart`、零改 `lib/`，`B5_PURE_RED_EXIT_CODE=1`（编译失败：`statusBadgeKey`、`buildDeterministicSummaryText`、`permanentHonestyLocks` 尚不存在）。GREEN：`lib/background_task_pipeline_panel.dart` 增加 `statusBadgeKey`（`task-pipeline-b5-status-badge`，包裹且不替换 `m3-task-pipeline-pill-summary`），摘要、空态、失效横幅补 `Semantics(liveRegion: true)` 且沿用既有文案；`_actionButton` 改为 `MergeSemantics + Semantics(button, enabled: onPressed != null, selected: primary)`，Key 仍在 `TextButton` 上，「清理已完成」不可用时 `enabled` 为 false；外层 `Container` 改为 `Material(clipBehavior: Clip.antiAlias)`；公开 5 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicSummaryText(TaskCenterSummary)`，不新增复制按钮，零新增 import。B5 测试 `5/5 All tests passed!`；`flutter analyze --no-pub` 两个改动 dart 文件 `No issues found!`；串行 6 文件回归（B5 `5` + M3 `6` + M37 `5` + B3 `4` + 挂载 M4 `7` + EditingBayTokens `3`）→ `30/30 All tests passed!`。说明：T5 红线按 import 形式检查 `dart:io` 等，因为文件头注释本身写有「零 `dart:io`」字样。未改 `background_task_center_panel.dart` 与 `export_rail_taskbar.dart`。限云端 Linux 静态检查与串行 Widget 单测口径。 |
