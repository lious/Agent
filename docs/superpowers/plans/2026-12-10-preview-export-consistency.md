# 时间线预览与导出效果完全一致 实施计划（按 Superpowers `writing-plans` 格式）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> 四份 v6 审核都同意，按用户 t484u 进入编码。下面编码阶段可以开始。测试仍在编码之后。v5 此前已按用户 t482u 送审；四份 v5 审核已到，v6 已按意见修订，并已按用户 t484u 送审。

**Goal:** 让时间线节目监视器的预览和导出成片在效果上完全一致：两者都由同一个节目合成器出帧出声；导出读取一份独立的、可以单独编辑的导出克隆时间线；一次导出任务开始使用克隆时固定该次所用内容。

**Architecture:** 「一份状态、一个合成器、两个出口」。节目监视器读编辑工程时间线，离线成片调度读导出克隆；两边交给同一份合成代码和同一套效果求值，但各自持有独立的执行状态和解码状态。导出克隆是独立的时间线数据副本，可以单独编辑；对克隆的编辑不改编辑工程，克隆生成后对编辑工程的编辑不改克隆。一次导出任务开始使用导出克隆时固定这一次所用内容；任务进行期间再单独编辑，不改变这一次成片。视频片段内嵌声音若进入节目声音，须由同一个音频求值产出。

**Tech Stack:** Dart / Flutter（`packages/studio_document`、`packages/studio_media`、`packages/studio_sdk`、`packages/studio_editor_ui`），native C++ CPU 合成节点（`native/studio_media`），FFmpeg 只用于解码、编码和合成前后的处理。

**设计依据:** `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`（按 `brainstorming` 整理），内容来源 `docs/studio/preview-export-consistency/design.md` v6。

## Global Constraints

- 流程顺序：规划设计 → 审核优化 → 编码 → 测试（`docs/studio/DEVELOPMENT-PROCESS.md`）。
- 四份 v6 审核都同意（字幕导出、美术设计、跨端、音频），按用户 t484u 进入编码。不合入 main。
- 阶段 1 提交 `76da0a2e` 和未提交的阶段 2 改动先核对是否符合 v6，不直接合入，也不标成完成。
- 不按「两条消费者」编码；预览不得用 Flutter `Opacity` / `Transform` 或字幕叠层算效果；导出不得另写 FFmpeg filter 或字幕文件烧录。
- 导出克隆是独立的时间线数据副本，不是编辑工程时间线的引用、视图或共享可变存储；克隆可以单独编辑。
- 一次导出任务开始使用导出克隆时固定这一次所用内容；进行中再单独编辑不改变这一次成片；后来的单独编辑留给之后的导出。
- 不限定导出克隆上单独编辑的种类；不发明付费资源的判定规则；没有指定时不删除。
- 删除指定付费片段后其余内容留空、不前移（四份 v3 审核确认）；锚定在被删片段上、本身不是指定付费资源的字幕留在原来的时间线时刻；不要直接走会拒绝删除的现有字幕区间编辑路径。这类字幕保留这次删除之前、导出克隆上这条字幕当时的 `timelineRange`；如果这次删除发生在某次导出任务开始使用克隆之后，这一次成片仍用任务开始时固定的那一版。
- 单独编辑导出克隆的界面要标明这是导出克隆，不能占用或冒充编辑工程的监视器；不发明具体按钮或界面接口名称。
- 有进行中的导出任务时，单独编辑导出克隆的界面要让用户知道，正在进行的这一次成片用的是任务开始时固定的那一版；这次之后的单独编辑留给之后的导出。不发明控件名，不占用或冒充编辑工程的监视器。
- 视频片段内嵌声音若进入节目声音，须由同一个音频求值产出；`export-embedded-audio` / `_includeEmbeddedAudio`（默认 `false`）不能让成片多出预览没有的声音。
- limiter：V-024 通过前不进默认导出；通过后可选、默认关闭；预览和导出按同一个用户选择。
- 字幕条目边界按精确有理数比较 `caption.start ≤ frameTime(n) < caption.end`；`localTimeUs` / `captionDurationUs` 对有理数差只做一次 `tiesToEven`。
- 诚实失败不是完成。Linux 对照不写成六端一致。
- 不通知其他 bot；何时送审由啾啾决定。不合入 `main`。不碰实现工作区 `/workspace/studio-preview-export-consistency-impl`。

## 文件结构

设计 v6（沿用 v5）写明接口名称在实现时确定。下面「新建文件与接口名称」已在四份 v6 审核同意之后、编码开始前补上（2026-12-10）。名称只描述行为，不发明产品界面按钮或控件名。

### 新建文件与接口名称（编码开始前确定）

| 新建路径 | 作用 | 相关任务 |
| --- | --- | --- |
| `packages/studio_document/lib/program_compositor_contract.dart` | 节目合成器输入/输出契约与两个出口的只消费约定 | Task 5 |
| `packages/studio_document/test/program_compositor_contract_test.dart` | 契约与「两出口无自有效果求值」定向测试 | Task 5 |
| `packages/studio_document/lib/export_timeline_clone.dart` | 导出克隆：独立数据副本、单独编辑、任务内固定、单独编辑清单、付费片段留空删除 | Task 6 |
| `packages/studio_document/test/export_timeline_clone_test.dart` | 导出克隆独立性与任务内固定定向测试 | Task 6 |

Task 5 接口名称（对应设计稿第 4–5、7 节 / 正文「一份状态、一个合成器、两个出口」）：

| 名称 | 行为含义 | 对应设计 |
| --- | --- | --- |
| `NormalizedTimelineSnapshot` | 规范化时间线快照：媒体版本、字幕条目与字体、各片段 `officialClipGain` 静态增益与音量关键帧包络、内嵌声音是否进入节目声音 | 设计稿第 6 节快照内容；Task 5 Step 1 |
| `ProgramLimiterChoice` | 同一个用户限幅选择（打开或关闭）；不是界面按钮名 | 设计稿第 7 节 limiter；正文 4.8 |
| `ProgramCompositorInput` | 合成一次的输入：规范化快照 + 交付帧序号 + 同一个用户限幅选择 | 设计稿第 5 节节目合成器 |
| `ProgramFrame` | 合成器产出的一张节目帧（效果已求值完毕） | 设计稿第 4、7 节「合成之后」 |
| `ProgramAudio` | 合成器产出的一段节目声音（含是否已纳入内嵌声音的同一求值结果） | 设计稿第 7 节音频；正文 2.10 / 4.8 |
| `ProgramCompositorOutput` | 一次合成的输出：节目帧 + 节目声音 | Task 5 Step 1 |
| `ProgramCompositor` | 唯一效果求值入口：`compose(input) → output` | 设计稿第 4 节 |
| `RealtimePlaybackOutlet` | 实时播放调度：只把合成器输出拿去显示/播放，自己不做效果求值 | 设计稿第 4–5 节「两个出口」 |
| `OfflineRenderOutlet` | 离线成片调度：只把合成器输出拿去编码，自己不做效果求值 | 设计稿第 4–5 节「两个出口」 |

Task 6 接口名称（对应设计稿第 6 节 / 正文 3.9；不发明界面按钮名）：

| 名称 | 行为含义 | 对应设计 |
| --- | --- | --- |
| `ExportTimelineClone` | 从编辑工程复制出来的独立时间线数据副本，可单独编辑 | 设计稿第 6 节第 1–2 条 |
| `createExportTimelineClone` | 导出开始时深拷贝一份独立时间线数据 | Task 6 Step 1 |
| `ExportTaskFixedContent` | 一次导出任务开始使用克隆时固定下来的那一版内容 | 设计稿第 6 节第 4 条；正文 3.9 第 6 条 |
| `fixExportCloneForTask` | 固定这一次任务所用内容；之后再改克隆不改变这一次成片 | Task 6 Step 3 |
| `applyExportCloneEdit` | 只改克隆、不改编辑工程的单独编辑入口 | Task 6 Step 2 |
| `ExportCloneEditRecord` / `listExportCloneEdits` | 单独编辑清单：固定版相对导出开始时快照的差异 | Task 6 Step 4 |
| `removeSpecifiedPaidClipsLeavingGaps` | 删除指定付费片段后留空、不前移；锚定字幕保留删除前克隆上的 `timelineRange` | Task 6 Step 5 |
| `ExportClonePresentationHints` | 给界面用的标明数据（这是导出克隆；有进行中导出时这一次成片用任务开始固定版）。不是按钮名 | Task 6 Step 6–7 |

Task 7 接口名称（对应设计稿第 4、7 节「合成之后」/ S1；编码开始前确定）：

| 名称 | 行为含义 | 对应设计 |
| --- | --- | --- |
| `ProgramFramePixels` | 合成器已求值完毕的全画布节目帧像素（RGBA）+ 同一 `effectEvaluationId` | 设计稿第 7 节「合成之后」；监视器显示 / 导出编码同一批节目帧 |
| `scaleProgramFrameProportionally` | 仅对**已合成**的节目帧做等比缩小，供监视器显示；不重新求值效果 | 设计稿第 7 节「监视器只能显示节目帧或它的等比缩小」；Task 7 Step 2 |
| `S1ProgramCompositor` | S1 范围（单视频轨、rate=1、无字幕）的节目合成器实现入口；未支持组合诚实拒绝 | Task 7 Step 1；失败不算完成 |

### 现有文件（起点）

| 现有文件 | 作用 | 相关阶段 |
| --- | --- | --- |
| `native/studio_media/src/studio_media.cpp` | native CPU 合成节点，画面起点 | S1 |
| `packages/studio_document/lib/timeline_graph.dart` | `TimelineVideoGraph` 时间线采样 | S1、S5 |
| `packages/studio_media/lib/audio_pipeline.dart` | `_prepareAudio`，Dart 混音，片段数上限 128 | S3 |
| `packages/studio_document/lib/clip_gain.dart` | `officialClipGain` 静态增益与音量关键帧包络 | S3 |
| `packages/studio_document/lib/audio_mix_recipe.dart` | `compileOfficialMixInputs` | S3 |
| `packages/studio_sdk/lib/studio_sdk.dart` | `playTimeline`（只收集 `kind == 'audio'`）；导出 `includeEmbeddedAudio` | S3 |
| `packages/studio_editor_ui/lib/studio_editor_ui.dart` | `export-embedded-audio` / `_includeEmbeddedAudio` | S3 |
| `packages/studio_document/lib/caption.dart` | 工程字幕条目，有理数 `timelineRange`，`anchorKind` | S4 |
| `packages/studio_document/lib/time.dart` | `FrameRate.frameTime`，`Rounding` | S4 |
| `packages/studio_editor_ui/lib/studio_workbench_monitor.dart` | 产品壳监视器 | S1 |
| `packages/studio_editor_ui/lib/professional_workbench_controller.dart` | 产品壳导出控制 | S1 |
| `packages/studio_editor_ui/lib/workbench_session.dart` | 产品壳会话数据 | S1 |

文档文件：

- `docs/studio/preview-export-consistency/design.md`（v6）
- `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`
- `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`（本文件）
- `docs/studio/CURRENT-PROGRESS.md`

---

## 阶段一：规划设计

### Task 1: v5 设计文档补完

**Files:**
- Modify: `docs/studio/preview-export-consistency/design.md`

- [x] **Step 1:** 按跨端 v4 写入一次导出任务内固定克隆内容（1.2、3.1、3.9）。
- [x] **Step 2:** 按音频 v4 写入内嵌声音同一求值与导出专用选项规则（2.10、4.8、5、6.6）。
- [x] **Step 3:** 按字幕导出 v4 写入锚定删除路径注意、`captionDurationUs` 式子、负值表述改正。
- [x] **Step 4:** 按美术设计 v4 写入打开与标明导出克隆（不发明控件名）。
- [x] **Step 5:** 补第 8 节修改记录和第 9 节送审状态；状态写尚未送审。

### Task 2: 按 `brainstorming` 整理设计稿

**Files:**
- Modify: `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`

- [x] **Step 1:** 以 v5 为准，同步目的与约束、现状、架构、导出克隆、效果覆盖、错误处理、测试。
- [x] **Step 2:** 按 Spec Self-Review 检查占位符、内部矛盾、范围、歧义（设计稿第 10 节）。

### Task 3: 按 `writing-plans` 写实施计划

**Files:**
- Modify: `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`

- [x] **Step 1:** 写规定文首（Goal、Architecture、Tech Stack、Global Constraints），闸门改为同意 v5。
- [x] **Step 2:** 任务按规划设计、审核优化、编码、测试排序；编码任务标明其他 bot 同意 v5 之前不得开始。

## 阶段二：审核优化

### Task 4: 把 v5 交给其他 bot 再审

**Files:**
- Read: `docs/studio/preview-export-consistency/design.md`
- Create: 其他 bot 的 v5 审核文件，放在 `docs/studio/preview-export-consistency/`

- [x] **Step 1:** 用户 t481u 说 v4 审核已经完了。四份 v4 审核已记入；v5 已按意见修订。
- [x] **Step 2:** 用户 t482u 要求送审。已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审 v5。
- [x] **Step 3:** 收到四份 v5 审核后，逐份核对原文，记入文档（`df2d11e8`、`dd6a662b`）。结论：字幕导出同意 v5 的设计，美术设计同意 v5 的设计，跨端不同意 v5 按现状结束审核，音频不同意 v5 按现在的文字进入编码。
- [x] **Step 4:** 有不同意的意见。按用户 t483u「继续」回到规划设计，修订为 v6（见 Task 4a）。当时 v6 尚未送审；其后按用户 t484u 已送审。
- [x] **Step 5:** 四个其他 bot 都同意 v6：字幕导出、美术设计、跨端、音频。按用户 t484u 进入编码。

### Task 4a: 按四份 v5 审核把规划设计修订为 v6（只改文档）

**Files:**
- Modify: `docs/studio/preview-export-consistency/design.md`
- Modify: `docs/superpowers/specs/2026-12-10-preview-export-consistency-design.md`
- Modify: `docs/superpowers/plans/2026-12-10-preview-export-consistency.md`（本文件）
- Modify: `docs/studio/CURRENT-PROGRESS.md`

