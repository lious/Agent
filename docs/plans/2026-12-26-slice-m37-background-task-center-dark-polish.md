# Slice M37 规划 R1：`BackgroundTaskCenterPanel` 剪映式深色后台任务中心五态总览、无障碍语义与零时钟确定性摘要打磨

> **日期**：2026-12-26  
> **负责助手**：美术设计  
> **工作区 / 分支 / 基线**：`/workspace/studio-art-m37-background-task-center-dark-polish-20261226` · `art/m37-background-task-center-dark-polish-20261226` · 基线 `539d5007`（`origin push=DISABLED`）  
> **当前状态**：**R2 代码已完成（4/4 规划已通过，纯 RED → GREEN 实测 `25/25 All tests passed!`，提请 4/4 独立只读复测）**  
> **诚实口径声明**：本切片仅在云端 Linux CPU 环境执行 `flutter analyze --no-pub` 与串行 `flutter test --no-pub --concurrency=1` 验证，**不宣称**物理真机验收、六端全量完成、PEC 达成（`previewExportConsistent=false`）、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返；保持后台队列非阻塞、播放优先自动暂停、失效导出显式标注，零弹窗、零硬编码 `Color(0x...)`。

---

## 0. 全局路线图对齐（保留组 A / 组 B 双总清单）

### 组 A（2026-12-18 五项总清单）
1. **Undo/Redo**（保留：本切片仅打磨后台任务中心面板的深色视觉、状态播报与无障碍触控，不改编辑器命令逆操作矩阵）
2. **Agent 时间线路由**（保留：本切片不改 Agent 路由代码）
3. **跨端工程互通与归档**（保留：仅增 `package:flutter/services.dart`，100% Web-safe，不修改 `schemas/project.schema.json` 或 SQLite `user_version=9`）
4. **后台任务中心**（**本切片 M37 直接推进桌面/移动主壳 `export_rail_taskbar.dart` 真实挂载的 `BackgroundTaskCenterPanel` 的剪映式五态总览徽标、全量筛选与操作无障碍语义、永久诚实锁与零时钟确定性队列摘要闭环**；不改后台调度器与队列核心协议）
5. **全量测试**（保留：本切片新增 M37 T1–T5，并串行回归 `background_task_b3_task_center_test.dart`、`background_task_b4_e2e_workbench_test.dart`、`workbench_panel_mounting_m4_20261225_test.dart` 与 `strip_editing_bay_tokens_conformance_20261219_test.dart`；全量测试保持敞口）

### 组 B（其余总规划四项）
6. **时间线预览与导出一致（PEC）**（保留：`previewExportConsistent=false` 诚实锁不变）
7. **美术设计与商业化 UI 工作台**（**同步推进主壳后台任务抽屉的剪映式高对比深色层次、`>=48×48dp` 触控与三视口零溢出体验**）
8. **音频 / 字幕 / 跨端三条专项线收口**（保留：零触碰音频、字幕导出、跨端协议、barrel 或 schema）
9. **六端全量可视化交互测试**（保留：本切片仅限云端 Linux 静态与 Widget 单测，不宣称六端真机完成）

---

## 1. 现状核对与剪映（CapCut / Jianying）交互对齐

核对最新主线 `539d5007` 上 `packages/studio_editor_ui/lib/background_task_center_panel.dart`（530 行，真实挂载于 `export_rail_taskbar.dart:551`），其已接入 `EditingBayTokens`、总进度条、筛选栏、单任务状态行、播放优先暂停提示与 `>=48×48dp` 按钮，但对照剪映专业深色工作台「导出与后台渲染队列抽屉」交互习惯与 M30–M36 统一规范存在四处缺口：

1. **顶部缺少剪映式五态 `liveRegion` 总览徽标（`statusBadgeKey`）**：用户打开任务中心时无法通过高对比语义色一眼识别队列总体健康态：
   - 失败告警（`summary.failedCount > 0`）→ `异常 · 失败 ${summary.failedCount}`（`EditingBayTokens.statusError`）
   - 暂停或需重排告警（`summary.staleExportCount > 0 || summary.isPlaybackPaused || summary.isManuallyPaused`）→ 显式标注需重排/播放暂停/已暂停（`EditingBayTokens.statusWarn`）
   - 运行/排队中（`summary.runningCount > 0 || summary.queuedCount > 0`）→ `运行中 · ${summary.overallProgressPercent}%`（`EditingBayTokens.statusInfo`）
   - 全部完成（`summary.totalCount > 0`）→ `已就绪 · ${summary.totalCount}项`（`EditingBayTokens.statusOk`）
   - 空载（`summary.totalCount == 0`）→ `空闲 · 暂无后台任务`（`EditingBayTokens.textSecondary`）
