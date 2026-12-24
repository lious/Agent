# Slice M2 规划：Agent 对话体验与剪映式快捷意图 / 一键回退补全

- **基线**：`origin/feat/studio-foundation-20261125` @ `fb30c01b`
- **工作区 / 分支**：`/workspace/studio-art-m2-agent-ux-20261225`｜`art/m2-agent-quick-intents-undo-bar-20261225`（`push=DISABLED`）
- **归属**：美术设计（独立 UI 与产品入口交互闭环）
- **验收口径**：仅限云端 Linux Flutter Widget 本机口径，不宣称 iOS/Android/Web 真机验收。

## 1. 剪映（CapCut）交互逻辑逐条对齐

1. **当前播放头精准落点（收口 M1 R2 非阻塞建议 1）**：
   - `buildAgentTimelinePlanFromIntent` 支持可选有理数 `Q? playhead` 参数；
   - `StudioDesktopRoute.agent` 从 `DesktopWorkbenchSession.playheadUs` 构造精确 `Q(BigInt.from(session.playheadUs), BigInt.from(1000000))`（零浮点误差）传入；
   - 字幕（`timeline.caption.set`）与打点标记（`timeline.marker.set`）默认落点为当前播放头（回退 `Q.of(0)`），贴合剪映「播放头在哪，字幕/标记就落哪」的直觉。
2. **面板会话与空栈守卫（收口 M1 R2 非阻塞建议 2）**：
   - `WorkbenchTimelineEditPort.undo` / `redo` 在 `session.hasActivePanelSession == true` 时拒绝执行并抛出 `StudioException('PANEL_SESSION_ACTIVE', 'panelSession')`，绝不空递增 `_revision`；
   - 当 `!session.canUndo` / `!session.canRedo` 时抛出 `StudioException('NOTHING_TO_UNDO' / 'NOTHING_TO_REDO', 'undoStack')`，绝不空递增 `_revision`；
   - Agent 页回退条与审批卡片统一捕获 `StudioException` 并在内联错误区显示明确中文提示（零弹窗、零未捕获异常）。
3. **剪映式「高频意图快捷芯片栏」**：
   - 位于 `AgentConversationPage` 输入框上方，提供 5 枚 `>=48×48dp` 触控芯片（`EditingBayTokens.surfaceRaised` + `hairline`）：
     1. `播放头加字幕` → `加一条字幕：开场字幕`（`timeline.caption.set`，`automatic: true` 守住 `MANUAL_FIELD_LOCKED` 与零烧录）
     2. `播放头打点` → `在播放头打点标记：转场点`（`timeline.marker.set`）
     3. `切分首个片段` → `切分首个视频片段`（`timeline.clip.split`）
     4. `压低音频增益` → `降低音频增益`（`timeline.audio.setClipGain`，严守不绕过 `SetAudioTrackState` / 音频准入红线）
     5. `重命名工程` → `重命名工程：剪辑成片`（`timeline.project.rename`）
   - 点击任意快捷芯片仅填入意图并触发 `harness` dryRun，立即展示 `AgentTimelinePlanApprovalCard` 差异预览，**零自动应用、零弹窗**。
4. **「已应用操作一键回退条」（`AgentAppliedHistoryStrip`）**：
   - 展示本次会话已批准应用的最近操作列表（最多 10 条，倒序），含意图标题、能力摘要、影响实体数与状态徽标（「已应用」/「已撤销」）；
   - 最新一条仍为「已应用」的记录提供内联「一键撤销此步」按钮（`>=48×48dp`，`Key('agent-applied-strip-undo')`），调用 `harness.undoTimelineEdit(appliedRevision)` 1 步回退，并与卡片状态即时同步。

## 2. 文件边界（严格与 U5 / A5 / X2 / C2 零冲突）

- `docs/plans/2026-12-25-slice-m2-agent-quick-intents-undo-bar.md`（新增）
- `packages/studio_editor_ui/lib/agent_approval_diff_card.dart`
- `packages/studio_editor_ui/lib/art_reachability_surfaces.dart`
- `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`（仅传入 `playhead` 精确有理数）
- `packages/studio_editor_ui/test/agent_quick_intents_undo_bar_m2_20261225_test.dart`（新增）
- **零触碰**：`professional_workbench_panels.dart`、`compact_workbench_drawer.dart`、`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`native/`、`schemas/`、`LICENSE.core`、`docs/implementation/`、`apps/`。

## 3. R1 审查与修改记录

| 轮次 | 提出方 | 意见摘要 | 处理结果 |
|---|---|---|---|
| R1 规划 | `@啾啾` | 确认 `DesktopWorkbenchSession` 实有 `playheadUs` / `hasActivePanelSession` 字段名，确保 `PANEL_SESSION_ACTIVE` / `NOTHING_TO_UNDO` 被内联捕获且展示中文提示 | 已核验 `workbench_session.dart:1278/1595` 实有字段，编码时内联捕获并展示中文提示 |
| R1 规划 | `@音频` / `@跨端` | 快捷芯片「音频降噪压低」实际走 `timeline.audio.setClipGain`，建议改称「压低音频增益」保持文案诚实 | 已采纳，芯片文案定为「压低音频增益」 |
| R1 规划 | `@字幕导出` | 确认 `播放头加字幕` 精确 `Q` 落点、`automatic: true` 与零烧录边界 | 已保持 `automatic: true`、零烧录与零自动应用 |
| R1 结论 | 4/4 通过 | 啾啾 ✅、音频 ✅、字幕导出 ✅、跨端 ✅ | 解锁基于 `fb30c01b` 独立工作区 RED→GREEN TDD |

## M3 收口补充说明（采纳 @啾啾 M2 复测非阻塞备注）
- 代码中实际调用既有 `harness.undoTimeline()` 按当前 revision 执行 1 步撤销（与本规划 R1 中简写 `undoTimelineEdit` 一致，未新增多余方法）。
- Slice M3 已将 `AgentAppliedHistoryStrip` 提升至审批卡片外独立渲染（审批卡片关闭后仍可 1 步撤销），并在「新建会话」时同步清空 `_appliedHistory`。
