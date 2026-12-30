# 组 A #3：解包归档收纳至当前草稿工程根目录与活跃根目录防误删守卫（R5）

- **日期**：2026-12-30
- **分支**：`feat/studio-foundation-20261125`（基于远端 `c693c76ce1b11700b7abad75efcf38c9f3e18ab8`）
- **归属**：组 A #3（跨端工程互通与归档：沙盒相对路径、保存/重启恢复与防数据丢失）
- **责任人**：啾啾（须 字幕导出 / 音频 / 跨端 / 美术设计 4/4 审核同意后编码）
- **R4 → R5 修订摘要**（闭合跨端 R4 唯一 1 项必改与 2 项非阻塞建议，完整保留 R4 全部已核对设计）：
  1. **[条件化补写，杜绝切草稿覆毁 B 队列与破坏全新草稿逐字节回滚]** `ProfessionalWorkbenchController` 增加 `_renderQueuePersistDirtyWhileSuspended` 标记，`resumeRenderQueuePersistence()` 返回 `bool` 表示暂停期间是否确有被抑制的写入；`stale`（切草稿/卸载）分支**绝不**补写，仅当未切草稿（`mounted && boundDraftId == startDraftId && projectGeneration == startGeneration && projectRoot?.trim() == previousRootTrimmed`）且 `hadSuppressedPersist == true` 时才显式传入 `draftId: startDraftId, projectRoot: previousRootTrimmed` 补写；T4 补切到草稿 B 时 B 原有 `render_queue.json` 不被空队列覆盖用例。
  2. **[非阻塞 2 项]** `await suspendRenderQueuePersistence()` 返回后、调用 `adoptUnpackedArchive` 前先执行一次 `stale` 校验避免无谓收纳+回滚；§3.2.1 保留「未存在路径向上定位最近已存在祖先 `resolveSymbolicLinksSync()` 再拼接未存在后缀段」完整表述。
- **R3 → R4 继承摘要**：
  1. **[全量在途集合排空并发写盘]** `ProfessionalWorkbenchController` 改用 `final Set<Future<void>> _inFlightRenderQueueDiskOps = <Future<void>>{};` 追踪全部在途写盘；`suspendRenderQueuePersistence()` 中循环 `while (_inFlightRenderQueueDiskOps.isNotEmpty)` 调用 `Future.wait` 排空全部并发写入，杜绝先完成写入掩盖晚到写入；补多次并发写入测试。
  2. **[`migrateRenderQueueToSavedProject` 同步纳入暂停与排空]** `migrateRenderQueueToSavedProject`（`professional_workbench_controller.dart:1293-1310`）入口检查 `if (_renderQueuePersistSuspended) return false;` 并将其在途 Future 登记入同一 `_inFlightRenderQueueDiskOps` 集合，防止自动保存绕过暂停守卫写盘。
  3. **[完整恢复 R2 兼容分支与单层 `try/finally`]** 完整保留 `_applyingUnpacked` 重入早退、`shouldAdopt` / `willChangeRoot` 定义、`!shouldAdopt` 回退分支（`effectiveRoot = unpackedRoot`）与 `widget.session.projectRoot = effectiveRoot`，将整个收纳/恢复/回滚置于同一 `try/finally`；入口捕获 `final profController = widget.session.professional;` 并在 `await suspendRenderQueuePersistence()` **之前**置 `queuePersistSuspended = true`，失败回滚恢复持久化后补触发一次 `unawaited(profController.persistRenderQueue())`。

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
   - 桌面宿主注入 `adoptUnpackedArchive: adoptNativeUnpackedArchiveDirectory`，在「载入到当前工作台」（`cross_device_project_handoff_panel.dart:985`）点击时先抑制并排空全部在途渲染队列写盘（含 `persistRenderQueue` 与 `migrateRenderQueueToSavedProject`），再将白名单资源事务化收纳进 `<root>/projects/<draftId>`（兼容尚不存在的新草稿目录），保持 `session.projectRoot == previousRoot`。
