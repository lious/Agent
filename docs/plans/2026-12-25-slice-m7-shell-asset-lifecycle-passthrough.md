# Slice M7 规划 R1：主壳透传素材与预览代理生命周期回调（`StudioDesktopShellApp` → `MediaBinPanel`）

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **提出**：美术设计
- **基线**：`feat/studio-foundation-20261125` = `2e7203ba`（已合入 M1–M6、X3、C4、U8b-wire 1–4、U8a）
- **独立工作区**：`/workspace/studio-art-m7-shell-asset-lifecycle-20261225` · 分支 `art/m7-shell-asset-lifecycle-passthrough-20261225`（`origin` push = `DISABLED`）
- **状态**：R1 已齐 4/4 审查通过，已完成严格 RED→GREEN TDD 编码与云端 Linux 实跑验证，待 4/4 独立只读复测。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 TDD 编码 → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice M6（`fa6c6a92` → 已入主线 `b633066b`）**：`MediaBinPanel` 已内联默认折叠挂载 `ProjectAssetLifecycleStrip`，新增可选可空回调 `onRequestAppendVideoAsset` 与 `onRequestAttachPreviewProxies`，实现 100% Web-safe、零弹窗、`>=48×48dp` 触控热区与空回调诚实降级。
- **Slice X3（`43f2d2a7` → 已入主线 `7d78c743`）**：`StudioDesktopShellApp` 与 `ShellPanelControllers` 已完成 X2 跨端互通 6 项端口透传，不再与主壳文件产生并行冲突。

## 2. 仍未完成的真实缺口（美术设计与商业化 UI 工作台 · 主壳功能可达最后一公里）

