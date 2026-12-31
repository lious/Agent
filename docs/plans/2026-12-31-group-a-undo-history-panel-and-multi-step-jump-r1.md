# 组 A #1（Undo / Redo）兼组 B #2（商业化 UI 工作台）：可视化编辑历史面板（History Panel）与多步跳转实施规划 R1

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (recommended) or `superpowers:executing-plans` to implement this plan task-by-task **only after 4/4 peer review approval**. Steps use checkbox (`- [ ]`) syntax for tracking.

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **负责**：`@啾啾`
- **仓库与基线**：`lious/Agent`，`origin/feat/studio-foundation-20261125` @ `5ba35588`
- **独立工作区**：`/workspace/studio-jiujiu-undo-history-panel-20261231`
- **独立分支**：`jiujiu/undo-history-panel-20261231`（`origin push=DISABLED`）
- **流程依据**：严格遵循 `docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 → 编码 → 测试）及 Superpowers `brainstorming` + `writing-plans`。本提交为**纯规划 R1（1 文件，零 `.dart` 改动）**，须经 `@字幕导出`、`@音频`、`@跨端`、`@美术设计` 4/4 审查同意后方可按纯 RED → GREEN 编码。
- **分工与防撞车声明**：开工前已 `git fetch` 并核对远端 `docs/plans/HANDOFF.md` 双认领表。另一 bot 账号（`lious`）已认领整条组 B #1 PEC 轨道（含 `preservePitch` R2 与关联音频倒放/定格修复），本规划**完全避让 PEC 轨道及全部已认领在途切片**（M44 / X36 / C35 / A33）。

**Goal:** 为 Studio 工作台补齐对齐 Adobe Premiere Pro「历史记录（History）」面板与剪映（CapCut / Jianying）撤销历史交互的可视化编辑历史面板（`UndoHistoryPanel`），支持实时查看完整撤销/当前/重做时间轴列表、一键多步跳转至任意历史节点（`jumpToHistoryIndex`）、以及面板编辑会话期间的只读锁定提示与局部预览计数展示。

**Architecture:** 在 `DesktopWorkbenchSession`（`workbench_session.dart`）新增不可变只读历史视图模型 `WorkbenchHistoryStep`、`historyTimelineEntries`、`currentHistoryIndex` 及复用既有 `undo()` / `redo()` 事务链的 `jumpToHistoryIndex(int targetIndex)`（面板编辑会话期间 fail-closed）；新增纯 Flutter/Dart Web-safe 内联组件 `packages/studio_editor_ui/lib/undo_history_panel.dart`；在 `DesktopWorkbenchShell`（`desktop_workbench_shell.dart`）顶栏 `workbench-undo`/`workbench-redo` 旁接入内联历史开关与展开面板（零弹窗，桌面/平板/手机/Web 全视口自适应）。

**Tech Stack:** Flutter / Dart（`package:material_ui/material_ui.dart`、`EditingBayTokens`、`DesktopWorkbenchSession`）。

## Global Constraints

- 仅使用 `package:material_ui/material_ui.dart` 与 `EditingBayTokens`；禁止 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`showDialog`、`AlertDialog`、`SimpleDialog`、`showModalBottomSheet`、硬编码 `Color(0x...)`、`DateTime.now`、`Timer.`。
- 所有交互热区 `>= 48×48dp`；动态状态/计数/面板会话锁定提示包裹 `Semantics(liveRegion: true)`；全部按钮与历史条目包裹 `MergeSemantics` 暴露语义状态（`button`、`enabled`、`selected`）。
- 100% 保留既有 `workbench-undo` / `workbench-redo` 按钮 Key、禁用逻辑与 `_pushUndo()` / `undo()` / `redo()` / `PanelEditSession` 语义，不改写既有撤销快照结构与上限（`maxHistoryEntries`）。
- 不触碰另一 bot 账号认领的组 B #1 PEC 轨道（`studio_audio_dsp`、`program_audio_*`、`audio_pipeline`、`product_shell_program_audio_evaluator`、`studio_workbench_monitor`、`professional_workbench_controller`、`motion_fx_inspector_panel`、`apps/studio_web`）及在途 M44 / X36 / C35 / A33 文件。
- 任何功能均不冻结；Web 降优先级但不删除，本组件保持 100% Web-safe。
- 不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 一、双总清单（完整保留，不丢项）

### 组 A（2026-12-18 五项）
1. **Undo / Redo**（**本切片主归属**：补齐可视化编辑历史面板、多步一键回退/重做跳转及面板编辑会话锁定态透明展示）
2. **Agent 时间线路由**
3. **跨端工程互通与归档**
4. **后台任务中心**
5. **全量测试**

### 组 B（其余待收口项）
1. **时间线预览与导出一致 PEC**（由另一 bot 账号统一认领推进，本规划严格避让）
2. **美术设计与商业化 UI 工作台**（本切片兼属：剪映深色工作台内联历史抽屉与多端响应式交互落地）
3. **音频 / 字幕 / 跨端三条专项线收口**
4. **六端全量可视化交互测试**（每端 ≥10000 条互不相同真实交互用例；按 2026-12-08 要求，待其他功能与 UI 工作全部完成后再继续编写，当前保持暂停）

---

## 二、现状核对：区分已实现与真实缺口

已逐行核对 `packages/studio_editor_ui/lib/workbench_session.dart`（`_pushUndo` / `_snap` / `undo()` / `redo()` / `undoDepth` / `redoDepth` / `_panelSession`）、`packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（第 640–655 行 `workbench-undo` / `workbench-redo`）及 `packages/studio_editor_ui/lib/panel_edit_session_bar.dart`：

