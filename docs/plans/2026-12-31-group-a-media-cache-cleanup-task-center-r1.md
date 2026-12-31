# 组 A #4：媒体缓存清理（LRU / 清空非 pin 缓存）接入后台任务中心与 `media-cache:write` 互斥（R1）

- 状态：待四方审核（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 A 第 4 项（后台任务中心）**
- 远端基线：`origin/feat/studio-foundation-20261125` 顶端 `89f24968`
- 规范依据：`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`
- 编号保留声明：本规划不占用且不假装找回 C31、M40、X34 原文。

## 0. 组 A #4 剩余长耗时入口盘点结论（基于 `89f24968` 实查）

在完成「解包归档收纳接入后台任务中心」（`577b941a` / `f6b20e42` / `89f24968`）后，对前序队列登记的 3 处候选入口逐一实查：

1. **媒体缓存清理（按配额清理 LRU / 清空非 pin 缓存）** — **本次切片落地**：
   - `packages/studio_editor_ui/lib/media_bin_panel.dart:296-320`：`media-cache-lru` 与 `media-cache-clear` 按钮直接调用 `quota.enforceQuota()` / `quota.clearUnpinned()`，绕过 `backgroundCoordinator.runScheduled`，无任务中心可见性、无 `media-cache:write` 互斥锁、无按钮防重入保护、无异常捕获。
2. **模型包传输（Model bundle transfer）** — **核实当前无异步传输入口，暂不造假切片**：
   - 实查 `packages/studio_editor_ui/lib/phase7_model_runtime_settings.dart` 全文件零 `async`/`Future`/`await`，当前仅为 `PlatformModelRouter` + `ModelCatalog.official()` 的同步路由与 LRU 预览卡；`studio_editor_ui` 尚无真实的异步模型下载/传输实现。待后续引入真实异步模型下载端口时再接入后台任务中心。
3. **混音页两遍 LUFS（`runMixerTwoPassLufs()`）** — **单列后续音频专项切片，不与本切片混改**：
   - 实查 `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2912`，`void runMixerTwoPassLufs()` 为同步方法且被 `capability_d5_audio_20261228_test.dart` 6 处同步断言直接调用（L384/387/745/751/769/780），同时当前注释明确「尚未接入节目声音导出路径」。将其异步化/离主线程调度涉及公开控制器签名变更与音频测试迁移，留作独立后续规划经音频专项重点审定。

## 1. 现状与问题根因（基于 `89f24968` 代码）

1. **直接触发磁盘扫描与删除，脱离后台任务中心**：
   - `MediaCacheQuotaManager._evict()`（`studio_media_cache_io.dart:2425-2465`）会递归扫描 `frames/`、`peaks/`、`proxies/` 三个派生缓存目录、按 `accessedMs` 排序并逐个 `file.delete()`；缓存量大时属于典型长耗时磁盘 I/O。
   - `media_bin_panel.dart:298-318` 在按钮 `onPressed` 内直接 `await quota.enforceQuota()` / `await quota.clearUnpinned()`，未登记进 `BackgroundMediaJobScheduler`，任务中心面板完全不可见。
2. **缺少互斥与导出退让保护**：
   - 连续双击「按配额清理 LRU」或交替点击「清空非 pin 缓存」，或在多个素材箱面板实例并存时，可能同时执行两轮 `_evict()` 扫描与删除。
   - 在用户正在执行 `exportRender` 时未通过调度器 `EXPORT_ACTIVE_DEGRADED` 自动排队退让，也未占用 `TaskResourceSlot.diskIo` 资源槽。
3. **缺少异常捕获与切换工程/卸载防脏写**：
   - 当前按钮回调没有 `try/catch`，若 `MediaCacheQuotaPort` 抛出 `MediaCacheException` 或文件系统错误，会产生未捕获异步异常。
   - 未校验 `boundDraftId` / `projectGeneration` 与 `mounted` 的组合隔离，面板卸载或切换 `session` 时亦无活动任务取消联动；清理期间按钮保持可点击，无进行态反馈。

## 2. 设计目标、改动范围与零破坏约束

1. **最小改动面（1 个产品文件 + 1 个定向测试文件），零 `dart:io`**：
   - 产品代码仅改：`packages/studio_editor_ui/lib/media_bin_panel.dart`（保持纯 Flutter / Web 安全，零 `dart:io`）。
   - 新增测试：`packages/studio_editor_ui/test/group_a_media_cache_cleanup_task_center_20261231_test.dart`。
   - **不修改** `studio_media_cache` 调度器、`MediaCacheQuotaPort` 接口签名、`MediaBinPanel` 构造函数签名，**不修改**既有 Widget Key（`media-cache-section`、`media-cache-toggle`、`media-cache-unavailable`、`media-cache-usage`、`media-cache-quota`、`media-cache-quota-input`、`media-cache-lru`、`media-cache-clear`、`media-cache-message`）。