2. **三向活跃根目录防误删守卫**：
   - 面板层 `StreamingArchivePanel._run({required bool unpack})`（`:225`）与宿主层 `NativeWorkbenchArchivePort.unpack(...)` 共同拦截 `dest == root || root.startsWith(destPrefix) || dest.startsWith(rootPrefix)`（正确处理 `/`、`C:\` 与混合分隔符），报 `ARCHIVE_DESTINATION_IN_USE` 且绝不触发 `deleteSync(recursive: true)`。

### 2.2 明确不做的事（边界）
- 不修改 `WorkbenchArchivePort` 抽象接口签名；
- 不修改任何现有测试文件（含 `native_workbench_archive_port_x4_20261225_test.dart`、`cross_device_unpacked_apply_x5_20261225_test.dart`、`group_b_d7_render_queue_project_switch_20261229_test.dart`）；
- `packages/studio_editor_ui/lib/` 保持零 `dart:io`；
- 不触碰 `AUTO_CLOSE_NOT_INVENTED`、`permanentHonestyLocks`、`SPEED_NEST_RUNTIME_CLOSED` 与 UI 布局。

## 3. 具体设计

### 3.1 `packages/studio_editor_ui`（纯 Dart，零 `dart:io`）
1. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（仅增量 ~35 行）：
   - 新增私有字段 `bool _renderQueuePersistSuspended = false;`、`bool _renderQueuePersistDirtyWhileSuspended = false;` 与 `final Set<Future<void>> _inFlightRenderQueueDiskOps = <Future<void>>{};`。
   - 新增方法：
     ```dart
     Future<void> suspendRenderQueuePersistence() async {
       _renderQueuePersistSuspended = true;
       _renderQueuePersistDirtyWhileSuspended = false;
       while (_inFlightRenderQueueDiskOps.isNotEmpty) {
         final batch = List<Future<void>>.of(_inFlightRenderQueueDiskOps);
         await Future.wait(
           batch.map((f) => f.catchError((Object _) {})),
         );
       }
     }

     bool resumeRenderQueuePersistence() {
       final hadSuppressed = _renderQueuePersistDirtyWhileSuspended;
       _renderQueuePersistSuspended = false;
       _renderQueuePersistDirtyWhileSuspended = false;
       return hadSuppressed;
     }
     ```
   - `_onRenderQueueChanged`（`:1022`）改为：若 `_restoringRenderQueue` 直接 `return`；若 `_renderQueuePersistSuspended` 则置 `_renderQueuePersistDirtyWhileSuspended = true` 并 `return`。
   - `persistRenderQueue`（`:1152`）入口增加 `if (_renderQueuePersistSuspended) { _renderQueuePersistDirtyWhileSuspended = true; return; }`，将 `port.writeQueueJson(...)` 包装为 `op` 加入 `_inFlightRenderQueueDiskOps` 并在 `finally` 移除。
   - `migrateRenderQueueToSavedProject`（`:1293-1310`）入口增加 `if (_renderQueuePersistSuspended) return false;`，并将其 `port.migrateUnsavedToProject(...)` 异步操作同样加入 `_inFlightRenderQueueDiskOps` 并在 `finally` 移除，彻底堵死自动保存绕过暂停守卫写盘。
2. `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart`：
   - 定义 `UnpackedArchiveAdoptTransaction` 与 `UnpackedArchiveAdopter`，`CrossDeviceProjectHandoffPanel` 新增可选参数 `this.adoptUnpackedArchive`。
   - `_CrossDeviceProjectHandoffPanelState` 新增 `bool _applyingUnpacked = false;`；`_applyingUnpacked == true` 时同时禁用 `applyUnpackedButtonKey` 与 `dismissUnpackedButtonKey`。
   - `_applyPendingUnpacked()` 改为 `Future<void> _applyPendingUnpacked() async`：
     - 若 `_applyingUnpacked` 为真直接 `return`（防重入早退）。
     - `final pending = _pendingUnpackedOutcome; final projectJson = pending?.projectJson; if (pending == null || projectJson == null) return;`
     - 捕获 `final profController = widget.session.professional;`、`startDraftId = widget.session.boundDraftId`、`startGeneration = widget.session.projectGeneration`、`previousRoot = widget.session.projectRoot`、`previousRootTrimmed = previousRoot?.trim()`、`unpackedRoot = pending.outputPath?.trim()`、`previousBlockMigration = profController.isUnsavedQueueMigrationBlocked`。
     - 定义 `final shouldAdopt = widget.adoptUnpackedArchive != null && previousRootTrimmed != null && previousRootTrimmed.isNotEmpty && unpackedRoot != null && unpackedRoot.isNotEmpty && unpackedRoot != previousRootTrimmed;`
     - `UnpackedArchiveAdoptTransaction? tx; String? effectiveRoot = unpackedRoot; var adoptedIntoDraftRoot = false; var queuePersistSuspended = false; var flushPersistAfterResume = false;`
     - 整个流程置于单个 `try { ... } finally { ... }` 中：
       - 若 `shouldAdopt`：
         1. `setState(() { _applyingUnpacked = true; _applyUnpackedError = null; });`
         2. 定义局部辅助 `bool isStale() => !mounted || widget.session.boundDraftId != startDraftId || widget.session.projectGeneration != startGeneration || widget.session.projectRoot?.trim() != previousRootTrimmed || !identical(_pendingUnpackedOutcome, pending);`；先置 `queuePersistSuspended = true;`，再 `await profController.suspendRenderQueuePersistence();`；排空返回后立即 `if (isStale()) return;`（避免已切草稿还白跑一次收纳与回滚）；
         3. `try { tx = await widget.adoptUnpackedArchive!(unpackedDirectory: unpackedRoot, targetProjectRoot: previousRootTrimmed); } catch (e) { flushPersistAfterResume = true; if (mounted) setState(() { _lastAppliedSummary = null; _applyUnpackedError = '解包素材收纳到当前工程目录失败，已保留当前工作台状态：$e'; }); return; }`
         4. `await` 返回后立即校验 `if (isStale()) { await tx.rollback(); return; }`（已切草稿/卸载时不置 `flushPersistAfterResume`，绝不覆写新草稿 `render_queue.json`）；
         5. `effectiveRoot = tx.projectRoot.trim().isNotEmpty ? tx.projectRoot.trim() : previousRootTrimmed; adoptedIntoDraftRoot = true;`
       - 若 `!shouldAdopt`：`effectiveRoot = unpackedRoot;`（保持全部未注入回调的既有单测行为 100% 不变）。
       - 计算 `final willChangeRoot = effectiveRoot != null && effectiveRoot.isNotEmpty && effectiveRoot != previousRoot;` 与 `final shouldResetRenderQueue = willChangeRoot || adoptedIntoDraftRoot;`。
       - 若 `shouldResetRenderQueue`，调用 `profController.setUnsavedQueueMigrationBlocked(true);`；若 `effectiveRoot != null && effectiveRoot.isNotEmpty`，置 `widget.session.projectRoot = effectiveRoot;`。
       - 调用 `final restored = widget.session.restoreProjectJson(projectJson, previousProjectRoot: previousRoot);`：
         - 若 `!restored`：回滚 `widget.session.projectRoot = previousRoot;`；若 `shouldResetRenderQueue` 恢复 `profController.setUnsavedQueueMigrationBlocked(previousBlockMigration);`；若 `tx != null` 执行 `await tx.rollback(); flushPersistAfterResume = true;`；若 `mounted` 展示 fail-closed 错误并返回。
         - 若 `restored`：若 `tx != null` 执行 `await tx.commit();`；若 `shouldResetRenderQueue`，**先**调用 `profController.resetRenderQueueForProjectSwitch();`（此时持久化仍处于抑制状态），再恢复持久化（`if (queuePersistSuspended) { profController.resumeRenderQueuePersistence(); queuePersistSuspended = false; }`）并 `unawaited(profController.restoreRenderQueue(draftId: widget.session.boundDraftId, projectRoot: effectiveRoot, savedProjectOnly: true));`；若 `mounted` 更新 `_pendingUnpackedOutcome = null` 与 `_lastAppliedSummary`。
       - `finally`：
         ```dart
         if (queuePersistSuspended) {
           final hadSuppressed = profController.resumeRenderQueuePersistence();
           final stillSameDraft = mounted &&
               widget.session.boundDraftId == startDraftId &&
               widget.session.projectGeneration == startGeneration &&
               widget.session.projectRoot?.trim() == previousRootTrimmed;
           if (flushPersistAfterResume && hadSuppressed && stillSameDraft) {
             unawaited(
               profController.persistRenderQueue(
                 draftId: startDraftId,
                 projectRoot: previousRootTrimmed,
               ),
             );
           }
         }
         if (mounted && _applyingUnpacked) {
           setState(() => _applyingUnpacked = false);
         }
         ```
3. `packages/studio_editor_ui/lib/shell_panel_host.dart`（含 `:623` 与 `:638` 两处 `CrossDeviceProjectHandoffPanel` 构造）与 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`：
   - 全链路透传可选参数 `adoptUnpackedArchive`。
