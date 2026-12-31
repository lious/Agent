# 组 A #4：解包归档收纳至当前工程根目录接入后台任务中心与 `archive:write` 互斥规划（R2）

- **日期**：2026-12-31（Asia/Shanghai，UTC+8），基于远端 `00e8193e`（`feat/studio-foundation-20261125`）
- **分支**：`feat/studio-foundation-20261125`（不合入 `main`）
- **状态**：R2，待复审。啾啾负责规划，须经字幕导出、音频、跨端、美术设计 4/4 全部同意后才能编码和执行测试。
- **所属模块**：组 A 第 4 项（后台任务中心覆盖所有长耗时任务），关联组 A 第 3 项（跨端工程归档解包与工程根目录收纳）。
- **依据**：以下为基于 `00e8193e` 的源码静态核对结论与 R1 四方审稿意见修订，尚未编码，尚未运行复现测试。
- **R1 → R2 修订对照**：
  1. **补齐 `ensureBackgroundSchedulerReady()`**（响应跨端必改 1、美术设计必改 1）：在 `runScheduled` 前显式调用 `widget.session.ensureBackgroundSchedulerReady()`（与 `streaming_archive_panel.dart:332` 一致），避免未手动注入信号的既有收纳测试永久停在 `queued`。
  2. **补齐工程代次元数据与防固定时钟指纹碰撞**（响应美术设计必改 1、字幕导出提示）：`BackgroundMediaJobRequest` 显式传入 `projectId`（非空 `startDraftId`）与 `generation: startGeneration`，确保同会话切换草稿（`bindDraft` → `_cancelOldProjectTasksAndAdvanceGeneration`）时由调度器主动取消 `queued`/`running` 收纳任务；`fingerprint` 改为 `'archive:adopt:${nowUtc.microsecondsSinceEpoch}:${++_adoptSequence}'` 防止固定假时钟下取消后立即重试撞指纹。
  3. **如实界定 `archive:write` 互斥边界并补强残余窗口防重入策略**（响应跨端必改 2）：不修改 `studio_media_cache` 调度器与 `UnpackedArchiveAdopter` 签名，明确 `archive:write` 覆盖「入队准入与正常 `running` 阶段」，将 `supportsCooperativePause` 设为 `false` 减少主动暂停提前释锁；对「取消/导出抢占后 `inFlightAdoptFuture` 与 `rollbackOnce()` 收尾」及「`runScheduled` 返回后同步 `restoreProjectJson` + `tx.commit()`/`tx.rollback()`」两类残余窗口，明确面板级防重入守卫、孤儿事务回滚与测试覆盖。
  4. **对齐 `isStale()` 渲染队列补写、禁用态按钮说明与回归清单**（响应美术设计一致性提示、跨端非阻塞 1–3）：`isStale()` 分支保持 `flushPersistAfterResume = false`（与现行 `cross_device_project_handoff_panel.dart:280-283` 一致）；注明 `_applyingUnpacked == true` 时「暂不载入」按钮为禁用态，T5 通过切草稿与 `dispose()` 验证运行中取消；回归清单补充 `group_b_d7_render_queue_project_switch_20261229_test.dart`。

## 1. 现状与问题

1. **解包归档收纳未接入后台任务中心（不可见、不可取消、无资源槽准入互斥）**：
   - `packages/studio_editor_ui/lib/streaming_archive_panel.dart:332,392-458` 已在调用 `ensureBackgroundSchedulerReady()` 后将流式归档 `pack` / `unpack` 接入 `session.professional.backgroundCoordinator.runScheduled`，使用 `BackgroundTaskKind.projectArchive`（`userInitiated: true`、`TaskResourceSlot.diskIo`）与 `writeLocks: const {'archive:write'}`。
   - 但在 `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart:218-360`，点击「载入到当前工作台」（`applyUnpackedButtonKey`）触发 `_applyPendingUnpacked()` 且 `shouldAdopt == true` 时，直接调用 `widget.adoptUnpackedArchive!(unpackedDirectory: unpackedRoot, targetProjectRoot: previousRootTrimmed)`，绕过 `backgroundCoordinator`：任务中心不可见、不可取消、不参与 `diskIo` 与 `archive:write` 准入排队，且 `dispose()` / 切草稿 / 切换 `session` 时无调度器取消联动。
