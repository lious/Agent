# Slice M6 规划 R1：素材箱内联挂载资产与预览代理生命周期控制条（`MediaBinPanel` ← `ProjectAssetLifecycleStrip`）

- **日期**：2026-12-25
- **提出**：美术设计
- **基线**：`feat/studio-foundation-20261125` = `ee49c94a`（已合入 M1–M5、U8b-wire 1–4、U8a）
- **状态**：规划 R1 已齐 4/4 审核通过（啾啾 / 音频 / 跨端 / 字幕导出），已完成严格 TDD 编码与云端 Linux 验证，待 4/4 独立只读复测。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 TDD 编码 → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice M1–M5**：`EditingBayTokens` 深色剪辑台视觉规范、Agent 审批差异卡、快捷意图与撤销条、后台任务管线、工作台面板默认折叠挂载（M4 R2）及 C3 动态字幕与导入挂载（M5）均已合入主线。
- **`ProjectAssetLifecycleStrip`（`packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart`）**：已完整实现 100% Web-safe、零弹窗、`>=48×48dp` 触控目标的视频素材登记（`AppendVideoAsset`）、绑定当前头预览代理（`AttachPreviewProxies`）与丢弃预览代理（`DiscardPreviewProxies`），并在未注入宿主回调时诚实提示不访问本地文件系统。

## 2. 仍未完成的真实缺口（美术设计与商业化 UI 工作台 · 功能可达）

按「已在别处实现、只是产品壳页面还没接上的功能应当直接接到对应页面」要求盘点 `packages/studio_editor_ui/lib/`：

- `project_asset_lifecycle_controls.dart` 中的 `ProjectAssetLifecycleStrip` 目前在整个 `packages/studio_editor_ui/lib/` 下 **0 引用**，尚未挂载到任何产品壳页面；
- `MediaBinPanel`（`packages/studio_editor_ui/lib/media_bin_panel.dart` L357–370）已作为产品素材箱内联挂载了 `OfflineMediaRelinkPanel` 与 `StreamingArchivePanel`，但缺少 `ProjectAssetLifecycleStrip` 的页内折叠入口，导致用户无法在素材箱内直接触达视频素材登记与当前头预览代理的绑定/丢弃能力。

## 3. 本切片范围（100% Web-safe，严格 3 文件，与 X3 / C4 / I-023 / U8c 零文件冲突）

1. **Modify `packages/studio_editor_ui/lib/media_bin_panel.dart`**：
   - 在 `MediaBinPanel` 新增 2 个完全可选、可空的回调参数（100% 向后兼容所有既有调用方）：
     - `final AppendVideoAssetCallback? onRequestAppendVideoAsset;`
     - `final AttachPreviewProxiesCallback? onRequestAttachPreviewProxies;`
   - 在 `MediaBinPanel` 的 `ListView` 中（`StreamingArchivePanel` 下方、素材条目列表上方），新增**默认折叠**的剪映风格深色编辑台折叠卡片（仅使用 `EditingBayTokens` 语义色，零硬编码 `Color(0x...)`，折叠开关热区 `>= 48×48dp` 且带清晰 `Semantics` 标签与状态摘要，如已登记视频素材数）；
   - 展开后原地内联渲染 `ProjectAssetLifecycleStrip(session: widget.session, onRequestAppendVideoAsset: widget.onRequestAppendVideoAsset, onRequestAttachPreviewProxies: widget.onRequestAttachPreviewProxies)`，零弹窗、不阻塞素材搜索/列表滚动、不干扰既有 `OfflineMediaRelinkPanel` / `StreamingArchivePanel`。
2. **Create `packages/studio_editor_ui/test/media_bin_asset_lifecycle_m6_20261225_test.dart`**：T1–T5 覆盖测试。
3. **Create `docs/plans/2026-12-25-slice-m6-media-bin-asset-lifecycle-mount.md`**：本规划文档。
4. **不在本切片（边界清晰，避免与并行切片冲突）**：
   - 不改 `studio_desktop_shell_app.dart` 与 `shell_panel_host.dart`（与 `@跨端` X3 零文件冲突；宿主向 `StudioDesktopShellApp` 透传这 2 个回调留作 X3 落地后的独立 10 行接线切片）；
   - 不改 `project_asset_lifecycle_controls.dart` 本体逻辑、不改 `professional_workbench_panels.dart`、不改 `studio_store` / `studio_document` / `native/` / `apps/`。

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 打开素材箱主视图 | 默认聚焦素材列表与检索，不让高级工程管理区占满首屏 | `ProjectAssetLifecycleStrip` 在素材箱内**默认折叠**，标题行精简显示「资产与预览代理」及当前已登记视频素材数，不干扰原有素材流 |
| 展开执行素材登记与代理管理 | 页内就地展开操作，不开模态弹窗，触控热区舒适 | 点击 `>=48×48dp` 折叠开关原地展开 `ProjectAssetLifecycleStrip`，操作反馈页内直接展示，零 `showDialog` / `showModalBottomSheet` |
| 登记素材 / 绑定或丢弃代理 | 即时刷新列表与代理状态，支持撤销/重做与错误明确提示 | 直通既有 `session.professional.appendVideoAsset` / `attachPreviewProxies` / `discardPreviewProxies`，结果即时回显且无静默失败 |
| 未注入宿主文件回调（如 Web 或独立预览） | 诚实告知需要宿主文件入口，不伪造成功或静默报错 | 2 个回调参数全部可选；未传入时点击沿用 `ProjectAssetLifecycleStrip` 既有诚实提示，不触发异常 |
| 手机竖屏 / 手机横屏 / 桌面三端视口 | 窄屏与横屏下按钮自动换行、文本不截断溢出 | 折叠卡片与内部控件在 `1280×800`、`390×844`、`844×390` 三视口下零 `RenderFlex overflow` |