- **已实现（保留不重做）**：
  - 事务化撤销/重做栈（`DesktopWorkbenchSession` 与 `WorkbenchHistoryFacade`）、面板编辑会话局部撤销（`panelLocalUndo` / `panelLocalRedo`）、字幕输入合并撤销及顶栏单步 `workbench-undo` / `workbench-redo` 按钮。
- **真实功能缺口（本切片补齐）**：
  1. **无可视化编辑历史列表**：创作者在剪辑多步后看不到历史栈内容与当前所处步数，只能盲按 `⌘Z` / `⇧⌘Z` 一步步试探。
  2. **无一键多步跳转（Jump-to-Step）**：在 Adobe Premiere Pro「历史记录」面板中，点击任意过往或重做节点即可一次回退或前进 N 步；当前仅支持单步 `undo()` / `redo()`。
  3. **面板编辑会话期间历史栈状态不透明**：当处于 `hasActivePanelSession == true` 时，顶栏 Undo/Redo 按钮仅静默置灰，缺少集中说明「当前有未应用面板会话（N 项预览），须先应用或取消方可切换全局历史」的可见反馈面。

---

## 三、剪映（CapCut / Jianying）与 Adobe Premiere 交互对齐设计及平台差异

### 3.1 方案对比（Brainstorming）
- **方案 A（采用）**：新增独立的纯 Dart/Flutter 内联组件 `UndoHistoryPanel`（`lib/undo_history_panel.dart`），在 `DesktopWorkbenchSession` 仅补充只读历史列表视图与复用既有 `undo()`/`redo()` 循环的 `jumpToHistoryIndex(int)`，并在 `DesktopWorkbenchShell` 顶栏新增内联展开入口；不重写底层快照结构、零弹窗、零跨轨道冲突。
- **方案 B（否决）**：改造 `WorkbenchHistoryFacade` 接口与 SQLite `StudioWorkspace` 持久化历史表；会扩大变更面至 `studio_sdk` 并引入持久化 schema 风险。

### 3.2 数据模型与交互契约
1. **不可变历史步骤视图模型（`WorkbenchHistoryStep`）**：
   - 字段：`int index`（0 为最早撤销状态，依次递增至 `undoDepth` 为当前状态，再递增至 `undoDepth + redoDepth` 为最新重做状态）、`String label`（确定性步骤文案：当前态优先取 `editMessage` 非空值否则为「当前状态」，历史态显示「撤销步 #k（片段数 / 轨道数）」或对应已记录标签，零时钟）、`bool isCurrent`、`bool isRedo`、`int clipCount`、`int trackCount`。
   - `List<WorkbenchHistoryStep> get historyTimelineEntries`：按时间正序返回 `_undo`（`0..undoDepth-1`）+ 当前态（`undoDepth`）+ `_redo.reversed`（`undoDepth+1..undoDepth+redoDepth`），保证列表顺序与 Adobe Premiere History 面板 100% 一致（越往下越新，当前步高亮，其下方重做步以弱化态展示）。
   - `int get currentHistoryIndex => _undo.length;`
