# 组 A #3：解包归档收纳至当前草稿工程根目录与活跃根目录防误删守卫（R2）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基于远端 `8f4895837242a7c5fd5c0756b204e5811247ab7b`）
- **归属**：组 A #3（跨端工程互通与归档：沙盒相对路径、保存/重启恢复与防数据丢失）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）
- **R1 → R2 修订摘要**（闭合跨端 5 项必改 + 字幕导出 3 项必改 + 美术设计 2 项必改 + 音频 1 项必改 + 全部非阻塞建议）：
  1. **[事务化两阶段收纳与磁盘逐字节回滚]** `UnpackedArchiveAdopter` 返回 `UnpackedArchiveAdoptTransaction(projectRoot, commit, rollback)`：先在同级暂存目录完整拷贝校验，再备份目标已有文件（含旧 `render_queue.json`）后换入；若中途失败、异步等待期间切工程/卸载、或 `restoreProjectJson` 返回 `false`，一律执行 `rollback()` 将 `<root>/projects/<draftId>` 逐字节恢复到收纳前状态；仅当 `restoreProjectJson` 成功后 `commit()` 清理备份与暂存目录。
  2. **[D7 `render_queue.json` 隔离防跨工程复活]** 当解包目录不含 `render_queue.json` 时，收纳阶段将目标根目录已有普通文件 `render_queue.json`（不跟随符号链接）移入备份目录（`commit()` 时删除、`rollback()` 时原样还原），使 `restoreRenderQueue(savedProjectOnly: true)` 恢复为空队列，不复活旧草稿队列；同时明确 `setUnsavedQueueMigrationBlocked(true)` 与回滚均由 `shouldResetRenderQueue`（而非仅 `willChangeRoot`）门控。
  3. **[异步 `await` 工程切换 / 卸载 / 忽略竞态守卫]** `_applyPendingUnpacked()` 在 `await` 前捕获 `startDraftId`、`startGeneration`、`previousRoot`、`pending`，`_applyingUnpacked` 期间同时禁用「载入到当前工作台」与「忽略」按钮；`await` 返回后校验 `!mounted || boundDraftId != startDraftId || projectGeneration != startGeneration || projectRoot?.trim() != previousRoot || !identical(_pendingUnpackedOutcome, pending)`，命中则立即 `await tx.rollback()` 并中止写回，`finally` 中仅在 `mounted` 时复位 `_applyingUnpacked`。
  4. **[三向目录冲突守卫 + 原生权威文件系统规范化]** 补全 `dest.startsWith('$root/')`（拦截目标位于活跃根目录内部，如 `.../originals`）；面板层在 `StreamingArchivePanel._run({required bool unpack})`（`:225`）的 `if (unpack)` 分支做纯 Dart 按段消解 `.`/`..` 的第一道 UI 拦截；原生端口 `NativeWorkbenchArchivePort` 做权威文件系统规范化（绝对路径 + `.`/`..` 折叠 + 最近已存在祖先 `resolveSymbolicLinksSync` + Windows 全路径大小写不敏感）。
  5. **[`main.dart` 完整接线并兼容 X4 静态断言]** 保留 `archivePort: NativeWorkbenchArchivePort(` 写法（兼容 `native_workbench_archive_port_x4_20261225_test.dart:271`），同时传入 `activeProjectRootProvider: () => boundSession?.projectRoot`（`main.dart:178,402`），并传入顶层函数 `adoptUnpackedArchive: adoptNativeUnpackedArchiveDirectory`；收纳清单补列 `assets/` 并明确拒绝源目录根本身为符号链接。

## 1. 背景与已复现的数据丢失问题（P1-1）

1. **应用解包工程后重启，所有媒体全部离线**：
   - `CrossDeviceProjectHandoffPanel._applyPendingUnpacked()`（`cross_device_project_handoff_panel.dart:194-254`）直接将 `session.projectRoot` 切到默认共享解包目录 `$root/archives/unpacked`（`apps/studio_demo/lib/main.dart:325`），未将资源收纳进 `<root>/projects/<draftId>`。重启后 `StudioDesktopShellApp`（`:836-843`）将 `projectRoot` 复位为 `projectRootForDraft(draft.id)`，全部相对路径解析为不存在文件。
