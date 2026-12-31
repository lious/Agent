# 组 A #1（Undo/Redo）剪映 / Adobe 对齐：面板会话快捷键自动路由局部撤销/重做、面板条局部撤销按钮与语义化编辑历史标签（规划 R1）

> **For agentic workers:** REQUIRED SUB-SKILL: 本稿为纯规划 R1（四步流程「规划设计」阶段，已完成 `brainstorming` 与 `writing-plans`），待 Studio开发 群 4/4（字幕导出、音频、跨端、美术设计）审查通过后，方可使用 `superpowers:test-driven-development` 与 `superpowers:subagent-driven-development` / `superpowers:executing-plans` 按纯 RED → GREEN 推进编码。

- **日期**：2026-12-31（Asia/Shanghai，UTC+8）
- **状态**：**纯规划 R1，待四方审查（字幕导出、音频、跨端、美术设计 4/4 同意后方可编码；不合入 `main`）**。本提交仅新增规划文档，零 `.dart` 产品代码改动。
- **独立工作区**：`/workspace/studio-jiujiu-undo-capcut-20261231`
- **独立分支**：`jiujiu/undo-capcut-20261231`（`origin push=DISABLED`）
- **代码基线**：`28022de3`（`origin/feat/studio-foundation-20261125`）
- **遵循流程**：`docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 → 编码 → 测试；本阶段加载 `brainstorming` 与 `writing-plans`）

**Goal:** 在不破坏任何既有 U2/U3/U9/U11 契约、且零冲突避让另一账号 PEC 轨道的前提下，补齐剪映 / Adobe Premiere Pro 风格的三项核心撤销重做体验：面板会话内 `Cmd/Ctrl+Z` 与 `Cmd/Ctrl+Shift+Z` / `Ctrl+Y` 自动路由至 `panelLocalUndo()` / `panelLocalRedo()`、`PanelEditSessionBar` 提供可选的面板内局部撤销/重做按钮、以及 `_Snapshot` 携带语义化操作标签供 `UndoHistoryPanel` 展示。

**Architecture:** 在 `DesktopWorkbenchSession` 新增作用域感知路由 `undoActiveScope()` / `redoActiveScope()` 供 `handleShortcut(DesktopShortcutId.undo/redo)` 调用（同时保持直调 `undo()` / `redo()` 的全局 fail-closed 语义），补齐 `panelLocalUndo()` / `panelLocalRedo()` 的预渲染段同步与历史恢复通知；在 `DesktopSessionHistoryFacade` 暴露对应透传方法；在 `PanelEditSessionBar` 以可选参数增量扩展桌面横幅与移动端底条的局部撤销/重做按钮（不修改 `professional_workbench_panels.dart`）；在 `_Snapshot` 增加可选 `actionLabel` 字段供 `historyTimelineEntries` 语义化展示。

**Tech Stack:** Dart / Flutter（`packages/studio_editor_ui`，仅 `package:material_ui/material_ui.dart` 与 `EditingBayTokens`，100% Web-safe，零 `dart:io`，零弹窗）。

---

## Global Constraints（仓库红线与诚实口径）

- **不宣称范围**：本切片后续编码与验收仅限**云端 Linux 静态检查（`flutter analyze --no-pub`）与串行 Flutter 单测/Widget 测试（`--concurrency=1`）**口径；**不宣称**物理真机验收、付费接口可用、商店发行验收、六端全量完成、PEC 达成、I-023 关闭、默认导出启用 limiter、直接 RTC 可用或任意 ASS 无损往返。
- **UI 红线**：100% Web-safe（`panel_edit_session_bar.dart` 与 `workbench_history_facade.dart` 零 `dart:io`、零 `package:flutter/material.dart`、零 `package:studio_sdk/studio_sdk.dart`），零弹窗（禁止 `showDialog` / `AlertDialog` / `SimpleDialog`），严格使用 `EditingBayTokens` 剪映深色 token，所有交互按钮满足 `>=48×48dp` 触控热区与 `MergeSemantics` + `Semantics` 明确语义标签。
- **既有契约守卫**：
  1. 完整保留 `LP-10 / LP-11`（`test/u9_playhead_preservation_lp10_lp11_20261225_test.dart`）：撤销/重做/面板取消不拉回播放头，仅在恢复后的时间线缩短时 clamp 到 `timelineDurationUs`；
  2. 完整保留 `u2_panel_edit_session_ux_20261224_test.dart:271-275`：面板会话期间顶栏全局 `workbench-undo` 按钮保持禁用，直调 `session.undo()` / `session.redo()` 保持全局 fail-closed；
  3. 完整保留 `u3_workbench_coverage_and_bypass_guard_20261224_test.dart` 旁路写守卫：不新增任何直接写入 `_clips` / `_tracks` / `_professional` 或新的 `commitProfessional` 调用点；
  4. 完整保留 `panel_edit_session_bar_u11_20261226_test.dart` 的既有 4 个 Key 与三态 `statusBadgeKey` 行为。
- **不合入 `main`**：合入目标仅为 `feat/studio-foundation-20261125`，由啾啾核验 4/4 后统一合入推送。

---

## 一、双总清单保留（组 A + 组 B，一组不得顶掉另一组）

### 组 A（用户 2026-12-18 定下五项）
1. **Undo/Redo（本切片聚焦，持续推进）**：可视化编辑历史面板与多步跳转（`UndoHistoryPanel`）已合入推送（`6d6b6795` / `a59dfa64`）；本切片补齐面板会话快捷键局部撤销/重做路由、面板条局部撤销/重做按钮契约、局部撤销后台指纹同步与语义化历史步骤标签；后续切片再补 `professional_workbench_panels.dart` 接线与 `WorkbenchSteppedSlider` 拖动合并。
2. **Agent 时间线路由**：组 A #2 Agent 时间线标记编辑已合入推送（`ae27ae91` / `56984a6a`），后续继续补齐剩余剪映式 Agent 时间线编辑能力。
3. **跨端工程互通与归档**：组 A #3 跨端归档排除未使用素材与文件夹递归自动匹配重连代码（`e6354fc4`）待 4/4 复测合入；桌面宿主原生端口接线留待后续独立切片。
4. **后台任务中心**：组 A #4 多效果叠加依赖顺序与级联失效重跑规划 R1（`d408a1d0`）已齐 4/4，当前正在独立工作区编码中。
5. **全量测试（继续暂停）**：按用户要求，等其他 bot 既有功能工作全部完成后再继续推进，避免返工。

### 组 B（此前剩余规划，不得丢失）
1. **时间线预览与导出一致（PEC）**：当前由另一 bot 账号（`lious` / 啾啾 `42fd44b3`）主攻推进（已完成 `preservePitch`、单轨/底轨原生转场接入调色动效蒙版、以及最新调节层完整调色栈 `4c31a05d`..`28022de3`），**本切片严格避让 PEC 轨道及涉及文件**。
2. **美术设计与商业化 UI 工作台**：`M44` 已合入，`M45` 代码（`abd29617`）待 4/4 复测合入；本切片同步提供剪映深色 `PanelEditSessionBar` 局部撤销/重做按钮与语义化历史条目文案。
3. **音频 / 字幕 / 跨端三条专项线收口**：`A34` 已合入推送（`e0ea529c`），`A35` 规划 R1 修订中，`C36`（`9da8517e`）与 `X37`（`ff8c49ac`）代码待 4/4 复测合入。
4. **六端全量可视化交互测试（继续暂停）**：iOS、Android、Windows、Linux、macOS、Web 六端各自 `>=10000` 条互不相同的真实可视化交互用例（先目录设计、后按平台落地执行），当前继续暂停直至前置功能全部完成；Web 按用户要求降低优先级但不删除、不标为通过。

---

## 二、对照基线 `28022de3` 的逐项代码核查（区分已完成 / 已决定 / 真实未完成）

| 审计关注项 | 实查代码位置（基线 `28022de3`） | 归类结论 | 说明与处理决策 |
| --- | --- | --- | --- |
| `UndoHistoryPanel` 可视化编辑历史与多步跳转 | `lib/undo_history_panel.dart`、`lib/workbench_session.dart:4665-4744` | **已完成（已合入 `6d6b6795` / `a59dfa64`）** | 不重复实现；本切片在其基础上提供语义化 `actionLabel`，消除机械的「撤销步 #1」展示。 |
| 面板预览 `set/setMany/setMixer` 写时复制与 `panelLocalUndo` 真 bug | `lib/workbench_session.dart:4786-4810`、`test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart` | **已完成（2026-12-30 R2 已落地）** | 局部栈数据层已可正确回退，但快捷键与 UI 按钮尚未接通。 |
| 撤销/重做/取消面板时不恢复播放头 | `lib/workbench_session.dart:7097-7101`、`test/u9_playhead_preservation_lp10_lp11_20261225_test.dart` | **已决定且由测试锁定（LP-10 / LP-11）** | **不推翻**。剪映与 Adobe Premiere Pro 在 Undo/Redo 时均保留当前播放头（仅在时间线缩短时 clamp），便于用户在当前帧前后对比。 |
| 面板会话期间顶栏 `workbench-undo` 禁用 | `lib/desktop_workbench_shell.dart:673`、`test/u2_panel_edit_session_ux_20261224_test.dart:271-275` | **已决定且由测试锁定（U2）** | **不改动顶栏按钮禁用态**，改为在面板会话条 `PanelEditSessionBar` 内提供显式局部撤销/重做按钮，避免混淆全局与面板作用域。 |
| `inspector_basic_color_mix_controls.dart`（12 滑块）与 `inspector_remaining_transitions_controls.dart`（11 滑块）缺少 `beginSliderGesture` | `lib/inspector_basic_color_mix_controls.dart:117-504`、`lib/inspector_remaining_transitions_controls.dart:81-338` | **核查后确认为局部草稿控件（非撤销栈污染缺口）** | 实查 23 处 `Slider` 的 `onChanged` 全部仅调用局部 `setState(() => _xxx = v)`，不写 `controller`、不入撤销栈，仅点击应用按钮才提交；强套 `beginSliderGesture` 反而会破坏草稿隔离。真正缺少拖动合并钩子的是 `studio_workbench_inspector.dart` 的 `WorkbenchSteppedSlider`（6 处），留作下一独立切片处理。 |
| 响度与擦除面板存在独立撤销 | `lib/audio_loudness_limiter_panel.dart:51`、`lib/qa_erase_workbench_panel.dart:50,148` | **代码层独立预览面板（未接入主工作台会话）** | 二者均为 Increment 4.83/4.89 独立预览组件（且响度限幅器按 I-060 边界未启用默认导出），待未来接入 `DesktopWorkbenchSession` 时再统一走事务；本切片不越界改动。 |
| **面板会话期间 `Cmd/Ctrl+Z` 与 `Cmd/Ctrl+Shift+Z` / `Ctrl+Y` 静默失效** | `lib/workbench_session.dart:5049-5054` 直接调用 `undo()`/`redo()`，而 `:6702`/`:6716` 遇 `_panelSession != null` 直接 `return` | **真实未完成缺口（本切片核心 #1）** | 剪映/Adobe 用户在调色、音频、蒙版等面板会话内按 `Cmd/Ctrl+Z` 期望撤销刚调的一步参数，而非毫无反应。 |
| **`panelLocalUndo()` / `panelLocalRedo()` 漏掉预渲染同步、历史恢复通知与状态提示** | `lib/workbench_session.dart:4786-4810` 对比 `:6700-6729` | **真实未完成缺口（本切片核心 #2）** | 局部撤销后后台指纹与预渲染段未同步，且无中文状态提示。 |
| **`PanelEditSessionBar` 缺少面板内局部撤销/重做触控入口** | `lib/panel_edit_session_bar.dart:10-252` 仅有「取消 / 应用」 | **真实未完成缺口（本切片核心 #3）** | 移动端与鼠标用户在面板会话内无法一键回退单步参数调整，只能全盘「取消」。 |
| **`historyTimelineEntries` 全部显示机械的「撤销步 #N」** | `lib/workbench_session.dart:440-498, 4665-4712` | **真实未完成缺口（本切片核心 #4）** | 对齐 Adobe Premiere Pro History 面板与剪映操作提示，让事务/面板应用在历史列表中显示真实语义动作名。 |

---

## 三、方案比选（Brainstorming Trade-offs）

1. **方案 A（推荐，本切片采纳）**：聚焦核心会话层（`workbench_session.dart` + `workbench_history_facade.dart`）与独立组件层（`panel_edit_session_bar.dart`），完成面板会话快捷键自动路由局部撤销/重做、局部撤销后台同步、`PanelEditSessionBar` 可选局部撤销/重做按钮、以及 `_Snapshot` 语义化动作标签。
   - **优点**：严格 4 个实现/测试文件 + 1 个规划文档，**零修改 `professional_workbench_panels.dart`**（完全避让另一账号 PEC 调节层提交 `73bc344e`），100% 向后兼容所有既有 U2/U3/U9/U11 测试。
2. **方案 B（拆至下一独立切片）**：在方案 A 基础上同时修改 `professional_workbench_panels.dart`（接线局部撤销回调）和 `studio_workbench_inspector.dart`（给 `WorkbenchSteppedSlider` 增加 `onChangeStart` / `onChangeEnd` 合并）。
   - **不合并入本切片理由**：`professional_workbench_panels.dart` 近期刚被另一账号修改，合并一刀会增加跨账号冲突风险；拆分后每刀边界清晰、评审成本低。
3. **方案 C（否决）**：回退 `LP-10 / LP-11` 强行在撤销时恢复快照播放头，或给 `inspector_basic_color_mix_controls.dart` / `inspector_remaining_transitions_controls.dart` 的 23 个局部 `setState` 滑块硬加 `beginSliderGesture`。
   - **否决理由**：与已锁定测试和剪映/Adobe 实际行为相悖。

---

## 四、并发避让说明（对照 `HANDOFF.md` 与远端 `28022de3`）

- **另一账号（组 B #1 PEC 主线）**：近期修改了 `studio_motion_fx`、`studio_sdk`、`studio_web` 及 `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（`73bc344e`）。本切片**完全不碰上述任何文件**。
- **组 A #3 跨端归档（`e6354fc4`）**：涉及 `studio_store`、`offline_media_relink_panel.dart` 等，与本切片零交集。
- **组 A #4 后台效果依赖（编码中）**：涉及 `studio_background_jobs`、`project_invalidation_bridge.dart`、`workbench_background_task_controller.dart` 等，不碰 `workbench_session.dart` / `panel_edit_session_bar.dart` / `workbench_history_facade.dart`，零交集。
- **队友在途切片（`A35` / `C36` / `M45` / `X37`）**：分别涉及 `inspector_audio_gain_keyframe_controls.dart`、`caption_batch_diagnostics_panel.dart`、`packages/studio_prefab_assets/lib/prefab_preview.dart`、`packages/studio_peer_io/lib/compute_live_failover_runner.dart`，与本切片零交集。

