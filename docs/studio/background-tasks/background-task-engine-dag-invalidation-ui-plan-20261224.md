# 后台任务真实执行层、叠加依赖 / 互斥 / 失效重跑与统一任务中心 工程规划（R1）

- 对应需求：用户 `[t619u]` 第 4 项「后台任务是怎么设计的，哪些功能接入了，不同功能叠加的先后顺序，是否应该互斥，谁先谁后，先做的效果调整了，是不是还得重新跑，这些情况都考虑了吗，另外是不是还得有个界面，可以看到进度，可以进行管理？」
- 基线：`feat/studio-foundation-20261125` @ `7c7a5eca`（PEC G52 合入后）
- 分支：`jiujiu/background-task-engine-plan-20261224`（独立克隆 `/workspace/studio-bg-tasks-plan-20261224`，push 已禁用）
- 性质：**纯文档 R1 规划**，只新增本文；不改任何生产代码、测试、`native/`、`schemas/`、`LICENSE.core`、`docs/implementation/`，不改 SQLite `user_version=9`
- 关联规划：事务化 Undo / Redo R1（`b6bb903b`）、Agent 时间线能力路由 R1（`6615a654`）、跨端工程互通 R1（`f4e21671`）。后台任务的失效传播依赖「工程发生了哪些改动」，与 Undo R1 的事务日志 / 修订号天然同源；本规划在 U1 合入前以「文档修订号 + 变更监听」过渡，U1 合入后改为订阅事务提交事件。
- 流程：按 `docs/studio/DEVELOPMENT-PROCESS.md` 四步（规划设计 → 审核优化 → 编码 → 测试），本文属第一步，送字幕导出 / 音频 / 跨端 / 美术设计四方审阅，4/4 后按 B1 → B2 → B3 → B4 进入各切片先红后绿编码。

---

## 1. 背景与目标

用户的五个问题逐一回答（结论，细节见 §2–§4）：

| # | 用户问题 | R1 结论 |
|---|---|---|
| 1 | 后台任务是怎么设计的？ | 现状只有一个**纯状态机**调度器 `BackgroundMediaJobScheduler`（排队 / 运行 / 暂停 / 完成 / 失败 / 取消，按优先级与播放头距离排序，按播放 / 空闲 / 电量 / 温度 / 磁盘信号决定并发），**没有任何执行器**：状态变成 `running` 后不会真的跑任何东西，生产代码也从未调用它的 `updateProgress` / `complete` / `fail` / `cancel`。R1 设计在其上补「真实执行层」`BackgroundTaskCoordinator` + `BackgroundTaskRunner`。 |
| 2 | 哪些功能接入了？ | **接入调度器的真实功能为 0**。工作台只往里塞了 3 个 `demo.*` 假作业用来演示「播放中暂停 / 空闲恢复」。高分代理、智能预渲染、缩略图条、音频波形、本地 ASR、本地 AI 推理、导出渲染 7 类都在调度器之外各自跑（按钮触发、同步等待或单任务互斥）。R1 给出 7 类接入清单与适配方式（§3.1）。 |
| 3 | 叠加先后顺序、是否互斥、谁先谁后？ | 现状**没有依赖（DAG），没有跨功能互斥**，只有 4 档优先级与全局并发上限；AI 工作台自身是「同一时刻只允许一个 AI 动作」（`AI_ACTION_IN_PROGRESS`）。R1 设计 `dependsOn` 依赖图 + 资源槽位池（`cpuDecodeEncode` / `gpuOrNeural` / `diskIo` / `playbackExclusive` / `exportExclusive`）+ 同片段写锁（§3.3、§3.4）。 |
| 4 | 先做的效果调整了，是不是还得重新跑？ | **是，但现状没有做到**：`staleExportJobIds` 只有读取与删除、从未写入；`SmartRenderCache.invalidate` 只有测试调用、零生产调用；预渲染区段是写死的两段演示数据。R1 设计「上游依赖指纹链 + 时间线脏区间」向下游传播失效，并按成本分三类决定自动重跑、空闲重排或用户确认重跑（§3.5）。 |
| 5 | 是不是还得有个界面看进度、做管理？ | **需要**。现状是三条零散演示条（智能预渲染条、后台空闲调度条、导出任务条），没有统一进度与管理入口。R1 设计页内统一任务中心面板（零弹窗、`EditingBayTokens`、`>= 48×48dp`、390×844 / 短横屏不溢出）（§3.6）。 |

目标：把「纯状态机 + 演示数据」升级为**可真实执行、可依赖排序、可互斥、可失效重跑、可统一查看与管理**的后台任务系统，同时不破坏既有导出队列契约与全部红线（§6）。

