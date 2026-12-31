# 组 A #4：媒体缓存清理（LRU / 清空非 pin 缓存）接入后台任务中心与 `media-cache:write` 互斥（R3）

- 状态：待四方复审（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 A 第 4 项（后台任务中心）**
- 远端基线：`origin/feat/studio-foundation-20261125` 顶端 `1375a73a`
- 规范依据：`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`
- 编号保留声明：本规划不占用且不假装找回 C31、M40、X34 原文。
- **R2 → R3 修订对照（方案 A）**：
  1. **如实对齐 `projectArchive` 自动合入 `archive:write` 的调度器行为与 T1 断言**（响应跨端 R2 必改 1）：核实 `background_scheduler.dart:328-330`，`BackgroundTaskKind.projectArchive` 入队时调度器自动合入 `'archive:write'`，最终有效写锁为 `{'archive:write', 'media-cache:write'}`；更正 §3.2/§3.3/§4 表述（与流式归档 `pack`/`unpack` 及解包收纳串行更安全），并同步更新 T1 断言为 `writeLocks == {'archive:write', 'media-cache:write'}`。
  2. **补齐编码期鲁棒性细节**（响应跨端 R2 非阻塞提醒）：`ensureBackgroundSchedulerReady()` 与请求构造纳入 `_cacheBusy = true` 后的 `try/finally` 防同步异常卡死按钮；`didUpdateWidget` 切换 `session` 时清理旧 `_cacheMessage` 避免新会话残留旧提示。
- **R1 → R2 修订对照**：
  1. **任务类型由 `sourceProbe` 改为 `BackgroundTaskKind.projectArchive`**（响应跨端 R1 必改 1）：`sourceProbe` 属轻量任务，会被 `ChangeDomain.sourceMedia` 直接以 `CANCELED` 取消且闭包型任务不重入队；改为 `BackgroundTaskKind.projectArchive`（`medium` 级磁盘 I/O 任务，默认 `TaskResourceSlot.diskIo`，`userInitiated` 权重 105 仍低于用户导出 110 且继续受 `EXPORT_ACTIVE_DEGRADED` 退让约束，`sourceMedia` 仅标 stale 不取消），避免清理期间导入/替换/重链/收纳素材误取消清理或误报「已取消」；同步补充排队态与运行态触发 `ChangeDomain.sourceMedia` 的定向测试。
  2. **State 级持有 `_inFlightCacheCleanupFuture`，`didUpdateWidget` 切换 `session` 不提前复位 `_cacheBusy`**（响应跨端 R1 必改 2）：取消旧 `session` 任务后，若底层 `_inFlightCacheCleanupFuture` 仍在执行，保持 `_cacheBusy = true`（按钮保持禁用阻止并发双删），仅由 `_runMediaCacheCleanup` 的 `finally` 在等待旧 `_inFlightCacheCleanupFuture` 彻底结束后统一清零 `_inFlightCacheCleanupFuture` 与 `_cacheBusy`；同步补充运行中切换 `session` 的防并发测试。
  3. **补齐类型与精度细节**（响应跨端 R1 非阻塞 1–3）：`estimatedBytes` 显式 `.toInt()`；`isSameContext()` 增加 `identical(_quota, quota)` 防止同 `session` 更换 `mediaCacheQuota` 端口时旧统计串写；运行态被取消且不可中断的清理完成返回结果时，若仍同上下文则同步刷新 `_cacheUsage = finishedResult.usage` 保持用量展示准确。

## 0. 组 A #4 剩余长耗时入口盘点结论（基于 `89f24968` 实查）

1. **媒体缓存清理（按配额清理 LRU / 清空非 pin 缓存）** — **本次切片落地**：`packages/studio_editor_ui/lib/media_bin_panel.dart:296-320` 的 `media-cache-lru` 与 `media-cache-clear` 直接调用 `quota.enforceQuota()` / `quota.clearUnpinned()`，绕过 `backgroundCoordinator.runScheduled`。
2. **模型包传输（Model bundle transfer）** — **当前无异步传输入口，不造假切片**：`phase7_model_runtime_settings.dart` 全文件零 `async`/`Future`/`await`，当前仅为同步路由与 LRU 预览卡。
3. **混音页两遍 LUFS（`runMixerTwoPassLufs()`）** — **单列后续音频专项切片**：`professional_workbench_controller.dart:2912` 为同步方法且被 `capability_d5_audio_20261228_test.dart` 6 处同步断言直接调用，留作后续独立音频规划。

## 1. 现状与问题根因