2. **渲染队列持久化挂起时机过早**：
   - 若在入队前就调用 `suspendRenderQueuePersistence()`，当收纳任务在调度器 `queued` 等待前序导出或归档释放 `archive:write` / `diskIo` 时，无关导出任务写渲染队列会被提前抑制。因此挂起必须延后至 `execute(context)` 真正进入 `running` 后执行。
3. **不可将 `restoreProjectJson` 放入 `runScheduled` 回调内**：
   - 静态核对 `packages/studio_editor_ui/lib/workbench_session.dart:6274-6281`：`restoreProjectJson(..., undoable: false)` 成功后会调用 `_cancelOldProjectTasksAndAdvanceGeneration(boundDraftId)` 递增 `projectGeneration` 并取消旧代次任务。
   - 因此 `runScheduled` 仅包裹异步磁盘暂存阶段（`adoptUnpackedArchive`），正常返回 `UnpackedArchiveAdoptTransaction` 让调度器完成本任务后，再在回调外执行 `restoreProjectJson` 与 `tx.commit()` / `tx.rollback()`。

## 2. 设计目标、约束与互斥边界

1. **最小改动面与零 `dart:io`**：
   - 产品代码仅改 `packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart` 1 个文件，保持纯 Flutter / Web 安全；
   - 不修改 `studio_media_cache` 调度器/协调器，不修改 `UnpackedArchiveAdopter`、`UnpackedArchiveAdoptTransaction`、`CrossDeviceProjectHandoffPanel` 构造函数签名，不修改既有按钮 Key 与禁用态交互。
2. **保持 `shouldAdopt == false` 既有快路径与既有测试 100% 兼容**：
   - 未注入 `adoptUnpackedArchive`、当前无有效 `projectRoot` 或 `unpackedRoot == previousRootTrimmed` 时维持同步快路径；
   - `shouldAdopt == true` 时在入队前调用 `widget.session.ensureBackgroundSchedulerReady()`，保证未手动初始化调度器的既有收纳测试（如 `group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`）直接正常推进。
3. **`archive:write` 互斥边界与残余窗口策略（诚实声明）**：
   - **调度器锁覆盖范围**：因 `BackgroundMediaJobScheduler._rebalance()` 仅对 `running` 任务持有 `_resourcePool` 锁且 `UnpackedArchiveAdopter` 无取消令牌，本方案不宣称「从收纳开始到 `commit`/`rollback` 结束的全程绝对硬锁」；`writeLocks: const {'archive:write'}` 覆盖 **入队准入互斥**（与正在 `running` 的 `StreamingArchivePanel` `pack`/`unpack` 互斥排队）以及 **正常 `running` 执行期互斥**（阻止新的 `pack`/`unpack` 在收纳主复制阶段同时启动）。
   - **残余窗口与防护**：
     - **主动暂停窗口**：设 `supportsCooperativePause: false`，避免任务中心主动暂停令任务离开 `running` 而提前释锁。
     - **取消 / 导出抢占 / 节流暂停窗口**：若运行中被任务中心取消、切草稿取消或外部导出抢占退回 `queued`（`background_scheduler.dart:1002-1005`），调度器释放 `archive:write` 时 `inFlightAdoptFuture` 可能仍在收尾。防护措施：（a）复用 `inFlightAdoptFuture` 保证抢占恢复时绝不二次调用 `adoptUnpackedArchive`；（b）取消路径必须先 `await inFlightAdoptFuture` 并执行 `rollbackOnce(orphanTx)` 后，才解除 `_applyingUnpacked` 按钮锁与恢复渲染队列持久化，防止用户在孤儿事务回滚完成前重复点击再次收纳。
     - **提交/回滚短窗口**：`runScheduled` 返回 `tx` 后至 `restoreProjectJson` + `tx.commit()`/`tx.rollback()` 结束期间，`archive:write` 已释放，但 `_applyingUnpacked` 仍保持 `true` 阻止同面板重入，且该阶段仅包含同步 JSON 恢复与原子提交/回滚，窗口极短。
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
  3. `_dismissPendingUnpacked()`：防御性先调用 `_cancelActiveAdoptJobFor(widget.session)`，再清空 `_pendingUnpackedOutcome` 与 `_applyUnpackedError`（注：UI 上 `_applyingUnpacked == true` 时「暂不载入」按钮为禁用态，此处仅作防御性守卫）。