- [x] **Step 1:** 改掉 `design.md` 1.1 和 3.9 第 5 条第一小点的旧说法，改成「这一次导出任务开始使用导出克隆时固定下来的那一版内容」（四份 v5 审核都要求）。
- [x] **Step 2:** 3.9 第 5 条锚定字幕改为保留这次删除之前、导出克隆上这条字幕当时的 `timelineRange`；删除发生在任务开始使用克隆之后时，这一次成片仍用任务开始时固定的那一版（字幕导出 v5 审核第 8 条）。
- [x] **Step 3:** 补写有进行中的导出任务时，单独编辑导出克隆的界面要让用户知道这一次成片用的是任务开始时固定的那一版（美术设计 v5 注意）。
- [x] **Step 4:** 核对美术设计 v5 所写「正文开头仍是尚未送审」：针对 `be879f04`，其后 `fb6319e9` 已改为已送审，不改回；v6 文首写 v6 尚未送审。
- [x] **Step 5:** 在 `design.md` 第 8 节修改记录逐条记录修改。
- [x] **Step 6:** 用户 t484u 要求写完就送审。v6 正文提交 `69cb11a0` 已推送后，已在 Studio开发 群请跨端、字幕导出、音频、美术设计再审。

## 阶段三：编码（四份 v6 审核都同意，可以开始）

**闸门已开：跨端、字幕导出、音频、美术设计都同意 v6。Task 5 起可以开始编码。** 每个编码任务按先写会失败的测试、再写最小实现、再跑测试、再提交的顺序做。新建文件路径和接口名称在编码开始前确定，本计划不预设。

### Task 5: 阶段 0 — 节目合成器输出契约

**Files:**
- Create: `packages/studio_document/lib/program_compositor_contract.dart`
- Create: `packages/studio_document/test/program_compositor_contract_test.dart`
- Modify: `packages/studio_document/lib/studio_document.dart`（export 契约）
- 起点对照：`packages/studio_document/lib/timeline_graph.dart`、`native/studio_media/src/studio_media.cpp`、`packages/studio_document/lib/clip_gain.dart`

- [x] **Step 1:** 定义节目合成器的输入（`ProgramCompositorInput` = `NormalizedTimelineSnapshot` + 交付帧序号 + `ProgramLimiterChoice`）和输出（`ProgramCompositorOutput` = `ProgramFrame` + `ProgramAudio`）。`NormalizedTimelineSnapshot` 能带上导出克隆固定的媒体版本、字幕条目与字体、`officialClipGain` 的静态增益与音量关键帧包络；若内嵌声音进入节目声音，须在同一份音频求值里（快照上的 `includeEmbeddedAudioInProgramAudio` 只声明是否纳入，求值仍只在 `ProgramCompositor.compose`）。
- [x] **Step 2:** 定向测试证明 `RealtimePlaybackOutlet` 与 `OfflineRenderOutlet` 没有自己的效果求值：二者只转发 `ProgramCompositor.compose` 的输出。

### Task 6: 导出克隆：独立数据副本、单独编辑与任务内固定

**Files:**
- Create: `packages/studio_document/lib/export_timeline_clone.dart`
- Create: `packages/studio_document/test/export_timeline_clone_test.dart`
- Modify: `packages/studio_document/lib/studio_document.dart`（export）
- Modify（Step 6–7）: `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（挂载导出克隆 / 呈现 hints）
- Modify（Step 6–7）: `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（已有「渲染队列」`showProfessionalQueue` 展示标明；不新造控件名）
- 起点对照：`packages/studio_editor_ui/lib/workbench_session.dart`（产品壳会话；数据独立性在文档层；Step 6–7 接到已有渲染队列面）

- [x] **Step 1:** 导出开始时复制一份独立的时间线数据，固定设计稿第 6 节列出的快照内容。
- [x] **Step 2:** 对导出克隆的编辑只改克隆；克隆生成后对编辑工程的编辑不改克隆。
- [x] **Step 3:** 一次导出任务开始使用克隆时固定该次所用内容；进行中再编辑不改变这一次成片。
- [x] **Step 4:** 记录单独编辑清单（固定版相对导出开始时快照的差异），在导出结果或任务条上让用户看到。
- [x] **Step 5:** 删除指定付费片段后留空、不前移；锚定字幕留在原时刻；不要直接走 `applyCaptionIntervalEdit` 一类会拒绝删除的路径。这类字幕保留这次删除之前、导出克隆上这条字幕当时的 `timelineRange`；删除发生在任务开始使用克隆之后时，这一次成片仍用任务开始时固定的那一版。
- [x] **Step 6:** 单独编辑导出克隆的界面标明这是导出克隆，不能占用或冒充编辑工程的监视器（不发明控件名）。**接线目标（编码中补写）：** 产品壳尚无独立的「单独编辑导出克隆」专用界面；接到已有的「渲染队列」对话框 `showProfessionalQueue`（`packages/studio_editor_ui/lib/professional_workbench_panels.dart`），这是现有导出任务与结果面。标明文案来自 `ExportClonePresentationHints.marksAsExportClone`；不新造按钮或控件名，不挂到编辑工程监视器。
- [x] **Step 7:** 有进行中的导出任务时，让用户知道正在进行的这一次成片用的是任务开始时固定的那一版，这次之后的单独编辑留给之后的导出（不发明控件名）。**接线目标同上：** 在同一「渲染队列」对话框展示 `ExportClonePresentationHints.inProgressExportUsesTaskFixedContent` 对应的标明；不新造控件名，不占用或冒充编辑工程的监视器。

### Task 7: S1 — 节目合成器接到两个出口（单视频轨、rate=1、无字幕）

**Files:**
- Create: `packages/studio_document/lib/program_frame_pixels.dart`（`ProgramFramePixels`、`scaleProgramFrameProportionally`）
- Create: `packages/studio_document/test/program_frame_pixels_test.dart`
- Create: `packages/studio_document/lib/s1_program_compositor.dart`（S1 合成器入口；未支持诚实拒绝）
- Create: `packages/studio_document/test/s1_program_compositor_test.dart`
- Modify: `packages/studio_document/lib/studio_document.dart`（export）
- Modify（接线）: `packages/studio_editor_ui/lib/studio_workbench_monitor.dart`、`packages/studio_editor_ui/lib/professional_workbench_controller.dart`
- 起点对照：`native/studio_media/src/studio_media.cpp`、`packages/studio_document/lib/timeline_graph.dart`
- **不做：** 不合入旧阶段 1 `76da0a2e` / 两条消费者各自采样的共享裁切

- [ ] **Step 1:** 监视器显示合成器的节目帧，默认导出编码同一合成器的节目帧序列。**已接线（仍未完成）：** Linux 桌面 `studio_demo` 在能加载 `libstudio_media.so` 时注入 `S1NativeCpuFrameSource`；导出读 `fixedProjectJson` 冻结工程；帧率用 `sequenceFrameRate`；`encodeS1ProgramFrameSequence` 条件导出避开 Web `dart:io`。**进展（摘要，t556u）：** 空间上限/native sampleCount 顶到 schema 8192 / 8h@48k；S1 未压缩通路接导出尺寸/帧率；`TimelineVideoGraph`+native 静帧预览+S1 铺画布；native `sm_export`/probe 静帧测试通过；`encodeS1` 用预览源导出图片的测试通过；`admitImageAssetExportSource` 段测试只测辅助函数；**随后**（t581u 后非 Web）`s1_export_video_image_asset_e2e_test` 证明完整 `exportVideo` 单轨 image Asset 走 encodeS1 一次编码（CAS PNG，不经 importVideo(PNG)）；不得宣称预览与导出已经一致。`exportVideo` 在 captureFrames 空时一律走 `encodeS1`（含有声、dissolve、opacity、luma；`videoReencodedAfterCompose=false`）；有声 size/fps remap 专测已证明输出带音频且无二次视频编码；encodeS1 mux 的 `-shortest` 在 1s 夹具上未把节目时长截到序列以下；dissolve/opacity/luma size remap 专测已绿。**已核实（2026-12-11）：** `captureFrames` 非空 + needsRemap 已走 encodeS1 一次编码（`capture_frames_remap_from_encode_s1_test`：`videoReencodedAfterCompose=false`，preEncoderSamples 为画布尺寸节目帧）；门控 `simpleS1UncompressedEncode` 含 `postCompose.needsRemap`，不再二次编码。**仍缺：** dissolve/opacity/luma 在 captureFrames 空时已走 encodeS1；S2 colorBasic 已进 encodeS1（文件 LUT 已进合成器，见 Task 8 / 3.11 第 9 条）；S3 产品壳监视器与 OfflineRenderOutlet 已共 `previewCanPlayProgramAudioFromEvaluator`+`prepareProgramAudio`；Foundation `exportVideo` 的 `renderAudio`≠产品壳 Pulse；S4 字形已部分接线（shaper→coverage、S1/encodeS1；产品 exportVideo 仍拒）；S5/S6；Task 13。不得宣称预览与导出已经一致。
- [ ] **Step 2:** 预览显示改为合成后的等比缩小。**已接线（条件满足时）：** 注入 `nativeFrameSource` 后监视器用 `scaleProgramFrameProportionally` 显示。无原生源时只显示诚实状态文案。

- [ ] **Step 3（用户 t542u，与 S1 同一批；用户 t552u 已授权进入编码切片）：** 参数对齐（设计 3.10）和 S1 一起做。范围是播放器、时间线、导出、代理文件、工程的分辨率、帧率、码率，对齐剪映和 Adobe。不把这一步缩成只去掉监视器长边 128。挡住 4K 的节目帧路径 2048、代理文件长边 128、导出缺少的分辨率档和码率档，列入这一批。本步待其他 bot 审设计补充。字幕导出有条件同意：覆盖 4K 写成宽和高都至少到 3840；帧率不同时每个输出帧只取某一个交付帧已经合成好的节目帧，只复制或丢弃，不混合、不插值；宽高比不同时等比缩放后居中，空出来的地方按合成器背景规则，不裁字幕，不拉伸。这三句已写入设计 3.10。跨端指出代理缺固定尺寸 720P，源解码、`max_pixels` 和 render 也卡在 2048，上限若只到 3840 仍挡 schema 8192；等比放大不在 1.2 第 3 条。音频指出音频码率档和采样率没写，帧率转换不能改节目时长、不能重采样节目声音、不能写成和预览逐交付帧已经一致。这些已补进设计 3.10，仍待再审。跨端再审 `e912b6c2` 时指出：代理 720P 写成固定尺寸 1280×720，源不是 16:9 时没写拉伸还是补边。已改成不拉伸、不在代理文件里补边，输出宽高比与源一致。跨端再指出「算法与 lightweight540p 相同」和竖屏固定宽 720 对不上。已改成 720P 固定短边 720：横屏固定高 720，竖屏固定宽 720。`lightweight540p` 一律固定高，竖屏不同。音频指出 44.1 kHz 转换没写保持节目时长，也没写不在 1.2 第 3 条里。美术设计同意 `892e95c0` 作为规划记录，不是同意进入编码，并指出源的短边已经小于 720 时，短边 720 的公式会把代理放大，文中没写放大还是保持源尺寸。已补：源的短边已经小于或等于 720 时，代理 720P 保持源尺寸，不放大。用户 t550u 指出小于 720 时不应该生成代理。已改成：源的短边小于 720 时不生成代理 720P；等于 720 时同样不生成。已补：转换保持节目时长，不改变音高，不写成 1.2 已经允许的差异。同意之前不改代理 128、2048 和导出预设。

### Task 8: S2 — 滤镜/调色与其他转场
 **编码切片（t552u 起，2026-12-11 核实）：** 已落地 proxy720p 尺寸/`shouldGenerate`、空间上限 8192、导出分辨率/帧率/视频码率档表；**已接** 720P 代理文件生成（`workbench_session.dart` `HighResProxyTier.proxy720p`；`proxy_720p_file_generation_test`）；**已做** 导出 44.1 kHz 转换（`exportVideo` → `remuxExportAudioSampleRate`；`export_audio_sample_rate_remux_test` / `export_video_audio_sample_rate_test`）；未改音频码率档（不发明 kbps）；其他 bot 对 `e25b3436` 的再审未齐，不写成他们已同意；不得宣称预览与导出已经一致。
- [x] **Step 1:** 时间线绑定的 LUT/调色和其他转场进节目合成器。**已编码（2026-12-11 核实）：** `colorBasic`/crop 经 TimelineVideoGraph→sm_preview 进 encodeS1；size remap 专测 `videoReencodedAfterCompose=false`；`admitS2ProgramEffects` 准入 colorBasic/crop/opacity/transform2d + dissolve + **文件 LUT（`lut`/`lut3d`/`fileLut`）**，luma wipe 另计；**文件 LUT 已进同一合成器**：`s2_file_lut.dart` 在字幕前对节目帧做 Dart `.cube` 求值（设计 3.11 第 9 条；缺 cube → `S2_LUT_CUBE_UNAVAILABLE`）；非 dissolve 转场仍拒 `S2_TRANSITION_KIND_UNSUPPORTED`；exportVideo 调用 `admitS2ProgramEffectsFromProjectJson`。**产品写入：** `applyPrefab(lutCube)` / `setLutPreset` 不写 NLE `fileLut`（侧栏示意按设计不算节目）；无 EditOperation；专测改库不算产品入口；不发明界面。不得宣称一致。

### Task 9: S3 — 节目声音同一求值

**Files:**
- 起点：`packages/studio_media/lib/audio_pipeline.dart`、`packages/studio_document/lib/clip_gain.dart`、`packages/studio_document/lib/audio_mix_recipe.dart`、`packages/studio_sdk/lib/studio_sdk.dart`、`packages/studio_editor_ui/lib/studio_editor_ui.dart`

