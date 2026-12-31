# 组 A #4：混音页两遍 LUFS 分析接入后台任务中心（R2）

- 状态：待四方复审（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 A 第 4 项（后台任务中心）**，同时涉及**组 B 第 3 项（音频专项线收口）**
- 远端基线：`origin/feat/studio-foundation-20261125` 顶端 `da8bff7a8e99cf094f8319199ad64fb44a16bf70`
- 规范依据：`docs/studio/DEVELOPMENT-PROCESS.md`、`docs/plans/HANDOFF.md`
- **R1 → R2 修订对照**：
  1. **消除抢占退出与恢复 `execute` 重叠时共享 Future 误抛取消异常导致任务失败的竞态**（响应跨端 R1 必改 1）：参照既有本地 AI `while (true)` 模式（`professional_workbench_controller.dart:5820-5856`），共享计算循环遇到导出抢占（`STOPPED`）或节流暂停（`PAUSED_BY_THROTTLE`）时**正常返回**（不向共享 Future 抛 `ScheduledTaskCanceledException`）；每个 `execute(context)` 在 `while (true)` 中等待共享 Future 后，按自身 `context.cancellationToken` 决定继续下一未完成阶段还是仅由被抢占的旧 `execute` 抛出取消异常，绝不污染已恢复的新 `execute`。T7 同步补测该重叠窗口。
  2. **补齐安全取消、`estimatedBytes`、过期基线边界与无障碍细节**（响应跨端 R1 非阻塞 1–3 与美术设计非阻塞提醒）：所有 `cancel(jobId)` 前显式校验 `backgroundScheduler.job(jobId)?.status.isActive == true`；纯 CPU 内存分析不写磁盘，将 `estimatedBytes` 设为 `0` 避免低磁盘预算误阻挡；在 §4.2 注明发布后轻量过期基线不含 PCM 副本的边界；`Semantics(liveRegion: true)` 包在 `Text` 外层并保留 `Key('d5-two-pass-note')` 在 `Text` 上；切草稿、关闭功能或重新发起分析时清空过期提示标记。
- 前置：`docs/plans/2026-12-31-group-a-media-cache-cleanup-task-center-r3.md` 第 0 节第 3 条将本入口单列为后续音频切片。

## 1. 现状与入口

1. 专业工作台混音页 `packages/studio_editor_ui/lib/professional_workbench_panels.dart` 的 `_mixer()` 中，`d5-two-pass-run`（第 1178–1191 行）同步调用 `c.runMixerTwoPassLufs()`。
2. `packages/studio_editor_ui/lib/professional_workbench_controller.dart:3565-3616` 的 `runMixerTwoPassLufs()` 先调用 `evaluateTimelineMix()`（第 3179–3480 行），再调用 `audio.applyProgramTwoPassLufsAfterBusMix()`。`evaluateTimelineMix()` 会立即清空并改写 `timelineMixBuffer`、`timelineMixAudibleTracks`、`timelineMixNote`、`mixerTwoPassBuffer`、`mixerTwoPassNote`，并调用 `status()`。
3. 该入口目前不在后台任务中心显示，无法取消，也不向用户导出退让。
4. `capability_d5_audio_20261228_test.dart` 有 6 处直接调用 `c.runMixerTwoPassLufs()`，并在调用后同步断言。两遍 LUFS 默认关闭。

## 2. 范围与不变项

- 产品代码仅改两个文件：`packages/studio_editor_ui/lib/professional_workbench_controller.dart`、`packages/studio_editor_ui/lib/professional_workbench_panels.dart`。
- 新增测试：`packages/studio_editor_ui/test/group_a_mixer_two_pass_lufs_task_center_20261231_test.dart`。
- 不改调度器、`studio_audio_dsp`、`workbench_session.dart`、既有测试、既有构造函数和既有 Widget Key。新增文件均不引入 `dart:io`。
- 保留公开同步方法 `void runMixerTwoPassLufs()` 的返回类型和计算结果，旧测试继续使用该方法。新增公开异步方法 `Future<void> runMixerTwoPassLufsScheduled()`，混音页按钮改用此方法。
- 分析只写控制器内存中的分析结果，不写工程 JSON，不调用 `commitProfessional` 或 `notifyProjectChanged`，不产生 Undo/Redo。设置开关和目标响度的既有撤销行为不变。
- 不做：桌面监视器和桌面导出的节目音频处理、独立按钮 `d5-timeline-mix` 的调度接入、新增 Isolate 或 Web Worker、全量测试与六端可视化测试。

