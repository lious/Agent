# 滑动转场进入节目合成器 · 预览↔导出一致性规划（G6，2026-12-17 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（美术设计、音频、字幕导出、跨端）审核；四家同意之前不编码。
> 基线：`feat/studio-foundation-20261125` = `67b5960e92439fbd97832b7bfc6bf50400488e94`（含已合入 G1/G2/G3/G4、`TrimPlanner` 变速曲线对齐 `74e36d50`）。
> 工作区：`/workspace/studio-pec-next-plan-20261217`，分支 `jiujiu/pec-next-plan-20261217`；`origin` push URL = `DISABLED`。不推送，不合入 `main`。
> 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、SQLite `user_version=9`、`schemas/project.schema.json`。
> **预览与导出仍然不一致。** 本文通过也不等于预览与导出整体一致，也不等于六端已验证。Web 按用户 t581u 降低优先级，**不作为本批阻塞项**。
> 不抢：美术设计刚过审的工作台 UI 三切片与 I-061；字幕导出主路径 / SRT·VTT·ASS 边车；音频 `prepare/poll/dispatch` / I-023 / Limiter / 声线克隆；跨端 XD10。

---

## 1. 基线 `67b5960e` 只读代码盘点

> 对照 `docs/studio/preview-export-consistency/design.md`、`PEC-INVENTORY-74c9a490.md`（2026-12-17）、G1–G4 已合入提交，以及本 HEAD 真实代码。**不以** `design.md` §9.3 / 2026-12-08 `inventory.md` 的过时「仍为缺口」清单重列。

### 1.1 已经合入 `67b5960e`、不要再当待做缺口

| 项 | 证据（HEAD） |
| --- | --- |
| 一份状态、一个合成器、两个出口 | `S1ProgramCompositor`；`ProgramCompositorMonitor`（桌面中心预览）；`encodeS1ProgramFrameSequence`（产品导出） |
| 最终节目帧 YUV420 + BT.709 limited | `composeProgramYuv420` / `program-yuv420-before-first-encode` |
| opacity / transform2d / colorBasic / crop | `s2AdmittedEffectTypes`；effect matrix 测 |
| dissolve + luma wipe + **push** | `s2AdmittedTransitionKinds={'dissolve'}` + `hasLumaWipe` / `hasPushTransition`；`push_transition.dart` / `render_push_frame` |
| 文件 LUT 读取 + 产品写入 | `SetFileLut` / `RemoveFileLut`；合成器内字幕前应用 |
| 尺寸 remap（缩小/放大/补黑边） | `same-aspect-proportional-*` / `different-aspect-fit-black-pad` |
| **G1** H.264 CRF 码率档 | `videoBitrateTier` → libx264 CRF；`video_bitrate_tier_h264_crf_20261217_test` |
| **G4** ProRes 口径 | 喂入 YUV420、输出格式变化记「未一致」，不发明通过阈值 |
| 多轨 source-over 叠放 | `s5_video_track_stack.dart`；节目合成器路径 |
| 恒定 linear + piecewise retime | `RetimeMap`；声画同 `sourceAt` |
| **G3** 变速曲线 | `studio.fx/speedCurve@1.0.0`；`SpeedCurveMap` / `mapSpeedCurveStereoPcm`；`b8d7c337`→`89af1ba3` |
| `TrimPlanner._hasSpeedCurve` 对齐 | `74e36d50`→`67b5960e`：匹配 `studio.fx/speedCurve` 与 `@1.0.0` |
| S3 节目声音（增益/关键帧/轨 mute·solo/limiter 选择/内嵌声） | `NativeProductShellProgramAudioEvaluator`；task13 PCM 矩阵 |
| S4 字幕进合成器（有字体） | `drawCaptionsOntoProgramFrame`；无字体 `S1_CAPTIONS_UNSUPPORTED` |
| 视频/字幕轨 M/S | `SetVisualTrackMuteSolo`；`visibleOnly` 导出；`3cc8cc63` |
| 导出克隆 / 任务内固定 / 钉住 bake 诚实失败 | `bindExportCloneForExportStart`；非空 `finisherBake*` → 拒绝、不静默 trim/concat |
| 播放头过序列时长夹最后一帧；作业 `durationUs` 用序列时长 | design 3.11 #1/#2 对应测已在树内 |
| I-060 Limiter inspector 入口 v2 | `5fd714f1`（默认仍关；≠产品验收通过） |

