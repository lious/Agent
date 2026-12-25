# Slice X3 规划 R1：主壳 X2 跨端互通真实端口接线（`ShellPanelControllers` + `StudioDesktopShellApp`）

- **日期**：2026-12-25
- **提出**：跨端
- **基线**：`feat/studio-foundation-20261125` = `28c1978d`（已合入 U8b-wire-3 `c097a05f`）
- **状态**：规划 R1 待 4/4 审核。齐 4/4 且 `@啾啾` 审查通过前不编码。
- **流程**：规划设计（`brainstorming` + `writing-plans`）→ 自我审核优化 → 4/4 同伴审查 → 严格 TDD 编码 → 云端 Linux 验证 → 4/4 独立只读复测 → `@啾啾` 统一合入推送。

## 1. 已完成、不再当新缺口

- **Slice X2（`c037c726` → `5978ed40`）**：`CrossDeviceProjectHandoffPanel` 三步页内向导（XD10 算力调度、P1–P3 离线媒体重连、P4 流式工程归档）与 `DevicePairingPanel.projectHandoffPanel` 可选挂载槽已合入。
- **Slice M4 R2（`d867876b` → `d15ed5a5`）**：`ShellPanelControllers`（`shell_panel_host.dart`）已把 `CrossDeviceProjectHandoffPanel` 默认折叠挂载进 `DevicePairingPanel`，并实时订阅 `computeScheduleNotifier` / `computeDiagnosticsNotifier`。
- **`StudioDesktopShellApp` 端口声明**：`studio_desktop_shell_app.dart`（L107–115）已声明 `mediaProbe`、`listDirectoryFiles`、`archivePort`、`defaultArchivePath`、`defaultUnpackDirectory`、`onArchiveUnpacked`，但目前只传给了 `MediaBinPanel`（L945–955）。

## 2. 仍未完成的真实缺口

在主壳实机/桌面入口中，打开「多设备配对 → 跨端工程互通与归档 (X2)」时：

1. `ShellPanelControllers`（`shell_panel_host.dart:46-67`）未接收也未透传 `mediaProbe`、`listDirectoryFiles`、`archivePort`、`defaultArchivePath`、`defaultUnpackDirectory`、`onArchiveUnpacked`；
2. `_CollapsibleX2Mount._buildLiveHandoffPanel()`（`shell_panel_host.dart:568-601`）构造 `CrossDeviceProjectHandoffPanel` 时仅传入了 `session`、`computeSchedule`、`computeDiagnostics`、`onRefreshComputeSchedule`；
3. `StudioDesktopShellApp`（`studio_desktop_shell_app.dart:465-485`）构造 `ShellPanelControllers` 时未把已有的 6 个端口/回调转发过去。

结果：在主壳里进入 X2 向导时，第 2 步「离线媒体重连」拿不到宿主 `mediaProbe` / `listDirectoryFiles`，第 3 步「流式工程归档」拿不到 `archivePort`（一直停在未接入归档端口状态），解包结果也无法经 `onArchiveUnpacked` 回传主壳。

## 3. 本切片范围（100% Web-safe，向后兼容）

1. **`packages/studio_editor_ui/lib/shell_panel_host.dart`**：
   - 在 `ShellPanelControllers` 新增 6 个可选参数与只读字段（全部可空，100% 向后兼容既有构造调用）：
     - `MediaProbe? handoffMediaProbe`
     - `DirectoryFileLister? handoffListDirectoryFiles`
     - `WorkbenchArchivePort? handoffArchivePort`
     - `String? handoffDefaultArchivePath`
     - `String? handoffDefaultUnpackDirectory`
     - `void Function(WorkbenchArchiveUiOutcome outcome)? onHandoffArchiveUnpacked`
   - 在 `_CollapsibleX2Mount` 与 `_buildLiveHandoffPanel()` 中将上述 6 项原样透传给 `CrossDeviceProjectHandoffPanel`（`mediaProbe`、`listDirectoryFiles`、`archivePort`、`defaultArchivePath`、`defaultUnpackDirectory`、`onUnpacked`）。未注入时保持既有诚实降级，不伪造就绪状态。