2. **不触碰时间线与撤销栈**：
   - 媒体缓存清理仅回收派生缓存，不修改工程 JSON、不调用 `notifyProjectChanged`、不产生任何 Undo/Redo 步骤。
3. **Web 与未配置本地缓存目录保持原样**：
   - `quota == null` 时继续走既有 `unavailable` 分支，两个按钮保持 `onPressed: null`，确保既有 `capability_d1_media_cache_ui_20261228_test.dart` T7 与 T8 100% 兼容。

## 3. 详细调度与状态机设计

### 3.1 状态字段、防重入与生命周期安全取消

在 `_MediaBinPanelState` 新增三个私有字段（不复用素材导入/代理的 `busy`，避免互锁）：
- `bool _cacheBusy = false;`：仅在本次面板发起的媒体缓存清理任务进行中为 `true`，此时 `media-cache-lru` 与 `media-cache-clear` 按钮 `onPressed` 置为 `null`（不可重复点击），`_cacheMessage` 显示进行态提示（LRU：`'按配额清理 LRU 中…'`；清空非 pin：`'清空非 pin 缓存中…'`）。
- `int _cacheCleanupSeq = 0;`：单调递增序号，防止固定时钟单测下连续重试撞指纹。
- `String? _activeCacheCleanupJobId;`：记录当前活动清理任务的 `jobId`。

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
在 `dispose()` 中先调用 `_cancelActiveCacheCleanupFor(widget.session)` 再 `super.dispose()`；在 `didUpdateWidget(oldWidget)` 中当 `oldWidget.session != widget.session` 时调用 `_cancelActiveCacheCleanupFor(oldWidget.session)` 并复位 `_cacheBusy = false`。

### 3.2 统一调度方法 `_runMediaCacheCleanup`

新增私有方法：
```dart
Future<void> _runMediaCacheCleanup({required bool clearUnpinned}) async
```

执行步骤：
1. **前置守卫**：
   - 读取 `final quota = _quota;`；若 `!mounted || _cacheBusy || quota == null` 直接返回。
   - 捕获上下文快照：`final session = widget.session;`、`final startDraftId = session.boundDraftId;`、`final startGeneration = session.projectGeneration;`。
   - 定义上下文一致判断：`bool isSameContext() => mounted && widget.session == session && session.boundDraftId == startDraftId && session.projectGeneration == startGeneration;`。
   - 同步 `setState` 置 `_cacheBusy = true` 并设置 `_cacheMessage` 为对应进行中提示。
2. **调度器就绪与请求构造**：
   - 调用 `session.ensureBackgroundSchedulerReady();`（兼容未由桌面外壳预初始化调度器的独立 Widget 测试）。
   - 读取 `final nowUtc = session.backgroundSchedulerClock().toUtc();`，`final seq = ++_cacheCleanupSeq;`。
   - `final operation = clearUnpinned ? 'clear_unpinned' : 'enforce_quota_lru';`
   - `final titleZh = clearUnpinned ? '清空非 pin 媒体缓存' : '按配额清理 LRU 媒体缓存';`
   - 声明局部守卫：`String? cleanupJobId;`、`Future<MediaCacheCleanupResult>? inFlightCleanupFuture;`。
   - `bool isCanceledOrStale() => !isSameContext() || isBackgroundJobCanceledOrStale(session, cleanupJobId, startDraftId: startDraftId, startGeneration: startGeneration);`
   - `void cancelIfActive() { final id = cleanupJobId; if (id == null) return; if (session.backgroundScheduler.job(id)?.status.isActive == true) { session.professional.backgroundCoordinator.cancel(id); } }`
   - 构造 `BackgroundMediaJobRequest`：
     - `fingerprint: 'media-cache-cleanup:$operation:${nowUtc.microsecondsSinceEpoch}:$seq'`
     - `priority: MediaJobPriority.playheadDirtyPrerender`
     - `kind: BackgroundTaskKind.sourceProbe`（复用既有枚举值不牵动全仓序列化，由 `metadata['operation']` 精确标识媒体缓存清理）
     - `writeLocks: const {'media-cache:write'}`（覆盖入队准入与正常 `running` 执行期互斥）
     - `requiredResources: const {TaskResourceSlot.diskIo}`
     - `estimatedBytes: (_cacheUsage?.totalBytes ?? 0).clamp(0, 1 << 30)`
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
     - **在任何 `await` 前同步缓存单一共享 `inFlightCleanupFuture`**，防止导出抢占/播放节流恢复后二次调用 `enforceQuota()`/`clearUnpinned()`：
       ```dart
       inFlightCleanupFuture ??= () async {
         quota.setProjectSourceHashes(
           session.media.map((entry) => entry.source.sourceHash),
         );
         return clearUnpinned
             ? await quota.clearUnpinned()
             : await quota.enforceQuota();
       }();
       ```
     - 等待 `final result = await inFlightCleanupFuture!;`：
       - 若 `isTrueBackgroundTaskCancelReason(context.cancellationToken.reason) || isCanceledOrStale()`：调用 `cancelIfActive()` 并抛出 `ScheduledTaskCanceledException(context.job.jobId, 'MEDIA_CACHE_CLEANUP_CANCELLED')`。
       - 否则上报完成进度 `context.reportProgress(1.0, stage: 'completed');` 并返回 `result`。