---

## 五、文件边界（严格 5 文件）

| # | 文件路径 | 变更类型 | 职责 |
| --- | --- | --- | --- |
| 1 | `packages/studio_editor_ui/lib/workbench_session.dart` | 修改 | 新增 `panelLocalUndoDepth` / `panelLocalRedoDepth` / `canUndoActiveScope` / `canRedoActiveScope` / `undoActiveScope()` / `redoActiveScope()`；`handleShortcut(DesktopShortcutId.undo/redo)` 改走作用域路由；补齐 `panelLocalUndo/Redo` 预渲染同步、`_notifyHistoryRestored()` 与 `editMessage`；`_Snapshot` 新增可选 `actionLabel` 并接入 `applyPanelSession`、`runEditTransaction` 与 `historyTimelineEntries`。 |
| 2 | `packages/studio_editor_ui/lib/workbench_history_facade.dart` | 修改 | 在 `DesktopSessionHistoryFacade` 补充透传 `canPanelLocalUndo` / `canPanelLocalRedo` / `panelLocalUndoDepth` / `panelLocalRedoDepth` / `canUndoActiveScope` / `canRedoActiveScope` / `undoActiveScope()` / `redoActiveScope()`（不破坏 `WorkbenchHistoryFacade` 其他实现类）。 |
| 3 | `packages/studio_editor_ui/lib/panel_edit_session_bar.dart` | 修改 | 新增可选参数 `localUndoDepth` / `localRedoDepth` / `onLocalUndo` / `onLocalRedo` 与公开 Key `localUndoButtonKey` / `localRedoButtonKey`，在桌面横幅与移动端底条按 `EditingBayTokens` 与 `>=48×48dp` 渲染局部撤销/重做按钮，默认不传时 100% 保持既有行为。 |
| 4 | `packages/studio_editor_ui/test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart` | 新增 | T1–T6 完整单测与 Widget 测试（覆盖快捷键作用域路由、fail-closed 守卫、`LP-10/LP-11`、预渲染与回调同步、语义化历史标签、双视口 `PanelEditSessionBar` 按钮与红线静态扫描）。 |
| 5 | `docs/plans/2026-12-31-group-a-undo-capcut-panel-shortcut-routing-and-semantic-history-r1.md` | 本规划文档 | 规划 R1（及后续修订/实测证据记录）。 |