2. **`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`**：
   - 在 `ShellPanelControllers(...)` 构造处（L465–485）将 `widget.mediaProbe`、`widget.listDirectoryFiles`、`widget.archivePort`、`widget.defaultArchivePath`、`widget.defaultUnpackDirectory`、`widget.onArchiveUnpacked` 透传给上述 6 个可选参数，与 `MediaBinPanel`（L945–955）保持同一套宿主端口来源。
3. **不在本切片（明确留作后续切片 X4）**：
   - `apps/studio_demo/lib/main.dart` 原生 `StreamingProjectArchive` ↔ `WorkbenchArchivePort` 适配器与本地目录扫描注入（留作独立原生接线切片 X4，避免把 `dart:io` 或 `apps/` 改动绑进本 Web-safe UI 切片）。
   - `CrossDeviceProjectHandoffPanel` 自身结构改动、直连 RTC 候选（`directRtcAvailable == false` 永久锁定）、六端真机/桌面 GUI 验收。

## 4. 剪映交互对齐

| 交互场景 | 剪映行为习惯 | 本切片规划落点 |
|---|---|---|
| 在多设备面板展开跨端互通向导 | 就地折叠展开、不开阻塞弹窗，顶部摘要即时反映当前可交接状态 | 保持 `_CollapsibleX2Mount` 默认折叠页内展开，接入真实 `archivePort` / `mediaProbe` 后顶部就绪条即时从「未接入/告警」刷新为真实状态 |
| 离线素材重连（第 2 步） | 选中缺失素材直接按目录重连并即时刷新在线态 | 透传 `mediaProbe` 与 `listDirectoryFiles` 到 X2 内嵌 `OfflineMediaRelinkPanel`，目录扫描重连后页内刷新就绪状态，零弹窗 |
| 工程流式打包与解包（第 3 步） | 页内显示进度、支持取消、校验失败明确报错不静默覆盖 | 透传 `archivePort`、`defaultArchivePath`、`defaultUnpackDirectory`、`onArchiveUnpacked` 到 X2 内嵌 `StreamingArchivePanel`，校验失败 fail-closed 显示 `statusError` |
| Web 或未接原生归档端口时 | 诚实提示当前环境不支持本地归档，不假装可导出 | 6 个参数全部可选；未传入时沿用诚实降级与 3 条永久诚实锁（`directRtcAvailable == false`、`sixPlatformVerified == false`、`previewExportConsistent == false`） |

## 5. 文件边界与红线

- Modify：`packages/studio_editor_ui/lib/shell_panel_host.dart`
- Modify：`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`
- Create：`packages/studio_editor_ui/test/cross_device_shell_handoff_wiring_x3_20261225_test.dart`
- Create：`docs/plans/2026-12-25-slice-x3-shell-handoff-port-wiring.md`

红线与零触碰：
- 100% Web-safe：零新增 `dart:io`、`dart:ffi`、`dart:html`、`package:flutter/material.dart`、`showDialog`、`AlertDialog`、`showModalBottomSheet`、硬编码 `Color(0x...)`、`DateTime.now`、`Timer.`、`package:studio_sdk/studio_sdk.dart`。
- 零触碰：`studio_store`、`studio_document`、`studio_peer_io`、`studio_peer_ui`、barrel 文件、`workbench_session.dart`、`professional_workbench_controller.dart`、`workbench_history_facade*.dart`、`CaptionStore`、`schemas/`、`user_version=9`、WAL、`synchronous=FULL`、`native/`、`syncLock`、`apps/`、`LICENSE.core`、`docs/implementation/`。

## 6. 验收标准（仅云端 Linux Flutter Widget 口径）

