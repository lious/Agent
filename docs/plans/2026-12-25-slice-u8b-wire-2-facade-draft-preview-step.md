# Slice U8b-wire-2 规划与实现说明：`DraftBoundProjectPort` + `MemoryPortHistoryFacade` 透传 `previewEditSessionStep`

- **日期**：2026-12-25
- **分支**：`art/u8b-wire-2-facade-draft-20261225`（基线 `b6b17396`）
- **责任助手**：`@美术设计`（4/4 群审通过：`@跨端`、`@音频`、`@字幕导出`、`@啾啾`）
- **边界与红线**：严格限定 4 文件（均在 `packages/studio_editor_ui/` 与 `docs/plans/`），100% Web-safe，零触碰 `studio_store`、`studio_document`、`CaptionStore`、`schemas/`、`user_version=9`、`native/`、`syncLock` 与已关闭项。

## 1. 目标与实现

在 Slice U8b-wire（`f42f05f7`）把 `MemoryProjectCommandPort` 接入 `PanelPreviewSession` 之后，打通草稿绑定端口与历史门面层的轻量步进透传：

1. `packages/studio_editor_ui/lib/draft_bound_project_port.dart`：新增 `void previewEditSessionStep(EditOperation)` 直通 `_port.previewEditSessionStep(operation)`，连续滑杆预览期间**零草稿落盘**，仅 `commitEditSession()` 产生净变更时调用一次 `_persist`。
2. `packages/studio_editor_ui/lib/workbench_history_facade.dart`：在 `MemoryPortHistoryFacade` 增补非破坏性 `ProjectDocument get editSessionPreview => port.editSessionPreview` 与 `void previewEditStep(EditOperation)`（底层为 `MemoryProjectCommandPort` 或 `DraftBoundProjectPort` 时直通 `previewEditSessionStep`，其余自定义实现安全回退 `port.previewEditSession`）；保留既有 `previewEdit(EditOperation)` 同步兼容签名并如实注明单步含 1 次受缓存保护的 `materialize()`。
3. **诚实覆盖边界（不夸大）**：产品检查器滑杆当前走 `ProfessionalWorkbenchController.session`（类型 `DesktopWorkbenchSession`）的本地工作台快照，`WorkspaceHistoryFacade` 走 `StudioWorkspace`；本切片仅完成 `DraftBoundProjectPort` 与 `MemoryPortHistoryFacade` 的轻量步进透传，**不宣称产品检查器滑杆已切换至 `previewEditSessionStep`**，`DesktopWorkbenchSession` 与 `WorkspaceHistoryFacade` 继续保留在后续切片清单中。

## 2. 剪映（CapCut）交互逻辑对齐表

| 交互场景 | 剪映（CapCut）行为习惯 | 本切片工程落点 |
|---|---|---|
| 草稿内高频拖动音频增益/参数滑杆 | 拖动过程顺滑轻量预览，不频繁写盘卡顿 | `DraftBoundProjectPort.previewEditSessionStep` + `MemoryPortHistoryFacade.previewEditStep` 延迟物化、预览期 0 次草稿落盘 |
| 取消或拉回原值后确认 | 零草稿写入、不污染既有撤销/重做栈 | `cancelPanelSession` 与净无变更 `applyPanelSession` 均 0 次落盘且保留 Redo 栈 |
| 确认应用整次调参 | 仅落盘一次且合并为 1 步 Undo/Redo | `commitEditSession()` 仅在净变更时 `_persist` 一次 |
| 拖动触碰锁轨或手改字幕 | 当前非法操作即时被拒，不写草稿，保留此前合法预览与轨道 `syncLock` | `FIELD_LOCKED` / `MANUAL_FIELD_LOCKED` 原子抛出、0 次落盘、既有预览与 `syncLock` 不变 |

## 3. 验证范围

仅云端 Linux 环境执行 `flutter analyze --no-pub` 与 `flutter test --no-pub --concurrency=1`（覆盖 U8b-wire-2 + U8b-wire + U5 + `ai_project_writeback` + U2×2 + A5 + A6 + M1 + M2），不含真机/桌面 GUI 或浏览器实测宣称。