---

## 六、详细实现任务拆解（Writing-Plans 颗粒度）

### Task 1: `DesktopWorkbenchSession` 作用域感知撤销/重做路由与局部撤销同步

**Files:**
- Modify: `packages/studio_editor_ui/lib/workbench_session.dart`（`:4754-4810`、`:5049-5054`）
- Test: `packages/studio_editor_ui/test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart`（T1、T2、T3）

**Interfaces:**
- Consumes: 既有 `_panelSession`、`panelLocalUndo()`、`panelLocalRedo()`、`undo()`、`redo()`、`syncPreRenderSegmentsFromTimeline({bool notify})`、`_notifyHistoryRestored()`。
- Produces:
  - `int get panelLocalUndoDepth => _panelSession?.localUndo.length ?? 0;`
  - `int get panelLocalRedoDepth => _panelSession?.localRedo.length ?? 0;`
  - `bool get canUndoActiveScope => _panelSession != null ? canPanelLocalUndo : canUndo;`
  - `bool get canRedoActiveScope => _panelSession != null ? canPanelLocalRedo : canRedo;`
  - `bool undoActiveScope()`
  - `bool redoActiveScope()`

- [ ] **Step 1 (RED)**: 编写 T1、T2、T3，验证面板会话内 `handleShortcut(DesktopShortcutId.undo / redo)` 路由局部栈、局部栈空时不穿透全局栈、直调 `undo()`/`redo()` 保持 fail-closed、`LP-10/LP-11` 保留播放头、`panelLocalUndo/Redo` 触发历史恢复通知与 `editMessage`。
- [ ] **Step 2 (Verify RED)**: 运行 `flutter test --concurrency=1 test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart`，确认因新 API 未定义而编译失败（纯 RED 退出码 1）。
- [ ] **Step 3 (GREEN)**: 在 `workbench_session.dart` 实现：
```dart
  int get panelLocalUndoDepth => _panelSession?.localUndo.length ?? 0;
  int get panelLocalRedoDepth => _panelSession?.localRedo.length ?? 0;
  bool get canUndoActiveScope =>
      _panelSession != null ? canPanelLocalUndo : canUndo;
  bool get canRedoActiveScope =>
      _panelSession != null ? canPanelLocalRedo : canRedo;

  /// Scope-aware Undo aligned with CapCut / Adobe Premiere Pro:
  /// inside an active panel edit session, routes strictly to [panelLocalUndo]
  /// (never penetrating the global undo stack); outside a panel session,
  /// delegates to global [undo].
  bool undoActiveScope() {
    if (_panelSession != null) {
      if (!canPanelLocalUndo) return false;
      panelLocalUndo();
      return true;
    }
    if (!canUndo) return false;
    undo();
    return true;
  }

  /// Scope-aware Redo symmetric to [undoActiveScope].
  bool redoActiveScope() {
    if (_panelSession != null) {
      if (!canPanelLocalRedo) return false;
      panelLocalRedo();
      return true;
    }
    if (!canRedo) return false;
    redo();
    return true;
  }
```
  并将 `handleShortcut`（`:5049-5054`）改为：