### 1.2 已经讨论定下、不要当新规则重送审或当 Linux 待做

| 边界 | 依据 |
| --- | --- |
| 不合入 `main`；真机/商店/付费 API 不得标通过 | 用户长期约束 |
| Web 低优先级（非删除、非标通过） | t581u |
| 导出克隆不给用户单独编辑 UI | t561u；仅逻辑层 |
| **片段淡化（G5）暂不实现** | `clip-fade-separate-storage-draft-20261211.md` 四家同意；`bookendAfade` 节目声不读 |
| 不发明音频码率档 kbps | design 3.10 |
| 全量跨平台 ≥10000 用例仍暂停 | t460u / t472u |
| 倒放 / 定格 / 光流 / 保调 | `SpeedMappingDisplay` / `RETIME_*` 仍拒绝；G3 明确未开 |
| `curvePointEditing` UI | G3 保持 refused；美术设计工作台 Slice C 另规划，**本刀不抢** |
| 非默认 canvas（非黑底 / 非方 pixelAspect / 非默认色域） | `CANVAS_RENDER_POLICY_NOT_IMPLEMENTED`，设计保留拒绝 |
| 总线音频效果 | `AUDIO_EFFECT_NOT_IMPLEMENTED`，BOTH_REFUSE；归音频域，本刀不碰 |
| Finisher bake（smartblur/colorhold 等） | 钉住非空 graph 时诚实失败；**不得**用导出专用滤镜冒充节目帧；进合成器属更大后续刀，本批不做 |
| I-061 NeRF/3DGS、工作台 UI 三切片 | 美术设计 `d1fd4f98` 已 4/4，由其编码；本刀不抢 |

### 1.3 当前代码中真实存在、尚未闭环的预览↔导出一致性缺口（Linux 可验证）

| ID | 项 | 现状 | 本刀 |
| --- | --- | --- | --- |
| **G6** | **滑动转场（slide）** | dissolve / luma wipe / push 已进同一合成器；`slide` / 方向型擦除 / zoom 等仍 BOTH_REFUSE（push 计划 §6 明确延期） | **本刀规划对象** |
| — | 其它转场（方向硬边 wipe、zoom、iris、dip-to-color 等） | 仍 BOTH_REFUSE | 本刀不做 |
| — | 倒放/定格/光流/保调 | 仍拒绝 | 本刀不做 |
| G5 | 片段淡化 | 四家暂不实现 | 不重开 |
| — | Finisher bake 进合成器 | 钉住即拒；能力缺失 | 另案 |
| — | Web wasm YUV420 | t581u 降优先 | 非阻塞 |
| — | 六端真机 / 全量用例 / 合入 main | 长期红线 | 不做 |

### 1.4 本刀对象定义（G6）

产品壳时间线需要 **剪映/CapCut 常见的「滑动」转场**：出画 clip **固定不动**，入画 clip **从画外滑入并覆盖**出画。这与已合入的 **push（两路同时平移、首尾相接、不重叠）** 几何不同，不得复用 `render_push_frame` 冒充。

当前：无 `studio.fx/slideTransition`；若把 `kind: "slide"` 写入 `transitions` → schema / `S2_TRANSITION_KIND_UNSUPPORTED` / `TRANSITION_PROFILE_UNSUPPORTED` 路径拒绝。预览与导出同拒，属 **能力缺口（BOTH_REFUSE）**，不是「预览有导出无」。

---

