# PEC G54 纯文档规划 R1：实时播放与预览 / 导出一致性（产品工作台连续播放、拖拽跟帧、音画同步、丢帧与代理路径，2026-12-24 Asia/Shanghai）

> **For agentic workers:** 编码阶段按任务逐项先红后绿推进，步骤使用 `- [ ]` 复选框。本规划须经 Studio开发 四方 4/4 审阅通过后方可基于最新主线开工。
>
> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：规划工作区 `/workspace/studio-pec-live-playback-plan-20261224`（由 `/workspace/agent-foundation-20261125` 以 `--no-hardlinks` 克隆），分支 `jiujiu/pec-live-playback-plan-20261224`，基线 **`7f4abe2c`**（Undo/Redo U2 合入）。下文实码行号均以 `7f4abe2c` 为准。
> **诚实口径**：**预览与导出整体仍然不一致（`previewExportConsistent` 仍为 `false`）。** 此前 G26–G52 解决的是**静态帧**（暂停在某一播放头时监视器帧 == 导出帧）。本规划处理的是**实时播放过程中**显示的帧与声音是否与导出一致。仅云端 Linux CPU 本机验证；不宣称六端真机、物理音画同步、GPU 帧时序、付费接口或商店发行验收；`i023Closed` 不因此改变。
> **核验方式**：R1 依据 `7f4abe2c` 实码静态核对；未另写探针，未复跑测试。PEC G53（遮罩尺寸不等）在独立工作区编码中，尚未合入本基线。

## Global Constraints
- 产品工作台监视器只能显示**同一个节目合成器**为某个交付帧算出的节目帧（设计 v6 §3.1「两个出口」）；播放可以不显示中间交付帧，但显示的每一帧都必须是该交付帧的节目帧。
- 播放头时间只用来**选择**交付帧：`p ∈ [frameTime(k), frameTime(k+1))` → 交付帧 `k`（`Rounding.floor`，设计 v6 §3.5）。
- 时间唯一来源：有节目声音播放时以 Pulse **已确认的 `presentedSample`** 为时钟；没有可播放节目声音时才使用注入的单调时钟，并且只用于推进画面。定时器只能**请求**刷新，不能自己制造媒体时间（`packages/studio_sdk/lib/studio_sdk.dart:676-677` 既有原则）。
- 保持 Pulse `prepare/poll/dispatch` 官方路径、`SetAudioTrackState`、`syncLock=false`、字幕零烧录（预览与 MP4 均不烧录）。
- 零改动：`schemas/project.schema.json`、SQLite `user_version=9`（`packages/studio_store/lib/studio_store.dart:288`）、`LICENSE.core`、`docs/implementation/`、冻结测试、`native/`。
- 不推送、不合入、不触碰 `/workspace/agent-foundation-20261125` 或其他助手工作区。

---

## 1. 现状实码核对（基线 `7f4abe2c`）

### 1.1 三条路径分别是什么

