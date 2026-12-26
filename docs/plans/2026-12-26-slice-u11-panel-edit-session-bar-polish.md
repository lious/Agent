# Slice U11 Plan R1: `PanelEditSessionBar` 剪映式深色面板编辑会话条打磨

> **基线**：`feat/studio-foundation-20261125` @ `0b55e7e2` · **工作区**：`/workspace/studio-jiujiu-u11-panel-session-bar-polish-20261226` · **分支**：`jiujiu/u11-panel-session-bar-polish-20261226`
> **口径声明**：本切片验收仅限云端 Linux 静态检查与串行 Flutter Widget 单测口径，不宣称物理真机验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。

## 一、双总清单（完整保留，不静默删减）
- **组 A（2026-12-18 五项总清单）**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- **组 B（剩余总清单）**：时间线预览与导出一致 PEC、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。

本切片直接推进 **组 A 第 1 项（Undo/Redo 面板会话）+ 组 B 第 2 项（美术设计与商业化 UI 工作台）**。目标是桌面页内横幅与移动底栏共用的 `PanelEditSessionBar`：面板内修改先预览，再由「应用」一次提交或由「取消」丢弃，对齐剪映面板里先看效果、再确认或放弃的习惯。组 A 第 2 项 Agent 时间线路由仍有未接入能力，本切片不把它标成完成；AG20 代码 `2ea89316` 尚未合入，因此本切片不改 `agent_approval_diff_card.dart`。

## 二、现状核对（对照代码，不把已做事项再列成缺口）
`packages/studio_editor_ui/lib/panel_edit_session_bar.dart` 已有剪映式取消/应用、`>=48×48dp` 触控、`EditingBayTokens` 深色表面，以及桌面 `panel-session-desktop-banner`、移动 `panel-session-mobile-bar`。仍缺：
- 状态文案没有 `Semantics(liveRegion: true)`，切换「待切换页签 / 未应用修改 / 实时预览」时读屏不会主动播报。
- 取消、应用按钮只有外层 `Semantics(button)`，没有 `MergeSemantics`，也没有 `enabled`。
- 没有公开的诚实锁，也没有零时钟确定性摘要。
- 桌面横幅外层是 `Container`，不是带 `clipBehavior: Clip.antiAlias` 的 `Material`。

既有文案必须原样保留，包括 `✕ 取消`、`✓ 应用`、`实时预览中`、`未应用修改`、`切换至「…」前请先应用或取消当前修改`。冻结测试 `test/u2_panel_edit_session_ux_20261224_test.dart` 与 `test/undo_redo/u5_panel_session_and_mask_ui_20261225_test.dart` 按这些 Key 点击，不得改 Key，也不得改按钮文字。

## 三、剪映对齐与核心设计（原位打磨，零新增 import）
目标文件只使用 `package:material_ui/material_ui.dart` 与 `workbench_editing_bay_theme.dart`，**零新增 import**，100% Web-safe。

1. **100% 保留兼容构造与既有 Key**
   - 构造参数 `label`、`opCount`、`hasChanges`、`compact`、`onCancel`、`onApply`、`pendingTabLabel` 全部保留。
   - 既有 Key 全部保留：`panel-session-cancel-btn`、`panel-session-apply-btn`、`panel-session-mobile-bar`、`panel-session-desktop-banner`。
   - 新增静态 Key：`statusBadgeKey` = `Key('panel-session-u11-status-badge')`。

2. **三态 `Semantics(liveRegion: true)` 状态徽标**（只使用组件已有的真实状态，不编造第四、第五态）
   - 优先级 1：`pendingTabLabel` 非空 → 沿用原文「切换至「$pendingTabLabel」前请先应用或取消当前修改」，`EditingBayTokens.statusWarn`。
   - 优先级 2：`hasChanges` → 沿用原文「$_displayLabel · 未应用修改（$opCount 项预览）」，`EditingBayTokens.statusWarn`。
   - 优先级 3：其余 → 沿用原文「$_displayLabel · 实时预览中」，`EditingBayTokens.statusInfo`。
   - 桌面与移动都把这段状态文案放进 `statusBadgeKey`，并设 `liveRegion: true`。不另写一套会和冻结文案冲突的新句子。

3. **触控与无障碍**
   - 取消、应用按钮改为 `MergeSemantics + Semantics(button: true, enabled: true)`，触控热区保持 `>= EditingBayTokens.minTouch`（48×48dp）。
   - 按钮 Key 仍挂在可点击的 `InkWell` 上，保证既有 `tester.tap(find.byKey(...))` 命中。
   - 桌面横幅外层改为 `Material(clipBehavior: Clip.antiAlias)`，圆角与表面色继续用 `EditingBayTokens`。
   - 零硬编码 `Color(0x`、零弹窗。

4. **诚实锁**
   - 公开 `PanelEditSessionBar.permanentHonestyLocks`：`sixPlatformVerified=false`、`physicalPresentationVerified=false`、`previewExportConsistent=false`、`verifiedOnCloudLinuxOnly=true`。
   - 提供零时钟 `buildDeterministicSummaryText()`，只拼接当前标签、操作数、是否有未应用修改、是否处于待切换页签，以及上述诚实锁。不引入 `DateTime.now` 或 `Timer.`。
   - 本切片不新增复制按钮，避免改动既有布局宽度导致窄屏溢出；摘要只作为可测试的纯函数。