## 2. 设计目标与决策

### 2.1 目标

1. 滑动转场进入 **同一节目合成器**：`ProgramCompositorMonitor` 与 `encodeS1ProgramFrameSequence` 对同一交付帧画出同一张带 slide 的最终 YUV420 节目帧（Linux）。
2. 存储与准入沿用 luma wipe / push 先例：**sequence 所属效果插件**，**不改 schema、不改 `user_version=9`**。
3. 与 push / dissolve / luma wipe / 变速曲线的互斥与拒绝码写死，预览与导出 **BOTH_REFUSE** 一致。
4. 零新增 `import 'dart:io'`（`studio_document` / `studio_editor_ui` / web lib）；不接付费 API；不拉大模型权重。

### 2.2 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A. 扩展 `Transition.kind` = `slide` + `direction` | 改 schema | 语义上是「转场」 | 破 `additionalProperties: false` / kind 枚举；`user_version=9` 风险 | **否** |
| **B. 效果插件 `studio.fx/slideTransition@1.0.0`（推荐）** | 对齐 luma wipe / push | 不改 schema；命令/准入/多轨副本模式已验证 | 数据上是效果不是 `transitions` 条目，文档须写清 | **采用** |
| C. ffmpeg `xfade=slide*` | 滤镜图 | 快 | 设计 4.5 禁止导出另走 xfade；监视器无法共用 | **否** |
| D. 复用 push 节点只改文档名 | 同一位移公式 | 省 native | **几何语义错误**（push=两路同移；slide=入画覆盖出画） | **否** |

### 2.3 几何与进度（精确不变量）

- **进度**（与 luma wipe / push 同一公式）：
  - `slideTransitionProgress(t, cut, before, after) = clamp((t - (cut - before)) / (before + after), 0, 1)`
  - 端点精确：`t = cut - before` → 0；`t = cut + after` → 1。
- **方向** `direction ∈ {left, right, up, down}`，默认 `left`。含义：**入画（right clip）从该侧滑入**。
- **偶数像素位移**（对齐 push 的 `push_even_displacement`）：
  - `extent` = 水平时画布宽 W，竖直时画布高 H（均为偶数；奇数输出已由 `PROGRAM_FRAME_ODD_DIMENSION` 拒绝）。
  - `s = even_round(p * extent)`，保证 `s` 为偶数，`0 ≤ s ≤ extent`。
- **合成规则**（在两路 transform/opacity 之后的场景线性 RGB 上；再同一编码曲线回 RGBA → 同一 YUV420）：
  - **出画（left）**：始终画在恒等位置（不平移）。
  - **入画（right）**：按方向平移；**入画覆盖出画**（入画有样处取入画，否则取出画；节目底仍不透明黑）。
  - 以 `direction=left` 为例：入画平移 `translateX = -W + s`；画布列 `x ∈ [0, s)` 取入画，`x ∈ [s, W)` 取出画。`p=0` 全出画；`p=1` 全入画。
  - `right` / `up` / `down` 对称：入画从对应侧进入，覆盖宽度/高度为 `s`。
- **不做**：缓动曲线、边缘羽化、两路同时移动（那是 push）、转场音频交叉淡化、`audioMix`。

### 2.4 管线位置

与 push 相同阶段：`S1NativeCpuFrameSource` / `TimelineVideoGraph.sample` → native `render_slide_frame`（新建，**禁止**调用 `render_push_frame` 冒充）→ 回到 `S1ProgramCompositor`：文件 LUT → S4 字幕 → 最终 YUV420。

- `TimelineVideoPoint` 新增可空 `slide`（direction + progress），与 `lumaWipe` / `push` 并列。
- 导出段配方新增 `slide`（`direction` + `progress[]`），不写 `mixFramesQ16`。
- native 拒绝 `slide` 与 `mix*` / `lumaWipe` / `push` 同时出现。
- **绝不**使用 ffmpeg `xfade`。