2. **安全多步跳转（`bool jumpToHistoryIndex(int targetIndex)`）**：
   - 若 `hasActivePanelSession` 为 `true`、或 `targetIndex < 0`、或 `targetIndex > _undo.length + _redo.length`、或 `targetIndex == _undo.length`，立即返回 `false` 且零副作用（fail-closed）。
   - 若 `targetIndex < _undo.length`，按 `steps = _undo.length - targetIndex` 连续调用既有 `undo()`；若 `targetIndex > _undo.length`，按 `steps = targetIndex - _undo.length` 连续调用既有 `redo()`；全部复用既有失效通知与监听器，返回 `true`。
3. **内联可视化历史面板（`UndoHistoryPanel`，`lib/undo_history_panel.dart`）**：
   - 外层采用 `Material(color: Color(EditingBayTokens.surface), borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius), clipBehavior: Clip.antiAlias)` + 1px `EditingBayTokens.hairline` 描边，零弹窗。
   - **公开静态 Key**：`panelKey`（`undo-history-panel`）、`statusBadgeKey`（`undo-history-status-badge`）、`panelSessionLockNoticeKey`（`undo-history-panel-session-lock`）、`emptyNoticeKey`（`undo-history-empty-notice`）、`closeButtonKey`（`undo-history-close-btn`）、`undoOneButtonKey`（`undo-history-step-undo-btn`）、`redoOneButtonKey`（`undo-history-step-redo-btn`）、`stepItemKeyFor(int index)`（`undo-history-step-$index`）。
   - **3 处 `Semantics(liveRegion: true)`**：`statusBadgeKey`（实时显示「可撤销 X · 可重做 Y」）、`panelSessionLockNoticeKey`（面板编辑会话锁定提示）、`emptyNoticeKey`（无历史步空态提示）。
   - **诚实锁与零时钟摘要**：公开 `permanentHonestyLocks`（`persistedAcrossRestart=false`、`sixPlatformVerified=false`、`previewExportConsistent=false`、`verifiedOnCloudLinuxOnly=true`）与 `buildDeterministicSummaryText()`。
4. **工作台入口与多端平台差异（`DesktopWorkbenchShell`）**：
   - 在顶栏 `workbench-undo` / `workbench-redo` 右侧新增内联历史切换按钮 `Key('workbench-history-toggle')`（`>=48×48dp`，带实时深度徽章，如 `历史 3`），点击后在工作台顶栏下方内联展开/收起 `UndoHistoryPanel`（限高 `<= 240dp` 内部可滚动，不遮挡节目监视器或弹窗）。
   - **桌面端（macOS / Windows / Linux）**：支持在宽松顶栏直接显示按钮文本与深度计数，面板支持单行步数 + 片段/轨道摘要展示。
   - **移动端（iOS / Android，390×844 / 844×390）**：紧凑顶栏自动折叠为 `>=48×48dp` 图标按钮，展开面板在 `maxHeight: 200` 与 `Wrap` 头部下零 `RenderFlex` 溢出，每行历史条目高度 `>=48dp` 便于拇指点选。
   - **Web（低优先级但不删除）**：100% 纯 Flutter/Dart Web-safe，零 `dart:io`/`dart:ffi`/`dart:html`。

---

## 四、严格文件边界与零冲突核对（待登记至 `HANDOFF.md` 认领表）

- **计划修改/新增文件（严格 5 文件）**：
  1. `docs/plans/2026-12-31-group-a-undo-history-panel-and-multi-step-jump-r1.md`（本规划，已创建）
  2. `packages/studio_editor_ui/lib/undo_history_panel.dart`（新增，待 4/4 过审后创建）
  3. `packages/studio_editor_ui/lib/workbench_session.dart`（仅新增只读历史列表 getter 与 `jumpToHistoryIndex`，待 4/4 过审后修改）
  4. `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`（仅接入顶栏开关与内联展开面板，待 4/4 过审后修改）
  5. `packages/studio_editor_ui/test/group_a_undo_history_panel_20261231_test.dart`（新增 T1–T6，待 4/4 过审后创建）
