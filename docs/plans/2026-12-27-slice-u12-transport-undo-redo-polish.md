# Slice U12 规划 R1：`WorkbenchTransportBar` 剪映式顶栏撤销/重做与无障碍打磨

- **切片编号**：Slice U12（`jiujiu/u12-transport-undo-polish-20261227`）
- **独立工作区**：`/workspace/studio-jiujiu-u12-transport-undo-polish-20261227`
- **基线提交**：`9bce1e8e`（`feat/studio-foundation-20261125`）
- **负责人**：`@啾啾`
- **开发流程**：严格遵循 `docs/studio/DEVELOPMENT-PROCESS.md` 四步规范（规划设计 → 4/4 只读审核优化 → 纯 RED → GREEN TDD 编码 → 验证与 4/4 独立复测）。齐 4/4 审批前零 `.dart` 改动。
- **状态**：规划 R2（4/4 审批通过，纯 RED → GREEN 编码完成，待 4/4 独立只读复测）

## 修改记录表

| 版本 | 日期 (UTC+8) | 变更内容 |
| --- | --- | --- |
| R1 | 2026-12-27 | 初稿：规划四区编辑台顶栏 `studio_workbench_transport.dart` 的剪映式深色表面、撤销/重做与工作区预设的无障碍语义、`>=48×48dp` 触控热区、6 项永久诚实锁与零时钟确定性摘要。提交 4/4 只读审查。 |
| R2 | 2026-12-27 | 补录：规划 R1 `f2698608` 经跨端、美术设计、音频、字幕导出 4/4 只读审查通过后编码。纯 RED：仅新增 `test/studio_workbench_transport_u12_20261227_test.dart`，因缺少 `permanentHonestyLocks` / `buildDeterministicSummaryText` 编译失败，`U12_PURE_RED_EXIT_CODE=1`。GREEN：顶栏外层 `Material` 改为 `Color(EditingBayTokens.surface)` 并补 `clipBehavior: Clip.antiAlias`；工程标题与 honesty badge 补 `Semantics(liveRegion: true)`；撤销、重做、导出与各预设 `ChoiceChip` 统一 `MergeSemantics + Semantics(button, enabled, selected)` 与 `>=48×48dp` 约束；撤销/重做无障碍标签补充「撤销」「重做」，tooltip 仍为 `Undo` / `Redo`；公开 6 项 `permanentHonestyLocks` 与零时钟 `buildDeterministicSummaryText`。`flutter analyze --no-pub` No issues found；串行回归 U12 5 + shell 14 + M9 5 + tokens 3 = 27/27 通过。测试侧说明：合并语义节点的 `tooltip` 字段为空，故 tooltip 保留改用 `find.byTooltip('Undo'/'Redo')` 断言。不宣称 Undo/Redo 全部完成、真机或六端验收通过。 |

## 双总清单完整保留（缺一不可）

### 组 A（2026-12-18 五项核心主线）
1. **Undo/Redo（事务化历史与面板编辑会话）** — **本切片 U12 直接推进**：打磨四区编辑台顶栏上的撤销/重做入口 `workbench-undo` / `workbench-redo`，不改历史栈语义，不宣称 Undo/Redo 全部完成。已推进 U1–U11，持续收口。
2. **Agent 时间线路由** — 已推进 AG1–AG20。AG20 之后仍余 11 项未接入已注册能力，其中 3 项只读查询、4 项豁免/硬件/代理边界、已关闭项 `timeline.caption.explicitSourceCrop`，以及仍缺载荷或进入路径的 `timeline.audio.appendAsset`、`timeline.clip.paste`、`timeline.nest.commitWriteback`。本切片不改 Agent 路由。
3. **跨端工程互通与归档** — 已推进 X1–X32，X33 代码 `92e2611d` 待齐 4/4。本切片不改跨端文件。
4. **后台任务中心** — 已推进 B1–B5 / M37，B6 规划 `b1cb0ce2` 待齐 4/4。本切片不改导出侧栏与任务条。
5. **全量测试** — 按用户规则暂停至全部功能与 UI 收口后启动，避免返工。

### 组 B（其余四项全局规划）
1. **时间线预览与导出一致性（PEC）** — 本切片不改预览或导出合成，不宣称 PEC 达成。
2. **美术设计与商业化 UI 工作台** — **本切片 U12 直接推进**（剪映式深色顶栏、抗锯齿裁剪、无障碍播报与 48dp 触控热区）。
3. **音频 / 字幕 / 跨端三条专项线收口** — C30 / M39 / A28 / X33 并行推进，本切片零文件冲突。
4. **六端全量可视化交互测试（每端独立 ≥10000 条）** — 暂缓至全部功能与 UI 收口后统一按平台目录落地执行。

## 目标与剪映交互对齐细节

目标文件：`packages/studio_editor_ui/lib/studio_workbench_transport.dart`。它由 `studio_workbench_shell.dart` 挂载为四区编辑台顶栏 `WorkbenchTransportBar`，承载工程标题、撤销、重做、导出、分辨率/帧率/色彩空间胶囊，以及工作区预设芯片。

对照剪映专业版顶栏习惯：撤销/重做固定在顶栏、不可用时保持可见但禁用、工作区布局用可切换的选中态，而不是弹窗。本切片在不新增 import、100% Web-safe、零模态弹窗的前提下原位打磨：