### 2.5 与其它效果的次序 / 边界

| 层 | 行为 |
| --- | --- |
| crop / transform2d / opacity / colorBasic | 各路进入 slide **之前**照常 |
| 文件 LUT | slide **之后**对整帧生效 |
| S4 字幕 | LUT **之后**绘制，**不随 slide 移动** |
| 尺寸/帧率 remap | 合成之后照常 |
| 多轨 | 同 push：逐轨副本中 `trackId` 非保留轨的 slide 效果从该副本移除；保留轨正常求值；不因此拒整条多轨工程 |
| 音频 | slide **不改变**节目声音；去掉 slide 后 PCM 应相同 |
| 变速曲线 | 挂 `studio.fx/speedCurve` 的 clip 上设置 slide → 拒绝（与 push/dissolve/luma 互斥同一策略）；拒绝码见 §3 |

---

## 3. 精确接口 / 命令 / 拒绝码

### 3.1 效果常量（拟新增 `packages/studio_document/lib/slide_transition.dart`）

| 符号 | 值 |
| --- | --- |
| `slideTransitionEffectType` | `'studio.fx/slideTransition'` |
| `slideTransitionPluginVersion` | `'1.0.0'` |
| `slideTransitionRequiredFeature` | `'studio.craft.slide-transition.v1'` |
| `slideTransitionDirections` | `{'left','right','up','down'}` |
| `slideTransitionDefaultDirection` | `'left'` |

参数集合封闭（对齐 push）：`sequenceId`、`trackId`、`leftClipId`、`rightClipId`、`cut`、`before`、`after`、`direction`。禁止额外键；`maskMode` / `softness` 等 **不得**出现在 slide 参数里。

### 3.2 编辑命令

- `SetSlideTransition(...)` / `RemoveSlideTransition(...)`（`edit_algebra.dart`），含逆操作 / 撤销。
- 写入时把效果挂到 sequence；同步 `requiredFeatures` 含 `studio.craft.slide-transition.v1`；移除时在无剩余 slide 效果时摘掉该 feature。

### 3.3 准入

- `local_admission.dart`：未消费且非已准入 sequence 效果（luma wipe / push / **slide** / file LUT / speed curve）→ `UNSUPPORTED_EDIT_TECHNIQUE`。
- `requireSlideTransitionProfile`：参数封闭、方向合法、cut/before/after 与 dissolve 同类帧对齐约束、左右 clip 存在且为同轨相邻视频 asset、**两侧 timeMap 为恒定 linear rate=1 且无 speed curve 效果**。
- `s2_program_effects.dart`：识别 `studio.fx/slideTransition`（及兼容别名若需要）；`hasSlideTransition` 并列于 `hasPushTransition`；`transitions[].kind` 非 `dissolve` 仍 `S2_TRANSITION_KIND_UNSUPPORTED`（含 `kind: "slide"`）。

### 3.4 拒绝码（预览与导出同一码）

| 情形 | 拒绝码 |
| --- | --- |
| `transitions` 里 `kind: "slide"`（或任何非 dissolve） | `S2_TRANSITION_KIND_UNSUPPORTED` |
| 参数不封闭 / 非法 direction / profile 失败 | `UNSUPPORTED_EDIT_TECHNIQUE`（或与 push 现网一致的 profile 码，编码时对齐 `requirePushTransitionProfile` 先例，**不得发明第三套**） |
| 同一对 clip 窗口与 dissolve / luma wipe / push / 另一 slide 冲突 | 诚实拒绝（与 push 互斥策略一致；精确码对齐现网 push 冲突码） |
| 任一端 clip 挂 speed curve，或 rate≠1 / piecewise | 与 push 相同：`UNSUPPORTED_EDIT_TECHNIQUE` 或 `SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE` 路径——**编码时对照 `SetPushTransition` 现网行为逐字对齐**，本规划不另造码 |
| 奇数画布 | 既有 `PROGRAM_FRAME_ODD_DIMENSION` |

