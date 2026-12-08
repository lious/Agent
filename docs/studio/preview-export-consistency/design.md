# 时间线播放器预览 ↔ 导出效果完全一致 · 规划设计 v1

- 状态：**v1。啾啾审核 v0 后修订了三处：一致要求不能用已准入效果集合缩小；阶段 1 完成不等于一致；多轨叠加不能停在外部规格之前。设计审核通过，可以开始编码。编码不等于产品已经一致。不跑全量跨平台用例目录。**
- 用户要求：2026-12-08 17:52 Asia/Shanghai（t469u）「时间线的播放器预览和导出在效果上需要完全一致，这个是基础能力，需要达成，你来做」。此前 17:23 / 17:24 已明确：这是时间线编辑的基础能力，不只是字幕。
- 流程：`docs/studio/DEVELOPMENT-PROCESS.md` —— 规划设计 → 审核优化 → 编码 → 测试。本文件是第一步。
- 基线：共享检出 `/workspace/agent-foundation-20261125`，分支 `feat/studio-foundation-20261125`，只读核对 HEAD `73af3ce4c3e28165cbe457c157504338aa07a116`（短号 `73af3ce4`），核对时间 2026-12-08 17:53 Asia/Shanghai。
- 前序差距清单：同目录 `inventory.md`（当时基线 `a48eea1a`）。本稿**不以旧提交照抄**，按 `73af3ce4` 重新核对；结论与清单一致处会标明，差异处写清。
- 已通过设计审核的字幕子方案：`/workspace/studio-caption-motion-jianying-plan/design.md` **v6**。本方案**沿用、不推翻**其入口语义与成片字幕裁定。
- 本目录 `/workspace/studio-preview-export-consistency/` 不在共享 git 仓库内。本稿不改共享检出产品代码，不提交、不推送。

---

## 1. 用户要求与完成标准

### 1.1 用户要求

用户要的是：**时间线上播放器预览看到的效果，导出成片必须同样带上。** 这是基础能力，不是可选项，不只覆盖字幕。

范围是**整条时间线**上用户能在节目监视器（播放器预览）里感知到的画面与声音效果，包括但不限于：剪辑落点画面、变速、变换、透明度与关键帧、转场、滤镜/调色、多轨叠加、音频增益/淡入淡出/限幅、静态字幕、字幕动效。

### 1.2 完成标准（产品层面）

满足以下全部条件，才可宣称「预览与导出效果完全一致」：

1. **同一份时间线状态**：预览与导出读取同一份工程/草稿中的时间线语义（片段范围、速率、变换、透明度、转场、滤镜、音量/淡化、工程字幕条目与动效等），不得各读一套示意状态。
2. **同一套效果语义**：同一时刻 `t`，预览呈现的画面与声音，与从成片在对应时刻解出的画面与声音，在产品可接受的视觉/听感等价范围内一致（允许编码器量化与分辨率代理差异，但**不允许**「预览有、成片无」或「成片有、预览无」的效果有无差异）。
3. **入口不撒谎**：不能用默认关闭的开关，让预览里已经显示的效果从成片里消失（见第 5 节）。侧车字幕文件不能代替成片内字幕。
4. **六端都是目标**：iOS、Android、Windows、Linux、macOS、Web。某端暂时做不到时的拒绝（诚实失败）**只是尚未完成时的拒绝，不是完成**。目标是每个平台都做到一致。
5. **验证要对比同一时刻**：编码后的验证必须比较同一播放头/同一时间码下的预览帧（或听感）与导出结果，不能只检查接口或枚举是否存在。
6. **明确失败 ≠ 完成**：尚未支持的组合必须拒绝导出或拒绝声称一致，不得静默产出与预览不同的成片；但拒绝本身不记作「已一致」。

### 1.3 本步交付与非交付

| 本步做 | 本步不做 |
| --- | --- |
| 写出本规划设计，供啾啾审核 | 改产品代码 / 共享检出 |
| 按 `73af3ce4` 只读重核差距 | 编码、合入、推送 |
| 给出架构选择、分项设计、阶段顺序、验证方法 | 执行全量跨平台用例目录（仍暂停） |
| 沿用字幕 v6 | 推翻字幕数据层或 v6 裁定 |
| 标清仍为缺口的项 | 把设计写成产品已经一致 |

---

## 2. 以当前共享 HEAD 重新只读核对