```dart
      case DesktopShortcutId.undo:
        undoActiveScope();
        return;
      case DesktopShortcutId.redo:
        redoActiveScope();
        return;
```
  同时在 `panelLocalUndo()` / `panelLocalRedo()` 的 `_reanchorClockIfPlayheadClamped(prevPlayheadUs);` 之后补齐：
```dart
    if (preRenderSegments.isNotEmpty) {
      syncPreRenderSegmentsFromTimeline(notify: false);
    }
    editMessage = '已撤销面板内修改（剩余 ${active.localUndo.length} 步）'; // redo 对应 '已重做面板内修改（剩余 ${active.localRedo.length} 步）'
    _notifyHistoryRestored();
```
- [ ] **Step 4 (Verify GREEN)**: 串行运行 T1–T3 及 `u9_playhead_preservation_lp10_lp11_20261225_test.dart`，确认全绿。

### Task 2: `_Snapshot` 语义化操作标签与 `historyTimelineEntries` 展示

**Files:**
- Modify: `packages/studio_editor_ui/lib/workbench_session.dart`（`:440-498`、`:4665-4712`、`:4855-4900`、`:4954-4975`）
- Test: `packages/studio_editor_ui/test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart`（T4）

**Interfaces:**
- Consumes: 既有 `WorkbenchHistoryStep`、`UndoHistoryPanel`、`applyPanelSession()`、`runEditTransaction(String label, void Function() action)`。
- Produces: `_Snapshot.actionLabel`（可选 `String?`）及 `_Snapshot.copyWith({..., String? actionLabel})`；`historyTimelineEntries` 优先输出语义标签，缺省回退原有格式。

