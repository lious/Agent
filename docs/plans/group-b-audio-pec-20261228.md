# 组 B 规划（R1）：音频混音器离线混音、动态处理、两遍 LUFS、总线路由与 `audio.gainDb` 曲线接入节目音频（预览与导出一致 PEC）

- **状态**：R1 初稿。纯规划文档，未修改任何产品代码，未提交，未推送。须获**字幕导出、音频、跨端、美术设计 4/4 审核同意**后方可编码；未获 4/4 前不修改任何产品代码。
- **负责助手**：啾啾起草，按 `docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 4/4 → 编码 → 定向测试）执行。不合入 `main`。
- **基线**：远端 `origin/feat/studio-foundation-20261125` 顶端 `83500b8d2912c1fe705265f0e925a14160bc9c4b`（组 B 第一步动效、贝塞尔曲线与形状蒙版代码落地提交）。组 A 第 1–4 步与组 B 第 1–2 项（调色、动效/蒙版）已落地；组 A 第 5 步全量测试与组 B 第 4 项六端全量可视化交互测试继续暂停；`timeline.audio.appendAsset` 保持不接线。
- **双总清单归属**：
  - 主归属：**组 B 第 3 项 · 音频：混音器离线混音、动态处理、两遍 LUFS、总线路由**（承接 `docs/plans/capability-d5-audio-20261228-r4.md` 单列后续的节目声音接线与总线路由，以及 `docs/plans/group-b-step1-pec-motion-mask-20261228-r3.md` §五 留待本切片统筹处理的 `audio.gainDb` 贝塞尔曲线）。
  - 关联项：**组 B 第 1 项 · 时间线预览与导出一致（PEC）**（使桌面监视器 Pulse 预览、桌面视频含音轨导出、纯音频导出与混音页离线求值共用同一套音频 DSP 与总线路由语义，对齐剪映/CapCut 专业音频混音与响度交付能力）。
- **不宣称整体 PEC 或响度资格完成**：本切片完成后 `previewExportConsistent` 仍保持 `false`，`v024Claimed` / `i060Claimed` / `defaultExportUsesLimiter` 仍保持 `false`，不宣称整体 PEC、V-024/I-060 资格或六端真机验收通过。

---

## 一、现状与缺口（基于 `83500b8d` 实码核对）

### 1.1 已落地能力（本切片复用，不重复造轮子）

- **混音页内 D5-r4 已实现**（但仅停留在混音页内部）：
  - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2746-2984` 的 `evaluateTimelineMix()` 已实现按时间线对齐的混音页离线混音，包含轨级推子/声像、参数化 3 段 EQ（`ThreeBandParametricEq`）、压缩（`DynamicsCompressor`）、门限（`NoiseGate`）、双路自动闪避（`AutoDuckingProcessor`）及文档增益关键帧求值，但结果只写入 `timelineMixBuffer` / `timelineMixNote`，明确未进入节目预览与导出。
  - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:3043-3087` 的 `runMixerTwoPassLufs()` 已在混音页内实现针对 `timelineMixBuffer` 的两遍 LUFS 测量与限幅，但明确标注「尚未接入节目声音导出路径」。
- **文档与底层音频基础设施已存在**：
  - 实际节目音频执行管线在 `packages/studio_media/lib/audio_pipeline.dart:8-213`（注：`packages/studio_document/lib/audio_pipeline.dart` 不存在），由播放与导出共用 `mixOverlappingAudioSegmentsToSink`（`packages/studio_document/lib/audio_mix_recipe.dart:371-449`）与可选后置限幅 `applyProgramLimiterAfterBusMix`（`packages/studio_media/lib/audio_pipeline.dart:167-194`）。
  - `packages/studio_document/lib/audio_bus.dart:27-146, 390-459` 已有 `AudioBus`、`AudioBusGraph`（最多 64 条总线、环路检测、拓扑排序、`gainDb`/`pan`/`muted`/`solo`）与 `mix48k`；`packages/studio_document/lib/audio_routes.dart:6-75` 已有原子命令 `SetAudioBusRoutes`。
  - `packages/studio_audio_dsp` 已有纯 Dart、无 `dart:io` 的 `ThreeBandParametricEq`、`DynamicsCompressor`、`NoiseGate`、`AutoDuckingProcessor`、`LoudnessMeter`、`TruePeakLimiterNode`、`LoudnessNormalizer`；`packages/studio_media/pubspec.yaml` 已依赖 `studio_document` 与 `studio_audio_dsp`；`packages/studio_motion_fx` 无任何依赖且纯 Dart。
  - `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart:48-252` 的 `NativeProductShellProgramAudioEvaluator.prepareProgramAudio` 是监视器与桌面导出的统一入口；已有 16 处测试替身 `implements ProductShellProgramAudioEvaluator`。

### 1.2 待关闭的五处实码缺口

1. **缺口 A：混音器轨级推子、声像、动态处理（EQ/压缩/门限）与双路自动闪避未接入节目音频（预览与导出）**
   - `professional_workbench_controller.dart:2794, 3089-3118` 把轨级参数写入 `data['mixer'][trackId]`，把双路闪避开关写入 `data['ducking']`。
   - 监视器播放准备（`packages/studio_editor_ui/lib/program_compositor_monitor.dart:660-694`）和桌面视频/纯音频导出（`professional_workbench_controller.dart:3900-3926, 4027-4053`）完全未读取 `data['mixer']` 与 `data['ducking']`。
   - 既有实现通过 `combinedClipAndTrackStaticDbByClipId`（`packages/studio_document/lib/product_shell_program_audio.dart:425-456`）把 `track.gainDb` 加进片段 `staticDb` 后交给 `patchProductShellClipStaticGains`（`:253-329`）。该路径存在两处约束：接入混音器轨级推子后绝不能再把 `track.gainDb` 重复叠加一次；且原路径在片段拥有非空文档增益关键帧时会跳过 `staticDb` 写入，导致轨道 `gainDb` 静默失效。
2. **缺口 B：总线路由在产品壳被硬编码覆盖，且混音页缺少总线管理界面**
   - `packages/studio_editor_ui/lib/professional_nle_adapter.dart:351` 在每次构建 `nleDocument` 时，把每条音频轨的 `'busId'` 硬编码为 `'bus-master'`，直接抹掉已分配的子总线路由。
   - `packages/studio_editor_ui/lib/professional_workbench_panels.dart:765-930` 的混音页没有子总线创建/删除、音频轨目标总线选择、子总线上级路由或总线推子/声像/静音/独奏控件，也没有把 `SetAudioBusRoutes` 接入工作台撤销历史。
   - `packages/studio_document/lib/audio_bus.dart:51-53` 的 `AudioBus.fromJson` 对非空 `effectIds` 抛出 `AUDIO_EFFECT_NOT_IMPLEMENTED`；本切片须尊重该契约，不在 `audioBuses[].effectIds` 中塞入未实现效果。
3. **缺口 C：两遍 LUFS 未持久化、未钉入导出克隆、未接入 `audio_pipeline.dart` 共享路径**
   - `professional_workbench_controller.dart:2624-2627, 3031-3087` 中 `mixerTwoPassEnabled` 与 `mixerTwoPassTargetLufs` 仅是控制器内存字段，不写入 `session.professionalData`，不进撤销历史，也不在 `exportCloneTimelineFromSession`（`:1185-1237`）中钉死。
   - `packages/studio_media/lib/audio_pipeline.dart:167-194` 后置阶段仅支持单遍 `applyProgramLimiterAfterBusMix`，未支持两遍 LUFS 测量与限幅，也未防止两遍 LUFS 与 `limiterChoice` 重复限幅。
4. **缺口 D：动效页 `audio.gainDb` 贝塞尔曲线未接入节目音频**
   - 动效切片（`83500b8d`）将 `audio.gainDb` 排除在视觉 `isIdentity` 之外（`packages/studio_motion_fx/lib/src/clip_motion_mask.dart:309, 333`），`professional_workbench_controller.dart:2243-2244` 文案仍写「本页曲线仅参数，未进入节目音频」。
   - 历史工程中已落盘的 `audio.gainDb` 曲线桶同样可能存在 `schema.id == 'opacity'` 错配，须复用 `parseClipMotionCurveBucket` 的内存修复语义，并把损坏曲线统一映射为 `StudioException('CLIP_MOTION_CURVE_INVALID')`。
5. **缺口 E：监视器重准备指纹与导出克隆未覆盖新增音频状态**
   - `program_compositor_monitor.dart:159-181` 的 `programAudioPrepareFingerprint` 只包含 `clipGains`、`mutedClipIds`、`trackMuted`、`trackSolo`、`trackGains`，未包含 `data['mixer']`、`data['ducking']`、两遍 LUFS 配置、总线拓扑/参数与 `audio.gainDb` 曲线，导致播放中调节参数不会触发重准备。
   - `professional_workbench_controller.dart:1185-1237` 与 `packages/studio_document/lib/export_timeline_clone.dart` 未钉入混音器/两遍 LUFS/音频增益曲线配置，排队导出在用户后续拖动推子后可能读到新状态。

---

## 二、方案设计

### 2.1 纯 Dart 规范与解析（无 `dart:io`，跨端共享）

1. **在 `packages/studio_audio_dsp` 新增 `lib/src/program_audio_mixer_spec.dart`（并从 `studio_audio_dsp.dart` 导出）**：
   - `ProgramAudioTrackStripSpec`：描述单条音频轨的混音条配置：
     - `faderDb`（`[-60, 12]` dB，缺省取轨道 `track.gainDb`，再校验处于 `[-96, 12]`）
     - `pan`（`[-1, 1]`，默认 `0.0`）
     - `eqEnabled` 与 3 段参数：`eqLowFreq` `[20, 500]` Hz、`eqLowGain` `[-24, 24]` dB、`eqLowQ` `[0.1, 10]`；`eqMidFreq` `[200, 5000]` Hz、`eqMidGain` `[-24, 24]` dB、`eqMidQ` `[0.1, 10]`；`eqHighFreq` `[2000, 16000]` Hz、`eqHighGain` `[-24, 24]` dB、`eqHighQ` `[0.1, 10]`
     - `compressorEnabled` 与参数：`compThreshold` `[-60, 0]` dB、`compRatio` `[1, 20]`、`compAttack` `[0.1, 200]` ms、`compRelease` `[1, 1000]` ms
     - `gateEnabled` 与参数：`gateThreshold` `[-80, 0]` dB
     - `isIdentity`：当 `faderDb == 0`、`pan == 0` 且 `eqEnabled`/`compressorEnabled`/`gateEnabled` 均为 `false` 时为 `true`。
   - `ProgramAudioTwoPassLufsSpec`：`enabled`（默认 `false`）、`targetLufs`（有限数，`[-36, -5]` LUFS，默认 `-14.0`）、`ceilingDbTp`（有限数，`[-6, 0]` dBTP，默认 `-1.0`）。
   - `ProgramAudioMixerSpec`：包含 `tracksById`（`Map<String, ProgramAudioTrackStripSpec>`）、`duckingEnabled`（默认 `false`）、`twoPassLufs`（`ProgramAudioTwoPassLufsSpec`）。提供：
     - `fromJson` / `toJson` / `canonicalFingerprint()`（供监视器指纹与导出克隆钉死共用）。
     - 参数非法（非有限数、类型错、越界）抛 `StudioException('AUDIO_PARAMETER_RANGE')`（`studio_audio_dsp` 已依赖 `studio_contracts`）。
     - `hasTrackDspOrDucking`：任一轨条非恒等或 `duckingEnabled == true`。
   - `applyProgramTwoPassLufsAfterBusMix`（纯 Dart 辅助函数，与 `applyProgramLimiterAfterBusMix` 并列）：输入交错立体声 48 kHz `Float32List` 与 `ProgramAudioTwoPassLufsSpec`，执行：
     - Pass 1：经 `LoudnessMeter().analyze(buffer)` 测 `integratedLufs`；若为 `null` 或非有限数（纯静音或极短不可测），不施加增益，返回 `appliedTwoPassLufs: false`、`isSilence: true`、原 PCM 与原峰值。
     - Pass 2：计算 `gainDb = targetLufs - measuredLufs`（钳位在 `[-48, 48]` dB 防止极端近静音爆表），施加线性增益后送入 `TruePeakLimiterNode(ceilingDbTp: spec.ceilingDbTp)`（对齐输入帧数，与 `applyProgramLimiterAfterBusMix` 一致），再测输出 `integratedLufs` 与 `truePeakDbTp`，返回新 PCM 与完整读数。
2. **在 `packages/studio_motion_fx/lib/src/clip_motion_mask.dart` 新增 `audio.gainDb` 曲线提取与解析**：
   - 保持 `studio_motion_fx` 零依赖，保持视觉 `ClipMotionMaskSpec.isIdentity` 继续忽略 `audio.gainDb`。
   - 新增 `parseClipAudioGainCurve(Object? rawConfig)` 与 `extractClipAudioGainCurvesByClipId(Object? rawClips, {Set<String>? clipIds})`：
     - 分桶格式读取 `config['curve']['audio.gainDb']`，旧版单轨格式仅在 `property == 'audio.gainDb'` 时读取。
     - 复用 `parseClipMotionCurveBucket(..., expectedProperty: 'audio.gainDb')`：保留 R2/R3 对已落盘 `schema.id == 'opacity'` 错配桶的内存修复（不改写工程文件）；损坏 JSON、空关键帧、时间不递增、数值越界或分桶内 `property != 'audio.gainDb'` 仍抛 `ClipMotionMaskException(clipMotionCurveInvalidCode, ...)`。
     - 全部关键帧均为 `0.0` dB（`|v| <= 1e-9`）时视为恒等（`null`），不改变既有节目音频行为。
   - 在 `packages/studio_media/pubspec.yaml` 增加对 `studio_motion_fx` 的 workspace 路径依赖（`studio_motion_fx` 无任何依赖且纯 Dart），使 `audio_pipeline.dart` 直接调用 `KeyframeTrack.evaluate(localTimeSec)`，不复制贝塞尔求值数学。

### 2.2 增益与 `audio.gainDb` 曲线求值规则（严格沿用既有增益规则）

对每条可听音频轨上的每个可听音频片段，按以下无歧义层次求值：

1. **片段基础增益（严格保持既有规则，不破坏任何既有测试）**：
   - 该片段没有文档 `gain` 效果，或文档 `gain` 效果的 `keyframes` 为空：基础增益 = 会话/钉死片段静态增益 `clip.gainDb`（经 `patchProductShellClipStaticGains` 写入准备副本的 `parameters.gainDb`）。
   - 该片段文档 `gain` 效果的 `keyframes` 非空：基础增益 = 该片段自己的文档增益关键帧（`linear` 或 `hold`），**不并入**会话片段 `clip.gainDb`。
2. **片段 `audio.gainDb` 贝塞尔曲线（本切片新增）**：
   - 未配置或恒为 `0.0` dB 时贡献 `0.0` dB。
   - 非恒等时，按片段本地时间 `localTimeSec = (timelineSample - destStart) / 48000.0` 经 `KeyframeTrack.evaluate(localTimeSec)` 求值得到 `curveGainDb(t)`，与上述片段基础增益在 dB 域相加，并钳位到 `[-96.0, 12.0]` dB 后转为线性振幅 `10^(db / 20)`。
   - 动效页与混音页状态文案同步更新为：「文档增益关键帧与本页 `audio.gainDb` 曲线均已接入节目监视器与桌面导出（本页曲线默认 0 dB，作为增量叠加于片段基础增益）」。
3. **轨级推子与声像（单一来源，不重复叠加）**：
   - 当提供 `programAudioMixerConfig` 时，轨级推子统一取 `data['mixer'][trackId]['gain']`（缺省回落至会话/钉死轨道 `track.gainDb`），轨级声像取 `data['mixer'][trackId]['pan']`（默认 `0.0`），在轨级通道条上施加**一次**。
   - 监视器与桌面导出在准备副本上改为只向 `patchProductShellClipStaticGains` 传入片段自身的 `clipStaticGains`（不再通过 `combinedClipAndTrackStaticDbByClipId` 把 `track.gainDb` 塞进片段 `staticDb`），避免轨级推子被叠加两次，同时修复「带文档增益关键帧的片段丢失轨道 `gainDb`」的旧偏差。
   - 当未提供 `programAudioMixerConfig` 时（例如 Foundation 直接调用 `prepareAudioAsync` 的既有调用方），`audio_pipeline.dart` 走原快路径，行为与 `83500b8d` 逐样本一致。
4. **独奏与静音规则**：
   - 轨道级继续严格沿用 `collectProgramAudioContributions`（`program_audio_contributions.dart:50-55`）：静音优先；任一轨独奏时只有独奏且未静音的轨贡献音频。
   - 总线级继续严格沿用 `mix48k`（`audio_bus.dart:417-445`）：静音总线截断其下游与输入；任一总线独奏时仅通往主总线路径上含独奏总线的分支进入主总线。

### 2.3 `packages/studio_media/lib/audio_pipeline.dart` 执行顺序与有状态分块 DSP

为保证监视器预览与桌面导出逐样本一致、且不因分块边界引入爆音（clicks）或爆内存：

1. **保持 `ProductShellProgramAudioEvaluator.prepareProgramAudio` 签名不变**：
   - 新增与 `patchProductShellClipProgramAudioMutes` 同风格的准备副本辅助函数（在 `packages/studio_document/lib/product_shell_program_audio.dart`）：
     - `patchProductShellProgramAudioMixerConfig(project, mixerConfig: ...)`（写入准备副本专用键 `'_programAudioMixerConfig'`，不落盘，不经 `ProjectDocument.fromJson` 往返）。
     - `patchProductShellClipAudioGainCurves(project, audioGainCurvesByClipId: ...)`（写入准备副本专用键 `'_clipAudioGainCurvesByClipId'`）。
   - 16 处既有 `implements ProductShellProgramAudioEvaluator` 测试替身无需改动，零破坏性。
2. **`NativeProductShellProgramAudioEvaluator.prepareProgramAudio` 透传**：
   - 每个 segment 额外携带 `'trackId': track['id']` 及（若有）`'audioGainCurve': clipAudioGainCurvesByClipId[clipId]`；若曲线非法，捕获 `ClipMotionMaskException` 并改抛 `StudioException(error.code)`（`CLIP_MOTION_CURVE_INVALID`）。
   - 将 `projectDocument['_programAudioMixerConfig']` 作为 `'mixerConfig'` 传入 `media.prepareAudioAsync(...)`。
3. **`_prepareAudio`（`packages/studio_media/lib/audio_pipeline.dart`）完整执行流水线**：
   - 解码与变速重采样（`speedCurvePoints` / `timeMap` / `rate`）保持不变。
   - **快路径**：若 `mixerConfig` 为空（或 `!spec.hasTrackDspOrDucking`）且无任何 segment 含 `audioGainCurve`，仍直接调用 `mixOverlappingAudioSegmentsToSink`。
   - **混音器通道条 + 总线流式路径**（每块 1024 帧，全时长复用同一组有状态 DSP 实例）：
     1. 按 `trackOrder`（序列轨道顺序）为每条参与混音的音频轨创建一次持久有状态处理器：`ThreeBandParametricEq`（若 `eqEnabled`）、`DynamicsCompressor`（若 `compressorEnabled`）、`NoiseGate`（若 `gateEnabled`），其内部滤波器状态（`_channelBank`）与包络状态跨 1024 帧块连续保持，不重置。
     2. 若 `duckingEnabled == true` 且参与混音的音频轨数 `>= 2`，为第一条可听音频轨（背景床）与第二条可听音频轨（侧链人声）创建一次持久有状态 `AutoDuckingProcessor(sampleRate: 48000)`，跨块连续保持包络与 hold 计数。
     3. 对每个 1024 帧块：
        - 逐轨叠加落入该块的全部片段采样（每采样按 §2.2 施加片段基础增益 + `audio.gainDb` 贝塞尔曲线，钳位 `[-96, 12]` dB）。
        - 对该轨块施加轨级 `faderDb` 与 `stereoBalance(pan)`。
        - 依次通过该轨持久实例：**EQ → Compressor → Gate**。
        - 若 `duckingEnabled && activeTracks.length >= 2`，用第二轨处理后块作侧链，经持久 `AutoDuckingProcessor` 处理第一轨块。
        - 将每条可听轨处理后的立体声块封装为 `PcmInput(busId: trackBusId, samples: trackBlock, channels: 2, gainDb: 0, pan: 0)`，交给 `mix48k(graph, trackInputs, timelineStart: Q.of(blockStart, 48000))`。
        - `mix48k` 按 `AudioBusGraph` 拓扑顺序（子总线 → 上级总线 → 主总线）施加各级总线 `gainDb`/`pan`/`muted`/`solo`，写出主总线块到 `mix.f32`。
   - **后置阶段（单一限幅，不重复限幅）**：
     - 若 `spec.twoPassLufs.enabled == true`：调用 `applyProgramTwoPassLufsAfterBusMix` 读写 `mix.f32`（内置 `TruePeakLimiterNode`），返回 `appliedTwoPassLufs`、`measuredLufs`、`appliedLufsGainDb`、`outputLufs`、`truePeakDbTp`、`appliedLimiter`；**不再**额外执行 `applyProgramLimiterAfterBusMix`。
     - 否则若 `limiterChoice.enabled == true`：执行既有 `applyProgramLimiterAfterBusMix`。
     - 否则：不执行后置限幅（`appliedLimiter: false`、`defaultExportUsesLimiter: false`）。
   - 在 `ProductShellProgramAudioEvaluation` 新增可选只读元数据字段（默认 `false`/`null`）：`appliedTwoPassLufs`、`measuredLufs`、`appliedLufsGainDb`、`outputLufs`、`truePeakDbTp`，便于混音页与导出状态展示真实测量结果。

### 2.4 总线路由与 `nleDocument` 持久化接线

1. **修复 `professional_nle_adapter.dart:351` 的 `busId` 覆写缺陷**：
   - 在 `nleDocument` getter 重建 `seq['tracks']` 前，收集既有 `storedTrackBusIds`（按 `track['id']`）与合法总线集合 `validBusIds`（来自 `raw['audioBuses']`）。
   - 对每条音频轨：若 `storedTrackBusIds[t.id]` 存在且位于 `validBusIds`，保留该 `busId`；否则回落至 `seq['masterBusId'] ?? 'bus-master'`。非音频轨仍为 `null`。
2. **工作台总线路由命令（全部经 `doc.SetAudioBusRoutes` 提交，可撤销、原子校验环路）**：
   - 在 `professional_workbench_controller.dart` 新增：
     - `audioBuses` 只读视图（读取 `nleDocument.toJson()['audioBuses']`）与 `trackBusId(String trackId)`。
     - `createAudioSubBus({String? id, String? name, String? outputBusId})`：在不超过 `AudioBusGraph` 64 条上限前提下创建子总线（字段严格匹配 `studio_document.dart:230-240`：`id`/`name`/`inputBusIds: []`/`gainDb: 0`/`pan: 0`/`effectIds: []`/`muted: false`/`solo: false`/`outputBusId`），并同步更新父总线的 `inputBusIds`，通过 `SetAudioBusRoutes` 原子提交。
     - `deleteAudioSubBus(String busId)`：禁止删除 `masterBusId`；将该总线的子总线和路由到该总线的音频轨原子改接到其 `outputBusId ?? masterBusId`，通过 `SetAudioBusRoutes` 提交。
     - `setTrackAudioBus(String trackId, String busId)`：将音频轨路由到指定总线，通过 `SetAudioBusRoutes` 提交。
     - `setAudioBusRouting(String busId, String outputBusId)`：修改子总线上级目标；若产生环路，`AudioBusGraph` 抛出 `AUDIO_ROUTE_CYCLE`，控制器捕获并提示且文档保持不变。
     - `setAudioBusParams(String busId, {double? gainDb, double? pan, bool? muted, bool? solo})`：修改总线推子 `[-96, 12]`、声像 `[-1, 1]`、静音与独奏，通过 `SetAudioBusRoutes` 提交（推子/声像滑块接入既有 `beginSliderGesture`/`endSliderGesture` 合并撤销步）。
3. **混音页总线界面（页内完成，不新增弹窗）**：
   - 在 `professional_workbench_panels.dart` 的 `_mixer` 面板中新增「总线路由」分区：
     - 快捷添加标准子总线按钮（对白 / 音乐 / 音效，或新建子总线），以及每个子总线的删除按钮、上级目标下拉选择器、推子/声像滑块、静音/独奏开关；主总线展示推子/声像/静音/独奏（不可删除、无上级目标）。
     - 每条音频轨通道条新增「路由总线」下拉选择器，直接调用 `setTrackAudioBus`。
   - 两遍 LUFS 控件（`enabled` 开关与 `targetLufs` 选择器）改为持久化写入 `data['mixerTwoPass']`（`{'enabled': bool, 'targetLufs': double, 'ceilingDbTp': -1.0}`），走 `commitProfessional` 可撤销；默认关闭（`enabled: false`），保留手工增益。

### 2.5 监视器指纹、导出克隆钉死与混音页对齐

1. **监视器播放重准备指纹（`program_compositor_monitor.dart:159-181`）**：
   - `programAudioPrepareFingerprint` 增加可选参数 `mixerConfigFingerprint`、`audioBusGraphFingerprint`、`clipAudioGainCurvesFingerprint`（默认 `''`，兼容既有单测），并在 `_syncProgramAudio` 中传入当前 `ProgramAudioMixerSpec.canonicalFingerprint()`、规范化后的 `audioBuses` + 音频轨 `busId` 摘要及 `audio.gainDb` 曲线摘要。
   - 播放中拖动混音器推子/EQ/压缩/门限、切换闪避或两遍 LUFS、变更总线路由或修改 `audio.gainDb` 曲线时，监视器自动按既有 `needsReprepare` 逻辑重准备并从当前播放头续播。
2. **导出克隆钉死（`export_timeline_clone.dart` / `program_compositor_contract.dart` / `professional_workbench_controller.dart`）**：
   - `exportCloneTimelineFromSession`（`:1185-1237`）新增钉死字段：
     - `'programAudioMixerConfig'`：当前 `ProgramAudioMixerSpec.toJson()`（含每条音频轨缺省回落 `track.gainDb` 后的完整推子/声像/动态参数、`ducking`、`twoPassLufs`）。
     - `'clipAudioGainCurvesByClipId'`：经 `extractClipAudioGainCurvesByClipId` 提取的音频增益曲线映射。
     - 总线拓扑与轨道 `busId` 随 `payload['projectDocument']`（`nleDocument`）一并钉入导出克隆。
   - `ExportTimelineClone`、`NormalizedTimelineSnapshot` 及三处快照重建点（`professional_workbench_controller.dart:1388-1404, 1484-1500, 3948-3962`）透传上述两字段；桌面视频含音轨导出（`:3900-3926`）与纯音频导出（`:4027-4053`）优先读取任务钉死的克隆配置，不受排队后实时编辑影响。
3. **混音页 `evaluateTimelineMix()` 与节目音频对齐**：
   - `evaluateTimelineMix()` 改用同一套 `ProgramAudioMixerSpec`、`parseClipAudioGainCurve`、有状态轨级 DSP、`AudioBusGraph`（`mix48k`）与 `applyProgramTwoPassLufsAfterBusMix`，消除混音页与节目音频的两套实现分歧。
   - 更新混音页提示文案：明确区分「试听：单片段通道求值（不进入节目）」与「节目混音配置（推子、声像、动态处理、总线路由、两遍 LUFS 与 `audio.gainDb` 曲线已接入桌面监视器与桌面离线导出；混音页离线求值按钮仍仅做页内分析，不连接设备播放）」。

### 2.6 跨端与 Web 边界

- **Web 端（`apps/studio_web`）**：
  - 新增的 `ProgramAudioMixerSpec` 位于纯 Dart 的 `studio_audio_dsp`，`parseClipAudioGainCurve` 位于纯 Dart 的 `studio_motion_fx`，均不含 `dart:io`，Web 端可安全编辑并持久化混音器参数、总线路由、两遍 LUFS 与 `audio.gainDb` 曲线。
  - Web 宿主无原生 `NativeProductShellProgramAudioEvaluator`（`previewCanPlayProgramAudio == false`），`admitProductShellProgramAudioMux` 与 `audio_only_export` 既有门禁继续诚实拒绝在预览无法播放节目声音时导出节目音频；`apps/studio_web/lib/wasm_program_compositor.dart` 不新增 `dart:io` 导入，且对非恒等 `programAudioMixerConfig` / `clipAudioGainCurvesByClipId` 在若未来携带节目音频复用请求时绝不静默丢弃。
- **移动端（iOS / Android）**：未注入原生 `pcmLoader` / Pulse 播放端口时，沿用既有诚实拒绝文案，不宣称真机验收通过。

---

## 三、文件边界（须获 4/4 审核同意后方可修改）

| 文件路径 | 变更内容 |
| --- | --- |
| `packages/studio_audio_dsp/lib/src/program_audio_mixer_spec.dart`（新增） | `ProgramAudioTrackStripSpec`、`ProgramAudioTwoPassLufsSpec`、`ProgramAudioMixerSpec`、`applyProgramTwoPassLufsAfterBusMix` 与有状态轨级分块处理器 |
| `packages/studio_audio_dsp/lib/studio_audio_dsp.dart` | 导出 `src/program_audio_mixer_spec.dart` |
| `packages/studio_motion_fx/lib/src/clip_motion_mask.dart` | 新增 `parseClipAudioGainCurve`、`extractClipAudioGainCurvesByClipId`（复用内存 schema 修复；不改变视觉 `isIdentity`） |
| `packages/studio_media/pubspec.yaml` | 增加 workspace 路径依赖 `studio_motion_fx` |
| `packages/studio_media/lib/audio_pipeline.dart` | `_prepareAudio` 接入有状态轨级通道条（推子/声像/EQ/压缩/门限）、双路闪避、`audio.gainDb` 贝塞尔曲线、`mix48k` 多总线混合及后置两遍 LUFS（无混音配置时走原快路径） |
| `packages/studio_document/lib/product_shell_program_audio.dart` | 新增 `patchProductShellProgramAudioMixerConfig`、`patchProductShellClipAudioGainCurves` 及 `ProductShellProgramAudioEvaluation` 可选两遍 LUFS 读数字段（不改 `prepareProgramAudio` 抽象方法签名） |
| `packages/studio_document/lib/program_compositor_contract.dart` | `NormalizedTimelineSnapshot` 增加可选 `programAudioMixerConfig` 与 `clipAudioGainCurvesByClipId` |
| `packages/studio_document/lib/export_timeline_clone.dart` | 钉死与透传 `programAudioMixerConfig` 与 `clipAudioGainCurvesByClipId` |
| `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart` | 读取准备副本的混音配置与 `audio.gainDb` 曲线（捕获 `ClipMotionMaskException` 映射为 `StudioException`），向 `prepareAudioAsync` 透传 `trackId`、`audioGainCurve`、`mixerConfig` 并回填两遍 LUFS 读数 |
| `packages/studio_editor_ui/lib/professional_nle_adapter.dart` | 修复第 351 行：保留既有合法音频轨 `busId`，不再硬编码覆盖为 `'bus-master'` |
| `packages/studio_editor_ui/lib/professional_workbench_controller.dart` | 总线路由可撤销命令（经 `SetAudioBusRoutes`）、持久化 `data['mixerTwoPass']`、导出克隆钉死与桌面视频/纯音频导出接线、`evaluateTimelineMix()` 复用共享规范、更新 `audio.gainDb` 文案 |
| `packages/studio_editor_ui/lib/professional_workbench_panels.dart` | 混音页新增总线路由与总线控制条、持久化两遍 LUFS 开关与目标、更新作用域提示文案 |
| `packages/studio_editor_ui/lib/program_compositor_monitor.dart` | 监视器节目音频准备接入 `patchProductShellProgramAudioMixerConfig` 与 `patchProductShellClipAudioGainCurves`（不再把 `track.gainDb` 重复合并进片段 `staticDb`），扩展 `programAudioPrepareFingerprint` |
| 新增定向测试（`packages/studio_audio_dsp/test/`、`packages/studio_media/test/`、`packages/studio_editor_ui/test/`） | 覆盖 §四 T1–T10 |

严禁触碰：`native/`、`timeline.audio.appendAsset`、`packages/studio_document/lib/audio_bus.dart` 的 `effectIds` 拒绝契约、`apps/studio_demo/analysis_options.yaml`。

---

## 四、定向测试计划（编码完成后执行）

- **T1（快路径向后兼容）**：未配置 `mixerConfig` 且无 `audio.gainDb` 曲线时，`_prepareAudio` 走原快路径，输出 PCM 与既有 `mixOverlappingAudioSegmentsToSink` 逐样本一致，既有音频与 S3 测试全量通过。
- **T2（轨级推子/声像与既有增益规则、不重复叠加）**：
  - 无文档 gain 效果或 `keyframes` 为空时，片段使用会话 `clip.gainDb`；叠加轨级推子 `data['mixer'][trackId]['gain']`（缺省 `track.gainDb`）**仅一次**。
  - 文档 `keyframes` 非空时，片段使用文档增益关键帧且**不并入**会话 `clip.gainDb`，但轨级推子仍正确生效一次。
- **T3（有状态轨级动态处理与跨块连续性）**：开启 EQ、压缩、门限后，节目音频 `mix.f32` 输出与混音页离线求值结果在容差内一致；长于多个 1024 帧块的连续正弦波/阶跃信号在块边界处无跳变或重置；旁路（全关）等于未处理。
- **T4（双路自动闪避）**：开启 `ducking` 且存在两条可听音频轨时，人声轨有信号区间内背景轨电平按 `AutoDuckingProcessor` 衰减并跨块平滑恢复；仅有一条可听轨时不崩溃。
- **T5（总线路由拓扑与持久化）**：
  - 创建子总线（如 Dialogue/Music）、将音频轨分配到子总线、调节子总线推子/声像/静音/独奏后，重建 `nleDocument` 不再把 `busId` 覆盖回 `'bus-master'`，撤销/重做可完整还原。
  - `mix48k` 经子总线路由到主总线生效（子总线静音或增益改变直接反映在 `mix.f32`）。
  - 构造总线环路时 `setAudioBusRouting` 原子拒绝（`AUDIO_ROUTE_CYCLE`）且文档不变；禁止删除主总线。
- **T6（两遍 LUFS 共享路径与不重复限幅）**：
  - 默认关闭（`enabled: false`、`defaultExportUsesLimiter: false`）。
  - 开启后，监视器与导出共用的 `_prepareAudio` 输出 `mix.f32` 积分响度逼近 `targetLufs` 且 `truePeakDbTp <= ceilingDbTp`；即使同时勾选 `limiterChoice.enabled = true`，也不会触发第二次重复限幅。
  - 纯静音输入安全回退（`appliedTwoPassLufs: false`），不产生 `NaN`/`Inf`。
- **T7（`audio.gainDb` 贝塞尔曲线与历史错配修复）**：
  - 非恒等 `audio.gainDb` 曲线按片段本地时间逐采样叠加在片段基础增益上并钳位至 `[-96, 12]` dB；全 `0 dB` 曲线为恒等。
  - 已落盘的 `property == 'audio.gainDb'` 但 `schema.id == 'opacity'` 的错配桶在内存中修复并正确求值，不改写工程文件。
  - 损坏的 `audio.gainDb` 曲线映射为 `StudioException('CLIP_MOTION_CURVE_INVALID')`，不泄漏未映射异常。
- **T8（监视器重准备指纹与导出克隆钉死）**：
  - 修改混音器推子/EQ/压缩/门限、两遍 LUFS、总线路由或 `audio.gainDb` 曲线会改变 `programAudioPrepareFingerprint`，触发播放态重准备。
  - 排队导出任务后立即修改实时混音推子或两遍 LUFS 目标，已排队任务仍使用导出启动时钉死的克隆配置。
- **T9（预览与导出一致：同源 `mix.f32`）**：在桌面监视器准备与桌面视频/纯音频导出两种入口使用同一工程（含子总线、轨级动态、两遍 LUFS 与 `audio.gainDb` 曲线），验证送入 `prepareProgramAudio` 的准备副本配置完全一致，产物 PCM 一致。
- **T10（Web 与跨端边界）**：静态检查 `studio_audio_dsp`、`studio_motion_fx` 与 `wasm_program_compositor.dart` 不引入 `dart:io`；无 `pcmLoader` / 无 Pulse 播放端口时保持诚实拒绝文案与门禁。

---

## 五、明确不做与诚实边界

- **不做视频轨自带声音（`embedded audio`）自动并入**：继续沿用当前 `includeEmbeddedAudioInProgramAudio: false` 显式开关与 `AUDIO_SOURCE_MODE_AMBIGUOUS` 互斥口径。
- **不做 `audioBuses[].effectIds` 文档总线插件效果**：`AudioBus.fromJson` 保持对非空 `effectIds` 抛 `AUDIO_EFFECT_NOT_IMPLEMENTED`；本切片总线支持多级拓扑与总线级 `gainDb`/`pan`/`muted`/`solo`。
- **不做音频降噪无后端伪造**：无可用降噪后端前仍显示不可用原因，不宣称已降噪。
- **不做 Web 离线音频导出或 Web 设备播放伪造**：Web 端无本地 PCM 解码器与 Pulse 服务，仍按既有门禁诚实拒绝导出预览不可播的节目声音。
- **不改 `native/` 原生 C++ 代码**，不新增弹窗（总线与两遍 LUFS 控件全部在混音页内完成）。
- **不改 `timeline.audio.appendAsset`**（继续保持不接线）。
- **不宣称整体 PEC 完成（`previewExportConsistent` 保持 `false`）**，不宣称 V-024/I-060 响度资格、设备听感或六端真机验收通过，不启动已暂停的组 A 第 5 步全量测试和组 B 第 4 项六端全量可视化交互测试。
- **审核硬性门禁**：本规划为啾啾起草，必须经**字幕导出、音频、跨端、美术设计 4/4 审核同意**后方可编码。本 R1 仅起草规划，未改动任何产品代码，未提交，未推送。