### 3.2 `_applyPendingUnpacked` 接入 `backgroundCoordinator.runScheduled`

当 `shouldAdopt == true` 时：
1. **入队前**：
   - `setState(() { _applyingUnpacked = true; _applyUnpackedError = null; });`
   - 调用 `widget.session.ensureBackgroundSchedulerReady();`（确保默认信号已就绪）。
   - 声明局部守卫：
     - `String? adoptJobId;`
     - `Future<UnpackedArchiveAdoptTransaction>? inFlightAdoptFuture;`
     - `var rolledBack = false;`
     - `Future<void> rollbackOnce(UnpackedArchiveAdoptTransaction target) async { if (rolledBack) return; rolledBack = true; await target.rollback(); }`
     - `bool isCanceledOrStale() => isStale() || isBackgroundJobCanceledOrStale(widget.session, adoptJobId, startDraftId: startDraftId, startGeneration: startGeneration);`
     - `void cancelIfActive() { final id = adoptJobId; if (id == null) return; if (widget.session.backgroundScheduler.job(id)?.status.isActive == true) { widget.session.professional.backgroundCoordinator.cancel(id); } }`
   - 构造 `BackgroundMediaJobRequest`（`final nowUtc = widget.session.backgroundSchedulerClock().toUtc();`）：
     - `fingerprint: 'archive:adopt:${nowUtc.microsecondsSinceEpoch}:${++_adoptSequence}'`
     - `priority: MediaJobPriority.playheadDirtyPrerender`
     - `kind: BackgroundTaskKind.projectArchive`
     - `userInitiated: true`（权重 105，高于自动 `sourceProbe` 100，低于用户导出 110）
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
   - **防重入调用 `adoptUnpackedArchive`**：
     - 仅在 `inFlightAdoptFuture == null` 时：
       1. 若 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`，调用 `cancelIfActive()` 并抛出 `ScheduledTaskCanceledException(context.job.jobId, 'ARCHIVE_ADOPT_CANCELLED')`；
       2. 仅挂起一次渲染队列持久化：
          ```dart
          if (!queuePersistSuspended) {
            queuePersistSuspended = true;
            await profController.suspendRenderQueuePersistence();
          }
          ```
       3. `await` 返回后再次检查取消/过期；若为真，在同草稿下置 `flushPersistAfterResume = !isStale()`、`cancelIfActive()` 并抛出 `ScheduledTaskCanceledException`；
       4. 上报不定进度：`context.reportIndeterminateProgress(stage: 'adopting_unpacked_archive');`；
       5. 启动并缓存：`inFlightAdoptFuture = widget.adoptUnpackedArchive!(unpackedDirectory: unpackedRoot, targetProjectRoot: previousRootTrimmed);`。
     - 若因导出抢占（`STOPPED`）或播放节流暂停（`PAUSED_BY_THROTTLE`）后恢复再次进入 `execute`，因 `inFlightAdoptFuture != null`，直接等待同一 `Future`，绝不二次调用 `adoptUnpackedArchive`。
   - 等待 `final adoptedTx = await inFlightAdoptFuture!;`：
     - 若 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`：
       - `await rollbackOnce(adoptedTx);`
       - 若 `!isStale()` 置 `flushPersistAfterResume = true;`
       - `cancelIfActive();`
       - 抛出 `ScheduledTaskCanceledException(context.job.jobId, 'ARCHIVE_ADOPT_CANCELLED')`。
     - 否则返回 `adoptedTx`。
