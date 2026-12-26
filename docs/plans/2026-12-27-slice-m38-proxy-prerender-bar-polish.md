# Slice M38 规划 R1：`proxy_prerender_workbench_bar.dart` 剪映式深色代理预览与智能预渲染调度条无障碍与诚实锁打磨

> **基线**：`feat/studio-foundation-20261125` @ `0b55e7e2` · **独立工作区**：`/workspace/studio-art-m38-proxy-prerender-bar-polish-20261227` · **独立分支**：`art/m38-proxy-prerender-bar-polish-20261227`  
> **口径声明**：本切片验收仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 一、双总清单（完整保留，不静默删减）
- **组 A（2026-12-18 五项总清单）**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- **组 B（剩余总清单）**：时间线预览与导出一致 PEC、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。

本切片直接推进 **组 B 第 2 项（美术设计与商业化 UI 工作台）+ 组 A 第 4 项（后台任务与空闲调度）**，聚焦桌面与移动主壳（`desktop_workbench_shell.dart`）挂载的三枚高频剪辑态状态条：`PreferProxyPreviewSwitch`、`SmartPreRenderStatusBar` 与 `BackgroundIdleSchedulerStatusBar`。

## 二、现状核对（对照基线 `0b55e7e2` 实码）
`packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`（353 行，100% Web-safe，仅依赖 `package:material_ui/material_ui.dart`、`workbench_editing_bay_theme.dart`、`workbench_session.dart`）已有 `EditingBayTokens` 深色样式与 `>=48×48dp` 触控热区，但存在以下明确缺口：
1. 三枚状态条的关键状态文本（`prefer-proxy-playback-source`、`smart-prerender-valid-count` / `smart-prerender-stale-count` / `smart-prerender-note`、`p10-bg-scheduler-note`）缺少 `Semantics(liveRegion: true)`，切换代理/母版、脏区计数变化或播放让路暂停时读屏不会主动播报。
2. `_editingBayFilterChip`（`prefer-proxy-preview-toggle`、`p10-bg-scheduler-playing-toggle`）及全部 5 枚 `TextButton`（`high-res-proxy-generate`、`smart-prerender-run-dirty`、`smart-prerender-seed-demo`、`p10-bg-scheduler-seed`、`p10-bg-scheduler-refresh`）缺少 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)` 统一语义包裹。
3. `SmartPreRenderStatusBar` 与 `BackgroundIdleSchedulerStatusBar` 外层 `Material` 缺少 `clipBehavior: Clip.antiAlias`。
4. 缺少公开的 `permanentHonestyLocks` 与零时钟确定性摘要函数 `buildDeterministicSummaryText(DesktopWorkbenchSession session)`，无法以结构化纯函数口径向测试和调用方披露「编辑可优先代理、导出始终高分母版、播放优先暂停后台、云端 Linux 口径」等诚实约束。

## 三、剪映对齐与核心设计（原位打磨，零新增 import）
目标文件：`packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`（**零新增 import**，100% Web-safe）。

1. **100% 保留既有构造签名、Key 与剪映式内联交互**：
   - 保留 `PreferProxyPreviewSwitch`、`SmartPreRenderStatusBar`、`BackgroundIdleSchedulerStatusBar` 既有构造参数与全部 15 枚既有 Key（含 `prefer-proxy-preview-row`、`prefer-proxy-preview-toggle`、`prefer-proxy-playback-source`、`high-res-proxy-generate`、`smart-prerender-status-bar`、`smart-prerender-valid-count`、`smart-prerender-stale-count`、`smart-prerender-note`、`smart-prerender-run-dirty`、`smart-prerender-seed-demo`、`p10-bg-scheduler-status-bar`、`p10-bg-scheduler-note`、`p10-bg-scheduler-playing-toggle`、`p10-bg-scheduler-seed`、`p10-bg-scheduler-refresh`）及原文案，零破坏冻结测试。
   - 对齐剪映深色编辑台交互习惯：所有代理切换、脏区预渲染与播放/空闲调度切换均在工作台内联原地完成，零弹窗打断剪辑；生成高分代理或预渲染进行中时自动置灰禁用防重复触发。
2. **三栏 `Semantics(liveRegion: true)` 状态播报与静态 Key**：
   - `PreferProxyPreviewSwitch`：新增 `statusBadgeKey = Key('prefer-proxy-m38-status-badge')`，包裹 `prefer-proxy-playback-source` 并设 `Semantics(liveRegion: true)`。
   - `SmartPreRenderStatusBar`：新增 `statusBadgeKey = Key('smart-prerender-m38-status-badge')`，包裹脏区计数与 `smart-prerender-note` 状态区并设 `Semantics(liveRegion: true)`；外层 `Material` 补齐 `clipBehavior: Clip.antiAlias`。
   - `BackgroundIdleSchedulerStatusBar`：新增 `statusBadgeKey = Key('p10-bg-scheduler-m38-status-badge')`，包裹 `p10-bg-scheduler-note` 状态区并设 `Semantics(liveRegion: true)`；外层 `Material` 补齐 `clipBehavior: Clip.antiAlias`。
3. **全量按钮与芯片无障碍语义 + `>=48×48dp` 触控热区**：
   - `_editingBayFilterChip` 统一包裹 `MergeSemantics + Semantics(button: true, enabled: true, selected: selected)`，保持 `chipKey` 挂在 `FilterChip` 上且热区 `>= EditingBayTokens.minTouch`（`48×48dp`）。
   - 全部 5 枚 `TextButton` 统一提取 `_barActionButton` 辅助封装，包裹 `MergeSemantics + Semantics(button: true, enabled: onPressed != null)`，保留原 `Key` 挂在 `TextButton` 上与 `>=48×48dp` 触控热区。
4. **公开 6 项 `permanentHonestyLocks` 与零时钟确定性摘要**：
   - 在 `SmartPreRenderStatusBar` 上公开静态 `permanentHonestyLocks`（并由 `PreferProxyPreviewSwitch` / `BackgroundIdleSchedulerStatusBar` 共享同一口径）：
     - `exportAlwaysUsesHighResMaster=true`
     - `playbackPriorityPausesBackground=true`
     - `previewExportConsistent=false`
     - `sixPlatformVerified=false`
     - `physicalPresentationVerified=false`
     - `verifiedOnCloudLinuxOnly=true`
   - 提供纯函数 `SmartPreRenderStatusBar.buildDeterministicSummaryText(DesktopWorkbenchSession session)`（零 `DateTime.now`、零 `Timer.`），确定性输出当前代理偏好、实时回放源（`proxy`/`master`）、已缓存/脏区计数、模拟播放状态与 6 项诚实锁。

## 四、严格 3 文件边界与红线
1. `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart`
2. `packages/studio_editor_ui/test/proxy_prerender_workbench_bar_m38_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-m38-proxy-prerender-bar-polish.md`

- **零冲突核对**：不改 `desktop_workbench_shell.dart`、`workbench_session.dart`、`studio_editor_ui.dart` 或任何在途切片文件（X32 / U11 / B5 / A26 / C28 / AG20）。
- **红线**：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `package:studio_sdk/studio_sdk.dart` / `Color(0x` / `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.`；不触碰 schema、SQLite、`LICENSE.core`、`docs/implementation/`、冻结测试或任何已关闭项。

## 五、测试矩阵（齐 4/4 后按纯 RED → GREEN 执行）
- **T1**：保留全部 15 枚既有 Key 与核心文案，校验 3 枚状态条的 `statusBadgeKey` 与 `Semantics(liveRegion: true)`。
- **T2**：校验 2 枚 `FilterChip` 与 5 枚 `TextButton` 的 `MergeSemantics + Semantics(button, enabled, selected)`，并验证 `proxyBusy` / `prerenderBusy` 时按钮 `enabled == false`。
- **T3**：校验 `SmartPreRenderStatusBar.buildDeterministicSummaryText(session)` 零时钟确定性（连续两次调用完全一致）及全部 6 项 `permanentHonestyLocks`。
- **T4**：校验 `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex` 溢出、零弹窗且全部交互控件 `>=48×48dp`。
- **T5**：静态 Web-safe、红线、`clipBehavior: Clip.antiAlias` 与 6 项 `permanentHonestyLocks` 源码守卫。

**串行 4 文件回归（`--concurrency=1`）**（既有路径均已在 `0b55e7e2` 核实存在）：
1. `test/proxy_prerender_workbench_bar_m38_20261227_test.dart`
2. `test/proxy_prerender_workbench_bar_m11_20261225_test.dart`
3. `test/workbench/ui_batch53_hud_proxy_dark_tokens_20261224_test.dart`
4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 六、文档修改记录
| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-27 | 基于主线 `0b55e7e2` 完成纯规划初稿与自我审查（核实 `proxy_prerender_workbench_bar.dart` 与 3 份既有回归路径存在、零新增 import、与在途 X32 / U11 / B5 / A26 / C28 / AG20 零文件冲突），提请 `@啾啾` `@字幕导出` `@音频` `@跨端` 4/4 只读审查；齐 4/4 前不编码。 |
| R2 | 2026-12-27 | 齐 4/4（`@啾啾` / `@字幕导出` / `@跨端` / `@音频`）后严格按纯 RED（`M38_PURE_RED_EXIT_CODE=1`）→ GREEN 完成实现与云端 Linux 自测：`flutter analyze --no-pub` 零告警（`No issues found!`），串行 4 文件回归 `15/15 All tests passed!`（M38 `5` + M11 `5` + UI Batch 53 `2` + EditingBayTokens `3`），严格 3 文件零冲突。 |