1. **直接触发磁盘扫描与删除，脱离后台任务中心**：`MediaCacheQuotaManager._evict()` 递归扫描 `frames/`、`peaks/`、`proxies/` 并逐个删除，但 `media_bin_panel.dart:298-318` 直接 `await`，任务中心不可见、不可取消。
2. **缺少互斥与导出退让保护**：双击或跨面板可能并发执行两轮 `_evict()`；活动用户导出（`exportRender`）期间未按 `EXPORT_ACTIVE_DEGRADED` 自动排队退让，也未占用 `TaskResourceSlot.diskIo`。
3. **缺少异常捕获与切换工程/卸载防脏写**：无 `try/catch`，未校验上下文隔离，无生命周期活动任务取消联动。

## 2. 设计目标、改动范围与零破坏约束

1. **最小改动面（1 个产品文件 + 1 个定向测试文件），零 `dart:io`**：
   - 产品代码仅改：`packages/studio_editor_ui/lib/media_bin_panel.dart`（纯 Flutter / Web 安全，零 `dart:io`）。
   - 新增测试：`packages/studio_editor_ui/test/group_a_media_cache_cleanup_task_center_20261231_test.dart`。
   - **不修改** `studio_media_cache` 调度器、`MediaCacheQuotaPort` 接口签名、`MediaBinPanel` 构造函数签名，**不修改**既有 Widget Key。
2. **不触碰时间线与撤销栈**：不修改工程 JSON、不调用 `notifyProjectChanged`、不产生任何 Undo/Redo 步骤。
3. **Web 与未配置本地缓存目录保持原样**：`quota == null` 时继续走既有 `unavailable` 分支，两按钮保持 `onPressed: null`。

## 3. 详细调度与状态机设计

### 3.1 状态字段、防重入与生命周期安全取消

在 `_MediaBinPanelState` 新增四个私有字段（不复用素材导入/代理的 `busy`）：
- `bool _cacheBusy = false;`：面板发起的媒体缓存清理任务进行中（含运行中取消/切换 `session` 等待在途底层 `_evict()` 收尾期间）恒为 `true`，此时 `media-cache-lru` 与 `media-cache-clear` 按钮 `onPressed` 置为 `null`。
- `int _cacheCleanupSeq = 0;`：单调递增序号，防止固定时钟重试撞指纹。
- `String? _activeCacheCleanupJobId;`：当前活动清理任务的 `jobId`。
- `Future<MediaCacheCleanupResult>? _inFlightCacheCleanupFuture;`：State 级持有当前在途底层清理 `Future`，确保切换 `session` 后仍能阻塞重复发起清理直至磁盘删除彻底结束。

新增辅助方法 `_cancelActiveCacheCleanupFor(DesktopWorkbenchSession session)`：
```dart
void _cancelActiveCacheCleanupFor(DesktopWorkbenchSession session) {
  final jobId = _activeCacheCleanupJobId;
  if (jobId == null) return;
  _activeCacheCleanupJobId = null;
  final status = session.backgroundScheduler.job(jobId)?.status;
  if (status != null && status.isActive) {
    session.professional.backgroundCoordinator.cancel(jobId);
  }
}
```
- `dispose()`：先调用 `_cancelActiveCacheCleanupFor(widget.session)`，再 `super.dispose()`；
- `didUpdateWidget(oldWidget)`：当 `oldWidget.session != widget.session` 时，调用 `_cancelActiveCacheCleanupFor(oldWidget.session)` 并清空旧 `_cacheMessage = null`（避免新会话残留旧「清理中…」提示），但**不**在此处提前将 `_cacheBusy` 置为 `false`；由 `_runMediaCacheCleanup` 的 `finally` 在等待 `_inFlightCacheCleanupFuture` 彻底结束后统一清零 `_inFlightCacheCleanupFuture` 与 `_cacheBusy`。

### 3.2 统一调度方法 `_runMediaCacheCleanup`

```dart
Future<void> _runMediaCacheCleanup({required bool clearUnpinned}) async
```

执行步骤：
1. **前置守卫**：
   - 读取 `final quota = _quota;`；若 `!mounted || _cacheBusy || _inFlightCacheCleanupFuture != null || quota == null` 直接返回。
   - 捕获上下文快照：`final session = widget.session;`、`final startDraftId = session.boundDraftId;`、`final startGeneration = session.projectGeneration;`。
   - 上下文一致判断：`bool isSameContext() => mounted && widget.session == session && identical(_quota, quota) && session.boundDraftId == startDraftId && session.projectGeneration == startGeneration;`。
   - 同步 `setState` 置 `_cacheBusy = true` 并设置 `_cacheMessage`（LRU：`'按配额清理 LRU 中…'`；清空非 pin：`'清空非 pin 缓存中…'`）。