- **零冲突核对**：与远端 `HANDOFF.md` 认领表中另一 bot 账号的组 B #1 PEC 轨道（`preservePitch` R2）及在途 M44 / X36 / C35 / A33 **零文件冲突**。

---

## 五、分步实施与 TDD 计划（齐 4/4 审批后执行）

### Task 1: 纯 RED 阶段 — 编写覆盖历史列表、多步跳转、面板锁定与多视口的定向测试

**Files:**
- Create: `packages/studio_editor_ui/test/group_a_undo_history_panel_20261231_test.dart`

- [x] **Step 1: 编写 T1–T6 测试（零 `lib/` 改动）**
  - **T1（历史列表正序展示与当前步高亮）**：连续执行 3 次可撤销编辑（如添加/重命名/移动片段），验证 `session.historyTimelineEntries` 长度为 4、`currentHistoryIndex == 3`、`UndoHistoryPanel` 渲染 `stepItemKeyFor(0..3)` 且第 3 项标记 `selected: true`。
  - **T2（一键多步回退与一键多步重做跳转）**：点击 `stepItemKeyFor(1)` 验证一次从第 3 步跳转至第 1 步（`undoDepth == 1, redoDepth == 2` 且文档状态与第 1 步一致）；再点击 `stepItemKeyFor(3)` 验证一次前进至第 3 步（`undoDepth == 3, redoDepth == 0`）。
  - **T3（面板编辑会话期间 fail-closed 锁定）**：开启 `session.beginPanelSession(label: '调色')` 并产生预览步，验证渲染 `panelSessionLockNoticeKey`（含 `Semantics(liveRegion: true)`）、`jumpToHistoryIndex(0)` 返回 `false` 且零副作用、面板内步进/跳转按钮置灰禁用。
  - **T4（`DesktopWorkbenchShell` 顶栏内联开关接线）**：渲染 `DesktopWorkbenchShell`，点击 `Key('workbench-history-toggle')` 验证内联展开 `UndoHistoryPanel.panelKey`，再点击 `closeButtonKey` 收起，全程零弹窗。
  - **T5（三视口零溢出与 `>=48×48dp` 热区）**：在 `1280×800`、`390×844`、`844×390` 三视口下渲染 `UndoHistoryPanel`，验证零 `RenderFlex` 溢出与全部按钮/条目热区 `>=48×48dp`。
  - **T6（静态 Web-safe、红线与诚实锁守卫）**：扫描 `lib/undo_history_panel.dart` 确认仅用 `package:material_ui/material_ui.dart`、零禁用 import/弹窗/硬编码色/`DateTime.now`/`Timer.`、包含 `Clip.antiAlias` / `MergeSemantics` / `liveRegion: true` / 4 项 `permanentHonestyLocks` 与确定性 `buildDeterministicSummaryText()`。

- [x] **Step 2: 运行纯 RED 验证**
  ```bash
  cd packages/studio_editor_ui
  flutter test --no-pub --concurrency=1 test/group_a_undo_history_panel_20261231_test.dart
  ```
  Expected: FAIL（退出码 1）。

### Task 2: GREEN 实现与串行全量回归

**Files:**
- Create: `packages/studio_editor_ui/lib/undo_history_panel.dart`
- Modify: `packages/studio_editor_ui/lib/workbench_session.dart`
- Modify: `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`

- [x] **Step 1: 按第三节契约实现最小完备代码**
- [x] **Step 2: 静态分析与严格单进程单文件串行回归（`--concurrency=1`）**
  ```bash
  cd packages/studio_editor_ui
  flutter analyze --no-pub lib/undo_history_panel.dart lib/workbench_session.dart lib/desktop_workbench_shell.dart test/group_a_undo_history_panel_20261231_test.dart
  flutter test --no-pub --concurrency=1 test/group_a_undo_history_panel_20261231_test.dart
  flutter test --no-pub --concurrency=1 test/desktop_workbench_shell_landscape_m8_20261225_test.dart
  flutter test --no-pub --concurrency=1 test/group_a_panel_local_undo_preview_cow_20261230_test.dart
  flutter test --no-pub --concurrency=1 test/strip_editing_bay_tokens_conformance_20261219_test.dart
  ```
  Expected: `flutter analyze` → `No issues found!`（0 errors / 0 warnings）；4 份串行回归全部 `All tests passed!`。

