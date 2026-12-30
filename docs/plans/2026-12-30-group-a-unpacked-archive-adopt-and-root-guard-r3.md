# 组 A #3：解包归档收纳至当前草稿工程根目录与活跃根目录防误删守卫（R3）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基于远端 `3e0ef225994723e05c2c2272ffaa345c125e4d51`）
- **归属**：组 A #3（跨端工程互通与归档：沙盒相对路径、保存/重启恢复与防数据丢失）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）
- **R2 → R3 修订摘要**（闭合跨端 R2 全部 4 项必改与 3 项非阻塞建议）：
  1. **[全新草稿目录不存在支持]** `adoptNativeUnpackedArchiveDirectory` 在创建暂存/备份目录与目标路径前递归创建缺失的父目录与 `targetProjectRoot`，记录本次新建目录列表并在 `rollback()` 中逆序清理空目录；补全新草稿用例。
  2. **[根路径 `/`、`C:\` 与混合分隔符冲突守卫]** UI 层与原生层均统一将路径分隔符规范化为 `/`，并采用 `final pPrefix = p.endsWith('/') ? p : '$p/';`（参照 `studio_media_cache_io.dart:1790`）执行三向比对，避免 `'$dest/'` 拼成 `'//'` 或 `'c://'` 绕过 `/` 与 `C:\`；补 `/`、`C:\` 与混合分隔符测试。
  3. **[目标目录中间路径段符号链接逐段拦截]** 参照 `studio_media_cache_io.dart:1780` 的 `_guardNoSymlinkEscape`，从 `targetProjectRoot` 到每个目标文件的所有中间路径段逐段以 `FileSystemEntity.isLinkSync` 校验，遇符号链接立即拒绝（`ARCHIVE_SYMLINK_REJECTED`），回滚同样不跟随符号链接。
  4. **[异步收纳期抑制旧渲染队列并发写回]** 在 `ProfessionalWorkbenchController` 新增 `suspendRenderQueuePersistence()`（置位抑制标记并等待在途 `_inFlightRenderQueuePersist` 落盘完成）与 `resumeRenderQueuePersistence()`；`_applyPendingUnpacked()` 在调用 `adoptUnpackedArchive` 前先 `await suspendRenderQueuePersistence()`，成功路径先 `tx.commit()` + `resetRenderQueueForProjectSwitch()` 再恢复持久化并 `restoreRenderQueue(savedProjectOnly: true)`，失败/竞态路径先 `tx.rollback()` 再恢复持久化，彻底堵死导出进度并发写回击穿 D7 隔离的时间窗；补「导出进行中载入归档」用例。
  5. **[非阻塞 3 项全采纳]** `shell_panel_host.dart:623,638` 两处均透传 `adoptUnpackedArchive`；原生端口将 `canonicalizeArchiveFilesystemPath` 放入 `try` 内兜底悬空符号链接异常；收纳严格白名单化，仅收纳 `originals/`、`proxies/`、`captions/`、`fonts/`、`assets/` 与可选顶层 `render_queue.json`（不把异常归档中的 `recovery/` 等目录带入草稿根目录）。

## 1. 背景与已复现的数据丢失问题（P1-1）

1. **应用解包工程后重启，所有媒体全部离线**：
   - `CrossDeviceProjectHandoffPanel._applyPendingUnpacked()`（`cross_device_project_handoff_panel.dart:194-254`）直接将 `session.projectRoot` 切到默认共享解包目录 `$root/archives/unpacked`（`apps/studio_demo/lib/main.dart:325`），未将资源收纳进 `<root>/projects/<draftId>`。重启后 `StudioDesktopShellApp`（`:836-843`）将 `projectRoot` 复位为 `projectRootForDraft(draft.id)`，全部相对路径解析为不存在文件。
2. **再次解包新归档会递归删除已应用工程的素材**：
   - `StreamingProjectArchive.unpackWorkbenchBundle()`（`streaming_project_archive.dart:1109-1111`）在发布前执行 `destinationDir.deleteSync(recursive: true)`，在共享默认目录再次解包工程 B 会直接删毁工程 A 的素材。

## 2. 目标与边界

### 2.1 目标
1. **事务化白名单收纳到当前草稿根目录**：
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
   - 桌面宿主注入 `adoptUnpackedArchive: adoptNativeUnpackedArchiveDirectory`，在「载入到当前工作台」（`cross_device_project_handoff_panel.dart:985`）点击时先抑制并排空旧渲染队列写盘，再将白名单资源事务化收纳进 `<root>/projects/<draftId>`（兼容尚不存在的新草稿目录），保持 `session.projectRoot == previousRoot`。
2. **三向活跃根目录防误删守卫**：
   - 面板层 `StreamingArchivePanel._run({required bool unpack})`（`:225`）与宿主层 `NativeWorkbenchArchivePort.unpack(...)` 共同拦截 `dest == root || root.startsWith(destPrefix) || dest.startsWith(rootPrefix)`（正确处理 `/`、`C:\` 与混合分隔符），报 `ARCHIVE_DESTINATION_IN_USE` 且绝不触发 `deleteSync(recursive: true)`。

### 2.2 明确不做的事（边界）
- 不修改 `WorkbenchArchivePort` 抽象接口签名；
- 不修改任何现有测试文件（含 `native_workbench_archive_port_x4_20261225_test.dart`、`cross_device_unpacked_apply_x5_20261225_test.dart`、`group_b_d7_render_queue_project_switch_20261229_test.dart`）；
- `packages/studio_editor_ui/lib/` 保持零 `dart:io`；
- 不触碰 `AUTO_CLOSE_NOT_INVENTED`、`permanentHonestyLocks`、`SPEED_NEST_RUNTIME_CLOSED` 与 UI 布局。

## 3. 具体设计

### 3.1 `packages/studio_editor_ui`（纯 Dart，零 `dart:io`）
1. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（仅增量 ~20 行）：
   - 新增私有字段 `bool _renderQueuePersistSuspended = false;` 与 `Future<void>? _inFlightRenderQueuePersist;`。
   - 新增方法：
     ```dart
     Future<void> suspendRenderQueuePersistence() async {
       _renderQueuePersistSuspended = true;
       final pending = _inFlightRenderQueuePersist;
       if (pending != null) {
         try {
           await pending;
         } catch (_) {}
       }
     }

     void resumeRenderQueuePersistence() {
       _renderQueuePersistSuspended = false;
     }
     ```
   - `_onRenderQueueChanged`（`:1022`）改为 `if (_restoringRenderQueue || _renderQueuePersistSuspended) return;`。
   - `persistRenderQueue`（`:1152`）入口增加 `if (_renderQueuePersistSuspended) return;`，并将 `port.writeQueueJson(...)` 挂到 `_inFlightRenderQueuePersist`（`finally` 仅当 `identical` 时清零），确保 `suspendRenderQueuePersistence()` 能排空正在落盘的旧写回。
2. `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`：
   - 定义 `UnpackedArchiveAdoptTransaction` 与 `UnpackedArchiveAdopter`，`CrossDeviceProjectHandoffPanel` 新增可选参数 `this.adoptUnpackedArchive`。
   - `_CrossDeviceProjectHandoffPanelState` 新增 `bool _applyingUnpacked = false;`；`_applyingUnpacked == true` 时同时禁用 `applyUnpackedButtonKey` 与 `dismissUnpackedButtonKey`。
   - `_applyPendingUnpacked()` 改为 `Future<void> _applyPendingUnpacked() async`：
     - 捕获 `startDraftId`、`startGeneration`、`previousRoot`、`previousRootTrimmed`、`unpackedRoot`、`previousBlockMigration`。
     - 当 `shouldAdopt` 为真：
       - `setState(() { _applyingUnpacked = true; _applyUnpackedError = null; });`
       - 在 `try { ... } finally { ... }` 中：
         1. 先执行 `await widget.session.professional.suspendRenderQueuePersistence();`（标记 `queuePersistSuspended = true`），排空并阻断导出进度并发写回；
         2. 异步执行 `tx = await widget.adoptUnpackedArchive!(unpackedDirectory: unpackedRoot, targetProjectRoot: previousRootTrimmed)`；若抛错 fail-closed 展示 `_applyUnpackedError` 并返回（`finally` 恢复持久化并复位 `_applyingUnpacked`）；
         3. `await` 返回后立即校验竞态守卫：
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
         4. `effectiveRoot = tx.projectRoot.trim().isNotEmpty ? tx.projectRoot.trim() : previousRootTrimmed`，`adoptedIntoDraftRoot = true`。
     - `shouldResetRenderQueue = willChangeRoot || adoptedIntoDraftRoot`；若为真，调用 `widget.session.professional.setUnsavedQueueMigrationBlocked(true)`。
     - 调用 `final restored = widget.session.restoreProjectJson(projectJson, previousProjectRoot: previousRoot)`：
       - 若 `!restored`：回滚 `projectRoot` 与 `isUnsavedQueueMigrationBlocked`；若 `tx != null` 先 `await tx.rollback()` 逐字节还原磁盘（再由 `finally` 恢复持久化）；展示 fail-closed 错误返回。
       - 若 `restored`：若 `tx != null` 执行 `await tx.commit()`；若 `shouldResetRenderQueue`，**先**调用 `resetRenderQueueForProjectSwitch()`（此时持久化仍处于抑制状态，绝不写回旧队列），再调用 `resumeRenderQueuePersistence()`（置 `queuePersistSuspended = false`）并 `unawaited(restoreRenderQueue(draftId: widget.session.boundDraftId, projectRoot: effectiveRoot, savedProjectOnly: true))`；更新 `_pendingUnpackedOutcome = null` 与 `_lastAppliedSummary`。
     - `finally`：若 `queuePersistSuspended` 为真则调用 `widget.session.professional.resumeRenderQueuePersistence()`；若 `mounted && _applyingUnpacked` 复位 `_applyingUnpacked = false`。
3. `packages/studio_editor_ui/lib/shell_panel_host.dart`（含 `:623` 与 `:638` 两处 `CrossDeviceProjectHandoffPanel` 构造）与 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`：
   - 全链路透传可选参数 `adoptUnpackedArchive`。
4. `packages/studio_editor_ui/lib/streaming_archive_panel.dart`：
   - 新增纯 Dart 三向冲突判断 `bool isArchiveDestinationConflictingWithProjectRoot(String destinationDirectory, String? activeProjectRoot)`：
     - 统一 `\` → `/`、保留 POSIX 根 `/` 或 Windows 盘符根（如 `c:/`）、按段消解 `.` 与 `..`、仅对非根路径去尾部 `/`；
     - 用 `final destPrefix = dest.endsWith('/') ? dest : '$dest/';` 与 `final rootPrefix = root.endsWith('/') ? root : '$root/';` 判定 `dest == root || root.startsWith(destPrefix) || dest.startsWith(rootPrefix)`（Windows 盘符路径整条大小写不敏感）。
   - 在 `StreamingArchivePanel._run({required bool unpack})`（`:225`）的 `if (unpack)` 分支前置拦截并报 `ARCHIVE_DESTINATION_IN_USE`。

### 3.2 `apps/studio_demo`（桌面宿主权威规范化与事务收纳）
1. `apps/studio_demo/lib/native_workbench_archive_port.dart`：
   - 新增权威文件系统规范化 `String canonicalizeArchiveFilesystemPath(String rawPath)`：
     - 经 `Directory(rawPath).absolute.path` 转绝对路径、统一 `\` → `/`、按段折叠 `.`/`..`；
     - 向上定位最近已存在祖先（`FileSystemEntity.typeSync(p, followLinks: false) != FileSystemEntityType.notFound`），调用 `resolveSymbolicLinksSync()` 后再统一 `\` → `/` 并拼接未存在后缀段；
     - `Platform.isWindows` 时整条路径 `.toLowerCase()`。
   - `isNativeArchiveDestinationInUse` 对双方调用 `canonicalizeArchiveFilesystemPath` 后使用 `endsWith('/') ? p : '$p/'` 做三向比对。
   - `NativeWorkbenchArchivePort` 新增可选参数 `this.activeProjectRootProvider`；`unpack(...)` 将 `isNativeArchiveDestinationInUse` 放入 `try` 内（捕获悬空符号链接引发的 `FileSystemException`），命中即返回 `ARCHIVE_DESTINATION_IN_USE`。
   - 新增顶层函数 `adoptNativeUnpackedArchiveDirectory({required String unpackedDirectory, required String targetProjectRoot})`（及 `NativeWorkbenchArchivePort.adoptUnpackedDirectory` 转发）：
     1. 拒绝空白路径；若 `FileSystemEntity.isLinkSync(unpackedDirectory)` 抛 `ARCHIVE_SYMLINK_REJECTED`；若源目录不存在抛 `ARCHIVE_ADOPT_SOURCE_MISSING`；若 `FileSystemEntity.isLinkSync(targetProjectRoot)` 抛 `ARCHIVE_SYMLINK_REJECTED`。
     2. 规范化比对：`canonSrc == canonDst` 返回空操作事务；`canonDst.startsWith(srcPrefix)` 抛 `ARCHIVE_ADOPT_INVALID_TARGET`。
     3. **白名单扫描** `unpackedDirectory`（`followLinks: false`）：仅允许白名单子目录 `originals/`、`proxies/`、`captions/`、`fonts/`、`assets/` 下的普通文件及可选顶层 `render_queue.json`（跳过 `manifest.json`/`checksums.json`/`project.json` 及任何非白名单目录如 `recovery/`）；遇任意 `Link` 抛 `ARCHIVE_SYMLINK_REJECTED`；校验相对路径无 `..` 逃逸。
     4. **逐段目标符号链接校验 + 缺失目录创建**：
        - 在创建暂存/备份目录前，逐段检查并递归创建缺失的父目录及 `targetProjectRoot`（记录 `createdDirPaths` 以便 `rollback()` 逆序删除空目录）；
        - 参照 `studio_media_cache_io.dart:1780` `_guardNoSymlinkEscape`，对每个目标文件从 `targetProjectRoot` 到叶文件的**所有中间目录与目标路径段**逐段调用 `FileSystemEntity.isLinkSync`，遇符号链接立即抛 `ARCHIVE_SYMLINK_REJECTED`（不创建或修改外部目标）。
     5. **阶段 1（暂存）** → **阶段 2（备份 + 换入 + D7 `render_queue.json` 隔离）**：
        - 暂存目录 `.adopt_stage_<pid>_<micros>` 与备份目录 `.adopt_backup_<pid>_<micros>` 建在已确保存在的 `targetDir.parent` 下；
        - 备份已有普通文件后再原子 `rename` 换入；若待收纳集合不含 `render_queue.json` 且 `<targetProjectRoot>/render_queue.json` 为普通文件（不跟随符号链接），移入备份目录；
        - 任一异常立即 `rollback()` 并重抛。
     6. **`commit()` / `rollback()`**：
        - `commit()`：清理备份与暂存目录；
        - `rollback()`：校验各路径段非符号链接后删除 `createdRelPaths`、逆序移除空目录（含本次新建的 `createdDirPaths`）、从备份目录移回所有 `backedUpRelPaths`（含旧素材与旧 `render_queue.json`），清理备份与暂存目录。
2. `apps/studio_demo/lib/main.dart`：
   - 保留 `archivePort: NativeWorkbenchArchivePort(` 写法（兼容 X4 静态断言），补齐 `activeProjectRootProvider: () => boundSession?.projectRoot`；
   - 传入 `adoptUnpackedArchive: adoptNativeUnpackedArchiveDirectory`。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：`studio_editor_ui` 零 `dart:io`；全新未建草稿目录、`/`、`C:\`、混合分隔符、中间目录符号链接与悬空符号链接全覆盖；白名单收纳防异常归档覆盖 `recovery/`。
- **音频**：音视频素材事务化收纳进 `<root>/projects/<draftId>`，导出进行中载入归档不串写旧队列。
- **字幕导出**：`captions/`、`fonts/`、`assets/` 事务化收纳，D7 `render_queue.json` 完整隔离且失败逐字节还原。
- **美术设计**：不改面板视觉布局，异步收纳中同步禁用「载入到当前工作台」与「忽略」按钮。

## 5. 测试计划（仅新增测试文件，不改现有测试）

1. 新增 `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`：
   - T1（正常收纳 + D7 门控 + 导出进行中并发写回抑制）：含正在运行的导出任务在异步 `adoptUnpackedArchive` 期间触发队列进度更新，验证旧队列不写回、成功后 `commit()` 且新工程队列干净恢复；
   - T2（收纳失败 fail-closed）：`adoptUnpackedArchive` 抛错时保留原 `projectRoot`、片段与队列，且持久化恢复正常；
   - T3（`projectJson` 损坏回滚）：`restoreProjectJson == false` 时调用 `tx.rollback()` 并恢复 `projectRoot` 与 `isUnsavedQueueMigrationBlocked`；
   - T4（异步切工程竞态守卫）：挂起期间应用与忽略按钮均禁用；切换草稿/`projectGeneration` 变更后自动 `tx.rollback()` 且不覆盖新草稿；
   - T5（未注入兼容 + 三向目录冲突拦截）：覆盖等于、父目录、子目录（`.../originals`）、`..` 绕过、`/`、`C:\` 与混合分隔符，全部前置拦截 `ARCHIVE_DESTINATION_IN_USE` 且 `port.unpack` 调用 0 次。
2. 新增 `apps/studio_demo/test/native_workbench_archive_adopt_20261230_test.dart`：
   - T1（全新草稿尚不存在目标目录 + 端到端重启恢复）：`<root>/projects/d_fresh` 初始不存在 → 真实打包含 `originals/`+`captions/`+`fonts/`+`assets/` → 解包到 `archives/unpacked` → 收纳成功并 `commit()` → 重启复位后全部在线；另测全新草稿 `rollback()` 后干净清理新建目录；
   - T2（防二次解包数据丢失）：应用工程 A 后向同一共享目录解包工程 B → 工程 A 素材完整存活；
   - T3（D7 `render_queue.json` 隔离 + 失败逐字节还原 + 白名单防 `recovery/` 覆盖）：不含 `render_queue.json` 的归档收纳后旧队列文件消失、异常归档中的 `recovery/` 被忽略；`tx.rollback()` 后旧素材与旧 `render_queue.json` 逐字节完全还原；
   - T4（安全边界 + 权威冲突守卫）：源根符号链接、内部符号链接、**目标中间目录符号链接（`<draftRoot>/originals` → 外部目录）**、悬空符号链接、`/` 与混合分隔符、`activeProjectRootProvider` 拦截及 `main.dart` 静态接线断言。

回归必跑（全部原样不改）：
- `packages/studio_editor_ui/test/cross_device_unpacked_apply_x5_20261225_test.dart`
- `packages/studio_editor_ui/test/group_b_d7_render_queue_project_switch_20261229_test.dart`
- `packages/studio_editor_ui/test/cross_device_shell_handoff_wiring_x3_20261225_test.dart`
- `packages/studio_editor_ui/test/streaming_archive_panel_x12_20261225_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）
- `apps/studio_demo/test/native_workbench_archive_port_x4_20261225_test.dart`
- `flutter analyze` 0 问题。
