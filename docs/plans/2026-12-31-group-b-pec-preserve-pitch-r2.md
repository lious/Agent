# 组 B #1（PEC）兼组 B #3 音频专项：变速保调（`preservePitch`）接入节目音频求值、混音页与桌面离线导出（R2）

- 状态：待四方审核（字幕导出、音频、跨端、美术设计 0/4；未齐 4/4 前不编码）
- 日期：2026-12-31（Asia/Shanghai，UTC+8）
- 对应双总清单：**组 B 第 1 项（PEC）**，兼 **组 B 第 3 项（音频专项）**；承接 `docs/plans/2026-12-31-group-b-pec-audio-reverse-freeze-r2.md` §2.2 留给后续切片的 `preservePitch`。
- 远端基线：`origin/feat/studio-foundation-20261125` 规划提交 `be5007f2`（R1；基线代码 `2dc18188`，`main` 仍为 `5b753f0d`）。下文行号均按 `2dc18188` 逐行核对。
- **R1 → R2 修订对照**：
  1. **修复 `product_shell_program_audio_evaluator.dart:454` 前置条件遗漏「仅开 `preservePitch`」守卫问题**（响应跨端 R1 必改 1）：将 `:454` 前置条件从 `clipRetimeByClipId.values.any((spec) => !spec.isIdentity)` 扩展为 `clipRetimeByClipId.values.any((spec) => !spec.isIdentity) || clipPreservePitchByClipId.values.any((v) => v)`，确保仅开启 `preservePitch`（未开启倒放/定格）时嵌套拒绝（`:455-459`）与转场拒绝（`:460-463`）同样执行；T7 补测「仅开 `preservePitch`（无倒放/定格）」的嵌套拒绝与转场拒绝用例。
  2. **修正 §5 Web 导出不拒绝理由的表述**（响应跨端 R1 核对结论）：实测 `apps/studio_web/lib/wasm_program_compositor.dart:225` 虽声明形参 `programAudioPcmPath`，但 `:226-509` 从未使用（`:446-454` 配方仅含视频字段，纯音频桩 `s1_offline_program_frame_export_stub.dart:72-80` 抛 `S1_OFFLINE_ENCODE_REQUIRES_IO`）；据此明确 Web 导出只出视频、不编码不混流音频，故保持不新增 `preservePitch` Web 拒绝。
  3. **落盘非阻塞细节**（响应跨端、音频与美术设计 R1 提醒）：
     - §4.2 恒定速率旁路条件同步要求 `decodeN == destN && (rate - 1.0).abs() <= 1e-6`，避免极短片段 `decodeN == destN` 但 `rate != 1` 时误跳过；
     - §4.3 窗函数采用半采样偏移周期 Hann 窗 `w[n] = 0.5 - 0.5 cos(2π(n + 0.5) / N)`（所有 `n ∈ [0, N)` 满足 `w[n] > 0` 且严格保持 50% COLA `w[n] + w[n + N/2] == 1.0`，消除第 0 帧 `w[0] == 0` 零权洞，同时保留窗和 `< 1e-9` 归零兜底）；
     - §4.5 明确 `_evaluateTimelineMixCore`（`:3364-3369`）保留 `rawClipRetimes` 读取/校验 `preservePitch`，并明确平面 `AudioBuffer` ↔ 交错立体声转换（单声道复制 `planes[0]` 到右声道，多于 2 声道取前两平面并按原通道数写回）；
     - T10 回归清单补入 `capability_d3_motion_mask_20261228_test.dart`。
- 编号保留声明：本规划不占用且不假装找回 C31、M40、X34 原文。

## 1. 现状与缺口（只读核对）

