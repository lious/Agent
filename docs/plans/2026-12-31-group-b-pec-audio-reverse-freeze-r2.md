# 组 B #1（PEC）/ 兼组 B #3 音频专项：节目音频倒放与定格静音（`pecReverse` / `pecFreeze` 音频 PEC）接入节目音频求值与桌面离线导出（R2）

- 状态：待四方审核（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 B 第 1 项（时间线预览与导出一致 PEC）**，兼 **组 B 第 3 项（音频专项）**；承接 `docs/plans/2026-12-31-group-b-pec-reverse-freeze-r2.md` §2.2 / §5 留给「下一音频 PEC 切片」的倒放音频与定格静音。
- 远端基线：`origin/feat/studio-foundation-20261125` 顶端 `f8cb18b1`（R1；基线代码 `b3b6cfff`）。`main` 仍为 `5b753f0d`。下文行号均按 `b3b6cfff` 逐行核对。
- **R1 → R2 修订对照**：
  1. **收窄 §5 嵌套音频拒绝范围为按贡献嵌套路径精确判定**（响应跨端 R1 必改 1）：在 `packages/studio_document/lib/nest_render_projection.dart` 的 `ResolvedNestedAudioContribution`（`:87-125`）新增默认空列表字段 `final List<String> pathClipIds`（镜像 `ResolvedNestedVideoLayer.pathClipIds`，`:61, :78`），于嵌套展开 `:1599` 填充 `[...parentPathClipIds, clip['id']]`、非嵌套 `:1646` 填充 `[clip['id']]`；`product_shell_program_audio_evaluator.dart` 仅当某嵌套音频贡献的 `pathClipIds`（含根嵌套序列片段、各级祖先与 `leafClipId`，并按 §4.1 含链接组继承判定）命中非恒等配置时，才抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED')`，杜绝误杀「工程含嵌套音频 + 无关普通片段开启倒放/定格」场景；T7 补测该正向放行用例。
  2. **落盘两项非阻塞提醒**（响应跨端 R1 非阻塞 1–2）：音频原生转场拒绝明确对两端 `leftClipId` / `rightClipId` 均按 §4.1（含完整链接组继承）判定；在紧邻开关的 `d3-reverse-freeze-reason` 首句进一步明示默认未链接工作台模式下视频片段开关不会自动作用于音轨上独立的关联音频片段。
- 路径更正：节目音频求值器实际位于 `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`（419 行）；`audio_mix_recipe.dart` 实际位于 `packages/studio_document/lib/`（474 行）。
- 编号保留声明：本规划不占用且不假装找回 C31、M40、X34 原文。

## 1. 现状与缺口（只读核对）

