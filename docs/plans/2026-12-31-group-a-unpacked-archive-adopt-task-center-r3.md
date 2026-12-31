# 组 A #4：解包归档收纳至当前工程根目录接入后台任务中心与 `archive:write` 互斥规划（R3）

- **日期**：2026-12-31（Asia/Shanghai，UTC+8），基于远端 `86c20b86`（`feat/studio-foundation-20261125`）
- **分支**：`feat/studio-foundation-20261125`（不合入 `main`）
- **状态**：R3，待复审。啾啾负责规划，须经字幕导出、音频、跨端、美术设计 4/4 全部同意后才能编码和执行测试。
- **所属模块**：组 A 第 4 项（后台任务中心覆盖所有长耗时任务），关联组 A 第 3 项（跨端工程归档解包与工程根目录收纳）。
- **依据**：以下为基于 `86c20b86` 的源码静态核对结论与 R2 跨端复核意见修订，尚未编码，尚未运行复现测试。
- **R2 → R3 修订对照**：
  1. **消除 `await suspendRenderQueuePersistence()` 窗口内的暂停/抢占重入竞态**（响应跨端 R2 必改 1）：在 `execute(context)` 内任何 `await` 之前，同步把「`suspendRenderQueuePersistence()` + 取消/过期再检 + 启动 `adoptUnpackedArchive`」整体赋值为同一个共享 `Future<UnpackedArchiveAdoptTransaction?>`（`inFlightAdoptFuture ??= () async { ... }()`），保证重入的 `execute` 必然等待同一挂起阶段结束且 `adoptUnpackedArchive` 严格只调用 1 次；T6 同步覆盖 `suspendRenderQueuePersistence()` 挂起窗口内暂停/抢占恢复。
  2. **`rollbackOnce` 缓存共享回滚 `Future`**（响应跨端 R2 非阻塞 3）：改为 `rollbackFuture ??= target.rollback()`，确保并发取消/外层异常收尾均等待回滚彻底完成后才进入 `finally` 恢复渲染队列持久化。
  3. **修正 `supportsCooperativePause: false` 说明**（响应跨端 R2 非阻塞 2）：删除「避免主动暂停提前释放 `archive:write`」的不准确表述，如实说明 `_rebalance()` 在任务离开 `running` 时均会重置 `_resourcePool` 释锁，设 `supportsCooperativePause: false` 仅表明 `UnpackedArchiveAdopter` 无协作暂停钩子。
  4. **补齐零收纳快路径验证与回归清单诚实标注**（响应跨端 R2 非阻塞 1）：在新建测试中补 T7 直接验证 `shouldAdopt == false` 零收纳快路径不入队且同步恢复，回归清单如实保留既有编译/超时说明。

## 1. 现状与问题

1. **解包归档收纳未接入后台任务中心（不可见、不可取消、无资源槽准入互斥）**：
   - `packages/studio_editor_ui/lib/streaming_archive_panel.dart:332,392-458` 已在调用 `ensureBackgroundSchedulerReady()` 后将流式归档 `pack` / `unpack` 接入 `session.professional.backgroundCoordinator.runScheduled`，使用 `BackgroundTaskKind.projectArchive`（`userInitiated: true`、`TaskResourceSlot.diskIo`）与 `writeLocks: const {'archive:write'}`。
   - 但在 `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart:218-360`，点击「载入到当前工作台」（`applyUnpackedButtonKey`）触发 `_applyPendingUnpacked()` 且 `shouldAdopt == true` 时，直接调用 `widget.adoptUnpackedArchive!(unpackedDirectory: unpackedRoot, targetProjectRoot: previousRootTrimmed)`，绕过 `backgroundCoordinator`。
2. **渲染队列持久化挂起时机过早**：
   - 若在入队前挂起，任务处于 `queued` 排队期间会提前抑制其他导出任务写渲染队列；因此挂起必须延后至 `execute(context)` 首次进入 `running` 后执行，并且与 `adoptUnpackedArchive` 共同纳入单一共享 `Future`，防止挂起 `await` 期间被暂停/抢占后重入导致与在途 `render_queue.json` 写盘并发或二次收纳。
3. **不可将 `restoreProjectJson` 放入 `runScheduled` 回调内**：
   - `packages/studio_editor_ui/lib/workbench_session.dart:6274-6281`：`restoreProjectJson(..., undoable: false)` 成功后会调用 `_cancelOldProjectTasksAndAdvanceGeneration(boundDraftId)` 递增 `projectGeneration` 并取消旧代次任务。因此 `runScheduled` 仅包裹异步挂起+磁盘暂存阶段，正常返回事务后再在回调外执行 `restoreProjectJson` 与 `tx.commit()` / `tx.rollback()`。