1. **开关只写元数据**：`professional_workbench_panels.dart:671` 的 `_toggle(c, 'preservePitch', '保调请求（需 DSP 后端）')` 经 `set`（`professional_workbench_controller.dart:2529`）写入当前选中片段的 `professionalData['clips'][clipId]['preservePitch']`；`flag`（`:2526`）只把 `== true` 视为开启。它只进入 `ramp`（`:2788, :2793`）与检查器文案 `motion_fx_inspector_panel.dart:74`，不进入任何音频求值。`d3-preserve-pitch-note`（`:708-710`）写「保调请求仅为元数据，需 DSP 后端，不改变输出音频。」
2. **文档级 NLE 拒绝保持不动**：`studio_nle_ops/lib/src/engine.dart:323-324` 对 `RateStretch.preservePitch` 抛 `PITCH_PRESERVE_RUNTIME_CLOSED`（`codes.dart:8`），由 `nle_ops_roundtrip_test.dart:261-263` 锁定；`studio_varispeed_probe` 的 `PITCH_PRESERVED_UNAVAILABLE`（`varispeed_admission.dart:69-70`）同样不动。本切片只接专业面板键。
3. **提取白名单不含 `preservePitch`**：`clip_retime.dart:26` 白名单为 `{'pecReverse', 'pecFreeze'}`；`:63-67` 在两者均缺失或为 `false` 时跳过该片段，因此只开保调的片段不会进入 `clipRetimeByClipId`。`ClipRetimeSpec.isIdentity`（`:95`）只看 `reverse`/`freeze`，`fromProfessionalClipConfig`（`:102-125`）忽略其他键。
4. **传递链已存在**：监视器预览快照 `:624-627`、导出克隆 `:1608-1613`、快照重建 `:1894`、`:1997` 携带 `clipRetimeByClipId`；`export_timeline_clone.dart:87-96` 与 `program_compositor_contract.dart:68-73` 深拷贝全部键。节目音频准备用副本由 `patchProductShellClipRetime`（`product_shell_program_audio.dart:516-526`）写入 `_clipRetimeByClipId`：监视器 `:772-775`、桌面 S1 导出 `:5764-5767`、纯音频导出 `:5926-5929`，导出取值 `_clipRetimeForExportJob`（`:1842-1865`）优先任务固定克隆。监视器指纹 `programClipRetimeFingerprint`（`:132-140`）序列化整张映射，在 `:712-726` 传入。
5. **变速映射是最近邻取样，会改变音调**：`audio_pipeline.dart` 解码 48 kHz 交错立体声后，按 `speedCurvePoints`（`:392-401`）、`timeMap`（`:402-419`）或恒定 `rate`（`:420-431`）映射；`mapConstantRateStereoPcm`（`audio_mix_recipe.dart:146-183`，取样循环 `:166-181`）取 `srcIndex = tiesToEven(rate * i)` 整帧搬运，`mapRetimeStereoPcm`（`:189-226`）对 `piecewise` 同样整帧搬运，`mapSpeedCurveStereoPcm`（`:261-270`）同理。非嵌套分段经 `nestedAudioSegmentFields`（`nest_render_projection.dart:170-189`）→ `officialClipGainForAudioSegment`（`audio_mix_recipe.dart:75-99`）带上 `timeMap` 与可选 `speedCurvePoints`；嵌套分段只带线性 `effectiveRate`。随后 `:432-444` 执行 `applyPecAudioRetimeStereoPcm`（`:12-35`：`'silence'` 填零、`'reverse'` 按帧倒序）。增益在映射后的分段上按本地时间求值（`:207-238`，`audio.gainDb` 在 `:238`）。
6. **规划入口**：`planProductShellProgramAudioRetime`（`product_shell_program_audio_evaluator.dart:424-478`）解析 `_clipRetimeByClipId`（`:480-502`），按 §4.1 含链接组继承解析（`:504-553`），在 `:454-463` 执行按 `pathClipIds` 的嵌套拒绝（`:555-594`，根 `source.kind == 'sequence'` 跳过 `enabled == false`，`:582`）与转场两端拒绝（`:596-627`），并在 `:189`、`:229` 写入 `'pecAudioRetime'`。
7. **混音页**：`_evaluateTimelineMixCore`（`:3296`）在 `:3359-3376` 解析 retime，`:3400-3421` 解析链接组，`:3456` 定格跳过，`:3500-3504` 以 `clip.rate` 最近邻取样；`evaluateTimelineMix`（`:3290`）与 `runMixerTwoPassLufs`（`:3829`，`:3838` 调用核心）共用它。`pcm[clip.id]` 是整段素材 PCM（`readPcm` `:2913-2931`），采样率可能不是 48 kHz。
8. **依赖图**：`studio_audio_dsp` 只依赖 `studio_contracts`，`lib/` 无 `dart:io` 导入；`studio_media` 依赖 `studio_audio_dsp`（`studio_media_io.dart:11`）；`studio_editor_ui` 依赖 `studio_audio_dsp`（控制器 `:19`）；`studio_document` 依赖仅 `studio_contracts`、`studio_interchange`、`json_canonicalizer`、`crypto`。**决定：WSOLA 放在 `studio_audio_dsp`，节目音频链与混音页调用同一函数。**