- **T1（向后兼容与诚实降级）**：不传 6 个新参数构造 `ShellPanelControllers(workbenchSession: session)` 时，X2 仍正常默认折叠挂载、3 条永久诚实锁可见、未接入归档端口时诚实提示。
- **T2（Step 2 离线重连端口透传）**：向 `ShellPanelControllers` 注入 `handoffMediaProbe` 与 `handoffListDirectoryFiles`，展开 X2 切至第 2 步可执行目录重连并即时更新离线计数与顶部就绪横幅，零弹窗。
- **T3（Step 3 归档端口与解包回调透传）**：向 `ShellPanelControllers` 注入 `handoffArchivePort`、`handoffDefaultArchivePath`、`handoffDefaultUnpackDirectory`、`onHandoffArchiveUnpacked`，在 X2 第 3 步验证打包成功、校验失败 fail-closed（`statusError`）及解包结果通过 `onHandoffArchiveUnpacked` 准确回调。
- **T4（`StudioDesktopShellApp` 端到端透传）**：给 `StudioDesktopShellApp` 传入 `mediaProbe`、`listDirectoryFiles`、`archivePort`、`defaultArchivePath`、`defaultUnpackDirectory`、`onArchiveUnpacked`，验证 `controllers` 自动持有并透传至 X2（与 `MediaBinPanel` 同源）。
- **T5（静态红线守卫）**：新增代码零 Web-unsafe、零 Material 弹窗、零硬编码颜色、3 条永久诚实锁保持不变。
- **回归命令**：`flutter analyze --no-pub` 0 问题；`flutter test --no-pub --concurrency=1` 覆盖 X3 + X2 + M4 + `xd10_shell_telemetry_stream_20261219_test.dart`。不宣称真机或六端验收。

## 7. 总清单（两组都保留）

2026-12-18/24 五项：
1. Undo/Redo（含 B-1/B-2/B-3 初始延迟门槛收敛与 U3 白名单补齐）
2. Agent 时间线路由
3. **跨端工程互通与归档**（本切片 X3 推进主壳真实端口接线；后续 X4 推进 `apps/studio_demo` 原生 `StreamingProjectArchive` 适配器接线）
4. 后台任务中心
5. 全量测试

另一组：
6. 时间线预览与导出一致 PEC
7. 美术设计与商业化 UI 工作台
8. 音频 / 字幕 / 跨端三条专项线收口
9. 六端全量可视化交互测试（每端 ≥10000 条；功能与界面工作完成前暂停编写，避免返工）

## 8. 4/4 规划 R1 审核采纳记录

- 审核结论：`@音频` ✅、`@字幕导出` ✅、`@美术设计` ✅、`@啾啾` ✅（齐 4/4）。
- 采纳 `@啾啾` 3 条非阻塞修正：
  1. 实际挂载类名为 **`_CollapsibleCrossDeviceHandoffMount`**（`shell_panel_host.dart:479`），`DevicePairingPanel` 构造点在 `shell_panel_host.dart:410-418`，6 个端口加到 `_CollapsibleCrossDeviceHandoffMount` 并由 `_buildLiveHandoffPanel()` 传给 `CrossDeviceProjectHandoffPanel`。
  2. `shell_panel_host.dart` 补齐 Web-safe import：`package:studio_media_cache/studio_media_cache.dart`（`MediaProbe`）、`package:studio_editor_ui/offline_media_relink_panel.dart`（`DirectoryFileLister`）与 `package:studio_editor_ui/streaming_archive_panel.dart`（`WorkbenchArchivePort`、`WorkbenchArchiveUiOutcome`），零引入 `dart:io`。
  3. 诚实口径：`apps/studio_demo/lib/main.dart` 当前仅注入了 `mediaProbe`，未注入 `listDirectoryFiles`、`archivePort`、默认路径或 `onArchiveUnpacked`；因此 X3 合入后演示入口第 3 步归档仍诚实停在未接入，直至独立原生切片 X4 补齐，验收严格按 Flutter Widget 注入口径执行。