## 2. 设计目标、约束与互斥边界

1. **最小改动面与零 `dart:io`**：
   - 产品代码仅改 `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart` 1 个文件，纯 Flutter / Web 安全；
   - 不修改 `studio_media_cache` 调度器/协调器，不修改 `UnpackedArchiveAdopter`、`UnpackedArchiveAdoptTransaction`、`CrossDeviceProjectHandoffPanel` 构造函数签名，不修改既有按钮 Key 与禁用态交互。
2. **保持 `shouldAdopt == false` 既有快路径与既有测试 100% 兼容**：
   - 未注入 `adoptUnpackedArchive`、当前无有效 `projectRoot` 或 `unpackedRoot == previousRootTrimmed` 时维持同步快路径，不入队后台任务；
   - `shouldAdopt == true` 时在入队前调用 `widget.session.ensureBackgroundSchedulerReady()`，保证未手动初始化调度器的既有收纳测试（如 `group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`）直接正常推进。
3. **`archive:write` 互斥边界与残余窗口策略（诚实声明）**：
   - **调度器锁覆盖范围**：因 `BackgroundMediaJobScheduler._rebalance()` 每次先执行 `_resourcePool.reset()` 并仅对本轮 `running` 任务加锁，且 `UnpackedArchiveAdopter` 无取消/暂停令牌，本方案明确 `writeLocks: const {'archive:write'}` 覆盖 **入队准入互斥**（与正在 `running` 的 `StreamingArchivePanel` `pack`/`unpack` 互斥排队）以及 **正常 `running` 执行期互斥**（阻止新的 `pack`/`unpack` 在收纳主复制阶段同时启动）。
   - **残余窗口与防护**：
     - 设 `supportsCooperativePause: false` 仅诚实表明 `UnpackedArchiveAdopter` 不支持协作暂停（`_rebalance()` 在任务离开 `running` 时仍会释锁）。
     - **取消 / 暂停 / 导出抢占窗口**：任务离开 `running` 后 `archive:write` 即释放，但（a）将「挂起 + 收纳」整体同步赋值为单一 `inFlightAdoptFuture`，保证重入 `execute` 不会跳过挂起或二次调用 `adoptUnpackedArchive`；（b）取消路径必须先 `await inFlightAdoptFuture` 并在非空时 `await rollbackOnce(orphanTx)`（共享同一回滚 `Future`），随后才进入 `finally` 解除 `_applyingUnpacked` 按钮锁与恢复渲染队列持久化。
     - **提交/回滚短窗口**：`runScheduled` 返回 `tx` 后至同步 `restoreProjectJson` + `tx.commit()`/`tx.rollback()` 结束期间，`archive:write` 已释放，但 `_applyingUnpacked` 仍保持 `true` 阻止同面板重入，且该阶段窗口极短。
4. **验证边界**：
   - 仅通过可注入 `UnpackedArchiveAdopter` 与真实 `BackgroundTaskCoordinator` / `BackgroundMediaJobScheduler` 的 Flutter 测试验证，不宣称真机文件系统或六端可视化验收。

## 3. 详细方案（`cross_device_project_handoff_panel.dart`）

### 3.1 活动任务追踪、序号与安全取消辅助

在 `_CrossDeviceProjectHandoffPanelState` 新增：
- `String? _activeAdoptJobId;`
- `int _adoptSequence = 0;`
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
- 调用时机：
  1. `dispose()`：先调用 `_cancelActiveAdoptJobFor(widget.session)`，再 `super.dispose()`；
  2. `didUpdateWidget(oldWidget)`：当 `oldWidget.session != widget.session` 时，调用 `_cancelActiveAdoptJobFor(oldWidget.session)`；
  3. `_dismissPendingUnpacked()`：防御性先调用 `_cancelActiveAdoptJobFor(widget.session)`，再清空 `_pendingUnpackedOutcome` 与 `_applyUnpackedError`（UI 上 `_applyingUnpacked == true` 时「暂不载入」按钮为禁用态）。

### 3.2 `_applyPendingUnpacked` 接入 `backgroundCoordinator.runScheduled`

