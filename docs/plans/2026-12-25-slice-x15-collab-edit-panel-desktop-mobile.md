# Slice X15: `CollabEditPanel` 深色剪辑台分层、分类筛选芯片与确定性协作摘要复制（桌面 / 移动端主路径）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:test-driven-development and superpowers:verification-before-completion. 本文件为 **规划 R1（纯文档，零代码变更）**，须经四方（`@啾啾`、`@字幕导出`、`@音频`、`@美术设计`）**4/4 审查通过** 后方可进入纯 RED → GREEN 编码。

**Goal:** 在不改动 `EditorCollabEditController` / `ProjectCommandCollabPort` 协作协议、不改动构造器签名、不破坏全部既有 `Key` 与命令栈（1 步 Undo/Redo）的前提下，为 `packages/studio_editor_ui/lib/collab_edit_panel.dart`（XD-008 同会话跨端编辑提案与冲突面板）补齐桌面与移动端高优先级体验：统一 `EditingBayTokens` 深色分层与 `>=48×48dp` 触控规范、头部状态徽章、3 枚分类筛选芯片（`全部` / `冲突` / `状态与同步`）及原位空态，以及带 5 项永久诚实锁的确定性协作摘要剪贴板复制与自动复位回执。

**Architecture:** 仅将 `CollabEditPanel` 从 `StatelessWidget` 升级为轻量 `StatefulWidget`（仅持有 `_filter` 与 `_copiedSummary` 两项局部 UI 状态，并监听 `controller` 变更以自动复位复制回执），严禁引入任何 `DateTime.now()`、`Timer`、弹窗或硬编码色值。所有操作按钮与筛选芯片均统一为 `>= EditingBayTokens.minTouch`（`48×48dp`），在 `1280×800`、`390×844`、`844×390` 三视口下零 `RenderFlex` 溢出。

**Tech Stack:** Dart / Flutter（`package:material_ui/material_ui.dart` + `package:flutter/services.dart`），100% Web-safe（零 `dart:io`/`dart:ffi`/`dart:html`）。

---

## §1 总清单对齐（保留两组原文，零删减）

- **A 组（2026-12-18 五项总清单）**：Undo/Redo、Agent 时间线路由、跨端工程互通与归档、后台任务中心、全量测试。
- **B 组（剩余总清单）**：PEC 预览与导出一致、美术设计与商业化 UI 工作台、音频/字幕/跨端三条专项线收口、六端全量可视化交互测试。

本切片直接推进 **A 组「跨端工程互通与归档」+ B 组「跨端专项线收口」与「美术设计与商业化 UI 工作台」**，优先落地桌面端与移动端同会话协作主路径（非 Web-only 切片）。

---

## §2 剪映（CapCut / Jianying）交互逻辑对齐与现状痛点

对照剪映专业版桌面端与移动端的深色暗房面板交互习惯，现网 `collab_edit_panel.dart`（基线 `8e721dcf`）存在 4 处明显缺口：

1. **视觉分层缺失**：文件已导入 `workbench_editing_bay_theme.dart`，但正文中**零引用 `EditingBayTokens`**，所有状态行与冲突行均裸露为默认 `ListTile` / `OutlinedButton`，缺少剪映式 `surface` / `surfaceRaised` / `hairline` 卡片分层与语义状态色（`statusError` / `statusOk` / `statusWarn` / `statusInfo`）。
2. **触控热区与窄屏排布风险**：`collab-submit-button`、`collab-receive-button`、`collab-lease-toggle` 及每个冲突行的 4 枚裁决按钮均未设置 `>=48×48dp` 最小热区；`ListTile.trailing` 在 `390×844` 竖屏 / `844×390` 横屏下易挤压左侧文案。
3. **无 1-tap 聚焦筛选**：剪映多状态面板顶部习惯以紧凑单行状态胶囊 + 筛选芯片让剪辑师一键只看「冲突」或「状态与同步」；当前所有行线性堆叠，移动端查看冲突需要长距离滚动。
4. **无确定性诊断摘要复制**：跨端多设备同会话排查冲突与租约状态时，用户需要一键复制确定性纯文本摘要（含 5 项永久诚实锁），并获得原位即时回执（零模态弹窗，状态变化或切换筛选即自动复位）。

---

## §3 全局约束与红线（Global Constraints）