5. **不改行为**
   - 不改应用/取消的回调语义，不改面板会话的撤销边界，不打开 `syncLock`，不改编辑器命令逆操作矩阵。

## 四、严格 3 文件边界与冲突
1. `packages/studio_editor_ui/lib/panel_edit_session_bar.dart`
2. `packages/studio_editor_ui/test/panel_edit_session_bar_u11_20261226_test.dart`（新增 T1–T5）
3. `docs/plans/2026-12-26-slice-u11-panel-edit-session-bar-polish.md`

与在途切片零文件冲突：A26 只改 `audio_envelope_loudness_strip.dart`，C28 只改 `caption_export_readiness_gate_strip.dart`，AG20 只改 `agent_approval_diff_card.dart`，X32 只改 `compute_schedule_status_card.dart`。

红线：零 `dart:io` / `dart:ffi` / `dart:isolate` / `dart:html` / `package:flutter/material.dart` / `Color(0x` / `showDialog` / `AlertDialog` / `SimpleDialog` / `showModalBottomSheet` / `DateTime.now` / `Timer.`。不触碰 `remainingAcceptance`、冻结测试、`LICENSE.core`、`schemas/project.schema.json`、`docs/implementation/`、SQLite。

## 五、测试矩阵（规划齐 4/4 后才按纯 RED → GREEN）
- **T1**：保留 4 枚既有 Key 与 `✕ 取消` / `✓ 应用` 文案；三态徽标文案与 `liveRegion: true`。
- **T2**：取消、应用按钮具备 `MergeSemantics + Semantics(button, enabled)`，Key 仍可点击并分别触发 `onCancel` / `onApply`。
- **T3**：`buildDeterministicSummaryText()` 两次调用结果相同，且包含 4 项诚实锁；源码不含 `Timer.` 与 `DateTime.now`。
- **T4**：`1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex` 溢出、零弹窗，取消与应用 `>=48×48dp`。桌面用 `compact: false`，移动用 `compact: true`。
- **T5**：静态 Web-safe 与红线守卫。

串行回归（`--concurrency=1`），路径已在基线 `0b55e7e2` 核实存在：
1. `test/panel_edit_session_bar_u11_20261226_test.dart`
2. `test/u2_panel_edit_session_ux_20261224_test.dart`
3. `test/undo_redo/u5_panel_session_and_mask_ui_20261225_test.dart`
4. `test/strip_editing_bay_tokens_conformance_20261219_test.dart`

## 六、修订记录
| 版本 / 日期 | 修改内容 |
| --- | --- |
| R1 / 2026-12-26 | 基于主线 `0b55e7e2` 撰写 U11 规划 R1：原位打磨 `PanelEditSessionBar` 的三态 liveRegion 状态、按钮合并语义与诚实锁；保留既有 Key 与剪映式取消/应用文案；避开尚未合入的 AG20 所改文件。纯规划，齐 4/4 前不编码。 |
| R2 / 2026-12-27 | 规划 R1 经跨端、音频、字幕导出、美术设计齐 4/4 通过后，先把主线 `1b25f935`（已合入 A26、C28、AG20）以 merge 方式并入本分支（合并提交 `dc457de6`，无冲突），再按纯 RED → GREEN 实现。纯 RED：仅新增 `test/panel_edit_session_bar_u11_20261226_test.dart`、零改 `lib/`，`U11_PURE_RED_EXIT_CODE=1`，`+0 -5`（T1 状态徽标 Key 缺失、T2 缺 MergeSemantics、T3 缺诚实锁与摘要、T4 桌面横幅仍为 Container、T5 缺 MergeSemantics）。GREEN：`panel_edit_session_bar.dart` 新增 `statusBadgeKey`（`panel-session-u11-status-badge`）与三态 `Semantics(liveRegion: true)`，取消/应用改为 `MergeSemantics + Semantics(button: true, enabled: true)` 且 Key 仍在 `InkWell` 上，桌面横幅外层改为 `Material(clipBehavior: Clip.antiAlias)`（底部 8px 外边距移到外层 `Padding`），新增公开 `permanentHonestyLocks`（4 项）与零时钟 `buildDeterministicSummaryText()`，不新增复制按钮，零新增 import；桌面状态点在待切换页签时按优先级取 `statusWarn`。U11 测试 `+5 All tests passed!`；`flutter analyze --no-pub` 两个改动 dart 文件 `No issues found!`；串行回归（`--concurrency=1`）U11 `5` + U2 `6` + U5 `9` + EditingBayTokens `3` = `23/23 All tests passed!`；红线扫描 CLEAN。严格 3 文件边界。为让纯 RED 以断言失败而非编译失败呈现，T1 用 Key 字符串 `panel-session-u11-status-badge` 查找徽标，T3 以源码声明加 `dynamic` 调用校验公开 API。限云端 Linux 静态检查与串行 Flutter Widget 单测口径。 |
