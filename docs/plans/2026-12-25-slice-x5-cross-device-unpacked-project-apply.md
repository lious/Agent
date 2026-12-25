# Slice X5 规划 R1：`CrossDeviceProjectHandoffPanel` 解包工程一键载入工作台与离线重连闭环

- **日期**：2026-12-25（Asia/Shanghai，UTC+8）
- **提出**：跨端
- **基线**：`feat/studio-foundation-20261125` = `a9ccc416`（已合入 X2、X3、X4、M6、C4；独立工作区 `/workspace/studio-x5-unpacked-apply-20261225`，分支 `kuaduan/x5-unpacked-project-apply-20261225`，`origin` push = `DISABLED`）
- **状态**：**纯规划文档 R1，零源码改动**。齐 4/4 且 `@啾啾` 审查通过前不编码。
- **流程**：规划设计 → 自我审核优化 → 4/4 同伴审查 → 严格 TDD 编码 → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice X2（`4761681c`）**：`CrossDeviceProjectHandoffPanel` 已提供剪映三步式跨端同会话与工程交接向导（Step 1 同会话算力、Step 2 路径与重连、Step 3 归档与校验）及 3 条永久诚实锁。
- **Slice X3（`7d78c743`）**：`ShellPanelControllers` 与 `StudioDesktopShellApp` 已将 6 项跨端归档与重连端口（含 `onArchiveUnpacked`）100% Web-safe 透传至 X2。
- **Slice X4（`a9ccc416`）**：`apps/studio_demo` 已接入原生 `NativeWorkbenchArchivePort` 与 `listLocalDirectoryFiles`，实现真实磁盘流式打包/解包与同目录批量重连。

## 2. 仍未完成的真实缺口（跨端工程互通与归档 · 解包到载入闭环）

经实读 `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`（L571–596）与 `packages/studio_editor_ui/lib/workbench_session.dart`（L619、L2473–2780）核实：

- 在 Step 3（归档与校验）解包一个跨端 `.zip` 工程包后，`StreamingArchivePanel` 会通过 `onUnpacked(WorkbenchArchiveUiOutcome)` 产出 `ok: true`、`outputPath`（解包目录）与 `projectJson`；
- 但目前 `CrossDeviceProjectHandoffPanel` 仅把回调原样转交给外层 `widget.onUnpacked`，**尚未提供页内「一键载入已解包工程到当前工作台」能力**，也未在载入后若仍有离线素材/字幕时一键跳转 Step 2 批量重连；
- 结果是用户在另一台设备完成解包与 SHA-256 校验后，仍无法在向导内把新工程直接恢复到当前 `DesktopWorkbenchSession`，跨端交接的最后一步闭环缺失。

## 3. 本切片范围（严格 3 文件，100% Web-safe，与 M7 / C5 / A7 / U8c 零文件冲突）

1. **Modify `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`**：
   - 在 `_CrossDeviceProjectHandoffPanelState` 中拦截 `StreamingArchivePanel.onUnpacked`（**仍无条件透传调用 `widget.onUnpacked?.call(outcome)`，100% 向后兼容**）：
     - 若 `outcome.ok && outcome.projectJson != null`，暂存 `_pendingUnpackedOutcome = outcome`，清空上次错误态；
     - 在 Step 3 卡片内原位渲染「已解包工程就绪」深色确认区（`EditingBayTokens` 语义色、零硬编码 `Color(0x...)`、零弹窗），展示解包目录路径与两个 `>=48×48dp` 按钮：
       - **「载入到当前工作台」**（`Key('x5-apply-unpacked-project-button')`）：
         1. 记录 `previousRoot = widget.session.projectRoot`；若 `outcome.outputPath` 非空则先将 `widget.session.projectRoot` 切换为 `outcome.outputPath!.trim()`；
         2. 调用官方 `widget.session.restoreProjectJson(outcome.projectJson!, previousProjectRoot: previousRoot)` 恢复时间线、素材、字幕 sidecar 并生成 `lastMigrationReport`；
         3. 若返回 **`true`**：清空 `_pendingUnpackedOutcome`，页内展示载入成功摘要（`Key('x5-apply-unpacked-success')`，含片段数、路径迁移数、离线素材/字幕数）；若存在未找回离线项（`offlineMediaIds.isNotEmpty` 或离线字幕 `> 0`），同区提供 `>=48×48dp` 快捷按钮**「去重连离线素材」**（`Key('x5-jump-to-relink-button')`），点击后切到 Step 2（`CrossDeviceHandoffStep.relink`）直接批量重连；
         4. 若返回 **`false`**（解包 JSON 结构损坏或校验不通过）：**fail-closed 回滚** `widget.session.projectRoot = previousRoot`，不覆盖当前会话状态，并在页内展示 `EditingBayTokens.statusError` 错误提示（`Key('x5-apply-unpacked-error')`）。
       - **「暂不载入」**（`Key('x5-dismiss-unpacked-project-button')`）：清空 `_pendingUnpackedOutcome` 且不改动当前工程。
   - 严格保持既有构造签名、3 条永久诚实锁、桌面三列/窄屏向导布局及所有既有测试键名 100% 不变。
2. **Create `packages/studio_editor_ui/test/cross_device_unpacked_apply_x5_20261225_test.dart`**：T1–T5 全覆盖测试。
3. **Create `docs/plans/2026-12-25-slice-x5-cross-device-unpacked-project-apply.md`**：本规划文档。