## 3. 调度设计

### 3.1 控制器状态

新增私有状态：单个 `_activeMixerLufsRun` 记录，以及单调递增的 `_mixerLufsSeq`。记录包含任务序号、发起时的草稿和代次、输入基线、`jobId`、阶段中间结果、当前抢占令牌，以及取消、过期、结束标记。新增只读 getter `bool get mixerTwoPassScheduledBusy`，供面板禁用按钮。

忙碌期间重复发起新的异步两遍分析直接返回，不重复入队。

### 3.2 发起与入队

1. `session.isDisposed` 时直接返回。
2. 未开启两遍 LUFS 时，保留现有提示 `混音页两遍 LUFS 默认关闭，未处理离线混音 PCM`，不入队。
3. 忙碌时返回。否则在第一个 `await` 前同步占用忙碌状态。
4. 占用后的所有步骤放入 `try/catch/finally`。捕获发起时的 `session.boundDraftId`、`session.projectGeneration` 和第 4 节的输入基线。
5. 调用 `session.ensureBackgroundSchedulerReady()`，再调用本控制器的 `backgroundCoordinator.runScheduled<_MixerLufsResult>()`，而不是其他控制器的协调器。
6. 请求参数：
   - `fingerprint: 'mixer-two-pass-lufs:<createdAt 微秒>:<序号>'`
   - `kind: BackgroundTaskKind.highResProxy`（现有 `medium` 级计算任务；本切片不新增任务枚举，显示名称由 `metadata['titleZh']` 覆盖）
   - `priority: MediaJobPriority.selectedHighResProxy`
   - `requiredResources: const {TaskResourceSlot.cpuDecodeEncode}`，不使用 `highResProxy` 默认附带的 `diskIo`
   - `writeLocks: const {'mixer:two-pass-lufs'}`，不附加 `archive:write`
   - `estimatedBytes`：`0`（纯 CPU 内存分析不写入磁盘，避免在 `background_scheduler.dart:1070-1073` 的 `availableDiskBudgetBytes` 磁盘预算较低时误阻挡排队）
   - `projectId`：草稿 ID 非空时取该 ID，否则为 `null`
   - `generation`：发起时的工程代次
   - `createdAt`：`session.backgroundSchedulerClock().toUtc()`
   - `userInitiated: true`
   - `progressIndeterminate: true`
   - `metadata: {'operation': 'mixer_two_pass_lufs', 'scope': 'mixer_audio', 'titleZh': '混音页两遍 LUFS 分析'}`
7. `supportsCooperativePause: false`、`retryOnFailure: false`。通过 `onJobEnqueued` 立即记录 `jobId`。
8. 发起 `runScheduled` 之前，若会话仍存在且仍属同一工程，设置 `mixerTwoPassNote = '两遍 LUFS 分析已加入后台任务中心'` 并 `session.refreshUi()`。点击时不清空上一次分析结果。

### 3.3 分阶段计算

将 `evaluateTimelineMix()` 的函数体移入带可选暂存对象的私有实现。未传暂存对象时，仍在原位置直接读写控制器字段并调用 `status()`，保留公开同步方法在成功、空 PCM、采样率不一致，以及中途异常时的原有行为。传入暂存对象时，混音结果、可听轨、混音提示和两遍结果都只写入该对象，计算期间不调用 `status()`。两遍 LUFS 的计算同样提取为可复用的私有函数；公开同步方法保持先发布混音、再计算两遍 LUFS 的原顺序，异常仍向外抛出。

异步任务每次 `execute(context)` 参照 `professional_workbench_controller.dart:5820-5856` 采用 `while (true)` 驱动共享计算循环，确保同一记录绝不同时运行两个计算循环，且抢占退出绝不向已恢复的 `execute` 抛出取消异常：