2. **再次解包新归档会递归删除已应用工程的素材**：
   - `StreamingProjectArchive.unpackWorkbenchBundle()`（`streaming_project_archive.dart:1109-1111`）在发布前执行 `destinationDir.deleteSync(recursive: true)`，在共享默认目录再次解包工程 B 会直接删毁工程 A 的素材。

## 2. 目标与边界

### 2.1 目标
1. **事务化收纳到当前草稿根目录**：
   - 在 `packages/studio_editor_ui` 定义零 `dart:io` 的事务接口：
     ```dart
     final class UnpackedArchiveAdoptTransaction {
       const UnpackedArchiveAdoptTransaction({
         required this.projectRoot,
         required this.commit,
         required this.rollback,
       });

       final String projectRoot;
       final Future<void> Function() commit;
       final Future<void> Function() rollback;
     }

     typedef UnpackedArchiveAdopter = Future<UnpackedArchiveAdoptTransaction>
         Function({
       required String unpackedDirectory,
       required String targetProjectRoot,
     });
     ```
   - 桌面宿主注入 `adoptUnpackedArchive: adoptNativeUnpackedArchiveDirectory`，在「载入到当前工作台」（`cross_device_project_handoff_panel.dart:985`）点击时将解包资源事务化收纳进 `<root>/projects/<draftId>`，保持 `session.projectRoot == previousRoot`，重启后 100% 命中在线素材，二次解包工程 B 不影响工程 A。
2. **三向活跃根目录防误删守卫**：
   - 面板层 `StreamingArchivePanel._run({required bool unpack})`（`:225`）与宿主层 `NativeWorkbenchArchivePort.unpack(...)` 共同拦截 `dest == root || root.startsWith('$dest/') || dest.startsWith('$root/')`，报 `ARCHIVE_DESTINATION_IN_USE` 且绝不触发 `deleteSync(recursive: true)`。

### 2.2 明确不做的事（边界）
- 不修改 `WorkbenchArchivePort` 抽象接口签名；
- 不修改任何现有测试文件（含 `native_workbench_archive_port_x4_20261225_test.dart`、`cross_device_unpacked_apply_x5_20261225_test.dart`、`group_b_d7_render_queue_project_switch_20261229_test.dart`）；
- `packages/studio_editor_ui/lib/` 保持零 `dart:io`；
- 不触碰 `AUTO_CLOSE_NOT_INVENTED`、`permanentHonestyLocks`、`SPEED_NEST_RUNTIME_CLOSED` 与 UI 布局。

## 3. 具体设计