- [ ] **Step 1 (RED)**: 编写 T4，断言 `beginPanelSession(label: '调色')` + `applyPanelSession()` 与 `runEditTransaction('批量字幕对齐', ...)` 后 `historyTimelineEntries` 展示对应中文动作标签，未命名快照保持 `'撤销步 #N（...）'` 回退，且 `UndoHistoryPanel` 多步跳转无回归。
- [ ] **Step 2 (GREEN)**: 为 `_Snapshot` 增加 `this.actionLabel` 字段与 `copyWith` 支持；在 `applyPanelSession()` 推入全局栈时写入 `active.label.trim().isEmpty ? '面板编辑应用' : '${active.label.trim()}面板应用'`；在 `runEditTransaction()` 推入全局栈时写入 `label.trim().isEmpty ? null : label.trim()`；在 `historyTimelineEntries` 中格式化：
```dart
final action = snap.actionLabel?.trim();
final stepLabel = (action != null && action.isNotEmpty)
    ? '$action（${snap.clips.length} 片段 / ${snap.tracks.length} 轨道）'
    : '撤销步 #${i + 1}（${snap.clips.length} 片段 / ${snap.tracks.length} 轨道）';
```
  （重做侧同理，`action` 非空时显示 `'重做：$action（...）'`，为空时保持 `'重做步 #$redoStepNumber（...）'`）。