### 3.5 Native / SDK

- `native/studio_media/src/studio_media.cpp`：`parse_slide_transition` + `render_slide_frame`；能力位 `slideTransitionCpuV1`。
- `studio_sdk.dart` / `s1_native_cpu_frame_source.dart`：预览与导出配方传 `slide`；多轨叠放传递。

---

## 4. 改动文件清单（仅审核通过后的编码阶段；本提交不含产品代码）

| 文件 | 改动 |
| --- | --- |
| 新增 `packages/studio_document/lib/slide_transition.dart` | 常量、进度、位移、profile、`SlideTransitionSample` |
| `packages/studio_document/lib/edit_algebra.dart` | `SetSlideTransition` / `RemoveSlideTransition` |
| `packages/studio_document/lib/local_admission.dart` | 准入例外 + `requireSlideTransitionProfile` |
| `packages/studio_document/lib/s2_program_effects.dart` | `hasSlideTransition` |
| `packages/studio_document/lib/timeline_graph.dart` | `TimelineVideoPoint.slide`、sample、导出段配方 |
| `packages/studio_document/lib/s5_video_track_stack.dart` | 逐轨副本移除非本轨 slide |
| `packages/studio_document/lib/definition_fingerprint.dart` | profile 挂钩 |
| `packages/studio_document/lib/speed_curve.dart` / 相关互斥 | 识别 slide 类型，避免被当成可合成滤镜；转场互斥对齐 push |
| `packages/studio_sdk/lib/studio_sdk.dart`、`s1_native_cpu_frame_source.dart` | 配方传递 |
| `native/studio_media/src/studio_media.cpp`（+ 测试） | `render_slide_frame` |
| 新增 Linux 测 | 见 §5 |