## 2. 主线 `7c7a5eca` 实码现状核对

> 说明：`SmartRenderCache` / `CacheFingerprint` 实际位于 `packages/studio_interchange/lib/src/render/smart_render_cache.dart`，不在 `studio_document`。

### 2.1 调度器：纯状态机，无执行层

| 事实 | 位置 |
|---|---|
| 作业状态 6 种：`queued / running / paused / completed / failed / canceled` | `packages/studio_media_cache/lib/src/scheduler/background_job.dart:11–17` |
| 4 档优先级：`playheadDirtyPrerender` > `selectedHighResProxy` > `projectBackgroundProxy` > `remotePrerender` | `packages/studio_media_cache/lib/src/scheduler/media_job_priority.dart:11–22` |
| 排序：优先级 → 距播放头距离 → 入队序号 | `background_job.dart:327–343`（`compareBackgroundMediaJobs`） |
| 同指纹活跃作业去重（`EnqueueResult.deduplicated`） | `background_scheduler.dart:103–108`、`124–185` |
| `applySignals` 按信号重排并发；`_rebalance` 只改状态，不启动任何工作 | `background_scheduler.dart:116`、`445–502` |
| 空闲节流策略：空闲并发 2、播放并发 0、空闲恢复 5 秒、低电 20%、较热降到 1、磁盘预算 | `idle_throttle_policy.dart:182–190`；判定 `257–310` |
| 节流原因（含中英文说明，可直接用于 UI）：`PLAYBACK_ACTIVE`、`WAITING_IDLE_WINDOW`、`LOW_BATTERY`、`THERMAL_THROTTLED`、`THERMAL_FAIR_REDUCED`、`INSUFFICIENT_DISK_BUDGET` | `idle_throttle_policy.dart:30–38` |
| **没有** `dependsOn`、重试、`stale` 标记；全目录检索 `dependsOn|retry|attempt` 为 0 命中 | `packages/studio_media_cache/lib/src/scheduler/` |
| 调度器目录声明 Web-safe，不 import `dart:io` | `scheduler.dart:1–2`、`background_job.dart:1–2` |
| 生产代码中唯一使用调度器的是工作台会话；其余只有调度器自身与其测试 | `rg BackgroundMediaJobScheduler` 命中 `workbench_session.dart`、调度器源码与 `background_scheduler_test.dart` |

### 2.2 工作台：3 个 demo 作业 + 写死时间 + 模拟播放开关

| 事实 | 位置 |
|---|---|
| 会话持有 `backgroundScheduler = BackgroundMediaJobScheduler()`，只有状态，没有执行器 | `packages/studio_editor_ui/lib/workbench_session.dart:349–350` |
| `seedDemoBackgroundSchedulerJobs` 写入 `demo.prerender.dirty.near` / `demo.proxy.selected` / `demo.proxy.project` 3 个假作业 | `workbench_session.dart:419–463`（指纹在 `435`、`444`、`453`） |
| 信号写死 `DateTime.utc(2026, 12, 3, 10, 0, 0)`，电量 80、充电中、温度正常、磁盘 8 GiB | `workbench_session.dart:420`、`466`；信号块 `421–431`、`470–479` |
| 「播放中」来自模拟开关 `backgroundSchedulerSimPlaying`，不是真实播放状态 | `workbench_session.dart:351`、`413–417` |
| 生产代码从未调用 `backgroundScheduler.updateProgress / complete / fail / cancel` | `rg` 生产目录 0 命中 |

### 2.3 7 类功能都在调度器外各自跑