### 3.1 `packages/studio_editor_ui`（纯 Dart，零 `dart:io`）
1. `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`：
   - 定义 `UnpackedArchiveAdoptTransaction` 与 `UnpackedArchiveAdopter`，`CrossDeviceProjectHandoffPanel` 新增可选参数 `this.adoptUnpackedArchive`。
   - `_CrossDeviceProjectHandoffPanelState` 新增 `bool _applyingUnpacked = false;`；`_applyingUnpacked == true` 时同时禁用「载入到当前工作台」按钮（`applyUnpackedButtonKey`）与「忽略」按钮（`dismissUnpackedButtonKey`）。
   - `_applyPendingUnpacked()` 改为 `Future<void> _applyPendingUnpacked() async`：
     - 若 `_applyingUnpacked` 为真直接返回。
     - 捕获 `startDraftId = widget.session.boundDraftId`、`startGeneration = widget.session.projectGeneration`、`previousRoot = widget.session.projectRoot`、`previousRootTrimmed = previousRoot?.trim()`、`unpackedRoot = pending.outputPath?.trim()`、`previousBlockMigration = widget.session.professional.isUnsavedQueueMigrationBlocked`。
     - 判断 `shouldAdopt = widget.adoptUnpackedArchive != null && previousRootTrimmed != null && previousRootTrimmed.isNotEmpty && unpackedRoot != null && unpackedRoot.isNotEmpty && unpackedRoot != previousRootTrimmed`。
     - 若 `shouldAdopt`：
       - `setState(() { _applyingUnpacked = true; _applyUnpackedError = null; });`
       - 在 `try/catch` 中执行 `tx = await widget.adoptUnpackedArchive!(unpackedDirectory: unpackedRoot, targetProjectRoot: previousRootTrimmed)`；若抛错则 fail-closed 展示 `_applyUnpackedError` 并在 `finally` 中 `if (mounted) setState(() => _applyingUnpacked = false)` 返回。
       - `await` 返回后立即校验竞态守卫：
         ```dart
         final stale = !mounted ||
             widget.session.boundDraftId != startDraftId ||
             widget.session.projectGeneration != startGeneration ||
             widget.session.projectRoot?.trim() != previousRootTrimmed ||
             !identical(_pendingUnpackedOutcome, pending);
         if (stale) {
           await tx.rollback();
           return;
         }
         ```
       - `effectiveRoot = tx.projectRoot.trim().isNotEmpty ? tx.projectRoot.trim() : previousRootTrimmed`，`adoptedIntoDraftRoot = true`。
     - 若 `!shouldAdopt`：`effectiveRoot = unpackedRoot`，保持既有行为不变。
     - `willChangeRoot = effectiveRoot != null && effectiveRoot.isNotEmpty && effectiveRoot != previousRoot`；`shouldResetRenderQueue = willChangeRoot || adoptedIntoDraftRoot`。
     - 若 `shouldResetRenderQueue`，调用 `widget.session.professional.setUnsavedQueueMigrationBlocked(true)`；若 `effectiveRoot != null && effectiveRoot.isNotEmpty`，置 `widget.session.projectRoot = effectiveRoot`。
     - 调用 `final restored = widget.session.restoreProjectJson(projectJson, previousProjectRoot: previousRoot)`：
       - 若 `!restored`：回滚 `widget.session.projectRoot = previousRoot`；若 `shouldResetRenderQueue` 恢复 `setUnsavedQueueMigrationBlocked(previousBlockMigration)`；若 `tx != null` 执行 `await tx.rollback()` 逐字节还原磁盘；若 `mounted` 显示 fail-closed 错误并返回。
       - 若 `restored`：若 `tx != null` 执行 `await tx.commit()`；若 `shouldResetRenderQueue`，调用 `resetRenderQueueForProjectSwitch()` 与 `unawaited(restoreRenderQueue(draftId: widget.session.boundDraftId, projectRoot: effectiveRoot, savedProjectOnly: true))`；更新 `_pendingUnpackedOutcome = null` 与 `_lastAppliedSummary`。
     - `finally` 中 `if (mounted && _applyingUnpacked) setState(() => _applyingUnpacked = false)`。