### 2.1 基线与未合入工作区

| 位置 | 提交 | 是否算共享已有 |
| --- | --- | --- |
| `/workspace/agent-foundation-20261125` | `73af3ce4` | **是**（本稿「共享已有」均指此） |
| `/workspace/studio-jiujiu-wiring` | `dc589c27` | 否 |
| `/workspace/studio-art-reachability-20261208` | 进度文档记 `f0a8f78d`（父 `212b4f0d`） | 否 |
| `/workspace/studio-caption-motion-impl` | HEAD `be7f725d`（其上有 `bcaefb49` 数据层） | 否 |
| `/workspace/studio-i060-limiter-20261208` | 进度文档记 `ac59b0ab` | 否 |
| `/workspace/studio-collab-logic` | `ec30b9e9` | 否；与像素路径无关 |

未合入内容不得当成共享分支已有。

相对 `inventory.md`（`a48eea1a`）：产品壳主预览仍是示意、主导出仍是 trim/concat ± finisher bake、`TimelineVideoGraph` 仍单轨且拒字幕、共享分支仍无 `caption_motion*.dart`。本轮未发现推翻「不一致」总结论的合入。

### 2.2 产品壳主预览是什么

**主预览面 A — 桌面工作台中心监视器（产品壳主路径）**

- 产品壳：`StudioDesktopShellApp` → 打开草稿后 `DesktopWorkbenchShell`（`studio_desktop_shell_app.dart` 约 365；`apps/studio_demo` / `apps/studio_web` 均启动该壳）。
- 中心预览：`DesktopWorkbenchShell` → `_Preview` → `DefaultWorkbenchLivePreview`（`desktop_workbench_shell.dart` 716–741）。
- **画什么**：按 `session.appliedPrefabs` 加载 LUT / 转场预设 / 字幕样式预设，用 `LiveFilterPreviewCanvas`、`LiveTransitionPreviewCanvas`、`LiveCaptionOverlay` 做 **CustomPaint / Flutter Opacity·Scale 示意**；文字用样式预设的 `caption.label`（`default_workbench_live_preview.dart` 114–158）。**不解码时间线真实媒体帧，不按 clip 的 source/timeline 范围采帧。**
- 同源示意：四区 `WorkbenchProgramMonitor` 同样叠 LUT/转场示意 + `LiveCaptionOverlay`，文字默认 `captionPreviewText = 'Studio Title'`（`studio_workbench_models.dart` 429；`studio_workbench_monitor.dart` 86–134）。只由手填 Preview text 改写，**不按播放头切换工程字幕条目**。
- 会话侧虽有真实 `clips` / `mediaSources` / `playheadUs`（`workbench_session.dart`），但主监视器组件**没有**把它们接到 `TimelineVideoGraph.sampleFrame` 或 `renderTimelineFromAudioClock`。

### 2.3 产品壳主导出是什么

**导出处 X — 工作台渲染队列（产品壳主路径）**

- 入口：`ProfessionalWorkbenchController.enqueue` → `runQueuedJob` → `_executeStarted` → `renderExecutor.execute`（约 1253–1387）。
- 实现：`FfmpegRenderExecutor.execute`（`studio_media_cache_io.dart` 307+）：真实媒体 **trim/concat**；可选 Phase 36/37 **finisher bake** 挂 `-filter_complex`；`rate != 1` 在 `resolveRenderInputs` **跳过**（约 1198–1200），execute 再拒非 1.0（约 438–441）。
- **默认不走** `TimelineFiltergraphCompiler.executePlan`。`compileFiltergraphPreview()`（约 2747–2799）只编译计划写状态文案，**不执行导出**。
- 花字：`planCaptionBurnin()` 明确「未运行 FFmpeg」（约 6560–6603）。默认 execute **无** `subtitlePath` / 字幕烧录。
- 因此主导出写出的是：裁切拼接 ± 精修 bake，**不是**监视器上那套 LUT/转场/叠字示意，也**不**烧工程字幕。

### 2.4 已存在的真实帧路径（非产品壳主路径）

**预览面 B — FoundationApp 时间线帧预览**