## 2. 范围

### 2.1 目标
对命中且实际变速的恒定速率节目音频贡献，用确定性纯 Dart WSOLA 把解码源窗口时间伸缩到 `destN` 帧并保持音调；监视器、桌面 S1 导出、纯音频导出共用 `prepareProgramAudio`，混音页与两遍 LUFS 调用同一函数，逐样本一致。

### 2.2 明确不做
- 不支持 `speedCurve` 与 `piecewise` `timeMap` 的保调（§5 fail-closed）；不做变调（pitch shift）、不做共振峰保持。
- 不改 `studio_nle_ops` 文档级拒绝、`studio_varispeed_probe`、旧禁用开关（`:655-656`）、`ramp`、`timeMap`。
- 不改画面取样、视频转场守卫、Foundation `playTimeline` / `exportVideo`；不改字幕、总线、限制器、LUFS 算法。
- `studio_document` 不引入 `studio_motion_fx`、`studio_audio_dsp` 或 `dart:io`。

## 3. 数据传递

1. `clip_retime.dart`：白名单 `:26` 增加 `'preservePitch'`；`:67` 的跳过条件改为「三者均缺失或为 `false`」，使只开保调的片段也进入映射；`:69-73` 已按白名单深拷贝，非 bool 原样透传。**`ClipRetimeSpec` 不新增字段，`isIdentity`（`:95`）不变**，因此画面取样、视频转场守卫（`s1_native_cpu_frame_source.dart:735-752`）与既有倒放/定格判定完全不受影响。新增 `bool parseClipPreservePitch(Object? raw)`：缺失或 `false` 为 `false`，`true` 为 `true`，其他值抛 `ClipRetimeException(clipRetimeInvalidCode)`（沿用 `CLIP_RETIME_INVALID`，不新增错误码）。
2. 快照、导出克隆、任务固定克隆与 `patchProductShellClipRetime` 无需改动（深拷贝保留新键）；指纹自动包含 `preservePitch`，播放中切换会重新准备。
3. 求值器：在 `_parseClipRetimeByClipId` 旁解析每片段 `preservePitch`；分段新增 `'pecPreservePitch': true`（仅命中时写入），与 `'pecAudioRetime'` 相互独立。

## 4. 命中规则与 WSOLA

### 4.1 命中规则
与倒放/定格音频切片 §4.1 相同：`leafClipId` 自身 `preservePitch == true` 即命中；否则在包含它的完整链接组中，其他成员的显式 `preservePitch` 一致为 `true` 时继承，显式值冲突（`true` 与 `false`）抛 `CLIP_RETIME_INVALID`；`linkGroupId: null` 的默认工作台投影下，视频片段开关不影响独立链接音频片段。`preservePitch` 与 `pecReverse`/`pecFreeze` 分别解析。

