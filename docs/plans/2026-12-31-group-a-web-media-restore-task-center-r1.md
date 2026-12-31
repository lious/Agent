# 组 A #4：Web 工程素材字节恢复接入后台任务中心与防跨草稿污染规划（R1）

- **日期**：2026-12-31（Asia/Shanghai，UTC+8），基于远端 `f1d55512`（`feat/studio-foundation-20261125`）
- **分支**：`feat/studio-foundation-20261125`（不合入 `main`）
- **状态**：R1，待审核。啾啾负责规划，须经字幕导出、音频、跨端、美术设计 4/4 全部同意后才能编码和执行测试。
- **所属模块**：组 A 第 4 项（后台任务中心覆盖所有长耗时任务），关联组 A 第 3 项（跨端工程互通与 Web 沙盒素材恢复）。
- **依据**：以下为基于 `f1d55512` 的源码静态核对结论，尚未编码，尚未运行复现测试。

## 1. 现状与问题

1. **未接入后台任务中心（缺进度、缺取消、缺生命周期清理）**：
   - `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart:883-893` 在打开 Web 草稿时以 `unawaited(session.restoreWebMediaBytes(widget.webMediaByteStore!, draftId: targetId))` 触发字节恢复。
   - `packages/studio_editor_ui/lib/workbench_session.dart:2394-2508` 的 `restoreWebMediaBytes` 串行遍历全部 `_media`、`_captionSidecars` 与 `_fontRefUris`，逐项 `await port.getAssetBytes(...)`（IndexedDB 读取可能达数百 MB）。该操作未经过 `professional.backgroundCoordinator.runScheduled`，后台任务中心完全不可见、无进度上报、无法在任务中心取消，且 `DesktopWorkbenchSession.dispose()`（`:1091-1098`）不会中止进行中的恢复。
2. **跨草稿与撤销/重做数据污染风险**：
   - `restoreWebMediaBytes` 在多次 `await port.getAssetBytes(...)` 之间及最终写回前，均未校验 `boundDraftId`、`projectGeneration`、`projectRoot`、恢复代次（epoch）或 `_disposed`。
   - 若用户在 Web 草稿 A 恢复尚未完成时切换到草稿 B（`bindDraft`）、恢复其他快照（`restoreProjectJson`）或执行撤销/重做（`_restore`），草稿 A 的异步循环结束后仍会执行 `_media = nextMedia`、`_captionSidecars = nextCaptions`、`_fontRefUris[key] = ...` 与 `notifyListeners()`，将草稿 A 的素材箱、外挂字幕和字体映射直接覆盖写入草稿 B。
3. **并发编辑被整表覆盖**：
   - 当前实现把初始快照收集到 `nextMedia` / `nextCaptions` 后直接整表替换 `_media` / `_captionSidecars`。若用户在恢复期间新增、删除、重命名或重链素材/字幕/字体，恢复完成时会静默抹掉这些并发编辑。
4. **重复触发未去重与外壳回调代次校验不足**：
   - 同一草稿上下文下并发调用 `restoreWebMediaBytes` 会重复读 IndexedDB 并竞态写回。
   - `studio_desktop_shell_app.dart:883-893` 仅校验 `session.boundDraftId != targetId`，未校验 `projectGeneration`，且未像同文件 `:906-910` 的 `detectOfflineMedia` 那样捕获非取消异常，可能产生未处理的异步错误。

## 2. 设计目标与约束

1. **零 `dart:io`**：改动仅限 `packages/studio_editor_ui/lib/workbench_session.dart` 与 `packages/studio_editor_ui/lib/studio_desktop_shell_app.dart`，保持纯 Dart / Web 安全，不改 `studio_media_cache` 调度器或协调器签名。
2. **向后兼容既有签名与测试**：
   - 保留 `Future<WebMediaRestoreReport> restoreWebMediaBytes(WebMediaByteStoragePort port, {required String draftId, bool userInitiated = false})`（仅新增默认参数 `userInitiated = false`）。
   - 兼容 `group_a_step2_portability_autosave_20261228_test.dart` 的 `T15`（未调用 `bindDraft`、`boundDraftId == null` 时仍按调用起始的 `boundDraftId` 快照校验，不强制要求 `boundDraftId == draftId`）。
3. **不污染撤销栈**：恢复运行期 `blob:` URL 与在线/离线标记属于只读存储恢复，绝不调用 `_pushUndo()`，不修改 `_undo` / `_redo`，不递增 `_editVersion`。
4. **诚实边界**：仅通过可注入 `WebMediaByteStoragePort` 的纯 Dart / Flutter 单元测试验证，不宣称真实浏览器 IndexedDB 或真机验收。