1. `execute(context)` 进入 `while (true)` 后，先把当前 `context` 记为 `run.latestContext`。
2. 若 `run.inFlightLoopFuture != null`，先 `await run.inFlightLoopFuture`（共享循环遇到抢占/暂停时**正常返回**，不向共享 Future 抛出抢占异常）。
3. 随后由当前 `execute(context)` 按自身状态与自身 `context.cancellationToken` 判定：
   - 若 `run.published` 为真，直接返回 `run.finalResult!`；
   - 若 `run.ended` / 终止性取消（`isTrueBackgroundTaskCancelReason(context.cancellationToken.reason)`） / 工程切换 / 输入基线过期 / `session.isDisposed`：调用安全取消辅助（仅当 `backgroundScheduler.job(jobId)?.status.isActive == true` 时调 `cancel(jobId)`）并由当前 `execute` 抛出 `ScheduledTaskCanceledException(context.job.jobId, ...)`；
   - 若仅当前 `execute` 自身的 `context.cancellationToken.isCanceled` 为真（导出抢占 `STOPPED` 或节流暂停 `PAUSED_BY_THROTTLE`）：不取消调度器任务、不发布，仅由该被抢占的旧 `execute` 抛出 `ScheduledTaskCanceledException(context.job.jobId, context.cancellationToken.reason ?? 'STOPPED')`；
   - 若当前 `execute` 令牌仍有效且尚未发布：同步创建并赋值 `run.inFlightLoopFuture = _runMixerLufsLoop(run)`，下一轮循环等待它。

共享计算循环 `_runMixerLufsLoop(run)`（退出前在 `finally` 中仅当仍是当前 Future 时清零 `run.inFlightLoopFuture = null`）：

1. 每个阶段前 `await Future<void>.microtask(() {})`，让界面先显示任务状态。
2. 检查本次记录是否已结束、终止性取消、工程或输入基线是否变化：若是，记录终止状态并**正常返回**（由外层 `execute` 安全取消并抛 `ScheduledTaskCanceledException`）。
3. 检查 `run.latestContext.cancellationToken`：若最新令牌因导出抢占（`STOPPED`）或节流暂停（`PAUSED_BY_THROTTLE`）失效，**正常返回**（不抛异常、不取消任务、不发布）；若调度器已恢复并写入新有效令牌，循环继续。
4. 第一阶段：若尚无混音阶段结果，使用 `run.latestContext` 上报阶段 `mixing_timeline_audio`，执行离线混音并存入本次记录（用单独布尔标记区分「混音已完成但返回空」与「尚未完成」；混音为空时跳过第二阶段）。
5. 第二阶段：若混音非空且尚无最终结果，使用 `run.latestContext` 上报阶段 `analyzing_two_pass_lufs`，按现有立体声交错方式计算两遍 LUFS（单声道仍复制第一声道），存入本次记录。
6. 第二阶段与最终发布之间不再让出执行权。发布前最后检查一次（含 `run.latestContext.cancellationToken`）。检查通过后，在同一个同步代码段内发布 `timelineMixBuffer`、`timelineMixAudibleTracks`、`timelineMixNote`、`mixerTwoPassBuffer`、`mixerTwoPassNote`，标记 `run.published = true` 并保存 `run.finalResult`，再调用一次 `status()`（为空时 `session.refreshUi()`）。混音为空时 `mixerTwoPassNote = timelineMixNote`，其余保留现有文案。
7. 使用 `run.latestContext` 上报 `reportProgress(1.0, stage: 'completed')` 并正常返回。

本任务虽复用 `highResProxy`，显式资源仍只有 CPU。用户导出活动期间，`background_scheduler.dart:1002-1005` 会让所有非导出任务以 `EXPORT_ACTIVE_DEGRADED` 等待；已暂停的用户导出不属于活动导出，沿用既有调度规则。

## 4. 一致性、冲突与生命周期

### 4.1 输入基线

不能只依赖 `session.audioAndExportFingerprint()`：它的专业数据部分排除了 `mixer` 和 `audioMixer`。也不能只依赖调度器的变更域：`ChangeDomain.audioGain`、`clipMute`、`audioTrackMuteSolo` 只使预渲染和导出失效。

发起时记录 JSON：
- `mixerTwoPassEnabled`、`mixerTwoPassTargetLufs`、`mixerTwoPassCeilingDbTp`
- `session.audioAndExportFingerprint()`
- `buildProgramAudioMixerSpec().toJson()`
- `nleDocument.toJson()`（覆盖片段增益效果、总线和路由）
- `session.professionalPanelPreview` 中的 `clips`、`trackKinds`
- 每条轨道的 `id`、`isAudioTrack`、`trackAudible`、`gainDb`，以及每个片段的 `id`、`trackId`、`startUs`、`endUs`、`durationUs`、`sourceInUs`、`rate`、`muted`、`gainDb`，以上保持原顺序
- `masterAudioBusId` 和每条音轨的 `trackBusId`

