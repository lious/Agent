# 组 A 五项只读核验（2026-12-28，Asia/Shanghai）

- 范围：只读。未改源码，未提交，未推送，未运行全量测试，也未运行任何基准。
- 本地树：`/tmp/agent-src/Agent-feat-studio-foundation-20261125`（无 `.git`，用 `diff` 与基线对照）。基线：`/tmp/agent-repo` @ `6c25c604`。
- 读取时间约 14:17（UTC+8）。`motion_fx_inspector_panel.dart` 在 14:17 仍有改动（另一处正在改 D3），下文涉及 D3 的结论以该时刻为准。
- 与基线相同的文件：`workbench_session.dart`、`timeline_a3_capabilities.dart`、`agent_approval_diff_card.dart`、`background_task_center_panel.dart`、`background_task_pipeline_panel.dart`。
- 与基线不同的文件：`professional_workbench_controller.dart`、`professional_nle_adapter.dart`、`phase6_workbench_panels.dart`、`pro_timeline_editor.dart`、`motion_fx_inspector_panel.dart`、`media_bin_panel.dart`、`professional_keymaps.dart`、`professional_workbench_panels.dart`、`studio_desktop_shell_app.dart`、`studio_media_cache_io.dart` 等（色轮、快捷键、D1–D4 本地改动）。

## 1. Undo / Redo — 部分

已有：
- 工作台撤销栈是内存快照栈：`workbench_session.dart:403`（`_undo` / `_redo`），`undo()` `:3020-3031`，`redo()` `:3033-3043`。`_pushUndo()` `:3274-3281`：面板会话进行中只累加 `opCount`，不入栈。
- 面板会话：`beginPanelSession` `:1642-1653` 记录打开前快照；`cancelPanelSession` `:1655-1668` 恢复该快照，撤销/重做栈不变；`applyPanelSession` `:1670-1684` 把打开前快照压入 `_undo` 一次，即多步合成一步；无净变化时返回 false，不入栈。面板会话进行中 `undo`/`redo` 直接返回（`:3021`、`:3034`）。
- 界面：检查器里的「面板编辑」入口 `professional_workbench_panels.dart:1591` 调用 `openPanelSession`（`professional_workbench_controller.dart:446-454`）；「✕ 取消 / ✓ 应用」在 `:1617`、`:1626`。紧凑布局下系统返回等于取消（`:1720-1728`）。切换检查器页签时若有未应用修改，会先要求应用或取消（控制器 `:432-441`）。
- 滑杆手势：`beginSliderGesture` / `endSliderGesture`（控制器 `:479-491`）。没有活动面板会话时，滑杆自己开一个会话，松手时应用为一步；已有面板会话时并入该面板。调用点：`professional_workbench_panels.dart:573-575`、`:786-788`、`:2144-2150`、`:2599-2601`、`:2671-2682`，`motion_fx_inspector_panel.dart:403`、`:452`、`:492`。
- 时间线拖动：拖动过程只更新本地预览，松手 `_commit` 才写入（`pro_timeline_editor.dart:741-750`、`:828-837`、`:870-905`），`editClip` 只 `_pushUndo()` 一次（`workbench_session.dart:2905` 起，约第 2934 行）。长按取消边缘拖动不写入。
- SDK 层另有多操作会话 `EditSession`（`packages/studio_sdk/lib/edit_session.dart:3-5`，`commitEditSession` `:212-253` 合成一个 `CompoundEditOperation`，`cancelEditSession` `:255-270`）和单手势 `EditGesture`（`edit_gesture.dart:69` 起）。默认工作台的面板会话走的是内存快照栈，不是这套 SDK 会话。

