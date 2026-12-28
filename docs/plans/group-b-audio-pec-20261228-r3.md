# 组 B 规划（R3）：音频混音器离线混音、动态处理、两遍 LUFS、总线路由与 `audio.gainDb` 曲线接入节目音频（预览与导出一致 PEC）

- **状态**：R3 修订稿（对 R2 的修订）。R2 位于远端 `feat/studio-foundation-20261125` 提交 `bb21ba6d72912e014a496ed0e9e0d10ef8c8a547`（`docs/plans/group-b-audio-pec-20261228-r2.md`，252 行，sha256 `cce9009d0b31feadfa98de66e1a81cc6ca023bb774f3a636a39f48654ff1de64`）。R2 复审结果：**美术设计、跨端、音频**同意，**字幕导出**不同意，因此 R2 未获 4/4 同意。本 R3 仅修订规划文档，未修改任何产品代码，**尚未提交、尚未推送**；须由**字幕导出、音频、跨端、美术设计四方对本 R3 重新独立审核并达成 4/4 同意**后方可编码。R2 上已同意的规则在本 R3 中全部保留，不因三方曾同意而视为本 R3 已通过。
- **负责助手**：啾啾起草并修订，按 `docs/studio/DEVELOPMENT-PROCESS.md`（规划设计 → 审核优化 4/4 → 编码 → 定向测试）执行。不合入 `main`。
- **基线**：远端 `origin/feat/studio-foundation-20261125` 顶端 `bb21ba6d72912e014a496ed0e9e0d10ef8c8a547`（R2 规划提交；产品代码基线仍为 `83500b8d2912c1fe705265f0e925a14160bc9c4b`，其后仅有交接记录 `c8925af0`、R1 规划 `d8d63920` 与 R2 规划 `bb21ba6d`，产品代码无变更）。组 A 第 1–4 步与组 B 第 1–2 项（调色、动效/蒙版）已落地；组 A 第 5 步全量测试与组 B 第 4 项六端全量可视化交互测试继续暂停；`timeline.audio.appendAsset` 保持不接线。
- **双总清单归属**：
  - 主归属：**组 B 第 3 项 · 音频：混音器离线混音、动态处理、两遍 LUFS、总线路由**（承接 `docs/plans/capability-d5-audio-20261228-r4.md` 单列后续的节目声音接线与总线路由，以及 `docs/plans/group-b-step1-pec-motion-mask-20261228-r3.md` §五 留待本切片统筹处理的 `audio.gainDb` 贝塞尔曲线）。
  - 关联项：**组 B 第 1 项 · 时间线预览与导出一致（PEC）**（使桌面监视器 Pulse 预览、桌面视频含音轨导出、纯音频导出与混音页离线求值共用同一套音频 DSP 与总线路由语义，对齐剪映/CapCut 专业音频混音与响度交付能力）。
- **不宣称整体 PEC 或响度资格完成**：本切片完成后 `previewExportConsistent` 仍保持 `false`，`v024Claimed` / `i060Claimed` / `defaultExportUsesLimiter` 仍保持 `false`，不宣称整体 PEC、V-024/I-060 资格或六端真机验收通过。

### R2 → R3 修订摘要（回应字幕导出对 R2 的必须修改与非阻塞意见）

R2 复审：美术设计、跨端、音频同意；字幕导出不同意。R2 已闭合的规则（快路径仅在两遍 LUFS 关闭时可用、损坏 `audio.gainDb` 全入口映射、轨级余弦声像、推子 `[-96, 12]`、片段静音排除）全部保留。

1. **`setAudioBusRouting` 同步维护父子总线互逆链接（回应字幕导出必须修改）**：§2.4 写明改上级时，在同一次 `SetAudioBusRoutes` 提交中把该子总线从旧上级的 `inputBusIds` 移除，并加入新上级的 `inputBusIds`，同时改写其 `outputBusId`。合法改上级不得被 `AUDIO_ROUTE_MISMATCH` 拒绝。环路仍以 `AUDIO_ROUTE_CYCLE` 拒绝且文档不变；按预期编辑后仍残留的互逆不一致仍以 `AUDIO_ROUTE_MISMATCH` 拒绝且文档不变。依据：`AudioBusGraph`（`packages/studio_document/lib/audio_bus.dart:80-87`）在子总线 `outputBusId` 未列入上级 `inputBusIds`、或所列输入的 `outputBusId` 不是该上级时抛 `AUDIO_ROUTE_MISMATCH`；`applyAudioBusRouteGroup`（`:297`）注明互逆链接不会自动修复；`SetAudioBusRoutes` 在写入前校验整张图。
2. **`deleteAudioSubBus` 同步维护互逆链接（回应字幕导出必须修改）**：§2.4 写明禁止删除 `masterBusId`；从原上级的 `inputBusIds` 移除被删总线；把其子总线和路由到它的音频轨改接到其 `outputBusId ?? masterBusId`；每个被改接的子总线写入新上级的 `inputBusIds`，且自身 `outputBusId` 指向该新上级；经 `SetAudioBusRoutes` 原子提交。
3. **T5 覆盖合法改上级与合法删除（回应字幕导出必须修改）**：§四 T5 增加合法修改子总线上级、合法删除子总线的用例，断言结果图合法（不抛 `AUDIO_ROUTE_MISMATCH`），而不只覆盖环路拒绝。
4. **带映射的曲线提取包装不得放入 `studio_document`（回应字幕导出非阻塞意见，按 `bb21ba6d` 实码核对）**：§2.1 与 §三 写明 `packages/studio_document/pubspec.yaml` 不依赖 `studio_motion_fx`，捕获 `ClipMotionMaskException` 的映射包装不得放在 `studio_document`，除非另行加入该依赖；本切片不向 `studio_document` 增加 `studio_motion_fx`。优先放在 `studio_editor_ui` 或 `studio_sdk`。实码核对：`studio_editor_ui/pubspec.yaml` 与 `studio_sdk/pubspec.yaml` 当前都已直接依赖 `studio_motion_fx`（`studio_sdk` 的该直接依赖由动效切片 `83500b8d` 引入）。因此「`studio_sdk` 当前不直接列出 `studio_motion_fx`」这一说法与 `bb21ba6d` 不符；但原则仍成立：Dart 不向依赖方暴露传递依赖，包装必须放在直接依赖 `studio_motion_fx` 的包中，若所选包没有该直接依赖则必须补上。R2 只给 `studio_media` 增加 `studio_motion_fx`，即使 `studio_sdk` 依赖 `studio_media`，也不能据此认为其他包获得了 `studio_motion_fx`。
5. **两遍 LUFS 钳位与混音页现有未钳位计算的差异（回应字幕导出非阻塞意见）**：§2.1 与 §2.5 写明共享函数把 `gainDb = targetLufs - measuredLufs` 钳位在 `[-48, 48]` dB，而混音页 `runMixerTwoPassLufs`（`professional_workbench_controller.dart:3065`）使用未钳位的 `mixerTwoPassTargetLufs - measured`。`evaluateTimelineMix()` / 混音页离线两遍 LUFS 对齐共享函数后，极端近静音的结果可能与当前未钳位的混音页计算不同；共享钳位是预期的节目行为，不移除该钳位。
6. **`createAudioSubBus` 省略 `outputBusId` 时的默认上级（回应字幕导出非阻塞意见）**：§2.4 写明省略 `outputBusId` 时默认接到序列 `masterBusId`，并把新总线加入该主总线的 `inputBusIds`。