4. **结果回写、取消与异常处理**：
   - 正常完成：仅当 `isSameContext()` 时，更新 `_cacheUsage = result.usage`、`_cacheMessage = result.message`。
   - `on ScheduledTaskCanceledException`：若 `inFlightCleanupFuture != null`，先 `try { await inFlightCleanupFuture; } catch (_) {}` 确保底层清理收尾后再解除 `_cacheBusy` 防重入；若 `isSameContext()`，更新 `_cacheMessage = '媒体缓存清理已取消'`（不以过期数据覆盖 `_cacheUsage`）。
   - `on MediaCacheException catch (error)`：若 `isSameContext()`，更新 `_cacheMessage = error.code`。
   - `catch (error)`：若 `isSameContext()`，更新 `_cacheMessage = '$error'`。
   - `finally`：若 `_activeCacheCleanupJobId == cleanupJobId`，清零 `_activeCacheCleanupJobId = null`；若 `mounted && widget.session == session`，置 `setState(() => _cacheBusy = false)`。

### 3.3 导出退让与跨实例互斥行为

- **与用户导出（`exportRender`）互斥退让**：当活动用户导出运行中（非 `paused`）时，`BackgroundMediaJobScheduler._rebalance()` 对所有 `kind != exportRender` 的任务置 `EXPORT_ACTIVE_DEGRADED`；本任务进入队列等待，导出结束后自动恢复执行，不与导出争抢磁盘 I/O。
- **与另一笔媒体缓存清理互斥**：两个并发提交均持有 `writeLocks: const {'media-cache:write'}`，第二笔在调度器中以写锁冲突等待第一笔结束后才运行。
- **与切换工程隔离**：请求携带 `projectId` 与 `generation: startGeneration`；切换草稿/工程触发 `_cancelOldProjectTasksAndAdvanceGeneration` 时，旧代次排队中的缓存清理会被调度器主动取消且不执行磁盘删除；已开始的清理即便完成也不回写旧状态到新工程 UI。

## 4. 诚实边界与非目标声明

1. **锁与取消颗粒度边界**：`MediaCacheQuotaPort.enforceQuota()` 与 `clearUnpinned()` 无 `CancellationToken` 或暂停钩子，且 `BackgroundMediaJobScheduler._rebalance()` 在任务离开 `running` 时会重置 `_resourcePool` 释锁。因此 `writeLocks: const {'media-cache:write'}` 覆盖 **入队准入互斥** 与 **正常 `running` 执行期互斥**；排队阶段取消 100% 跳过磁盘扫描与删除；若已在磁盘删除中途被取消或导出抢占，底层单轮 `_evict()` 会执行完当前调用，通过 `inFlightCleanupFuture` 防止抢占恢复二次执行，并通过等待 `inFlightCleanupFuture` 收尾再释放 `_cacheBusy` 防止本面板重复点击。本次不修改 `MediaCacheQuotaPort` 与调度器签名。
2. **`setQuotaBytes` 与 `usage()` 维持轻量直调**：实查 `studio_media_cache_io.dart:2265-2273`，`setQuotaBytes` 仅写入单个 `media-cache-quota.json` 配置文件，不会隐式调用 `_evict()`；`usage()` 仅在展开「媒体缓存」时读取当前占用统计，均不属于长耗时清理任务，保持现有响应与测试行为不变。
3. **`MediaCacheQuotaManager.noteWrite()` 不在本切片范围内**：其为 `studio_media_cache_io.dart` 内部 `dart:io` 写后钩子，不在 `studio_editor_ui` 边界内。
4. **测试与验收声明**：本切片仅做定向 Flutter Widget/单元测试与 `flutter analyze`，不宣称真机磁盘压力验收或六端全量可视化交互验收（组 A #5 与组 B #4 仍暂停）。

