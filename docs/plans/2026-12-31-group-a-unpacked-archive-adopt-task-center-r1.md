# 组 A #4：解包归档收纳至当前工程根目录接入后台任务中心与 `archive:write` 互斥规划（R1）

- **日期**：2026-12-31（Asia/Shanghai，UTC+8），基于远端 `b55a25d3`（`feat/studio-foundation-20261125`）
- **分支**：`feat/studio-foundation-20261125`（不合入 `main`）
- **状态**：R1，待审核。啾啾负责规划，须经字幕导出、音频、跨端、美术设计 4/4 全部同意后才能编码和执行测试。
- **所属模块**：组 A 第 4 项（后台任务中心覆盖所有长耗时任务），关联组 A 第 3 项（跨端工程归档解包与工程根目录收纳）。
- **依据**：以下为基于 `b55a25d3` 的源码静态核对结论，尚未编码，尚未运行复现测试。

## 1. 现状与问题

1. **解包归档收纳未接入后台任务中心（不可见、不可取消、无资源槽互斥）**：
   - `packages/studio_editor_ui/lib/streaming_archive_panel.dart:392-458` 已将流式归档的 `pack` 与 `unpack` 均接入 `session.professional.backgroundCoordinator.runScheduled`，使用 `BackgroundTaskKind.projectArchive`（`userInitiated: true`、获取 `TaskResourceSlot.diskIo`）与 `writeLocks: const {'archive:write'}`。
   - 但在 `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart:218-360`，用户点击「应用解包工程」（`applyUnpackedButtonKey`）触发 `_applyPendingUnpacked()` 时，当 `shouldAdopt == true`，会直接调用 `widget.adoptUnpackedArchive!(unpackedDirectory: unpackedRoot, targetProjectRoot: previousRootTrimmed)` 执行目录级文件复制/暂存收纳，全程绕过 `backgroundCoordinator`：
     - 后台任务中心（`BackgroundTaskCenterPanel`）完全不可见、无进度上报、无法在任务中心取消；
     - 未申请 `TaskResourceSlot.diskIo` 与 `writeLocks: const {'archive:write'}`，可与正在进行的流式归档 `pack`/`unpack`、用户导出渲染（`exportRender`）、批量素材收纳或代理转码并发读写同一工程根目录磁盘；
     - 面板 `dispose()`、点击「忽略」（`_dismissPendingUnpacked`）或 `session` 实例切换时，不会取消对应的后台任务记录。
2. **渲染队列持久化挂起时机过早（排队期间会阻塞无关导出任务的队列保存）**：
   - 若简单将 `runScheduled` 放在 `suspendRenderQueuePersistence()` 之后，当收纳任务在调度器中排队（例如正在等待前台导出或归档完成）时，当前正在执行的导出任务写入渲染队列会被提前静默抑制。
   - `suspendRenderQueuePersistence()` 必须延后到 `runScheduled` **真正获准进入 `running`** 且在调用 `adoptUnpackedArchive` 前执行。
3. **不可将 `restoreProjectJson` 放入 `runScheduled` 回调内部**：
   - 静态核对 `packages/studio_editor_ui/lib/workbench_session.dart:6274-6281` 确认：`restoreProjectJson(..., undoable: false)` 成功后会调用 `_cancelOldProjectTasksAndAdvanceGeneration(boundDraftId)`，递增 `projectGeneration` 并取消旧代次任务。
   - 因此 `runScheduled` 只能包裹异步磁盘暂存阶段（`adoptUnpackedArchive`），返回 `UnpackedArchiveAdoptTransaction` 并让调度器完成本任务、释放 `archive:write` 与 `diskIo` 后，再在调度回调之外同步执行 `restoreProjectJson` 与 `tx.commit()` / `tx.rollback()`，避免任务自杀变成 `canceled`。

## 2. 设计目标与约束

1. **最小改动面与零 `dart:io`**：
   - 产品代码仅改 `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart` 1 个文件，保持纯 Flutter / Web 安全；
   - 不修改 `studio_media_cache` 调度器/协调器代码，不修改 `UnpackedArchiveAdopter`、`UnpackedArchiveAdoptTransaction` 与 `CrossDeviceProjectHandoffPanel` 构造函数签名，不修改既有按钮 Key 与无障碍结构。
2. **保持 `shouldAdopt == false` 既有快路径与既有测试 100% 兼容**：
   - 当未注入 `adoptUnpackedArchive`、当前无有效 `projectRoot`、或 `unpackedRoot == previousRootTrimmed` 时，不产生磁盘复制，保持既有同步 `restoreProjectJson` 路径，零回归影响 `cross_device_unpacked_apply_x5_20261225_test.dart`。
3. **诚实边界**：
   - 仅通过可注入 `UnpackedArchiveAdopter` 与真实 `BackgroundTaskCoordinator` / `BackgroundMediaJobScheduler` 的 Flutter 单元/组件测试验证，不宣称真机文件系统或六端可视化验收。

## 3. 详细方案（`cross_device_project_handoff_panel.dart`）