- [x] **Step 1:** 同一个音频求值施加 `officialClipGain` 的静态增益和音量关键帧包络（`hold` / `linear`）。**已编码（仍未完成 S3）：** 播放与导出构造 prepareAudio 片段时写入 `officialClipGainForAudioSegment`；`_prepareAudio` 经 `pcmInputFromAudioSegment` + 分块 `timelineStartForAudioBlock` 交给同一条 `mix48k`。重叠混叠、120 秒、128 片段上限、limiter、内嵌声音策略仍是后续 Step。
- [x] **Step 2:** 重叠片段能混在一起；去掉单次 120 秒的限制；去掉或放宽片段数上限 128（`AUDIO_SEGMENT_LIMIT`），未做到前诚实失败。**已编码（S3 仍未完成）：** `_prepareAudio` 先解码再经 `mixOverlappingAudioSegmentsToSink` 按块调用同一条 `mix48k`，重叠相加；产品 120 秒帽去掉（流式写出，极端 8 小时资源顶仍 `AUDIO_EXPORT_DURATION_LIMIT`）；产品 128 片段帽放宽到 8192，另加解码 PCM 512MB 顶（`AUDIO_SEGMENT_LIMIT`）。limiter / 内嵌声音策略仍是后续 Step。
- [x] **Step 3:** 视频片段内嵌声音若进入节目声音，须由同一个音频求值产出，预览与导出都用这一份；`export-embedded-audio` 不能让成片多出预览没有的声音。**已编码（产品壳出口已接线；语义须分清）：** `collectProgramAudioContributions` + 共用 `includeEmbeddedAudioInProgramAudio`；产品壳 `ProgramCompositorMonitor` + `NativeProductShellProgramAudioEvaluator` 可播 prepareAudio/mix48k；导出经 evaluator `previewCanPlayProgramAudioFromEvaluator` 门闩 mux。Foundation `exportVideo` 里 `renderAudio` 只表示共享 prepareAudio 有贡献，**不是**产品壳监视器已播——已在注释写明。不得宣称预览与导出已经一致。
- [x] **Step 4:** limiter 按同一个用户选择，在同一个音频求值里、总线混音之后施加。**已编码（S3 产品壳仍无节目声音出口；不标 V-024 / I-060）：** `applyProgramLimiterAfterBusMix` 用本工作区已有 `TruePeakLimiterNode`，在 `_prepareAudio` 总线混音写完 `mix.f32` 之后按 `limiterChoice.enabled` 施加；`playTimeline` / `exportVideo` 共用同一 recipe 字段，默认 `enabled: false`。未把 I-060 未合入的 stream/policy 写成共享已有。不为对齐打开默认导出限幅。

### Task 10: S4 — 字幕在合成器内绘制

**Files:**
- 起点：`packages/studio_document/lib/caption.dart`、`packages/studio_document/lib/time.dart`

- [x] **Step 1:** 条目边界按精确有理数比较 `caption.start ≤ frameTime(n) < caption.end`。**已编码：** `captionCoversDeliveryFrame`。
- [x] **Step 2:** `localTimeUs` / `captionDurationUs` 有理数差一次 `tiesToEven`。**已编码：** `captionLocalTimeUs` / `captionDurationUs`。
- [ ] **Step 3:** 按工程画布全尺寸排字，在合成器内绘制字形。**进展（t556u）：** 只读拷入同一 `CaptionMotionSampler`；合成器侧 blit/draw；`studio_text_shaper`→`CaptionGlyphCoverage`；`coverageForCaptionFromFontBytes`；产品壳 `studio_demo` 在有字体时注入 coverage；监视器/导出克隆用 `captionEntriesFromProjectJson`；产品壳 OfflineRenderOutlet 与监视器共用该合成器。**仍缺：** 产品 `StudioWorkspace.exportVideo` 仍 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`（冻结，未改冻结测试）；工程 `fontRefs` 产品字体准入未接（现用 `STUDIO_CAPTION_FONT`/latin 夹具）；`TimelineVideoGraph` 仍拒带字幕工程（采样去字幕再画回）；不得用 Flutter 叠层/libass；不得宣称一致。

### Task 11: S5 — 变速与多轨叠加

- [ ] **Step 1:** 在节目合成器里补变速映射和多轨合成规则；未完成前诚实拒绝。**真实状态（2026-12-11 核实，未宣称一致）：**
  - **多轨叠轨（节目合成器 / 导出 / Foundation 静帧预览）：已实现** — `S1NativeCpuFrameSource` 按轨 order 升序 source-over；`exportVideo` 多轨一律 encodeS1（含非空 captureFrames）；Foundation `previewTimelineDocumentAt` / 播放静帧在 `videoTracks.length > 1` 时走同一叠轨，不建多轨 `TimelineVideoGraph`。专测：`s5_export_multi_track_test`、`s5_multi_video_track_stack_test` 绿。
  - **`admitS5ProgramScope` / `TimelineVideoGraph`：仍拒多轨** — 抛 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`（先于 `tracks.single`）。挡住：直接构造多轨 `TimelineVideoGraph`、`adoptPreservedResources` 等仍走 graph 的入口。**不是**产品监视器/exportVideo 多轨失败；文档勿把该拒绝写成「导出多轨未实现」。
  - **变速：** schema `TimeMap` 仅 `linear` / `piecewise`（未放宽）。`RetimeMap.fromClipTimeMap` 解析二者；piecewise `sourceAt`/invert 已接线（设计 3.11#10）。未知 kind（速度曲线等）及缺 knots → `RETIME_RENDER_NOT_IMPLEMENTED`；倒放/定格/非单调在 piecewise 工厂拒绝（既有 nest 测）。恒定 linear rate≠1 已准入（不再误写「rate≠1 一律 RETIME」）。不得宣称一致。

### Task 12: S6 — 六端落点

- [ ] **Step 1:** 逐端确认能否运行同一个合成器；不能运行的端诚实失败并列入缺口。**进展（t556u）：** 六端矩阵测试：仅 Linux 本工作区可跑；其余五端 `S6_ENDPOINT_COMPOSITOR_UNAVAILABLE`；不标真机/商店/付费通过；Linux≠六端一致。

## 阶段四：测试（在编码之后）

### Task 13: 同一交付帧对照

- [ ] **Step 1:** 比较同一交付帧的预览节目帧（取自合成器输出）与成片抽帧。**2026-12-11 Linux 刚跑证据（未宣称一致）：**
  - **A 合成器预览↔导出编码前节目帧：** `composePixels` 与 encodeS1/`exportVideo`（needsRemap 强制 encodeS1）`preEncoderSamples`（`program-rgba-before-first-encode`）字节相等——`task13_preview_vs_encode_s1_delivery_frame_test` + 新 `task13_export_video_delivery_frame_compare_test` A。
  - **B 成片 MP4 抽帧↔预览：** 测量量化差（例：maxChannelDelta=1，differingPixelCount=224/9216）；设计只允许编码器量化，未发明阈值；近全图重写（ratio>0.95 且 delta>64）会 fail 调查。
  - **产品预览取合成器：** Linux 桌面中心 `ProgramCompositorMonitor`→`composePixels`（task7 接线测）；不是示意叠层。
  - **已修（2026-12-11）：** 非空 `captureFrames` 一律 encodeS1，`preEncoderSamples.stage=program-rgba-before-first-encode`，与 `composePixels` 字节相等（`task13_export_video_delivery_frame_compare_test`）；`exportUsesNativeRender=false`；无二次视频编码。透明度测改为断言合成器节目帧并保留像素断言。editor_ui Flutter 壳测本环境仍可能因 material_ui 未加载。不得宣称一致。
- [x] **Step 2:** 导出克隆验证：克隆生成后编辑编辑工程，克隆不变；编辑克隆，编辑工程不变；任务进行中再编辑不改变这一次成片；单独编辑清单能列出固定版相对快照的差异。**2026-12-11：** `packages/studio_document/test/export_timeline_clone_test.dart` **24 通过**（含 deep-copy、apply 只改克隆、fix 后工作副本再编不影响固定版、`listExportCloneEdits`）。产品壳 enqueue 绑克隆的 widget 测本环境未加载（material_ui exhaustiveness）。未推送；不得宣称一致。
- [ ] **Step 3:** 内嵌声音验证：在会触发内嵌声音进入节目声音的工程上，预览与成片不得出现「成片有、预览无」。**2026-12-11：** `task13_embedded_audio_preview_export_linux_test` **1 通过**：同 flag 时 preview prepare 有 PCM 且 export 复用；export-only 拒绝。AAC 抽声审计（prepFrames=48000，decFrames=48128，+128 近静音尾垫）**不是**声音字节一致证明，也不是监视器已播。未宣称一致。
- [ ] **Step 4:** 声称完成前，按 `verification-before-completion` 提供刚跑过的验证证据。

---

## 自审（`writing-plans` 的 Self-Review）

1. **设计覆盖：** 设计稿第 4 节架构 → Task 5、7；第 6 节导出克隆与任务内固定 → Task 6、13；第 7 节音频（含内嵌声音）与字幕 → Task 9、10；第 8 节错误处理 → 各编码任务的诚实失败；第 9 节测试 → Task 13。v6 正文 3.9 / 4.8 / 3.5 的点均有对应任务：v6 按四份 v5 审核改掉的旧说法是改字，不新增任务；锚定字幕 `timelineRange` 时间基准对应 Task 6 Step 5；进行中导出任务时的界面提示对应 Task 6 Step 7。
2. **占位符与代码块：** 编码任务原先没有附具体代码块，因为接口名称要在实现时确定。四份 v6 审核同意后、编码开始前，已在上文「新建文件与接口名称」补上 Task 5 的路径与行为名；Task 6 及以后的新建路径仍按各任务开始前再补。仍不发明产品界面按钮名。
3. **状态一致：** 四份 v6 审核都同意，按用户 t484u / t485u 进入编码。Task 5 起可编码；测试阶段仍在编码之后。v5 已送审（Task 4 Step 2）；v6 已送审（Task 4a Step 6）。

---

## 编码期修改记录