### 4.2 是否执行（零开销旁路）
在 `audio_pipeline.dart:432` 之前判断。满足任一条件即完全走现状路径：`pecPreservePitch != true`；`pecAudioRetime == 'silence'`（定格优先）；分段为恒定速率且 `decodeN == destN && (rate - 1.0).abs() <= 1e-6`（速率为 1 且长度不变，输出与源逐样本相同）。`pecPreservePitch` 非 bool 抛 `CLIP_RETIME_INVALID`。

### 4.3 WSOLA 定义（`studio_audio_dsp/lib/src/wsola_time_scale.dart`，新增，零 `dart:io`）
`Float32List wsolaTimeScaleStereoPcm({required Float32List source, required int destFrames, required int sampleRate})`，输入输出均为交错立体声。
1. **参数**：`N = (sampleRate * 0.020).round()`，若为奇数加 1；合成跳距 `Hs = N ~/ 2`；伸缩因子 `α = destFrames / srcFrames`（`srcFrames = source.length ~/ 2`）；分析跳距 `Ha = Hs / α`；搜索半径 `Δ = (sampleRate * 0.010).round()`。48 kHz 时 `N = 960`、`Hs = 480`、`Δ = 480`。窗为半采样偏移周期 Hann `w[n] = 0.5 - 0.5 cos(2π(n + 0.5) / N)`：对全部 `n ∈ [0, N)` 严格大于 0 且精确满足 50% COLA（`w[n] + w[n + N/2] == 1.0`），避免第 0 帧 `w[0] == 0` 零权洞。
2. **输入净化**：非有限样本按 `0.0` 处理。
3. **第 k 帧**：理想位置 `p_k = roundTiesToEven(k * Ha)`。`k == 0` 取 `τ_0 = 0`。否则在 `δ ∈ [-Δ, Δ]` 中按升序枚举候选 `c = p_k + δ`，比较候选的前 `Hs` 帧与「上一帧自然延续」`source[τ_{k-1} + Hs ...]` 的归一化互相关；相似度信号为单声道混合 `m = (L + R) / 2`，同一偏移同时用于左右声道，**左右相位始终锁定**。分母加 `1e-12`；得分并列时取 `|δ|` 最小者，再并列取较小 `δ`。候选窗口越界部分按零读取。
4. **叠加**：把加窗候选累加到输出位置 `k * Hs`，同时累加 `w`；全部帧结束后逐样本除以窗和，窗和 `< 1e-9` 处输出 `0.0`。输出裁剪或补零到恰好 `destFrames` 帧。累加使用 `Float64List`，结果写回 `Float32List`。无随机数、无线程依赖，同一输入逐位相同。
5. **边界**：`destFrames <= 0` 返回空列表；`srcFrames == 0` 返回全零 `destFrames` 帧；`srcFrames < N` 或 `destFrames < N` 时退化为线性插值重采样（位置 `i * srcFrames / destFrames`，左右同索引），此时**不保证保调**，文案如实说明短于 20 ms 的片段；支持速率约 `0.25x`–`4.0x`，更极端速率仍按同一公式计算，不抛错。
6. **恒定速率判定**：管线优先级与 `:392-431` 一致：`speedCurvePoints` 非空即变速曲线；否则 `timeMap` 为 Map 且 `kind != 'linear'` 即分段变速；否则为恒定速率（`timeMap.rate` 或 `rate`）。

### 4.4 与倒放、定格、增益的顺序
解码源窗口 → （保调且需执行：WSOLA 源 `decodeN` → `destN`；否则现状映射）→ `applyPecAudioRetimeStereoPcm`（`:432-444`）。因此倒放 + 保调 = 先正向保调伸缩，再按立体声帧倒序，左右不互换；定格仍直接输出静音。`audio.gainDb` 曲线与增益包络仍在之后按正向本地时间求值。