### R1 → R2 修订摘要（回应四方全部必须修改与非阻塞意见）

1. **快路径不再跳过两遍 LUFS（回应字幕导出）**：§2.3 将原快路径条件收紧为仅在 `twoPassLufs.enabled == false`（且无非恒等轨条、无闪避、无 `audio.gainDb` 曲线）时允许走 `mixOverlappingAudioSegmentsToSink`；仅修改总线路由而轨条恒等且两遍 LUFS 关闭时仍可走原快路径（因现有片段已带 `busId` 并经 `AudioBusGraph` 混合）。
2. **所有 `audio.gainDb` 解析入口统一映射异常（回应字幕导出、跨端）**：§2.1、§2.3、§2.5 明确 `extractClipAudioGainCurvesByClipId` 在导出克隆钉死、监视器准备与指纹计算、混音页离线求值及 `NativeProductShellProgramAudioEvaluator` 等所有入口均捕获 `ClipMotionMaskException` 并映射为 `StudioException('CLIP_MOTION_CURVE_INVALID')`，T7 覆盖导出启动钉死路径。
3. **轨级声像沿用混音页现有余弦公式（回应美术设计）**：§2.1、§2.2、§2.3、§2.5 明确节目音频轨级声像与对齐后的 `evaluateTimelineMix()` 均保持 `leftGain = pan <= 0 ? 1.0 : cos(pan * π / 2)`、`rightGain = pan >= 0 ? 1.0 : cos(-pan * π / 2)`，不再改为线性的 `stereoBalance(pan)`；总线声像继续沿用 `mix48k` 的 `stereoBalance`。T2/T9 增加 `pan != 0` 跨入口定向断言。
4. **轨级推子合法范围统一为 `[-96, 12]` dB（回应音频）**：§2.1、§2.2 消除 `[-60, 12]` 与 `[-96, 12]` 的矛盾，明确缺省回落的 `track.gainDb` 与已保存推子合法范围均为 `[-96, 12]` dB（混音页滑块仍可仅提供 `-60` 到 `12` dB），仅非有限数或超出 `[-96, 12]` dB 才抛 `AUDIO_PARAMETER_RANGE`。
5. **片段静音纳入共用求值规则（回应音频）**：§2.2、§2.5 明确监视器、桌面视频含音轨导出、纯音频导出与混音页 `evaluateTimelineMix()` 全部排除 `muted == true` 的片段；导出继续使用任务钉死的克隆 `clips[].muted`；T9 覆盖片段静音。
6. **非阻塞项同步修正**：状态与文末改为 R2 修订口径；闪避首/次轨仅计实际写入采样的可听音频轨；补全 EQ/压缩/门限缺省值；测试替身数量实核修正为 15 处；实现时同步更新动效页顶部横幅 `d3-motion-curve-banner`。

---

## 一、现状与缺口（基于 `83500b8d` / `d8d63920` 实码核对）

### 1.1 已落地能力（本切片复用，不重复造轮子）

