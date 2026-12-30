# 组 A #3：解包归档收纳至当前草稿工程根目录与活跃根目录防误删守卫（R1）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基于远端 `d4238fc7ac4c918982376032bea8518ff9bf17db`）
- **归属**：组 A #3（跨端工程互通与归档：沙盒相对路径、保存/重启恢复与防数据丢失）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）

## 1. 背景与已复现的数据丢失问题（P1-1）

在只读审计中复现了两条直接导致素材离线与工程数据丢失的严重缺口：

1. **应用解包工程后重启，所有媒体全部离线**：
   - `CrossDeviceProjectHandoffPanel._applyPendingUnpacked()`（`packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart:200-215`）直接将 `session.projectRoot` 切到解包输出目录 `nextRoot`（桌面宿主默认共享目录 `$root/archives/unpacked`，见 `apps/studio_demo/lib/main.dart:325`），但未将解包出的 `originals/`、`proxies/`、`captions/`、`fonts/` 等资源复制到当前草稿专属根目录 `<root>/projects/<draftId>`。
   - 自动保存随后将相对路径（如 `originals/<hash>.mp4`）写入草稿快照；应用重启重新打开该草稿时，`StudioDesktopShellApp`（`packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:836-843`）将 `session.projectRoot` 复位为 `projectRootForDraft(draft.id)`（`<root>/projects/<draftId>`），所有媒体解析为不存在的路径。
2. **再次解包新归档会递归删除已应用工程的素材**：
   - `StreamingProjectArchive.unpackWorkbenchBundle()`（`packages/studio_store/lib/streaming_project_archive.dart:1109-1111`）在发布新解包结果前会执行 `destinationDir.deleteSync(recursive: true)`。
   - 若用户先应用了位于默认共享目录 `archives/unpacked` 的工程 A，再解包任意工程 B 到同一默认目录，工程 A 的全部素材和工程目录文件会被直接删除。

## 2. 目标与边界

### 2.1 目标
1. **收纳到草稿专属根目录（不劫持 `projectRoot`）**：
   - 在 `packages/studio_editor_ui` 新增纯 Dart 可选宿主回调 `UnpackedArchiveAdopter`（零 `dart:io`、不破坏现有 `WorkbenchArchivePort` 接口与 11 个既有测试桩）：
     ```dart
     typedef UnpackedArchiveAdopter = Future<String> Function({
       required String unpackedDirectory,
       required String targetProjectRoot,
     });
     ```
   - 桌面宿主（`apps/studio_demo/lib/main.dart`）注入 `NativeWorkbenchArchivePort.adoptUnpackedDirectory`；在 `CrossDeviceProjectHandoffPanel` 点击「载入解包工程」时，当 `adoptUnpackedArchive != null` 且当前会话已有草稿根目录 `previousRoot`（且 `unpackedRoot != previousRoot`），先将解包目录中的资源安全收纳（原子临时文件 + 重命名）复制到 `previousRoot`（`<root>/projects/<draftId>`），保持 `session.projectRoot == previousRoot` 再执行 `restoreProjectJson`，并重置/恢复渲染队列（沿用 D7 `savedProjectOnly: true` 与 `setUnsavedQueueMigrationBlocked(true)` 语义）。
   - 若收纳失败，严格 fail-closed：不改动 `session.projectRoot` 与当前工作台状态，展示中文错误提示；增加 `_applyingUnpacked` 防重入锁。
   - 重启后重新打开同一草稿，`projectRootForDraft(draft.id)` 直接命中 `<root>/projects/<draftId>` 下已收纳的资源，全部在线；后续向 `archives/unpacked` 解包工程 B 完全不影响工程 A。
2. **活跃工程根目录防误删守卫（纵深防御）**：
   - 在 `StreamingArchivePanel._runUnpack()`（`packages/studio_editor_ui/lib/streaming_archive_panel.dart`）调用 `port.unpack(...)` 之前，对 `destinationDirectory` 与 `widget.session.projectRoot` 做纯字符串路径规范化比对（统一 `/`、去尾部 `/`）；若解包目标目录等于当前活跃工程根目录、或是其祖先目录，直接拦截并报 `ARCHIVE_DESTINATION_IN_USE`（中文提示「解包目标目录正在被当前工程使用，请更换独立解包目录」），绝不触发 `destinationDir.deleteSync(recursive: true)`。
   - 在 `NativeWorkbenchArchivePort` 同步支持可选 `String? Function()? activeProjectRootProvider`，提供宿主侧二次防线。