| 功能 | 现状 | 位置 |
|---|---|---|
| 高分代理转码 | 按钮直接 `await proxyTranscoder.transcode(...)`，用 `proxyBusy` 标记，不经调度器 | `workbench_session.dart:544`（`generateDemoHighResProxy`），转码调用约 `610`，取消结果判断 `615` |
| 智能预渲染 | 按钮触发 `runDirtyPreRenders`；区段来自 `seedDemoPreRenderSegments` 写死的 `demo-seg-1` / `demo-seg-2`（0–1000ms / 1000–2000ms）；不可用平台「本地标记示例缓存」 | `workbench_session.dart:514–542`、`634` 起；`TimelinePreRenderPlanner` 在 `packages/studio_media_cache/lib/timeline_prerender.dart:127`，执行端口 `PreRenderExecutorPort` 在 `:300`，`UnavailablePreRenderExecutor` 在 `:310` |
| 缩略图条（filmstrip） | 时间线按需通过 `FilmstripCachePort.read` 读取；实现为内存缓存与 FFmpeg 提取器，无后台队列、无进度 | `pro_timeline_editor.dart:129`、`137`、`509`；端口 `packages/studio_media_cache/lib/studio_media_cache.dart:79`、`83`；`studio_media_cache_io.dart:76` |
| 音频波形 | 由外部注入 `audioPeaks` 映射或 `WaveformPeakCachePort`，无后台队列 | `pro_timeline_editor.dart:18–32`（`AudioWaveformPeaks`）、`130`；端口 `studio_media_cache.dart:221`、`225`；`studio_media_cache_io.dart:128` |
| 本地 ASR / AI 推理 | `EditorAiActionController` 单任务：已有动作运行时再次触发直接拒绝 `AI_ACTION_IN_PROGRESS`；支持取消令牌 `cancelled`，无排队、无依赖 | `packages/studio_editor_ui/lib/ai_workbench_actions.dart:22`、`86–92`、`116` 起、`149–157`、`210` |
| 本地 AI 运行时绑定 | `LinuxEditorAiActionRunner` 绑定 `asrSubtitles`、`audioStemSplit`、`imageSmartMask`、`imageCutout`、`imageInpaint`、`superResolution`、`videoMaskTracking`、`tts`、`voiceClone`、`localAgent`、`localMusicGeneration`、`offlineMultimodalIngest`；`localSfxGated` 诚实拒绝（V-017 gated） | `apps/studio_demo/lib/linux_ai_action_runner.dart:55`、`119–163`（`asrSubtitles` 在 `:135`） |
| 导出渲染 | 独立队列 `RenderQueueManager`（含 `maxAttempts` 重试、暂停 / 恢复 / 取消 / 重试、监听器），由 `ProfessionalWorkbenchController` 持有并驱动 | `packages/studio_interchange/lib/src/render/render_queue.dart:17`、`92`、`120–166`、`279–294`；`professional_workbench_controller.dart:215`、`1809` 起 |
| 跨端计算调度 | `ComputeSessionMultiWorkloadScheduler` 只做同会话多工作负载的优先级与远端槽位分配（`critical/high/normal/background`），与本地后台调度器互不相通 | `packages/studio_peer_ui/lib/compute_session_multi_workload_scheduler.dart:1–14`、`27`、`143` |

### 2.4 失效与过期：有字段、有方法，但没有闭环

| 事实 | 位置 |
|---|---|
| `staleExportJobIds` 声明 | `workbench_session.dart:915` |
| 只在导出条「删除任务」时 `remove`，以及展示「工程已改，需重新入队」 | `packages/studio_editor_ui/lib/export_rail_taskbar.dart:56`、`81–82`、`443` |
| **从未有任何地方 `add`**，所以该提示在真实使用中不会出现 | 全仓 `rg staleExportJobIds` 仅上述 4 处 |
| `CacheFingerprint.compute` 对源内容、效果、参数、导出配置计算确定性指纹 | `packages/studio_interchange/lib/src/render/smart_render_cache.dart:12–23` |
| `SmartRenderCache.invalidate(range, fingerprint)` 按区间裁剪脏段、保留未变尾部 | `smart_render_cache.dart:195–222`；唯一调用在测试 `packages/studio_interchange/test/smart_render_cache_test.dart:83` |
| 会话持有 `SmartRenderCache()`，导出路径只读查询 / 命中 | `professional_workbench_controller.dart:216`、`1854`、`1886`、`1907`、`2183` |

### 2.5 零散 UI 条

| UI | 位置 | 挂载 |
|---|---|---|
| `SmartPreRenderStatusBar`（智能预渲染示例绿 / 红计数） | `packages/studio_editor_ui/lib/proxy_prerender_workbench_bar.dart:62` | `desktop_workbench_shell.dart:1321` |
| `BackgroundIdleSchedulerStatusBar`（含「模拟播放中 / 模拟空闲」「种子」「刷新」按钮） | `proxy_prerender_workbench_bar.dart:124`，模拟开关 `:150–156`，种子按钮 `:161` | `desktop_workbench_shell.dart:1322` |
| `PlaybackPerfHudStrip`（显示「播放中暂停 / 空闲可跑」与待跑数） | `playback_perf_hud_strip.dart:43–45`、`151` | `desktop_workbench_shell.dart:1320` |
| `ProfessionalTaskBar`（仅渲染队列进度） | `export_rail_taskbar.dart:402` | `desktop_workbench_shell.dart:219` |
| AI 工作台 Run / Cancel | `ai_workbench_actions.dart:311` 起、`470` | `shell_panel_host.dart:14` 等 |