| 路径 | 入口与实码位置 | 现在做什么 |
| --- | --- | --- |
| 产品工作台中心监视器（静态 / 拖拽） | `packages/studio_editor_ui/lib/desktop_workbench_shell.dart:908-912` 挂载 `ProgramCompositorMonitor`；`packages/studio_editor_ui/lib/program_compositor_monitor.dart:275-279`（会话通知 → 重新合成）、`:581-666`（`_refresh`） | 每次会话变化，按当前 `playheadUs` 经 `monitorDeliveryFrameIndex`（`:67-81`）取交付帧，调用 `compositor.composeProgramYuv420` → `yuv420ToDisplayRgba(maxLongEdge: 0)` 显示（`:618-637`）。帧源在无 `fixedProjectJson` 时读实时文档 `liveDocument()`（`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:15`、`:82-87`） |
| 产品工作台节目声音 | `program_compositor_monitor.dart:293-345`（传输边沿）、`:461-579`（`_syncProgramAudio`）、`:569-572`（`open` + `startSample`）；`packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart:254-304` | `isPlaying` 为真时准备同一节目声音 PCM 并 `open`；显式暂停 `stop`；播放中拖拽播放头先 `pause` 再 `seek`（`:295-308`）；播放中改增益 / 静音 / solo 重新准备（`:515-526`） |
| 导出 | `packages/studio_editor_ui/lib/professional_workbench_controller.dart:1931-2000`（S1 绑定时走离线节目帧序列）；`packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart:153-163` | 对 `i = 0 .. frameCount-1` 逐帧用同一 `S1ProgramCompositor` 合成并编码；导出读任务固定的 `fixedProjectJson` 快照 |
| Foundation 演示 App 音频时钟播放（非产品壳主路径） | `packages/studio_editor_ui/lib/studio_editor_ui.dart:386-394`、`:491-494`（16 ms 轮询）；`packages/studio_sdk/lib/studio_sdk.dart:679-830`、`:843-855` | 以 `timelinePlayback['presentedSample']` 为唯一进度来源渲染时间线帧；过期帧按 generation / epoch / 快照哈希丢弃，`presentedSample` 落后超过 960 样本（20 ms）判为不新鲜。这是产品壳可以复用的「音频时钟驱动画面」先例 |

### 1.2 已完成、不再列为缺口的部分
- 静态帧：暂停或拖拽到某一播放头时，监视器显示的是同一节目合成器在该交付帧的节目帧；G26–G52 的遮罩、转场、效果、关键帧、透明静帧组合按各自规划准入（静态帧口径）。
- 交付帧取整与片尾：`Rounding.floor` 取帧、片尾之后钳到最后一个交付帧、空序列不透明黑（`program_compositor_monitor.dart:48-81`）。
- 监视器显示最终 YUV420 节目帧、不缩到长边 128（`:618-626` 注释）。
- 节目声音传输语义：播放从播放头 `open`；显式暂停 `stop`；播放中拖拽先暂停再 seek、不 stop；播放中改节目声音参数重新准备（`s3_monitor_plays_program_audio_test.dart:190-330` 已覆盖）。
- 导出始终用高分母版：`ProxyPlaybackSwitchController.resolvePathForExport` 忽略代理（`packages/studio_media_cache/lib/high_res_proxy.dart:331-338`）。

### 1.3 实时播放的真实缺口（本规划范围）