- `FoundationApp` → `_requestTimelineVideo` → `workspace.renderTimelineFromAudioClock()` → `RawImage`（`studio_editor_ui.dart` 约 261–321、2060）。
- 底层：`TimelineVideoGraph.sampleFrame` + 必要时 `previewAssetSource`（透明度 / 变换 / raster / dissolve·luma wipe）。
- 限制（`timeline_graph.dart`）：`captions` 非空 → `CAPTION_RENDER_POLICY_NOT_IMPLEMENTED`；`tracks.single` **单视频轨**；`timeMap.rate != 1` → `RETIME_RENDER_NOT_IMPLEMENTED`；文件头写明不是完整多轨 RenderGraph。

**导出处 Y — SDK `StudioWorkspace.exportVideo`**

- native `renderAsync` + graph 的 encoderSegment / dissolve 编译。
- 同样硬拒绝：有字幕、`rate != 1`。
- 在 **无字幕、rate=1、单视频轨、已准入的 opacity/transform/raster/dissolve·luma wipe、母线音频** 条件下，B↔Y **代码路径不同但结果可对齐**。这是命令工作台/测试路径，**不是**桌面壳中心监视器。

**侧车字幕**：SRT/VTT/ASS 导出存在；Foundation UI 写明 no MP4 text rendering。侧车 **≠** 成片内字幕。

### 2.5 分项核对摘要（主对照：预览 A ↔ 导出 X）

判定：一致 / 结果不同 / 双方未实现（相对用户期望为缺口）/ 限定路径可对齐（B↔Y，非主路径）。

| 效果项 | A 预览 | X 导出 | 判定 | 关键证据（`73af3ce4`） |
| --- | --- | --- | --- | --- |
| 剪辑落点画面 | 不播真实 clip 帧 | trim/concat 真实裁切 | **结果不同** | `_Preview`；`resolveRenderInputs`；`FfmpegRenderExecutor.execute` |
| 变速 | 不表现真实变速画面 | rate≠1 跳过/拒绝；filtergraph 编译器有 setpts 但默认未挂 | **结果不同** | controller 1198；cache_io 438；`timeline_filtergraph.dart` setpts |
| 变换 | Flutter Transform 打在示意画布 | 默认 trim 路径不写变换；B 有 transform2d | **结果不同** | `default_workbench_live_preview.dart` 123–124；execute 无 transform |
| 透明度/关键帧 | Opacity 打在示意上；曲线控件改 session | 默认导出不写 opacity 关键帧 | **结果不同** | 同上 previewValue；enqueue 未带 keyframe 图 |
| 转场 | LiveTransitionPreviewCanvas 示意 | 硬切拼接；compile 可造 xfade 但不执行 | **结果不同** | monitor/preview canvas；`compileFiltergraphPreview` 仅计划 |
| 滤镜/调色 | LiveFilterPreviewCanvas 参考 LUT | 空 bake 或另一套 finisher，≠ 监视器 LUT 示意 | **结果不同** | appliedPrefabs LUT；finisherBake* |
| 多轨叠加 | 未合成多视频轨 | 未实现多轨合成（concat 序列，非叠化多轨） | **双方未实现** | graph `tracks.single`；execute concat |
| 音频增益/淡化/限幅 | 主监视器无对时间线听感对齐的保证 | filtergraph 支持 volume/afade，默认 execute 未用；limiter 默认导出未接（未合入 I-060 亦 `defaultExportUsesLimiter=false`） | **结果不同** | `timeline_filtergraph` volume/afade；进度文档 limiter |
| 静态字幕 | 示意叠字（预设名或「Studio Title」） | MP4 不烧；有字幕时 Y 直接拒绝 | **结果不同** | LiveCaptionOverlay；CAPTION_RENDER_POLICY；planCaptionBurnin 未跑 FFmpeg |
| 字幕动效 | 监视器无 Sampler | 共享无动效 ASS→成片；独立克隆有生成器未接线 | **结果不同** | 共享无 `caption_motion*.dart`；impl `be7f725d` 头注释不接产品导出 |

**总结论（重核后）：仍然不一致。** 产品壳主路径上，预览是示意，导出是裁切拼接 ± 精修；二者不是同一合成器。

### 2.6 字幕阶段 C 提交核对（只读）

独立克隆 `/workspace/studio-caption-motion-impl`：

- 提交 **`be7f725d3fab1a1f5120aabf633453f95aed1c68`** 存在：`feat(studio_document): add caption-motion ASS text generator (phase C)`。
- 主要新增：`packages/studio_document/lib/caption_motion_ass.dart`（+ 导出 barrel）、单测、golden、独立 libass smoke 与 notes。
- 文件头写明：经 `CaptionMotionSampler` 采样；**不接线产品导出或 UI**；**不用预览占位文字**。
- 其上数据层仍为 `bcaefb49`。二者均**未合入**共享 `73af3ce4`。共享分支仍无这些文件。