2. **筛选芯片与操作按钮缺少 `MergeSemantics + Semantics(button: true, selected, enabled)`，关键提示缺少 `liveRegion`**：筛选栏各芯片未统一包裹 `MergeSemantics + Semantics(button: true, selected: isSelected)`；`_touchButton` 仅包 `Semantics(button: true)` 未声明 `enabled` 与 `MergeSemantics`；`task-center-playback-pause-badge` 与 `task-center-empty-filter` 缺少 `Semantics(liveRegion: true)`。
3. **缺少 5 项公开 `permanentHonestyLocks` 与纯静态零时钟确定性队列摘要 `buildDeterministicTaskCenterSummary` + Fail-Closed 一键复制闭环**：排障或核对队列状态时无法一键复制不含系统时钟的稳定摘要；当 `summary.totalCount == 0`（空闲空队列）时 Fail-Closed 隐藏 `copySummaryKey`；点击复制后展示 `copiedNoticeKey`（`liveRegion`），并在切换筛选、触发按钮操作、`c.session` 变更或 `didUpdateWidget` 切换 `controller` 时无 `Timer.` 自动复位。
4. **三视口（`1280×800`、`390×844`、`844×390`）零溢出与深色卡片层次**：顶部工具条采用响应式 `Wrap`，全量交互按钮严格满足 `>=48×48dp`（`EditingBayTokens.minTouch`）。

---

## 2. 编码边界与接口设计（齐 4/4 后实施，严格 3 文件）

### 2.1 允许变更文件清单（与主线 `539d5007` 及在途 M36 / A25 / C27 / AG19 严格零文件冲突）
1. `packages/studio_editor_ui/lib/background_task_center_panel.dart`（仅新增 `package:flutter/services.dart`，100% Web-safe）
2. `packages/studio_editor_ui/test/background_task_center_panel_m37_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-m37-background-task-center-dark-polish.md`（R2 补录 4/4 审批与纯 RED → GREEN 证据）

### 2.2 兼容签名、新增 Key 与纯静态方法
- **100% 兼容构造签名**：`const BackgroundTaskCenterPanel({super.key, required this.controller, required this.onClose, this.onSummaryCopied});`（仅新增可选 `final ValueChanged<String>? onSummaryCopied;`）；100% 保留全部既有公开函数（`buildTaskCenterSummary`、`formatTaskBarPillSummary`）与全部既有 Key（`background-task-center-panel`、`task-center-overall-progress`、`task-center-playback-pause-badge`、`task-center-empty-filter` 及所有既有筛选/操作 Key）。
- **新增公开静态 Key / 常量 / 方法（置于 `BackgroundTaskCenterPanel`）**：
  - `static const Key statusBadgeKey = Key('task-center-status-badge');`
  - `static const Key copySummaryKey = Key('task-center-copy-summary');`
  - `static const Key copiedNoticeKey = Key('task-center-copied-notice');`
  - `static const List<String> permanentHonestyLocks = <String>['nonBlockingBackgroundQueue=true', 'playbackPriorityPausesBackground=true', 'staleExportExplicitNotice=true', 'previewExportConsistent=false', 'verifiedOnCloudLinuxOnly=true'];`
  - `static String buildDeterministicTaskCenterSummary(TaskCenterSummary summary)`：纯静态、零时钟确定性多行摘要（`totalCount`、`runningCount`、`queuedCount`、`staleExportCount`、`failedCount`、`isPlaybackPaused`、`isManuallyPaused`、`overallProgressPercent`、以及全部 5 项 `permanentHonestyLocks`）。
- **无障碍与多路无 `Timer.` 复位**：
  - `_touchButton` 与筛选按钮统一包 `MergeSemantics(child: Semantics(button: true, selected: ..., enabled: ..., child: ...))` 并满足 `>=48×48dp`。
  - `statusBadgeKey`、`task-center-playback-pause-badge`、`task-center-empty-filter`、`copiedNoticeKey` 均包 `Semantics(liveRegion: true)`。
  - 当 `summary.totalCount == 0` 时 Fail-Closed 隐藏 `copySummaryKey`；点击复制后展示 `copiedNoticeKey`，在筛选切换、队列状态变化（监听 `controller.session`）或 `didUpdateWidget` 切换 `controller` 时立即复位 `_copiedNoticeVisible = false`。
- **红线守卫**：仅增 `package:flutter/services.dart`（100% Web-safe）；禁 `package:flutter/material.dart` / `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:studio_sdk/studio_sdk.dart` / 硬编码 `Color(0x` / 弹窗 / `DateTime.now` / `Timer.`。