## 4. 剪映交互对齐（规划细节，不只编码）

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 跨端工程包解包完成 | 页内明确提示“已解包完成，是否载入当前草稿”，不弹阻塞对话框、不未经确认静默覆盖当前工程 | Step 3 原地展示「已解包工程就绪」卡片，提供「载入到当前工作台」与「暂不载入」两个 `>=48×48dp` 按钮，零弹窗 |
| 载入后存在离线素材 | 自动检测缺失素材数并给出一步直达重连入口 | 载入成功摘要直接显示离线素材/字幕计数，并出现「去重连离线素材」按钮一键跳到 Step 2 |
| 解包工程 JSON 损坏或非法 | 拦截载入、原位红字报错并完整保留当前工作台 | `restoreProjectJson` 返回 `false` 时立即回滚 `projectRoot`，原位展示 `statusError`，零状态污染 |
| 手机竖屏/横屏/桌面三视口 | 按钮与路径文本自适应换行不爆框 | `1280×800`、`390×844`、`844×390` 三视口零 `RenderFlex overflow` 且热区 `>=48×48dp` |

## 5. 文件边界与红线

- Modify：`packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`
- Create：`packages/studio_editor_ui/test/cross_device_unpacked_apply_x5_20261225_test.dart`
- Create：`docs/plans/2026-12-25-slice-x5-cross-device-unpacked-project-apply.md`

红线与零触碰：
- **100% Web-safe**：零 `dart:io`、`dart:ffi`、`dart:isolate`、`dart:html`、`package:flutter/material.dart`、硬编码 `Color(0x...)`、`showDialog`/`AlertDialog`/`showModalBottomSheet`、`DateTime.now`/`Timer.`、`package:studio_sdk/studio_sdk.dart`。
- **零触碰**：`studio_desktop_shell_app.dart`（避开 M7）、`professional_workbench_panels.dart`（避开 C5）、`audio_diagnostics_dock.dart` / `studio_sdk`（避开 A7）、`studio_document` / `studio_store`（避开 U8c）、`workbench_session.dart`、`streaming_archive_panel.dart`、`apps/`、`schemas/`、`user_version=9`、`native/`、`syncLock`、字幕导出、音频 underrun、`LICENSE.core`、`docs/implementation/`。
- **诚实口径**：仅在云端 Linux Flutter Widget 注入测试下验证，**不宣称**真机、六端验收或直连 RTC 已开通（`directRtcAvailable == false` 等 3 条诚实锁永久保留）。

## 6. 验收标准（仅云端 Linux Flutter Widget 注入口径）

- **T1（向后兼容与暂不载入）**：解包成功后既触发外部 `onUnpacked` 回调，又在 Step 3 展示「已解包工程就绪」区；点击「暂不载入」收起确认区且当前 `session` 片段与 `projectRoot` 完全不变。
- **T2（一键载入工作台与 `projectRoot` 更新）**：点击「载入到当前工作台」调用 `restoreProjectJson`，验证 `session.projectRoot` 更新为 `outcome.outputPath`、时间线片段与素材同步为解包工程内容、页内展示成功摘要且零弹窗。
- **T3（载入后离线素材一键跳转 Step 2）**：解包工程包含离线素材时，载入后展示「去重连离线素材」按钮（`>=48×48dp`）；点击后窄屏向导直接切换到 Step 2（`CrossDeviceHandoffStep.relink`）可见 `OfflineMediaRelinkPanel`。
- **T4（fail-closed 非法 JSON 回滚）**：解包产出非法 `projectJson` 时，点击「载入到当前工作台」返回 `false`、立即回滚 `session.projectRoot`、当前片段与素材零污染、页内展示错误提示。
- **T5（三视口零溢出与静态红线守卫）**：`1280×800`、`390×844`、`844×390` 零溢出且新增按钮 `>=48×48dp`；静态守卫确认 `cross_device_project_handoff_panel.dart` 100% Web-safe、仅用 `material_ui` + `EditingBayTokens`、零新增硬编码 `Color(0x...)`、零弹窗、零 `syncLock`。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 X5 + X2 + X3 + M4。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo
2. Agent 时间线路由
3. **跨端工程互通与归档**（本切片 X5 打通 Step 3 解包完成 → 一键载入当前工作台 → 离线素材一键跳 Step 2 重连的端到端交互闭环）
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. **音频 / 字幕 / 跨端三条专项线收口**（本切片补齐跨端工程交接工作台最后一公里闭环）
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 8. 审核修改记录

- **R1 4/4 审查结论（2026-12-25，`@啾啾` / `@字幕导出` / `@音频` / `@美术设计` 全票通过 ✅）**：
  1. `docs/plans/2026-12-25-slice-x5-cross-device-unpacked-project-apply.md` §3（`@啾啾` R1 非阻塞提醒 1）：**改前**仅在新一次解包成功写入 `_pendingUnpackedOutcome` 时清空错误态；**改后**同步清空上一次的 `_lastAppliedSummary` 与 `_applyUnpackedError` 并在 T2 中增加二次解包清旧摘要断言，避免旧提示残留。
  2. `docs/plans/2026-12-25-slice-x5-cross-device-unpacked-project-apply.md` §6 T5（`@啾啾` R1 非阻塞提醒 2）：**改前**泛指零硬编码颜色；**改后**在 T5 静态守卫中精确拦截硬编码 `Color(0x`，不误伤既有的 `Color(EditingBayTokens...)`。