- **工作边界**：仅在云端独立工作区 `/workspace/studio-x15-collab-edit-desktop-mobile-20261225`（分支 `kuaduan/x15-collab-edit-desktop-mobile-20261225`，基线 `8e721dcf`，`origin push=DISABLED`）开发；不碰共享检出 `/workspace/agent-foundation-20261125`、不碰他人工作区、不碰用户 Mac 工程；不自动推送、不合并 `main`、不 `force-push`。
- **严格 3 文件变更（编码阶段）**：
  1. `docs/plans/2026-12-25-slice-x15-collab-edit-panel-desktop-mobile.md`
  2. `packages/studio_editor_ui/lib/collab_edit_panel.dart`（仅新增 1 条 `import 'package:flutter/services.dart';`）
  3. `packages/studio_editor_ui/test/collab_edit_panel_x15_20261225_test.dart`
- **零文件冲突矩阵**：与主线 `8e721dcf` 及所有在途切片（`@啾啾` U10 `desktop_workbench_shell.dart`、`@字幕导出` C13 `caption_export_readiness_gate_strip.dart`、`@音频` A16 `audio_mixer_keyframes_strip.dart`、`@啾啾` AG7 `agent_approval_diff_card.dart`）**严格零文件冲突**。
- **不变量与禁用清单**：
  - 不改 `EditorCollabEditController` / `ProjectCommandCollabPort` 的同步协议、账本写入、提案应用或冲突解决语义；不改 `CollabEditPanel` 构造器签名（`{super.key, required this.controller, this.persisted = false, this.usingMemoryPort = false}`）。
  - 零硬编码 `Color(0x...)`、零 `package:flutter/material.dart`、零 `dart:io`/`dart:ffi`/`dart:html`、零 `showDialog`/`AlertDialog`/`\bDialog\b`/`showModalBottomSheet`、零 `DateTime.now`/`Timer.`、零 `package:studio_sdk/studio_sdk.dart`。
  - 不改字幕导出/样式/烧录/`CaptionStore`，不改音频 `SetAudioTrackState`/`syncLock`/underrun，不改编辑器逆操作主路径，不改 `studio_editor_ui.dart` barrel 或 `workbench_editing_bay_theme.dart`。
  - **5 项永久诚实锁**（写入确定性摘要且永不宣称已完成）：
    1. `directRtcAvailable=false`（托管网络策略下直连 RTC 候选不可用，不重试不绕过）
    2. `sixPlatformVerified=false`（云端 Linux 静态检查与 Widget 单测不代表六端或真机通过）
    3. `previewExportConsistent=false`（PEC 预览与导出仍未整体一致）
    4. `i023Closed=false`（I-023 间歇 Pulse underrun 未关闭）
    5. `physicalPresentationVerified=false`（未经过真机显示与交互验收）

---

## §4 详细设计

### 4.1 100% 保留全部既有 `Key` 与文案语义

以下全部既有 `Key` 与文案保持原样，确保所有既有协作测试零改动通过：
- `Key('collab-edit-panel')`（`ExpansionTile`，默认 `CollabPanelFilter.all`）
- `Key('collab-persistence-status')`（含 `'协作账本已落盘（sidecar）'` / `'尚未持久（内存）'` 及绑定文案）
- `Key('collab-truncated-snapshot-status')`（条件渲染，保留既有截断快照说明文案）
- `Key('collab-sync-path')`（`controller.syncPathLabel`）
- `Key('collab-submit-local')` + `Key('collab-submit-button')`
- `Key('collab-receive-remote')` + `Key('collab-receive-button')`
- `Key('collab-lease-status')` + `Key('collab-lease-toggle')`（保留 `'Writer lease held by ${controller.deviceId}'` / `'Writer lease not held'` / `'Release lease'` / `'Acquire lease'`）
- `Key('collab-revision')`、`Key('collab-pending-count')`
- `Key('collab-last-error')`、`Key('collab-last-outcome')`、`Key('collab-last-audit')`
- 冲突行：`Key('collab-conflict-row-$id')`、`Key('collab-accept-local-$id')`、`Key('collab-accept-remote-$id')`、`Key('collab-rebase-$id')`、`Key('collab-manual-merge-$id')`

### 4.2 新增公开类型、工具方法与 `Key`

1. **枚举 `CollabPanelFilter`**：`enum CollabPanelFilter { all, conflicts, sync }`（默认 `CollabPanelFilter.all`）。
2. **头部状态徽章 `Key('collab-edit-status-badge')`**：
   - `conflicts.isNotEmpty` → `statusError`，文案 `'有冲突 ${conflicts.length}'`
   - 否则 `controller.holdsWriterLease` → `statusOk`，文案 `'持有写租约'`
   - 否则 → `statusWarn`，文案 `'只读待租约'`