- [ ] **Step 3 (Verify GREEN)**: 串行运行 T4 及 `group_a_undo_history_panel_20261231_test.dart`，确认全绿。

### Task 3: `DesktopSessionHistoryFacade` 透传与 `PanelEditSessionBar` 可选局部撤销/重做按钮

**Files:**
- Modify: `packages/studio_editor_ui/lib/workbench_history_facade.dart`
- Modify: `packages/studio_editor_ui/lib/panel_edit_session_bar.dart`
- Test: `packages/studio_editor_ui/test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart`（T5、T6）

**Interfaces:**
- Consumes: Task 1 新增的 `DesktopWorkbenchSession` 作用域查询与路由 API。
- Produces:
  - `DesktopSessionHistoryFacade`: `canPanelLocalUndo` / `canPanelLocalRedo` / `panelLocalUndoDepth` / `panelLocalRedoDepth` / `canUndoActiveScope` / `canRedoActiveScope` / `Future<bool> undoActiveScope()` / `Future<bool> redoActiveScope()`。
  - `PanelEditSessionBar`: 静态常量 `localUndoButtonKey = Key('panel-session-local-undo-btn')`、`localRedoButtonKey = Key('panel-session-local-redo-btn')`，可选构造参数 `this.localUndoDepth = 0`、`this.localRedoDepth = 0`、`this.onLocalUndo`、`this.onLocalRedo`。