## 3. 详细方案

### 3.1 活动恢复记录与上下文隔离（`workbench_session.dart`）

新增私有状态：
- `int _webMediaRestoreEpoch = 0;`
- `int _webMediaRestoreSequence = 0;`
- `_ActiveWebMediaRestore? _activeWebMediaRestore;`

`_ActiveWebMediaRestore` 记录：
- `final WebMediaByteStoragePort port;`
- `final String draftId;`（传入的存储键）
- `final String? boundDraftId;`（调用起始的 `session.boundDraftId`）
- `final int generation;`（调用起始的 `projectGeneration`）
- `final String? projectRoot;`（调用起始的 `projectRoot`）
- `final int epoch;`（调用起始的 `_webMediaRestoreEpoch`）
- `String? jobId;`
- `bool canceledBySession = false;`
- `bool invalidatedBySourceMedia = false;`
- `bool wroteBack = false;`
- `late Future<WebMediaRestoreReport> future;`（对外共享已吞掉 `ScheduledTaskCanceledException` 的外层包装 `Future`）

上下文有效判定：
```dart
bool _isWebMediaRestoreContextValid(_ActiveWebMediaRestore record) =>
    !_disposed &&
    boundDraftId == record.boundDraftId &&
    projectGeneration == record.generation &&
    projectRoot == record.projectRoot &&
    _webMediaRestoreEpoch == record.epoch;
```

安全取消助手：
```dart
void _cancelWebMediaRestoreRecord(_ActiveWebMediaRestore record) {
  record.canceledBySession = true;
  final jobId = record.jobId;
  if (jobId != null &&
      backgroundScheduler.job(jobId)?.status.isActive == true) {
    professional.backgroundCoordinator.cancel(jobId);
  }
}

void _invalidateActiveWebMediaRestore() {
  _webMediaRestoreEpoch++;
  final active = _activeWebMediaRestore;
  if (active != null) {
    _cancelWebMediaRestoreRecord(active);
  }
}
```

在以下 4 处生命周期边界调用取消/递增代次：
1. `dispose()`（`:1091`）：置 `_disposed = true` 后，若 `_activeWebMediaRestore != null` 调用 `_cancelWebMediaRestoreRecord`。
2. `restoreProjectJson` 非撤销分支（`:5938` 附近）：调用 `_invalidateActiveWebMediaRestore()`。
3. `bindDraft` 切换草稿分支（`:6217` 附近）：调用 `_invalidateActiveWebMediaRestore()`。
4. `_restore(_Snapshot snap)`（`:6564` 附近，Undo/Redo/面板取消）：调用 `_invalidateActiveWebMediaRestore()`。

### 3.2 去重合并与空任务短路

调用 `restoreWebMediaBytes(port, draftId: draftId, userInitiated: userInitiated)` 时：
1. 若 `_disposed` 为真，直接返回空报告（`restoredCount: 0, offlineIds: const [], quotaExceeded: false, notice: null`）。
2. 检查 `_activeWebMediaRestore`：
   - 若存在且未结束（`!existing.wroteBack && (existing.jobId == null || backgroundScheduler.job(existing.jobId!)?.status.isActive == true)`）：
     - 若四元组有效（`_isWebMediaRestoreContextValid(existing)`）且 `existing.port == port && existing.draftId == draftId`，直接复用并返回 `existing.future`。
     - 否则先调用 `_cancelWebMediaRestoreRecord(existing)`。
3. 检查待恢复项：统计 `_media` 中 `!entry.source.uri.startsWith('blob:')`、`_captionSidecars` 中 `!cap.uri.startsWith('blob:')`、`_fontRefUris` 中 `!uri.startsWith('blob:')` 的总数 `pendingTotal`。
   - 若 `pendingTotal == 0`，不入队后台任务，直接返回空报告。

### 3.3 接入 `backgroundCoordinator.runScheduled` 与 `sourceMedia` 自动重跑