PCM 单独记录：`pcmLoader` 是否为空，以及 `pcm` 中每个条目的键和 `AudioBuffer` 的副本。`AudioBuffer` 构造函数复制声道，但 `planes` 仍可变，因此发布前除比较键集合和原对象身份外，还要逐采样比较原对象与副本。仅为发起时已加载的 PCM 保存副本，任务结束后释放。

不纳入基线：播放头和当前选中片段。

### 4.2 变化时的处理

- 在 `_onSessionProjectChanged()` 和 `_onSessionHistoryRestored()` 保留原有逻辑后，检查活动任务；输入基线变化或工程已切换时，取消活动任务。撤销和重做也按同样的输入比较处理。
- `setMixerTwoPassEnabled()` 和 `setMixerTwoPassTarget()`：在原有提交之前，先使活动任务失效并取消。关闭时最终提示保留原有的 `混音页两遍 LUFS 已关闭，保留手工增益`，取消收尾不得覆盖它。
- 公开同步 `evaluateTimelineMix()`，以及公开同步 `runMixerTwoPassLufs()` 在功能已开启时：执行前先使活动异步任务失效，再执行同步操作，以最后一次操作为准。私有异步计算路径不得触发这项失效。
- 直接替换 PCM 不一定广播工程变更，因此每个阶段和最终发布前仍重新比较基线。任务中心可能要到这些检查点才看到取消。
- 已完成并发布的结果也保留一份不含 PCM 副本的轻量工程基线（避免任务结束后长期占用音频内存；因此不广播工程变更的直接读取/原地修改 PCM 不会自动触发过期提示，需待下次工程变更或手动重跑）。后续工程变更、撤销重做或两遍设置变化使该基线不同时，将对应任务用 `markStale()` 标记为过期，并在混音页新增只读提示，说明上次两遍分析结果已过期，请重新分析。不自动重跑；切换草稿、关闭两遍 LUFS 或重新发起分析时清空过期提示标记。
- 所有取消路径（用户取消、输入过期、切草稿、设置变更、同步方法抢占）均通过统一安全取消辅助先校验 `backgroundScheduler.job(jobId)?.status.isActive == true` 再调用 `backgroundCoordinator.cancel(jobId)`，防止对已终态任务抛 `jobAlreadyTerminal`。

### 4.3 取消、过期与异常

- 用户从任务中心取消，或点击混音页新增的取消按钮：若仍是同一工程，且本次尚未发布，保留点击前的分析结果，设置 `mixerTwoPassNote = '两遍 LUFS 分析已取消'`。
- 输入过期：丢弃本次全部阶段结果，同工程下设置 `mixerTwoPassNote = '混音或素材已变化，两遍 LUFS 分析未发布，请重新分析'`。若是设置方法或同步方法主动使任务失效，由主动调用方写最终提示或结果，旧任务不得覆盖。
- 切换草稿或工程代次：不向新工程写入旧任务的结果和提示，并在仍能识别旧任务时取消它。
- `session.isDisposed`：静默丢弃，不调用 `status()` 或 `refreshUi()`。本切片不修改会话销毁函数；会话销毁本身不会立即通知该任务，任务在下一个检查点退出。
- 计算或调度异常：同工程且本次仍是当前任务时，按现有按钮行为清空 `mixerTwoPassBuffer`，设置 `mixerTwoPassNote = '混音页两遍 LUFS 失败：$error'` 并 `status()`。异步入口捕获异常，不产生未处理的异步错误。任务中心保持失败状态，不自动重试；闭包任务沿用既有限制，不能从任务中心直接重试或重跑，用户从混音页重新分析。

### 4.4 释放忙碌状态

协调器取消任务时，外层 Future 可能先结束。外层 `finally` 只在本次异步微任务和同步阶段都不会再发布后释放忙碌状态：用本次记录标记结束，旧的 `execute` 恢复后看到结束标记即退出。仅当 `_activeMixerLufsRun` 仍是本次记录时清空它。首次微任务之前就取消的任务同样进入此收尾。释放后若会话未销毁，调用 `session.refreshUi()`。