### 2.6 缺口小结

1. 调度器没有执行层，也没有被任何真实功能使用；
2. 没有依赖图、没有资源互斥、没有重试、没有 `stale`；
3. 工程改动不会让任何后台产物或导出任务失效；
4. 运行信号是写死的 demo 信号；
5. 没有统一的进度与管理界面。

## 3. 统一后台任务架构设计

### 3.1 接入清单（7 类）

| 类别 | 任务种类 `BackgroundTaskKind` | 默认优先级（沿用 / 扩展 4 档语义） | 资源槽位 | 成本档 | 执行适配 |
|---|---|---|---|---|---|
| 1 高分代理转码 | `highResProxy` | `selectedHighResProxy` / `projectBackgroundProxy` | `cpuDecodeEncode` + `diskIo` | 中 | 包装现有 `proxyTranscoder` |
| 2 智能预渲染 | `smartPreRender` | `playheadDirtyPrerender`（脏区）/ 新增 `projectPreRender` | `cpuDecodeEncode` + `diskIo` | 轻（播放头附近）/ 中（全工程） | 包装 `PreRenderExecutorPort`；结果写入 `SmartRenderCache` |
| 3 缩略图条 | `filmstrip` | 新增 `timelineVisualCache` | `cpuDecodeEncode`（低并发） | 轻 | 包装 `FfmpegFilmstripExtractor` |
| 4 音频波形 | `waveform` | `timelineVisualCache` | `cpuDecodeEncode`（低并发） | 轻 | 包装 `FfmpegWaveformPeakExtractor` |
| 5 本地 ASR | `localAsr` | 新增 `localAiInference` | `gpuOrNeural` + `cpuDecodeEncode`（抽音） | 中 | 包装 `EditorAiActionRunner` 的 `asrSubtitles` |
| 6 本地 AI 推理 | `aiStemSplit / aiCutout / aiInpaint / aiSuperResolution / aiMaskTracking / aiTts / aiMusic / aiIngest` 等 | `localAiInference` | `gpuOrNeural` | 中～高 | 包装对应 capability 绑定；`voiceClone` 仍受同意账本约束，`localSfxGated` 保持诚实拒绝 |
| 7 导出渲染 | `exportRender` | 新增 `exportRender`（用户显式发起，高于后台缓存类） | `exportExclusive` + `cpuDecodeEncode` + `diskIo` | 高 | **镜像** `RenderQueueManager`：导出仍只由 `RenderQueueManager` 管理与执行，任务中心通过监听器只读展示并转发暂停 / 恢复 / 取消 / 重试到既有接口，不改其状态机与既有导出契约 |

新增优先级只追加在枚举末尾或通过「任务种类 → 调度权重」映射实现，**不改变既有 4 档的相对顺序与 `wireName`**，避免破坏调度器既有测试与规范 JSON。

### 3.2 真实执行层

```
工程改动 / 用户操作 / 空闲信号
        │
        ▼
BackgroundTaskCoordinator（纯 Dart，Web-safe）
  ├─ BackgroundMediaJobScheduler（状态机：排队、节流、优先级、去重）
  ├─ 依赖图 dependsOn（DAG + 环检测 + 上游失败传播）
  ├─ ResourcePool（槽位互斥、同片段写锁）
  ├─ RetryPolicy（指数退避，默认最多 3 次；取消 / 失效不重试）
  ├─ InvalidationEngine（上游指纹链 + 脏区间，见 §3.5）
  └─ BackgroundTaskRunner 注册表：kind → runner
          │
          ▼
各平台真实执行适配（Linux/桌面：FFmpeg / 本地 AI 运行时；Web：诚实返回不可用）
```

- `BackgroundTaskRunner` 接口：`Future<BackgroundTaskResult> run(BackgroundTaskContext ctx)`，`ctx` 提供 `CancellationToken`、`onProgress(double, {String? stage})`、输入指纹与输出目录；取消后必须清理半成品输出。
- 协调器在 `_rebalance` 选出 `running` 后**真正启动** runner；runner 回调进度 → `updateProgress`，成功 → `complete`，失败 → 按重试策略回到 `queued` 或 `fail`。
- 运行信号改为真实来源：`isPlaying` 取工作台真实播放状态；`lastActivityAt` 取真实用户交互；电量 / 温度在无法获取的平台（如桌面 Linux）诚实标记 `unknown` 并按「不限制」处理，不伪造数值；磁盘预算取真实可用空间（IO 端）或诚实缺省。删除写死的 `2026-12-03`。
- 暂停语义：runner 支持「协作式暂停」（在片段 / 分块边界检查）时暂停即挂起；不支持时暂停等价于取消并在恢复时按同指纹重新入队，UI 诚实标注「暂停后从头重跑」。
- 持久化：任务队列默认仅会话内存；是否跨重启恢复留待 B3 之后评估，**不为此改 `user_version=9` 或 schema**。