缺口（相对用户要求）：
- 面板会话不是打开面板时自动开始，要先点「面板编辑」。没点时，面板内每次修改各自入栈，退出时不会合成一步。
- 演示/规划类操作仍写入撤销历史。本地已去掉 D2 多机位与复合片段演示、D3 Phase 13/14 演示的 `commitProfessional`（对照基线 diff 可见）。仍保留的例子：硬件编码器规划 `:3686`、响度合规演示 `:4419`、母线混音预览 `:4384`、Round-Trip 审计 `:4863`、崩溃恢复演示（写死 `snap-ok`，`:5193-5257`）、成片质检探针演示 `:6793`，以及大量「已规划…（未运行 FFmpeg）」写入。这些会改变已保存的 `professional` 数据，并各占一步撤销。
- 嵌套子序列工作副本的页内修改（`trimNestedChildClip`、`editNestedChildDurationUs`，`professional_nle_adapter.dart:909` 起、`:960` 起）不进撤销栈；只有「退出并写回父序列」（`commitNestedExit` `:1116` 起，经 `_publish` → `commitProfessional`）才成为一步。「放弃子序列改动退出」丢弃工作副本。写回前的子序列内逐步修改不能单独 undo。
- 自动保存可能写入未应用的面板预览：会话任何通知都会触发 `markChanged`（`studio_desktop_shell_app.dart:553`、`:638-641`、`:383`），跳过条件只看 `hasUncommittedEditSession`（`:333`），而该字段在生产代码中从未被置为 true（只有测试 `portability_p2_debounced_save_and_archive_parity_test.dart:160` 设置）。面板预览会 `notifyListeners`，因此去抖自动保存可能把尚未「应用」的预览写进草稿。这是静态推断，未运行验证。
- 未发现时间线片段写入绕过 `_pushUndo` 的直接赋值；选择变化（`selectClip` 等）不入栈，属视图状态。未逐一穷举控制器全部写入路径。

耗时：
- 仓库已有实测报告，均为 2026-12-24/25 云端 Linux 单次运行，本次没有重跑，也不代表当前本地树。
- 最新一份 `docs/studio/undo-redo/benchmark-u8e-20261225.md`：B-1 undo/redo p95 8.750 / 9.049 ms（门槛 50）；B-2（500 关键帧）14.655 / 17.857 ms（门槛 50）；B-3 面板合并 Apply（50 步）p95 77.537 ms（门槛 80，max 80.243 ms）；B-4 官方 Cancel p95 417.811 ms（门槛 10 ms，仍未达标）。
- 这些数字测的是 SDK/SQLite 存储路径（`packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart`），不是默认工作台的内存快照栈。工作台快照栈本身的 undo/redo 耗时没有找到实测记录。

## 2. Agent 时间线编辑能力路由 — 部分

- `packages/studio_agent/lib/timeline_a3_capabilities.dart:33` 注册 52 个 A3 能力；文件内共出现 52 个不同的 `timeline.*` id。三项都在其中，且标为 `routed`：`timeline.clip.paste` `:114`，`timeline.audio.appendAsset` `:1380`，`timeline.nest.commitWriteback` `:1510`。也就是说目录里已注册，缺的是 Agent 对话意图到这些能力的接线。
- `docs/plans/2026-12-27-slice-u12-transport-undo-redo-polish.md:21`：AG20 之后仍余 11 项未接入，其中仍缺载荷或进入路径的是这三项，另有 3 项只读查询、4 项豁免、已关闭的 `timeline.caption.explicitSourceCrop`。
- 产品入口 `studio_desktop_shell_app.dart:1088-1096` 调用 `buildAgentTimelinePlanFromIntent`，入参只有 prompt、document、sequence、playhead、selectedClipIds（`agent_approval_diff_card.dart:902-908`），没有剪贴板载荷、音频 asset/blob/rights，也没有嵌套进入路径。
- 本地 D2 改变了工作台侧：`phase6_workbench_panels.dart:816-828` 有「进入复合片段」「退出并写回父序列」「放弃子序列改动退出」，`:853-858` 可改子片段时长；`professional_nle_adapter.dart:853` `enterNestedEditable` 建立 `nestedEntryStack`，`:1116` `commitNestedExit` 调用 `CommitNestedWriteback`。所以「嵌套只能只读进入」对工作台界面已不成立。
- 但 `agent_approval_diff_card.dart` 与基线相同，Agent 入口没有传入 `nestedEntryStack`。`timeline.nest.commitWriteback` 仍未接到 Agent。三项均未接线，本次也未接线。
- 工作台「复制」是 `duplicateSelected`（`pro_timeline_editor.dart:938`），不是剪贴板粘贴；未找到默认工作台的粘贴入口。SDK 剪贴板在 `packages/studio_sdk/lib/clipboard_workspace.dart`。

## 3. 跨端工程互通、保存、自动保存、归档 — 部分