**不改**：`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`remainingAcceptance`、S4 字幕绘制算法、文件 LUT 算法、音频 `prepare/poll/dispatch`、`SetAudioTrackState`、Limiter、XD10、工作台 UI 控件（美术 Slice A/B/C）。

---

## 5. Linux 验证矩阵

前提：`STUDIO_MEDIA_LIBRARY` 指向本工作区**重新编译**的 `libstudio_media.so`；字幕用例写明 `STUDIO_CAPTION_FONT`；无字体仍 `S1_CAPTIONS_UNSUPPORTED`。

新增例如：

- `packages/studio_document/test/preview_export_consistency/slide_transition_math_20261217_test.dart`
- `packages/studio_sdk/test/preview_export_consistency/slide_transition_compositor_20261217_test.dart`

| # | 断言 |
| --- | --- |
| 1 | 四向 × 窗口关键交付帧：监视器最终 YUV420→`preview_pixels(max_long_edge=0)` 与 `encodeS1` `preEncoderSamples` 同转换后 **0 差** |
| 2 | 同批帧 libx264 `-qp 0` 编解码后 Y/U/V 与预编码 **0/0/0** |
| 3 | 几何：`p=0` = 无转场左片段；窗口结束后 = 右片段；中点覆盖宽度/高度 = 偶数 `s`；出画未平移 |
| 4 | **与 push 对照**：同一工程分别挂 push vs slide，中点帧 **不得**逐字节相同（防止误接 `render_push_frame`） |
| 5 | slide + 文件 LUT：LUT 在 slide 后整体生效，双出口 0 差 |
| 6 | slide + 字幕（有字体）：字幕不随 slide 移动，双出口 0 差；无字体诚实拒绝 |
| 7 | slide + 尺寸 remap（缩小/放大/补黑边）：`postRemapPreEncoderSamples` 一致；`qp 0` 0 差 |
| 8 | 多轨：另一视频轨上的 slide 不影响保留轨正确叠放，双出口 0 差 |
| 9 | 拒绝：`transitions.kind=slide` → `S2_TRANSITION_KIND_UNSUPPORTED`；非法 direction / 参数不封闭 / 与 dissolve·luma·push 冲突 / speed curve clip → 诚实拒绝且 **BOTH_REFUSE** |
| 10 | 音频：带 slide 导出音轨 PCM 与去掉 slide 后相同 |
| 11 | 回归：dissolve / luma wipe / push / G3 变速曲线既有测；四包 `dart analyze` 0 error |

默认 CRF23 残差只记录，不作本刀通过条件。**不得**宣称预览与导出整体已一致；**不得**标六端真机通过。

---

## 6. 非目标与各助手边界

| 谁 | 本刀 |
| --- | --- |
| 啾啾 | G6 slide 数据面 + native + Linux PEC 测（审核通过后） |
| 美术设计 | **不**做转场选择 UI / 四向控件（其工作台 Slice B 已含 push 控件规划；slide UI 若需要另开刀）。不碰 I-061 |
| 音频 | 不改 `prepare/poll/dispatch`、Pulse、`SetAudioTrackState`、Limiter、声线克隆；本刀仅断言 slide 不改变 PCM |
| 字幕导出 | 不改 SRT/VTT/ASS 边车与 S4 绘制；本刀仅复用「字幕在 LUT 后、不随转场移动」合同 |
| 跨端 | 不改 XD10 / schema v10 / RTC；多轨副本规则对齐 push，不扩展跨端协议 |

明确不做：其它转场种类；finisher bake 进合成器；片段淡化；倒放/定格/光流/保调；`curvePointEditing`；Web wasm；六端真机；全量用例；合入 `main`；推送。

---

## 7. 请四位助手确认的点

1. 是否同意方案 B：`studio.fx/slideTransition@1.0.0` sequence 效果插件，不改 schema / `user_version=9`；`transitions.kind=slide` 继续拒绝。
2. 是否同意 slide **几何**：出画固定、入画覆盖滑入；与 push（两路同移相接）明确区分；§2.3 四向与偶数位移。
3. 是否同意进度公式与 luma wipe / push 相同；不做缓动与转场音频淡化。
4. 是否同意互斥与拒绝码对齐 push 现网，不发明第三套码表。
5. 是否同意多轨副本移除非本轨 slide，不改 dissolve 多轨既有行为。
6. 是否同意本刀 **不做 UI 入口**（避免与美术工作台切片抢线）。
7. 是否同意验收 #4（slide 中点帧不得与 push 逐字节相同）作为防回归硬条件。

---

## 8. 自审记录

| 检查 | 结果 |
| --- | --- |
| 是否把已合入 G1–G4 / File LUT / 多轨 / S3 / S4 / M/S / 曲线 再列成缺口？ | **否** — §1.1 明示已闭环 |
| 是否重开 G5 淡化或 canvas 非默认？ | **否** — §1.2 |
| 是否抢美术 UI / I-061、字幕边车、音频 underrun、XD10？ | **否** — 文首与 §6 |
| 是否用 xfade 或复用 push 节点冒充 slide？ | **否** — §2.2 D/C 否定；§5 #4 防回归 |
| 是否改 schema / user_version / LICENSE / remainingAcceptance？ | **否** |
| 是否宣称整体预览=导出或六端通过？ | **否** — 文首与 §5 |
| 占位符 / TBD？ | **无** — 互斥精确码要求编码时对齐 push 现网（明确指针，非空洞 TBD） |
| 范围是否单刀可审可测？ | **是** — 仅 G6 slide |

---

## 9. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-17 | `slide-transition-compositor-plan-20261217.md` | 全文新增 | 无 | 基于 `67b5960e` 只读盘点（已闭环 vs 真实剩余缺口），选定 G6 滑动转场按 luma wipe/push 先例进入同一节目合成器；明确与 push 几何差异、接口/拒绝码/Linux 矩阵/边界；零产品代码、未推送 | 父助手委派：时间线预览与导出一致性剩余缺口盘点 + 下一批纯文档规划送四家互审；用户 t597u「干活」 |