| 日期 | 文档 | 节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-10 | `docs/superpowers/plans/2026-12-10-preview-export-consistency.md` | Task 6 Step 6–7；Files | Step 6–7 只写「产品壳界面接线仍待做」，未写接到哪一个已有界面 | 写明接到已有「渲染队列」对话框 `showProfessionalQueue`（`professional_workbench_panels.dart`）；产品壳尚无独立单独编辑导出克隆界面；不新造控件名；Files 补 controller / panels | 用户 t485u 缺口 3；设计稿第 6 节第 10 条 |
| 2026-12-10 | `docs/superpowers/plans/2026-12-10-preview-export-consistency.md` | Task 7 Files；新建文件与接口名称 | Task 7 未写新建路径与接口名 | 补 `ProgramFramePixels` / `scaleProgramFrameProportionally` / `S1ProgramCompositor`；明确不合入旧阶段 1 两条消费者 | 用户 t485u Task 7；设计稿第 7 节 |
| 2026-12-10 | 同计划 Task 7 Step 1–2；产品壳接线 | Step 1–2 未接线 | 挂 `program-compositor-frame`；enqueue 绑定导出克隆；S1 拒色块；仍缺 native 源与导出编码合成器帧 | 用户 t485u 继续编码；设计 6.4 |
| 2026-12-10 | `packages/studio_document/lib/export_timeline_clone.dart`；`packages/studio_document/test/export_timeline_clone_test.dart`；`docs/studio/preview-export-consistency/task7-s1-wiring-20261210.md` | Task 6 Step 5；task7 接线 | 工作副本 `removeSpecifiedPaidClipsLeavingGaps` 只改 `clips` 等，不改嵌入的 `projectDocument`，之后 `fixExportCloneForTask` 再合成仍读到删除前的工程文档 | 删除时同步从 `projectDocument` 各轨 `items` 去掉相同 id，留空不前移；只改工作副本；已 fix 的任务内容不变；不发明付费规则或单独编辑入口控件名 | 用户 t503u 继续；task7 诚实缺口 |
| 2026-12-10 | `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`；`packages/studio_editor_ui/test/preview_export_consistency/task7_center_preview_no_prefab_schematic_test.dart`；`docs/studio/preview-export-consistency/task7-s1-wiring-20261210.md` | Task 7 Step 1；`_Preview` 中心预览 | 中心 `ProgramCompositorMonitor` 下面叠 `DefaultWorkbenchLivePreview(session: session)`，按会话 `appliedPrefabs` 画 LUT/转场/字幕样式示意，不是非线编工程经合成器的节目帧 | 中心不再挂这块示意；中心节目画面只剩 `ProgramCompositorMonitor`，无 native 源或合成拒绝时保留现有诚实状态文案；侧栏 `controls: true` 控件保留；中心另一次提交去掉 `MountedCastPanel` 与「预览叠层」示意图 | 用户 t506u |
| 2026-12-10 | `packages/studio_editor_ui/lib/desktop_workbench_shell.dart`；`packages/studio_editor_ui/lib/phase6_workbench_panels.dart`；`packages/studio_editor_ui/test/preview_export_consistency/task7_center_preview_no_cast_or_safezone_schematic_test.dart`；`docs/studio/preview-export-consistency/task7-s1-wiring-20261210.md` | Task 7 Step 1；`_Preview`；`Phase6MonitorOverlayBar` | 中心 `ProgramCompositorMonitor` 下挂 `MountedCastPanel`「原创 2D 占位」；`Phase6MonitorOverlayBar` 另画 180×120「预览叠层」示意图 | 中心去掉 `MountedCastPanel`；去掉「预览叠层」示意图与 `_SafeZonePainter`；保留画幅/安全区选择与侧栏 `controls: true` 姿态控件 | 用户 t506u |
| 2026-12-10 | `packages/studio_document/lib/audio_mix_recipe.dart`；`packages/studio_media/lib/audio_pipeline.dart`；`packages/studio_sdk/lib/studio_sdk.dart`；`packages/studio_document/test/preview_export_consistency/s3_official_clip_gain_prepare_audio_test.dart`；`docs/studio/preview-export-consistency/task7-s1-wiring-20261210.md` | Task 9 / S3 Step 1；`_prepareAudio` / `playTimeline` / `_exportVideo` | 播放与导出共用的 `prepareAudioAsync` → `_prepareAudio` 构造 `PcmInput` 时不传 `gainDb` / `automation`；`compileOfficialMixInputs` 会带 `officialClipGain` 但生产路径未调用 | 新增 `officialClipGainForAudioSegment` / `pcmInputFromAudioSegment` / `timelineStartForAudioBlock`；播放与导出片段都写入同一套字段；`_prepareAudio` 分块混音时施加静态增益与 hold/linear 包络；不另做只给预览或只给导出的增益 | 用户 t503u 继续；设计 3.2 / Task 9 Step 1 |
| 2026-12-10 | `packages/studio_document/lib/audio_mix_recipe.dart`；`packages/studio_media/lib/audio_pipeline.dart`；`packages/studio_document/test/preview_export_consistency/s3_overlapping_prepare_audio_test.dart`；`docs/studio/preview-export-consistency/task7-s1-wiring-20261210.md` | Task 9 / S3 Step 2；`_prepareAudio` | 顺序写文件，`start < cursor` 抛 `AUDIO_SEGMENT_RANGE`；`count > 120*48000` 抛 `AUDIO_EXPORT_DURATION_LIMIT`；`segments.length > 128` 抛 `AUDIO_SEGMENT_LIMIT` | 重叠经同一条 `mix48k` 分块相加；去掉产品 120 秒帽（流式写出，保留约 8 小时资源顶）；128 片段帽放宽到 8192 + 解码 512MB 顶；播放/导出仍共用 prepareAudio，不另开混音 | 用户 t503u 继续；用户 t513u 基座可扩展；Task 9 Step 2 |
| 2026-12-10 | `packages/studio_document/lib/program_audio_contributions.dart`；`packages/studio_sdk/lib/studio_sdk.dart`；`packages/studio_editor_ui/lib/studio_editor_ui.dart`；`packages/studio_document/test/preview_export_consistency/s3_embedded_program_audio_test.dart`；`docs/studio/preview-export-consistency/task7-s1-wiring-20261210.md` | Task 9 / S3 Step 3；`playTimeline` / `exportVideo` / `export-embedded-audio` | `playTimeline` 只收集音频轨；导出勾选可把视频内嵌声加进成片 →「成片有、预览无」 | 共用 `collectProgramAudioContributions`；导出不得在节目声音标志为 false 时单加内嵌声；UI 将同一 `_includeEmbeddedAudio` 传给播放与导出；产品壳 S1 仍无节目声音出口，已记缺口 | 用户 t503u 继续；设计 2.10 / 4.8 内嵌声音规则；群：合入前须他人审查 |
| 2026-12-10 | `packages/studio_document/lib/program_audio_contributions.dart`；`packages/studio_sdk/lib/studio_sdk.dart`；`packages/studio_sdk/tool/audio_qualification.dart`；`packages/studio_audio_dsp/lib/src/program_limiter_after_bus_mix.dart`；`packages/studio_media/lib/audio_pipeline.dart`；`docs/studio/preview-export-consistency/task7-s1-wiring-20261210.md` | Task 9 / S3 Step 3 回填漏洞 + Step 4 limiter | `exportVideo` 用导出勾选回填节目声音标志；prepareAudio 混音后无限幅 | 省略标志按 false，导出单开内嵌拒 `EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH`；混音后按已有 `limiterChoice.enabled` 可选限幅，默认关；不标 V-024/I-060 | 用户 t516u 继续；设计 4.8 limiter 规则；群：合入前须他人审查 |
| 2026-12-10 | `packages/studio_document/lib/product_shell_program_audio.dart`；`packages/studio_editor_ui/lib/program_compositor_monitor.dart`；`packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart`；`packages/studio_editor_ui/lib/professional_workbench_controller.dart`；`docs/studio/preview-export-consistency/task7-s1-wiring-20261210.md` | 产品壳节目声音出口（共用计划） | 监视器与 S1 写死 false、导出可单方面加声 | 共用 `ProductShellProgramAudioPlan`；预览不能播放则 S1 保持 `-an` 且拒导出专用 PCM；仍无 prepareAudio 播放出口 | 用户 t516u 继续；群：合入前须他人审查 |
| 2026-12-10 | `product_shell_program_audio.dart`；`product_shell_program_audio_evaluator.dart`；`program_compositor_monitor.dart`；`professional_workbench_controller.dart`；`s1_offline_program_frame_export_io.dart`；`apps/studio_demo/lib/main.dart`；`task7-s1-wiring-20261210.md` | 产品壳监视器播放 + S1 同源 PCM | 仅共用计划，监视器不播放，S1 恒 `-an` | 注入 Native prepareAudio/Pulse；能播放才 mux 同一 PCM；无媒体则诚实失败 | 用户 t519u 继续；群：合入前须他人审查 |
| 2026-12-10 | `workbench_session.scrubTo`；`product_shell_program_audio.dart`；`product_shell_program_audio_evaluator.dart`；`program_compositor_monitor.dart`；`professional_workbench_controller.dart`；`task7-s1-wiring-20261210.md` | 节目声音运输 / scrub=seek | scrubTo 置 `isPlaying=false` 并 stop；play 反复 open；无 contributions 时导出失败 | scrub=seek（画面重合成 + 已打开则 `seek`+`sample`）；`isPlaying` 才 open+startSample；显式暂停才 stop；空贡献/缺媒体导出静音成片；记 native seek 保 paused 缺口 | 用户 t519u / t521u / t524u / t525u |
| 2026-12-10 | `workbench_session.scrubTo`；`product_shell_program_audio.dart`；`product_shell_program_audio_evaluator.dart`；`program_compositor_monitor.dart`；`task7-s1-wiring-20261210.md` | 拖动播放头 / seek | 拖动一律 seek，且不先暂停；正在播放时 native seek 可能继续出声 | 若 seek 前正在播放：先 native `pause`，再 `seek`，会话 `isPlaying=false`；若 seek 前未播放：只 seek。暂停不是 stop | 用户 t527u |
| 2026-12-10 | `native/studio_media/src/studio_media.cpp`；`pulse_playback.inc`；`packages/studio_sdk/lib/preview_cache.dart`；`packages/studio_document/lib/timeline_graph.dart`；`docs/studio/preview-export-consistency/task7-s1-wiring-20261210.md` | 设计 6.4 S1；S3 Pulse | `preview_pixels` 长边封顶 128；Pulse `total > 120*48000`；`SourcePreviewFrame` / `previewWidth` 拒 >128 | 节目帧返回画布尺寸（源仍 2048）；Pulse 对齐 `prepareAudioMaxSampleCount`；监视器合成后等比缩小保留；proxy `rgba128-pts-v1` 仍 128 | 用户 t531u 继续 |
| 2026-12-10 | `high_res_proxy.dart`；`export_parameter_options.dart`；`studio_media.cpp`；`timeline_graph.dart`；`preview_cache.dart`；相关测试；本计划 Task 7 Step 3 | 设计 3.10 参数对齐编码切片 | 无 proxy720p；空间上限 2048；导出无分辨率/帧率/视频码率档表；`ENCODER_LEVEL_LIMIT` MaxFS 8192 | 用户 t552u 授权编码：proxy720p 尺寸与是否生成；空间上限 8192；抬高我们的 `ENCODER_LEVEL_LIMIT` 以覆盖 8192×8192；导出参数档数据结构。未接 720P 代理文件生成；未做 44.1 kHz 转换；未改音频码率；未改 schema 8192；未宣称预览与导出一致；未推送 | 用户 t552u |
| 2026-12-10 | `high_res_proxy.dart`；`ffmpeg_proxy_transcoder.dart`；`workbench_session.dart`；`proxy_720p_file_generation_test.dart`；`high_res_proxy_and_prerender_test.dart` | 设计 3.10 代理 720P 文件生成 | 只有尺寸计算；转码用 `scale=输出宽:输出高` 拉伸；短边 ≤ 720 时 `plan()` 抛 `ArgumentError` | proxy720p 等比缩放 + 不透明黑 pad + `setsar=1`（先 4:4:4）；`plan()` 返回 null 表示跳过；转码器拒绝手写小源 plan；5000 kbps 仍临时；其他三档不变；未推送；不得宣称预览与导出一致 | 用户 t552u |
| 2026-12-10 | `export_parameter_options.dart`；`render_queue.dart`；`export_output_selection_test.dart` | 设计 3.10 导出档接到导出请求 | 导出档表未被导出请求使用 | `ExportOutputSelection` 挂到 `RenderJob`/`enqueue`；默认跟随序列帧率；named 档可竖屏对调；custom 需调用方尺寸；视频码率档只作标签；界面与 SDK 导出未接；未推送 | 用户 t552u |
| 2026-12-10 | `export_post_compose.dart`；`export_post_compose_io.dart`；`studio_sdk.dart`；`studio_media.cpp`；测试 | 设计 3.10 导出尺寸/帧率进编码 | 选择未进编码；level 4.0 挡 4K | 合成后 remux；level 按宏块选择；校验宽高与 level；未推送；界面未接 | 用户 t552u |
| 2026-12-10 | `export_post_compose*.dart`；`studio_sdk.dart`；逐帧/exportVideo 测试 | 设计 3.10 帧率公式对拍与校验 | `fps` 滤镜非整数不一致；校验无帧率 | 公式精确 remux；校验 fps；exportVideo 探测宽高帧率时长；未推送；界面/44.1 未做 | 用户 t556u |
| 2026-12-10 | `export_parameter_options.dart`；`studio_editor_ui.dart`；`export_post_compose_io.dart`；`studio_sdk.dart`；测试 | 设计 3.10 界面 + 44.1 kHz | 界面未接；仅 48 kHz 成片 | 导出控件+44.1 转换；音频码率档仍缺口；未推送 | 用户 t556u |
| 2026-12-10 | `s1_offline_program_frame_export_*.dart`；`professional_workbench_controller.dart`；测试 | 设计 3.10 S1 首次编码前映射 | S1 未接 outputSelection；二次视频编码 | 未压缩帧映射后一次编码；控制器接线；exportVideo 仍 remux；未推送 | 用户 t556u |
| 2026-12-10 | `audio_io.inc`；`studio_media.cpp`；ceiling 测试；本工作区 .so 重建 | Task 7 S1 native 120s 顶 | sampleCount 120s | 对齐 8h；未推送 | 用户 t556u |
| 2026-12-10 | `caption_delivery_frame.dart`；S4 测试 | Task 10 S4 Step 1–2 | 无命中/采样微秒共用函数 | 有理数命中 + tiesToEven 微秒；Step 3 挡住；未推送 | 用户 t556u |
| 2026-12-10 | `studio_sdk.dart`；`s1_offline_program_frame_export_io.dart`；`export_video_uncompressed_remap_test.dart` | SDK exportVideo 二次编码 | needsRemap 一律 remux | S1 简单无声 needsRemap 走 encodeS1 一次编码；当时复杂/有声仍 remux；未推送 | 用户 t556u |
| 2026-12-10 | `timeline_graph.dart`；`s1_native_cpu_frame_source.dart`；`studio_media.cpp`；图片/静帧测试 | Task 7 S1 图片片段（预览） | streamId=null 挡图；native 无图片；未铺画布 | 承认 image Asset；native 静帧预览；S1 铺画布；未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | 本计划 Task 7 Step 1 缺口表述 | Task 7 S1 图片导出核对 | 同一句写「缺口：图片片段」又写图片进展，易被读成整项完成 | 曾改成「图片仅 S1 预览源落地；导出/native render 仍缺」；**随后** `018b4a9e` 补了 native render 静帧与 encodeS1 图片测试——以本表下一行与 Step 1 摘要为准，本行只作历史 | 用户 t556u |
| 2026-12-10 | `studio_media.cpp`；`image_asset_export.dart`；`studio_sdk.dart`；静帧/图片导出测试；本计划 Task 7 Step 1 | 图片 native render + S1 简单有声一次编码（`018b4a9e`） | 预览有图、render 无静帧；有声 remap 仍 remux；S1 门仅无声 | native `sm_export`/probe 静帧测试通过；`encodeS1` 预览源导出图片测试通过；`admitImageAssetExportSource` 段测试只测辅助函数、非完整 `exportVideo` e2e；S1 简单（含有声）一律 encodeS1，`videoReencodedAfterCompose=false`；转场/effects/captureFrames remap 仍二次；未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `export_video_audio_uncompressed_remap_test.dart`；本计划 Task 7 Step 1；`design.md` §8 | 有声 remap 专测与文档矛盾 | 无「有声+尺寸/帧率 remap」专测；Step 1/修改记录互相矛盾；设计 §8 停在 157 | 补 size/fps 有声 remap 专测（带音频、无二次视频编码、时长≈序列）；核对 encodeS1 `-shortest` 在 1s 夹具未截短；改准 Step 1 与修改记录；设计 §8 补 158+；未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `studio_sdk.dart`；dissolve/opacity/luma uncompressed remap 测试；本计划 Task 7 Step 1 | 转场/effects needsRemap 二次编码 | captureFrames 空仍排除 transitions/luma/effects，needsRemap 走 remux | S1 在 captureFrames 空时一律 encodeS1（dissolve/opacity/luma 走预览同源未压缩帧）；仅 captureFrames 非空仍 remux（≤4 帧交不出整段）；未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `caption_motion.dart`；`caption_program_frame_draw.dart`；S4 字形测试 | Task 10 S4 Step 3 字形 | 无 sampler、无合成器内绘制 | 拷入 CaptionMotionSampler；合成器侧全画布 blit/draw + 拒绝监视器尺寸排字；text_shaper 接线仍缺；未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `caption_shaper_coverage.dart`；`caption_s1_compose.dart`；`s1_program_compositor.dart`；`GlyphRaster.origin`；设计 §8；S4 测试 | Task 10 S4 Step 3 排字接线 | text_shaper 未接；S1/encodeS1 未画字幕 | SharedTextShaper→CaptionGlyphCoverage；S1/encodeS1 可画；视频采样去字幕再画回；产品 exportVideo 仍拒；未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `s2_program_effects.dart`；`studio_sdk.dart`；colorBasic remap 测试；设计/计划 | Task 8 S2 Step 1 | 无 S2 准入与 colorBasic remap 专测 | colorBasic encodeS1 专测绿；admitS2 拒文件 LUT/非 dissolve；exportVideo 调用准入；未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `studio_sdk.dart`；S3 语义测试；本计划 Task 9 Step 3 | previewCanPlay vs renderAudio | Foundation 用 renderAudio 冒充 previewCanPlay | 注释分清 Foundation 共享 prepareAudio ≠ 产品壳 Pulse；专测贡献存在≠可播；产品壳仍走 evaluator；未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart`；`professional_workbench_controller.dart`；`professional_workbench_panels.dart`；`export_clone_queue_marks_test.dart`；设计 §8 行 206 | Task 13 Step 2 单独编辑清单 | 清单是全部编辑摘要，含任务固定之后的编辑；渲染队列不展示清单 | 清单改为固定版（未固定时为工作副本）相对导出开始时快照的结构差异；固定后的工作副本编辑不进这一次清单。渲染队列已有对话框显示清单，不新造按钮。旧摘要断言改为结构差异断言。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart`；设计 §8 行 207 | Task 13 Step 2 单独编辑清单 | 只删内嵌 projectDocument 片段时写成内容变化 | 有 projectDocument 时以工程文档轨道片段判断删除/新增；专测先红后绿。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `studio_sdk.dart`；`export_video_audio_sample_rate_test.dart`；设计 §8 行 208 | 设计 3.10 44.1 kHz 二次 AAC | encodeS1 已在首次编码前转换；SDK 之后再 remux | encodeS1 已回传相同 `exportAudioSampleRateHz` 时跳过第二次 remux；校验样本数仍按保持时长换算。专测断言 `audioSampleRateAppliedInEncodeS1` 为 true。native 路径不写该字段，仍 remux。未推送；不得宣称一致 |
| 2026-12-10 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart`；设计 §8 行 209 | Task 13 Step 2 单独编辑清单 | 带 id 字幕只改顺序不列出 | 两边共有的字幕 id 比较先后；顺序不同列出「字幕顺序变化」。专测先红后绿，+20 全过。未推送；不得宣称一致 |
| 2026-12-10 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart`；设计 §8 行 210 | Task 13 Step 2 单独编辑清单 | projectDocument 轨道片段以外合成一条笼统说明 | 工程文档字幕按 id/顺序单列；其余顶层键按键名列出。专测先红后绿，+21 全过。未推送；不得宣称一致 |
| 2026-12-10 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart`；设计 §8 行 211 | Task 13 Step 2 单独编辑清单 | 只从平面 clips 删片段写成内容变化 | 有 projectDocument 时内容变化只比工程文档；平面 clips 单独列出删除/新增/内容。专测先红后绿，+22 全过。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `workbench_session.dart`；proxy 专测；设计 §8 行 212 | 设计 3.10 产品壳演示 proxy720p | 演示硬编码 4K 且走 quarter | preferredTier=proxy720p；可设源尺寸；短边≤720 跳过。未改 128 元数据。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `export_timeline_clone.dart`；`export_timeline_clone_test.dart`；设计 §8 行 213 | Task 13 Step 2 单独编辑清单 | 带 id 片段只改顺序不列出 | 平面 clips 与工程文档轨道片段共有 id 比较先后；顺序不同列出「片段顺序变化」。专测先红后绿，+24 全过。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `studio_sdk.dart`；`s1_native_cpu_frame_source.dart`；产品壳；设计 §8 行 214 | 工作台无 blob 素材的画面采样 | 画面在 TimelineVideoGraph 可写准入失败，声音可打开外部文件 | 采样副本导入本地文件为 original blob 并标 ready；不持久化、不写 externalLocator。预览与 S1 专测通过。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `professional_workbench_controller.dart`；stale cache 专测；设计 §8 行 215 | 智能渲染缓存跳过合成器 | 缓存命中在合成器分支前直接完成 | 合成器已绑定且非纯音频时不采用非合成器缓存命中。专测先红后绿。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | proxy demo 接线；设计 §8 行 216 | 演示 proxy720p 源片与尺寸 | 路径和输出目录未接，尺寸默认 4K | 媒体库视频原文件 + 渲染输出目录；宿主探测宽高。专测探测 854×480 跳过。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-10 | `workbench_session.dart`；节目声音两处 locator Map；节目声音原文件专测；设计 §8 行 217 | 节目声音 locator 跟随代理 | 监视器与 S1 导出节目声音用 `session.mediaSources` 补 locator，代理模式下是代理文件 | 新增 `originalMediaBinUriByAssetId`，两处改用媒体库原文件 URI。专测先红后绿（监视器、S1 导出）。未推送；不得宣称一致 | 用户 t556u / t557u / t558u |
| 2026-12-10 | `studio_sdk.dart` `_exportVideo`/`playTimeline`；SDK missing 素材专测；设计 §8 行 218 | SDK 导出/播放在采样准入前可写准入 | 对 `current` 可写准入拒绝 missing 工作台素材；占位流事实触发 `TIMELINE_SCALING_UNSUPPORTED` | 先算采样副本用于准入与媒体解析，身份 `snapshot` 仍为 `current`；采样副本上补占位流事实。专测先红后绿；存储仍 missing。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `timeline_graph.dart`；S1 原生帧源；SDK `exportVideo`；视频源/画布专测；设计 §8 行 219 | 视频源尺寸≠序列画布 | 构图前 `TIMELINE_SCALING_UNSUPPORTED` | 合成器采样路径可选允许尺寸不同，解码后等比适配到节目画布；native 导出分支与 preserved adoption 保留拒绝。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 视频源/画布专测 fixture 路径；设计 §8 行 220 | 专测从仓库根找不到 fixture | 写死 `../../fixtures/...` | 测试内按仓库根、包目录依次查找。两种目录下均通过。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `studio_sdk.dart` `previewTimelineAt`；视频源/画布专测；设计 §8 行 221 | Foundation 静止预览拒绝源尺寸≠画布 | `TIMELINE_SCALING_UNSUPPORTED`，帧为源尺寸 | 静止预览允许尺寸不同并适配到序列画布；adoption 保留拒绝。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `studio_sdk.dart` `_renderTimelineFromAudioClock`；音频时钟原片/画布专测；设计 §8 行 222 | Foundation 播放画面读 rgba128 代理 | 简单分支强制存储代理；源≠画布拒绝 | 原片采样+适配画布；有代理才算 proxyIndex。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `playTimeline` 持久音频流匹配；占位流 id 专测；设计 §8 行 223 | 工作台 `$assetId-audio` 对不上探测流 | singleWhere Bad state | `_probedStreamFor` + 去 id 比较。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 视频源/画布专测补大于画布用例；设计 §8 行 224 | 缺 1920×1080→720×1280 专测 | 仅有小于画布用例 | 补 S1 专测，生产未改。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `studio_sdk.dart` Foundation 多视频轨 S1 叠轨；专测；设计 §8 行 225 | 静止预览与音频时钟多轨拒绝 | `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED` | 多轨走 S1 叠轨与交付网格；单轨与 graph 拒绝不变。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `studio_sdk.dart` 源≠画布 captureFrames→encodeS1；专测；设计 §8 行 226 | 非空 captureFrames 源≠画布拒构图 | `TIMELINE_SCALING_UNSUPPORTED` | 预扫描 mismatch 改走 encodeS1 适配画布抽帧；源=画布仍 native。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 多轨不同尺寸视频专测；设计 §8 行 227 | 缺两视频轨不同源尺寸且都≠画布叠轨专测 | 仅有上层图片 letterbox | 补 S1 专测（480×360 画布，下 320×180 / 上 80×80），生产未改。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `studio_sdk.dart` 多轨交付帧 floor；专测；设计 §8 行 228 | playhead→delivery 用 tiesToEven | 帧区间后半跳下一帧 | 改为 Rounding.floor（设计 3.5）；duration frameCount 仍 tiesToEven。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 监视器交付帧有理数 floor；专测；设计 §8 行 229 | us~/frameUs 截断 | 帧尾提前进下一帧 | playheadUs→Q→floor；记录导出 10s 下限与整数 ceil frameCount，未改。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | S1 导出 frameCount 跟序列时长；专测；设计 §8 行 230 | 10s 会话垫导致交付帧越界 | `S1_DELIVERY_FRAME_OUT_OF_RANGE` | fixedProjectJson duration→tiesToEven frameCount；尺垫保留。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 产品渲染队列导出档 + enqueue 钉 selection；专测；设计 §8 行 231 | 队列无档控件；enqueue 不传 outputSelection | 任务恒为 raw | 复用 foundation option key/label；入队钉住；S1 收钉住的 selection；码率档仍仅标签。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | S1 encode 遵守入队 ExportPreset codec/container；专测；设计 §8 行 232 | encodeS1 写死 libx264/mp4；controller 不传 preset | ProRes/WebM 名实不符 | 传 `started.preset`；prores/webm 复用既有映射；h264 字节行为不变。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `s1_offline_program_frame_export_io.dart`；`professional_workbench_controller.dart`；`audio_only_export_uses_program_pcm_test.dart`；设计 §8 行 233 | 产品纯音频导出绕开节目声音 | audioOnly→trim/concat 任意绑定媒体；可命中非节目声缓存 | 准备节目 PCM→m4a/AAC（256 kbps 预设）；44100 同 encodeS1 aresample；不可播/无贡献诚实失败；跳过 SmartRenderCache。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `professional_workbench_controller.dart`；`unbound_compositor_h264_fails_honestly_test.dart`；设计 §8 行 234 | 非纯音频未绑合成器走 trim/concat 或 SmartRenderCache | 监视器拒色块却可出非节目帧成片 | 未绑定/native=null 诚实失败（先于缓存与回退）；S1/纯音频不变。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | `professional_workbench_controller.dart`；`task7_export_compositor_gap_test.dart`；设计 §8 行 235 | 入队说明仍称默认导出非合成器；不可达 trim/concat 尾段 | 行 234 已让未绑定非纯音频诚实失败，说明仍写旧句 | 说明改为执行时诚实失败；删除不可达尾段。更宽失败在 `4b9f1475` 已存在。finisher bake 钉住但导出不读。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 钉住的 finisher bake 诚实失败；专测滚动与帧边界；设计 §8 行 236 | bake 钉住但不被 S1/节目 PCM 读取；入队按钮在测试面外；41666µs 不是 24fps 帧 1 | 非空钉住 bake 在导出执行时诚实失败；Phase 37.05 改断言失败而非 fallback executor；`ensureVisible` 入队；scrub 用 41667。未把 bake 接入合成器。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 产品渲染任务钉住入队时的导出克隆；克隆记录内嵌声音与限幅；专测；设计 §8 行 237 | 后一次入队替换控制器唯一导出克隆；克隆载荷写死内嵌 false、限幅 false | 较早排队任务执行时可能读到后来的克隆；限幅与内嵌声音不随任务固定 | 入队把任务固定克隆写入 `pinnedParameters['exportCloneTaskFixedTimeline']`；载荷写入当时的内嵌声音与限幅；S1/纯音频执行优先读该任务钉住的克隆。S1 导出帧率仍用执行时 `sequenceFrameRate`，未改。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | S1 导出序列帧率读任务钉住的导出克隆；专测；设计 §8 行 238 | S1 `fpsNum`/`fpsDen` 用执行时控制器 `sequenceFrameRate` | 入队后改序列帧率会改变较早任务的交付网格 | 克隆载荷写入入队时序列帧率；S1 优先读该任务钉住的克隆。输出档导出帧率仍来自任务的 `outputSelection`。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 产品导出节目声音钉住入队时媒体库 URI；专测；设计 §8 行 239 | 执行时用当前媒体库 URI 覆盖 `externalLocator` | 入队后换路径会改变排队任务的节目声音来源 | 入队钉住媒体库原始 URI 映射；S1/纯音频执行优先读该任务钉住的映射。blob 优先与画面采样 resolver 未改。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 导出画面采样用任务钉住的媒体库 URI；专测；设计 §8 行 240 | 素材未就绪时画面采样用当前 live resolver；不能把路径写入 schema Id 的 `externalLocator` | 入队后换路径会改变排队导出画面 | 快照增加 `mediaBinUriByAssetId`；产品导出带上该任务入队钉住的映射；admit 在映射非 null 时不回退 live resolver。监视器仍用 live。blob 已就绪与同路径字节原地替换未固定。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 入队快照导出媒体字节；专测；设计 §8 行 241 | 入队只钉住媒体库 URI；同路径原地改写会改变这一次导出读到的字节 | 设计 3.9 第 2 条：导出期间替换源文件不得改变这一次画面和声音；行 239–240 只固定路径 | 可选 `exportMediaSnapshotCopier`；Linux demo 入队复制到 `$dataRoot/export-media-snapshots/job-*/` 并钉住 snapshot `file://`；缺失/非本地/抛错回退原始 URI；控制器无 dart:io；Web 未接线仍只钉路径；ready-blob（内容寻址）已固定，本切片覆盖无 blob URI 路径；快照未清理、demo 无专测、同步复制可能拖住入队。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | demo 节目声音求值接 `resolveBlobFile`；接线专测；设计 §8 行 242 | demo `NativeProductShellProgramAudioEvaluator` 未传 `resolveBlobFile`，有 blob 时声音落到 locator | 画面 admit 优先 blob，声音未接线会与画面分叉 | demo 传 `workspace.resolveBlob`；无 blob 仍走钉住 URI/快照；Web 不改。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-10 | 产品节目声音施加会话/钉住片段静态增益；专测；设计 §8 行 243 | 产品 NLE 不把 `gainDb` 写入 gain 效果；prepare 忽略 `clipGainsByClipId` | 监视器与导出节目声音都不反映 `setClipGain`；钉住的静态增益未进混音 | `patchProductShellClipStaticGains` 写到求值副本；监视器用 live；导出优先钉住克隆；有音量关键帧包络则不覆盖；专测先红后绿。未推送；不得宣称一致 | 用户 t558u |

