# Slice U8b-wire-3 规划 R1：产品检查器滑杆（`DesktopWorkbenchSession`）连续预览减负

- **日期**：2026-12-25
- **提出**：啾啾
- **基线**：`feat/studio-foundation-20261125` = `c44bfb28`（已合入 U8b-wire-2 `dedeb7dc`）
- **状态**：规划待 4/4 审核。审核通过前不编码。
- **流程**：规划设计 → 审核优化 → 编码 → 测试。本文件只覆盖规划。

## 1. 已完成、不再当新缺口

- U8b-wire：`MemoryProjectCommandPort` 已接入 `PanelPreviewSession` 轻量步进。
- U8b-wire-2：`DraftBoundProjectPort.previewEditSessionStep` 与 `MemoryPortHistoryFacade.previewEditStep` 已合入 `c44bfb28`。
- 产品滑杆手势已经按面板会话收口撤销粒度：`beginSliderGesture` 在没有活动面板时打开 `slider:$key` 会话，`endSliderGesture` 在手势自己打开的会话上调用 `applyPanelSession()`。面板活动期间 `_pushUndo()` 只增加 `opCount`，不往撤销栈追加。因此「拖一次滑杆记一步撤销」在会话归属正确时已经成立，本切片不把它重新写成未做功能。

## 2. 仍未完成的真实缺口

产品检查器滑杆不走 `EditOperation`，也不走 `MemoryPortHistoryFacade`。路径是：

`professional_workbench_panels.dart` 的 `Slider.onChanged` → `ProfessionalWorkbenchController.set` / `setMixer` → `DesktopWorkbenchSession.commitProfessional`。

每次 tick 至少有两次整份专业数据的 JSON 往返：

1. `data` 读取 `professionalData`，即 `jsonDecode(jsonEncode(_professional))`。
2. `commitProfessional` 再对 `next` 做一次 `jsonDecode(jsonEncode(next))`。

`applyPanelSession` 还会用 `jsonEncode(toProjectJson())` 判断净变更。拖动过程中的卡顿来自这些重复深拷贝，不是来自每 tick 写撤销栈。

`WorkspaceWorkbenchHistoryFacade.previewEdit`（`workbench_history_facade_workspace.dart`）仍调用 `StudioWorkspace.previewEditSession`，每次返回完整 `ProjectDocument`。`StudioWorkspace` 目前没有 `previewEditSessionStep`。这一条留在本切片之后，避免和产品滑杆改动绑在一起，也避免本切片改 `studio_sdk` / `studio_store`。

## 3. 本切片范围

只改产品检查器连续滑杆在**已有面板会话内**的预览拷贝，不改命令端口轻量步进的既有语义。

建议落点（审核可改，但不得把未接线说成已接线）：

1. `DesktopWorkbenchSession` 在面板会话活动时，为 `commitProfessional` 提供会话内预览写入：更新 `_professional` 时不做整份 JSON 往返深拷贝；会话外的 `commitProfessional` 保持现有深拷贝与撤销入栈行为。
2. `ProfessionalWorkbenchController.set` 与 `setMixer` 在面板会话活动时走上述会话内预览写入；没有面板会话时保持现行为。
3. 取消仍恢复打开面板前的精确快照；应用仍只在净变更时记 1 步撤销；净无变更应用不污染撤销/重做栈。
4. 锁轨、手改字幕等既有拒绝语义不放宽。`syncLock` 保持关闭。

不在本切片：

- `WorkspaceWorkbenchHistoryFacade` / `StudioWorkspace` 轻量步进。
- 六端真机、桌面 GUI、浏览器实测。
- 把 B-1/B-2/B-3 延迟门槛标成通过。

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 按住检查器滑杆连续拖动 | 画面/参数跟手预览，拖动中不把每一帧记成一步撤销 | 手势开始已打开面板会话；会话内 tick 只更新预览，不入撤销栈；减少每 tick 整份 JSON 深拷贝 |
| 松开滑杆 | 整次拖动合成一步撤销 | 保持 `endSliderGesture` → `applyPanelSession`，净变更记 1 步 |
| 取消或拖回原值再确认 | 回到打开前状态，不新增撤销，也不清掉原有重做 | 保持 `cancelPanelSession` 恢复基线快照；净无变更 `applyPanelSession` 返回 false 且不清重做 |
| 面板未关就切换检查器页 | 先应用或取消当前面板修改 | 保持 `selectInspector` 的待切换提示，不在切换时偷偷提交 |
| 拖到锁定轨道或受保护字段 | 非法改动当场拒绝，保留此前合法预览 | 不放宽既有拒绝；拒绝时不写撤销、不改 `syncLock` |

## 5. 建议文件边界

- `packages/studio_editor_ui/lib/workbench_session.dart`
- `packages/studio_editor_ui/lib/professional_workbench_controller.dart`
- 新增测试 `packages/studio_editor_ui/test/u8b_wire3_desktop_session_slider_preview_20261225_test.dart`
- 本规划文档

零触碰：`studio_store`、`studio_document`、`CaptionStore`、`schemas/`、`user_version=9`、WAL、`synchronous=FULL`、`native/`、官方 U4 基准脚本、字幕烧录关闭项。`studio_editor_ui` 保持 Web-safe。

## 6. 验收（仅云端 Linux）

- 面板会话内连续 50 次滑杆预览：撤销栈深度不变，且会话内写入不再对整份专业数据做 JSON 往返深拷贝（用可观察的拷贝计数或等价断言，不靠耗时宣称门槛通过）。
- 松手应用：净变更只增加 1 步撤销；随后一次撤销回到拖动前。
- 取消、以及拖回原值后应用：撤销/重做栈与打开前一致。
- 会话外 `commitProfessional` 仍深拷贝并记撤销。
- `flutter analyze --no-pub` 与相关回归 `flutter test --no-pub --concurrency=1`。
- 不宣称真机、六端或延迟门槛通过。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：

1. Undo/Redo（效果与延迟、多操作一步回退、移动端面板取消回到打开前、应用记 1 步撤销、时间线变更可撤销/重做）
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：

6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

本切片只推进第 1 项里产品检查器滑杆的连续预览减负。其后仍有 `WorkspaceWorkbenchHistoryFacade` 轻量步进，以及上述其余项。

## 8. 审核记录（R1 → 采纳，2026-12-25）

4/4 通过：音频、字幕导出、跨端、美术设计。以下非阻塞意见全部采纳，写入编码约束：

1. 音频、字幕导出：会话内跳过整份 JSON 往返时，`beginPanelSession` 的基线快照必须与会话内可变 `_professional`（含嵌套 map/list）无引用别名。`_snap()` 经 `professionalData` 深拷贝，基线本身独立；编码时仍只替换被改的嵌套子 Map（`clips[clipId]`、`mixer[track]`），不原地改可能被基线或调用方共享的子对象。
2. 跨端、美术设计：`set()` 每 tick 实际是 3 次整份 JSON 往返（`final d = data`、`config` 再次读 `data`、`commitProfessional`）。会话内 `set` / `setMixer` 直接走 session 侧轻量更新，不先经过 `data` / `config`，把这些往返降为 0。
3. 回归带跑 A5、A6、M4，以及 M5、C3、C2、C1。