3. **紧凑工具栏（单行水平 `SingleChildScrollView(scrollDirection: Axis.horizontal)`，含 3 枚筛选芯片 + 复制按钮，全部 `>= 48×48dp`）**：
   - `Key('collab-filter-all')`：`全部`
   - `Key('collab-filter-conflicts')`：`冲突(${conflicts.length})`
   - `Key('collab-filter-sync')`：`状态与同步`
   - `Key('collab-copy-summary')`：`复制协作摘要`
   - 选中芯片使用 `EditingBayTokens.accent` 背景 + `EditingBayTokens.onAccent` 前景，未选中芯片使用 `EditingBayTokens.surfaceRaised` + `EditingBayTokens.hairline` 边框。
4. **原位筛选空态 `Key('collab-filter-empty')`**：
   - 仅当 `_filter == CollabPanelFilter.conflicts && conflicts.isEmpty` 时渲染深色提示卡：`当前无待解决冲突，可切换「全部」或「状态与同步」查看会话状态。`
5. **纯静态确定性摘要 `CollabEditPanel.buildDeterministicCollabSummary(...)`**：
   ```dart
   static String buildDeterministicCollabSummary({
     required EditorCollabEditController controller,
     required bool persisted,
     required bool usingMemoryPort,
     CollabPanelFilter activeFilter = CollabPanelFilter.all,
   })
   ```
   - 输出确定性多行纯文本（按 `proposalId` 字典序稳定排列冲突项），包含：`deviceId`、`deviceLabel`、`revision`、`holdsWriterLease`、`manualEditingAvailable`、`persisted`、`usingMemoryPort`、`syncPath`、`pendingCount`、`remoteInboxCount`、`conflictCount`、`truncatedSnapshot`、`activeFilter`、各冲突条目（`proposalId` + `code`），以及 5 项永久诚实锁原文。
   - 点击 `Key('collab-copy-summary')` 调用 `Clipboard.setData(ClipboardData(text: summary))` 并展示原位回执 `Key('collab-copied-badge')`（`'已复制协作摘要'`）；切换筛选芯片或 `controller` 触发 `notifyListeners()` 时自动复位隐藏回执。
6. **深色卡片分层与 `>=48×48dp` 触控规范**：
   - 面板内容区包裹在 `EditingBayTokens.surface` 容器内，分组状态卡与冲突卡使用 `EditingBayTokens.surfaceRaised` + `Border.all(color: Color(EditingBayTokens.hairline))` + `BorderRadius.circular(EditingBayTokens.cardRadius)`；
   - 所有交互按钮（`collab-submit-button`、`collab-receive-button`、`collab-lease-toggle`、冲突 4 按钮、3 筛选芯片、复制按钮）均显式约束 `minimumSize: Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch)` 或 `ConstrainedBox(minWidth: 48, minHeight: 48)`；
   - 操作行采用响应式 `Wrap`（不再用窄屏易挤压的 `ListTile.trailing` 塞宽按钮），同时保留原 `Key` 在外层分组容器上。

---

## §5 纯 RED → GREEN TDD 验证计划

编码启动后（4/4 通过后）严格执行：

1. **先写失败测试（纯 RED）**：新增 `packages/studio_editor_ui/test/collab_edit_panel_x15_20261225_test.dart`，包含 5 条核心用例：
   - **T1（深色分层 + 状态徽章 + 既有 Key 兼容 + 冲突裁决 1 步 Undo/Redo）**：验证默认展开保留全部既有 `Key`、`collab-edit-status-badge` 随无租约→持租约→冲突三态切换正确语义文案与配色，`Accept remote` 后 `undo()`/`redo()` 仍在官方命令栈上往返。
   - **T2（3 枚 `>=48×48dp` 筛选芯片与原位空态）**：验证无冲突时切 `collab-filter-conflicts` 显示 `collab-filter-empty` 且不显示同步行；制造冲突后切 `collab-filter-conflicts` 仅显示冲突行；切 `collab-filter-sync` 隐藏冲突行保留租约与同步行；切回 `collab-filter-all` 全部恢复。
   - **T3（确定性协作摘要复制 + 回执自动复位 + 5 项永久诚实锁）**：拦截 `SystemChannels.platform` 的 `Clipboard.setData`，验证复制文案确定性、包含冲突 `proposalId`（字典序）及全部 5 项诚实锁、`collab-copied-badge` 出现并在切换筛选与 `controller` 状态变更后自动复位。
   - **T4（三视口零溢出与 `>=48×48dp` 触控热区）**：在 `1280×800`、`390×844`、`844×390` 三视口下展开含冲突与截断快照的面板，断言 `tester.takeException() == null`（零 `RenderFlex` 溢出）且所有可见交互按钮/芯片宽高均 `>= 48.0`。
   - **T5（静态 Web-safe 与红线守卫）**：扫描 `lib/collab_edit_panel.dart` 源码，断言零 `dart:io`/`dart:ffi`/`dart:html`、零 `package:flutter/material.dart`、零 `Color(0x`、零 `showDialog`/`AlertDialog`/`\bDialog\b`/`showModalBottomSheet`、零 `DateTime.now`/`Timer.`、零 `package:studio_sdk/studio_sdk.dart`，且包含 `EditingBayTokens`。