1. **画面已接入，音频明确未接入**：`ClipRetimeSpec` 注释写明不影响音频（`packages/studio_motion_fx/lib/src/clip_retime.dart:81-85`）；开关标题为「倒放（仅画面）」（`professional_workbench_panels.dart:660`）与「定格（整段保持首帧，仅画面）」（`:667`）；`d3-reverse-freeze-reason`（`:705-706`）写「仅作用于 S1 节目画面取样，不影响音频」；横幅 `:683` 与徽章 `motion_fx_inspector_panel.dart:113` 写「仅画面取样」。
2. **节目音频只有一条产品求值链**：监视器播放（`program_compositor_monitor.dart:770`）、桌面 S1 导出（`professional_workbench_controller.dart:5651`，PCM 路径交给 `encodeS1ProgramFrameSequence` `:5679`，`encodeS1` 只混流已准备好的 `programAudioPcmPath`，`s1_offline_program_frame_export_io.dart:85-90`）与纯音频导出（`:5810`，`:5833`）都调用 `NativeProductShellProgramAudioEvaluator.prepareProgramAudio`（`product_shell_program_audio_evaluator.dart:71`，由 `apps/studio_demo/lib/main.dart:219` 注入）。因此在这一处接入即可保证预览与导出逐样本一致。
3. **求值器不读 `professionalData`**：它只读工程文档副本上的私有键 `_clipAudioGainCurvesByClipId`（`:105-121`）与 `_programAudioMixerConfig`（`:253-254`）；这两个键由 `patchProductShellClipAudioGainCurves`（`product_shell_program_audio.dart:493-507`）等在准备用副本上写入（监视器 `:760-763`，导出 `:5646-5649`、`:5804-5807`）。`clipRetimeByClipId` 目前只进入画面快照（监视器 `:622-625`、导出克隆 `:1596-1601`、快照重建 `:1857`、`:1960`、`:5693`）。
4. **分段与取样**：每个贡献生成一个分段（内嵌音频 `:178-196`，音轨片段 `:217-235`），`destStart`/`sampleCount` 由 `rootStart`、`rootDuration` 按 48 kHz `tiesToEven` 取整（`:143-152`），`decodeSampleCount` 取 `leafSourceDuration`（`:153-157`），`startSample` 为 `origin + leafSourceStart`（`:184-188`、`:223-227`）；`effectiveRate <= 0` 抛 `TIME_MAP_MISMATCH`（`:161-163`）。`audio_pipeline.dart` `_prepareAudio`（`:254`）解码 48 kHz 交错立体声（`:335-354`），再按 speedCurve（`:358-367`）、`timeMap`（`:368-385`）或恒定 rate（`:387-396`）映射到 `destN` 帧；映射函数按整帧搬运左右声道（`audio_mix_recipe.dart:179-180`、`:222-223`、`:255-256`）。随后 `audio.gainDb` 曲线按分段本地时间 `local / 48000` 求值（`audio_pipeline.dart:204`），增益包络按分段字段求值（`:195-203`）；快速路径 `mixOverlappingAudioSegmentsToSink`（`audio_mix_recipe.dart:371`）同样消费映射后的分段 PCM。链路中**没有片段淡入淡出**；片段静音通过准备副本 `muted == true` 直接剔除该贡献（`program_audio_contributions.dart:63, 76`），属于硬切零贡献。
5. **混音页离线混音是另一条链**：`evaluateTimelineMix`（`:3253`）→ `_evaluateTimelineMixCore`（`:3259`），只遍历音轨片段且要求 `pcm[clip.id]` 已加载（`:3285-3291`），按 `sourceIndex = (sourceStart + i * clip.rate).round()` 取样（`:3390`），跳过 `c.muted`（`:3346`）；`runMixerTwoPassLufs`（`:3715`）在 `:3724` 调用同一核心。它不读 `pecReverse` / `pecFreeze`。
6. **链接音频的真实表示**：链接音视频是两个不同 `clipId`，由 `linkGroupId` / `linkGroups` 关联（`nest_edit.dart:280-289`）。专业面板开关只写入当前选中片段 `clipId`（`professional_workbench_controller.dart:2474-2476, 2492-2519`）。工作台投影生成的片段一律写 `'linkGroupId': null`（`professional_nle_adapter.dart:236, 316, 655, 738`）。`includeEmbeddedAudioInProgramAudio` 默认 `false`（`:1498`），此时只有音轨片段进入节目音频；为 `true` 时只有视频轨片段的内嵌音频进入，二者并存抛 `AUDIO_SOURCE_MODE_AMBIGUOUS`（`program_audio_contributions.dart:44-46, 58-84`）。**结论：默认模式下，在视频片段上打开倒放/定格不会命中任何音频贡献；只有在该视频的内嵌音频模式，或链接音频片段自身被设置，或工程文档保留完整链接组时才会作用到声音。**
7. **`preservePitch`**：开关 `:671` 只写元数据；`d3-preserve-pitch-note`（`:708-710`）写「保调请求仅为元数据，需 DSP 后端，不改变输出音频」；`studio_nle_ops/lib/src/engine.dart:323-324` 抛 `PITCH_PRESERVE_RUNTIME_CLOSED`；`packages/studio_audio_dsp/lib` 下没有任何 pitch / time-stretch 实现。**决定：`preservePitch` 继续留在后续独立切片，本切片不读、不写、不改其文案。**倒放音频按采样帧倒序播放，音调随之反向，这是倒放本身的定义，不依赖保调。

## 2. 范围

### 2.1 目标
1. 对命中的节目音频贡献：倒放按目标采样帧倒序，定格输出精确静音；监视器播放、桌面 S1 导出、纯音频导出共用同一求值器，逐样本一致。
2. 混音页 `evaluateTimelineMix` 与两遍 LUFS 对音轨片段采用同一规则。
3. 非法配置、嵌套贡献、画面已拒绝的原生转场在音频侧同样 fail-closed；Web 导出维持既有拒绝。
4. 文案如实说明作用对象与链接音频边界。

### 2.2 明确不做
- 不接入 `preservePitch`、不变调、不做时间伸缩；不改 `timeMap`、旧禁用开关与 `ramp`。
- 不自动把视频片段的开关复制到链接音频片段的专业配置，不按素材或时间重叠推断链接。
- 不改 Foundation 路径 `playTimeline`（`studio_sdk.dart:5588`）与 `exportVideo`（`:5834`，内部音频 `:6244`）：它们不读取专业面板配置，与画面切片的 Foundation 边界一致。
- 不改 `studio_audio_dsp`、总线、静音/独奏、限制器与 LUFS 算法；不改字幕。
- `studio_document` 不引入 `studio_motion_fx` 与 `dart:io`（其依赖仅 `studio_contracts`、`studio_interchange`）。