2. **调度器就绪与请求构造（置于 `_cacheBusy = true` 后的 `try/finally` 内，防同步异常卡死按钮）**：
   - 调用 `session.ensureBackgroundSchedulerReady();`。
   - `final nowUtc = session.backgroundSchedulerClock().toUtc();`，`final seq = ++_cacheCleanupSeq;`。
   - `final operation = clearUnpinned ? 'clear_unpinned' : 'enforce_quota_lru';`
   - `final titleZh = clearUnpinned ? '清空非 pin 媒体缓存' : '按配额清理 LRU 媒体缓存';`
   - 声明局部守卫：`String? cleanupJobId;`、`Future<MediaCacheCleanupResult>? inFlightCleanupFuture;`。
   - `bool isCanceledOrStale() => !isSameContext() || isBackgroundJobCanceledOrStale(session, cleanupJobId, startDraftId: startDraftId, startGeneration: startGeneration);`
   - `void cancelIfActive() { final id = cleanupJobId; if (id == null) return; if (session.backgroundScheduler.job(id)?.status.isActive == true) { session.professional.backgroundCoordinator.cancel(id); } }`
   - 构造 `BackgroundMediaJobRequest`：
     - `fingerprint: 'media-cache-cleanup:$operation:${nowUtc.microsecondsSinceEpoch}:$seq'`
     - `priority: MediaJobPriority.playheadDirtyPrerender`
     - `kind: BackgroundTaskKind.projectArchive`（`medium` 级磁盘 I/O 任务，`ChangeDomain.sourceMedia` 不取消该任务；按 `background_scheduler.dart:328-330`，调度器会自动合入 `'archive:write'`，最终有效写锁为 `{'archive:write', 'media-cache:write'}`，与媒体缓存清理及归档 `pack`/`unpack`/收纳安全串行；通过 `metadata['operation']` 与 `scope: 'media_cache'` 精确标识媒体缓存清理）
     - `writeLocks: const {'media-cache:write'}`（覆盖入队准入与正常 `running` 执行期互斥）
     - `requiredResources: const {TaskResourceSlot.diskIo}`
     - `estimatedBytes: (_cacheUsage?.totalBytes ?? 0).clamp(0, 1 << 30).toInt()`
     - `projectId: (startDraftId != null && startDraftId.isNotEmpty) ? startDraftId : null`
     - `generation: startGeneration`
     - `createdAt: nowUtc`
     - `userInitiated: true`
     - `metadata: {'operation': operation, 'scope': 'media_cache', 'titleZh': titleZh, 'pinnedSourceCount': '${session.media.length}'}`
3. **任务体执行（`runScheduled<MediaCacheCleanupResult>`）**：
   - 调用 `session.professional.backgroundCoordinator.runScheduled<MediaCacheCleanupResult>`，传 `supportsCooperativePause: false`、`retryOnFailure: false`、`onJobEnqueued: (id) { cleanupJobId = id; _activeCacheCleanupJobId = id; }`。
   - 进入 `execute(context)` 后：
     - 同步 `cleanupJobId = context.job.jobId; _activeCacheCleanupJobId = cleanupJobId;`。
     - 若 `inFlightCleanupFuture == null` 且 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`：调用 `cancelIfActive()` 并抛出 `ScheduledTaskCanceledException(context.job.jobId, 'MEDIA_CACHE_CLEANUP_CANCELLED')`（不触发底层磁盘扫描/删除）。
     - 上报不定进度（含抢占恢复重入时补报）：`context.reportIndeterminateProgress(stage: clearUnpinned ? 'clearing_unpinned_media_cache' : 'evicting_media_cache_lru');`。
     - **在任何 `await` 前同步缓存单一共享 `inFlightCleanupFuture` 并同步挂到 `_inFlightCacheCleanupFuture`**，防止导出抢占/播放节流恢复后二次调用：
       ```dart
       if (inFlightCleanupFuture == null) {
         final future = () async {
           quota.setProjectSourceHashes(
             session.media.map((entry) => entry.source.sourceHash),
           );
           return clearUnpinned
               ? await quota.clearUnpinned()
               : await quota.enforceQuota();
         }();
         inFlightCleanupFuture = future;
         _inFlightCacheCleanupFuture = future;
       }
       ```
     - 等待 `final result = await inFlightCleanupFuture!;`：
       - 若 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`：调用 `cancelIfActive()` 并抛出 `ScheduledTaskCanceledException(context.job.jobId, 'MEDIA_CACHE_CLEANUP_CANCELLED')`。
       - 否则上报完成进度 `context.reportProgress(1.0, stage: 'completed');` 并返回 `result`。