### 3.3 叠加先后顺序（DAG 依赖）

| 上游 | 下游 | 说明 |
|---|---|---|
| 源媒体导入 / 校验（探测、内容哈希） | `highResProxy`、`filmstrip`、`waveform` | 未校验或哈希未知的源不生成缓存 |
| 源音频 / `aiStemSplit` 分轨结果 | `localAsr` | 若用户选择「对分离后人声识别」，ASR 依赖分轨任务完成 |
| 前置效果：`aiCutout` / `aiInpaint` / `aiSuperResolution` / 去噪 / `aiMaskTracking` / `aiStemSplit` | `smartPreRender`（脏区） | 预渲染必须使用前置效果的最终产物 |
| `smartPreRender`（对应区间） | `exportRender` | 导出可复用有效预渲染段；缺失或过期段由导出自行渲染，导出**不强等**预渲染 |
| `aiTts` / `localMusicGeneration` 产物落盘 | `waveform`、`smartPreRender` | 新音频产物视为新媒体源 |

规则：
- `dependsOn` 只能引用已登记任务；入队时做环检测，发现环返回 `TASK_DEPENDENCY_CYCLE` 并拒绝；
- 上游未完成 → 下游保持 `queued` 且原因 `WAITING_DEPENDENCY`；上游失败 / 取消 → 下游标记 `blockedByDependency`（不自动执行），UI 提供「重试上游」；
- 同一依赖链按拓扑序执行；无依赖关系的任务按优先级与播放头距离排序。

### 3.4 跨功能互斥（资源池与写锁）

| 槽位 | 默认容量（云端 Linux CPU 口径，可配置） | 规则 |
|---|---|---|
| `playbackExclusive` | 播放即占用 | 播放期间后台重任务（代理、全工程预渲染、AI、导出）暂停；播放头附近轻量脏区预渲染默认也暂停（沿用 `playbackConcurrency = 0`）；空闲满 5 秒恢复 |
| `cpuDecodeEncode` | 2（导出运行时降为 1） | 代理、预渲染、缩略图、波形、导出共享 |
| `gpuOrNeural` | 1 | 本地 AI 推理互斥，避免内存峰值叠加；桌面 CPU 推理同样占此槽 |
| `diskIo` | 2 | 大文件读写限流；磁盘预算不足按既有 `INSUFFICIENT_DISK_BUDGET` 暂停 |
| `exportExclusive` | 1 | 同一时刻只跑一个导出；导出期间低优先级预渲染 / 代理 / AI 降级或暂停，导出结束恢复 |

- 同片段 / 同时间区间写锁：会对同一片段产物或同一缓存区间写入的任务互斥（例如同一片段的 `aiCutout` 与该片段脏区预渲染），读类任务（缩略图、波形读取源媒体）不互斥；
- 跨端：`remotePrerender` 继续遵守 XD10 调度与 `directRtcAvailable == false` 的诚实口径，本地资源池不替远端分配槽位，只在本地登记其依赖与状态；
- 资源不足时任务保持 `queued` 并记录原因（如 `RESOURCE_BUSY:gpuOrNeural`），UI 展示等待原因。

### 3.5 前置效果调整后的失效与重跑

**上游依赖指纹链**：每个任务产物记录 `outputFingerprint = H(kind, sourceContentHash, upstreamOutputFingerprints..., 相关效果参数, 区间)`，复用 `CacheFingerprint.compute` / `TimelinePreRenderPlanner.fingerprint` 的确定性口径。

**变更 → 脏区间**：工程提交（U1 合入前为文档修订变化 + 会话变更监听；U1 合入后订阅事务提交）映射为受影响片段集合与时间区间，例如：片段裁剪 / 移动 / 变速、效果参数、遮罩与遮罩 transform 关键帧、转场、字幕样式（不烧录，仅影响预览 / 字幕交付，不影响视频缓存）、音轨增益 / 关键帧、前置 AI 结果替换。