通过 `ensureBackgroundSchedulerReady()` 后，在循环中调用：
```dart
await professional.backgroundCoordinator.runScheduled<WebMediaRestoreReport>(
  BackgroundMediaJobRequest(
    fingerprint: 'source-probe:web-media-restore:${++_webMediaRestoreSequence}',
    priority: MediaJobPriority.playheadDirtyPrerender,
    kind: BackgroundTaskKind.sourceProbe,
    estimatedBytes: 256 * 1024,
    writeLocks: const <String>{},
    projectId: (record.boundDraftId != null && record.boundDraftId!.isNotEmpty)
        ? record.boundDraftId
        : (draftId.isNotEmpty ? draftId : null),
    generation: record.generation,
    userInitiated: userInitiated,
    createdAt: backgroundSchedulerClock().toUtc(),
    metadata: {
      'operation': 'web_media_restore',
      'titleZh': '恢复 Web 工程素材',
      'trigger': userInitiated ? 'manual' : 'auto',
    },
  ),
  (context) => _executeWebMediaRestore(context, record),
  supportsCooperativePause: false,
  retryOnFailure: false,
  onJobEnqueued: (jobId) {
    // 含 sourceMedia 自动重跑后同步刷新最新活动 jobId
    record.jobId = jobId;
  },
);
```

`sourceMedia` 失效协作（复用已验证的 R3 离线检测模式）：
- 在 `notifyProjectChanged`（`:1527`）中，当 `domain == ChangeDomain.sourceMedia` 且监听器运行之前：若 `_activeWebMediaRestore` 存在、`_isWebMediaRestoreContextValid(restore)` 为真、`restore.jobId != null` 且 `backgroundScheduler.job(restore.jobId!)?.status.isActive == true`，则置 `restore.invalidatedBySourceMedia = true`。
- 外层捕获 `ScheduledTaskCanceledException` 时：
  - 若 `record.invalidatedBySourceMedia && !record.canceledBySession && _isWebMediaRestoreContextValid(record) && autoRestarts < 2`，清零 `invalidatedBySourceMedia`、`autoRestarts++` 后 `continue` 按最新快照重新入队（并由 `onJobEnqueued` 刷新 `record.jobId`）。
  - 否则（用户任务中心取消、会话切换/撤销/销毁取消、或达到 `< 2` 重跑上限）直接正常返回空 `WebMediaRestoreReport`（`restoredCount: 0, offlineIds: const [], quotaExceeded: false, notice: null`），不抛异常。
- `finally` 中若 `identical(_activeWebMediaRestore, record)`，清理 `_activeWebMediaRestore = null`。

### 3.4 执行期进度、协作取消与逐项合并写回

在 `_executeWebMediaRestore(context, record)` 内：
1. 读取当前快照：仅拷贝非 `blob:` 的待恢复 `mediaSnapshot`、`captionSnapshot`、`fontSnapshot`；设 `total = mediaSnapshot.length + captionSnapshot.length + fontSnapshot.length`。若 `total == 0`，上报 `progress = 1.0` 并返回空报告。
2. 逐项读取 `port.getAssetBytes(...)`：
   - 每次 `await` 前后检查取消与上下文有效：
     `if (context.cancellationToken.isCanceled || record.canceledBySession || !_isWebMediaRestoreContextValid(record)) throw ScheduledTaskCanceledException(context.cancellationToken.reason ?? 'canceled');`
   - 每完成 1 项递增 `processed`，在未取消时调用 `context.reportProgress(processed / total)`。
   - 区分三种单项结果：
     - 成功取到非空字节：记录待写回 `blobUrl = port.createRuntimeBlobUrl(bytes)`（`offline: false`）；
     - 抛出 `WebMediaStorageQuotaException`：置 `quotaExceeded = true`，记录 `offline: true` 与 `offlineIds`；
     - 返回 `null` / 空字节 / 其他异常：记录 `offline: true` 与 `offlineIds`。
3. **逐项合并写回**（写回前再次校验 `!context.cancellationToken.isCanceled && !record.canceledBySession && _isWebMediaRestoreContextValid(record)`）：
   - **媒体**：遍历当前 `_media`，仅对 `entry.id` 在结果表中、且 `entry.source.uri == snap.source.uri` 且 `entry.source.sourceHash == snap.source.sourceHash` 的条目应用写回（保留并发修改的 `name`、`tags`、`proxies`、`proxyOverride` 等字段，只更新 `offline` 及成功时的 `source.uri = blobUrl`）；未命中的新增/重链条目原样保留，已删除条目不复活。
   - **外挂字幕**：遍历当前 `_captionSidecars`，仅对 `cap.id` 命中且 `cap.uri == snap.uri && cap.hash == snap.hash` 的条目应用 `uri` / `offline` 更新；其余保留。
   - **字体**：遍历结果表，仅对 `_fontRefUris.containsKey(key) && _fontRefUris[key] == snapRelUri` 的键写入 `blobUrl`。
   - 仅当至少一项发生状态变化（或离线统计非空需通知 UI）时调用 `notifyListeners()`；标记 `record.wroteBack = true`。不推撤销、不改 `_editVersion`。
   - 注意：`restoredCount` 与 `offlineIds` 按实际仍匹配当前快照的条目计算，避免把已被用户删除或重链的旧条目误报为当前离线素材。