| 编号 | 缺口 | 实码证据 | 类别 |
| --- | --- | --- | --- |
| LP-1 | **播放时播放头不前进，画面停在起播帧。** `playPause` 只翻转 `isPlaying`；产品工作台没有任何按时间推进 `playheadUs` 的代码 | `workbench_session.dart:1162-1165`；全仓 `playheadUs =` 赋值只出现在 `workbench_session.dart:1187/1190/1302/2096/2352/2533/2575`（跳转、拖拽、载入、恢复、逐帧、撤销恢复） | (b) 云端可验证 |
| LP-2 | **画面不跟随节目声音时钟。** 产品壳求值器接口只有 prepare / play / seek / pause / stop，没有读取 `status` 的方法，监视器拿不到 `presentedSample` | `packages/studio_document/lib/product_shell_program_audio.dart:99-140`；native 已支持 `op == "status"` 并返回 `presentedSample`（`native/studio_media/src/studio_media.cpp:2764`，`pulse_playback.inc:90`） | (b) 云端可用假时钟验证逻辑；(c) 真实 Pulse 时钟与物理同步需真机 / 音频设备 |
| LP-3 | **逐帧步进固定按 30 fps。** 上一帧 / 下一帧用常量 `frameDurationUs = 33333`，不读序列帧率；非 30 fps 工程逐帧落点与交付帧网格不一致 | `workbench_session.dart:31`、`:1180-1183`、`:2532-2534`；序列帧率来源 `professional_nle_adapter.dart:252-257` | (b) |
| LP-4 | **J-K-L 变速只改 HUD 状态。** `shuttleRate` 改变 `isPlaying` 与预算刷新，但不推进播放头，也不改变声音速度 | `workbench_session.dart:1166-1178`、`:980-984` | (b) 画面部分；(c) 变速声音需音频侧确认 |
| LP-5 | **拖拽跟帧没有合并与取消。** 标尺每次 `onHorizontalDragUpdate` 都调用 `scrubTo` 并通知，监视器每次都发起一次完整合成；旧请求只在完成后因 `_requestId` 不同被丢弃，仍占用合成 | `pro_timeline_editor.dart:225-227`；`workbench_session.dart:1296-1303`；`program_compositor_monitor.dart:275-279`、`:581-582`、`:650` | (b) 逻辑可测；(c) 真实拖拽延迟需真机 |
| LP-6 | **播放到结尾不停止。** 没有播放头推进，也就没有到达序列结尾自动暂停 | 同 LP-1 | (b) |
| LP-7 | **性能预算 / 前瞻只喂合成样本。** `refreshPlaybackBudget` 按 `shuttleRate` 注入固定 8 ms 或 80 ms 的样本，不记录真实合成耗时；预算引擎与前瞻器只在会话与 HUD 中使用，不参与监视器取帧 | `workbench_session.dart:990-1046`；`PlaybackFrameBudgetEngine` / `MultiTrackFramePrefetcher` 的非测试引用只有 `workbench_session.dart:955-959` | (b) |
| LP-8 | **代理 / 智能预渲染没有接入节目画面。** 代理切换决策只用于 HUD / 代理条文字；`mediaSources` 只影响时间线缩略图与旧渲染路径；预渲染片段没有被监视器或合成器读取 | `workbench_session.dart:433-440`、`:664-678`；`playback_perf_hud_strip.dart:36`；`proxy_prerender_workbench_bar.dart:17` | (b) 决策与标注；(c) 代理播放流畅度需真机 |
| LP-9 | **播放期后台让路读的是模拟开关。** 后台调度状态用 `backgroundSchedulerSimPlaying`，不是真实 `isPlaying` | `workbench_session.dart:428`、`:580-589`、`:633-638`；`playback_perf_hud_strip.dart:45`；B1 `task_coordinator.dart:138-139` 尚未接入工作台（非测试引用为 0） | (b) 需与后台任务 B2 协调 |
| LP-10 | **撤销会恢复播放头。** `_restore` 把 `playheadUs` 设回快照值，与 Undo/Redo 规划「默认不回退播放头」不一致 | `workbench_session.dart:2575`；Undo/Redo 规划 `:188` | 归 Undo/Redo 线处理，本规划只记录，不重复实现 |
| LP-11 | **面板会话取消会恢复播放头。** `cancelPanelSession` 走 `_restore(active.base)`，若会话期间用户移动过播放头也会被还原 | `workbench_session.dart:1120-1126` | 归 Undo/Redo 线确认，本规划在 L2 验收中只要求播放中参数预览不打断播放 |

### 1.4 云端可验证与真机依赖
- **云端 Linux CPU 可验证**：交付帧选择、播放头推进逻辑（注入假时钟 / 假 `presentedSample`）、结尾停止、逐帧步进网格、拖拽合并、丢帧选择、代理决策与标注、撤销 / 面板交互、静态一致性回归。
- **需要真机 / 音频设备 / GPU**：真实 Pulse `presentedSample` 时序、物理音画同步、真实拖拽与播放帧率、代理播放流畅度、六端表现。这些一律保持未验证。

---

## 2. 剪映交互与行为对齐明细（按 `[t623u]` / `[t624u]` 要求）