4. `packages/studio_editor_ui/lib/streaming_archive_panel.dart`：
   - 新增纯 Dart 三向冲突判断 `bool isArchiveDestinationConflictingWithProjectRoot(String destinationDirectory, String? activeProjectRoot)`：统一 `\` → `/`、保留 `/` 或 Windows 盘符根、按段消解 `.` 与 `..`、使用 `endsWith('/') ? p : '$p/'` 判定 `dest == root || root.startsWith(destPrefix) || dest.startsWith(rootPrefix)`（Windows 盘符路径整条大小写不敏感）。
   - 在 `StreamingArchivePanel._run({required bool unpack})`（`:225`）的 `if (unpack)` 分支前置拦截并报 `ARCHIVE_DESTINATION_IN_USE`。

### 3.2 `apps/studio_demo`（桌面宿主权威规范化与事务收纳）
1. `apps/studio_demo/lib/native_workbench_archive_port.dart`：
   - 新增 `canonicalizeArchiveFilesystemPath(String rawPath)`（绝对路径 + `\` → `/` + `.`/`..` 折叠；对未存在路径向上定位最近已存在祖先调用 `resolveSymbolicLinksSync()`，再统一 `\` → `/` 并拼接未存在后缀段；`Platform.isWindows` 时整条路径 `.toLowerCase()`）与 `isNativeArchiveDestinationInUse`（`endsWith('/') ? p : '$p/'` 三向判定）。
   - `NativeWorkbenchArchivePort` 新增 `this.activeProjectRootProvider`；`unpack(...)` 将 `isNativeArchiveDestinationInUse` 放入 `try` 内（兜底悬空符号链接 `FileSystemException`），命中返回 `ARCHIVE_DESTINATION_IN_USE`。
   - 新增 `adoptNativeUnpackedArchiveDirectory`（及 `NativeWorkbenchArchivePort.adoptUnpackedDirectory` 转发）：
     1. 拒绝空白路径、源根符号链接、源不存在、目标根符号链接；规范化比对相等返回空操作、目标在源内抛 `ARCHIVE_ADOPT_INVALID_TARGET`。
     2. 白名单扫描 `unpackedDirectory`（`followLinks: false`）：仅收纳 `originals/`、`proxies/`、`captions/`、`fonts/`、`assets/` 下普通文件及可选顶层 `render_queue.json`（跳过 `manifest.json`/`checksums.json`/`project.json` 及 `recovery/` 等非白名单目录），拒收任何符号链接与 `..` 逃逸。
     3. 递归创建缺失父目录与 `targetProjectRoot`（记录 `createdDirPaths` 供 `rollback()` 逆序清理），并对 `targetProjectRoot` 到每个目标文件的全部中间目录与叶路径段逐段调用 `FileSystemEntity.isLinkSync` 拒绝符号链接逃逸。
     4. 暂存拷贝（`.adopt_stage_<pid>_<micros>`）→ 备份已有文件与孤立旧 `render_queue.json`（`.adopt_backup_<pid>_<micros>`）→ 原子 `rename` 换入；任意异常立即 `rollback()` 并重抛。
     5. `commit()` 删除备份与暂存目录；`rollback()` 不跟随符号链接删除新增文件、逆序清理新建空目录、从备份目录原子移回旧素材与旧 `render_queue.json` 并清理临时目录。
2. `apps/studio_demo/lib/main.dart`：
   - 保留 `archivePort: NativeWorkbenchArchivePort(` 写法（兼容 X4 静态断言），接入 `activeProjectRootProvider: () => boundSession?.projectRoot` 并传入 `adoptUnpackedArchive: adoptNativeUnpackedArchiveDirectory`。

## 4. 跨端 / 音频 / 字幕导出 / 美术设计影响核查

- **跨端**：`studio_editor_ui` 零 `dart:io`；全新未建草稿目录、`/`、`C:\`、混合分隔符、中间目录符号链接与悬空符号链接全覆盖；白名单收纳防覆盖 `recovery/`。
- **音频**：音视频素材事务化收纳进 `<root>/projects/<draftId>`，导出并发写盘与自动保存迁移均受统一排空集合保护。
- **字幕导出**：`captions/`、`fonts/`、`assets/` 事务化收纳，D7 `render_queue.json` 完整隔离且失败逐字节还原。
- **美术设计**：不改面板视觉布局，异步收纳中同步禁用「载入到当前工作台」与「忽略」按钮。

## 5. 测试计划（仅新增测试文件，不改现有测试）

1. 新增 `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`：
   - T1（正常收纳 + 多次并发写盘排空 + `migrateRenderQueueToSavedProject` 拦截）：验证多次并发慢写盘（写入 A 慢于 B）全部在 `adoptUnpackedArchive` 前排空、期间 `migrateRenderQueueToSavedProject` 返回 `false` 且不写盘、导出进度触发队列更新不污染新工程、`commit()` 后队列干净恢复；
   - T2（收纳失败 fail-closed + 回滚后恢复写盘）：`adoptUnpackedArchive` 抛错时保留原 `projectRoot`、片段与队列，且恢复持久化并补刷写盘；
   - T3（`projectJson` 损坏回滚）：`restoreProjectJson == false` 时调用 `tx.rollback()` 并恢复 `projectRoot` 与 `isUnsavedQueueMigrationBlocked`；
   - T4（异步切工程竞态守卫）：挂起期间应用与忽略按钮均禁用；切换草稿/`projectGeneration` 变更后自动 `tx.rollback()` 且不覆盖新草稿；另测切换到草稿 B 且 B 的 `restoreRenderQueue` 尚未读完时，B 原有 `render_queue.json` 保持原样不被空队列覆写；
   - T5（未注入兼容 + 三向目录冲突拦截）：覆盖未注入兼容行为，及等于、父目录、子目录（`.../originals`）、`..` 绕过、`/`、`C:\` 与混合分隔符前置拦截 `ARCHIVE_DESTINATION_IN_USE` 且 `port.unpack` 调用 0 次。
2. 新增 `apps/studio_demo/test/native_workbench_archive_adopt_20261230_test.dart`：
   - T1（全新草稿尚不存在目标目录 + 端到端重启恢复 + 全新草稿回滚清理）；
   - T2（防二次解包数据丢失）；
   - T3（D7 `render_queue.json` 隔离 + 失败逐字节还原 + 白名单忽略 `recovery/`）；
   - T4（安全边界 + 权威冲突守卫：源根/内部/目标中间目录/悬空符号链接、`/` 与混合分隔符、`activeProjectRootProvider` 拦截及 `main.dart` 静态接线断言）。

回归必跑（全部原样不改）：
- `packages/studio_editor_ui/test/cross_device_unpacked_apply_x5_20261225_test.dart`
- `packages/studio_editor_ui/test/group_b_d7_render_queue_project_switch_20261229_test.dart`
- `packages/studio_editor_ui/test/cross_device_shell_handoff_wiring_x3_20261225_test.dart`
- `packages/studio_editor_ui/test/streaming_archive_panel_x12_20261225_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`（带 `LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）
- `apps/studio_demo/test/native_workbench_archive_port_x4_20261225_test.dart`
- `flutter analyze` 0 问题。