## 5. 文件边界与红线

- Modify：`packages/studio_editor_ui/lib/media_bin_panel.dart`
- Create：`packages/studio_editor_ui/test/media_bin_asset_lifecycle_m6_20261225_test.dart`
- Create：`docs/plans/2026-12-25-slice-m6-media-bin-asset-lifecycle-mount.md`

红线与零触碰：
- 100% Web-safe：零 `dart:io`、零 `dart:ffi`、零 `dart:isolate`、零 `dart:html`、零 `package:flutter/material.dart`（仅用 `package:material_ui/material_ui.dart`）、零 `showDialog` / `AlertDialog` / `showModalBottomSheet`、零硬编码 `Color(0x...)`（新增 UI 仅用 `EditingBayTokens`）、零 `DateTime.now` / `Timer.`、零 `package:studio_sdk/studio_sdk.dart`。
- 零触碰：`studio_desktop_shell_app.dart`、`shell_panel_host.dart`、`professional_workbench_panels.dart`、`studio_editor_ui.dart` barrel、`studio_store`、`studio_document`、`CaptionStore`、`schemas/`、`user_version=9`、WAL、`synchronous=FULL`、`native/`、`syncLock`、`apps/`、`LICENSE.core`、`docs/implementation/`。

## 6. 验收标准（仅云端 Linux Flutter Widget 口径）

- **T1（默认折叠挂载与向后兼容）**：不传新参数构造 `MediaBinPanel(session: session)` 时，折叠入口默认收起、`OfflineMediaRelinkPanel` / `StreamingArchivePanel` / 素材列表不受影响；点击 `>=48×48dp` 折叠开关可原地展开/收起 `ProjectAssetLifecycleStrip`，零弹窗。
- **T2（端到端素材登记 + 代理绑定/丢弃）**：注入测试用 `onRequestAppendVideoAsset` 与 `onRequestAttachPreviewProxies` 回调，展开后完成 `AppendVideoAsset` → `AttachPreviewProxies` → `DiscardPreviewProxies`，验证 `nleDocument` 资产与代理状态准确变更且反馈页内可见。
- **T3（未注入回调的诚实降级）**：不注入回调时展开并点击操作，展示既有诚实提示（不访问本地文件系统、不抛出异常、不伪造成功）。
- **T4（三端响应式与触控热区）**：`1280×800`、`390×844`、`844×390` 三视口展开状态下均满足折叠开关 `>=48×48dp`、零 `RenderFlex overflow`、零弹窗。
- **T5（静态红线守卫）**：新增代码 100% Web-safe、仅使用 `material_ui` 与 `EditingBayTokens`、零硬编码十六进制颜色、零 `syncLock` 修改。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 M6 + 既有 `media_bin` / `project_asset_lifecycle` + M4 + M5。仅云端 Linux 口径，不宣称真机或六端验收。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo（含 B-1/B-2/B-3 延迟门槛收敛与 U3 白名单补齐）
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. **美术设计与商业化 UI 工作台**（本切片 M6 推进素材箱内联接入已实现的资产与预览代理生命周期控制条；后续继续补齐 `PanelEditSessionBar` 挂载与商业化视觉精修）
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 8. 审核修改记录

| 文档 | 章节 | 改前 | 改后 | 对应审核轮次 |
|---|---|---|---|---|
| `docs/plans/2026-12-25-slice-m6-media-bin-asset-lifecycle-mount.md` | 头部状态 & §8 | 规划 R1 待 4/4 审核（无阻塞意见） | 登记 4/4 审查通过（啾啾 / 音频 / 跨端 / 字幕导出，零修改要求）并推进至 TDD 编码实现 | R1 4/4 审查通过（2026-12-25） |