| 2026-12-10 | 产品节目声音施加会话片段静音与轨道 solo；专测；设计 §8 行 244 | 片段 muted 与轨 solo 未进 collectProgramAudioContributions；导出克隆不钉 clips[].muted | 监视器/导出节目声音仍可听见静音片段与非 audible 轨 | 贡献收集实现 solo 与求值副本片段 muted；钉住 clips[].muted；监视器 live、导出钉住；不改 enabled/画面。专测先红后绿。未推送；不得宣称一致 | 用户 t558u |

| 2026-12-10 | 专业 NLE 重新发布保留会话片段静音/静态增益与轨道 visible/gainDb；专测；设计 §8 行 245 | `professional_nle_adapter.dart` `_publish` 重建会话片段只保留 `assetId`/`selected`，重建轨道只带 locked/muted/solo | 专业 NLE 编辑（`applyNle`）或 `bindNleDocument` 后，会话片段 `muted`/`gainDb` 与轨道 `visible`/`gainDb` 回到默认，行 243/244 的监视器与导出钉住读不到它们 | 同 id 的 previous 会话片段保留 `muted`/`gainDb`，新 clip id 保持默认、不从分割父片段继承；同 id 的 previous 会话轨道保留 `visible`/`gainDb`；轨道 muted/solo/locked 仍来自 NLE 轨道。不写工程 Clip JSON、不改 `enabled`。专测先红后绿（0/2 → 3/3）。未推送；不得宣称一致 | 用户 t558u |

| 2026-12-10 | `nleDocument` 保留字幕轨 `kind=caption`；专测；设计 §8 行 246 | getter 重建轨道把非音频轨写成 `video` | 字幕条目要求字幕轨，getter 报 `CAPTION_TRACK_MISMATCH`，监视器与导出都读不到工程字幕 | 已存轨道 kind 为 caption 时保留。不放宽字幕/fontRefs。专测断言绑定后字幕轨仍为 caption。未推送；不得宣称一致 | 用户 t558u |