**传播**：
1. 源或前置效果变化 → 该片段所在区间的 `smartPreRender` 段失效，调用 `SmartRenderCache.invalidate(range, ...)`（首次接入生产调用）；
2. 片段区间变化 → `filmstrip` / `waveform` 中与该源相关的缓存按源指纹判断：源内容未变只重算可见区间映射，源内容变才重新提取；
3. 上游 AI 产物指纹变化 → 依赖它的预渲染与导出判定过期；
4. 任何影响最终画面 / 声音的变化 → 已排队或已完成但未交付的导出任务标记过期。

**分类重跑策略**：

| 档位 | 任务 | 策略 |
|---|---|---|
| 轻量 / 可重建 | `filmstrip`、`waveform`、播放头附近 `smartPreRender` 脏区 | 自动取消过时的在跑任务（取消令牌），按新指纹重新入队；同指纹去重 |
| 中等本地计算 | `highResProxy`、全工程预渲染、本地 ASR / AI 推理 | 标记 `stale`，默认在空闲时自动重排；可配置为「仅一键重跑」；**AI 结果若已被用户确认写回工程，不自动覆盖**，只标记「上游已变，结果可能过期」 |
| 导出 / 高成本 | `exportRender` | **绝不静默自动重跑**；真实 `staleExportJobIds.add(jobId)`，导出条与任务中心显示「工程已改动，需重新入队」，由用户确认后重新入队 |

撤销 / 重做：若 undo 使指纹回到某个已有有效产物的指纹，直接复用该产物并清除 `stale`，不重复计算。

### 3.6 统一任务中心管理界面（Task Center）

- **入口**：桌面端底栏 `ProfessionalTaskBar` 位置扩展为「任务中心」入口并显示总进度与运行数；窄屏（`< 600dp`）在底部工具区提供入口。展开为**页内面板**（桌面右侧 / 底部抽屉，窄屏底部抽屉），零弹窗。
- **视觉**：严格使用 `EditingBayTokens`（`packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart:93`，`minTouch` 在 `:113`），`package:material_ui/material_ui.dart`，所有可点击控件 `>= 48×48dp`，配中文 `tooltip` / `Semantics`；390×844 竖屏、844×390 短横屏不溢出。
- **筛选**：运行中 / 排队中 / 已暂停 / 过期需重跑 / 失败 / 已完成（含已取消）。
- **每行展示**：任务类型与中文标题、目标片段或时间区间、依赖关系（「等待：人声分离」）、实时进度条与阶段、已耗时与剩余估算（无可靠估算时显示「估算中」）、暂停 / 等待原因（复用 `SchedulerThrottleReason.messageZh`，如「正在播放，后台作业已暂停或降并发」「设备较热，已降低后台并发」）。
- **操作**：单任务暂停、恢复、取消、重试、置顶 / 调整优先级、重跑过期任务；批量暂停全部、恢复全部、取消全部、清理已完成、一键重跑全部过期（导出类除外，导出需逐条确认）。
- **诚实状态**：平台不支持的执行器（如 Web 无 FFmpeg）显示「当前平台不可用」，不显示虚假进度；导出任务行只读镜像 `RenderQueueManager`，操作转发到既有接口。
- **收口零散条**：`SmartPreRenderStatusBar` 与 `BackgroundIdleSchedulerStatusBar` 的演示按钮（模拟播放、种子 demo）移除或改为任务中心的真实状态摘要；保留 `ui_batch53_*` 等既有测试所依赖的诚实展示，若需调整测试断言须在 B4 规划中逐条列出并经四方复测。

## 4. 分片规划

每个切片独立分支、基于当时最新主线、先红后绿 TDD、四方复测 4/4 后由啾啾核验合入 `feat/studio-foundation-20261125`。

### 4.1 B1：调度器扩展与真实执行层核心（纯 Dart，Web-safe）
- `BackgroundMediaJobRequest` / `BackgroundMediaJob` 增加可选 `dependsOn`、`kind`、`attempt`、`stale` 元数据（向后兼容，缺省为空）；
- 调度器：依赖未满足不进入 `running`；环检测；上游失败传播 `blockedByDependency`；
- `ResourcePool` 槽位与同片段写锁；`RetryPolicy` 指数退避；
- `BackgroundTaskCoordinator` + `BackgroundTaskRunner` 接口 + 取消令牌 + 进度回调；用假 runner 测试；
- 边界：只改 `packages/studio_media_cache/lib/src/scheduler/` 与新增协调器文件及其测试；不碰 UI。