4. **结果回写、取消与异常处理**：
   - 正常完成：仅当 `isSameContext()` 时，更新 `_cacheUsage = result.usage`、`_cacheMessage = result.message`。
   - `on ScheduledTaskCanceledException`：
     - `MediaCacheCleanupResult? finishedResult;`
     - 若 `inFlightCleanupFuture != null`，先 `try { finishedResult = await inFlightCleanupFuture; } catch (_) {}` 确保底层清理彻底结束后才进入 `finally` 释放 `_cacheBusy`；
     - 若 `isSameContext()`：更新 `_cacheMessage = '媒体缓存清理已取消'`，且若 `finishedResult != null` 同步刷新 `_cacheUsage = finishedResult.usage`（避免磁盘已删文件但 UI 仍显示过期用量）。
   - `on MediaCacheException catch (error)`：若 `isSameContext()`，更新 `_cacheMessage = error.code`。
   - `catch (error)`：若 `isSameContext()`，更新 `_cacheMessage = '$error'`。
   - `finally`：
     - 若 `_activeCacheCleanupJobId == cleanupJobId`，清零 `_activeCacheCleanupJobId = null`；
     - 若 `identical(_inFlightCacheCleanupFuture, inFlightCleanupFuture)`，清零 `_inFlightCacheCleanupFuture = null`；
     - 若 `mounted && _inFlightCacheCleanupFuture == null`，置 `setState(() => _cacheBusy = false)`（确保跨 `session` 切换后在旧清理真正结束时恢复按钮可用态，绝不提前解锁并发双删）。

### 3.3 导出退让、`sourceMedia` 抗误取消与跨实例互斥行为

- **与用户导出（`exportRender`）互斥退让**：活动用户导出（非 `paused`）期间，`projectArchive` 仍被 `_rebalance()` 置为 `EXPORT_ACTIVE_DEGRADED` 排队等待，导出结束后自动执行。
- **与 `ChangeDomain.sourceMedia` 抗误取消**：使用 `BackgroundTaskKind.projectArchive` 后，清理排队或运行期间用户导入/替换/重链/收纳素材广播 `ChangeDomain.sourceMedia` 时，调度器不会取消本任务，排队态将在进入运行前刷新最新 `session.media` 的 pin 源哈希，运行态正常收尾并更新 `_cacheUsage`。
- **与另一笔媒体缓存清理及归档操作互斥**：任务有效写锁为 `{'archive:write', 'media-cache:write'}`，既保证并发媒体缓存清理串行，也避免与流式归档 `pack`/`unpack` 或解包收纳并发争抢磁盘写。
- **与切换工程隔离**：请求携带 `projectId` + `generation: startGeneration`；`bindDraft` 切换草稿触发 `_cancelOldProjectTasksAndAdvanceGeneration` 时，旧代次排队任务被主动取消且 0 次磁盘删除；旧代次运行中任务等待收尾且不向新工程 UI 脏写。

## 4. 诚实边界与非目标声明

1. **锁与取消颗粒度边界**：`MediaCacheQuotaPort.enforceQuota()` 与 `clearUnpinned()` 无 `CancellationToken` 或暂停钩子，且 `_rebalance()` 在任务离开 `running` 时重置 `_resourcePool` 释锁。因此 `writeLocks: const {'media-cache:write'}` 覆盖 **入队准入互斥** 与 **正常 `running` 执行期互斥**；排队阶段取消 100% 跳过磁盘扫描与删除；运行中取消、导出抢占或 `didUpdateWidget` 切换 `session` 时，底层单轮 `_evict()` 会执行完当前调用，通过 `inFlightCleanupFuture` 防止抢占恢复二次执行，并通过 State 级 `_inFlightCacheCleanupFuture` 与 `_cacheBusy` 防止旧清理结束前并发二次触发。本次不修改 `MediaCacheQuotaPort` 与调度器签名。
2. **`setQuotaBytes` 与 `usage()` 维持轻量直调**：不属长耗时清理，保持既有响应与测试不变。
3. **`MediaCacheQuotaManager.noteWrite()` 不在本切片范围内**：属 `studio_media_cache_io.dart` 内部 `dart:io` 钩子。
4. **测试与验收声明**：仅做定向 Flutter Widget/单元测试与 `flutter analyze`，不宣称真机磁盘压力验收或六端可视化验收（组 A #5 与组 B #4 仍暂停）。

## 5. 定向测试计划（`group_a_media_cache_cleanup_task_center_20261231_test.dart`）