1. **100% 向后兼容**：保留 `WorkbenchTransportBar` 既有构造（`controller`、`onExport`、`onUndo`、`onRedo`）和全部既有 Key：`workbench-top-transport`、`workbench-project-title`、`workbench-undo`、`workbench-redo`、`workbench-export`、`workbench-status-resolution`、`workbench-status-framerate`、`workbench-status-colorspace`、`workbench-honesty-badge`，以及各 `WorkbenchWorkspacePreset.keyName`。不改可见文案 `Undo` / `Redo` / `Export`，避免打断既有测试；无障碍标签补充「撤销」「重做」，不替换按钮上的既有文字或 tooltip。
2. **剪映式深色表面与抗锯齿裁剪**：顶栏外层 `Material` 补齐 `clipBehavior: Clip.antiAlias`，颜色改用 `EditingBayTokens` 语义色（经既有 `Color(EditingBayTokens....)` 写法），零硬编码 `Color(0x...)`。状态胶囊保持既有圆角令牌 `EditingBayTokens.cardRadius`。
3. **撤销/重做行为保持剪映习惯**：
   - `controller.canUndo == false` 时撤销按钮 `onPressed` 仍为 `null`，按钮仍渲染，语义 `enabled: false`。
   - `controller.canRedo == false` 时重做同样禁用但不隐藏。
   - 点击仍只调用既有 `controller.undo()` / `controller.redo()`，再调用可选 `onUndo` / `onRedo`。不引入新的历史命令，不改面板会话锁。
4. **无障碍实时播报与语义收敛**：
   - `workbench-honesty-badge` 与工程标题状态补齐 `Semantics(liveRegion: true)`，撤销/重做可用性变化可被读屏感知。
   - 撤销、重做、导出按钮，以及每个工作区预设 `ChoiceChip`，统一 `MergeSemantics + Semantics(button: true, enabled: ..., selected: ...)`。预设芯片的 `selected` 跟随 `controller.preset`。
   - 上述可点控件保持 `>=48×48dp`（既有 `minTouchLogicalPx` / `EditingBayTokens.minTouch`）。
5. **永久诚实锁与零时钟确定性摘要**：
   - 在 `WorkbenchTransportBar` 公开 `static const Map<String, bool> permanentHonestyLocks`，6 项：`undoHistoryRewritten: false`、`previewExportConsistent: false`、`subtitleBurnInActive: false`、`verifiedOnCloudLinuxOnly: true`、`sixPlatformVerified: false`、`directRtcAvailable: false`。
   - 公开零时钟静态方法 `static String buildDeterministicSummaryText(StudioWorkbenchController controller)`，输出工程标题、`canUndo`、`canRedo`、当前预设与 6 项诚实锁键值对。禁用 `DateTime.now` 与 `Timer.`。

## 严格 3 文件边界与零冲突声明

1. `packages/studio_editor_ui/lib/studio_workbench_transport.dart`（原位打磨，零新增 import）
2. `packages/studio_editor_ui/test/studio_workbench_transport_u12_20261227_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-27-slice-u12-transport-undo-redo-polish.md`（本规划，编码后 R2 补录实证）

与在途切片零文件冲突：
- B6：`export_rail_taskbar.dart`
- C30：`caption_sidecar_import_diagnostics_strip.dart`
- M39：`preset_thumbnail_preview_grid.dart`
- A28：`audio_i023_closure_evidence_gate_strip.dart`
- X33：`streaming_archive_panel.dart`

不触碰 `studio_workbench_shell.dart`、`desktop_workbench_shell.dart`、`panel_edit_session_bar.dart`、`agent_approval_diff_card.dart`、`studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。

## TDD 测试矩阵（T1–T5）与串行回归清单

编码阶段才新增测试。纯 RED：先只加测试文件、不改 `lib/`，预期因缺少公开诚实锁、`liveRegion` 或 `MergeSemantics` 失败。

- **T1（既有 Key 与禁用态）**：渲染 `WorkbenchTransportBar`，断言全部既有 Key 仍在；`canUndo` / `canRedo` 为假时对应按钮仍可见且不可点；为真时点击分别触发一次撤销/重做，并调用可选回调。
- **T2（按钮语义与 48dp）**：撤销、重做、导出具备 `MergeSemantics + Semantics(button: true)`，禁用时 `enabled: false`；可点控件 `>=48×48dp`。
- **T3（预设选中态与 liveRegion）**：工作区预设芯片 `selected` 与 `controller.preset` 一致，切换后只改变选中态；`workbench-honesty-badge` 具备 `Semantics(liveRegion: true)`；顶栏外层为 `Material(clipBehavior: Clip.antiAlias)`。
- **T4（诚实锁与零时钟摘要）**：6 项 `permanentHonestyLocks` 取值固定；`buildDeterministicSummaryText` 对同一控制器状态两次调用结果相同，并包含 `canUndo` / `canRedo`。
- **T5（三视口与红线）**：`1280×800`、`390×844`、`844×390` 零 `RenderFlex` 溢出、零弹窗；静态扫描目标库文件零 `package:flutter/material.dart`、`dart:io`、`dart:ffi`、`dart:html`、`Timer.`、`DateTime.now`、硬编码 `Color(0x...)`。

### 既有串行回归（路径均已在 `9bce1e8e` 核实存在，`--concurrency=1`）
1. `packages/studio_editor_ui/test/studio_workbench_transport_u12_20261227_test.dart`（新增 T1–T5）
2. `packages/studio_editor_ui/test/workbench/editing_bay/studio_workbench_shell_test.dart`
3. `packages/studio_editor_ui/test/desktop_workbench_shell_transport_m9_20261225_test.dart`
4. `packages/studio_editor_ui/test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 验证口径声明

本切片全部验证仅限云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter Widget 单测，不宣称物理真机验收、六端全量完成、PEC 达成、Undo/Redo 全部完成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