### 4.2 B2：失效传播与 `staleExportJobIds` 闭环
- 上游指纹链与脏区间计算；工程改动 → 失效传播；首次生产调用 `SmartRenderCache.invalidate`；
- 导出任务过期时真实写入 `staleExportJobIds`；导出重新入队后清除；
- 用真实播放状态替换 `backgroundSchedulerSimPlaying` 模拟信号，接入真实空闲计时；
- 预渲染区段由真实时间线生成，替换 `seedDemoPreRenderSegments` 的演示来源（保留不可用平台的诚实降级）。

### 4.3 B3：首批真实功能接入执行器
- 接入高分代理、智能预渲染、缩略图、波形、本地 ASR / AI 推理；AI 接入保持 `voiceClone` 同意约束与 `localSfxGated` 拒绝；
- 导出以镜像方式接入任务中心数据源，不改 `RenderQueueManager`；
- 移除工作台 3 个 `demo.*` 假作业与写死的 `2026-12-03` 时间；
- Linux 桌面真实执行，Web 诚实不可用。

### 4.4 B4：统一任务中心管理界面
- 页内任务中心面板、筛选、进度、原因、单任务与批量操作；
- 收口零散演示条；
- 桌面 1280×800、390×844、844×390 可视化交互测试（真实点击筛选、暂停、恢复、取消、重试、重跑）。

## 5. 测试矩阵（TDD）

| 切片 | 关键用例 |
|---|---|
| B1 | 依赖未完成的下游不运行；环被拒绝 `TASK_DEPENDENCY_CYCLE`；上游失败 → 下游 `blockedByDependency`；`gpuOrNeural` 同时只跑 1 个；同片段写锁互斥；播放中重任务暂停、空闲 5 秒恢复；导出运行时后台降级；失败按指数退避重试至上限后 `failed`；取消后不重试；取消令牌触发 runner 清理；既有调度器测试全绿，既有 4 档优先级与 `wireName` 不变；调度目录不 import `dart:io` |
| B2 | 修改片段效果 → 对应区间预渲染段失效且未变尾部保留；上游 AI 产物变化 → 下游过期；源未变的裁剪不重新提取波形；改动后已排队导出写入 `staleExportJobIds` 且导出条显示「工程已改，需重新入队」；导出过期不自动重跑；undo 回到旧指纹复用产物；轻量任务自动取消并按新指纹重入队；中等任务标记 `stale` |
| B3 | 代理 / 预渲染 / 缩略图 / 波形 / ASR 真实入队并产生进度与完成；依赖链「分轨 → ASR」「前置 AI → 预渲染」按序执行；AI 并发受 `gpuOrNeural` 限制且不再依赖单一 `AI_ACTION_IN_PROGRESS` 拒绝（或保持该拒绝为 UI 层可选策略，由审阅决定）；无 `demo.*` 作业；无写死 `2026-12-03`；Web 端诚实不可用；`RenderQueueManager` 既有测试全绿 |
| B4 | 各筛选显示正确集合；进度与原因文案正确；暂停 / 恢复 / 取消 / 重试 / 置顶 / 重跑过期真实生效；批量操作；导出过期需逐条确认；触控 `>= 48×48dp`；390×844 与 844×390 无溢出；零弹窗 |

所有结果只按**云端 Linux CPU 本机口径**报告；真机、移动端电量 / 温度、付费接口与商店发行验收不标通过。

## 6. 红线与边界

- 零触碰付费 API、零下载大模型权重；本地 AI 只复用已安装的本地运行时，缺失时诚实不可用；
- 零字幕烧录：字幕与标记不进入 MP4 或预览；字幕变化不触发视频缓存重算；
- 零改 `schemas/project.schema.json`、SQLite `user_version=9`、`native/`、`LICENSE.core`、`docs/implementation/`、冻结测试；
- 不破坏 `RenderQueueManager` 既有导出队列契约与状态机；导出过期只标记、由用户确认重跑；
- 不打开既有关闭 / 受限项：`voiceClone` 同意约束、`localSfxGated`（V-017）、视频 / 字幕轨静音 solo 准入拒绝、`syncLock`；
- 跨端 `directRtcAvailable == false` 诚实口径不变；Web 保持低优先级，不删也不标通过；
- `studio_media_cache` 调度与协调核心保持纯 Dart Web-safe；
- 不推送规划分支；不合并 main。

## 7. 待四方审阅的问题

**字幕导出**
1. 本地 ASR 作为后台任务完成后写回字幕时，是否同意继续复用 `SetCaptions(automatic: true)` 的手改保护（不覆盖 `manualFields`），并且 ASR 任务因上游变化重跑时同样不得覆盖手改？
2. 是否同意「字幕 / 字幕样式变化不触发视频预渲染与导出缓存失效」（零烧录前提），只影响字幕交付类任务？