---

## 3. 目标架构

### 3.1 原则：一份状态、一套语义、两条消费者

```
┌─────────────────────────────────────────────┐
│  工程/草稿时间线状态（单一事实来源）              │
│  clips · tracks · rate · transform · opacity │
│  transitions · grades · audio · captions…    │
└───────────────────┬─────────────────────────┘
                    │
         ┌──────────┴──────────┐
         ▼                     ▼
┌─────────────────┐   ┌─────────────────────┐
│ 节目监视器合成器   │   │ 导出合成器            │
│ （播放头 t 出帧）  │   │ （全片或区间出片）      │
└────────┬────────┘   └──────────┬──────────┘
         │                       │
         ▼                       ▼
   预览画面/声音              成片画面/声音
         └───────── 同一效果语义 ─────────┘
```

- **禁止**继续让主监视器只画预制示意、却让用户以为那就是时间线成片预览。
- **禁止**导出走另一套「只有 trim」的语义却声称与预览一致。
- 示意层（LUT 对比、转场教学动画）若保留，必须标明为**资源挑选/教学预览**，不得替代节目监视器，也不得单独决定成片内容。

### 3.2 架构选择与理由

**选择：把已存在的真实时间线帧路径接入产品壳节目监视器，并以同一套「时间线合成契约」驱动默认导出；示意画布降级为非节目监视器用途。**

具体主张：

1. **产品壳节目监视器**改为消费「时间线合成契约」在播放头 `t` 的采样结果（真实素材帧 + 已准入效果 + 按播放头命中的工程字幕），而不是 `DefaultWorkbenchLivePreview` / `WorkbenchProgramMonitor` 当前的纯示意 Stack。
2. **真实帧能力的起点**是共享分支已有的 **预览面 B**（`TimelineVideoGraph` + `renderTimelineFromAudioClock` / `previewAssetSource`）以及导出侧可对齐的 **Y** 与可扩展的 **`TimelineFiltergraphCompiler` + `executePlan`**。不是从零发明第三套像素管线。
3. **默认导出（X）**必须改为执行与监视器相同的合成契约（优先：能对齐的效果走同一 admitted 集合；实现上可以是 native graph 导出，或 filtergraph `executePlan`，但语义表必须同一份）。当前 `execute` trim/concat ± 无关 finisher **不能**再当「与预览一致」的完成态。
4. **示意组件**可保留在检查器/预制浏览，标签为参考预览；**不得**再作为剪辑台中心「播放器预览」的唯一内容。

**理由：**

- 用户要的是播放器预览与导出一致；示意≠成片，继续打磨示意无法满足完成标准。
- B↔Y 已证明「同文档语义、两端消费者」在限定效果下可行，是最短可达的真实路径。
- Filtergraph 编译器已具备 setpts / lut3d / xfade / volume / afade / subtitles 等算子，但默认队列未执行——问题主要是**接线与契约统一**，不是完全没有后端算子。
- 六端目标要求契约先定、各端适配；诚实失败按端声明，但不把失败当完成。

**明确不选：**

- 只改导出去「迎合」示意叠字/示意 LUT（会把占位「Studio Title」烧进成片——已被字幕 v6 否决）。
- 只把 B 留在 FoundationApp、产品壳继续示意（用户主路径仍不一致）。
- 未补齐前宣称像素级一致或标真机/商店通过。

### 3.3 时间线合成契约（设计级）

需在实现前落成一份可测试的契约模块（名称示意：`TimelineCompositionContract` / 扩展现有 graph+filtergraph 的 admitted 表），至少包含：

| 字段 | 说明 |
| --- | --- |
| 输入 | 规范化时间线快照（与草稿保存字段对齐；含工程 `captions` 与动效，一旦产品壳接通） |
| `sampleVisual(t)` | 播放头时刻的画面描述或像素（含字幕叠加语义） |
| `sampleAudio(t)` 或区间混音 | 与导出听感对齐的音频语义 |
| `export(range)` | 与 sample 同一 admitted 效果集的成片 |
| `admittedEffects` | 当前两端都支持的效果集合 |
| `rejectIfUnsupported` | 超出集合则拒绝导出 / 拒绝进入「一致」声称 |