路径：
- 保存时，若 `projectRoot` 已设置，媒体、代理、字幕 sidecar、字体写成相对路径：`workbench_session.dart:684-712`（`_serializePortableUri`、`_serializeMediaEntry`），`toProjectJson` `:2401` 起调用它们（`:2408`、`:2417`）。
- `projectRoot` 为空时原样保存当前 uri（`:686`、`:696`）。桌面宿主注入 `projectRootForDraft`（`apps/studio_demo/lib/main.dart:302`，`studio_desktop_shell_app.dart:720`）。Web 宿主 `apps/studio_web/lib/main.dart:129` 起没有注入 `projectRootForDraft`，因此 Web 草稿保留运行时 uri。
- 路径在工程根之外时，保存不会报错，而是写成回退相对路径，例如 `originals/<sourceHash>`（`:689-690`、`:700`），保存本身不复制文件。媒体库「导入媒体」直接 `putMedia(probe 结果)`（`media_bin_panel.dart:371-378`），没有调用会把文件拷进 `projectRoot/originals/` 的 `importMediaEntry`（`studio_media_cache_io.dart:1698`，生产代码中无调用）。因此外部路径素材保存后可能指向工程内并不存在的相对路径。静态推断，未运行。
- 加载时迁移旧绝对路径：`:2585` 起，能从旧根或按哈希找回则迁移，否则标为离线。
- 绝对路径扫描 `scanProjectJsonForAbsolutePaths`（`project_asset_resolver.dart:254-318`）只检查 media、proxies、captionSidecars、fontRefUris 和 `projectRoot` 键，不扫描 `professional` 内部。

保存与自动保存：
- 草稿保存：`studio_desktop_shell_app.dart:331-341` 把 `session.toProjectJson()` 写入草稿集合，再由调度器编码写盘。
- 自动保存：`draft_save_scheduler.dart` 空闲 1 s、最长 10 s 去抖，合并写入，指纹去掉 `playheadUs` 和 `selected`，避免播放头和选择触发写盘。
- 见第 1 项：未应用的面板预览可能被自动保存。

归档：
- `apps/studio_demo/lib/native_workbench_archive_port.dart:40` 起桥接 `StreamingProjectArchive.packWorkbenchBundle`（`packages/studio_store/lib/streaming_project_archive.dart:698` 起）。按 256 KiB 分块读取并计算 SHA-256，相同内容去重，拷入 `originals/`、`proxies/`、`captions/`、`fonts/`，并改写 JSON 中的路径；打包结束用绝对路径扫描兜底，发现泄漏则 `ARCHIVE_PATH_SYNC_FAILED`。支持取消和进度回调。界面在跨端交接面板的归档步骤（`cross_device_project_handoff_panel.dart:878` 起）。
- 已知差异（报告原文）：媒体条目若同时带嵌套 `source.uri`，该嵌套字段不会被改写；真实草稿用顶层 `uri`。

性能记录（`docs/studio/portability/p4-save-autosave-archive-benchmark-report-20261224.md`，2026-12-24 云端 Linux 实测，本次未重跑）：
- 200 片段、约 50 KB 草稿：原子保存 P50/P95 约 2.9–3.8 / 3.8–5.2 ms；`markChanged` 到保存完成约 1008 ms，其中含 1 s 去抖；`flush()` P50 约 4.8–6.4 ms。
- ≥ 1 GiB 归档：AOT 打包 13444 ms，解包约 12.1 s；AOT 打包后 VmHWM 85.5 MiB，说明流式处理没有把整包放进内存；去重 6 次；路径泄漏 0；解包到新目录后 56/56 素材在线。
- 报告指出 `AtomicDraftFileStore.write` 内部是同步 IO，写盘期间阻塞调用 isolate（约 50 KB 时 P95 约 3–4 ms）。
- 未覆盖移动端真机沙盒。

## 4. 后台任务 — 部分

设计（代码中已有）：
- 调度器 `BackgroundMediaJobScheduler` 支持 `dependsOn` 依赖：上游未完成时等待，原因 `WAITING_DEPENDENCY`（`background_scheduler.dart:895-903`）；资源槽位与同片段写锁（`:915-937`）；并发上限与磁盘预算。
- 执行层 `BackgroundTaskCoordinator`（`task_coordinator.dart:1-3`）有 `registerRunner`（`:143`），但生产代码没有任何地方调用 `registerRunner`。
- 失效桥 `ProjectInvalidationBridge`：工程变更后把轻量任务标脏并重新排队，导出只记入 `staleExportJobIds`，不自动重跑（`project_invalidation_bridge.dart:225-260`）。撤销/重做后按完成时的内容指纹决定复用还是重新标脏（控制器 `:236-266`）。