## 5. 定向测试计划（`group_a_media_cache_cleanup_task_center_20261231_test.dart`）

- **T1（LRU 入队、代次元数据与成功闭环）**：不预先手动初始化调度器，点击 `media-cache-lru` 时经 `ensureBackgroundSchedulerReady()` + `backgroundCoordinator.runScheduled` 创建 `sourceProbe`、`userInitiated == true`、`writeLocks == {'media-cache:write'}`、`requiredResources == {TaskResourceSlot.diskIo}`、`projectId` + `generation`、`metadata['operation'] == 'enforce_quota_lru'` 的任务；运行期间两按钮禁用且展示进行中提示；完成后任务状态 `completed`、进度 `1.0`、`_cacheUsage` 与 `_cacheMessage` 正确更新，Undo/Redo 栈长度不变。
- **T2（清空非 pin 入队与成功闭环）**：点击 `media-cache-clear` 创建 `metadata['operation'] == 'clear_unpinned'` 任务，校验 `blockedByPins` 消息透传与 `setProjectSourceHashes` 在执行前刷新。
- **T3（防重入、`media-cache:write` 互斥与抢占恢复不二次调用）**：挂载可控 `Completer` 的假 `MediaCacheQuotaPort`，验证单面板运行中按钮禁用；在调度器已有持 `media-cache:write` 写锁任务运行时触发清理，验证新任务排队等待、首任务释放锁后才执行；并验证运行中遭遇播放节流/导出抢占恢复时 `enforceQuota()`/`clearUnpinned()` 严格仅调用 1 次。
- **T4（活动导出退让 `EXPORT_ACTIVE_DEGRADED`）**：存在运行中用户导出时点击清理，验证清理任务排队不抢占磁盘，导出完成后自动执行并完成；`paused` 导出不阻挡清理。
- **T5（排队阶段取消 / 切换草稿主动取消不触发磁盘删除 + 固定假时钟立即重试不撞指纹）**：任务处于 `queued` 时从任务中心取消或 `bindDraft` 切换草稿，验证 `enforceQuota()` / `clearUnpinned()` 调用次数为 0；同工程取消后展示 `'媒体缓存清理已取消'` 且固定时钟下立刻重试生成不同 `fingerprint` 正常完成；切草稿后不向新草稿脏写。
- **T6（异常处理与状态恢复）**：`enforceQuota()` 抛出 `MediaCacheException('MEDIA_CACHE_IO_ERROR')` 或一般异常时，任务中心记为 `failed`，界面展示错误文案且 `_cacheBusy` 恢复为 `false`，按钮重新可点，无未捕获异常。
- **T7（面板卸载安全取消与防 `setState after dispose`）**：清理任务处于 `queued` 或 `running` 挂起期间卸载 `MediaBinPanel`，断言调度器活动任务被安全取消（不抛 `jobAlreadyTerminal`），随后完成/失败/取消任务不抛出 `setState after dispose` 异常。
- **T8（既有回归）**：运行 `capability_d1_media_cache_ui_20261228_test.dart`、`group_a_offline_media_scan_task_center_20261231_test.dart`、`group_a_unpacked_archive_adopt_task_center_20261231_test.dart`、`u3` 守卫与 `flutter analyze` 确认 0 回归、0 新增分析问题。

## 6. 四方审核送审清单（须 4/4 同意后方可编码）

- **字幕导出**：核对缓存清理不误伤当前工程 pin 源哈希、在活动导出（非 `paused`）期间经 `EXPORT_ACTIVE_DEGRADED` 自动退让不抢占导出磁盘 I/O。
- **音频**：核对 `peaks/` 缓存清理接入任务中心后的 pin 刷新与失败/取消边界，并确认 `runMixerTwoPassLufs()` 单列后续音频专项切片的拆界合理。
- **跨端**：核对零 `dart:io`、Web 未注册本地缓存时保持 `unavailable` 禁用态不变、不改 `MediaCacheQuotaPort` 公开签名、切换工程/面板卸载安全取消与不脏写。
- **美术设计**：核对不改动既有媒体缓存面板结构与 Widget Key，仅在 `_cacheBusy` 期间禁用两清理按钮并复用既有 `_cacheMessage` 行展示简洁中文状态文案，无新增弹窗或布局溢出风险。