2. **确认纯 RED 失败**：`flutter test --no-pub --concurrency=1 test/collab_edit_panel_x15_20261225_test.dart` 必须返回非零退出码（`PURE_RED_EXIT_CODE=1`）。
3. **实现 GREEN 与全量串行回归**（云端 Linux 静态检查与 Widget 单测口径）：
   - `flutter analyze --no-pub lib/collab_edit_panel.dart test/collab_edit_panel_x15_20261225_test.dart` → `No issues found!`
   - 串行 `flutter test --no-pub --concurrency=1`：
     - `test/collab_edit_panel_x15_20261225_test.dart`（X15 `5/5`）
     - `test/collab_edit_panel_test.dart`
     - `test/collab_logic_entry_wiring_test.dart`
     - `test/collab_truncated_snapshot_catchup_test.dart`
     - `test/collab_snapshot_ref_fetch_test.dart`
     - `test/collab_foreground_catchup_test.dart`
     - `test/play_catchup_joiner_test.dart`

---

## §6 自我审查清单（R1 提交前已完成）

- [x] 纯规划 1 文件（零代码改动），基于最新主线 `8e721dcf`，`origin push=DISABLED`。
- [x] A 组（5 项）与 B 组总清单完整保留，无删减。
- [x] 全部既有 `Key` 与构造器签名 100% 兼容，默认 `CollabPanelFilter.all` 零破坏现有测试。
- [x] 与在途 U10 / C13 / A16 / AG7 严格零文件冲突。
- [x] 剪映交互对齐（深色分层、头部状态胶囊、单行 1-tap 筛选芯片、无弹窗原位回执、`>=48×48dp` 触控）明确可测。
- [x] 5 项永久诚实锁与口径限制无粉饰、无占位符（无 TBD/TODO）。

---

## §7 四方审查记录（4/4 通过 ✅）

- `@啾啾`：通过 ✅（非阻塞提示：保持 `ExpansionTile` 默认收起，不设 `initiallyExpanded: true`，已采纳）
- `@美术设计`：通过 ✅（非阻塞提示：分组卡片与筛选芯片外包 `Material(color, shape: RoundedRectangleBorder, clipBehavior: Clip.antiAlias)`，已采纳）
- `@音频`：通过 ✅（附和保持 `ExpansionTile` 默认收起提示，已采纳）
- `@字幕导出`：通过 ✅（附和保持 `ExpansionTile` 默认收起提示，已采纳）

---

## §8 纯 RED → GREEN 实跑证据（云端 Linux 静态检查与 Widget 单测口径）

- **纯 RED 阶段**：仅新增 `test/collab_edit_panel_x15_20261225_test.dart`，未改生产代码；执行 `flutter test --no-pub --concurrency=1 test/collab_edit_panel_x15_20261225_test.dart` 返回 **`PURE_RED_EXIT_CODE=1`**（缺失 `CollabEditPanel.buildDeterministicCollabSummary`）。
- **GREEN 阶段**：
  - `flutter analyze --no-pub lib/collab_edit_panel.dart test/collab_edit_panel_x15_20261225_test.dart` → **`No issues found!`**
  - 串行 `flutter test --no-pub --concurrency=1`（X15 `5/5` + `collab_edit_panel_test.dart` `2/2` + `collab_logic_entry_wiring_test.dart` `16/16` + `collab_truncated_snapshot_catchup_test.dart` `2/2` + `collab_snapshot_ref_fetch_test.dart` `5/5` + `collab_foreground_catchup_test.dart` `2/2` + `play_catchup_joiner_test.dart` `4/4` + `editing_bay_components_test.dart` `3/3`）→ **`39/39 All tests passed!`**
  - 口径声明：仅代表云端 Linux 静态检查与 Widget 单元测试结果，不宣称物理真机、六端、PEC、I-023 关闭或直连 RTC 可用。