### 2.2 明确不做的事（边界）
- 不修改 `WorkbenchArchivePort` 抽象接口签名（确保全部既有测试桩零改动）；
- 不修改任何现有测试文件（含 `cross_device_unpacked_apply_x5_20261225_test.dart`、`group_b_d7_render_queue_project_switch_20261229_test.dart`、`native_workbench_archive_port_x4_20261225_test.dart`）；
- `packages/studio_editor_ui/lib/` 保持零 `dart:io`（所有真实文件复制仅位于 `apps/studio_demo/lib/native_workbench_archive_port.dart`）；
- 不触碰 `AUTO_CLOSE_NOT_INVENTED`、`permanentHonestyLocks`、`SPEED_NEST_RUNTIME_CLOSED` 与 UI 视觉布局。

## 3. 具体设计

### 3.1 `packages/studio_editor_ui`（纯 Dart，零 `dart:io`）
1. `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`：
   - 新增 `typedef UnpackedArchiveAdopter = Future<String> Function({required String unpackedDirectory, required String targetProjectRoot});`
   - `CrossDeviceProjectHandoffPanel` 新增可选参数 `this.adoptUnpackedArchive`。
   - `_CrossDeviceProjectHandoffPanelState`：
     - 新增 `bool _applyingUnpacked = false;` 防重入，应用按钮在 `_applyingUnpacked` 时禁用。
     - `_applyPendingUnpacked()` 改为 `Future<void> _applyPendingUnpacked() async`：
       - 计算 `previousRoot = widget.session.projectRoot?.trim()`、`unpackedRoot = pending.outputPath?.trim()`；
       - 当 `widget.adoptUnpackedArchive != null && previousRoot != null && previousRoot.isNotEmpty && unpackedRoot != null && unpackedRoot.isNotEmpty && unpackedRoot != previousRoot` 时：
         - 先异步调用 `await widget.adoptUnpackedArchive!(unpackedDirectory: unpackedRoot, targetProjectRoot: previousRoot)`；
         - 抛错时 fail-closed 保留当前会话并更新 `_applyUnpackedError`；
         - 成功时 `effectiveRoot = adoptedRoot`（即 `previousRoot`），`adoptedIntoDraftRoot = true`。
       - 未注入 `adoptUnpackedArchive`（或无 `previousRoot` / 同目录）时保持现有逻辑不变（兼容全部既有单测）。
       - `shouldResetRenderQueue = willChangeRoot || adoptedIntoDraftRoot`；若 `restoreProjectJson` 返回 `false`，回滚 `projectRoot` 与 `isUnsavedQueueMigrationBlocked`。
       - `restoreProjectJson` 成功且 `shouldResetRenderQueue` 时，执行 `resetRenderQueueForProjectSwitch()` + `restoreRenderQueue(draftId: widget.session.boundDraftId, projectRoot: effectiveRoot, savedProjectOnly: true)`。