### 4.5 混音页
`_evaluateTimelineMixCore`（`:3364-3369`）保留 `rawClipRetimes` 用于读取与校验 `preservePitch`（非 bool 写入失败说明并含 `CLIP_RETIME_INVALID`，返回 `null`）。对 `clip.rate` 恒定的音轨片段：取源窗口 `[round(sourceStart), round(sourceStart) + round(clipFrames * clip.rate))`，越界样本按 `0.0`（与 `:3505` 跳过等价）；平面 `AudioBuffer` 转为交错立体声输入 `wsolaTimeScaleStereoPcm` 时，单声道（`planes.length == 1`）复制 `planes[0]` 到右声道（与 `runMixerTwoPassLufs` 一致），双声道及多声道取 `planes[0]`/`planes[1]`；命中且 `round(clipFrames * clip.rate) != clipFrames`（或 `(clip.rate - 1.0).abs() > 1e-6`）且非定格时，调用同一 `wsolaTimeScaleStereoPcm`（`sampleRate` 取该缓冲采样率）得到 `clipFrames` 帧；倒放时再按帧倒序；然后按正向 `i` 施加增益、声像。未命中时逐样本保持现状。

## 5. Fail-closed 与平台边界

- **非法值**：`preservePitch` 非 bool → `CLIP_RETIME_INVALID`（音频准备与混音页）。画面路径继续忽略该键。
- **变速曲线 / 分段变速**：命中保调、需执行且分段含 `speedCurvePoints` 或 `timeMap.kind != 'linear'` → `StudioException('CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED')`；混音页若该片段在文档 `effects` 中有已准入 speedCurve 或 `piecewise` `timeMap`，同样失败并写出该码。
- **嵌套**：将 `product_shell_program_audio_evaluator.dart:454` 前置守卫条件从 `clipRetimeByClipId.values.any((spec) => !spec.isIdentity)` 扩展为 `clipRetimeByClipId.values.any((spec) => !spec.isIdentity) || clipPreservePitchByClipId.values.any((v) => v)`，确保仅开启 `preservePitch`（未开启倒放/定格）时必进嵌套与转场守卫；沿用 `:555-594` 路径判定，把「非恒等」扩展为「`pecReverse`/`pecFreeze` 非恒等，或该片段有效 `preservePitch == true` 且其速率非 1」；错误码不变 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`。存在嵌套音频而无关普通片段只开保调时正常成功。
- **原生转场**：同上扩展 `:454` 前置条件并沿用 `:596-627`，两端按 §4.1（含链接组继承）判定，任一端命中有效保调且实际变速时抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`。
- **Web**：`wasm_program_compositor.dart:283-296` 解析 `ClipRetimeSpec` 并只看 `isIdentity`，新增的 `preservePitch` 键被忽略；经核对 `wasm_program_compositor.dart:225` 虽声明形参 `programAudioPcmPath`，但 `:226-509` 函数体从未使用（`:446-454` 导出配方仅含视频字段，纯音频桩 `s1_offline_program_frame_export_stub.dart:72-80` 直接抛 `S1_OFFLINE_ENCODE_REQUIRES_IO`），Web 导出只出视频、不编码不混流音频且不调用 `prepareProgramAudio`。**决定：不新增 Web 保调拒绝，也不宣称 Web 端支持保调**（含倒放/定格仍抛 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`）；T9 覆盖这两点。

## 6. UI 诚实文案与需同步的断言

- `:671` 标题改为「变速保调（该片段节目音频，恒定速率）」。
- `d3-preserve-pitch-note`（`:709`）改为：「变速保调使用纯 Dart WSOLA，作用于该片段节目音频：仅恒定速率且速率不为 1 时生效，速率为 1 或定格时不改变输出；变速曲线与分段 timeMap 显式拒绝；短于 20 ms 的片段退化为线性重采样，不保证保调。默认未链接模式下，视频片段的开关不会自动作用于音轨上的独立音频片段。文档级 RateStretch 保调仍拒绝。」
- `d3-reverse-freeze-reason`（`:705`）末尾「保调未接入。」改为「保调见下方说明。」
- `d3-motion-curve-banner`（`:683`）：把「（保调未接入；」改为「，恒定速率变速保调已接入该片段节目音频（变速曲线与分段 timeMap 保调显式拒绝；」。保留子串「audio.gainDb 曲线已接入节目音频」与「12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出」。
- `motion-fx-honesty-badge`（`motion_fx_inspector_panel.dart:113`，外层 `Semantics(liveRegion: true)` `:97-98` 不变）：把「保调未接入」改为「恒定速率变速保调已接入该片段节目音频」。
- `motion_fx_inspector_panel.dart:74`「需音频处理后端」不改（`ramp` 元数据显示），对应断言保持通过。
- **需同步的断言**：
  1. `group_b_pec_reverse_freeze_20261231_test.dart:42`（reason 整串）、`:140`（横幅整串）、`:148`（徽章整串）
  2. `group_b_pec_adjustment_layer_20261231_test.dart:129`（横幅整串）、`:137`（徽章整串）
  3. `motion_fx_inspector_panel_m30_20261226_test.dart:83`（徽章整串）
  4. `group_b_pec_audio_reverse_freeze_20261231_test.dart:182`（reason 整串）、`:188`（横幅整串）、`:194`（徽章整串）
  5. `capability_d3_motion_mask_20261228_test.dart:144`（`textContaining('需 DSP 后端')`，标题改后不再命中，改为按 `:671` 新标题断言；`:146-147` 文档不变断言保持）
- 仅按 Key 断言、无需改动：`group_b_pec_audio_reverse_freeze_20261231_test.dart:198`。子串断言 `group_b_audio_pec_20261228_test.dart:347`、`group_b_step1_motion_mask_pec_20261228_test.dart:562` 保持通过。

## 7. 测试

1. **T1**：WSOLA 对 440 Hz 正弦在 0.5x、2.0x、0.25x、4.0x 下输出长度恰为 `destFrames`，主频偏差小于 2%；同一输入两次运行逐位相同；左右声道不同信号时两声道使用同一偏移。
2. **T2**：旁路条件逐样本等于现状；定格 + 保调全 `0.0`；倒放 + 保调等于正向保调结果按帧倒序；源含 `NaN` 输出有限；短片段退化路径长度正确且无越界。
3. **T3**：`audio.gainDb` 与增益包络在保调后仍按正向本地时间作用。
4. **T4**：真实求值器下监视器准备与导出准备（含任务固定克隆）`mix.f32` 逐样本一致；内嵌音频模式命中视频片段自身。
5. **T5**：链接音频自身设置、`linkGroupId: null`、完整链接组继承与冲突 `CLIP_RETIME_INVALID`。
6. **T6**：`evaluateTimelineMix` 与 `runMixerTwoPassLufs` 对保调片段等于同一 WSOLA 函数结果；非 48 kHz 缓冲按自身采样率取窗。
7. **T7**：非 bool 抛 `CLIP_RETIME_INVALID`；变速曲线与 `piecewise` 抛 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED`；**仅开 `preservePitch`（无倒放/定格）**时嵌套路径命中拒绝、转场两端（含链接组继承）拒绝，且嵌套音频 + 无关片段只开保调正常成功；播放中切换保调触发重新准备。
8. **T8**：新标题、说明、横幅、徽章文案与 390×844 / 1280×800 无溢出；旧禁用开关仍 `onChanged == null`。
9. **T9**：Web 导出含倒放/定格仍抛 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`；只含 `preservePitch: true` 不被该守卫拒绝。
10. **T10**：回归 `group_b_audio_pec_20261228_test.dart`、`group_b_pec_reverse_freeze_20261231_test.dart`、`group_b_pec_audio_reverse_freeze_20261231_test.dart`、`capability_d3_motion_mask_20261228_test.dart`、`clip_retime_compositor_pec_20261231_test.dart`、`clip_retime_program_audio_pec_20261231_test.dart`、`clip_retime_audio_pcm_20261231_test.dart`、`group_b_pec_adjustment_layer_20261231_test.dart`、`motion_fx_inspector_panel_m30_20261226_test.dart`、`nle_ops_roundtrip_test.dart`、`task13_program_audio_pcm_matrix_test.dart`、`s3_program_audio_applies_clip_mute_and_track_solo_test.dart` 与 `u3` 守卫（`LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`）；改动与新增文件 `flutter analyze` 0 错误 0 警告。

## 8. 计划改动文件清单

1. `packages/studio_audio_dsp/lib/src/wsola_time_scale.dart`（新增）与 `lib/studio_audio_dsp.dart`（导出）
2. `packages/studio_motion_fx/lib/src/clip_retime.dart`（白名单、提取条件、`parseClipPreservePitch`）
3. `packages/studio_media/lib/audio_pipeline.dart`（旁路判定、WSOLA 调用、变速曲线拒绝）
4. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`（解析、命中、分段字段、嵌套与转场拒绝扩展）
5. `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（混音页与两遍 LUFS）
6. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`、`packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`（文案）
7. §6 列出的既有测试文件
8. 新增 `packages/studio_audio_dsp/test/wsola_time_scale_20261231_test.dart`、`packages/studio_sdk/test/preview_export_consistency/clip_preserve_pitch_program_audio_pec_20261231_test.dart`、`packages/studio_editor_ui/test/group_b_pec_preserve_pitch_20261231_test.dart`

