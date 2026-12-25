# Slice U8b-wire 规划与实现说明：`MemoryProjectCommandPort` 接入 `PanelPreviewSession`

- **日期**：2026-12-25
- **分支**：`art/u8b-wire-preview-session-20261225`（基线 `5e02e9b4`）
- **责任助手**：`@美术设计`（4/4 群审通过：`@音频`、`@字幕导出`、`@跨端`、`@啾啾`）
- **与 Slice U8a 边界**：本切片严格限定在 `packages/studio_editor_ui/` 与本文档，**零触碰** `packages/studio_store/`、`packages/studio_document/`、`schemas/`、`user_version=9` 及已关闭项，100% Web-safe。

## 1. 目标与变更范围

将 `packages/studio_editor_ui/lib/ai_project_writeback.dart` 中 `MemoryProjectCommandPort` 的 `_MemoryEditSession` 底层从逐次调用完整 `applyEdit` 切换为 `PanelPreviewSession`（Slice U8b `5e02e9b4` 已合入）：

1. `beginEditSession({String label = ''})`：打开 `PanelPreviewSession.open(_current)`，会话期内复用独立的临时版本/ID 分配器；失败时原样保留会话前状态。
2. 新增非破坏性轻量方法 `void previewEditSessionStep(EditOperation operation)`：委托 `PanelPreviewSession.previewStep(...)`，**不立即触发全量 `materialize()`**，供高频连续滑杆/批量调参按需读取 `editSessionPreview` 时再物化；单步失败时原子回滚临时版本号与工作草稿，原样抛出 `StudioException`（如 `FIELD_LOCKED`、`MANUAL_FIELD_LOCKED`）。
3. 保留现有同步契约 `ProjectDocument previewEditSession(EditOperation operation)`：为兼容 `SessionProjectCommandPort` 接口同步返回 `ProjectDocument`，内部委托 `previewEditSessionStep` 后调用一次 `PanelPreviewSession.materialize()`（受内部缓存保护，后续读取 `editSessionPreview` / `activeEditSessionHasChanges` / `commitEditSession` 零重复物化）。如实注明：单步调用 `previewEditSession` 仍含 1 次 `materialize()`，高频连续预览应优先使用 `previewEditSessionStep` + 按帧读取 `editSessionPreview`。
4. `activeEditSessionHasChanges` 与 `commitEditSession()` 均通过 `documentContentHashWithoutClocks` 与 `PanelPreviewSession.buildApplyOperation(label: s.label, currentRevision: _current.revision)` 判定净变更：净无变更（如 `+0.2` 后恢复原值）返回基线文档且不污染撤销/重做栈；有净变更则打包为单条 `CompoundEditOperation` 提交，确保 1 步 Undo/Redo。
5. `cancelEditSession()`：调用 `PanelPreviewSession.cancel()` 释放草稿并清空会话引用，零写入、零历史变更、原样保留既有 Redo 栈。

## 2. 剪映（CapCut）交互逻辑对齐表

| 交互场景 | 剪映（CapCut）行为习惯 | 本切片工程落点 |
|---|---|---|
| 参数面板连续拖动滑杆 | 拖动过程实时轻量预览、不卡顿、不产生多条撤销记录 | `previewEditSessionStep` 延迟物化 + 按帧读取缓存 `editSessionPreview` |
| 拖动后放弃/取消面板 | 一键退回打开前基线，不破坏既有撤销/重做链 | `cancelEditSession()` 调用 `PanelPreviewSession.cancel()`，Redo 栈完整保留 |
| 拖动后确认应用 | 整次调参合并为 1 条历史记录，一次 `Ctrl/Cmd+Z` 完整撤回 | `commitEditSession()` 经 `buildApplyOperation` 生成单条 `CompoundEditOperation` |
| 调参后又拉回原值 | 视为无修改，不新增无效撤销步 | `documentContentHashWithoutClocks` 判定净无变更，直接返回基线 |
| 触碰锁轨或手改字幕 | 当前操作立即被拒，保留本次面板之前已调好的合法预览 | `previewStep` 原子抛出 `FIELD_LOCKED` / `MANUAL_FIELD_LOCKED` 且保留上一合法预览态 |

## 3. 验收范围与诚实边界

- **改动文件（严格 3 文件）**：
  1. `docs/plans/2026-12-25-slice-u8b-wire-ui-preview-session.md`
  2. `packages/studio_editor_ui/lib/ai_project_writeback.dart`
  3. `packages/studio_editor_ui/test/u8b_wire_memory_port_preview_session_20261225_test.dart`
- **测试验证环境**：云端 Linux（`flutter analyze --no-pub` + `flutter test --no-pub --concurrency=1` 覆盖 U8b-wire + U5 + A5 + A6 + M1 + M2 + U2），不含真机/桌面 GUI 或浏览器实测宣称。