| 2026-12-10 | 监视器快照用可选 `captionSequenceFps` 提供字幕序列帧率；专测；设计 §8 行 247 | 监视器不设 `fixedProjectJson`，字幕帧率只从该字段读 | 有字幕时监视器抛 `S4_CAPTION_SEQUENCE_FPS_REQUIRED`，导出因钉住 fixed 可以读到帧率 | 快照可选 `captionSequenceFps`；监视器写入 live 根序列帧率；不把 live 工程塞进 `fixedProjectJson`。专测：fixed 为 null、fps 30/1、节目帧显示。未推送；不得宣称一致 | 用户 t558u |
| 2026-12-11 | 设计 §3.11 剩余缺口规则补充；设计 §8 行 248 | 片尾播放头、作业结果时长、导出克隆单独编辑、代理 128、字幕与 fontRefs、Web 快照、播放中声音、混音、LUT、分段变速、六端、音频码率未写成可审规则，部分被记成冻结 | 用户 t560u：写清审核，没有需要冻结的功能 | 新增 3.11，写成待其他 bot 审的规则。同意前不按本条改产品代码。未推送；不得宣称一致 | 用户 t560u |
| 2026-12-11 | 设计 §3.11 第 3、7、8 条；设计 §8 行 249 | 第 3 条没写页内标明；第 7 条没写轨道静音；第 8 条未判断轨道 gainDb | 美术设计对 `41098bd7` 的审查 | 采纳页内标明、播放中轨道静音重新准备、轨道 gainDb 属于节目声音。仍待其他 bot 再审。未推送；不得宣称一致 |
| 2026-12-11 | 设计 §3.11 第 2、7、8 条；设计 §8 行 250 | 作业结果范围没写全；轨道增益钉住位置要写清；轨道静音的范围有争议 | 跨端、音频对 `41098bd7` 的审查 | 三处作业结果都改用钉住的序列节目时长。轨道增益钉在任务固定的导出克隆。会话轨道静音和 solo 不收窄成只指音频轨。仍待再审。未推送；不得宣称一致 |
| 2026-12-11 | 设计 §3.9 第 7、9 条；§5 第 9 条；§3.11 第 3 条；设计 §8 行 251 | 要求用户能打开导出克隆单独编辑 | 用户 t561u：导出克隆不用给用户单独编辑，只是代码逻辑层的编辑 | 取消用户单独编辑入口。单独编辑只在代码逻辑层，清单仍让用户看到差异。待其他 bot 再审。未推送；不得宣称一致 | 用户 t561u |
| 2026-12-11 | 设计 §3.11 第 4 条；设计 §8 行 252 | 产品代理分辨率被写成还要再审 | 用户 t562u：产品代理分辨率前面已经讨论过 | 改为引用 3.10，不再重新送审分辨率规则。未推送；不得宣称一致 | 用户 t562u |
| 2026-12-11 | 设计 §3.11；设计 §8 行 253 | 字幕绘制、字体哈希、Web 字体字节、piecewise 源锚定字幕未写进 3.11 | 字幕导出对 `41098bd7`；音频、跨端对 `2035f309` | 采纳字幕侧补充。不把第 7 条收窄成只处理音频轨。第 2 条已在 `cb978fe1` 写过。未推送；不得宣称一致 |
| 2026-12-11 | 设计 §3.11 第 3、7、10 条；§9.5 的 H、E；设计 §8 行 254 | 9.5 的 H、E 仍写单独编辑导出克隆的界面；字幕轨会话静音和 solo 没点明；piecewise 源锚定字幕的逆映射实现注意没写 | 采纳跨端、字幕导出、音频对 `6761c6cc` 的不挡同意的补充。H、E 标明为当时的审核记录。第 3 条补克隆上字幕仍按 3.9 第 5 条。第 7 条补字幕轨，并写明 `track.visible` 不算节目声音。第 10 条补本地时间加宿主起点、起终点分别逆映射、保留 `ANCHOR_OUT_OF_RANGE`。仍待再审。不改产品代码。不推送，不合入。不得宣称预览与导出已经一致 |
| 2026-12-11 | 设计 §3.11 第 4 条；设计 §8 行 255 | `rgba128-pts-v1` 是否还需要没有评估 | 用户 t568u 要求评估是否需要，不要就删，要就改成合适的。评估为产品不需要，写明删除范围并保留带 `proxyRefs` 的旧工程可读。待其他 bot 审，同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 |
| 2026-12-11 | 设计 §3.11 第 4 条；设计 §8 行 256 | 删除范围没写 `source skipped` 状态行 | 采纳音频对 `b917cc67` 的审查：该行随删除去掉，不再当成跳帧统计。仍待其他 bot 审。同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 |
| 2026-12-11 | 设计 §3.11 第 4 条；设计 §8 行 257 | 删除范围没写取消生成和清内存缓存两个按钮 | 采纳美术设计：「Cancel proxy build」随删除去掉。「Clear memory cache only」不整颗删除，因为它还清原始媒体源帧缓存 `sourcePreviewCache`。仍待其他 bot 审。同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 |
| 2026-12-11 | 设计 §3.11 第 4 条；设计 §8 行 258 | 删除生成流程后，旧工程的代理重新生成校验和播放加载可能失败 | 采纳跨端、字幕导出：归档恢复和采纳保留资源不再重新生成代理，仍按 `validateProxyResourceBytes` 核对；播放不再读代理 blob。仍待其他 bot 审。同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 |
| 2026-12-11 | 设计 §3.11 第 4 条；设计 §8 行 259 | 「这一行随删除去掉」可能读成删掉整个状态行 | 按美术设计：只去掉 `source skipped` 这一段，状态行其余部分保留；产品代理控件保留。仍待其他 bot 审。同意前不删代码。不推送，不合入。不得宣称预览与导出已经一致 |

| 2026-12-11 | `program_compositor_monitor.dart`；`professional_workbench_controller.dart`；专测；本计划编码期修改记录 | 设计 3.11 第 1、2 条 | 播放头越界抛 `S1_DELIVERY_FRAME_OUT_OF_RANGE`；作业 `durationUs` 写尺子垫 | 监视器夹到最后交付帧或画布不透明黑；三处作业结果写钉住序列节目时长。提交 `00256b43`。未推送；不得宣称一致 | 用户 t556u/t570u |
| 2026-12-11 | `product_shell_program_audio.dart`；`program_compositor_monitor.dart`；`professional_workbench_controller.dart`；专测 | 设计 3.11 第 7、8 条 | 轨道 `gainDb` 不进节目声音；播放中改增益/静音/solo 不重新准备 | 钉住 `trackGainsByTrackId`；监视器/导出施加 clip+track；播放中指纹变化则从播放头 reprepare。提交 `98f4b7d6`。未推送；不得宣称一致 | 用户 t556u/t570u |
| 2026-12-11 | `local_admission.dart`；`studio_sdk.dart`；`s4_font_refs_local_writable_test.dart` | 设计 3.11 第 5 条（部分） | `exportVideo` 非空字幕拒 `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`；`fontRefs` 拒可写 | 去掉该闸门；encodeS1 带工程字幕条目；允许 `fontRefs`/`defaultFontRef` 可写；演示字体不冒充 `fontRefs`。断言旧拒绝的 field_invert/UI 测试尚未改。提交见 HEAD。未推送；不得宣称一致 | 用户 t556u/t570u |
| 2026-12-11 | `studio_sdk.dart`；`s1_native_cpu_frame_source.dart`；`timeline_graph.dart`；`caption_program_frame_draw.dart`；`caption_shaper_coverage.dart`；`edit_gesture.dart`；字幕 SDK/UI 测试；`hw_codec_diagnostics_panel.dart`；本计划编码期修改记录 | 设计 3.11 第 5 条 | SDK 非空字幕拒 `CAPTION_RENDER`；`fontRefs` 拒可写；测试仍断言旧拒绝 | encodeS1 画工程字幕；`ignoreCaptionsForSampling`；缺字形 `S4_CAPTION_GLYPH_UNAVAILABLE`；演示字体回退链 `STUDIO_CAPTION_FALLBACK_FONTS`；ASS/font 素材补 bt709；SDK 字幕批 130 通过/1 失败（`multi_move` 像素在干净 a5d528fa 同失败，既有缺口）；UI `caption_path` 在干净 a5d528fa 同失败（ListView 命中），已修 hw-codec setState 与 ExpansionTileController。未推送；不得宣称一致 | 用户 t556u/t570u/pt570u |
| 2026-12-11 | `studio_editor_ui.dart`（错误条移出 ListView）；`caption_move_clip_ui_test` 定位/展开；调用 `expectExportVideoDrawsProjectCaptions` 的 UI 测加 `LiveTestWidgetsFlutterBinding`；若干 `settleIO` 400→1500；`s4_monitor_caption_sequence_fps_test` 覆盖 stub；撤掉字幕面板 ExpansionTileController/`maintainState`；本计划编码期修改记录 | 设计 3.11 第 5 条（界面证明） | UI 字幕批大量因 `caption-path`/setState/fake-async 下 export 挂起/`error` 在列表外卸载而失败；ASS/official sidecar 期望 `error` 控件 | 错误条改 Column 顶栏常驻可命中；Live binding 使 encodeS1 在 widget 测可完成；settleIO 加长修 media-busy 既有超时；fps 监视器 stub 不再返回 null（诚实缺字形）。batch3：64 文件曾 55 通过/9 失败；修复后原 9 失败均已单独重跑通过（含 ass/sidecar/insert/marker/overwrite/ripple*/s4 fps/move）。未推送；不得宣称一致 | 用户 t556u/t570u |
| 2026-12-11 | `program_compositor_monitor.dart`（复核 `98f4b7d6`）；`program_audio_fingerprint_reprepare_test` 等；本计划编码期修改记录 | 设计 3.11 第 7、8 条复核 | 播放中指纹变化 reprepare；seek 规则 | needsReprepare：stop→prepare→从夹紧播放头 play；scrub：pause+seek 非 stop。编辑 UI 音频 15 通过；SDK playback ops 2 通过。无产品代码改动。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `s4_monitor_caption_sequence_fps_test.dart`；`s4_caption_null_glyph_refuses_test.dart`（核对） | 设计 3.11 第 5 条假字形 stub | 2x2 假字形可能掩盖缺字形 | 改为 `coverageForCaptionFromFontBytes` 读 `STUDIO_CAPTION_FONT`；null 覆盖诚实拒绝专测仍通过。未推送；不得宣称一致 | 用户 |
| 2026-12-11 | `professional_workbench_controller.dart`（requireExportMedia/FontSnapshot + exportFontSnapshotUriPinKey）；`web_export_media_snapshot_required_test.dart`；`apps/studio_web` `export_media_snapshot_web.dart` + main 接线；`web_export_media_snapshot_wiring_test.dart`；本计划编码期修改记录 | 设计 3.11 第 6 条 | Web 入队只钉路径；复制失败会回退 live URI | require 标志下无 copier/抛错/缺 URI 诚实失败 `EXPORT_MEDIA_SNAPSHOT_REQUIRED`/`FAILED`、`EXPORT_FONT_SNAPSHOT_FAILED`；成功则钉 snapshot URI（含字体 pin）；Web 壳 require=true + 内存字节→blob URL 快照，缺字节抛错；studio_editor_ui 无 dart:io。Linux demo 仍可选 soft-fallback。专测 6+2 通过。未推送；不得宣称一致 | 用户 |
| 2026-12-11 | `s2_file_lut.dart`；`s1_program_compositor.dart`；`s2_program_effects.dart`；`program_compositor_contract.dart`（programEffects）；`program_compositor_monitor.dart`；`s2_file_lut_in_compositor_before_captions_test.dart`；admit/SDK 专测改断言；本计划编码期修改记录 | 设计 3.11 第 9 条 | 文件 LUT 抛 S2_LUT_FILE_NOT_IMPLEMENTED；侧栏 live LUT≠节目；ffmpeg lut3d 冒充 | admit 准入 lut/lut3d/fileLut；S1 在字幕前对节目帧做 Dart `.cube` 求值；缺 cube 诚实 `S2_LUT_CUBE_UNAVAILABLE`；不用 ffmpeg lut3d；监视器用 programEffects。专测 4+3+2 通过。未推送；不得宣称一致 | 用户 |
| 2026-12-11 | `retime.dart`（fromClipTimeMap/clipSourceOffsetAt）；`caption.dart` 源锚定 invert；`timeline_graph.dart`；`audio_mix_recipe.dart`（mapRetimeStereoPcm）；`audio_pipeline.dart`；`s1_native_cpu_frame_source` / `product_shell_program_audio_evaluator` / `studio_sdk`；`s5_piecewise_retime_source_at_test`；`s5_retime_both_sides` 改 admit；本计划编码期修改记录 | 设计 3.11 第 10 条 | piecewise 拒 RETIME_RENDER；源锚定只用 linear rate | 画面与声音共用 RetimeMap.sourceAt；源锚定起终点分别 invert + 宿主 timeline start；保留 ANCHOR_OUT_OF_RANGE；曲线仍诚实拒绝。专测 5+既有 retime/audio/SDK 全绿。未推送；不得宣称一致 | 用户 |
| 2026-12-11 | `web_media_probe.dart`；`apps/studio_web/lib/main.dart` mediaProbe；`professional_workbench_controller` 入队自动收集 fontRefs；wiring 专测；本计划编码期修改记录 | 设计 3.11 第 6 条遗留 | require=true 但导入未 registerMediaBytes，产品 Web 导入后导出必失败 | webMediaProbe fetch 后 registerMediaBytes；壳 mediaProbe 接线；入队空 exportCaptionFontRefs 时从工程 fontRefs/captionFonts 收集。未推送；不得宣称一致 | 用户 |
| 2026-12-11 | `retime.dart` clipSourceOffsetAt；dissolve/luma 回归；本计划编码期修改记录 | 设计 3.11 第 10 条回归 | linear 也走 sourceAt 域检查，dissolve/luma 片外采样抛 INVALID_RANGE | linear 恢复 rate*local 无夹紧；piecewise 夹紧后 sourceAt。dissolve/luma remap 专测绿。未推送；不得宣称一致 | 用户 |
| 2026-12-11 | 界面字幕 64 整批 `/tmp/ui-caption-batch4`；12 文件 HEAD 重跑 `/tmp/ui-caption-batch4-rerun`；document/SDK/editor_ui 第 1/2/5/7/8 回归；本计划编码期修改记录 | 整批与回归记录 | 批内曾 52 PASS / 12 FAIL（13:21 编译中间态 nleDocument）；HEAD `afd86dc4` 重跑该 12 文件 **12 PASS / 0 FAIL**；有效 64/64。document pec 114 PASS；SDK key（dissolve/luma/retime/lut/playback）11 PASS；editor_ui 1/2/5/7/8 关键 26 PASS。Web 导入已接线 webMediaProbe→registerMediaBytes；未注册字节入队仍诚实失败。未推送；不得宣称一致 | 用户 |
| 2026-12-11 | `s1_program_compositor.dart` sync compose discard Future；`s1_sync_compose_refuses_async_source_without_orphan_test.dart`；SDK pec 整跑 `/tmp/sdk-pec-head/full-after-orphan.log`；a5d 对照 `/tmp/sdk-pec-contrast/`；`multi_move` rebuilt vs agent；本计划编码期修改记录与 §3.11 状态 | SDK pec 曾 85/5 或 89/1；旧日志 83/7 多用 agent `libstudio_media.so`；`multi_move` index137 差 8 | 1) agent.so：320→128、Pulse 121s PLAYBACK_RANGE、PNG whitelist FFMPEG、multi_move 像素差——均为既有 native/代理缺口，依赖尚未同意删除的 rgba128 路径，不删代码。2) 干净 a5d 与 HEAD 同败：`s1_native_cpu_frame_source` sync compose 调用异步源后抛 `S1_USE_COMPOSE_ASYNC` 仍留下孤儿 Future，tearDown 关库后报 database closed——本轮修：discard Future。3) rebuilt.so 下 SDK pec **90 PASS / 0 FAIL**；`multi_move` REAL linked4 **PASS**（差异在 preview 采样 native，非合成/编码前捕获的 Dart 分叉）。未推送；不得宣称一致 | 用户 |
| 2026-12-11 | `export_media_snapshot_web.dart` hasMediaBytes；`registerWebExportMediaUris`；`apps/studio_web/lib/main.dart` session listener；wiring 专测；本计划 | 设计 3.11 第 6 条种子/恢复媒体未 register | 会话 media-bin URI 变更时尝试 fetch+register；仍缺则入队诚实失败。未推送；不得宣称一致 | 用户 |