- **T1（LRU 入队、代次元数据与成功闭环）**：不预先手动初始化调度器，点击 `media-cache-lru` 时经 `ensureBackgroundSchedulerReady()` + `runScheduled` 创建 `BackgroundTaskKind.projectArchive`、`userInitiated == true`、`writeLocks == {'archive:write', 'media-cache:write'}`、`requiredResources == {TaskResourceSlot.diskIo}`、`projectId` + `generation`、`metadata['operation'] == 'enforce_quota_lru'` 的任务；运行期间两按钮禁用且展示进行中提示；完成后任务状态 `completed`、进度 `1.0`、`_cacheUsage` 与 `_cacheMessage` 正确更新，Undo/Redo 栈长度不变。
- **T2（清空非 pin 入队与成功闭环）**：点击 `media-cache-clear` 创建 `metadata['operation'] == 'clear_unpinned'` 任务，校验 `blockedByPins` 消息透传与 `setProjectSourceHashes` 在执行前刷新。
- **T3（防重入、`media-cache:write` 互斥与抢占恢复不二次调用）**：验证单面板运行中按钮禁用；已有持 `media-cache:write` 任务运行时新任务排队等待；运行中遭遇播放节流/导出抢占恢复时 `enforceQuota()`/`clearUnpinned()` 严格仅调用 1 次。
- **T4（活动导出退让 `EXPORT_ACTIVE_DEGRADED`）**：存在运行中用户导出时清理排队等待，导出完成后自动执行并完成；`paused` 导出不阻挡清理。
- **T5（排队取消 / 切草稿取消 + 固定时钟重试 + `sourceMedia` 排队/运行态不误取消）**：
  - （a）`queued` 态取消或 `bindDraft` 切草稿：`enforceQuota()`/`clearUnpinned()` 调用 0 次；同工程取消后展示 `'媒体缓存清理已取消'` 且固定时钟下立刻重试生成不同 `fingerprint` 正常完成；切草稿不向新草稿脏写；
  - （b）排队态与运行态分别触发 `ChangeDomain.sourceMedia` 广播：验证清理任务**不被取消**，排队态在启动时刷新最新 pin 哈希并完成，运行态正常完成并更新 `_cacheUsage`。
- **T6（运行态取消刷新用量 + 异常处理与状态恢复）**：
  - （a）运行中从任务中心取消：底层 `Completer` 未完成前按钮保持禁用，完成后刷新 `_cacheUsage`、展示 `'媒体缓存清理已取消'` 且恢复按钮可用；
  - （b）`enforceQuota()` 抛出 `MediaCacheException('MEDIA_CACHE_IO_ERROR')` 或一般异常：任务中心记为 `failed`，展示错误文案且 `_cacheBusy` 恢复 `false`。
- **T7（面板卸载安全取消 + `didUpdateWidget` 切换 `session` 防并发双删）**：
  - （a）清理任务挂起期间卸载 `MediaBinPanel`，调度器活动任务安全取消且后续完成/失败不抛 `setState after dispose`；
  - （b）清理任务运行中通过 `didUpdateWidget` 切换至新 `session`：旧调度器任务安全取消，旧 `Completer` 未结束前 `_cacheBusy` 保持 `true`（新面板按钮仍禁用，禁止并发双删），旧 `Completer` 结束后不向新 `session` 脏写且 `_cacheBusy` 恢复 `false` 可正常触发新清理。
- **T8（既有回归）**：运行 `capability_d1_media_cache_ui_20261228_test.dart`、`group_a_offline_media_scan_task_center_20261231_test.dart`、`group_a_unpacked_archive_adopt_task_center_20261231_test.dart`、`u3` 守卫与 `flutter analyze` 确认 0 回归、0 新增分析问题。

## 6. 四方审核送审清单（须 4/4 同意后方可编码）

- **字幕导出**：核对 `projectArchive` 下活动导出仍按 `EXPORT_ACTIVE_DEGRADED` 自动退让且不误伤当前工程 pin 源哈希。
- **音频**：核对 `peaks/` 缓存保护、取消/异常收口与 `runMixerTwoPassLufs()` 单列后续音频专项拆界。
- **跨端**：核对 R1 两项必改（`projectArchive` 防 `sourceMedia` 误取消、State 级 `_inFlightCacheCleanupFuture` 跨 `didUpdateWidget` 防并发双删）与三项非阻塞提醒均已闭环。
- **美术设计**：核对既有面板结构与 Widget Key 不变，仅 `_cacheBusy` 期间禁用两清理按钮并复用 `_cacheMessage`。