| 维度 | 剪映行为习惯 | `7f4abe2c` 现状 | 本规划对应细则 | 切片 |
| --- | --- | --- | --- | --- |
| 播放 / 暂停起停 | 空格或播放键开始，画面立即从播放头所在帧连续前进；暂停停在当前帧，再按播放从该帧继续 | 播放只启动声音，画面停在起播帧（LP-1） | 播放后画面按交付帧连续前进；暂停后画面停在暂停瞬间对应的交付帧；再次播放从当前播放头继续 | L1 |
| 拖拽播放头实时跟帧 | 拖动时间线 / 标尺 / 播放头时，监视器实时显示手指或鼠标所在位置的帧；播放中拖动会先暂停 | 拖拽会重新合成新位置帧，播放中拖拽先暂停再 seek（已对齐）；但没有合并，快速拖拽会堆积合成（LP-5） | 同一时刻只保留最新目标帧：进行中的合成完成后若目标已变，直接合成最新目标，跳过中间目标；松手后必须显示最终位置的准确交付帧 | L2 |
| 逐帧与快捷键 | 左右方向键逐帧移动，落在序列帧网格上 | 固定 33333 µs 步进（LP-3） | 逐帧按序列帧率的交付帧网格前后移动一帧 | L1 |
| 播放中参数微调实时反馈 | 播放或暂停时调整参数，监视器即时更新当前帧；面板确认后才形成一步撤销 | U2 面板会话支持实时预览、取消回退、应用合并为一步；播放中改增益会重新准备节目声音 | 面板会话中的参数预览在播放中生效：画面在下一交付帧使用新参数；节目声音按既有指纹重新准备；播放不被打断、播放头不跳 | L2 |
| 代理 / 智能预渲染命中与回退 | 开启代理后播放更流畅，画面内容与成片一致（只是更清晰度低）；预渲染完成后对应区间流畅播放；代理未就绪时回退原片 | 代理与预渲染只出现在状态文字中，节目画面始终读原始媒体（LP-8） | 代理只能作为**同一节目帧合成之后的等比缩小**或等价的源分辨率降低；导出始终用母版；代理未就绪时诚实回退母版并在 HUD 标注；预渲染帧只有在内容指纹与当前时间线一致时才可作为该交付帧显示，否则重新合成 | L3 |
| 音画同步与丢帧保音 | 播放跟不上时宁可跳过画面帧，声音保持连续；画面始终对应当前声音时刻 | 画面不跟随声音时钟（LP-2） | 有节目声音时画面目标帧 = `floor` 映射自 `presentedSample / 48000`；合成落后时跳过中间交付帧，直接显示时钟当前对应的交付帧，不让声音等待画面；无声音时钟时用注入单调时钟 | L1、L3 |
| 播放到结尾 | 播放到时间线结尾自动暂停，停在最后一帧 | 无（LP-6） | 到达序列时长后自动暂停，停在最后一个交付帧（设计 v6 §3.11 第 1 条） | L1 |
| 播放期后台任务让路 | 播放时后台重任务让路，保证前台播放流畅 | 后台调度读模拟播放开关（LP-9） | 后台调度的 `isPlaying` 取工作台真实 `session.isPlaying`，沿用 `playbackConcurrency = 0`；与后台任务 B2 的真实信号接入合并，避免两处各写一套 | L3 |
| 视觉帧与导出帧一致性边界 | 预览看到的效果就是成片效果；预览可以降低清晰度，但不能改变效果 | 静态帧已由 G26–G52 按子集对齐；播放中显示的帧没有被验证 | 播放中显示的每个交付帧 `k`，其合成器输出必须与同一文档状态下导出序列第 `k` 帧的合成输出逐字节一致（编码量化与合成后等比缩小除外） | L1、L3 |
| 播放状态提示 | 播放时显示当前时间码，性能不足时不打断用户 | 时间码随 `playheadUs` 显示；HUD 显示预算文字，但数据来自合成样本（LP-7） | 时间码随播放推进；HUD 的掉帧 / 画质信息改用真实合成耗时样本；不弹窗 | L3 |

---

## 3. 分片规划

三个切片相互独立可测，按 L1 → L2 → L3 顺序推进；每个切片独立分支、独立送四方复测。

### 3.1 L1（G54）：产品工作台连续播放与音频时钟驱动画面