## 3. 数据传递

1. `studio_document/lib/product_shell_program_audio.dart`：在 `:507` 之后新增 `patchProductShellClipRetime(projectDocument, {required Map<String, Map<String, dynamic>>? clipRetimeByClipId})`，把已提取的原始 JSON 深拷贝写入准备用副本私有键 `_clipRetimeByClipId`；为空时移除该键。不解析、不依赖 `studio_motion_fx`。
2. 监视器：`program_compositor_monitor.dart` 在 `:763` 之后写入 `extractClipRetimeByClipId(profPreview['clips'], clipIds: {for (final c in widget.session.clips) c.id})`；`programAudioPrepareFingerprint`（`:163-189`）新增可选参数 `clipRetimeFingerprint`，在 `:709-719` 传入，保证播放中切换开关会从当前播放头重新准备。
3. 导出：`professional_workbench_controller.dart` 新增 `_clipRetimeForExportJob(job)`，与 `_clipAudioGainCurvesForExportJob`（`:1805-1828`）相同，优先读任务固定克隆 `timeline['clipRetimeByClipId']`（由 `:1596-1601` 写入），否则读实时 `professionalData`；在 `:5649` 与 `:5807` 之后调用补丁函数。
4. 求值器：读取 `d['_clipRetimeByClipId']`，用 `ClipRetimeSpec.fromProfessionalClipConfig` 解析（`studio_sdk` 已依赖 `studio_motion_fx`，`product_shell_program_audio_evaluator.dart:12`）；非 bool 抛 `StudioException('CLIP_RETIME_INVALID')`。导出侧 `:5662-5675` 只吞掉三种「无音频」错误，其余重新抛出，因此该错误会使导出失败而不是静默出片。

## 4. 命中规则与采样级数学

### 4.1 命中规则（按贡献判定）
对每个 `ResolvedNestedAudioContribution`（`nest_render_projection.dart:87-126`）：
1. 若 `leafClipId` 自身配置非恒等，采用自身配置。
2. 否则，若准备用文档的 `linkGroups` 中存在包含 `leafClipId` 的完整链接组，且组内其他成员中恰有非恒等配置并且彼此一致，则继承该配置；若不一致，抛 `CLIP_RETIME_INVALID`。
3. 否则不处理。视频片段与其链接音频片段 `clipId` 不同，且工作台投影写 `linkGroupId: null`，所以默认情况下在视频片段上打开开关**不会**改变链接音频片段；用户需在该音频片段上单独打开开关。内嵌音频模式下 `leafClipId` 就是视频片段自身，直接命中。
4. 分段新增字段 `'pecAudioRetime': 'reverse' | 'silence'`，仅在命中时写入；未命中分段与现状逐字节一致。

### 4.2 定格（`pecFreeze == true`，优先于倒放）
- 在 `audio_pipeline.dart:398` 之前，将该分段映射后的 PCM 替换为 `Float32List(destN * 2)`（全 `0.0`），不解码结果参与混音。与片段静音一样是硬切零贡献，不新增淡入淡出；直接填零而不是乘零，避免源 PCM 中的 `NaN` 传播。该分段仍按原 `destStart`、`sampleCount` 占位，不影响其他重叠分段。
- `streamIndex == null` 的分段本就贡献静音（`:327-329`），保持不变。

### 4.3 倒放（`pecReverse == true && pecFreeze == false`）
- 在 `:358-397` 的变速映射**之后**、`:398` 之前，对映射后的目标 PCM（`destN` 帧，交错立体声）按帧倒序：对 `i ∈ [0, destN)`，`out[2i] = pcm[2(destN-1-i)]`，`out[2i+1] = pcm[2(destN-1-i)+1]`。只倒序帧，左右声道不互换。
- 这等价于目标第 `i` 帧取正向第 `destN-1-i` 帧，因此 rate、speedCurve、分段 `timeMap` 的速度大小保持不变，结果不越出该分段已解码的源窗口。
- `audio.gainDb` 曲线（`:204`）与增益包络仍按目标本地时间正向求值，**不随音频倒序**；静态增益、轨道条、闪避、总线不变。
- `destN == 1` 时结果不变。