字幕子契约**直接引用 v6**：成片带按播放头命中的工程字幕条目（静态或动效）；禁止烧「Studio Title」与样式预设名；同一 `CaptionMotionSampler`；侧车不替代烧录。

### 3.4 数据层接通（预览/导出一致的前提缺口）

产品壳草稿 `toProjectJson` / `restoreProjectJson` **当前不含**正式 `captions`（字幕 v6 已写明）。在工程字幕条目进入产品壳草稿并与动效一起保存、打开、撤销之前：

- 监视器**不能**用占位文字冒充「已与导出一致」；
- 导出**不能**把占位文字当字幕烧进成片；
- 「静态字幕 / 字幕动效」在产品壳主路径上仍标为**接通前缺口**（与 v6 一致）。

画面类效果则已有 `clips` / `tracks` / keyframes / prefabs 等会话字段，但仍需映射进统一契约，而不是只驱动示意控件。

### 3.5 平台

| 平台 | 预览消费者方向 | 导出消费者方向 | 备注 |
| --- | --- | --- | --- |
| Linux / 桌面 demo | 产品壳接真实帧 | FFmpeg executePlan 或 native 对齐 | 云端主验证面之一 |
| Web | 同壳；解码/编码能力可能弱于桌面 | WebMedia 或诚实失败 | 失败≠完成 |
| Android / iOS | 壳或等价节目监视器接同一契约 | 各端编码器适配 | 模拟器结果不标真机通过 |
| Windows / macOS | 同桌面壳方向 | 同 FFmpeg/native 方向 | CI/云端不标商店通过 |

---

## 4. 分项设计

每项字段：预览行为、导出行为、一致判定、缺口、负责边界。

### 4.1 剪辑（trim / split / 时间线范围）

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 节目监视器按播放头显示**当前命中 clip 的真实源帧**（经 sourceIn/duration/timeline 映射），能看见裁切落点。 |
| 导出行为 | 成片时间线上同一区间呈现同一裁切结果（已有 trim/concat 能力需纳入契约，而不是与示意并列的另一套「只有导出才看见」）。 |
| 一致判定 | 同一 `t`，预览帧内容与导出走带画面来自同一 source 映射。 |
| 缺口 | A 未接真帧；需把 B 的采帧接进产品壳。 |
| 负责边界 | 本方案主责（产品壳监视器接线 + 导出契约）。不推倒会话 clips 模型。 |

### 4.2 变速

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 播放头映射遵守 clip rate / 将来 speed curve；画面与声音按变速后的时间流动。 |
| 导出行为 | 同一 rate 写入成片（setpts/atempo 或 native retime）；不得再静默 skip rate≠1 clip。 |
| 一致判定 | 预览中「变快/变慢」的段落在成片同一时间结构出现。 |
| 缺口 | 两端均未在主路径完成；graph 拒 rate≠1；X skip；speed curve 在 unsupported 列表。未完成前：**拒绝**带变速的「一致」导出或明确标未支持并拒绝静默不一致。 |
| 负责边界 | 本方案定契约与阶段；具体 DSP/编码实现可与核心 NLE/SDK 共背。 |

### 4.3 变换

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 变换作用在**真实素材帧**上（非示意画布）。 |
| 导出行为 | 同一 transform2d（及后续关键帧）进入成片。 |
| 一致判定 | 预览中的位移/缩放/旋转在成片可见。 |
| 缺口 | A 只变换示意；X 默认不写；B/Y 有限支持。 |
| 负责边界 | 本方案；复用 SDK `previewAssetSource` / graph 已准入字段。 |

### 4.4 透明度与关键帧

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 按播放头采样 opacity 等已准入通道，作用在真帧。 |
| 导出行为 | 同一采样写入成片。 |
| 一致判定 | 淡入淡出/透明变化两端同相位。 |
| 缺口 | A 的 Opacity 在示意层；默认 X 无 keyframe 图。 |
| 负责边界 | 本方案；与 session keyframes 字段对齐进契约。 |

### 4.5 转场

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 两 clip 交接处按文档转场类型与进度显示（真帧 dissolve/wipe 等），不是独立示意动画冒充时间线。 |
| 导出行为 | 同一转场进入成片（native dissolve 或 xfade 等与契约一致的实现）。 |
| 一致判定 | 预览看到的交接形态出现在成片对应时间。 |
| 缺口 | A 示意；X 硬切；`compileFiltergraphPreview` 不执行。 |
| 负责边界 | 本方案接线；算子可复用 filtergraph/native。 |