**Files**
- Modify: `packages/studio_document/lib/product_shell_program_audio.dart:99-140`（接口新增只读状态方法，默认实现返回不可用）
- Modify: `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart:254-304`（通过既有 `media.playback({'op': 'status'})` 读取状态，不改 native）
- Create: `packages/studio_editor_ui/lib/workbench_playback_clock.dart`（纯 Dart / Flutter，无 `dart:io`；输入时钟样本，输出目标交付帧与播放头 µs）
- Modify: `packages/studio_editor_ui/lib/workbench_session.dart`（播放推进、结尾停止、逐帧按序列帧率）
- Modify: `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（播放期间轮询时钟并请求刷新；沿用 `_requestId` 丢弃过期结果）
- Test: `packages/studio_editor_ui/test/preview_export_consistency/g54_l1_live_playback_clock_20261224_test.dart`

**规则**
1. 播放开始时记录起播播放头与起播时钟样本；之后目标播放头 = 起播播放头 + (`presentedSample` − 起播样本) / 48000。
2. 节目声音不可播放（无声音、Pulse 不可用、Web）时，用注入的单调时钟推进画面；界面标注「无节目声音时钟」，不冒充音画同步。
3. 目标交付帧按 `monitorDeliveryFrameIndex` 计算，与静态帧同一函数。
4. 到达序列时长自动暂停，停在最后一个交付帧。
5. 上一帧 / 下一帧按序列帧率网格移动。
6. 播放推进不写入撤销历史。

**验收**
- [ ] 假时钟推进 1 s 后，30 fps 工程播放头前进约 1 s，监视器请求的交付帧为对应 `k`。
- [ ] 假 `presentedSample` 序列驱动时，显示帧序号单调不减，且等于 `floor` 映射结果。
- [ ] 25 fps、30000/1001 fps 工程逐帧前后移动后，播放头落在交付帧边界。
- [ ] 到达结尾自动暂停，显示最后一个交付帧。
- [ ] 播放中显示的每个交付帧与导出序列同序号帧的合成输出逐字节一致（静态对照）。
- [ ] 既有 `s3_monitor_plays_program_audio_test.dart` 全部通过。

### 3.2 L2（G55）：拖拽跟帧合并与播放中参数预览

**Files**
- Modify: `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（合成进行中只记录最新目标，完成后合成最新目标）
- Modify: `packages/studio_editor_ui/lib/pro_timeline_editor.dart:225-227`（保持调用 `scrubTo`，不改拖拽手势语义）
- Test: `packages/studio_editor_ui/test/preview_export_consistency/g55_l2_scrub_coalesce_20261224_test.dart`

**规则**
1. 同一时刻最多一次合成在进行；期间新的播放头只更新「最新目标」。
2. 松手后最终显示的必须是最终播放头对应的交付帧。
3. 播放中拖拽仍先暂停再 seek、不 stop（既有语义不变）。
4. 面板会话中的参数预览在播放中生效，不打断播放，不改变播放头。

**验收**
- [ ] 连续 20 次拖拽更新、每次合成耗时可控时，实际合成次数明显少于 20，且最后一次显示目标为最终位置。
- [ ] 快速拖拽后松手，显示帧与静态定位到同一位置的帧逐字节一致。
- [ ] 播放中修改面板参数，`isPlaying` 保持为真，下一交付帧体现新参数。

### 3.3 L3（G56）：真实耗时预算、丢帧保音、代理 / 预渲染边界与播放期让路