### 3.1 活动任务追踪与安全取消辅助

在 `_CrossDeviceProjectHandoffPanelState` 新增：
- `String? _activeAdoptJobId;`
- 辅助方法 `_cancelActiveAdoptJobFor(DesktopWorkbenchSession session)`：
  ```dart
  void _cancelActiveAdoptJobFor(DesktopWorkbenchSession session) {
    final jobId = _activeAdoptJobId;
    if (jobId == null) return;
    _activeAdoptJobId = null;
    final status = session.backgroundScheduler.job(jobId)?.status;
    if (status != null && status.isActive) {
      session.professional.backgroundCoordinator.cancel(jobId);
    }
  }
  ```
- 仅在 `status != null && status.isActive`（`queued` / `running` / `paused`）时调用 `cancel(jobId)`，避免对已终态任务抛出 `jobAlreadyTerminal`。
- 在以下 3 处调用安全取消：
  1. `dispose()`：调用 `_cancelActiveAdoptJobFor(widget.session)` 后再 `super.dispose()`；
  2. `didUpdateWidget(oldWidget)`：当 `oldWidget.session != widget.session` 时调用 `_cancelActiveAdoptJobFor(oldWidget.session)`；
  3. `_dismissPendingUnpacked()`：先调用 `_cancelActiveAdoptJobFor(widget.session)`，再清空 `_pendingUnpackedOutcome` 与 `_applyUnpackedError`。

### 3.2 `_applyPendingUnpacked` 接入 `backgroundCoordinator.runScheduled`

当 `shouldAdopt == true` 时：
1. **入队前**：
   - `setState(() { _applyingUnpacked = true; _applyUnpackedError = null; });`
   - 声明局部守卫：
     - `String? adoptJobId;`
     - `Future<UnpackedArchiveAdoptTransaction>? inFlightAdoptFuture;`
     - `var rolledBack = false;`
     - `Future<void> rollbackOnce(UnpackedArchiveAdoptTransaction target) async { if (rolledBack) return; rolledBack = true; await target.rollback(); }`
     - `bool isCanceledOrStale() => isStale() || isBackgroundJobCanceledOrStale(widget.session, adoptJobId, startDraftId: startDraftId, startGeneration: startGeneration);`
     - `void cancelIfActive() { final id = adoptJobId; if (id == null) return; if (widget.session.backgroundScheduler.job(id)?.status.isActive == true) { widget.session.professional.backgroundCoordinator.cancel(id); } }`
   - 使用 `final nowUtc = widget.session.backgroundSchedulerClock().toUtc();` 构造 `BackgroundMediaJobRequest`：
     - `fingerprint: 'archive:adopt:${nowUtc.microsecondsSinceEpoch}'`
     - `priority: MediaJobPriority.playheadDirtyPrerender`
     - `kind: BackgroundTaskKind.projectArchive`
     - `userInitiated: true`（权重 105：高于自动 `sourceProbe` 100，低于用户导出 110）
     - `writeLocks: const {'archive:write'}`（与 `StreamingArchivePanel` 的 `pack` / `unpack` 互斥）
     - `estimatedBytes: 1024 * 1024`
     - `createdAt: nowUtc`
     - `metadata: const {'operation': 'adopt_unpacked_archive', 'titleZh': '收纳解包归档到工程目录'}`
   - 传入 `supportsCooperativePause: true, retryOnFailure: false` 与 `onJobEnqueued: (id) { adoptJobId = id; _activeAdoptJobId = id; }`。