---

## 3. 纯 RED → GREEN 验收矩阵（T1–T5）

- **T1（既有 Key 保真 + 五态 `statusBadgeKey` `liveRegion` + 空载 Fail-Closed 隐藏复制按钮）**：依次覆盖空闲、运行/排队中、暂停/需重排告警、失败告警与全部完成五态，断言 `statusBadgeKey` 文案与 `isLiveRegion == true`，并断言空闲态隐藏 `copySummaryKey`。
- **T2（`MergeSemantics + Semantics(button: true, selected, enabled)` 与 `liveRegion` 横幅）**：验证全部筛选芯片的 `isButton` 与点击前后 `isSelected`（`Tristate.isFalse` ↔ `Tristate.isTrue`）准确翻转，操作按钮满足 `isButton` + `isEnabled`，`task-center-empty-filter` 与 `task-center-playback-pause-badge` 满足 `isLiveRegion == true`。
- **T3（零时钟确定性摘要 + 一键剪贴板复制 + 多路无 `Timer.` 自动复位）**：验证 `buildDeterministicTaskCenterSummary` 同输入恒等且含全部 5 项 `permanentHonestyLocks`；点击 `copySummaryKey` 写剪贴板、回调 `onSummaryCopied` 并显示 `copiedNoticeKey`（`liveRegion`）；经筛选切换、session 变更及 `didUpdateWidget` 切换 `controller` 三路径无 `Timer.` 自动复位。
- **T4（三视口零溢出与 `>=48×48dp` 触控）**：在 `1280×800`、`390×844`、`844×390` 三视口下断言零 `RenderFlex` 溢出、零弹窗且全部按钮均 `>=48×48dp`。
- **T5（静态 Web-safe、红线与 5 项 `permanentHonestyLocks` 守卫）**：静态扫描 `lib/background_task_center_panel.dart`（过滤注释行）断言零禁止 import、零硬编码 `Color(0x`、零弹窗、零 `DateTime.now` / `Timer.`，并校验 5 项 `permanentHonestyLocks`。

### 串行回归集（实施后实跑，已逐一核实路径存在）
1. `test/background_task_center_panel_m37_20261226_test.dart`（新增）
2. `test/background_task_b3_task_center_test.dart`
3. `test/background_task_b4_e2e_workbench_test.dart`
4. `test/workbench_panel_mounting_m4_20261225_test.dart`
5. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

---

## 4. 文档修改记录

| 轮次 / 日期 | 文档与章节 | 改前 | 改后 | 对应审核意见 |
| --- | --- | --- | --- | --- |
| R1（2026-12-26） | `docs/plans/2026-12-26-slice-m37-background-task-center-dark-polish.md` 全文 | 无（新建文档） | 基于最新主线 `539d5007` 撰写 Slice M37 规划 R1：完整保留组 A/B 双总清单、剪映深色后台任务中心抽屉交互对齐、五态 `liveRegion` `statusBadgeKey`、全量筛选与操作 `MergeSemantics + Semantics(button, selected, enabled)`、5 项 `permanentHonestyLocks`、零时钟确定性 `buildDeterministicTaskCenterSummary` + 空载 Fail-Closed 隐藏 + 无 `Timer.` 多路复位、严格 3 文件仅增 `package:flutter/services.dart` Web-safe 边界与 T1–T5 矩阵，完成自审清零 | 首轮提交，待 `@啾啾` `@音频` `@字幕导出` `@跨端` 4/4 只读审查 |
| R2（2026-12-26） | `lib/background_task_center_panel.dart`、`test/background_task_center_panel_m37_20261226_test.dart`、本文档 | 规划 R1 待审（4/4 通过：跨端、啾啾、字幕导出、音频） | 按纯 RED（`M37_PURE_RED_EXIT_CODE=1`）→ GREEN 实施完成：新增五态 `liveRegion` `statusBadgeKey`、全量按钮 `MergeSemantics + Semantics(button, selected, enabled)` + `>=48×48dp`、`liveRegion` 横幅、5 项 `permanentHonestyLocks`、零时钟确定性 `buildDeterministicTaskCenterSummary` + 空载 Fail-Closed 隐藏 + 三路径无 `Timer.` 自动复位；`flutter analyze --no-pub` → `No issues found!`，串行 5 文件回归 → `25/25 All tests passed!`（限云端 Linux 口径） | 提请 `@啾啾` `@音频` `@字幕导出` `@跨端` 4/4 独立只读复测 |