## §3.11 实现与验证状态（2026-12-11，HEAD 本轮；不得宣称预览与导出已一致）

| 条 | 内容 | 实现 | 验证 | 仍缺 |
| --- | --- | --- | --- | --- |
| 1 | 播放头 ≥ 序列时长显示最后交付帧 | 有 `monitor_playhead_past_sequence_clamps_last_frame_test` | 已有专测 | 未宣称六端 |
| 2 | 作业 `durationUs` 用序列节目时长 | 有 `job_result_duration_uses_sequence_not_ruler_test` | 已有专测 | 未宣称六端 |
| 3 | 导出克隆只在代码逻辑层单独编辑 | `applyExportCloneEdit` + 队列标记/清单专测 | document/editor_ui 专测 | 无用户编辑入口（按设计） |
| 4 | 代理/rgba128 | 设计评估删除；四助手未同意删码 | 仍有 `rgba128-pts-v1` / agent.so 128 行为 | **不删**；产品监视器勿当节目帧；一致性测须用 worktree rebuilt `.so` |
| 5 | 字幕进同一合成器 / fontRefs 可写 | encodeS1 画字幕；字形缺则诚实失败 | UI 字幕 64/64；SDK 字幕相关 pec | 演示字体不得冒充 fontRefs |
| 6 | Web 入队媒体+字体字节快照 | require + store + webMediaProbe + session registerWebExportMediaUris | editor_ui/web wiring 专测 | 不可 fetch 的种子 URI 仍诚实失败；六端未验 |
| 7 | 播放中改增益/静音/solo 重新准备 | fingerprint + monitor prepare 路径 | fingerprint 专测 | 真机六端未验 |
| 8 | 轨道 gainDb 属节目声音并钉克隆 | pin `trackGainsByTrackId` + combine | document/editor_ui 专测 | 混音台试听仍非节目声 |
| 9 | 文件 LUT 进合成器、字幕前 | `s2_file_lut` + compositor；缺 cube → `S2_LUT_CUBE_UNAVAILABLE` | document/SDK pec LUT 专测绿（含反相 cube 单次套用） | **无产品写入入口**（`applyPrefab` lutCube 仅侧栏示意；无 EditOperation；专测改 SQLite）；不发明界面 |
| 10 | piecewise `sourceAt` + 字幕 invert | RetimeMap + **local_admission 允 piecewise** | document/SDK retime；矩阵 compose↔export EQUAL | 反向/冻结/曲线仍拒；dissolve 剖面仍要求 linear rate=1 |
| 11 | 六端未跑保持未验证 | 规则已写 | Linux/Web 部分 | iOS/Android/Windows/macOS 保持未验证 |
| 12 | 音频码率不改 | 未改数字 | — | 无剪映档依据前不改 |