### 4.6 滤镜 / 调色

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 时间线绑定的 LUT/调色作用在真帧（可另保留分屏「原片 vs 效果」工具，但节目输出以时间线绑定为准）。 |
| 导出行为 | 同一绑定进入成片。Finisher bake 若与时间线调色不是同一语义，不得冒充「预览那套 LUT」。 |
| 一致判定 | 预览成片色貌一致。 |
| 缺口 | A 参考 LUT；X finisher 另一套或空。 |
| 负责边界 | 本方案界定「时间线调色」vs「成片精修 bake」；精修若保留，须在 UI 标明为导出附加，且预览节目监视器要能打开同款预览，否则不能默认开启却声称一致。 |

### 4.7 多轨叠加

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 多视频轨按轨道顺序/混合模式合成后显示。 |
| 导出行为 | 同一合成。 |
| 一致判定 | 叠加结果两端一致。 |
| 缺口 | **双方未实现**（graph 单轨）。本方案负责把多轨叠加的合成规则写进契约并实现预览与导出同一合成，不等待另一份外部规格。未实现前不得标完成；阶段上靠后，但仍在本方案范围内。 |
| 负责边界 | 规格 + 本方案契约扩展；与核心 NLE/SDK 共背。 |

### 4.8 音频增益 / 淡入淡出 / 限幅

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 播放头听感反映 clip/总线 gain、淡化、（若启用）limiter。 |
| 导出行为 | 同一增益/淡化/限幅进入成片默认路径。 |
| 一致判定 | 听感与电平均可对比（允许度量容差，不允许「预览有淡化、成片没有」）。 |
| 缺口 | filtergraph 有 volume/afade 但默认 X 未用；limiter 未合入且默认导出未接。 |
| 负责边界 | 契约与默认导出接线归本方案协调；limiter 实现与 I-060 工作区对齐，不把未合入标成共享已有。 |

### 4.9 静态字幕（沿用 v6）

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 按播放头命中**工程字幕条目**文本与样式叠加在节目画面上（不是「Studio Title」、不是样式预设名）。 |
| 导出行为 | 成片烧录同一条目（静态）。侧车可选附加，**不能替代**。 |
| 一致判定 | 预览看见的条目文字出现在成片对应时间。 |
| 缺口 | 产品壳草稿无 captions；监视器占位字；X 不烧；Y 拒字幕。 |
| 负责边界 | 字幕数据/ASS/监视器叠字采样按 v6；**成片烧录与预览一致的总责**在本一致性方案的导出接线阶段与字幕方案协同。不推倒 `bcaefb49` / 阶段 C ASS 生成器。 |

### 4.10 字幕动效（沿用 v6）

| 字段 | 内容 |
| --- | --- |
| 预览行为 | 同一 `CaptionMotionSampler` 驱动监视器叠加。 |
| 导出行为 | 同一采样结果进入成片（如 ASS 烧录路径）；阶段 C 生成器可作输入，但须产品接线后才算。 |
| 一致判定 | 入场/循环/出场在预览与成片同相位。 |
| 缺口 | 监视器未接 Sampler；产品导出未烧；工程条目未进草稿。 |
| 负责边界 | 同 v6；本方案不实施画面/转场/调色以外的字幕模型重写，只要求总一致性门禁接纳 v6。 |

---

## 5. 入口语义

1. **节目监视器上已经显示的时间线效果，导出成片必须带上。** 已准入效果集合只用来标明当前两端都能做的范围，不能用来缩小这条要求。预览已经显示、但尚未准入的效果，仍是必须补齐的缺口，不能因为未准入就从成片里省略。
2. **禁止**用默认关闭的开关，让预览里已有的效果从成片消失。  
   - 字幕：沿用 v6 第 4.4 节——导出右侧栏默认关闭的「字幕烧录」开关**不能**决定成片里有没有这些字幕；保留控件也不能让预览字幕从成片消失。  
   - 画面/音频：同理，不得靠「默认关闭的烧录/特效导出开关」制造预览有、成片无。