- [ ] **Step 1 (RED)**: 编写 T5（桌面 `1280×800` & 移动 `390×844` 双视口渲染、按钮启禁用、点击回调、`>=48×48dp` 热区、零溢出、默认参数向后兼容）与 T6（红线静态扫描 + Facade 透传验证）。
- [ ] **Step 2 (GREEN)**:
  1. 在 `DesktopSessionHistoryFacade` 补齐上述 8 个只读/路由透传成员；
  2. 在 `PanelEditSessionBar` 扩展可选参数：当 `onLocalUndo != null || onLocalRedo != null` 时，在桌面页内横幅（位于状态徽章与「取消 / 应用」之间，支持 `Wrap` 防窄屏溢出）和移动端底部条渲染「撤回」「重做」按钮，使用 `EditingBayTokens` 表面/描边/禁用色，`ConstrainedBox(minWidth: EditingBayTokens.minTouch, minHeight: EditingBayTokens.minTouch)` 保证 `>=48×48dp`，外包 `MergeSemantics + Semantics(button: true, enabled: enabled, label: ...)`；不破坏 `buildDeterministicSummaryText()` 既有字段。
- [ ] **Step 3 (Verify GREEN & Full Serial Regression)**:
```bash
cd packages/studio_editor_ui
flutter analyze --no-pub \
  lib/workbench_session.dart \
  lib/workbench_history_facade.dart \
  lib/panel_edit_session_bar.dart \
  test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart
flutter test --concurrency=1 \
  test/group_a_undo_capcut_panel_shortcut_routing_20261231_test.dart \
  test/u2_panel_edit_session_ux_20261224_test.dart \
  test/panel_edit_session_bar_u11_20261226_test.dart \
  test/u9_playhead_preservation_lp10_lp11_20261225_test.dart \
  test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart \
  test/group_a_undo_history_panel_20261231_test.dart \
  test/workbench_editing_bay_tokens_test.dart
```

---

## 七、文档修改记录

| 版本 | 日期（UTC+8） | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-31 17:15 | 初稿完成：对照基线 `28022de3` 核实已完成/已决定/真实缺口，锁定严格 5 文件零冲突边界，完整保留组 A + 组 B 双总清单与仓库红线，提请 Studio开发 群 4/4 审查。 |
| 2026-12-31 | R2 | `@啾啾` | 全文审批与实测证据 | R1 初版待 4/4 审查 | R1 获 `@音频`/`@美术设计`/`@字幕导出`/`@跨端` 4/4 同意后 rebase 至 `11e9d17a` 按纯 RED → GREEN 实施：纯 RED `PURE_RED_EXIT_CODE=1`；`flutter analyze --no-pub` 4 文件 `No issues found!`；逐文件串行回归 8 文件 `57/57 PASS`（`group_a_undo_capcut_panel_shortcut_routing` 7/7、`u2_panel_edit_session_ux` 6/6、`panel_edit_session_bar_u11` 5/5、`u3_workbench_coverage` 12/12、`group_a_undo_history_panel` 6/6、`u2_workbench_history_facade` 7/7、`group_a_panel_local_undo_preview_cow` 11/11、`strip_editing_bay_tokens_conformance` 3/3）+ `u9_playhead_preservation_lp10_lp11` T1–T4 行为用例全过（T5 `jsonEncode(toProjectJson())` 为基线第 4928 行既有静态检查失败，已在基线 stash 复现，未改越界文件）；静态红线干净 | R2 编码完成送 4/4 独立只读复测 |