**本轮 SDK `packages/studio_sdk/test/preview_export_consistency/`（正确库）：**
`STUDIO_MEDIA_LIBRARY=$WORKTREE/native/studio_media/build/libstudio_media.so` → **90 PASS / 0 FAIL**（`/tmp/sdk-pec-head/full-after-orphan.log`）。
误用 `/workspace/agent-media-native-peer/libstudio_media.so` 会出现 128 宽等既有缺口，不是本轮 Dart 回归。
| 2026-12-11 | `apps/studio_demo/lib/main.dart`；`apps/studio_demo/test/resolve_studio_media_library_test.dart`；`packages/studio_sdk/test/dissolve_fixture.dart`；`s1_native_cpu_frame_source_test.dart`；`s1_native_reads_fixed_snapshot_test.dart`；本计划编码期修改记录 | 设计 §3.11 第 4 条运行库选择 | `studio_demo` 在未设 `STUDIO_MEDIA_LIBRARY` 时回退到 12-08 的 `/workspace/agent-media-native-peer/libstudio_media.so`，该库早于 12-10 `65a98b75` 去掉节目帧 128 上限；两个一致性测试和 dissolve 第二个工作区同样依赖旧库或环境变量 | 演示改为从当前目录和可执行文件目录向上找本检出的 `native/studio_media/build/libstudio_media.so`，找不到就返回空，不再回退旧库；测试回退改到本工作区重建库；dissolve 第二工作区用同一回退。核对：重建库与当前 native 源码重编结果逐字节相同；`multi_move_test` 显式用重建库 8/8，通过旧库时 linked4 在像素 137 差 8，未设变量时 dissolve 报 `MEDIA_CONFIGURATION_INCOMPLETE`，改后未设变量 8/8；演示回退专测改前失败、改后通过；SDK 一致性目录在仓库根、显式重建库 90/90。旧库本身和 rgba128 代码未删、未覆盖。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart`；本计划编码期修改记录 | `f836b4d8` 遗留 Future 复核 | `encodeS1ProgramFrameSequence` 每帧先 `composePixels` 取帧，再调用 `outlet.encode`；后者转发同步 `compose`，对原生异步帧源会再启动一次同一帧渲染，然后以 `S1_USE_COMPOSE_ASYNC` 拒绝。`f836b4d8` 吞掉该遗留 Future 的错误 | 去掉导出循环里的 `outlet.encode` 探测和随之无用的 outlet。帧仍来自同一合成器实例的 `composePixels`，导出不再额外启动会被丢弃的渲染。同步 `compose` 遇到异步帧源仍拒绝 `S1_USE_COMPOSE_ASYNC`，吞错代码保留给直接调用同步接口的场景。document 离线导出与一致性测试 120/120；SDK 一致性目录加 `multi_move_test` 98/98；分析器仍是原有 2 条。未推送；不得宣称一致 | 用户 t573u/t574u |
| 2026-12-11 | `native/studio_media`；`packages/studio_media`；`packages/studio_sdk`；`packages/studio_editor_ui`；相关测试与 `test/fixtures/rgba128-legacy-with-proxyrefs.zip`；本计划；`docs/studio/preview-export-consistency/design.md` §3.11 第 4 条 | 设计 §3.11 第 4 条 rgba128-pts-v1 删除 | 产品不需要 native rgba128 预览代理；四家只同意规划记录；用户 t576u 授权删代码 | 按 `50769539` 范围删除 `build_proxy`/`sm_build_proxy`/`rgba128PtsProxyV1`、`buildPreviewProxyAsync`、`FrameProxy`、build/repair/discard 与 `_frameProxies`、播放侧为 proxyIndex 加载存储代理、Foundation 生成/修复/丢弃/Cancel 按钮与 status 的 `source skipped`；保留 `proxyRefs` 与产品代理控件；`clearPreviewProxies` 只清 `sourcePreviewCache`；adopt/restore 不再 `_qualifyPreview`。native 已用 `rebuild_host_linux_ndk.sh` 重建工作树 `libstudio_media.so`。测试（仓库根，`STUDIO_MEDIA_LIBRARY`=工作树 so，`LD_LIBRARY_PATH`=sqlite）：SDK `preview_export_consistency` 89 中 88 通过 / 1 失败（既有 `s4_product_shell` 字幕 `S1_CAPTIONS_UNSUPPORTED`）；document 离线导出+一致性 148/148；`multi_move_test` 8 中 7 通过 / 1 失败（同上字幕既有缺口）；Foundation/editor_ui 代理相关 UI 3/3；删除专测与 durable/frame/proxy_discard/repair/command_history 等已按删除后行为通过。Pulse 时钟批在并行跑时曾 `AUDIO_DEVICE_LOST`，非本次删除范围。未推送；不得宣称一致 | 用户 t576u | 收尾核对：删除提交 `6bc5e8ee`。仓库根重跑：SDK `preview_export_consistency` 89 中 88 通过 / 1 失败（`s4_product_shell` 字幕 `S1_CAPTIONS_UNSUPPORTED`），`multi_move_test` 8 中 7 通过 / 1 失败（同一字幕错误），这两处在 `dd50b76f` 基线上同样失败，属既有缺口；document 离线导出加一致性 148/148。Foundation UI（`rgba128_proxy_ui_removed`、`proxy_discard_ui`、`proxy_repair_ui`）加 `proxy_prerender_workbench` 6/6；删除专测及 durable/discard/repair/frame/namespace/checkpoint/command_history 11/11；素材库产品代理 27/27。Pulse 时钟 6 个测试（`timeline_video`、opacity、transform、raster、dissolve、opacity_keyframe）串行单独跑仍 `AUDIO_DEVICE_LOST`，在 `dd50b76f` 基线上同样失败，不是删除引起。`6bc5e8ee` 误提交的 `.studio-backup-*.archive` 和 `.studio-lock-*` 运行时文件已用后续本地提交删除。`source-rgba128-1` 只是 `sourcePreviewCache` 的缓存键组成部分，保留。
| 2026-12-11 | `s1_program_compositor.dart` 吞错复核；`s1_offline_program_frame_export_io.dart`；设计 §3.8 Web 行；本计划；字幕两条失败重跑 | 同步合成吞错 / Web wasm / 字幕既有失败 | 用户 t556u 要求一致性未完就继续；优先复核 `f836b4d8` 吞错、Web wasm、字幕两条 | 1) 导出 `encodeS1ProgramFrameSequence` 与监视器都只走 `composePixels`，不再调用会触发 sync `compose` 的 `outlet.encode`/`present` 路径。sync `compose` 在 `source` 返回 Future 时仍 `unawaited(... onError: (_, __) {})` 后抛 `S1_USE_COMPOSE_ASYNC`。拒绝本身是同步异常；Future 上的错误来自已启动的异步体，不是拒绝本身。现有 `s1_sync_compose_refuses_async_source_without_orphan_test` 要求 zone 错误为空（即使异步体抛 `StateError`），收窄为「只吞拒绝、保留真实失败」会改变该已审核行为；生产 `S1NativeCpuFrameSource.call` 恒为 Future。结论：本轮不改吞错代码，只记录。孤儿测 1/1 通过。2) Web：无 `studio_media` wasm；无 emcc；缺 Emscripten 工具链与 `studio_media` 的 wasm 构建脚本；有的是 `studio_text_shaper` wasm 排字。设计 §3.8 Web 现状已改为「已核对」。不得把 Web 标成通过。3) 字幕：`s4_product_shell_wires_shaper_coverage_test` 的 exportVideo 画字幕、`multi_move_test` 的 imported covered cues 仍 `S1_CAPTIONS_UNSUPPORTED`（本组 10 通过 / 2 失败）；未改断言。属字幕导出既有缺口。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `native/studio_media/tool/build_ffmpeg_wasm.sh`；`build_wasm_preview.sh`；`sm_preview_wasm_main.cpp`；设计 §3.8 Web 行；本计划 | Web 缺 emcc / studio_media wasm | 用户 t556u 继续 Web wasm | 在 `/workspace/toolchains/emsdk` 安装 emcc 7.0.5；用 third_party FFmpeg 7.1.1 编 wasm 库；同一份 `studio_media.cpp`（无 Pulse）链出 `sm_preview` wasm。Node/NODERAWFS 最小验证：同输入与同版 FFmpeg 7.1.1 宿主像素字节一致；与系统 7.1.6 `.so` 有 swscale 小差分。未接 Flutter Web（仍 dart:io DynamicLibrary）；未编 libx264 故 `sm_export` 未进 wasm；未改同步合成吞错与字幕断言。未推送；不得宣称一致；不得标 Web 通过 | 用户 t556u |
| 2026-12-11 | `native/studio_media/wasm/*`；`tool/build_ffmpeg_wasm_x264.sh`；`packages/studio_web_media` `WasmStudioMedia`；设计 §3.8；本计划；`wasm_studio_media_memfs_node_test` | Web 绑定 / MEMFS / libx264 | 用户 t556u 继续 Web 未接层 | 1) 模块化 wasm + JS host MEMFS mountBytes；Node 测预览金值通过。2) Dart `WasmStudioMedia`（js_interop，web lib 无 dart:io）；桌面 `studio_media` FFI 不动。3) x264→FFmpeg-wasm→`sm_export`；MEMFS 导出 mp4；preEncoder 与 preview 字节一致。4) 未跑真实浏览器页，不得写浏览器已验证；未注入 studio_web。未改吞错/字幕断言/LICENSE.core。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `apps/studio_web` wasm 接线；`wasm_program_compositor.dart`；browser harness；encodeS1 override；设计 §3.8；本计划 | Web 未注入 / 未浏览器验证 | 用户 t556u 继续 | 1) index.html 加载模块+browser host；session 注入 S1+WasmStudioMedia；encodeS1 Web override→sm_export。2) Chrome headless harness：preview 金值一致且 export preEncoder 匹配 preview（浏览器环境=true）。3) PNG/zlib 不挡 mp4，未改。未改吞错/字幕/LICENSE.core。未推送；不得宣称一致；不得标 Web 通过 | 用户 t556u |
| 2026-12-11 | `apps/studio_web` `main.dart`/`wasm_program_compositor.dart`；wiring 测；`web-wasm-export-gaps-20261211.md`；设计计划本行 | Web 产品壳未接 render 根 / encode 未对照 composePixels / 多轨拒绝未记清 / Flutter Web 未试编译 | 用户 t556u 继续 Web 一致性 | 1) 产品壳补 `renderOutputDirectory: 'web-export:/studio-renders'`；session 绑定后 `__studioWebWasmCompositorBound`。2) encode override：单轨 clip→sm_export segments（`source.id`）；delivery0 `composePixels` vs `preEncoderSamples`→`preEncoderMatchMonitorComposePixels`；多轨 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED`；gap/retime 诚实拒绝；非 WebCodecs。3) 多轨：sm_export 单活动段，不能堆叠；缺口写入 gaps 文。4) `flutter build web`（含干净 HEAD）因 `sqlite3`/`studio_media` FFI 经 `studio_sdk` 进 dart2js 失败——预存阻塞，非本轮引入；**未跑成完整 Flutter Web 界面**导入/监视器/导出点击链。5) Chrome harness 仍 ok：preview sha256 `ca0340d1…`，`preEncoderMatchPreview=true`，libx264 mp4。wiring 3 通过；analyze 无 error。未改吞错/字幕/rgba128/LICENSE.core/user_version。未推送；不得宣称一致；不得标 Web 通过 | 用户 t556u |
| 2026-12-11 | `studio_media`/`atomic_file` 条件导出；`wasm_program_compositor` 收窄 SDK 导入；design/gaps/计划；wiring | `flutter build web` 因 dart:ffi 失败 | 用户 t556u 继续 | 1) 对照临时 worktree：`4973a2de^`=`f528dfa1` **能** `flutter build web`；失败由 wasm 接线经 `studio_sdk` 桶把 FFI/io 拉进 Web 编译图引入，**不是**更早预存。2) `studio_media.dart`/`atomic_file.dart`：默认 IO，`dart.library.js_interop`→stub（无 ffi/io）；`stream_document` 纯 Dart 抽出；Linux FFI 行为不变。3) compositor 改为直接 import `s1_native_cpu_frame_source`/`preview_cache`，不进 sdk 桶。4) `flutter build web --debug` ✓；Chrome 打开应用：`studioMediaWasmHost`+`__studioWebWasmCompositorBound=true`+`flutter-view`；**未**自动化跑完导入→监视器→导出点击对照（UI 无障碍文本空）。5) Linux：document offline+PEC 120 通过；studio_media 17+wiring 通过；store files_test 9 通过；SDK PEC 1 失败仍为既有 `S1_CAPTIONS_UNSUPPORTED`（未改断言）。未推送；不得标 Web 通过/一致 | 用户 t556u |
| 2026-12-11 | `studio_sdk.dart`；`s1_export_video_image_asset_e2e_test.dart`；设计 §8 行 264；本计划 Task 7 Step 1 | 完整 `exportVideo` 图片路径未 e2e | 用户 t581u 停 Web；t556u 继续非 Web 一致性；设计已写清 still→encodeS1 | 单轨 image 不再 probe 建 segment（PNG 抛 `STREAM_TIMESTAMP_METADATA_UNAVAILABLE`）；`prescanHasStillImage` 强制 encodeS1；e2e 绿（CAS PNG + kind=image）。未修 native probe 静帧 PTS；未改吞错/字幕断言/rgba128；未推送；不得宣称一致 | 用户 t556u / t581u |
| 2026-12-11 | 计划 Task 7 Step 1 / Task 11 Step 1；设计 §8 行 265；`inventory.md` 导出处 Y | 过时缺口：captureFrames+needsRemap「仍可能二次编码」；多轨「合成规则未实现」；rate≠1「一律 RETIME」 | 用户 t556u 继续非 Web；用测试核实勿只信注释 | 核实：`capture_frames_remap_from_encode_s1_test`+多轨/变速相关测全绿 → 一次编码已成立；多轨导出/预览叠轨已通，仅 TimelineVideoGraph/adopt 仍拒；piecewise 已解析，曲线/倒放/定格仍拒，schema 未放宽。只改正文与修改记录，无生产代码改动。未推送；不得宣称一致 | 用户 t556u / t581u |
| 2026-12-11 | Task 13 Step 1–3；`task13_export_video_delivery_frame_compare_test.dart`；设计 §8 行 266 | Task 13 缺 exportVideo 路径交付帧证据与缺口记录 | 用户 t556u 继续非 Web；用测试核实 | A：composePixels↔exportVideo encodeS1 preEncoder 字节等；B：MP4 抽帧量化测量（delta=1）；确认 captureFrames 单独仍 native yuv 缺口；Step2 clone 24 绿；Step3 内嵌音频 1 绿。未改字幕断言/吞错/rgba128。editor_ui 壳测本环境未加载。未推送；不得宣称一致 | 用户 t556u / t581u |
| 2026-12-11 | `studio_sdk.dart`；Task13/opacity/captureFrames 测；设计 §8 行 267 | captureFrames 单独仍 native yuv | 设计 §2 一份合成器两出口；抓帧须节目帧 | `const simpleS1UncompressedEncode=true`；`exportUsesNativeRender=false`；缺口测改期望 program-rgba 先红后绿；opacity 阶段名改合成器帧、保留像素断言；曾去掉 opacity 预览竞态断言（事后判定不当，见下一行）。未改字幕断言。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `studio_sdk.dart`；`preview_live_edit_refuses_inflight_test.dart`；`opacity_render_test.dart`；`opacity_keyframe_render_test.dart`；本计划 / 设计修改记录 | 预览进行中改工程仍返回帧；opacity 竞态断言被删 | 设计 §3.4/§3.6：进行中 live 预览须拒 `PREVIEW_PROJECT_CHANGED`/`PREVIEW_SUPERSEDED` | **结论（产品缺口，非仅测试时序）：** `previewTimelineAt` / `previewTimelineDocumentAt` 在 `await admit…` **之后**才让 `_previewTimelineDocument` 设 `liveAtStart=current`，admit 窗口内改工程会使 `liveAtStart==current` 而 sampled 仍是改前文档，外加 `sourcePreviewCache` 命中可直接返回，于是 Future 正常给出 `SourcePreviewFrame`。父提交 `42c1cbd7`/`1c3111cb`/`6bc5e8ee`/`dd50b76f` 上原始竞态断言同样失败 → 非 `bbd18344` 引入。**修改：** 入口在首次 await 前捕获 `liveAtStart` 并传入；gap 路径也检查；确定性专测先红后绿；opacity 两条竞态按删除前原文恢复（stage 已是 `program-rgba-before-first-encode`）。未削弱断言。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | 本计划 Task 8 编码切片 / Step 1；Task 7 Step 1「文件 LUT 仍拒」；设计 3.11 第 4、9 条 | 过时：未接 720P / 未做 44.1；文件 LUT 仍拒；rgba128「仍有/不删」 | 用当前代码与测试核实，勿只信注释 | **核实改正：** `workbench_session` 已 `proxy720p`；`exportVideo` 已 `remuxExportAudioSampleRate`；文件 LUT 已 admit+`s2_file_lut` 进合成器（不再抛 `S2_LUT_FILE_NOT_IMPLEMENTED`）；`rgba128-pts-v1` 已按 t576u / `6bc5e8ee` 删除。只改正文与修改记录。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `project_schema.dart` Effect oneOf；`s2_file_lut.dart` `isAdmittedSequenceFileLut`；`local_admission`/`definition_fingerprint`；`studio_sdk.dart` `_applyTimelineFileLutsToPreviewFrame`；`preview_timeline_applies_file_lut_test.dart`；本计划 | 单轨 `previewTimelineAt` 不应用时间线 file LUT，而 encodeS1 会；schema 无法存 `fileLut` | 设计 3.11 第 9 条：同一合成器 | **核实：** Effect oneOf 补 `fileLut`/`lut3d`/`lut`；序列归属 LUT 准入（同 luma wipe）；Foundation still 预览在 graph 采样后应用同一 Dart `.cube`。专测：preview rgba == export capture。**edit()/cache：** liveAtStart 已覆盖进行中拒绝；cache key 含 opacity/transform/raster/dissolve，改工程后新预览不会把旧配方帧当成新工程；不为加固改 `edit()`。未改字幕断言。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `studio_sdk.dart`；`preview_timeline_applies_file_lut_test.dart`；本计划 | `8f3b8a88` 在 `_previewTimelineDocument` 套 LUT，encodeS1/监视器经该路径采样后 S1 再套 → 导出双次 LUT | 设计 3.11 第 9 条：节目帧只套一次 | **修法：** 采样路径不再套 LUT；单轨 `previewTimelineAt` 在 fit 后套一次；多轨仍只经 S1 `_applyFileLutsIfAny`。专测改反相 cube；断言预览=导出=未套 LUT 帧+一次 cube；多轨对照。**编辑入口：** 无 `setFileLut` 等 EditOperation；专测改 SQLite 快照，不算产品可用路径，记缺口。未改字幕断言。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `workbench_session.dart` `applyPrefab`/`AppliedPrefabKind.lut`；`default_workbench_live_preview.dart`；`program_compositor_monitor.dart`；`professional_workbench_controller`；`edit_algebra.dart`；设计 3.11 第 9 条；本计划 | 产品如何把 LUT 写进时间线 / 是否两边不一致 | 设计 3.11 第 9 条：侧栏 live LUT≠节目；时间线 LUT 同一合成器；不发明编辑界面 | **核实结论（无生产改动）：** (1) `applyPrefab(type: lutCube)` 只追加会话 `_appliedPrefabs`，不写 `nleDocument.effects`、不写 `fileLut`；(2) 中心 `ProgramCompositorMonitor` 的 `programEffects` 只读 `nleDocument.toJson()['effects']`，侧栏 `DefaultWorkbenchLivePreview` 才读 `appliedPrefabs` 画 `LiveFilterPreviewCanvas` 示意（task7/`t506u` 中心已去示意）；(3) 入队/导出克隆/`OfflineRenderOutlet`/`encodeS1` 不读 `appliedPrefabs`；精修 `finisherBake` 有图则诚实拒绝，不另套 bake；(4) `setLutPreset`/`lutScopes` 只写专业会话元数据与示波器预览，不进 NLE；(5) schema/`admitS2` 可存序列 `fileLut`，合成器两边同一 `applyFileLutsFromProjectJson`；**无** `SetFileLut` 等 EditOperation，专测改 SQLite 快照不算产品入口。故 appliedPrefabs LUT **不是**预览/导出分叉（两边节目帧都不画它），也**没有**产品入口把 file LUT 写进工程——记缺口，不发明界面。未改字幕断言/schema `user_version`/公开计数。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `task13_effect_matrix_compose_vs_export_test.dart`；`local_admission.dart`；设计 §8；本计划 | Task13 效果矩阵画面对照；piecewise 本地准入 | 设计 §2 同一合成器两出口；3.11#10 piecewise | **对照：** composePixels ↔ exportVideo `program-rgba-before-first-encode`。 构造并逐字节相等：baseline(input.mp4)、transform2d、transform 关键帧、opacity 关键帧、crop、colorBasic、dissolve、luma wipe、多轨叠加、linear rate=2、piecewise、图片静帧、源≠画布、导出尺寸 remap、导出帧率 remap、片尾最后交付帧、带节目声（自造 A/V；input.mp4 无音轨）。 **发现：** piecewise 工程 `requireLocalEditingWritable` 仍只允 `timeMap.kind==linear`，compose/export 同拒 `FEATURE_NOT_IMPLEMENTED`（非像素分叉）。 **修：** 准入允许 piecewise，经 `RetimeMap.fromClipTimeMap` 校验 knots 与源/时间线时长；曲线/倒放/定格仍拒。 矩阵 17/17 EQUAL；retime 回归 15 PASS。未改字幕断言/schema user_version。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `studio_sdk.dart`；`task13_program_audio_pcm_matrix_test.dart`；设计 §8 行 274 / 4.8 缺口；本计划 | Task13 节目声音 PCM 对照 + 非 Web 剩余缺口 | 用户 t556u；设计 4.8 同一求值两出口 | **对照：** prepareProgramAudio mix.f32 ↔ exportVideo `programAudioPcmPath`（编码前 48 kHz；AAC 不算）。EQUAL：static gain、keyframes、overlap、limiter off/on、embedded、linear 2x、piecewise、multi audio track、export 44.1（节目仍 48k）。CANNOT_CONSTRUCT：fade（无 schema/edit 字段，需补设计写入规则）。BOTH_REFUSE：bus audio effect → `AUDIO_EFFECT_NOT_IMPLEMENTED`。EXPORT_REFUSES_AS_DESIGNED：非默认 canvas → `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`。生产改动仅 durable PCM 副本。未改字幕断言/Web/schema。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `studio_sdk.dart`；`task13_program_audio_pcm_matrix_test.dart`；设计 §8 行 275；本计划 | 去掉 exportVideo PCM 旁路副作用；淡化核对 | 用户 t556u；产品不得为测试写旁路文件 | **去掉** `${destination}.program48k.f32` 与 receipt `programAudioPcmPath`（新提交不 amend）。矩阵改为观察导出 temp `studio-offline-audio-*/mix.f32`。bookendAfade=professionalData 规划，监视器/prepareProgramAudio/exportVideo 不读；无 NLE fade 写入关键帧入口。复跑 15 通过。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `task13_product_path_clone_session_test.dart`；`s3_product_shell_program_audio_mute_solo_test.dart`；设计 §8 行 276；本计划 | 产品路径、导出克隆、会话/字幕轨 mute·solo | 用户 t556u；设计 3.9 / 3.11#7 | 产品导出 OfflineRenderOutlet 同合成器；克隆 task-fixed 隔离 live/working 编辑；字幕轨 solo/mute 规则单测 + 导出钉住 caption solo。12 相关测通过。未推送；不得宣称一致 | 用户 t556u |
| 2026-12-11 | `task13_product_outlet_real_media_test.dart`；`task13_product_path_clone_session_test.dart`；设计 §8 行 277 | 真实素材产品出口像素 + 真实克隆编辑 | 父级复核 309ac644 证据不足 | input.mp4 真实 compose↔encodeS1 preEncoder（产品无 captureFrames，测用同形 API）；克隆 live/working 真实 rate/effect/gain/delete 内容隔离；桩测改 wiring-only。sdk 6 + editor_ui 3 通过。未推送；不得宣称一致 | 用户 t556u |