### 4.4 混音页离线混音
- `_evaluateTimelineMixCore` 在 `:3346` 的片段循环内，以 `clip.id` 按 §4.1 同样规则（链接信息取 `_storedNleJson()`）判定。
- 定格：跳过该片段（与 `c.muted` 相同的零贡献）。
- 倒放：`:3390` 改为 `sourceIndex = (sourceStart + (clipFrames - 1 - i) * clip.rate).round()`，其中 `clipFrames` 为 `:3349`；各声道平面按同一帧索引读取（`:3432-3434`），不互换声道。增益关键帧与 `audio.gainDb` 曲线仍按 `i` 正向求值。
- 非法配置写入失败说明并包含 `CLIP_RETIME_INVALID`，返回 `null`。

## 5. Fail-closed 与平台边界

- **嵌套（按嵌套路径精确判定，与画面一致）**：在 `packages/studio_document/lib/nest_render_projection.dart` 的 `ResolvedNestedAudioContribution`（`:87-125`）新增可选字段 `this.pathClipIds = const <String>[]`（镜像 `ResolvedNestedVideoLayer.pathClipIds` `:61, :78`），在嵌套递归 `:1599` 传入完整路径 `[...parentPathClipIds, clip['id']]`、非嵌套 `:1646` 传入 `[clip['id']]`。音频准备阶段：① 对每个 `contribution.isNested == true` 的贡献，仅当其 `pathClipIds`（为空时退化为 `[contribution.leafClipId]`）上任一片段按 §4.1（含链接组继承）命中非恒等配置时，抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'NEST_SNAPSHOT_EFFECT_UNSUPPORTED')`；② 若根时间线上存在 `source.kind == 'sequence'` 的嵌套序列片段自身按 §4.1 命中非恒等配置（即使子序列无音轨贡献），同样抛该错误；③ 工程含未启用倒放/定格的嵌套音频贡献，而另有一个无关普通片段启用倒放/定格时，**正常放行并生效**（与 `s1_native_cpu_frame_source.dart:909-928` 画面侧口径严格一致），同时覆盖纯音频导出不经过画面守卫的情况。
- **原生转场（含链接组继承判定）**：`transitions` 中 `enabled == true` 的 `leftClipId` / `rightClipId`（`timeline_graph.dart:692-696`），以及转场效果 `parameters.leftClipId` / `rightClipId`（`:522-526`，`luma_wipe.dart:117`），两端均按 §4.1（含完整链接组继承）解析，任一端命中非恒等配置时，音频准备抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`，与画面一致；纯音频导出同样拒绝。
- **Web**：`registerWasmEncodeS1Override` 内 `:283-296` 已对非恒等 `clipRetimeByClipId` 抛 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`，保持不变。
- 平台表：桌面预览与桌面导出共用 `prepareProgramAudio`；Web 导出继续显式拒绝；移动端不宣称真机验收。

## 6. UI 诚实文案与需同步的断言

- 开关标题 `:660` 改为「倒放（画面与该片段节目音频）」，`:667` 改为「定格（画面保持首帧，该片段节目音频静音）」；Key 与 `contentPadding: EdgeInsets.zero` 不变。
- `d3-reverse-freeze-reason`（`:705`）改为：
  `旧文档级倒放/定格开关保持禁用（不开放文档 P2 timeMap）；请使用上方「倒放（画面与该片段节目音频）」「定格（画面保持首帧，该片段节目音频静音）」开关。默认未链接模式下，勾选视频片段不会自动作用于音轨上的独立音频片段：仅当该片段自身有节目音频贡献（如内嵌音频模式或选中音频片段），或工程保留完整链接组且音频端未单独设置时，音频才按采样帧倒序或静音；保调未接入。`
- `d3-motion-curve-banner`（`:683`）改为（保留两条既有精确子串）：
  `12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频（保调未接入；单轨/底轨转场含非恒等动效/蒙版、全部原生转场含非恒等调节图层或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）`
- `motion-fx-honesty-badge`（`motion_fx_inspector_panel.dart:113`，外层 `Semantics(liveRegion: true)` 在 `:97-98`，保持不变）改为：
  `纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（画面与该片段节目音频：倒放按采样帧倒序，定格静音；保调未接入）；未接 GPU、未接 Web 导出，AI 分割未接线。`
- `d3-preserve-pitch-note`（`:708-710`）不改。
- **需同步的整串断言**：
  1. `group_b_pec_reverse_freeze_20261231_test.dart:42`（`d3-reverse-freeze-reason` 整串）
  2. `group_b_pec_reverse_freeze_20261231_test.dart:140`（横幅整串）
  3. `group_b_pec_reverse_freeze_20261231_test.dart:148`（徽章整串）
  4. `group_b_pec_adjustment_layer_20261231_test.dart:129`（横幅整串）
  5. `group_b_pec_adjustment_layer_20261231_test.dart:137`（徽章整串）
  6. `motion_fx_inspector_panel_m30_20261226_test.dart:83`（徽章整串）
- 子串断言 `group_b_audio_pec_20261228_test.dart:347` 与 `group_b_step1_motion_mask_pec_20261228_test.dart:562` 保持通过。
- **T6 音频断言的处理**：`clip_retime_compositor_pec_20261231_test.dart:532` 的用例名声称音频不变；但 `:641-650` 两次调用 `compileOfficialMixInputs` 使用同一个未携带 `_clipRetimeByClipId` 的 `audioDoc`，并未经过 `prepareProgramAudio`，因此本切片后仍会通过，但它不再证明节目音频不变。处理：把 `:532` 用例名中的 `audio PCM sample-exact unchanged` 改为 `official mix inputs unchanged without prepare-only retime key`，并在 `:616` 注释处注明节目音频行为由新测试覆盖。此项列入 4/4 审核范围。

## 7. 计划改动文件清单

1. `packages/studio_document/lib/product_shell_program_audio.dart`（新增补丁函数）
2. `packages/studio_document/lib/nest_render_projection.dart`（`ResolvedNestedAudioContribution` 新增 `pathClipIds = const <String>[]` 并在 `:1599, :1646` 填充）
3. `packages/studio_media/lib/audio_pipeline.dart`（映射后倒序 / 填零）
4. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`（解析、命中规则、分段字段、按 `pathClipIds` 嵌套拒绝与含链接组转场拒绝）
5. `packages/studio_editor_ui/lib/program_compositor_monitor.dart`（写入私有键、指纹）
6. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（导出任务固定 retime、混音页离线混音）
7. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（开关标题、说明、横幅）
8. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`（徽章）
9. §6 列出的 3 个既有测试文件与 `clip_retime_compositor_pec_20261231_test.dart`
10. 新增 `packages/studio_media/test/clip_retime_audio_pcm_20261231_test.dart`、`packages/studio_sdk/test/preview_export_consistency/clip_retime_program_audio_pec_20261231_test.dart`、`packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart`

## 8. 定向测试计划（4/4 通过后编码并执行）

1. **T1**：倒序按帧进行，左右声道保持配对；`destN == 1` 不变；rate = 2 与 speedCurve 映射后倒序等于正向结果的帧倒序。
2. **T2**：定格输出全 `0.0`，源含 `NaN` 时仍为 `0.0`；倒放与定格同时为真时静音。
3. **T3**：`audio.gainDb` 曲线与增益包络在倒放后仍按正向本地时间作用；静音、独奏、总线结果只因该分段变化。
4. **T4**：真实 `NativeProductShellProgramAudioEvaluator` 下，监视器准备与导出准备（含任务固定克隆）的 `mix.f32` 逐样本一致；内嵌音频模式命中视频片段自身。
5. **T5**：链接音频：链接音频片段自身设置时生效；`linkGroupId: null` 时视频片段设置不影响它；完整链接组时继承；冲突抛 `CLIP_RETIME_INVALID`。
6. **T6**：`evaluateTimelineMix` 与 `runMixerTwoPassLufs` 对音轨片段倒放/定格符合 §4.4。
7. **T7**：非法配置抛 `CLIP_RETIME_INVALID`；嵌套路径命中非恒等配置抛 `UNSUPPORTED_EDIT_TECHNIQUE`，而**存在嵌套音频贡献 + 无关普通片段开启倒放/定格时节目音频准备正常成功**；转场两端命中（含链接组继承）抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`；播放中切换开关触发重新准备。
8. **T8**：开关标题、说明、横幅、徽章文案与 390×844 / 1280×800 无溢出；旧禁用开关仍 `onChanged == null`。
9. **T9**：Web 导出仍抛 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`（回归 `clip_retime_web_export_guard_20261231_test.dart`）。
10. **T10**：回归 `group_b_audio_pec_20261228_test.dart`、`group_b_pec_reverse_freeze_20261231_test.dart`、`clip_retime_compositor_pec_20261231_test.dart`、`group_b_pec_adjustment_layer_20261231_test.dart`、`motion_fx_inspector_panel_m30_20261226_test.dart`、`task13_program_audio_pcm_matrix_test.dart`、`s3_program_audio_applies_clip_mute_and_track_solo_test.dart` 与 `u3` 守卫（`LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）；改动与新增文件 `flutter analyze` 0 错误 0 警告。