2. `packages/studio_editor_ui/lib/shell_panel_host.dart` 与 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`：
   - 透传可选参数 `adoptUnpackedArchive`（`StudioDesktopShellApp` → `ShellPanelHost` → `_CollapsibleCrossDeviceHandoffMount` → `CrossDeviceProjectHandoffPanel`）。
3. `packages/studio_editor_ui/lib/streaming_archive_panel.dart`：
   - 新增纯 Dart 规范化与三向冲突判断函数 `bool isArchiveDestinationConflictingWithProjectRoot(String destinationDirectory, String? activeProjectRoot)`：
     - 统一 `\` → `/`、保留 POSIX 根 `/` 或 Windows 盘符根（如 `c:/`）、按段消解 `.` 与 `..`、去尾部 `/`；
     - 返回 `dest == root || root.startsWith('$dest/') || dest.startsWith('$root/')`（Windows 盘符路径整条大小写不敏感）。
   - 在 `StreamingArchivePanel._run({required bool unpack})`（`:225`）的 `if (unpack)` 分支、调用 `port.unpack(...)` 之前执行前置拦截；命中时直接进入失败态并报告 `ARCHIVE_DESTINATION_IN_USE`（不调用 `port.unpack`）。

### 3.2 `apps/studio_demo`（桌面宿主权威规范化与事务收纳）
1. `apps/studio_demo/lib/native_workbench_archive_port.dart`：
   - 新增权威文件系统规范化辅助 `String canonicalizeArchiveFilesystemPath(String rawPath)`：
     - 经 `Directory(rawPath).absolute.path` 转为绝对路径并按段折叠 `.`/`..`；
     - 向上定位最近已存在祖先（`FileSystemEntity.typeSync(p, followLinks: false) != FileSystemEntityType.notFound`），对该祖先调用 `resolveSymbolicLinksSync()` 解析全部符号链接，再拼接未存在的剩余路径段；
     - 在 `Platform.isWindows` 上对整条规范化路径执行 `.toLowerCase()`。
   - 新增权威冲突判定 `bool isNativeArchiveDestinationInUse(String destinationDirectory, String? activeProjectRoot)`：对双方调用 `canonicalizeArchiveFilesystemPath` 后检查 `dest == root || root.startsWith('$dest/') || dest.startsWith('$root/')`。
   - `NativeWorkbenchArchivePort` 新增可选构造参数 `this.activeProjectRootProvider`；`unpack(...)` 入口在调用 `_archive.unpackWorkbenchBundle(...)` 前调用 `isNativeArchiveDestinationInUse`，命中即返回 `WorkbenchArchiveUiOutcome(ok: false, errorCode: 'ARCHIVE_DESTINATION_IN_USE', errorDetail: ...)`。
   - 新增顶层函数 `Future<UnpackedArchiveAdoptTransaction> adoptNativeUnpackedArchiveDirectory({required String unpackedDirectory, required String targetProjectRoot}) async`（及 `NativeWorkbenchArchivePort.adoptUnpackedDirectory` 转发方法）：
     1. 拒绝空白路径；若 `FileSystemEntity.isLinkSync(unpackedDirectory)` 直接抛 `StudioException('ARCHIVE_SYMLINK_REJECTED', unpackedDirectory)`；若源目录不存在抛 `StudioException('ARCHIVE_ADOPT_SOURCE_MISSING', unpackedDirectory)`；若 `FileSystemEntity.isLinkSync(targetProjectRoot)` 抛 `StudioException('ARCHIVE_SYMLINK_REJECTED', targetProjectRoot)`。
     2. 双方经 `canonicalizeArchiveFilesystemPath` 规范化：若 `canonSrc == canonDst` 返回空操作事务；若 `canonDst.startsWith('$canonSrc/')` 抛 `StudioException('ARCHIVE_ADOPT_INVALID_TARGET', targetProjectRoot)`。
     3. 递归扫描 `unpackedDirectory`（`followLinks: false`），遇任何 `Link` 抛 `ARCHIVE_SYMLINK_REJECTED`；跳过顶层仅归档元数据文件 `manifest.json`、`checksums.json`、`project.json`；收纳其余全部资源文件（`originals/`、`proxies/`、`captions/`、`fonts/`、`assets/` 及可选 `render_queue.json`），校验相对路径无 `..` 逃逸。
     4. **阶段 1（暂存）**：在 `targetDir.parent` 创建独立暂存目录 `.adopt_stage_<pid>_<micros>`，将全部待收纳文件完整拷贝到暂存目录；失败立即清理暂存目录并抛错（不触碰 `targetProjectRoot`）。
     5. **阶段 2（备份 + 换入）**：在 `targetDir.parent` 创建独立备份目录 `.adopt_backup_<pid>_<micros>`：
        - 逐文件检查目标路径：若目标已有普通文件（遇符号链接拒收），先移入备份目录并记录 `backedUpRelPaths`；再将暂存文件原子 `rename` 到位，新增文件记录 `createdRelPaths`；
        - **D7 `render_queue.json` 隔离**：若本次待收纳集合**不含** `render_queue.json`，且 `<targetProjectRoot>/render_queue.json` 存在且为普通文件（`FileSystemEntity.typeSync(..., followLinks: false) == FileSystemEntityType.file`），将其移入备份目录并记录到 `backedUpRelPaths`；
        - 本阶段任意异常立即执行 `rollback()` 并重抛。
     6. 返回 `UnpackedArchiveAdoptTransaction`：
        - `commit()`：递归删除备份目录与暂存目录（best-effort）。
        - `rollback()`：删除所有 `createdRelPaths`（并清理空父目录），将所有 `backedUpRelPaths` 从备份目录原子移回 `targetProjectRoot`（含旧素材与旧 `render_queue.json`），最后删除备份与暂存目录。
2. `apps/studio_demo/lib/main.dart`：
   - 保持 `archivePort: NativeWorkbenchArchivePort(...)` 原样写法（100% 兼容 `native_workbench_archive_port_x4_20261225_test.dart:271`），补齐 `activeProjectRootProvider: () => boundSession?.projectRoot`；
   - 并行传入 `adoptUnpackedArchive: adoptNativeUnpackedArchiveDirectory`。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：`studio_editor_ui` 零 `dart:io`、Web 宿主安全兼容；桌面端权威文件系统规范化覆盖相对路径、`.`/`..`、符号链接（含父目录符号链接）与 Windows 全路径大小写；事务化两阶段收纳保证任意失败零残留。
- **音频**：音视频素材与伴音原子收纳进 `<root>/projects/<draftId>`，重启与二次解包后路径持续有效；异步收纳期间切换草稿自动回滚不串写。
- **字幕导出**：`captions/`、`fonts/` 与 `assets/` 同步事务化收纳；旧 `render_queue.json` 隔离防跨工程复活且失败时原样还原。
- **美术设计**：不改变面板视觉布局，异步收纳中同时禁用「载入到当前工作台」与「忽略」按钮防竞态与重入。

## 5. 测试计划（仅新增测试文件，不改现有测试）

1. 新增 `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`：
   - T1（正常收纳 + D7 门控）：注入 `adoptUnpackedArchive` 后点击「载入到当前工作台」，`session.projectRoot` 保持 `previousRoot`、`commit()` 被调用 1 次、`rollback()` 0 次、`isUnsavedQueueMigrationBlocked == true`、`restoreRenderQueue(savedProjectOnly: true)` 生效；
   - T2（收纳失败 fail-closed）：`adoptUnpackedArchive` 抛错时保留原 `projectRoot`、片段与队列并展示错误提示；
   - T3（`projectJson` 损坏回滚）：`restoreProjectJson` 返回 `false` 时自动调用 `tx.rollback()` 并恢复 `projectRoot` 与 `isUnsavedQueueMigrationBlocked`；
   - T4（异步期间切工程竞态守卫）：`adoptUnpackedArchive` 挂起期间禁用应用与忽略按钮；若期间切换草稿/`projectGeneration` 变更，`await` 返回后自动调用 `tx.rollback()` 且不覆盖新草稿；
   - T5（未注入兼容 + 三向目录冲突拦截）：未注入时保持既有行为；`StreamingArchivePanel._run(unpack: true)` 对目标等于根目录、目标为父目录、目标位于根目录内部（如 `.../originals`）及含 `..` 绕过路径均前置拦截 `ARCHIVE_DESTINATION_IN_USE` 且 `port.unpack` 调用 0 次。
2. 新增 `apps/studio_demo/test/native_workbench_archive_adopt_20261230_test.dart`：
   - T1（端到端重启恢复）：真实 `StreamingProjectArchive` 打包含 `originals/` + `captions/` + `fonts/` + `assets/` 的归档 → 解包到共享 `archives/unpacked` → `adoptNativeUnpackedArchiveDirectory` 到 `<root>/projects/d1` 并 `commit()` → 模拟重启复位 `projectRoot = <root>/projects/d1` 并 `restoreProjectJson` → 全部资源存在、无离线素材；
   - T2（防二次解包数据丢失）：应用工程 A 后向同一共享目录 `archives/unpacked` 解包工程 B → 工程 A 在 `<root>/projects/d1` 下的素材完整存活；
   - T3（D7 `render_queue.json` 隔离 + 失败逐字节还原）：目标草稿目录已有旧素材与旧 `render_queue.json`，解包归档 B 不含 `render_queue.json` → 收纳后目标 `render_queue.json` 消失；若调用 `tx.rollback()`（模拟 T3 损坏 JSON），旧素材与旧 `render_queue.json` 逐字节完全还原且无新增残留文件；
   - T4（安全边界 + 权威冲突守卫）：拒绝源根目录为符号链接、拒绝内部符号链接、拒绝目标在源内部、跳过顶层 `manifest.json`/`checksums.json`/`project.json`；`NativeWorkbenchArchivePort.unpack` 配合 `activeProjectRootProvider` 拦截等于/父目录/子目录/`..`/符号链接指向活跃目录的解包（`ARCHIVE_DESTINATION_IN_USE`）；静态检查 `main.dart` 接入 `activeProjectRootProvider` 与 `adoptUnpackedArchive`。

回归必跑（全部原样不改）：
- `packages/studio_editor_ui/test/cross_device_unpacked_apply_x5_20261225_test.dart`
- `packages/studio_editor_ui/test/group_b_d7_render_queue_project_switch_20261229_test.dart`
- `packages/studio_editor_ui/test/cross_device_shell_handoff_wiring_x3_20261225_test.dart`
- `packages/studio_editor_ui/test/streaming_archive_panel_x12_20261225_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）
- `apps/studio_demo/test/native_workbench_archive_port_x4_20261225_test.dart`
- `flutter analyze` 0 问题。