## 5. 界面与平台

- `d5-two-pass-run` 保留原位置、文案和样式。忙碌时 `onPressed: null`；点击使用 `unawaited(c.runMixerTwoPassLufsScheduled())`。
- 忙碌时在该按钮所在位置后新增一个 `TextButton`，Key 为 `d5-two-pass-cancel`，文案为 `取消两遍 LUFS 分析`，调用新增的 `cancelMixerTwoPassLufsScheduled()`。最小触控尺寸沿用 `EditingBayTokens.minTouch`。
- 忙碌时禁用独立的 `d5-timeline-mix` 按钮，避免用户手动混音与在途分析互相覆盖。控制器仍按第 4.2 节处理非按钮调用。
- 过期提示使用新增 Key `d5-two-pass-stale`。`Semantics(liveRegion: true)` 包在 `Text` 外层，并将 `Key('d5-two-pass-note')` 与 `Key('d5-two-pass-stale')` 保留在 `Text` 上，兼容既有文本查找。
- 任务归控制器所有。切换混音页或卸载面板不取消任务，用户可从后台任务中心继续查看或取消。
- 桌面三端（Windows、macOS、Linux）：统一 Dart 调度，输入为已加载的真实 PCM。
- Web：同一套代码，不使用 `dart:io` 或 Isolate；未注入 `pcmLoader` 时保留原提示。
- Android、iOS：若进入同一专业工作台混音页，使用同一异步入口；未注入 `pcmLoader` 时保留原提示。本切片不新增移动端专属入口。
- 以上均为代码路径设计，不代表真机验收。

## 6. 性能边界

本切片把混音和两遍响度分析拆成两个同步阶段，并在阶段之间让出执行权。每个阶段内部仍会占用当前线程，长工程仍可能出现卡顿；本次不宣称后台线程执行。PCM 副本会在任务期间增加内存占用。

## 7. 审核通过后的测试

1. T1：默认关闭时点击按钮，保留原提示且不入队。开启后通过 `d5-two-pass-run` 入队，核对任务类型、标题、CPU 资源、写锁、草稿和代次；计算必须在调度器放行后开始。
2. T2：异步结果与相同输入下同步方法的 LUFS 缓冲、混音缓冲和提示一致；工程 JSON 与 `undoDepth` 不变。覆盖静音、空 PCM、无加载器、采样率不一致。
3. T3：连续点击只产生一个任务；忙碌时两个分析按钮禁用。
4. T4：排队时取消，不计算；第一阶段后取消，不执行第二阶段。两种取消都不发布部分结果，按钮恢复。
5. T5：排队和两阶段之间分别修改目标响度、关闭功能、修改轨道增益、静音、撤销、替换 PCM 和原地修改 PCM，旧结果均不发布。关闭功能后提示保持关闭文案。
6. T6：切换草稿或会话销毁后，旧任务不写入；播放头移动不影响结果发布。
7. T7：用户导出期间任务等待，结束后完成；导出抢占或节流恢复时已完成阶段不重复计算；并覆盖「旧循环在微任务醒来因抢占退出与恢复后新 `execute` 等待同一共享 Future 重叠」窗口，断言恢复任务继续完成（`completed`）而非误判失败。
8. T8：调度初始化异常和计算异常显示失败提示，忙碌状态恢复。完成后再修改混音，任务中心标记过期并显示过期提示。
9. T9：390×844 与 1280×800 下混音页无溢出，原有 Key 均存在。组件测试不使用 `Future<void>.delayed(Duration.zero)`。
10. 回归：原样运行 `test/capability_d5_audio_20261228_test.dart`、`test/group_b_audio_pec_20261228_test.dart`，以及带 `LD_LIBRARY_PATH=/tmp/sqlite-3541-step5` 的 `test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart`；对三个改动文件运行 `flutter analyze`。

## 8. 四方审核重点

- **字幕导出**：与其他后台任务共用调度器时，不影响字幕任务；变更范围不涉及字幕。
- **音频**：混音与两遍 LUFS 数值、静音和缺失 PCM 的提示与原同步方法一致。
- **跨端**：Web 安全、工程切换隔离、取消与抢占区分。
- **美术设计**：复用混音页现有布局，忙碌、取消、失败和过期状态清楚可辨。
