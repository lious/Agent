# Slice U8b-wire-4 规划 R1：`WorkspaceWorkbenchHistoryFacade` 轻量预览步进

- **日期**：2026-12-25
- **提出**：啾啾
- **基线**：`feat/studio-foundation-20261125` = `28c1978d`（已合入 U8b-wire-3 `c097a05f`）
- **状态**：规划待 4/4 审核。审核通过前不编码。

## 1. 已完成，不再当新缺口

- U8b-wire：`MemoryProjectCommandPort` 接入 `PanelPreviewSession`。
- U8b-wire-2：`DraftBoundProjectPort` 与 `MemoryPortHistoryFacade.previewEditStep`。
- U8b-wire-3：产品检查器滑杆在 `DesktopWorkbenchSession` 面板会话内跳过整份专业数据 JSON 往返。拖一次滑杆合成 1 步撤销，这一点在手势自己打开会话时原本就成立。

## 2. 本切片缺口

`WorkspaceWorkbenchHistoryFacade.previewEdit`（`packages/studio_editor_ui/lib/workbench_history_facade_workspace.dart`）每次调用 `StudioWorkspace.previewEditSession`，后者经 `_applyEphemeralPreview` 立刻得到完整 `ProjectDocument`。`StudioWorkspace` 没有 `previewEditSessionStep`。

该类目前只在自身文件和 `u2_workbench_history_facade_20261224_test.dart` 出现，产品检查器滑杆不走它。本切片补的是这条 SQLite 工作区门面的轻量步进，不宣称产品滑杆因此又改了一次。

## 3. 建议做法

不改 `studio_sdk`、`studio_store`。在门面内为当前 `EditSession` 另开一个 `PanelPreviewSession`，基线取该会话打开时的文档。

1. 新增 `void previewEditStep(EditOperation operation)`：活动会话内调用 `PanelPreviewSession.previewStep`，保留锁轨、手改字幕等准入拒绝；拒绝时不追加操作。
2. 新增读取口，仅在需要完整文档时 `materialize()`。
3. 保留现有 `previewEdit`，行为与现在一致，继续每次返回完整文档。
4. `applyPanelSession` 在提交前，把轻量步进累计的操作按原顺序交给现有 `workspace.previewEditSession`，再走现有 `commitEditSession`。这样落盘仍是一次复合操作，净无变更仍不写库、不清 Redo。
5. `cancelPanelSession` 丢弃门面内的轻量预览，再走现有 `cancelEditSession`，撤销/重做栈保持打开前状态。
6. 若某次调用仍走旧的 `previewEdit`，轻量预览与工作区会话必须保持同一操作序列，不能一边轻量、一边旧路径各记一份而在应用时重复或丢失。

## 4. 剪映交互对齐

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 连续拖动参数 | 拖动中跟手预览，不把每一帧写成一次保存 | `previewEditStep` 只做准入和延迟预览，预览期不调用会立刻物化的 `previewEditSession` |
| 松开或点应用 | 整次调整合成一步撤销，只保存一次 | 应用前把累计操作交回现有 `commitEditSession`，一次复合提交 |
| 取消 | 回到打开面板前，原有重做还在 | 丢弃轻量预览并 `cancelEditSession` |
| 拖回原值再确认 | 不新增撤销 | 净无变更沿用现有提交判断 |
| 碰到锁定或受保护字段 | 当场拒绝，保留此前合法预览 | `previewStep` 的准入失败不追加操作，不改 `syncLock` |

## 5. 文件边界

- `packages/studio_editor_ui/lib/workbench_history_facade_workspace.dart`
- 新增 `packages/studio_editor_ui/test/u8b_wire4_workspace_facade_preview_step_20261225_test.dart`
- 本规划文档

该文件本来就依赖原生 `StudioWorkspace`，不把它改挂进 Web-safe 的 `workbench_history_facade.dart`。零触碰 `studio_store` 的 WAL、`synchronous=FULL`、`user_version=9`、`schemas/`、官方 U4 基准、字幕烧录关闭项。

## 6. 验收（仅云端 Linux）

- 连续 50 次 `previewEditStep` 期间，不因每一步调用 `previewEditSession` 而物化；可用调用计数或等价断言，不靠耗时宣称延迟门槛通过。
- 应用后与逐步 `previewEdit` 的最终文档一致，且只形成 1 步撤销。
- 取消、净无变更应用：不写库，Redo 保留。
- 锁轨 `FIELD_LOCKED`、ASR `MANUAL_FIELD_LOCKED` 立即拒绝，此前预览不变。
- 回归带跑 U2 工作区门面测试与 U8b-wire-2 / U8b-wire-3。
- 不宣称真机、六端或 B-1/B-2/B-3 延迟门槛通过。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：

1. Undo/Redo
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：

6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写）

U8a 之后 B-1/B-2/B-3 初始延迟门槛仍未达标，继续留在 Undo/Redo 项下。

## 8. 审核记录（R1 → 采纳，2026-12-25）

4/4 通过：美术设计、字幕导出、跨端、音频。以下非阻塞意见全部采纳：

1. 全员（美术设计、字幕导出、跨端、音频）：纯 `previewEditStep` 期间 `activePanelSessionOpCount` 与 `activePanelSessionHasChanges` 以门面内 `PanelPreviewSession` 为准（步数取 `stepCount`，变更判定空操作快返 `false`，否则用去时钟内容哈希对比 `base`），避免读底层 `workspace` 看到 `0` / `false`。
2. 美术设计、跨端：引入已同步游标 `_flushedToWorkspaceCount`。混用 `previewEditStep` 与旧 `previewEdit` 时，先按序把未冲刷尾部交回 `workspace.previewEditSession` 再走旧 `previewEdit`，确保零重复、零丢失。
3. 字幕导出、音频：`applyPanelSession` 先用 `PanelPreviewSession.buildApplyOperation(currentRevision: workspace.current.revision, label: s.label)` 判定；净无变更直接走 `workspace.cancelEditSession(s)` 返回 `false`，省掉回放、零写库且保 Redo；有净变更时把未冲刷尾部合为单次 `CompoundEditOperation` 交给 `workspace.previewEditSession` 再 `commitEditSession`。
4. `previewEditStep` 同步保留 `CONTROLLED_IMPORT_REQUIRED` 准入拒绝，与 `StudioWorkspace.previewEditSession` 一致。