3. **SRT / VTT / ASS 侧车不能代替成片内字幕。**
4. **占位预览文字不是工程字幕**，不能烧进成片，也不能当作一致证据（v6）。
5. **诚实失败**：平台或效果尚未做到时，必须拒绝导出或明确拒绝「一致」声称，不得静默产出不一致成片；诚实失败不是完成。
6. **示意预览**若仍存在，须在 UI 文案上与「节目监视器 / 播放器预览」区分，避免用户以为示意即成片。

---

## 6. 分阶段实施顺序与验证方法

审核通过前**不进入编码**。下列阶段是审核通过后的建议顺序。

### 6.1 阶段 0 — 契约与门禁（设计落地为可测 API，仍属实现第一步）

- 固化 `admittedEffects` 表与 `rejectIfUnsupported`。
- 文档化产品壳主预览/主导出必须实现的接口。
- 验证：单元测试证明「未 admitted 则拒绝」，不宣称产品已一致。

### 6.2 阶段 1 — 节目监视器真帧 + 裁切一致（建议的第一阶段实现范围）

**目标：** 产品壳中心播放器预览显示时间线真实画面（至少 rate=1、单视频轨、无字幕工程），默认导出的裁切落点与预览同一 source 映射；两端对未支持效果诚实拒绝。

**包含：**

- 将 B 路采帧（或等价契约采样）接到 `DesktopWorkbenchShell` 节目监视器。
- 默认导出继续/对齐 trim 语义，并与监视器同一 clips 快照。
- UI：示意预览移出「唯一中心监视器」角色。
- 有字幕或未支持效果时：不静默不一致。

**不包含（留后续）：** 变速完成态、多轨叠加、完整调色对齐、字幕烧录产品接线、limiter 默认导出。

**阶段 1 完成不等于预览与导出已经一致。** 它只让节目监视器开始显示时间线真实画面，并让裁切落点与导出对齐。变换、透明度关键帧、转场、滤镜/调色、音频、字幕、变速和多轨叠加仍须在后续阶段做到一致。

**验证（编码后）：**

- 固定工程：两段 trim 后的 clip；在播放头 `t1/t2` 抓预览帧；导出后在对应时间戳抽帧；肉眼 + 可选像素差分（容差说明）。
- 不得只 assert「enqueue 返回了 id」。

### 6.3 阶段 2 — 已准入画面效果对齐（transform / opacity / dissolve 等）

- 把 B↔Y 已能对齐的效果纳入产品壳主路径 admitted。
- 默认导出改为执行契约（native 或 executePlan），去掉「仅 trim 却声称有效果」的路径。
- 验证：逐效果同一时刻预览 vs 成片。

### 6.4 阶段 3 — 滤镜/调色与转场算子（时间线绑定）

- 时间线 LUT/转场进契约；理清与 finisher bake 的关系（附加精修必须可预览或默认不影响节目一致）。
- 验证：绑定 LUT/转场的工程，预览与成片对照。

### 6.5 阶段 4 — 音频增益/淡化，其后 limiter

- 默认导出挂上与预览一致的 volume/afade。
- limiter 待 I-060 合入策略与契约 admitted 后再进默认路径。
- 验证：听感/电平曲线对照，不只查开关。

### 6.6 阶段 5 — 字幕（静态 + 动效）产品接线

- 严格按 v6：工程条目进草稿；监视器按条目 + Sampler；成片烧录；入口语义第 5 节。
- 复用独立克隆数据层与阶段 C ASS 生成器（合入策略另审），不推倒。
- 验证：播放头命中条目的预览叠字 vs 成片烧录；禁止占位字用例。

### 6.7 阶段 6 — 变速与多轨叠加

- 由本方案补全多轨合成规则后实现；未完成前诚实拒绝，拒绝不是完成。
- 验证：变速段落时长与画面；多轨叠加画面。

### 6.8 阶段 7 — 六端适配

- 每端声明能力；不能做的端诚实失败并列入缺口，直到做到。
- 验证：按端抽帧/听感；云端/模拟器/Actions **不**标真机、商店、付费、I-010、I-023 通过。

### 6.9 验证总则

- 比较**同一时刻**预览与导出。
- 允许记录编码器量化容差，不允许效果有无差异。
- **不要**在本工作恢复前开始写或执行全量跨平台用例目录（用户已暂停；等其他进行中工作完成后再恢复目录设计）。
- 本方案相关的定向验证用例可在编码阶段按阶段追加，但仍须实跑，只写不跑不算测试完成（流程规范）。