2. **`execute(context)` 内部（获准进入 `running` 后）**：
   - 同步 `adoptJobId = context.job.jobId; _activeAdoptJobId = adoptJobId;`。
   - **避免重入重复调用 `adoptUnpackedArchive`**：
     - 仅在 `inFlightAdoptFuture == null` 时：
       1. 检查 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`；若为真则 `cancelIfActive()` 并抛出 `ScheduledTaskCanceledException(context.job.jobId, 'ARCHIVE_ADOPT_CANCELLED')`。
       2. 挂起渲染队列持久化（仅挂起一次）：
          ```dart
          if (!queuePersistSuspended) {
            queuePersistSuspended = true;
            await profController.suspendRenderQueuePersistence();
          }
          ```
       3. `await` 回来后再次检查 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`；若为真则 `flushPersistAfterResume = true; cancelIfActive(); throw ScheduledTaskCanceledException(...)`。
       4. 上报不定进度：`context.reportIndeterminateProgress(stage: 'adopting_unpacked_archive');`
       5. 启动并缓存：`inFlightAdoptFuture = widget.adoptUnpackedArchive!(unpackedDirectory: unpackedRoot, targetProjectRoot: previousRootTrimmed);`
     - 若因导出抢占（`STOPPED`）或播放节流暂停（`PAUSED_BY_THROTTLE`）随后被恢复再次进入 `execute`，因 `inFlightAdoptFuture != null`，直接复用并等待同一个 `Future`，绝不二次调用 `adoptUnpackedArchive`。
   - 等待 `final adoptedTx = await inFlightAdoptFuture!;`：
     - 若 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`：
       - 执行 `await rollbackOnce(adoptedTx);`
       - 置 `flushPersistAfterResume = true;`
       - 调用 `cancelIfActive();`
       - 抛出 `ScheduledTaskCanceledException(context.job.jobId, 'ARCHIVE_ADOPT_CANCELLED')`。
     - 否则返回 `adoptedTx`（调度器标记本任务为 `completed`，释放 `archive:write` 与 `diskIo`）。
3. **异常与取消收尾（`on ScheduledTaskCanceledException` 与 `catch (e)`）**：
   - `on ScheduledTaskCanceledException`：
     - 若 `inFlightAdoptFuture != null`（例如任务运行中在任务中心点击取消导致 `runScheduled` 先于 `inFlightAdoptFuture` 抛错）：必须先 `try { final orphanTx = await inFlightAdoptFuture; await rollbackOnce(orphanTx); } catch (_) {}`，确保孤儿暂存事务必然回滚且在磁盘操作结束后才恢复渲染队列持久化与按钮可用态；
     - 置 `flushPersistAfterResume = true;`
     - 若 `mounted && !isStale()`（同草稿下由用户从任务中心取消）：保留 `_pendingUnpackedOutcome` 供用户重试或忽略，并设置 `_lastAppliedSummary = null; _applyUnpackedError = '已取消解包归档收纳，已保留当前工作台状态。';`；
     - 返回。
   - `catch (e)`：
     - 置 `flushPersistAfterResume = true;`
     - 保持既有报错文案：`'解包素材收纳到当前工程目录失败，已保留当前工作台状态：$e'`，保留 `_pendingUnpackedOutcome`，返回。
4. **调度完成后（既有提交/回滚逻辑不变）**：
   - 再次校验 `if (isStale()) { await rollbackOnce(tx); flushPersistAfterResume = true; return; }`。
   - 执行 `restoreProjectJson(projectJson, previousProjectRoot: previousRoot)`：
     - 若返回 `false`：恢复 `projectRoot` 与 `isUnsavedQueueMigrationBlocked`，调用 `await rollbackOnce(tx);`，置 `flushPersistAfterResume = true;`，展示既有 fail-closed 报错；
     - 若返回 `true`：执行 `await tx.commit()`、`resetRenderQueueForProjectSwitch()`、恢复并重读新工程根目录渲染队列。
5. **`finally` 块**：
   - 若 `_activeAdoptJobId == adoptJobId`，清零 `_activeAdoptJobId = null`；
   - 保留既有 `queuePersistSuspended` 恢复与 `flushPersistAfterResume` 条件补写逻辑，以及 `_applyingUnpacked = false` 复位。

## 4. 验收测试计划

新增定向测试文件 `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_task_center_20261231_test.dart`（零 `dart:io`，使用可控 `Completer` 模拟 `UnpackedArchiveAdopter`）：
- **T1（入队可见与正常完成）**：点击应用解包工程时，`backgroundScheduler` 出现 `BackgroundTaskKind.projectArchive`（`userInitiated: true`、`titleZh: '收纳解包归档到工程目录'`、`writeLocks` 含 `archive:write`）的任务；完成后状态变为 `completed`，工程正确恢复且 `tx.commit()` 调用 1 次。
- **T2（与 `archive:write` 互斥及排队期间不提前挂起渲染队列持久化）**：当已有占用 `archive:write` 写锁的任务运行中时，点击应用解包工程进入 `queued`；排队期间 `adoptUnpackedArchive` 未被调用，且 `profController.suspendRenderQueuePersistence` 未提前抑制渲染队列持久化；前序任务完成后收纳任务自动启动并完成。
- **T3（排队中从任务中心取消）**：任务处于 `queued` 时通过 `backgroundCoordinator.cancel(jobId)` 取消，`adoptUnpackedArchive` 始终 0 次调用，保留待应用卡片，展示取消提示且按钮恢复可再次点击重试。
- **T4（运行中从任务中心取消触发孤儿事务回滚）**：`adoptUnpackedArchive` 挂起中从任务中心取消，随后 `Completer` 完成返回事务；断言 `tx.rollback()` 被调用且仅调用 1 次、`tx.commit()` 0 次、`restoreProjectJson` 未覆盖当前工程，且渲染队列持久化正常恢复。
- **T5（运行中切草稿 / 忽略 / 面板 `dispose` 安全取消与防污染）**：运行中切换草稿或销毁面板时，调度器任务被安全取消（不抛 `jobAlreadyTerminal`），孤儿事务必然 `rollback()`，新草稿数据与 `projectRoot` 零污染。
- **T6（协作暂停/恢复不二次调用 `adoptUnpackedArchive`）**：在 `adoptUnpackedArchive` 运行期间触发播放节流暂停并恢复，断言 `adoptUnpackedArchive` 总调用次数恒为 1，最终正常完成。

回归清单：
- `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`
- `packages/studio_editor_ui/test/cross_device_unpacked_apply_x5_20261225_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`
- `flutter analyze packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_task_center_20261231_test.dart`