**Files**
- Modify: `packages/studio_editor_ui/lib/workbench_session.dart:990-1046`（用真实合成耗时样本替代固定样本）
- Modify: `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（记录每次合成耗时；落后时跳过中间交付帧）
- Modify: `packages/studio_editor_ui/lib/playback_perf_hud_strip.dart`（显示真实预算与代理 / 母版来源）
- Modify: `packages/studio_editor_ui/lib/workbench_session.dart:580-589`（后台调度信号取真实 `isPlaying`，与后台任务 B2 协调）
- Test: `packages/studio_editor_ui/test/preview_export_consistency/g56_l3_drop_proxy_yield_20261224_test.dart`

**规则**
1. 合成落后于时钟时，跳过中间交付帧，直接合成时钟当前对应的交付帧；声音不等待画面。
2. 画质降档只允许合成后等比缩小，不改变效果求值。
3. 代理未就绪回退母版并标注；导出始终母版。
4. 预渲染帧只有内容指纹一致时才可显示。
5. 后台调度的播放信号来自真实 `isPlaying`，`playbackConcurrency = 0` 不变。
6. J-K-L 变速：本切片只让画面按速率推进；变速声音是否支持由音频侧确认后再定，未确认前 HUD 不宣称变速声音。

**验收**
- [ ] 注入慢合成耗时后，显示帧跳过中间交付帧，且每个显示帧都等于该交付帧的节目帧。
- [ ] HUD 掉帧 / 画质数据来自真实样本。
- [ ] 播放时后台调度收到 `isPlaying = true`，暂停后台重任务。
- [ ] 代理决策不改变导出路径。

### 3.4 验证命令（编码阶段执行）
- `packages/studio_editor_ui`：`flutter analyze --no-pub`；新增测试与 `test/preview_export_consistency/` 回归。
- `packages/studio_sdk`：`dart analyze`；`test/preview_export_consistency/` 回归。
- 以上只代表云端 Linux CPU 本机口径。

---

## 4. 红线与边界
- 保持 Pulse `prepare/poll/dispatch`：只读取既有 `status`，不改 native，不引入非阻塞 iterate 加无条件 sleep。
- 音频静音 / solo 仍走 `SetAudioTrackState`；视频 / 字幕轨静音 / solo 仍在准入时拒绝 `FEATURE_NOT_IMPLEMENTED`；不打开 `syncLock`。
- 字幕只在节目合成器内绘制，预览与 MP4 均不另做烧录。
- 零改动 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试。
- 新增文件保持 Web-safe，不引入 `package:studio_sdk/studio_sdk.dart` 原生聚合 barrel（U2 跨端意见）。
- 不把 `previewExportConsistent`、`i023Closed`、`sixPlatformVerified` 或真机验收标成通过。
- LP-10 / LP-11 归 Undo/Redo 线，不在本规划重复实现。

---

## 5. 待四方审阅的问题
1. **（音频）** 产品壳求值器新增只读 `status` 读取（既有 native `op == "status"`）是否可接受？无节目声音时用注入单调时钟推进画面，是否需要额外标注？
2. **（音频）** J-K-L 变速播放时声音应如何处理：静音快进、变速不变调，还是暂不支持并保持 1x 声音？
3. **（字幕导出）** 播放中字幕按交付帧 `frameTime(k)` 采样的规则是否需要在丢帧时补充说明？播放中字幕样式面板预览是否有额外约束？
4. **（跨端）** 播放时钟与合成合并逻辑放在 Web-safe 文件中，Web 端没有 Pulse 时走单调时钟，是否符合跨端会话一致性？
5. **（美术设计）** 代理 / 低画质播放时 HUD 如何标注「代理预览」，才能不误导用户以为成片清晰度降低？播放、暂停、逐帧控件在移动端的触控与布局是否需要同步调整？
6. **（共同）** 播放期后台让路的真实 `isPlaying` 接入由本规划 L3 还是后台任务 B2 负责？
7. **（共同）** 撤销与面板取消恢复播放头（LP-10 / LP-11）是否确认归 Undo/Redo 线处理？

---

## 6. 修改记录
| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-24 | 基于 `7f4abe2c` 实码静态核对：确认产品工作台播放时播放头不前进、画面不跟随节目声音时钟、逐帧固定 30 fps、预算只喂合成样本、代理 / 预渲染未接入节目画面、后台让路读模拟开关；列出已完成的静态帧与节目声音传输语义；新增剪映实时播放交互对齐明细；提出 L1–L3（G54–G56）分片与待审问题。 |