当 `shouldAdopt == true` 时：
1. **入队前**：
   - `setState(() { _applyingUnpacked = true; _applyUnpackedError = null; });`
   - 调用 `widget.session.ensureBackgroundSchedulerReady();`。
   - 声明局部守卫：
     - `String? adoptJobId;`
     - `Future<UnpackedArchiveAdoptTransaction?>? inFlightAdoptFuture;`
     - `Future<void>? rollbackFuture;`
     - `Future<void> rollbackOnce(UnpackedArchiveAdoptTransaction target) => rollbackFuture ??= target.rollback();`
     - `bool isCanceledOrStale() => isStale() || isBackgroundJobCanceledOrStale(widget.session, adoptJobId, startDraftId: startDraftId, startGeneration: startGeneration);`
     - `void cancelIfActive() { final id = adoptJobId; if (id == null) return; if (widget.session.backgroundScheduler.job(id)?.status.isActive == true) { widget.session.professional.backgroundCoordinator.cancel(id); } }`
   - 构造 `BackgroundMediaJobRequest`（`final nowUtc = widget.session.backgroundSchedulerClock().toUtc();`）：
     - `fingerprint: 'archive:adopt:${nowUtc.microsecondsSinceEpoch}:${++_adoptSequence}'`
     - `priority: MediaJobPriority.playheadDirtyPrerender`
     - `kind: BackgroundTaskKind.projectArchive`
     - `userInitiated: true`（权重 105）
     - `writeLocks: const {'archive:write'}`
     - `estimatedBytes: 1024 * 1024`
     - `projectId: (startDraftId != null && startDraftId.isNotEmpty) ? startDraftId : null`
     - `generation: startGeneration`
     - `createdAt: nowUtc`
     - `metadata: const {'operation': 'adopt_unpacked_archive', 'titleZh': '收纳解包归档到工程目录'}`
   - 调用 `widget.session.professional.backgroundCoordinator.runScheduled<UnpackedArchiveAdoptTransaction>`：
     - `supportsCooperativePause: false`
     - `retryOnFailure: false`
     - `onJobEnqueued: (id) { adoptJobId = id; _activeAdoptJobId = id; }`
2. **`execute(context)` 内部（获准进入 `running` 后）**：
   - 同步 `adoptJobId = context.job.jobId; _activeAdoptJobId = adoptJobId;`。
   - 若 `inFlightAdoptFuture == null` 且 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`：直接 `cancelIfActive()` 并抛出 `ScheduledTaskCanceledException(context.job.jobId, 'ARCHIVE_ADOPT_CANCELLED')`。
   - **同步创建单一共享 `inFlightAdoptFuture`（先于任何 `await`）**：
     ```dart
     inFlightAdoptFuture ??= () async {
       if (!queuePersistSuspended) {
         queuePersistSuspended = true;
         await profController.suspendRenderQueuePersistence();
       }
       if (isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) ||
           isCanceledOrStale()) {
         return null;
       }
       context.reportIndeterminateProgress(stage: 'adopting_unpacked_archive');
       return widget.adoptUnpackedArchive!(
         unpackedDirectory: unpackedRoot,
         targetProjectRoot: previousRootTrimmed,
       );
     }();
     ```
   - 等待 `final adoptedTx = await inFlightAdoptFuture!;`：
     - 若 `adoptedTx == null` 或 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`：
       - 若 `adoptedTx != null`，执行 `await rollbackOnce(adoptedTx);`
       - 若 `!isStale()` 置 `flushPersistAfterResume = true;`
       - 调用 `cancelIfActive();`
       - 抛出 `ScheduledTaskCanceledException(context.job.jobId, 'ARCHIVE_ADOPT_CANCELLED')`。
     - 否则返回 `adoptedTx`。
3. **异常与取消收尾（`on ScheduledTaskCanceledException` 与 `catch (e)`）**：
   - `on ScheduledTaskCanceledException`：
     - 若 `inFlightAdoptFuture != null`：先 `try { final orphanTx = await inFlightAdoptFuture; if (orphanTx != null) { await rollbackOnce(orphanTx); } } catch (_) {}`，确保无论是挂起阶段还是收纳阶段被取消，均完整等待结束并完成共享回滚后，才进入 `finally` 解除 `_applyingUnpacked` 与恢复渲染队列持久化；
     - 若 `!isStale()`：置 `flushPersistAfterResume = true;`；若 `mounted`，保留 `_pendingUnpackedOutcome` 供重试/忽略，并设 `_lastAppliedSummary = null; _applyUnpackedError = '已取消解包归档收纳，已保留当前工作台状态。';`；
     - 返回。
   - `catch (e)`：
     - 置 `flushPersistAfterResume = true;`；
     - 保持既有报错文案 `'解包素材收纳到当前工程目录失败，已保留当前工作台状态：$e'`，保留 `_pendingUnpackedOutcome`，返回。