---

## 7. 明确不做

- 不合入 `main`。
- 不把真机、商店、付费、I-010、I-023、XD 标成通过。
- 不推倒已审字幕数据层（`bcaefb49`）与阶段 C ASS 生成器方向；不推翻字幕 v6 裁定。
- 不把未合入工作区（jiujiu wiring、art、limiter、collab、caption-motion-impl）写成共享分支已有。
- 不在审核通过前编码或执行本方案实现测试。
- 不恢复/编写全量跨平台用例目录（仍暂停）。
- 不改用户 Mac，不碰 `/Users/ws/Desktop/XS`。
- 不把诚实失败、计划-only（如 planCaptionBurnin）、示意画布写成产品已一致。
- 不把协作逻辑纳入本像素一致性范围。

---

## 8. 修改记录

| # | 文档 | 章节 | 改前 | 改后 | 依据 |
| --- | --- | --- | --- | --- | --- |
| 1 | `design.md` | 全文（新建） | 无此规划设计 | 新建 v0：用户要求与完成标准、按 `73af3ce4` 重核的主预览/主导出与分项差距、目标架构选择、分项设计、入口语义、阶段顺序与验证、明确不做、自审 | 用户 t469u；流程 DEVELOPMENT-PROCESS；inventory 前序；字幕 v6 |
| 2 | `design.md` | 5 入口语义第 1 条 | 「节目监视器上已经显示的时间线效果，导出成片必须带上（在该效果已纳入 admitted 并在该平台可实现的前提下）」 | 去掉已准入前提。已准入集合不能缩小一致要求；预览已显示但未准入的效果仍是必须补齐的缺口 | 啾啾对 v0 的审核 |
| 3 | `design.md` | 6.2 阶段 1 | 未写明阶段 1 与最终一致的关系 | 写明阶段 1 完成不等于预览与导出已经一致 | 啾啾对 v0 的审核 |
| 4 | `design.md` | 4.7 多轨叠加、6.7 阶段 6 | 「规格补全前不得标完成」；「规格补全后实现」 | 本方案负责补全多轨合成规则并实现，不等待外部规格；未实现前不得标完成 | 啾啾对 v0 的审核 |
| 5 | `design.md` | 标题与状态 | v0 待审核 | 升为 v1，记录上述修订，设计审核通过，可以开始编码，产品仍不一致 | 啾啾对 v0 的审核 |

---

## 9. 自审

### 9.1 是否把设计写成产品已经一致？

**没有。** 第 2 节明确主路径仍不一致；第 4 节每项列出缺口；第 6 节所有能力按阶段尚未编码。

### 9.2 仍不一致 / 仍为缺口的项（设计承认）

1. 产品壳节目监视器仍是示意，不是时间线真帧。  
2. 产品壳默认导出仍是 trim/concat ± finisher，未执行与监视器同一套效果语义。  
3. 变速、变换、透明度关键帧、转场、时间线滤镜/调色在主路径预览与导出均未对齐。  
4. 多轨叠加两端未实现。  
5. 音频增益/淡化未进默认导出对齐；limiter 默认导出未接。  
6. 静态字幕：占位叠字 ≠ 工程条目；成片未烧；草稿无 captions。  
7. 字幕动效：监视器未接 Sampler；产品导出未烧；阶段 C 仅在独立克隆。  
8. 六端均未宣称一致；诚实失败策略待实现后按端补齐，失败≠完成。  
9. Foundation B↔Y 限定对齐**不能**代替产品壳主路径完成。  
10. 未做像素级 diff 实验；native 与 FFmpeg 对同一 dissolve/LUT 是否像素级一致仍标**无法判断**，实现阶段需验证，不能在设计里写成已一致。

### 9.3 与字幕 v6 的关系

- 沿用：成片 = 工程字幕条目（静态+动效）；禁止占位字；烧录开关不能否掉预览字幕；侧车不替代；诚实失败≠完成。  
- 本方案补齐 v6 明确交给「整条时间线」负责的画面/转场/调色/音频与总门禁。  
- 字幕产品接线放在阶段 5，避免在条目未进草稿时假装字幕已一致。

### 9.4 送审结论

本稿已由 v0 修订为 **v1**。啾啾审核认为架构选择成立，并已改掉三处会缩小完成标准的写法。设计审核通过，可以开始编码。产品预览与导出仍然不一致。