3. **异常与取消收尾（`on ScheduledTaskCanceledException` 与 `catch (e)`）**：
   - `on ScheduledTaskCanceledException`：
     - 若 `inFlightAdoptFuture != null`：先 `try { final orphanTx = await inFlightAdoptFuture; await rollbackOnce(orphanTx); } catch (_) {}`，确保孤儿事务必回滚且磁盘收尾结束后才进入 `finally` 解除 `_applyingUnpacked` 与恢复队列持久化；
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

新增定向测试文件 `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_task_center_20261231_test.dart`（零 `dart:io`，使用可控 `Completer` 模拟 `UnpackedArchiveAdopter`）：
- **T1（入队可见、代次元数据与正常完成）**：不预先手动初始化调度器，点击「载入到当前工作台」时 `ensureBackgroundSchedulerReady()` 生效，`backgroundScheduler` 出现 `BackgroundTaskKind.projectArchive`（`userInitiated: true`、`titleZh: '收纳解包归档到工程目录'`、`writeLocks` 含 `archive:write`、`projectId == startDraftId`、`generation == startGeneration`）的任务；完成后状态为 `completed`，工程正确恢复且 `tx.commit()` 调用 1 次。
- **T2（与 `archive:write` 准入互斥及排队期间不提前挂起渲染队列持久化）**：前序占用 `archive:write` 任务运行中时，点击载入进入 `queued`；排队期间 `adoptUnpackedArchive` 调用 0 次，且渲染队列持久化未被抑制；前序完成后自动启动并完成。
- **T3（排队中从任务中心取消 + 固定假时钟立即重试不撞指纹）**：使用固定时钟，`queued` 状态从任务中心取消后 `adoptUnpackedArchive` 0 次调用、保留卡片、按钮恢复；立刻再次点击载入，生成不同 `fingerprint`（单调序号递增）并正常完成。
- **T4（运行中从任务中心取消触发孤儿事务回滚与按钮防重入）**：`adoptUnpackedArchive` 挂起中从任务中心取消，断言在 `Completer` 未完成前按钮仍保持禁用（`_applyingUnpacked == true`），完成后 `tx.rollback()` 调用 1 次、`tx.commit()` 0 次、原工程无污染，且渲染队列持久化正常恢复。
- **T5（运行中切换草稿 / 面板 `dispose` 由调度器主动安全取消与防污染）**：
  - （a）运行中在同 `session` 上 `bindDraft` 切换草稿：因请求携带 `projectId` + `generation`，调度器主动取消该任务（不抛 `jobAlreadyTerminal`），孤儿事务 `rollback()` 1 次，新草稿数据与 `projectRoot` 零污染；
  - （b）运行中销毁面板（`dispose`）：调度器活动任务安全取消，孤儿事务仍完成 `rollback()` 1 次且不触发已卸载 `setState`。
- **T6（导出抢占 / 节流暂停恢复不二次调用 `adoptUnpackedArchive`）**：在 `adoptUnpackedArchive` 运行期间触发外部导出抢占或播放节流暂停并随后恢复，断言 `adoptUnpackedArchive` 总调用次数恒为 1，最终正常完成。

回归清单：
- `packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_and_root_guard_20261230_test.dart`
- `packages/studio_editor_ui/test/group_b_d7_render_queue_project_switch_20261229_test.dart`（说明：剔除已知既有 T9 超时用例，验证应用解包工程相关用例通过）
- `packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`
- `flutter analyze packages/studio_editor_ui/lib/cross_device_project_handoff_panel.dart packages/studio_editor_ui/test/group_a_unpacked_archive_adopt_task_center_20261231_test.dart`