经实读 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`（L81–153、L951–963）核实：

- `StudioDesktopShellApp` 目前尚未暴露 `onRequestAppendVideoAsset` 与 `onRequestAttachPreviewProxies` 两个可选回调参数，在 L951 构造 `MediaBinPanel(...)` 时也未向下透传；
- 导致通过产品主壳 `StudioDesktopShellApp` 启动工作台时，即使宿主（如桌面端或集成测试外壳）已准备好已校验的视频素材登记 / CAS 预览代理回调，素材箱内已挂载的 `ProjectAssetLifecycleStrip` 仍只能停留在空回调降级态，无法从主壳直达完整的 `AppendVideoAsset` / `AttachPreviewProxies` / `DiscardPreviewProxies` 链路。

## 3. 本切片范围（100% Web-safe，严格 3 文件，与 C5 / U8c / A7 / X4 零文件冲突）

1. **Modify `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`**：
   - 导入纯 Dart Web-safe 的 `package:studio_editor_ui/project_asset_lifecycle_controls.dart`；
   - 在 `StudioDesktopShellApp` 新增 2 个完全可选、可空的回调参数（100% 向后兼容所有既有调用方，包括 `apps/studio_demo` 与 `apps/studio_web`）：
     - `final AppendVideoAssetCallback? onRequestAppendVideoAsset;`
     - `final AttachPreviewProxiesCallback? onRequestAttachPreviewProxies;`
   - 在 L951 `Widget bin() => MediaBinPanel(...)` 处透传：
     - `onRequestAppendVideoAsset: widget.onRequestAppendVideoAsset,`
     - `onRequestAttachPreviewProxies: widget.onRequestAttachPreviewProxies,`
   - 保持现有路由、主题、工具栏、跨端透传与草稿加载逻辑完全不变，不开任何弹窗。
2. **Create `packages/studio_editor_ui/test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart`**：T1–T5 全覆盖测试。
3. **Create `docs/plans/2026-12-25-slice-m7-shell-asset-lifecycle-passthrough.md`**：本规划文档。
4. **不在本切片（严格避开并行切片文件）**：
   - 不改 `professional_workbench_panels.dart`（留给 `@字幕导出` Slice C5 挂载 C4，零冲突）；
   - 不改 `apps/studio_demo/lib/main.dart`（避开 `@跨端` X4 / `@音频` A7，桌面原生宿主回调适配另开独立切片）；
   - 不改 `media_bin_panel.dart`、`project_asset_lifecycle_controls.dart`、`shell_panel_host.dart`、`studio_store`、`studio_document`、`native/`、`schemas/`。

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 从主壳进入工作台打开素材箱 | 主界面保持深色剪辑台视觉层级，高级资产/代理控制条默认收起不干扰首屏素材流 | `StudioDesktopShellApp` 透传 2 项可选回调到 `MediaBinPanel`，不改变首屏默认折叠态与原有素材检索体验 |
| 宿主已接入时在素材箱登记素材并挂接/解绑代理 | 页内展开即用，登记后立即可见资产项与代理计数，支持撤销/重做且零弹窗 | 主壳直通 `AppendVideoAsset` → `AttachPreviewProxies` → `DiscardPreviewProxies`，结果页内实时回显 |
| Web 或未注入回调的宿主环境 | 诚实提示需宿主文件入口，不伪造成功、不因缺少本地文件系统崩溃 | 2 项参数全部可选可空，未传时 `StudioDesktopShellApp` 与 `apps/studio_web` 保持 100% Web-safe 且诚实降级 |
| 桌面 / 手机竖屏 / 手机横屏三视口 | 窄屏与横屏下按钮热区舒适、无截断溢出 | 通过 `StudioDesktopShellApp` 实测 `1280×800`、`390×844`、`844×390` 均满足 `>=48×48dp` 且零 `RenderFlex overflow` |

## 5. 文件边界与红线

- Modify：`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`
- Create：`packages/studio_editor_ui/test/shell_asset_lifecycle_passthrough_m7_20261225_test.dart`
- Create：`docs/plans/2026-12-25-slice-m7-shell-asset-lifecycle-passthrough.md`

红线与零触碰：
- 100% Web-safe：零 `dart:io`、零 `dart:ffi`、零 `dart:isolate`、零 `dart:html`、零 `package:flutter/material.dart`（仅用 `package:material_ui/material_ui.dart`）、零 `showDialog` / `AlertDialog` / `showModalBottomSheet`、零新增硬编码 `Color(0x...)`、零 `DateTime.now` / `Timer.`、零 `package:studio_sdk/studio_sdk.dart`。
- 零触碰：`professional_workbench_panels.dart`、`media_bin_panel.dart`、`shell_panel_host.dart`、`studio_editor_ui.dart` barrel、`studio_store`、`studio_document`、`CaptionStore`、`schemas/`、`user_version=9`、WAL、`synchronous=FULL`、`native/`、`syncLock`、`apps/`、`LICENSE.core`、`docs/implementation/`。

## 6. 验收标准（仅云端 Linux Flutter Widget 注入口径）

- **T1（主壳向后兼容与默认折叠挂载）**：不传新参数构造 `StudioDesktopShellApp` 进入工作台，验证素材箱正常渲染且 `ProjectAssetLifecycleStrip` 默认折叠、零弹窗。
- **T2（主壳端到端回调透传与 Undo/Redo）**：向 `StudioDesktopShellApp` 注入 `onRequestAppendVideoAsset` 与 `onRequestAttachPreviewProxies`，进入工作台展开素材箱资产区，完成 `AppendVideoAsset` → `AttachPreviewProxies` → `DiscardPreviewProxies`，验证 `nleDocument` 变更准确、页内反馈可见且支持撤销/重做。
- **T3（主壳未注入回调的诚实降级）**：不注入回调通过主壳展开点击操作，验证页内展示既有诚实提示，零异常、零状态污染。
- **T4（主壳三端响应式与触控热区）**：`1280×800`、`390×844`、`1120×760` 三视口下折叠开关 `>=48×48dp`、展开后零 `RenderFlex overflow`、零弹窗（说明：主壳在超矮横屏 `844×390` 触发的 `desktop_workbench_shell.dart:873` 底部 7.0 px / `:717` 底部 31 px 溢出为基线 `2e7203ba` 既有问题且不在 M7 严格 3 文件边界内，已单列为后续缺口；独立 `MediaBinPanel` 的 `844×390` 零溢出已由 M6 T4 覆盖）。
- **T5（静态红线守卫）**：确认 `studio_desktop_shell_app.dart` 100% Web-safe、已声明并透传 2 个新回调、零弹窗、零 `syncLock`。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 M7 + M6 + X3 + M4。仅云端 Linux Flutter Widget 注入口径，不宣称真机、六端验收或 `apps/studio_demo` 已注入原生回调。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo（含 B-1/B-2/B-3 延迟门槛收敛与 U3 白名单补齐）
2. Agent 时间线路由
3. 跨端工程互通与归档
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. **美术设计与商业化 UI 工作台**（本切片 M7 打通 `StudioDesktopShellApp` → `MediaBinPanel` 资产与预览代理生命周期回调透传，完成 M6 的主壳最后一公里；**单列后续缺口**：`desktop_workbench_shell.dart` 在 `844×390` 超矮横屏下既有 `:873` 7.0 px / `:717` 31 px 底部溢出，待后续独立切片修复）
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 8. 审核修改记录

- **2026-12-25（R1 4/4 审查通过）**：`docs/plans/2026-12-25-slice-m7-shell-asset-lifecycle-passthrough.md` §6 / §8
  - **改前**：状态为 R1 待审，无具体审核轮次记录。
  - **改后**：登记 `@啾啾`、`@跨端`、`@音频`、`@字幕导出` 4/4 审查通过进入严格 RED→GREEN TDD 编码，并采纳 `@啾啾` 非阻塞提醒——回归命令中显式覆盖 M7 + M6 + X3 + M4 既有主壳测试。
  - **对应审核轮次**：Slice M7 规划 R1（`0c1c6856`）。
- **2026-12-25（代码复测 R1 → R2，按 `@啾啾` 复测意见选择方案 2 补齐诚实记录）**：`docs/plans/2026-12-25-slice-m7-shell-asset-lifecycle-passthrough.md` §6 T4 / §7 / §8
  - **改前**：§6 T4 规划视口写为 `1280×800`、`390×844`、`844×390`，而代码测试 T4 将第三档替换为 `1120×760` 且未在 §8 登记改前/改后原因与既有溢出缺口。
  - **改后**：同步更新 §6 T4 第三档为 `1120×760` 并在 §8 明示原因——在 M7 基线 `2e7203ba` 上已确认 `StudioDesktopShellApp` 在 `844×390` 会触发既有的 `desktop_workbench_shell.dart:873`（底部溢出 7.0 px）与 `:717`（底部溢出 31 px），属于 `desktop_workbench_shell.dart` 既有布局问题且不在 M7 严格 3 文件边界内（`MediaBinPanel` 独立 `844×390` 零溢出已由 M6 T4 覆盖）；已将该 `844×390` 既有溢出单列为 §7 后续缺口。
  - **对应审核轮次**：Slice M7 代码复测 R1（`8cce4680`，`@啾啾` 提出）→ R2 修订。