2. `packages/studio_editor_ui/lib/shell_panel_host.dart` 与 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`：
   - 透传可选参数 `adoptUnpackedArchive`（`StudioDesktopShellApp` → `ShellPanelHost` → `_CollapsibleCrossDeviceHandoffMount` → `CrossDeviceProjectHandoffPanel`）。
3. `packages/studio_editor_ui/lib/streaming_archive_panel.dart`：
   - 新增纯辅助函数 `bool isArchiveDestinationConflictingWithProjectRoot(String destinationDirectory, String? activeProjectRoot)`：统一 `\` → `/`、折叠重复 `/`、去尾部 `/` 后检查 `dest == root || root.startsWith('$dest/')`（Windows 盘符前缀大小写不敏感）。
   - 在 `_runUnpack()` 调用 `port.unpack(...)` 之前检查冲突；命中时直接进入失败态并给出 `ARCHIVE_DESTINATION_IN_USE` 明确中文提示，不调用 `port.unpack`。

### 3.2 `apps/studio_demo`（桌面宿主文件收纳）
1. `apps/studio_demo/lib/native_workbench_archive_port.dart`：
   - 新增可选构造参数 `this.activeProjectRootProvider`（默认 `null`），`unpack()` 前若与 `destinationDirectory` 冲突返回 `ARCHIVE_DESTINATION_IN_USE`。
   - 新增 `Future<String> adoptUnpackedDirectory({required String unpackedDirectory, required String targetProjectRoot}) async`：
     - 校验非空与源目录存在（否则抛 `StudioException('ARCHIVE_ADOPT_SOURCE_MISSING', unpackedDirectory)`）；
     - 拒绝 `targetProjectRoot` 位于 `unpackedDirectory` 内部（防递归复制，抛 `StudioException('ARCHIVE_ADOPT_INVALID_TARGET', targetProjectRoot)`）；
     - 规范化后若 `source == target` 直接返回 `targetProjectRoot`；
     - 递归遍历 `unpackedDirectory`（`followLinks: false`）：
       - 遇符号链接立即拒绝（`StudioException('ARCHIVE_SYMLINK_REJECTED', entity.path)`）；
       - 跳过顶层仅归档元数据文件 `manifest.json`、`checksums.json`、`project.json`；
       - 其余所有资源文件（`originals/`、`proxies/`、`captions/`、`fonts/` 及可选 `render_queue.json` 等）校验相对路径无 `..` 逃逸后，在 `targetProjectRoot` 下建目录、写入同级临时文件并原子 `rename` 到位（异常时清理临时文件）；
       - 不删除 `unpackedDirectory`，不删除 `targetProjectRoot` 中其他无关文件。
     - 返回 `targetProjectRoot`。
2. `apps/studio_demo/lib/main.dart`：
   - 将 `NativeWorkbenchArchivePort(defaultProjectRoot: '$root/projects')` 提为局部变量 `nativeArchivePort`，同时传给 `StudioDesktopShellApp` 的 `archivePort: nativeArchivePort` 与 `adoptUnpackedArchive: nativeArchivePort.adoptUnpackedDirectory`。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：`studio_editor_ui` 保持零 `dart:io`、Web 宿主无需传 `adoptUnpackedArchive` 即安全兼容；桌面宿主重启后媒体/字幕/字体相对路径 100% 命中 `<root>/projects/<draftId>`，二次解包不再破坏工程 A；路径冲突检测兼容 POSIX 与 Windows 分隔符。
- **音频**：解包归档中的音频素材与伴音文件完整原子收纳到草稿根目录，重启后波形/混音器源路径持续有效。
- **字幕导出**：解包归档中的 `captions/` 旁挂字幕与 `fonts/` 字体文件同步收纳到草稿根目录，重启后字幕预览与烧录不离线。
- **美术设计**：不改变面板布局与视觉样式，仅在收纳进行中禁用应用按钮防重复点击，收纳失败或目录冲突时显示已有 inline 错误提示。

## 5. 测试计划（仅新增测试文件，不改现有测试）

1. 新增 `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`：
   - T1：注入 `adoptUnpackedArchive` 时，应用解包工程保持 `session.projectRoot == previousRoot`（草稿根目录），调用 adopter 并完成 `restoreProjectJson` 与 D7 `render_queue` 重置/恢复；
   - T2：`adoptUnpackedArchive` 抛错时 fail-closed，保留 `previousRoot`、片段与渲染队列状态并展示错误提示；
   - T3：`adoptUnpackedArchive` 完成后若 `projectJson` 损坏，仍回滚 `projectRoot` 与 `isUnsavedQueueMigrationBlocked`；
   - T4：未注入 `adoptUnpackedArchive` 时保持既有行为（`session.projectRoot == unpackedRoot`）；
   - T5：`StreamingArchivePanel` 解包目标等于当前 `session.projectRoot` 或为其父目录时，前置拦截 `ARCHIVE_DESTINATION_IN_USE` 且 `port.unpack` 调用计数为 0（覆盖 POSIX 与 Windows 分隔符）。
2. 新增 `apps/studio_demo/test/native_workbench_archive_adopt_20261230_test.dart`：
   - T1（端到端重启恢复）：真实 `StreamingProjectArchive` 打包含 `originals/` + `captions/` + `fonts/` + `render_queue.json` 的归档 → 解包到共享 `archives/unpacked` → `adoptUnpackedDirectory` 到 `<root>/projects/d1` → 模拟重启复位 `projectRoot = <root>/projects/d1` 并 `restoreProjectJson` → 所有媒体/字幕/字体文件全部存在且 `offlineMediaIds` 为空；
   - T2（防二次解包数据丢失）：应用工程 A 后，向同一共享目录 `archives/unpacked` 解包工程 B（触发 `deleteSync(recursive: true)`）→ 工程 A 在 `<root>/projects/d1` 下的素材完整存活；
   - T3（安全边界）：拒绝符号链接（`ARCHIVE_SYMLINK_REJECTED`）、拒绝目标位于源目录内部（`ARCHIVE_ADOPT_INVALID_TARGET`）、跳过顶层 `manifest.json`/`checksums.json`/`project.json`、`activeProjectRootProvider` 拦截解包覆盖活跃根目录（`ARCHIVE_DESTINATION_IN_USE`）。

回归必跑（全部原样不改）：
- `packages/studio_editor_ui/test/cross_device_unpacked_apply_x5_20261225_test.dart`
- `packages/studio_editor_ui/test/group_b_d7_render_queue_project_switch_20261229_test.dart`
- `packages/studio_editor_ui/test/cross_device_shell_handoff_wiring_x3_20261225_test.dart`
- `packages/studio_editor_ui/test/streaming_archive_panel_x12_20261225_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）
- `apps/studio_demo/test/native_workbench_archive_port_x4_20261225_test.dart`
- `flutter analyze` 0 问题。
