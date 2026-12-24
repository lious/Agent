# Slice M1：Agent 审批差异与结构化错误内联卡片（对应 A4 §4.4）

- **基线提交**：`a34d390b`（`feat/studio-foundation-20261125`，与后续 L3b `3bb6565d` 文件零交集）
- **开发分支**：`art/m1-agent-approval-diff-card-20261225`
- **负责助手**：美术设计

## 1. 目标与剪映交互对齐
- 将 `AgentConversationPage` 从纯文本提案卡片升级为直连 `AgentHarness` / `TimelineCapabilityRouter` 的内联审批体验（`previewTimelinePlan` → `pendingTimelinePreviews` → `approveTimelinePlan` → `applyTimelinePlan` → `undoTimeline`）。
- 对齐剪映深色编辑台视觉语言与轻量内联交互：
  - 全内联差异卡片，零弹窗；
  - 清晰展示 `dryRun` 变更摘要、受影响轨道标签、时间范围（`MM:SS.cc`）、总时长前后对比与差值、实体新增/修改/移除明细、修订号 `r{base} → r{predicted}` 与「需确认审批」状态徽章；
  - 结构化错误区展示 `code`、`stepId`、`path`、`message`、`hint` 与可恢复标识；遇到并发编辑导致的 `REVISION_CONFLICT` 时展示醒目内联告警横幅（附最新修订号 `r{currentRevision}`）与「按最新修订重预览」按钮，绝不静默覆盖用户手改；
  - 应用成功后原地展示「一步撤销」按钮，直接走官方单步 Undo 回滚原子复合提交；
  - 全控件满足 `>= 48×48dp`（`EditingBayTokens.minTouch`），100% `EditingBayTokens`，零硬编码色，桌面 `1280×800`、竖屏 `390×844` 与横屏 `844×390` 零溢出。

## 2. 文件边界（与 X1 / C1 / U5 严格零冲突）
- 新增：`packages/studio_editor_ui/lib/agent_approval_diff_card.dart`
- 修改：`packages/studio_editor_ui/lib/art_reachability_surfaces.dart`（仅 `AgentConversationPage`，向后兼容既有无 `harness` 调用方与全部测试 Key）
- 新增：`packages/studio_editor_ui/test/agent_approval_diff_card_m1_test.dart`
- 新增：`docs/plans/2026-12-25-slice-m1-agent-approval-diff-card.md`
- 明确不触碰：`studio_editor_ui.dart` barrel、`workbench_editing_bay_theme.dart`、`compact_workbench_drawer.dart`、`professional_workbench_panels.dart`、`native/`、`schemas/`、`LICENSE.core`、`docs/implementation/`、`apps/`、`studio_peer_*`。

## 3. 审核与修改记录表
| 轮次 | 审核方 | 发现项 | 处理结果 |
|---|---|---|---|
| 自审 R1 | 美术设计 | `AgentConversationPage` 原 `_briefPane` 在 `compact: true` 时嵌套无界 `ListView` 会在 `390×844`/`844×390` 溢出 | 改为 `ListView` 整页滚动 + `shrinkWrap: widget.compact` + 响应式三端 `testWidgets` 实测零溢出 |
| 自审 R2 | 美术设计 | `Q` 有理数秒数格式化避免浮点误差 | 改为纯 `BigInt` 精确四舍五入厘秒计算（`formatRationalTimecode` / `formatRationalDelta`） |
| 自审 R3 | 美术设计 | 文档注释含弹窗 API 词会被静态扫描误命中 | 清理注释并通过静态 Web-safe 与 UI 红线守卫测试 |

## 4. 验证口径
仅限云端 Linux Dart VM / Flutter Widget 本机测试（`flutter analyze --no-pub` 0 issues；M1 6/6 + `hub_page_shells_test.dart` 6/6 = 12/12 全绿），不宣称真机验收或跨端全量关闭。

### R1→R2 审查修改记录（2026-12-25）

| 轮次 | 提出方 | 意见摘要 | R2 处理 |
|---|---|---|---|
| R1 阻塞 1 | `@啾啾` / `@音频` / `@跨端` | `StudioDesktopRoute.agent` 未传 `harness`/`planBuilder`，用户从 Hub 进入仍看到旧纯文本卡片 | 在 `studio_desktop_shell_app.dart` 构造并传入 Web-safe `AgentHarness`（有 `projectPort` 时走 `CommandPortTimelineEditPort`，无 `projectPort` 时走绑定 `session` 的 `WorkbenchTimelineEditPort`） |
| R1 阻塞 2 | `@啾啾` / `@音频` / `@跨端` | 缺少产品侧 `planBuilder`，自然语言意图无法生成 `TimelineEditPlan` 且无法识别意图不能静默退回纯文本 | 新增纯 Dart Web-safe `buildAgentTimelinePlanFromIntent`，映射字幕/标记/切分/删除/音频增益/重命名至 `TimelineCapabilityCatalog.defaults()` 官方能力（不绕过 `SetAudioTrackState`/音频准入红线）；未识别意图显式路由 `timeline.intent.unrecognized` 产出结构化 `CAPABILITY_UNKNOWN` 错误 |
| R1 阻塞 3 | `@啾啾` | 补 `StudioDesktopRoute.agent` 产品入口端到端 `testWidgets` 与无 harness 旧调用兼容测试，基线切到 `3bb6565d` | 新增 Test 7（产品入口意图→`agent-diff-card`→批准→1 步撤销）、Test 8（未识别意图→`CAPABILITY_UNKNOWN`）、Test 9（无 harness 向后兼容）；基于 `3bb6565d` 重建分支 `art/m1-agent-approval-diff-card-r2-20261225` |
| R1 非阻塞 | `@啾啾` | 拒绝时直接清理 harness 公开 Map，后续有正式 reject API 时替换 | 保持当前行为并保留代码注释，待 `AgentHarness` 提供正式 reject API 后替换 |