**音频**
1. 波形提取、分轨与 ASR 的依赖顺序（分轨 → ASR）是否合理？音频增益 / 音量关键帧变化是否应使波形缓存失效，还是波形只依赖源内容、增益只在绘制时应用？
2. 播放期间后台任务暂停是否会影响音频预览的实时性（例如暂停粒度、恢复时机），`playbackConcurrency = 0` 是否继续作为默认？

**跨端**
1. `remotePrerender` 与本地资源池的关系：是否同意本地只登记远端任务依赖与状态，不替远端分配槽位？
2. 相对路径 / 归档（跨端工程互通 R1）打开工程后，后台缓存是否按内容哈希而非绝对路径建指纹，以保证搬迁后缓存可复用？

**美术设计**
1. 任务中心入口位置（桌面底栏扩展 vs 右侧面板）与窄屏底部抽屉方案是否符合工作台视觉规范？
2. 状态色建议：运行中 `statusInfo`、过期需重跑 `statusWarn`、失败 `statusError`、已完成默认色，是否合适？
3. 三条零散演示条收口为任务中心摘要时，是否需要保留 HUD 中的「播放中暂停」简短提示？

**共同**
1. 中等任务默认「空闲自动重排」还是「仅一键重跑」？
2. 新增任务优先级采用追加枚举还是「任务种类 → 权重」映射，以保持既有 4 档顺序不变？
3. AI 任务接入队列后，`AI_ACTION_IN_PROGRESS` 单任务拒绝是否改为排队？

## 7.5 R2 补全：剪映「前台剪辑优先」交互与行为对齐明细（2026-12-24）

依据用户 `[t623u]`、`[t624u]` 要求及四方 R1 审阅共识，将后台任务调度与任务中心的剪映交互细则固化为 B2–B4 验收标准：

| 维度 | 剪映行为习惯 | 本后台任务规划对应细则 |
| --- | --- | --- |
| 前台播放优先不抢资源 | 剪映预览播放时优先保障流畅播放与音频不卡顿，后台重任务让路 | `playbackConcurrency = 0`（播放期默认暂停后台重任务，空闲 5 秒自动恢复），导出期降低后台并发，并输出单行中文 HUD 节流摘要（不弹窗打断） |
| 修改效果后的克制重算 | 调色/改效果时波形不重提、改字幕不重算视频缓存、AI 重任务不静默抢算力 | 轻量任务（缩略图/波形）自动取消并按新指纹重入队；中等任务（代理/智能预渲染/ASR/分轨/抠像等）默认标记 `stale` + 一键重跑，不静默打断前台；`audioGain` 不失效波形、`captionTextOrStyle` 不失效视频缓存 |
| 导出防误导与明确确认 | 导出排队期间工程被改，明确提示工程已变动，需用户确认重排而不擅自重导 | 工程改动后写入 `staleExportJobIds`，导出状态条展示「工程已改，需重新入队」与一键重入队按钮，永不静默自动重跑导出 |
| 撤销复用缓存 | 撤销回修改前状态时直接复用既有缓存，避免无意义重复渲染 | 任务缓存指纹按内容/依赖哈希索引，Undo 回到旧指纹直接命中复用 |
| 任务中心入口与视觉克制 | 平时在顶/底栏仅显示轻量胶囊进度条，点开后页内抽屉查看队列与管理 | 桌面端 `ProfessionalTaskBar` 轻量状态胶囊 + 页内展开抽屉，窄屏页内底部抽屉；使用 `EditingBayTokens`、`>= 48×48dp` 触控热区、零弹窗；移除工作台假 `demo.*` 演示作业 |

## 8. 修改记录（R1–R2）

- 2026-12-24 R1：首版。基于主线 `7c7a5eca` 实码核对，确认调度器为纯状态机、真实功能接入为 0、工作台仅 3 个 `demo.*` 假作业与写死 `2026-12-03` 信号、`staleExportJobIds` 从未写入、`SmartRenderCache.invalidate` 零生产调用、UI 为三条零散演示条；提出 B1–B4 分片与 7 类接入、DAG 依赖、资源池互斥、上游指纹链失效与分类重跑、统一任务中心设计。
- 2026-12-24 R2：依据用户 `[t623u]`、`[t624u]` 与四方 R1 共识，增补 §7.5「剪映前台剪辑优先交互与行为对齐明细」，将播放让路、轻量自动重算/中等标 `stale` 一键重跑/导出不静默重跑、波形与字幕零误失效、Undo 指纹复用及轻量胶囊+页内抽屉交互固化进规划文档。