接入情况：
- 工作台调度器启动时仍放入 3 个演示作业 `demo.prerender.dirty.near`、`demo.proxy.selected`、`demo.proxy.project`（`workbench_session.dart:920-941`）。
- 波形分段：本地 D1 让 `FfmpegWaveformPeakExtractor` 把分段登记进调度器并自行执行（`studio_media_cache_io.dart:337`、`:458` 起），但它新建的是自己的 `BackgroundMediaJobScheduler` 实例（`:337`），不是工作台的 `session.backgroundScheduler`（`workbench_session.dart:486`），所以这些分段不会出现在任务中心。
- 本地 D1 增加了缩略图与波形共享的并发限制 `DerivedMediaLimiter`（缩略图 2、波形 2、合计 4）。这是提取器内部的并发限制，不是任务中心的跨功能依赖。
- 智能预渲染仍在调度器之外执行；执行器不可用时把脏区标为 `valid` 并写 `mem://`、`2048`（`workbench_session.dart:1188-1217`），空区段会填入演示区段（`:1190-1191`）。
- 导出队列 `RenderQueueManager` 独立运行，任务中心只读镜像它。

用户问的顺序、互斥、重跑：
- 依赖和互斥机制已在调度器里实现，但工作台没有为真实功能登记带 `dependsOn` 的任务，因此真实功能之间的先后顺序和互斥没有落地。
- 「先做的效果调整后要不要重跑」：`notifyProjectChanged` 只在部分写入里调用（字幕 sidecar、媒体、批量重连、分割、修剪、片段增益、预制效果，`:646`、`:722`、`:841`、`:2040`、`:2299`、`:2820`、`:3137`、`:3164`）。`commitProfessional`（`:377` 起）不调用它，所以调色、动效等专业参数修改不会触发失效桥。
- 预渲染区段指纹和 `backgroundContentFingerprint`（`:530-548`）不含 `professional`，也不含序列 LUT。修改这些效果后，预渲染区段不会变脏。与 D7-r3 的判断一致。

界面：
- 有。导出侧任务栏展开后显示 `BackgroundTaskCenterPanel`，可切换到 `BackgroundTaskPipelinePanel`（`export_rail_taskbar.dart:687-697`）。
- 任务中心操作：暂停全部/恢复全部、清理已完成、单任务重跑、重试、取消（`background_task_center_panel.dart:477-495`、`:674-703`）。管线面板展示依赖、等待原因和过期原因。
- 局限：列表主要内容仍是演示作业、波形分段不在其中、没有注册执行器，所以「管理」作用在演示或状态记录上，不是完整的真实任务队列。

## 5. 全量测试 — 暂停

- `capability-planning-index-20261228-r3.md:19`、`:111` 与组 A R2 均写明：全量测试等功能与 UI 收口后启动，不写成已完成。本次没有运行全量测试。

## 结论对照

| 项 | 状态 |
| --- | --- |
| 1 Undo/Redo | 部分。单步撤销/重做、面板应用合成一步、取消回到打开前、滑杆与拖动合并为一步已实现；面板会话需手动开启；演示写入仍污染历史；子序列工作副本修改不可单独撤销；工作台快照栈耗时无实测；SDK 路径 B-4 Cancel 仍未达标 |
| 2 Agent 路由 | 部分。三项已在目录注册但未接入对话；本地 D2 让工作台可编辑嵌套并写回，但 Agent 入口仍拿不到进入路径 |
| 3 跨端互通 | 部分。有工程根时保存相对路径，归档会拷贝资源并同步路径；无工程根（含 Web）保留原路径；外部素材导入未拷入工程；面板预览可能被自动保存 |
| 4 后台任务 | 部分。调度、依赖、互斥、失效机制和任务中心界面已有；真实功能接入很少，波形用独立调度器，专业参数修改不触发失效 |
| 5 全量测试 | 暂停 |