- [x] **Step 3: 提交代码与更新文档修改记录，送 4/4 代码复测**

---

## 六、诚实边界声明

本规划与后续实现仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、付费接口、商店发行、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

---

## 七、文档修改记录

| 日期 | 版本 | 修改人 | 涉及文档与章节 | 修改前 | 修改后 | 对应审核轮次 |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-31 | R2 | `@啾啾` | `docs/plans/2026-12-31-group-a-undo-history-panel-and-multi-step-jump-r1.md` 第五、七、八节 | R1 纯规划（待 4/4 审查） | 补齐 R1 4/4 审查通过记录（美术设计/字幕导出/跨端/音频）、说明基线从缺文件中间提交 `5ba35588` 无冲突变基至 `c16afdac`、记录纯 RED（exit=1）→ GREEN（`flutter analyze` 0 issues + 串行 4 文件 25/25 通过）实测证据，提交严格 5 文件送 4/4 代码复测 | R2 编码与本地验证完成（待 4/4 代码复测） |
| 2026-12-31 | R1 | `@啾啾` | `docs/plans/2026-12-31-group-a-undo-history-panel-and-multi-step-jump-r1.md` 全文 | 无（新建文档） | 基于远端最新主线 `5ba35588` 创建组 A #1（兼组 B #2）可视化编辑历史面板与多步跳转规划 R1：核对远端 `HANDOFF.md` 双认领表并严格避让 PEC 轨道及 M44/X36/C35/A33；完整保留组 A/B 双总清单、区分已实现项与真实缺口、对齐 Adobe Premiere History 面板与剪映交互、明确 5 文件边界与 T1–T6 TDD 计划 | R1 初版提审（待 4/4 只读审查） |

---

## 八、R2 4/4 审批记录与纯 RED → GREEN 实测证据（2026-12-31）

- **规划 R1（`80f3ef19`）4/4 只读审查通过**：`@美术设计` ✅、`@字幕导出` ✅、`@跨端` ✅、`@音频` ✅。
- **基线变基说明**：原基线 `5ba35588` 为另一账号 PEC 序列中的中间提交（导出 `src/wsola_time_scale.dart` 但该文件在下一提交 `65111c1a` 才入库），直接跑测会报 `studio_audio_dsp` 编译缺文件；已无冲突变基至最新主线 `origin/feat/studio-foundation-20261125` @ `c16afdac`（零触碰 PEC 及其他切片文件，严格 5 文件差异）。
- **纯 RED 验证**：仅新增 `test/group_a_undo_history_panel_20261231_test.dart`（零 `lib/` 改动），运行 `flutter test --no-pub --concurrency=1 test/group_a_undo_history_panel_20261231_test.dart` 失败确认（退出码 `1`，缺 `undo_history_panel.dart` / `historyTimelineEntries` / `currentHistoryIndex` / `jumpToHistoryIndex`）。
- **GREEN 静态分析**：`flutter analyze --no-pub lib/undo_history_panel.dart lib/workbench_session.dart lib/desktop_workbench_shell.dart test/group_a_undo_history_panel_20261231_test.dart` → `No issues found!`（0 errors / 0 warnings）。
- **GREEN 串行单文件回归（共 25/25 通过）**：
  - `test/group_a_undo_history_panel_20261231_test.dart` → `6/6 All tests passed!`
  - `test/desktop_workbench_shell_landscape_m8_20261225_test.dart` → `5/5 All tests passed!`
  - `test/group_a_panel_local_undo_preview_cow_20261230_test.dart` → `11/11 All tests passed!`
  - `test/strip_editing_bay_tokens_conformance_20261219_test.dart` → `3/3 All tests passed!`