### 3.5 桌面/Web 外壳调用加固（`studio_desktop_shell_app.dart`）

`_performOpenWorkbench`（`:883-893`）调整为：
- 记录 `final startGeneration = session.projectGeneration;`
- 在 `.then((report) { ... })` 中校验 `if (!mounted || session.boundDraftId != targetId || session.projectGeneration != startGeneration) return;`
- 补齐 `onError: (Object _, StackTrace _) {}`（与 `:906-910` 的 `detectOfflineMedia` 一致，防止异常泄漏为未处理异步错误，失败记录保留在后台任务中心）。

## 4. 验证计划（4/4 同意后再编码与实跑）

新增定向单元测试文件 `packages/studio_editor_ui/test/group_a_web_media_restore_task_center_20261231_test.dart`：
- **T1（后台任务中心登记与进度）**：触发 `restoreWebMediaBytes` 时在 `backgroundScheduler` 中以 `BackgroundTaskKind.sourceProbe`（`operation == 'web_media_restore'`）入队，逐项推进进度至 `1.0` 并进入 `completed`；全为 `blob:` 或空工程时直接返回且不入队。
- **T2（任务中心手动取消）**：在慢速 `WebMediaByteStoragePort` 阻塞第一项时通过 `backgroundCoordinator.cancel(jobId)` 取消，验证不再读取后续项、不修改 `_media` / `_captionSidecars` / `_fontRefUris`、不抛未捕获异常且返回空报告。
- **T3（跨草稿切换、撤销/重做与 `dispose()` 隔离）**：恢复进行中分别触发 `bindDraft` 切草稿、`restoreProjectJson`、`undo()` 与 `dispose()`，验证旧任务立即安全取消且旧字节绝不写回新草稿或已销毁会话。
- **T4（并发编辑逐项合并与不增撤销步）**：恢复进行中并发新增素材、删除素材、重链某素材 URI、重命名保留素材，验证合并写回保留新增/重命名/重链结果且不复活已删项，同时 `undo` 栈长度与 `editVersion` 不受恢复写回影响。
- **T5（同上下文去重共享与 `sourceMedia` 失效自动重跑）**：同上下文并发两次调用共享同一外层 `Future`（仅入队一次）；恢复期间触发 `ChangeDomain.sourceMedia` 失效取消后自动以最新快照重跑并刷新 `jobId`，且超过 2 次上限停止自动重跑不死循环。
- **T6（配额不足/缺失离线回退与外壳打开草稿代次守卫）**：验证 `WebMediaStorageQuotaException` 与缺失字节的离线标定及提示文案不变，且 `StudioDesktopShellApp` 快速切草稿时旧草稿恢复提示不会覆盖新草稿 `saveStatus`。
- **T7（回归与静态门禁）**：
  - `flutter test packages/studio_editor_ui/test/group_a_step2_portability_autosave_20261228_test.dart`（含 T15）
  - `flutter test packages/studio_editor_ui/test/group_a_offline_media_scan_task_center_20261231_test.dart`
  - `flutter test packages/studio_editor_ui/test/group_a_bg_tasks_hardening_20261230_test.dart`
  - `flutter test packages/studio_editor_ui/test/group_a_putmedia_source_invalidation_scope_20261230_test.dart`
  - `u3` 守卫测试与 `flutter analyze` 变更文件 0 问题、零 `dart:io`。

## 5. 风险与非目标

- **非目标**：不改动 `studio_media_cache` 调度器接口，不修改 `WebMediaByteStoragePort` 契约，不宣称真实浏览器 IndexedDB 实测，不启动已暂停的组 A 全量测试与组 B 六端全量可视化交互测试。
- **风险控制**：所有 `coordinator.cancel(jobId)` 均先校验 `backgroundScheduler.job(jobId)?.status.isActive == true`，杜绝终态任务抛 `jobAlreadyTerminal`；`sourceMedia` 自动重跑上限 `< 2` 防死循环。