## 9. 一致性说明

- **同一函数**：节目音频链（`audio_pipeline.dart`）与混音页（`_evaluateTimelineMixCore`）都调用 `studio_audio_dsp` 的 `wsolaTimeScaleStereoPcm`，不各自实现；预览与两种桌面导出共用 `prepareProgramAudio`，因此四条路径的保调结果由同一确定性算法产生。
- **速率与长度**：恒定速率下 `decodeN` 来自 `leafSourceDuration`，`destN` 来自 `rootDuration`，二者之比约等于速率；以 `decodeN == destN` 作为旁路条件，避免浮点速率比较误差。
- **未命中不变**：未开启保调的工程，分段不带 `pecPreservePitch`，映射、倒放、定格与增益路径与 `2dc18188` 逐样本一致。
- **性能**：WSOLA 每帧搜索 `2Δ + 1` 个候选、每个候选比较 `Hs` 帧，复杂度与片段长度线性相关；只在导出与准备阶段离线执行，不进入逐帧画面合成。
- **混音页边界**：混音页源窗口按 `round(clipFrames * clip.rate)` 取整，节目音频链按 `tiesToEven` 的 `Q` 取整（`product_shell_program_audio_evaluator.dart:137-149` 的 `sampleIndex`），两者在边界上可能相差 1 帧；且混音页 PCM 来自独立加载器、采样率可能不同。因此本规划要求混音页与节目音频**算法与参数一致**，逐样本一致的验收范围是监视器、桌面 S1 导出与纯音频导出三者（T4）；混音页验收为与同一 WSOLA 函数的直接输出一致（T6）。

## 10. 审核关注点

1. `preservePitch` 是否随 `clipRetimeByClipId` 传递，同时保持 `ClipRetimeSpec.isIdentity` 不变，从而不影响画面与视频转场。
2. WSOLA 参数、相似度信号（左右声道混合）、并列规则与边界退化是否足够确定，能保证跨路径逐位一致。
3. 变速曲线与 `piecewise` `timeMap` 采用 fail-closed 是否可接受，或需要后续切片实现局部速率 WSOLA。
4. Web 导出不新增保调拒绝的决定是否符合跨端预期。
5. §6 文案与 10 处需同步断言是否完整。