- **混音页内 D5-r4 已实现**（但仅停留在混音页内部）：
  - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2746-2984` 的 `evaluateTimelineMix()` 已实现按时间线对齐的混音页离线混音，包含轨级推子/声像、参数化 3 段 EQ（`ThreeBandParametricEq`）、压缩（`DynamicsCompressor`）、门限（`NoiseGate`）、双路自动闪避（`AutoDuckingProcessor`）及文档增益关键帧求值，但结果只写入 `timelineMixBuffer` / `timelineMixNote`，明确未进入节目预览与导出；且当前未跳过已静音片段（`clip.muted == true`）。
  - `packages/studio_editor_ui/lib/professional_workbench_controller.dart:3043-3087` 的 `runMixerTwoPassLufs()` 已在混音页内实现针对 `timelineMixBuffer` 的两遍 LUFS 测量与限幅，但明确标注「尚未接入节目声音导出路径」。
- **文档与底层音频基础设施已存在**：
  - 实际节目音频执行管线在 `packages/studio_media/lib/audio_pipeline.dart:8-213`（注：`packages/studio_document/lib/audio_pipeline.dart` 不存在），由播放与导出共用 `mixOverlappingAudioSegmentsToSink`（`packages/studio_document/lib/audio_mix_recipe.dart:371-449`）与可选后置限幅 `applyProgramLimiterAfterBusMix`（`packages/studio_media/lib/audio_pipeline.dart:167-194`）。
  - `packages/studio_document/lib/audio_bus.dart:27-146, 390-459` 已有 `AudioBus`、`AudioBusGraph`（最多 64 条总线、环路检测、拓扑排序、`gainDb`/`pan`/`muted`/`solo`）与 `mix48k`；`packages/studio_document/lib/audio_routes.dart:6-75` 已有原子命令 `SetAudioBusRoutes`。
  - `packages/studio_audio_dsp` 已有纯 Dart、无 `dart:io` 的 `ThreeBandParametricEq`、`DynamicsCompressor`、`NoiseGate`、`AutoDuckingProcessor`、`LoudnessMeter`、`TruePeakLimiterNode`、`LoudnessNormalizer`；`packages/studio_media/pubspec.yaml` 已依赖 `studio_document` 与 `studio_audio_dsp`；`packages/studio_motion_fx` 无任何依赖且纯 Dart。
  - `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart:48-252` 的 `NativeProductShellProgramAudioEvaluator.prepareProgramAudio` 是监视器与桌面导出的统一入口；全仓 `implements ProductShellProgramAudioEvaluator` 共 16 处（1 处产品实现，**15 处**测试替身类）。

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
   - 动效切片（`83500b8d`）将 `audio.gainDb` 排除在视觉 `isIdentity` 之外（`packages/studio_motion_fx/lib/src/clip_motion_mask.dart:309, 333`），`professional_workbench_controller.dart:2243-2244` 文案及动效页顶部横幅 `d3-motion-curve-banner`（`professional_workbench_panels.dart:632-635`）仍写 `audio.gainDb` 未进入节目音频。
   - 历史工程中已落盘的 `audio.gainDb` 曲线桶同样可能存在 `schema.id == 'opacity'` 错配，须复用 `parseClipMotionCurveBucket` 的内存修复语义，并把损坏曲线在所有解析入口统一映射为 `StudioException('CLIP_MOTION_CURVE_INVALID')`。
5. **缺口 E：监视器重准备指纹与导出克隆未覆盖新增音频状态**
   - `program_compositor_monitor.dart:159-181` 的 `programAudioPrepareFingerprint` 只包含 `clipGains`、`mutedClipIds`、`trackMuted`、`trackSolo`、`trackGains`，未包含 `data['mixer']`、`data['ducking']`、两遍 LUFS 配置、总线拓扑/参数与 `audio.gainDb` 曲线，导致播放中调节参数不会触发重准备。
   - `professional_workbench_controller.dart:1185-1237` 与 `packages/studio_document/lib/export_timeline_clone.dart` 未钉入混音器/两遍 LUFS/音频增益曲线配置，排队导出在用户后续拖动推子后可能读到新状态。

---

## 二、方案设计

### 2.1 纯 Dart 规范与解析（无 `dart:io`，跨端共享）

1. **在 `packages/studio_audio_dsp` 新增 `lib/src/program_audio_mixer_spec.dart`（并从 `studio_audio_dsp.dart` 导出）**：
   - `ProgramAudioTrackStripSpec`：描述单条音频轨的混音条配置：
     - `faderDb`：缺省取轨道 `track.gainDb`（未配置时 `0.0`），已保存推子与缺省回落的 `track.gainDb` 合法范围统一为 **`[-96, 12]` dB**（与 `patchProductShellClipStaticGains`、`gainAmplitude` 一致）；混音页推子滑块仍可仅提供 `-60` 到 `12` dB 区间。仅当值非有限数或超出 `[-96, 12]` dB 时抛 `StudioException('AUDIO_PARAMETER_RANGE')`，不得让已有 `track.gainDb` 落在 `[-96, -60)` 的工程在接入节目音频后失败。
     - `pan`：`[-1, 1]`，默认 `0.0`。轨级声像沿用混音页现有余弦声像公式（见 §2.2、§2.3），不改用线性 `stereoBalance(pan)`。
     - `eqEnabled`（默认 `false`）与 3 段参数（缺省严格沿用混音页现有缺省值 `professional_workbench_controller.dart:2892-2913`）：
       - 低频：`eqLowFreq` `[20, 500]` Hz（默认 `100.0`）、`eqLowGain` `[-24, 24]` dB（默认 `0.0`）、`eqLowQ` `[0.1, 10]`（默认 `0.707`）；
       - 中频：`eqMidFreq` `[200, 5000]` Hz（默认 `1000.0`）、`eqMidGain` `[-24, 24]` dB（默认 `0.0`）、`eqMidQ` `[0.1, 10]`（默认 `1.0`）；
       - 高频：`eqHighFreq` `[2000, 16000]` Hz（默认 `8000.0`）、`eqHighGain` `[-24, 24]` dB（默认 `0.0`）、`eqHighQ` `[0.1, 10]`（默认 `0.707`）。
     - `compressorEnabled`（默认 `false`）与参数（缺省沿用 `professional_workbench_controller.dart:2915-2921`）：`compThreshold` `[-60, 0]` dB（默认 `-20.0`）、`compRatio` `[1, 20]`（默认 `4.0`）、`compAttack` `[0.1, 200]` ms（默认 `10.0`）、`compRelease` `[1, 1000]` ms（默认 `100.0`）。
     - `gateEnabled`（默认 `false`）与参数（缺省沿用 `professional_workbench_controller.dart:2923-2928`）：`gateThreshold` `[-80, 0]` dB（默认 `-50.0`）。
     - `isIdentity`：当 `faderDb == 0`、`pan == 0` 且 `eqEnabled`/`compressorEnabled`/`gateEnabled` 均为 `false` 时为 `true`。
   - `ProgramAudioTwoPassLufsSpec`：`enabled`（默认 `false`）、`targetLufs`（有限数，`[-36, -5]` LUFS，默认 `-14.0`）、`ceilingDbTp`（有限数，`[-6, 0]` dBTP，默认 `-1.0`）。
   - `ProgramAudioMixerSpec`：包含 `tracksById`（`Map<String, ProgramAudioTrackStripSpec>`）、`duckingEnabled`（默认 `false`）、`twoPassLufs`（`ProgramAudioTwoPassLufsSpec`）。提供：
     - `fromJson` / `toJson` / `canonicalFingerprint()`（供监视器指纹与导出克隆钉死共用）。
     - 参数非法（非有限数、类型错、越界）抛 `StudioException('AUDIO_PARAMETER_RANGE')`（`studio_audio_dsp` 已依赖 `studio_contracts`）。
     - `hasTrackDspOrDucking`：任一轨条非恒等或 `duckingEnabled == true`。
   - `applyProgramTwoPassLufsAfterBusMix`（纯 Dart 辅助函数，与 `applyProgramLimiterAfterBusMix` 并列）：输入交错立体声 48 kHz `Float32List` 与 `ProgramAudioTwoPassLufsSpec`，执行：
     - Pass 1：经 `LoudnessMeter().analyze(buffer)` 测 `integratedLufs`；若为 `null` 或非有限数（纯静音或极短不可测），不施加增益，返回 `appliedTwoPassLufs: false`、`isSilence: true`、原 PCM 与原峰值。
     - Pass 2：计算 `gainDb = targetLufs - measuredLufs`（钳位在 `[-48, 48]` dB 防止极端近静音爆表），施加线性增益后送入 `TruePeakLimiterNode(ceilingDbTp: spec.ceilingDbTp)`（对齐输入帧数，与 `applyProgramLimiterAfterBusMix` 一致），再测输出 `integratedLufs` 与 `truePeakDbTp`，返回新 PCM 与完整读数。
     - **与混音页现有两遍 LUFS 的差异（R3 注明）**：该 `[-48, 48]` dB 钳位与混音页 `runMixerTwoPassLufs` 不同。后者在 `professional_workbench_controller.dart:3065` 使用未钳位的 `gainDb = mixerTwoPassTargetLufs - measured`。`evaluateTimelineMix()` 与混音页离线两遍 LUFS 对齐到本共享函数后，极端近静音输入的离线结果可能与当前未钳位的混音页计算不同。共享钳位是预期的节目行为，予以保留，不移除。
2. **在 `packages/studio_motion_fx/lib/src/clip_motion_mask.dart` 新增 `audio.gainDb` 曲线提取与解析**：
   - 保持 `studio_motion_fx` 零依赖，保持视觉 `ClipMotionMaskSpec.isIdentity` 继续忽略 `audio.gainDb`。
   - 新增 `parseClipAudioGainCurve(Object? rawConfig)` 与 `extractClipAudioGainCurvesByClipId(Object? rawClips, {Set<String>? clipIds})`：
     - 分桶格式读取 `config['curve']['audio.gainDb']`，旧版单轨格式仅在 `property == 'audio.gainDb'` 时读取。
     - 复用 `parseClipMotionCurveBucket(..., expectedProperty: 'audio.gainDb')`：保留 R2/R3 对已落盘 `schema.id == 'opacity'` 错配桶的内存修复（不改写工程文件）；损坏 JSON、空关键帧、时间不递增、数值越界或分桶内 `property != 'audio.gainDb'` 仍抛 `ClipMotionMaskException(clipMotionCurveInvalidCode, ...)`。
     - 全部关键帧均为 `0.0` dB（`|v| <= 1e-9`）时视为恒等（`null`），不改变既有节目音频行为。
   - **所有解析与提取入口的统一异常映射**：由于 `extractClipAudioGainCurvesByClipId` 为判定全 `0 dB` 恒等必须调用 `parseClipAudioGainCurve`，损坏曲线会在进入 `prepareProgramAudio` 之前抛出 `ClipMotionMaskException`。因此**所有**解析/提取入口——包括 `exportCloneTimelineFromSession` 导出克隆钉死、监视器准备与 `programAudioPrepareFingerprint` 指纹提取、混音页 `evaluateTimelineMix()`、`NativeProductShellProgramAudioEvaluator.prepareProgramAudio` 以及任何在 `prepareProgramAudio` 之前调用提取的位置——都必须捕获 `ClipMotionMaskException` 并统一改抛 `StudioException('CLIP_MOTION_CURVE_INVALID')`，绝不向调用方泄漏未映射的 `ClipMotionMaskException`。
     - **映射包装的放置位置（R3 修正）**：捕获 `ClipMotionMaskException` 的共用包装辅助函数必须能直接引用 `studio_motion_fx`。`packages/studio_document/pubspec.yaml` 不依赖 `studio_motion_fx`，因此该包装**不得**放在 `studio_document`（包括 `product_shell_program_audio.dart`），除非另行给 `studio_document` 增加该依赖；本切片不向 `studio_document` 增加 `studio_motion_fx`。优先把包装放在 `studio_editor_ui` 或 `studio_sdk`：二者的 `pubspec.yaml` 在 `bb21ba6d` 均已直接依赖 `studio_motion_fx`。若实现时改选其他包，该包必须直接依赖 `studio_motion_fx`，没有则补上直接依赖；Dart 不暴露传递依赖，R2 给 `studio_media` 增加的 `studio_motion_fx` 依赖不会让依赖 `studio_media` 的包自动获得 `studio_motion_fx`。`studio_document` 只保存已经提取并完成映射后的曲线数据（准备副本专用键与导出克隆钉死字段），自身不解析曲线、不引用 `ClipMotionMaskException`。
   - 在 `packages/studio_media/pubspec.yaml` 增加对 `studio_motion_fx` 的 workspace 路径依赖（`studio_motion_fx` 无任何依赖且纯 Dart），使 `audio_pipeline.dart` 直接调用 `KeyframeTrack.evaluate(localTimeSec)`，不复制贝塞尔求值数学。

### 2.2 增益、声像、静音与 `audio.gainDb` 曲线求值规则（严格沿用既有规则）

对每条可听音频轨上的每个可听音频片段，按以下无歧义层次求值：

1. **片段基础增益（严格保持既有规则，不破坏任何既有测试）**：
   - 该片段没有文档 `gain` 效果，或文档 `gain` 效果的 `keyframes` 为空：基础增益 = 会话/钉死片段静态增益 `clip.gainDb`（经 `patchProductShellClipStaticGains` 写入准备副本的 `parameters.gainDb`）。
   - 该片段文档 `gain` 效果的 `keyframes` 非空：基础增益 = 该片段自己的文档增益关键帧（`linear` 或 `hold`），**不并入**会话片段 `clip.gainDb`。
2. **片段 `audio.gainDb` 贝塞尔曲线（本切片新增）**：
   - 未配置或恒为 `0.0` dB 时贡献 `0.0` dB。
   - 非恒等时，按片段本地时间 `localTimeSec = (timelineSample - destStart) / 48000.0` 经 `KeyframeTrack.evaluate(localTimeSec)` 求值得到 `curveGainDb(t)`，与上述片段基础增益在 dB 域相加，并钳位到 `[-96.0, 12.0]` dB 后转为线性振幅 `10^(db / 20)`。
   - 动效页 `motionPropertyStatus`（`professional_workbench_controller.dart:2243-2244`）、动效页顶部横幅 `d3-motion-curve-banner`（`professional_workbench_panels.dart:632-635`，将 `audio.gainDb 曲线` 移出未接入列表）与混音页状态文案同步更新为：「文档增益关键帧与本页 `audio.gainDb` 曲线均已接入节目监视器与桌面导出（本页曲线默认 0 dB，作为增量叠加于片段基础增益）」。
3. **轨级推子与声像（单一来源，不重复叠加；声像沿用混音页现有余弦公式）**：
   - 当提供 `programAudioMixerConfig` 时，轨级推子统一取 `data['mixer'][trackId]['gain']`（缺省回落至会话/钉死轨道 `track.gainDb`，合法范围 `[-96, 12]` dB），轨级声像取 `data['mixer'][trackId]['pan']`（默认 `0.0`，范围 `[-1, 1]`），在轨级通道条上施加**一次**。
   - 轨级声像严格沿用混音页现有公式（`professional_workbench_controller.dart:2876-2877`）：`leftGain = pan <= 0 ? 1.0 : cos(pan * π / 2)`、`rightGain = pan >= 0 ? 1.0 : cos(-pan * π / 2)`（如 `pan = 0.5` 时左声道约 `0.707`），不使用线性的 `stereoBalance(pan)`；对齐后的 `evaluateTimelineMix()` 同样保持该公式。总线级声像继续使用 `mix48k` 既有的 `stereoBalance(pan)`（`packages/studio_document/lib/audio_bus.dart:22-24`）。
   - 监视器与桌面导出在准备副本上改为只向 `patchProductShellClipStaticGains` 传入片段自身的 `clipStaticGains`（不再通过 `combinedClipAndTrackStaticDbByClipId` 把 `track.gainDb` 塞进片段 `staticDb`），避免轨级推子被叠加两次，同时修复「带文档增益关键帧的片段丢失轨道 `gainDb`」的旧偏差。
   - 当未提供 `programAudioMixerConfig` 时（例如 Foundation 直接调用 `prepareAudioAsync` 的既有调用方），`audio_pipeline.dart` 走原快路径，行为与 `83500b8d` 逐样本一致。
4. **独奏与静音规则（含片段静音）**：
   - **片段级静音（新增纳入共用规则）**：监视器、桌面视频含音轨导出、纯音频导出与混音页离线求值（`evaluateTimelineMix()`）全部排除已静音片段（`muted == true`）。节目音频继续由 `collectProgramAudioContributions`（`program_audio_contributions.dart:61`）跳过准备副本上 `item['muted'] == true` 的片段；桌面导出继续使用任务启动时钉死的克隆 `clips[].muted`，不读取排队后的实时静音变更；混音页 `evaluateTimelineMix()` 对齐时同样过滤 `clip.muted == true`，不再将静音片段混入离线结果。
   - **轨道级**：继续严格沿用 `collectProgramAudioContributions`（`program_audio_contributions.dart:50-55`）：静音优先；任一轨独奏时只有独奏且未静音的轨贡献音频。
   - **总线级**：继续严格沿用 `mix48k`（`audio_bus.dart:417-445`）：静音总线截断其下游与输入；任一总线独奏时仅通往主总线路径上含独奏总线的分支进入主总线。

### 2.3 `packages/studio_media/lib/audio_pipeline.dart` 执行顺序与有状态分块 DSP

为保证监视器预览与桌面导出逐样本一致、且不因分块边界引入爆音（clicks）或爆内存：

1. **保持 `ProductShellProgramAudioEvaluator.prepareProgramAudio` 签名不变**：
   - 新增与 `patchProductShellClipProgramAudioMutes` 同风格的准备副本辅助函数（在 `packages/studio_document/lib/product_shell_program_audio.dart`）：
     - `patchProductShellProgramAudioMixerConfig(project, mixerConfig: ...)`（写入准备副本专用键 `'_programAudioMixerConfig'`，不落盘，不经 `ProjectDocument.fromJson` 往返）。
     - `patchProductShellClipAudioGainCurves(project, audioGainCurvesByClipId: ...)`（写入准备副本专用键 `'_clipAudioGainCurvesByClipId'`）。
   - **15 处**既有 `implements ProductShellProgramAudioEvaluator` 测试替身类无需改动，零破坏性。
2. **`NativeProductShellProgramAudioEvaluator.prepareProgramAudio` 透传**：
   - 每个 segment 额外携带 `'trackId': track['id']` 及（若有）`'audioGainCurve': clipAudioGainCurvesByClipId[clipId]`；若曲线非法，捕获 `ClipMotionMaskException` 并改抛 `StudioException(error.code)`（`CLIP_MOTION_CURVE_INVALID`）。
   - 将 `projectDocument['_programAudioMixerConfig']` 作为 `'mixerConfig'` 传入 `media.prepareAudioAsync(...)`。
3. **`_prepareAudio`（`packages/studio_media/lib/audio_pipeline.dart`）完整执行流水线**：
   - 解码与变速重采样（`speedCurvePoints` / `timeMap` / `rate`）保持不变。
   - **快路径（含两遍 LUFS 门禁）**：仅当满足以下全部条件时，才直接调用既有 `mixOverlappingAudioSegmentsToSink` 并在后置阶段按原 `limiterChoice` 逻辑处理：
     - `mixerConfig` 为空，**或**（`!spec.hasTrackDspOrDucking` **且** `!spec.twoPassLufs.enabled`）；**且**
     - 没有任何 segment 含非恒等 `audioGainCurve`。
     - 说明：仅修改总线路由/参数而各轨条仍恒等、闪避关闭、两遍 LUFS 关闭、无 `audio.gainDb` 曲线时，仍可走原快路径，因为现有片段已携带 `busId`，`mixOverlappingAudioSegmentsToSink` 已通过 `AudioBusGraph` 完成总线混合。一旦 `spec.twoPassLufs.enabled == true`（即使所有轨条恒等、无闪避、无 `audio.gainDb` 曲线），**不得**走会跳过后置两遍 LUFS 的旧路径；总线混合后必须进入下述后置两遍 LUFS 阶段（且不再走单遍 `limiterChoice`）。
   - **混音器通道条 + 总线流式路径**（每块 1024 帧，全时长复用同一组有状态 DSP 实例；当 `hasTrackDspOrDucking` 为真或存在非恒等 `audioGainCurve` 时执行；若仅 `twoPassLufs.enabled == true` 而轨条恒等、无闪避、无曲线，可复用总线混合结果直接进入后置两遍 LUFS 阶段）：
     1. 按 `trackOrder`（序列轨道顺序）收集**实际存在音频片段贡献（将写入采样）**的可听音频轨列表 `activeTracks`（不把没有采样的可听空轨计入，与现有 `evaluateTimelineMix()` 的 `if (!any) continue` 一致），为其中每条轨创建一次持久有状态处理器：`ThreeBandParametricEq`（若 `eqEnabled`）、`DynamicsCompressor`（若 `compressorEnabled`）、`NoiseGate`（若 `gateEnabled`），其内部滤波器状态（`_channelBank`）与包络状态跨 1024 帧块连续保持，不重置。
     2. 若 `duckingEnabled == true` 且 `activeTracks.length >= 2`，为 `activeTracks[0]`（第一条实际写入采样的可听轨，背景床）与 `activeTracks[1]`（第二条实际写入采样的可听轨，侧链人声）创建一次持久有状态 `AutoDuckingProcessor(sampleRate: 48000)`，跨块连续保持包络与 hold 计数。
     3. 对每个 1024 帧块：
        - 逐轨叠加落入该块的全部片段采样（每采样按 §2.2 施加片段基础增益 + `audio.gainDb` 贝塞尔曲线，钳位 `[-96, 12]` dB）。
        - 对该轨块施加轨级 `faderDb` 与混音页余弦声像（`leftGain = pan <= 0 ? 1.0 : cos(pan * π / 2)`、`rightGain = pan >= 0 ? 1.0 : cos(-pan * π / 2)`）。
        - 依次通过该轨持久实例：**EQ → Compressor → Gate**。
        - 若 `duckingEnabled && activeTracks.length >= 2`，用 `activeTracks[1]` 处理后块作侧链，经持久 `AutoDuckingProcessor` 处理 `activeTracks[0]` 块。
        - 将每条可听轨处理后的立体声块封装为 `PcmInput(busId: trackBusId, samples: trackBlock, channels: 2, gainDb: 0, pan: 0)`，交给 `mix48k(graph, trackInputs, timelineStart: Q.of(blockStart, 48000))`。
        - `mix48k` 按 `AudioBusGraph` 拓扑顺序（子总线 → 上级总线 → 主总线）施加各级总线 `gainDb`/`pan`（总线继续使用 `stereoBalance`）/`muted`/`solo`，写出主总线块到 `mix.f32`。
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
     - `createAudioSubBus({String? id, String? name, String? outputBusId})`：在不超过 `AudioBusGraph` 64 条上限前提下创建子总线（字段严格匹配 `studio_document.dart:230-240`：`id`/`name`/`inputBusIds: []`/`gainDb: 0`/`pan: 0`/`effectIds: []`/`muted: false`/`solo: false`/`outputBusId`），并同步更新父总线的 `inputBusIds`，通过 `SetAudioBusRoutes` 原子提交。省略 `outputBusId` 时，默认接到该序列的 `masterBusId`，并把新总线加入该主总线的 `inputBusIds`，使新总线的 `outputBusId` 与主总线的 `inputBusIds` 互逆。
     - `deleteAudioSubBus(String busId)`：禁止删除 `masterBusId`。从被删总线原上级的 `inputBusIds` 中移除该总线。将其子总线和路由到该总线的音频轨改接到其 `outputBusId ?? masterBusId`：每个被改接的子总线必须写入新上级的 `inputBusIds`，且该子总线自身的 `outputBusId` 必须指向该新上级；被改接的音频轨通过 `SetAudioBusRoutes` 的 `trackBusIds` 写入新目标总线。上述移除、改接与互逆链接更新在同一次 `SetAudioBusRoutes` 中原子提交。删除后的图必须通过 `AudioBusGraph` 校验，不得残留 `AUDIO_ROUTE_MISMATCH`。
     - `setTrackAudioBus(String trackId, String busId)`：将音频轨路由到指定总线，通过 `SetAudioBusRoutes` 提交。
     - `setAudioBusRouting(String busId, String outputBusId)`：修改子总线上级目标。改上级时，在同一次 `SetAudioBusRoutes` 提交中同时完成三件事：把该子总线从旧上级的 `inputBusIds` 移除；把它加入新上级的 `inputBusIds`；把它的 `outputBusId` 改为新上级。`AudioBusGraph`（`packages/studio_document/lib/audio_bus.dart:80-87`）要求子总线 `outputBusId` 与上级 `inputBusIds` 互逆，`applyAudioBusRouteGroup`（`:297`）不会自动修复互逆链接，`SetAudioBusRoutes` 在写入前校验整张图；因此只改 `outputBusId` 会使合法改上级被 `AUDIO_ROUTE_MISMATCH` 拒绝。按上述同步维护后，合法改上级必须成功，不得被 `AUDIO_ROUTE_MISMATCH` 拒绝。若改上级产生环路，仍以 `AUDIO_ROUTE_CYCLE` 拒绝，控制器捕获并提示，文档保持不变。若按预期编辑后图中仍残留互逆不一致，仍以 `AUDIO_ROUTE_MISMATCH` 拒绝，文档保持不变。
     - `setAudioBusParams(String busId, {double? gainDb, double? pan, bool? muted, bool? solo})`：修改总线推子 `[-96, 12]`、声像 `[-1, 1]`、静音与独奏，通过 `SetAudioBusRoutes` 提交（推子/声像滑块接入既有 `beginSliderGesture`/`endSliderGesture` 合并撤销步）。
3. **混音页总线界面（页内完成，不新增弹窗）**：
   - 在 `professional_workbench_panels.dart` 的 `_mixer` 面板中新增「总线路由」分区：
     - 快捷添加标准子总线按钮（对白 / 音乐 / 音效，或新建子总线），以及每个子总线的删除按钮、上级目标下拉选择器、推子/声像滑块、静音/独奏开关；主总线展示推子/声像/静音/独奏（不可删除、无上级目标）。
     - 每条音频轨通道条新增「路由总线」下拉选择器，直接调用 `setTrackAudioBus`。
   - 两遍 LUFS 控件（`enabled` 开关与 `targetLufs` 选择器）改为持久化写入 `data['mixerTwoPass']`（`{'enabled': bool, 'targetLufs': double, 'ceilingDbTp': -1.0}`），走 `commitProfessional` 可撤销；默认关闭（`enabled: false`），保留手工增益。

### 2.5 监视器指纹、导出克隆钉死与混音页对齐

1. **监视器播放重准备指纹（`program_compositor_monitor.dart:159-181`）**：
   - `programAudioPrepareFingerprint` 增加可选参数 `mixerConfigFingerprint`、`audioBusGraphFingerprint`、`clipAudioGainCurvesFingerprint`（默认 `''`，兼容既有单测），并在 `_syncProgramAudio` 中传入当前 `ProgramAudioMixerSpec.canonicalFingerprint()`、规范化后的 `audioBuses` + 音频轨 `busId` 摘要及 `audio.gainDb` 曲线摘要。
   - 在监视器指纹提取与播放准备阶段调用 `extractClipAudioGainCurvesByClipId` 时，必须捕获 `ClipMotionMaskException` 并统一映射为 `StudioException('CLIP_MOTION_CURVE_INVALID')`，不泄漏未映射异常。
   - 播放中拖动混音器推子/EQ/压缩/门限、切换闪避或两遍 LUFS、变更总线路由或修改 `audio.gainDb` 曲线时，监视器自动按既有 `needsReprepare` 逻辑重准备并从当前播放头续播。
2. **导出克隆钉死（`export_timeline_clone.dart` / `program_compositor_contract.dart` / `professional_workbench_controller.dart`）**：
   - `exportCloneTimelineFromSession`（`:1185-1237`）新增钉死字段：
     - `'programAudioMixerConfig'`：当前 `ProgramAudioMixerSpec.toJson()`（含每条音频轨缺省回落 `track.gainDb` 后的完整推子/声像/动态参数、`ducking`、`twoPassLufs`）。
     - `'clipAudioGainCurvesByClipId'`：经 `extractClipAudioGainCurvesByClipId` 提取的音频增益曲线映射；提取时必须捕获 `ClipMotionMaskException` 并映射为 `StudioException('CLIP_MOTION_CURVE_INVALID')`，防止损坏曲线在导出启动钉死阶段以未映射异常离开。
     - 总线拓扑与轨道 `busId` 随 `payload['projectDocument']`（`nleDocument`）一并钉入导出克隆；片段静音继续随克隆 `clips[].muted` 钉死。
   - `ExportTimelineClone`、`NormalizedTimelineSnapshot` 及三处快照重建点（`professional_workbench_controller.dart:1388-1404, 1484-1500, 3948-3962`）透传上述两字段；桌面视频含音轨导出（`:3900-3926`）与纯音频导出（`:4027-4053`）优先读取任务钉死的克隆配置（含 `clips[].muted`），不受排队后实时编辑影响。
3. **混音页 `evaluateTimelineMix()` 与节目音频对齐**：
   - `evaluateTimelineMix()` 改用同一套 `ProgramAudioMixerSpec`、`parseClipAudioGainCurve`（同样映射 `ClipMotionMaskException` → `StudioException('CLIP_MOTION_CURVE_INVALID')`）、**排除已静音片段（`clip.muted == true`）**、保持既有余弦轨级声像公式（`cos(pan * π / 2)` / `cos(-pan * π / 2)`）、有状态轨级 DSP、仅计实际写入采样可听轨的闪避、`AudioBusGraph`（`mix48k`）与 `applyProgramTwoPassLufsAfterBusMix`，消除混音页与节目音频的两套实现分歧。其中两遍 LUFS 对齐 `applyProgramTwoPassLufsAfterBusMix` 后，增益按共享规则钳位在 `[-48, 48]` dB；混音页现有 `runMixerTwoPassLufs`（`professional_workbench_controller.dart:3065`）使用未钳位的 `target - measured`，因此极端近静音的离线结果可能与当前混音页计算不同。共享钳位是预期的节目行为，不移除。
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
| `packages/studio_audio_dsp/lib/src/program_audio_mixer_spec.dart`（新增） | `ProgramAudioTrackStripSpec`（推子 `[-96, 12]` dB、EQ/压缩/门限沿用混音页缺省）、`ProgramAudioTwoPassLufsSpec`、`ProgramAudioMixerSpec`、`applyProgramTwoPassLufsAfterBusMix`、余弦轨级声像与有状态轨级分块处理器 |
| `packages/studio_audio_dsp/lib/studio_audio_dsp.dart` | 导出 `src/program_audio_mixer_spec.dart` |
| `packages/studio_motion_fx/lib/src/clip_motion_mask.dart` | 新增 `parseClipAudioGainCurve`、`extractClipAudioGainCurvesByClipId`（复用内存 schema 修复；不改变视觉 `isIdentity`） |
| `packages/studio_media/pubspec.yaml` | 增加 workspace 路径依赖 `studio_motion_fx` |
| `packages/studio_media/lib/audio_pipeline.dart` | `_prepareAudio` 接入有状态轨级通道条（推子/余弦声像/EQ/压缩/门限）、仅计写入采样可听轨的双路闪避、`audio.gainDb` 贝塞尔曲线、`mix48k` 多总线混合及后置两遍 LUFS（仅在无轨级 DSP/闪避/曲线且两遍 LUFS 关闭时走原快路径） |
| `packages/studio_document/lib/product_shell_program_audio.dart` | 新增 `patchProductShellProgramAudioMixerConfig`、`patchProductShellClipAudioGainCurves` 及 `ProductShellProgramAudioEvaluation` 可选两遍 LUFS 读数字段（不改 `prepareProgramAudio` 抽象方法签名）。**不**在此放置捕获 `ClipMotionMaskException` 的提取包装，也不给 `studio_document` 增加 `studio_motion_fx` 依赖 |
| `packages/studio_document/lib/program_compositor_contract.dart` | `NormalizedTimelineSnapshot` 增加可选 `programAudioMixerConfig` 与 `clipAudioGainCurvesByClipId` |
| `packages/studio_document/lib/export_timeline_clone.dart` | 钉死与透传 `programAudioMixerConfig` 与 `clipAudioGainCurvesByClipId` |
| `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart` | 读取准备副本的混音配置与 `audio.gainDb` 曲线（捕获 `ClipMotionMaskException` 映射为 `StudioException`），向 `prepareAudioAsync` 透传 `trackId`、`audioGainCurve`、`mixerConfig` 并回填两遍 LUFS 读数。`studio_sdk` 已直接依赖 `studio_motion_fx`，可在此或由 `studio_editor_ui` 提供带映射的共用提取包装 |
| `packages/studio_editor_ui`（或 `packages/studio_sdk`）中的共用提取包装 | 捕获 `ClipMotionMaskException` 并映射为 `StudioException('CLIP_MOTION_CURVE_INVALID')` 的 `audio.gainDb` 提取包装，供导出克隆钉死、监视器准备与指纹、混音页离线求值共用。放置包必须直接依赖 `studio_motion_fx`；`studio_editor_ui` 与 `studio_sdk` 当前均已直接依赖。不得放入 `studio_document` |
| `packages/studio_editor_ui/lib/professional_nle_adapter.dart` | 修复第 351 行：保留既有合法音频轨 `busId`，不再硬编码覆盖为 `'bus-master'` |
| `packages/studio_editor_ui/lib/professional_workbench_controller.dart` | 总线路由可撤销命令（经 `SetAudioBusRoutes`；创建、改上级与删除均同步维护父子 `inputBusIds` 与 `outputBusId` 的互逆关系）、持久化 `data['mixerTwoPass']`、导出克隆钉死（含 `ClipMotionMaskException` → `StudioException` 映射）与桌面视频/纯音频导出接线、`evaluateTimelineMix()` 复用共享规范并排除静音片段、更新 `audio.gainDb` 文案 |
| `packages/studio_editor_ui/lib/professional_workbench_panels.dart` | 混音页新增总线路由与总线控制条、持久化两遍 LUFS 开关与目标、更新混音页作用域提示文案，并同步更新动效页顶部横幅 `d3-motion-curve-banner` 移除 `audio.gainDb` 未接入表述 |
| `packages/studio_editor_ui/lib/program_compositor_monitor.dart` | 监视器节目音频准备接入 `patchProductShellProgramAudioMixerConfig` 与 `patchProductShellClipAudioGainCurves`（不再把 `track.gainDb` 重复合并进片段 `staticDb`，提取曲线时映射 `ClipMotionMaskException` → `StudioException`），扩展 `programAudioPrepareFingerprint` |
| 新增定向测试（`packages/studio_audio_dsp/test/`、`packages/studio_media/test/`、`packages/studio_editor_ui/test/`） | 覆盖 §四 T1–T10 |

严禁触碰：`native/`、`timeline.audio.appendAsset`、`packages/studio_document/lib/audio_bus.dart` 的 `effectIds` 拒绝契约、`apps/studio_demo/analysis_options.yaml`。

---

## 四、定向测试计划（编码完成后执行）

- **T1（快路径向后兼容）**：未配置 `mixerConfig`（或轨条恒等、闪避关闭且两遍 LUFS 关闭）且无 `audio.gainDb` 曲线时，`_prepareAudio` 走原快路径，输出 PCM 与既有 `mixOverlappingAudioSegmentsToSink` 逐样本一致（含仅修改子总线路由仍生效），既有音频与 S3 测试全量通过。
- **T2（轨级推子/余弦声像、合法范围与既有增益规则、不重复叠加）**：
  - 无文档 gain 效果或 `keyframes` 为空时，片段使用会话 `clip.gainDb`；叠加轨级推子 `data['mixer'][trackId]['gain']`（缺省 `track.gainDb`）**仅一次**。
  - 文档 `keyframes` 非空时，片段使用文档增益关键帧且**不并入**会话 `clip.gainDb`，但轨级推子仍正确生效一次。
  - 缺省回落 `track.gainDb` 或已保存推子落在 `[-96, -60)` dB（如 `-72 dB`）时合法通过，不抛 `AUDIO_PARAMETER_RANGE`；超出 `[-96, 12]` dB 或非有限数时抛 `AUDIO_PARAMETER_RANGE`。
  - `pan != 0`（如 `pan = 0.5`）定向断言：监视器准备、桌面导出与混音页 `evaluateTimelineMix()` 三端左/右声道均符合混音页余弦公式（左声道约 `0.707`，非 `stereoBalance` 的 `0.5`），且输出一致。
- **T3（有状态轨级动态处理与跨块连续性）**：开启 EQ、压缩、门限（含缺省参数沿用混音页缺省）后，节目音频 `mix.f32` 输出与混音页离线求值结果在容差内一致；长于多个 1024 帧块的连续正弦波/阶跃信号在块边界处无跳变或重置；旁路（全关）等于未处理。
- **T4（双路自动闪避与空轨排除）**：开启 `ducking` 且存在两条实际写入采样的可听音频轨时，人声轨有信号区间内背景轨电平按 `AutoDuckingProcessor` 衰减并跨块平滑恢复；若前方存在无采样的可听空轨，不将其计入闪避首/次轨；仅有一条有采样可听轨时不崩溃。
- **T5（总线路由拓扑与持久化）**：
  - 创建子总线（如 Dialogue/Music）、将音频轨分配到子总线、调节子总线推子/声像/静音/独奏后，重建 `nleDocument` 不再把 `busId` 覆盖回 `'bus-master'`，撤销/重做可完整还原。
  - `mix48k` 经子总线路由到主总线生效（子总线静音或增益改变直接反映在 `mix.f32`，总线声像保持 `stereoBalance`）。
  - 构造总线环路时 `setAudioBusRouting` 原子拒绝（`AUDIO_ROUTE_CYCLE`）且文档不变；禁止删除主总线。
  - 合法改上级：至少两级子总线场景下，用 `setAudioBusRouting` 把一个子总线从旧上级改到另一个合法上级。提交成功，不抛 `AUDIO_ROUTE_MISMATCH`；该子总线的 `outputBusId` 指向新上级，新上级的 `inputBusIds` 含该子总线，旧上级的 `inputBusIds` 不再含该子总线；用 `AudioBusGraph` 校验结果图合法。撤销后恢复原互逆关系。
  - 合法删除：删除一个带有子总线、且有音频轨路由到它的子总线。提交成功，不抛 `AUDIO_ROUTE_MISMATCH`；被删总线不再出现在原上级的 `inputBusIds` 中；其子总线的 `outputBusId` 指向被删总线的 `outputBusId ?? masterBusId`，且该新上级的 `inputBusIds` 含这些子总线；原路由到被删总线的音频轨改接到同一目标；用 `AudioBusGraph` 校验结果图合法。
  - 若构造出按预期编辑后仍互逆不一致的图，`SetAudioBusRoutes` 以 `AUDIO_ROUTE_MISMATCH` 拒绝且文档不变。
- **T6（两遍 LUFS 共享路径、不走错快路径与不重复限幅）**：
  - 默认关闭（`enabled: false`、`defaultExportUsesLimiter: false`）。
  - 仅开启两遍 LUFS（所有轨条恒等、无闪避、无 `audio.gainDb` 曲线）时，**不**被快路径跳过，监视器与导出共用的 `_prepareAudio` 仍执行后置两遍 LUFS，输出 `mix.f32` 积分响度逼近 `targetLufs` 且 `truePeakDbTp <= ceilingDbTp`；即使同时勾选 `limiterChoice.enabled = true`，也执行两遍 LUFS 且不触发第二次单遍重复限幅。
  - 纯静音输入安全回退（`appliedTwoPassLufs: false`），不产生 `NaN`/`Inf`。
- **T7（`audio.gainDb` 贝塞尔曲线、历史错配修复与全入口异常映射）**：
  - 非恒等 `audio.gainDb` 曲线按片段本地时间逐采样叠加在片段基础增益上并钳位至 `[-96, 12]` dB；全 `0 dB` 曲线为恒等。
  - 已落盘的 `property == 'audio.gainDb'` 但 `schema.id == 'opacity'` 的错配桶在内存中修复并正确求值，不改写工程文件。
  - 损坏的 `audio.gainDb` 曲线在**导出启动钉死路径（`exportCloneTimelineFromSession`）、监视器准备/指纹提取路径与 `NativeProductShellProgramAudioEvaluator` 内部**均映射为 `StudioException('CLIP_MOTION_CURVE_INVALID')`，不泄漏未映射的 `ClipMotionMaskException`。
- **T8（监视器重准备指纹与导出克隆钉死）**：
  - 修改混音器推子/EQ/压缩/门限、两遍 LUFS、总线路由或 `audio.gainDb` 曲线会改变 `programAudioPrepareFingerprint`，触发播放态重准备。
  - 排队导出任务后立即修改实时混音推子、两遍 LUFS 目标或片段静音，已排队任务仍使用导出启动时钉死的克隆配置。
- **T9（预览与导出一致：同源 `mix.f32`、片段静音与 `pan != 0` 对齐）**：
  - 在桌面监视器准备与桌面视频/纯音频导出两种入口使用同一工程（含子总线、轨级 `pan != 0`、轨级动态、两遍 LUFS 与 `audio.gainDb` 曲线），验证送入 `prepareProgramAudio` 的准备副本配置完全一致，产物 PCM 一致。
  - 片段静音覆盖：在监视器、桌面视频含音轨导出、纯音频导出与混音页 `evaluateTimelineMix()` 中，已静音片段（`muted == true`）全部被排除；排队导出严格使用任务钉死的 `clips[].muted`，不受排队后实时切换静音影响。
- **T10（Web 与跨端边界）**：静态检查 `studio_audio_dsp`、`studio_motion_fx` 与 `wasm_program_compositor.dart` 不引入 `dart:io`；无 `pcmLoader` / 无 Pulse 播放端口时保持诚实拒绝文案与门禁；动效页横幅 `d3-motion-curve-banner` 文案已同步更新。

---

## 五、明确不做与诚实边界

- **不做视频轨自带声音（`embedded audio`）自动并入**：继续沿用当前 `includeEmbeddedAudioInProgramAudio: false` 显式开关与 `AUDIO_SOURCE_MODE_AMBIGUOUS` 互斥口径。
- **不做 `audioBuses[].effectIds` 文档总线插件效果**：`AudioBus.fromJson` 保持对非空 `effectIds` 抛 `AUDIO_EFFECT_NOT_IMPLEMENTED`；本切片总线支持多级拓扑与总线级 `gainDb`/`pan`/`muted`/`solo`。
- **不做音频降噪无后端伪造**：无可用降噪后端前仍显示不可用原因，不宣称已降噪。
- **不做 Web 离线音频导出或 Web 设备播放伪造**：Web 端无本地 PCM 解码器与 Pulse 服务，仍按既有门禁诚实拒绝导出预览不可播的节目声音。
- **不改 `native/` 原生 C++ 代码**，不新增弹窗（总线与两遍 LUFS 控件全部在混音页内完成）。
- **不改 `timeline.audio.appendAsset`**（继续保持不接线）。
- **不宣称整体 PEC 完成（`previewExportConsistent` 保持 `false`）**，不宣称 V-024/I-060 响度资格、设备听感或六端真机验收通过，不启动已暂停的组 A 第 5 步全量测试和组 B 第 4 项六端全量可视化交互测试。
- **审核硬性门禁**：本 R3 为对 R2（`bb21ba6d`）的修订规划。R2 获美术设计、跨端、音频同意，字幕导出不同意，未获 4/4。故必须经**字幕导出、音频、跨端、美术设计四方对本 R3 重新独立审核并达成 4/4 同意**后方可编码。本阶段仅修订规划，未改动任何产品代码，本 R3 尚未提交、尚未推送。