4. **调度完成后（既有提交/回滚逻辑不变）**：
   - 校验 `if (isStale()) { await rollbackOnce(tx); return; }`（与现行 `cross_device_project_handoff_panel.dart:280-283` 一致，不置 `flushPersistAfterResume = true`）。
   - 执行 `restoreProjectJson(projectJson, previousProjectRoot: previousRoot)`：
     - 失败时按既有逻辑恢复 `projectRoot`、`isUnsavedQueueMigrationBlocked`，调用 `await rollbackOnce(tx);`，置 `flushPersistAfterResume = true;`，展示 fail-closed 报错；
     - 成功时调用 `await tx.commit()`、`resetRenderQueueForProjectSwitch()`、恢复并重读新工程根目录渲染队列。
5. **`finally` 块**：
   - 若 `_activeAdoptJobId == adoptJobId`，清零 `_activeAdoptJobId = null`；
   - 保留既有 `queuePersistSuspended` 恢复、`stillSameDraft` 条件补写与 `_applyingUnpacked = false` 复位。

## 4. 验收测试计划

新增定向测试文件 `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_task_center_20261231_test.dart`（零 `dart:io`，使用可控 `Completer` 模拟 `UnpackedArchiveAdopter` 与渲染队列写盘）：
- **T1（入队可见、代次元数据与正常完成）**：不预先手动初始化调度器，点击「载入到当前工作台」时 `ensureBackgroundSchedulerReady()` 生效，`backgroundScheduler` 出现 `BackgroundTaskKind.projectArchive`（`userInitiated: true`、`titleZh: '收纳解包归档到工程目录'`、`writeLocks` 含 `archive:write`、`projectId == startDraftId`、`generation == startGeneration`）的任务；完成后状态为 `completed`，工程正确恢复且 `tx.commit()` 调用 1 次。
- **T2（与 `archive:write` 准入互斥及排队期间不提前挂起渲染队列持久化）**：前序占用 `archive:write` 任务运行中时，点击载入进入 `queued`；排队期间 `adoptUnpackedArchive` 调用 0 次，且渲染队列持久化未被抑制；前序完成后自动启动并完成。
- **T3（排队中从任务中心取消 + 固定假时钟立即重试不撞指纹）**：使用固定时钟，`queued` 状态从任务中心取消后 `adoptUnpackedArchive` 0 次调用、保留卡片、按钮恢复；立刻再次点击载入，生成不同 `fingerprint`（单调序号递增）并正常完成。
- **T4（运行中从任务中心取消触发共享孤儿事务回滚与按钮防重入）**：`adoptUnpackedArchive` 挂起中从任务中心取消，断言在 `Completer` 及异步 `tx.rollback()` 未完成前按钮仍保持禁用（`_applyingUnpacked == true`），完成后 `tx.rollback()` 严格调用 1 次、`tx.commit()` 0 次、原工程无污染，且渲染队列持久化在回滚结束后才恢复。
- **T5（运行中切换草稿 / 面板 `dispose` 由调度器主动安全取消与防污染）**：
  - （a）运行中在同 `session` 上 `bindDraft` 切换草稿：调度器按 `projectId` + `generation` 主动取消该任务（不抛 `jobAlreadyTerminal`），孤儿事务 `rollback()` 1 次，新草稿数据与 `projectRoot` 零污染；
  - （b）运行中销毁面板（`dispose`）：调度器活动任务安全取消，孤儿事务仍完成 `rollback()` 1 次且不触发已卸载 `setState`。
- **T6（`suspendRenderQueuePersistence()` 与 `adoptUnpackedArchive` 双窗口内暂停/导出抢占恢复，严格单次收纳且不与旧写盘并发）**：
  - （a）在途 `render_queue.json` 写盘挂起导致 `suspendRenderQueuePersistence()` 等待期间，触发播放节流/导出抢占暂停并随后恢复：断言在旧写盘释放前 `adoptUnpackedArchive` 始终 0 次调用，释放后 `adoptUnpackedArchive` 严格仅调用 1 次并正常完成；
  - （b）在 `adoptUnpackedArchive` 运行期间触发暂停/导出抢占并恢复：断言总调用次数恒为 1 并正常完成。
- **T7（`shouldAdopt == false` 零收纳快路径兼容）**：未注入 `adoptUnpackedArchive` 或 `unpackedRoot == previousRootTrimmed` 时，不入队 `projectArchive` 任务并同步恢复工程。

回归清单：
- `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`
- `flutter analyze packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_task_center_20261231_test.dart`
- 注：`cross_device_unpacked_apply_x5_20261225_test.dart` 在未改动 HEAD 上存在既有 `_FakeArchivePort.pack` 编译错误，`group_b_d7_render_queue_project_switch_20261229_test.dart` T9 存在既有 `pumpAndSettle` 超时（本规划不改动既有测试文件，由 T7 补齐零收纳快路径自动回归）。
