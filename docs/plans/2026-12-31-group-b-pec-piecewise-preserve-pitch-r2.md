# 组 B #1（PEC）与组 B #3（音频）：分段变速 timeMap（`timeMap.kind == 'piecewise'`）纯 Dart WSOLA 变速保调规划（R2）

- **日期**：2026-12-31
- **基线提交**：`origin/feat/studio-foundation-20261125` @ `d0975dac18e90877ffd3a5b529bf9ed1d70ef004`（`main` 不合入）
- **规划文件**：`docs/plans/2026-12-31-group-b-pec-piecewise-preserve-pitch-r2.md`（基于 R1 提交 `11e9d17a` 修订）
- **审核状态**：R2 待四方复核（须经字幕导出、音频、跨端、美术设计 **4/4 同意** 后方可编码）
- **R1 → R2 修订对照**：
  1. **修复混音页 `_evaluateTimelineMixCore` 分段保调被后续恒定速率门控/WSOLA 跳过或覆盖问题**（响应跨端 R1 必改 1 与音频提醒）：明确分段 `piecewise` 分支独立于 `:3507` 线性 `usePreservePitch`（`clip.rate != 1.0`）门控，且 `:3511-3538` 恒定速率 WSOLA 块仅在 `preservePitchStereo == null` 时执行，避免平均速率为 1 时跳过或平均速率不为 1 时覆盖；T6 补测「平均速率 == 1 但各段速率不同」与「平均速率 != 1（含 `pecReverse`）」两类逐样本对齐用例。
  2. **修复 §3.2 单段退化分支（`active.length == 1`）源区间未切片问题**（响应跨端 R1 必改 2）：过滤零目标段后若仅剩 1 个活跃段 `seg = active.single`，无论 1x 直通还是委派 `wsolaTimeScaleStereoPcm`，均严格先从 `clean` 切取 `[seg.srcStartFrame, seg.srcEndFrame)` 子缓冲（不再传整段 `source`）；T2 补测高局部速率极短首段被过滤后单段退化的精确切片用例。
  3. **同步修正 3 处非阻塞表述**（响应跨端 R1 提醒）：§5 前置守卫行号校准为 `product_shell_program_audio_evaluator.dart:469-470`；§2.3 如实列出 `studio_document` 既有依赖（`studio_contracts` / `studio_interchange` / `json_canonicalizer` / `crypto`，本轮零新增）；§9 补充说明段长 `< 4` 帧时 `L ~/ 4 == 0` 退化为硬拼接。
- **多账号防撞车核对**：已核对 `d0975dac` 处 `docs/plans/HANDOFF.md` 的双账号分工锁——另一个 bot 账号主攻 M/X/A/C 商业化 UI polish、快捷键（`professional_keymaps.dart` / `desktop_interaction.dart`）、预览画布变换引导（`preview_transform_handle_overlay.dart`）及离线媒体重链等切片；本切片仅涉及 `studio_document`、`studio_audio_dsp`、`studio_media`、`studio_sdk` 及 `studio_editor_ui` 的变速保调求值与 4 处诚实文案同步，**与对方认领文件零重叠**。

---

## §1 背景与现网缺口（基于 `d0975dac` 逐行核对）

前序切片（`2026-12-31-group-b-pec-preserve-pitch-r2.md`）已为恒定速率（`timeMap.kind == 'linear'`）片段接入纯 Dart WSOLA 变速保调（`wsolaTimeScaleStereoPcm`），但在现网 `d0975dac` 上对分段线性 `timeMap`（`timeMap.kind == 'piecewise'`）仍统一显式拒绝。

### 1.1 明确区分三类变速 / 曲线模型（消除歧义）

| 概念 / 模型 | 现网位置（`d0975dac`） | 数学语义 | 本轮 R1 处置 |
| --- | --- | --- | --- |
| **`timeMap.kind == 'piecewise'`**（分段线性 timeMap） | `packages/studio_document/lib/retime.dart:54-72, 87-128`；`packages/studio_document/lib/project_semantics.dart:185-199` | 严格递增单调节点 `knots = [(u_0,v_0), ..., (u_M,v_M)]`，`(u_0,v_0)=(0,0)`、`u_M=timelineRange.duration`、`v_M=sourceRange.duration`、`interpolation=='linear'`、`direction==1`；每相邻节点段 `k` 具有**局部恒定速率** `r_k = (v_{k+1}-v_k)/(u_{k+1}-u_k) > 0` | **本轮接入纯 Dart 逐段 WSOLA 保调** |
| **`studio.fx/speedCurve`**（`speedCurvePoints` / `SpeedCurveMap`） | `packages/studio_document/lib/speed_curve.dart:1-75`；`packages/studio_document/lib/audio_mix_recipe.dart:96-99`；`packages/studio_media/lib/audio_pipeline.dart:73-84` | 片段级插件效果（`studio.fx/speedCurve@1.0.0`），在控制点间按连续变率（二次/斜坡）采样 | **继续显式拒绝 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED`** |
| **`clipMotionCurvesByClipId`**（专业动效曲线） | `packages/studio_editor_ui/lib/professional_workbench_controller.dart:2676-2690` | 仅包含 12 项视觉属性（`opacity`、`crop.*`、`position.*`、`anchor.*`、`scale.*`、`rotation`）与 `audio.gainDb`，**不存在任何 `speed` 曲线** | 无关，保持原状 |

### 1.2 现网阻塞点（精确文件与行号）

1. **`packages/studio_media/lib/audio_pipeline.dart:95-100`**：`RetimeMap.fromClipTimeMap` 解析出 `retime.kind != 'linear'`（含 `'piecewise'`）时，若 `wantPreservePitch == true` 直接抛 `StudioException('CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED')`。
2. **`packages/studio_audio_dsp/lib/src/wsola_time_scale.dart:32-168`**：仅提供单段恒定拉伸 `wsolaTimeScaleStereoPcm`，尚无分段逐段 WSOLA 与段边界平滑衔接能力。
3. **`packages/studio_editor_ui/lib/professional_workbench_controller.dart:3484-3500`**：`_evaluateTimelineMixCore`（同时被 `evaluateTimelineMix` 与 `runMixerTwoPassLufs` 调用）检测到 `rawTimeMap['kind'] != 'linear'` 时直接 `writeFailure(... CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED)` 并返回 `null`。
4. **UI 诚实文案（4 处）**：`professional_workbench_panels.dart:671`（开关标题）、`:683`（`d3-motion-curve-banner`）、`:709`（`d3-preserve-pitch-note`）及 `motion_fx_inspector_panel.dart:113`（`motion-fx-honesty-badge`）均仍声明「仅恒定速率 / 分段 timeMap 保调显式拒绝」。

---

## §2 目标、非目标、依赖图与零 `dart:io` 边界

### 2.1 目标
1. 为 `timeMap.kind == 'piecewise'` 片段在 `pecPreservePitch == true` 时提供**纯 Dart、确定性、无段界咔哒声**的逐段 WSOLA 变速保调，覆盖桌面节目音频播放/导出管线（`audio_pipeline.dart` + `product_shell_program_audio_evaluator.dart`）与混音器/双遍 LUFS 管线（`_evaluateTimelineMixCore` / `runMixerTwoPassLufs`）。
2. 保持与 `pecReverse`（先正向逐段保调，再按立体声帧对倒序）和 `pecFreeze` / `'silence'`（直接输出全新零填充静音，无 NaN 传播）的正交一致交互。
3. 保持 `studio.fx/speedCurve`（`speedCurvePoints`）、嵌套序列、原生转场端点、非 bool 非法配置、`studio_nle_ops` 文档级 `PITCH_PRESERVE_RUNTIME_CLOSED` 与 Web 导出的全部既有 fail-closed 守卫不变。
4. 同步 4 处 UI 诚实文案与 controller 报错文案，并同步 7 个既有测试文件的精确断言，不改变任何 Widget Key、布局结构与 `Semantics(liveRegion: true)`。

### 2.2 非目标
- **不开放 `studio.fx/speedCurve` 连续变速曲线保调**：连续变率需要连续瞬时分析步长/相位追踪，留待后续独立切片；`speedCurvePoints + pecPreservePitch`（即使片段同时带有 `piecewise` timeMap）继续抛 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED`。
- **不开放文档级 `RateStretch(preservePitch: true)`**：`packages/studio_nle_ops/lib/src/engine.dart:323-324` 的 `PITCH_PRESERVE_RUNTIME_CLOSED` 保持零改动。
- **不改 `_evaluateTimelineMixCore` 在 `preservePitch == false` 下的既有 varispeed 采样路径**（避免扩大本切片改动面；仅在 `preservePitch == true` 分支对齐 `piecewise` 逐段 WSOLA）。
- **不开放嵌套序列或原生转场端点的保调**，也不改动 Web 导出视频-only 守卫与字幕轨/字幕烧录链路。

### 2.3 依赖图与 Web 安全（零 `dart:io`）边界
- **零 `pubspec.yaml` 改动、零新增第三方依赖**：
  - `studio_document`（既有纯 Dart 依赖 `studio_contracts` / `studio_interchange` / `json_canonicalizer` / `crypto`，零新依赖、零 `dart:io`）：在 `RetimeMap` 增加纯 Dart 帧段量化方法 `toFrameSegments`，作为 `studio_media` 与 `studio_editor_ui` 的唯一节点量化事实源；
  - `studio_audio_dsp`（仅依赖 `studio_contracts`，零 `dart:io`）：在 `wsola_time_scale.dart` 增加 `WsolaPiecewiseSegment` 与 `wsolaTimeScalePiecewiseStereoPcm` 并经 `studio_audio_dsp.dart` 导出；
  - `studio_media` 与 `studio_editor_ui` 均已同时依赖 `studio_document` 与 `studio_audio_dsp`，无需新增任何包依赖。

---

## §3 算法与边界设计

### 3.1 唯一事实源：`RetimeMap.toFrameSegments`（`packages/studio_document/lib/retime.dart`）

为避免 `audio_pipeline.dart` 与 `_evaluateTimelineMixCore` 各自手写浮点节点换算造成 1 帧漂移，在 `RetimeMap` 上新增纯 Dart 方法：

```dart
List<({int srcStartFrame, int srcEndFrame, int destStartFrame, int destEndFrame})>
toFrameSegments({
  required int srcFrames,
  required int destFrames,
  required int sampleRate,
})
```

量化规则（全 `Q` 精确有理数 + `Rounding.tiesToEven`，与 `sampleIndex` 一致）：
1. 若 `destFrames <= 0 || srcFrames <= 0 || knots.length < 2`，返回空列表 `const []`。
2. 构造 `M = knots.length - 1` 个段，先计算 `M + 1` 个目标帧边界 `destB` 与源帧边界 `srcB`：
   - **首尾钉死**：`destB[0] = 0`、`destB[M] = destFrames`；`srcB[0] = 0`、`srcB[M] = srcFrames`。
   - **中间节点 `k = 1..M-1`**：
     - `destB[k] = sampleIndex(knots[k].u, sampleRate, Rounding.tiesToEven).toInt().clamp(destB[k - 1], destFrames)`
     - `srcB[k] = sampleIndex(knots[k].v, sampleRate, Rounding.tiesToEven).toInt().clamp(srcB[k - 1], srcFrames)`
3. 返回 `k = 0..M-1` 的记录 `(srcStartFrame: srcB[k], srcEndFrame: srcB[k + 1], destStartFrame: destB[k], destEndFrame: destB[k + 1])`。
4. **不变量**：
   - `destStartFrame[0] == 0`、`destEndFrame[M-1] == destFrames`、相邻段 `destEndFrame[k] == destStartFrame[k+1]`、且 `sum(destEndFrame - destStartFrame) == destFrames` **精确成立**；
   - `srcStartFrame[0] == 0`、`srcEndFrame[M-1] == srcFrames`、单调不减且永不越界。

### 3.2 纯 Dart 逐段 WSOLA + 段边界对称淡入淡出（`packages/studio_audio_dsp/lib/src/wsola_time_scale.dart`）

新增公开类型与函数（经 `packages/studio_audio_dsp/lib/studio_audio_dsp.dart` 导出）：

```dart
final class WsolaPiecewiseSegment {
  const WsolaPiecewiseSegment({
    required this.srcStartFrame,
    required this.srcEndFrame,
    required this.destStartFrame,
    required this.destEndFrame,
  });
  final int srcStartFrame;
  final int srcEndFrame;
  final int destStartFrame;
  final int destEndFrame;
}

Float32List wsolaTimeScalePiecewiseStereoPcm({
  required Float32List source,
  required int destFrames,
  required int sampleRate,
  required List<WsolaPiecewiseSegment> segments,
  int? crossfadeFrames,
})
```

逐项边界与数学规格：

1. **输入校验与净化**：
   - `destFrames <= 0` 返回 `Float32List(0)`；`source.length < 2` 或 `segments.isEmpty` 返回零填充 `Float32List(destFrames * 2)`。
   - 对 `segments` 校验范围与连续性：每段须满足 `0 <= srcStartFrame <= srcEndFrame <= srcFrames`、`0 <= destStartFrame <= destEndFrame <= destFrames`，且各段目标区间须严格顺序衔接覆盖 `[0, destFrames)`（首个 `destStartFrame == 0`、末个 `destEndFrame == destFrames`、相邻 `prev.destEndFrame == cur.destStartFrame`）；违背时抛 `ArgumentError`。
   - 先过滤掉零目标长度的退化段（`destEndFrame == destStartFrame`，不写样本）；保留所有非空段 `active = [s_0, ..., s_{K-1}]`（因总长度覆盖 `[0, destFrames)`，`active` 必连续覆盖 `[0, destFrames)`）。
   - 对整个 `source` 一次性做非有限值净化（`!v.isFinite -> 0.0`）存入 `clean`，杜绝 `NaN`/`Infinity` 传播。

2. **单段退化与 1x 段直通**：
   - 若 `active.length == 1`（记 `seg = active.single`，其源区间 `[seg.srcStartFrame, seg.srcEndFrame)` 在过滤零目标段后未必等于 `[0, srcFrames)`）：
     - 若 `seg.srcLen == 0` 返回零填充 `Float32List(destFrames * 2)`；
     - 严格切取净化后的子缓冲 `sub = Float32List.sublistView(clean, seg.srcStartFrame * 2, seg.srcEndFrame * 2)`；
     - 若 `seg.srcLen == destFrames`（1x 直通）直接返回 `Float32List.fromList(sub)`（对有限输入与该源切片逐字节一致）；
     - 否则将 `sub`（而非整段 `source`）委派给 `wsolaTimeScaleStereoPcm(source: sub, destFrames: destFrames, sampleRate: sampleRate)`（当 `seg` 覆盖全源区间时与单段恒定速率逐比特一致，当存在被过滤零目标段时绝不混入被跳过的源帧）。
   - 多段时，对任意 `srcLen == destLen` 的段，渲染该段（含下方扩展上下文）时同样直接 1:1 拷贝净化源帧，**不经 Hann OLA**；因此全 1x 分段（如 `(0,0)->(0.5,0.5)->(1,1)`）在段内与互补淡入淡出区均恒满足 `x*(1-w) + x*w == x`（有限输入保持恒等）。

3. **段边界对称重叠淡入淡出（消除段界咔哒/爆音且零音量凹陷）**：
   - 名义淡入淡出总窗长 `fadeTotal = (crossfadeFrames ?? (sampleRate * 0.005).round()).clamp(0, destFrames)`（48 kHz 下默认 240 帧 = **5 ms**），单侧名义半宽 `hNom = fadeTotal ~/ 2`（48 kHz 下 120 帧 = 2.5 ms）。
   - 对每个内部边界 `b`（位于 `active[b]` 与 `active[b+1]` 之间，`b = 0..K-2`），计算对称半宽 `H[b]`：
     - 目标时长安全上限：`hDest = min(hNom, L_b ~/ 4, L_{b+1} ~/ 4)`（确保任意一段的左、右淡入淡出之和 `<= L_k / 2`，段内两端的淡入淡出**永不互相重叠**）。
     - 源上下文安全上限（避免越界零填充伪影）：
       - 对左侧段 `b`（局部速率 `r_b = srcLen_b / L_b`）：若 `srcLen_b > 0`，要求尾扩源帧 `(h * r_b).round() <= srcFrames - srcEnd_b`，即 `hSrcRight = r_b > 0 ? ((srcFrames - srcEnd_b) / r_b).floor() : hDest`；
       - 对右侧段 `b+1`（局部速率 `r_{b+1} = srcLen_{b+1} / L_{b+1}`）：若 `srcLen_{b+1} > 0`，要求首扩源帧 `(h * r_{b+1}).round() <= srcStart_{b+1}`，即 `hSrcLeft = r_{b+1} > 0 ? (srcStart_{b+1} / r_{b+1}).floor() : hDest`；
       - 取 `H[b] = min(hDest, min(hSrcRight, hSrcLeft))`（若任一相邻段为 `srcLen == 0` 的静音段，按 `hDest` 做向静音的平滑淡出/淡入）。
   - 对每段 `k = 0..K-1`（目标区间 `[d0, d1)`，长 `L_k = d1 - d0`；左半宽 `hL = k > 0 ? H[k - 1] : 0`，右半宽 `hR = k < K - 1 ? H[k] : 0`）：
     - 渲染扩展长度 `extDestLen = L_k + hL + hR`，覆盖目标区间 `[d0 - hL, d1 + hR)`：
       - 若 `srcLen_k == 0`：渲染缓冲全 `0.0`；
       - 若 `srcLen_k == L_k`（1x 直通）：从 `clean` 直接拷贝 `[srcStart_k - hL, srcEnd_k + hR)`（因已按 `hSrcLeft/hSrcRight` 钳制，严格在 `[0, srcFrames]` 内）；
       - 否则：`extSrcLead = (hL * r_k).round().clamp(0, srcStart_k)`、`extSrcTail = (hR * r_k).round().clamp(0, srcFrames - srcEnd_k)`，取 `clean` 切片 `[srcStart_k - extSrcLead, srcEnd_k + extSrcTail)`，调用 `wsolaTimeScaleStereoPcm(source: slice, destFrames: extDestLen, sampleRate: sampleRate)`（短于 `N = 20 ms` 时自动走既有确定性线性插值降级，绝不崩溃）。
     - **互补升余弦（Raised-Cosine / Hann）加权累加到 `outL/outR`（`Float64List(destFrames)`）**：
       - 左淡入区 `j in [0, 2 * hL)`（写到 `d0 - hL + j`）：`w = 0.5 - 0.5 * cos(pi * (j + 0.5) / (2 * hL))`；
       - 段内稳态区 `j in [2 * hL, extDestLen - 2 * hR)`：`w = 1.0`；
       - 右淡出区 `m in [0, 2 * hR)`（写到 `d1 - hR + m`）：`w = 0.5 + 0.5 * cos(pi * (m + 0.5) / (2 * hR))`。
     - **严格互补性**：在任意边界 `b` 的 `2 * H[b]` 帧重叠区内，左段 `w_out(m)` 与右段 `w_in(m)` 满足 `w_out(m) + w_in(m) == 1.0`，既无硬跳变咔哒声，也无等功率/线性淡化失配导致的恒幅信号凹陷。
   - 最终将 `outL/outR` 交错写回 `Float32List(destFrames * 2)`（非有限值保护归 `0.0`），长度严格等于 `destFrames * 2`。

### 3.3 与 `pecReverse` / `pecFreeze` 的正交交互
- **`pecFreeze`（`pecAudioRetime == 'silence'`）**：`audio_pipeline.dart:67` 已定义 `wantPreservePitch = pecPreservePitch && pecAudioRetime != 'silence'`，直接跳过 WSOLA，并在 `:138-145` 经 `applyPecAudioRetimeStereoPcm(..., mode: 'silence')` 返回全新零填充 `Float32List(destFrames * 2)`（绝不做 `x * 0`，杜绝 NaN 传播）。`_evaluateTimelineMixCore` 在 `:3483` 已有 `if (clipRetime.freeze) continue;`。
- **`pecReverse`（`pecAudioRetime == 'reverse'`）**：先对正向源 PCM 执行 `wsolaTimeScalePiecewiseStereoPcm` 得到 `destFrames` 帧保调输出，再执行 `applyPecAudioRetimeStereoPcm(..., mode: 'reverse')` 按立体声帧对倒序（`out[2*i] = pcm[2*(N-1-i)]`、`out[2*i+1] = pcm[2*(N-1-i)+1]`，不交换 L/R）；与恒定速率 `preservePitch + pecReverse` 及 varispeed `piecewise + pecReverse` 顺序完全一致，且后续 `audio.gainDb` 曲线与 `officialClipGain` 均继续作用在正向 clip-local 时间轴上。

---

## §4 管线、求值器与混音 / LUFS 一致性

### 4.1 `packages/studio_media/lib/audio_pipeline.dart`（`:70-146`）
- **优先级保持不变**：
  1. `if (speedPointsRaw is List && speedPointsRaw.isNotEmpty)`（`:73`）：若 `wantPreservePitch` 仍抛 `StudioException('CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED')`（即使片段同时有 `piecewise` timeMap 也优先按 `speedCurvePoints` 拒绝，与 `clipSourceOffsetAt` 优先级一致）。
  2. `else if (timeMapRaw is Map)`（`:85`）：`final retime = RetimeMap.fromClipTimeMap(clipLike);`
     - `if (retime.kind == 'piecewise')`：
       - 若 `wantPreservePitch`：通过 `retime.toFrameSegments(srcFrames: pcm.length ~/ 2, destFrames: destFrames, sampleRate: sampleRate)` 构造 `List<WsolaPiecewiseSegment>`，调用 `wsolaTimeScalePiecewiseStereoPcm(source: pcm, destFrames: destFrames, sampleRate: sampleRate, segments: wsolaSegments)`；
       - 否则走既有 `mapRetimeStereoPcm(source: pcm, destFrames: destFrames, map: retime)`。
     - `else if (retime.kind != 'linear')`：若 `wantPreservePitch` 仍抛 `StudioException('CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED')`，否则 `mapRetimeStereoPcm`（注：未知 `kind` 已在 `RetimeMap.fromClipTimeMap` 抛 `RETIME_RENDER_NOT_IMPLEMENTED`）。
     - `else if (wantPreservePitch)`：保持现有 `linear` 1x 直通 + 单段 `wsolaTimeScaleStereoPcm` 逻辑不变。
  3. `else`（仅 `rate` 字段）：保持不变。
  4. 末尾 `if (pecAudioRetime != null)` 保持不变。

### 4.2 `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`
逐行核对确认 **无需改动核心数据流或放宽任何守卫**：
- `planProductShellProgramAudioRetime`（`:425-505`）与 `prepareProgramAudio`（`:137-235`）：
  - `start` / `end` 来自 `contribution.rootStart` / `contribution.rootDuration`（即 `timelineRange.duration == knots.last.u`）；
  - `decodeCount`（`:147-151`）来自 `contribution.leafSourceDuration`（即 `sourceRange.duration == knots.last.v`）；
  - 片段上已透传 `if (item.pecPreservePitch) 'pecPreservePitch': true`（`:190, :231`）与 `...nestedAudioSegmentFields(d, contribution)`（`:191, :232`），后者对非嵌套片段调用 `officialClipGainForAudioSegment`（`audio_mix_recipe.dart:75-120`）完整写入 `'timeMap': timeMap`（含 `kind: 'piecewise'` 与 `knots`）。
- 仅在测试中新增 `piecewise + preservePitch` 端到端 PEC 与嵌套/转场守卫回归用例。

### 4.3 `packages/studio_editor_ui/lib/professional_workbench_controller.dart`（`_evaluateTimelineMixCore` `:3484-3545` 与 `runMixerTwoPassLufs`）
- 当 `preservePitch && document != null` 且找到 `docClip` 时：
  1. `hasSpeedCurve = doc.speedCurveMapForClip(document, docClip) != null` → 若为 `true`，仍调用 `writeFailure('片段 ${clip.id} 变速保调不支持 studio.fx/speedCurve 变速曲线或非分段线性 timeMap（CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED）')` 并返回 `null`。
  2. 若 `rawTimeMap is Map && rawTimeMap['kind'] != 'linear'`：
     - 若 `rawTimeMap['kind'] == 'piecewise'`：
       - `try { piecewiseRetime = doc.RetimeMap.fromClipTimeMap(docClip); } on StudioException catch (e) { writeFailure(...); return null; }`；
       - `srcWindowFrames = doc.sampleIndex(piecewiseRetime.sourceDuration, sampleRate, doc.Rounding.tiesToEven).toInt()`（钳制 `>= 0`）；
       - 按 `srcStartFrame = sourceStart.round()` 从 `buffer.planes` 提取交错立体声 `Float32List(srcWindowFrames * 2)`（单声道继续复用 `planes[0]` 到右声道）；
       - 用 `piecewiseRetime.toFrameSegments(srcFrames: srcWindowFrames, destFrames: clipFrames, sampleRate: sampleRate)` 构造段列表，调用 `audio.wsolaTimeScalePiecewiseStereoPcm(source: interleaved, destFrames: clipFrames, sampleRate: sampleRate, segments: segs)`；
       - 若 `clipRetime.reverse && clipFrames > 1`，执行相同的立体声帧对倒序；赋值给 `preservePitchStereo`。
     - 若 `rawTimeMap['kind'] != 'piecewise'`（未来未知非线性 kind）：继续 `writeFailure(... CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED)` 并返回 `null`。
  3. **独立于线性恒定速率门控且禁止覆盖**：上述 `piecewise` 分支**不受** `:3507-3509` 线性 `usePreservePitch`（依赖 `clip.rate != 1.0`）门控约束（因为 `piecewise` `timeMap` JSON 无 `rate` 字段，且整体平均速率可恰好为 `1.0` 但各段速率一慢一快）；同时将 `:3511-3538` 恒定速率 WSOLA 块收紧为 `if (preservePitchStereo == null && usePreservePitch)`，确保分段结果已生成时绝对跳过恒定速率块、不被 `:3538` 覆盖。
- **双遍 LUFS 一致性**：`runMixerTwoPassLufs` 内部直接调用 `_evaluateTimelineMixCore`，因此 48 kHz / 44.1 kHz 下 `piecewise + preservePitch` 自动获得与 `evaluateTimelineMix` 及 `audio_pipeline.dart` 一致的逐段 WSOLA 结果。

---

## §5 Fail-Closed 守卫矩阵（零放宽）

| 场景 / 边界 | 守卫位置（`d0975dac`） | 预期行为 / 错误码 | 本轮变化 |
| --- | --- | --- | --- |
| `studio.fx/speedCurve`（`speedCurvePoints`）+ `preservePitch`（含同时存在 `piecewise` timeMap） | `audio_pipeline.dart:73-75`；`professional_workbench_controller.dart:3490-3498` | 显式拒绝 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED` | **保持不变** |
| 非 bool `pecPreservePitch` / `preservePitch` | `audio_pipeline.dart:50-56`；`product_shell_program_audio_evaluator.dart:532-538`；`professional_workbench_controller.dart:3369-3381` | 显式拒绝 `CLIP_RETIME_INVALID` | **保持不变** |
| 链接组内 `preservePitch` 显式 `true` / `false` 冲突 | `product_shell_program_audio_evaluator.dart:618-624`；`professional_workbench_controller.dart:3440-3447` | 显式拒绝 `CLIP_RETIME_INVALID` | **保持不变** |
| 嵌套序列路径（含 `preservePitch`-only，无论 `linear` 或 `piecewise`） | `product_shell_program_audio_evaluator.dart:469-470, 659, 672-720` | 显式拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`） | **保持不变**（`_clipHasNonUnitRate` 对 `kind != 'linear'` 恒返回 `true`） |
| 原生转场端点（直接或经 `linkGroups` 继承，含 `preservePitch`-only + `piecewise`） | `product_shell_program_audio_evaluator.dart:469-470, 659, 722-765` | 显式拒绝 `CLIP_RETIME_TRANSITION_UNSUPPORTED` | **保持不变** |
| 未知 `timeMap.kind` 或损坏/非单调 `knots` | `retime.dart:54-120` | `RETIME_RENDER_NOT_IMPLEMENTED` / `RETIME_NON_MONOTONE` / `RETIME_ENDPOINT_MISMATCH` / `RETIME_INTERP_UNSUPPORTED` | **保持不变** |
| 文档级 `RateStretch(preservePitch: true)` | `packages/studio_nle_ops/lib/src/engine.dart:323-324` | 显式拒绝 `PITCH_PRESERVE_RUNTIME_CLOSED` | **保持不变** |
| Web 导出（视频-only） | `apps/studio_web/lib/wasm_program_compositor.dart:293, 297, 335` | `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED` / `CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` / `WEB_WASM_EXPORT_RETIME_NOT_MAPPED`（`map.kind != 'linear'` 已拒） | **保持不变** |
| 字幕轨与桌面离线 MP4 字幕烧录 | `S1ProgramCompositor` / `audio_pipeline.dart` | 音频管线不触碰字幕轨、`captions` 或字幕覆盖合成，零副作用 | **保持不变** |

---

## §6 UI 诚实文案更新与既有测试断言同步清单

**约束**：仅同步文本内容，**不改任何 Widget Key、控件结构、布局或 `Semantics(liveRegion: true)`**；完整保留 `d3-motion-curve-banner` 两条核心回归子串（`'12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出'` 与 `'audio.gainDb 曲线已接入节目音频'`）以及 `capability_d3_motion_mask_20261228_test.dart:126` 的 `'本页曲线已接入节目监视器与桌面导出'`。

### 6.1 源码文案同步（共 5 处）

1. **`packages/studio_editor_ui/lib/professional_workbench_panels.dart:671`**（`preservePitch` 开关标题）：
   - 原文：`'变速保调（该片段节目音频，恒定速率）'`
   - 新文：`'变速保调（该片段节目音频，恒定速率与分段 timeMap）'`
2. **`packages/studio_editor_ui/lib/professional_workbench_panels.dart:683`**（`Key('d3-motion-curve-banner')`）：
   - 原文：`'12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure 与完整调色栈：三段 LUT/色轮/HSL/曲线）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率变速保调已接入该片段节目音频（变速曲线与分段 timeMap 保调显式拒绝；原生转场含非恒等调节图层或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）'`
   - 新文：`'12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure 与完整调色栈：三段 LUT/色轮/HSL/曲线）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率与分段 timeMap 变速保调已接入该片段节目音频（studio.fx/speedCurve 变速曲线保调显式拒绝；原生转场含非恒等调节图层或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）'`
3. **`packages/studio_editor_ui/lib/professional_workbench_panels.dart:709`**（`Key('d3-preserve-pitch-note')`）：
   - 原文：`'变速保调使用纯 Dart WSOLA，作用于该片段节目音频：仅恒定速率且速率不为 1 时生效，速率为 1 或定格时不改变输出；变速曲线与分段 timeMap 显式拒绝；短于 20 ms 的片段退化为线性重采样，不保证保调。默认未链接模式下，视频片段的开关不会自动作用于音轨上的独立音频片段。文档级 RateStretch 保调仍拒绝。'`
   - 新文：`'变速保调使用纯 Dart WSOLA，作用于该片段节目音频：支持恒定速率（速率不为 1）与分段线性 timeMap（逐段 WSOLA + 段边界 5 ms 淡入淡出衔接），速率为 1 或定格时不改变输出；studio.fx/speedCurve 变速曲线显式拒绝；短于 20 ms 的片段或分段退化为线性重采样，不保证保调。默认未链接模式下，视频片段的开关不会自动作用于音轨上的独立音频片段。文档级 RateStretch 保调仍拒绝。'`
4. **`packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart:113`**（`Key('motion-fx-honesty-badge')`，外层 `Semantics(liveRegion: true)` 不变）：
   - 原文：`'纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure 与完整调色栈）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（画面与该片段节目音频：倒放按采样帧倒序，定格静音；恒定速率变速保调已接入该片段节目音频）；未接 GPU、未接 Web 导出，AI 分割未接线。'`
   - 新文：`'纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure 与完整调色栈）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（画面与该片段节目音频：倒放按采样帧倒序，定格静音；恒定速率与分段 timeMap 变速保调已接入该片段节目音频）；未接 GPU、未接 Web 导出，AI 分割未接线。'`
5. **`packages/studio_editor_ui/lib/professional_workbench_controller.dart:3496`**（`_evaluateTimelineMixCore` 拒绝文案）：
   - 原文：`'片段 ${clip.id} 变速保调不支持变速曲线或分段 timeMap（CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED）'`
   - 新文：`'片段 ${clip.id} 变速保调不支持 studio.fx/speedCurve 变速曲线或非分段线性 timeMap（CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED）'`

### 6.2 既有测试断言同步清单（共 7 个文件、12 处，逐行核对）

| 测试文件 | 精确行号 | 同步内容 |
| --- | --- | --- |
| `packages/studio_media/test/clip_preserve_pitch_audio_pcm_20261231_test.dart` | `:162-186` | 将 `piecewise timeMap + preservePitch` 用例从期望抛 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED` 更新为验证分段 WSOLA 正常输出（保留 `:138-160` `speedCurvePoints` 拒绝断言） |
| `packages/studio_editor_ui/test/capability_d3_motion_mask_20261228_test.dart` | `:144` | 同步 `preservePitch` 开关标题新文 |
| `packages/studio_editor_ui/test/group_b_pec_preserve_pitch_20261231_test.dart` | `:172, :175, :180` | 同步开关标题、`d3-preserve-pitch-note` 全文与 `d3-motion-curve-banner` 子串 |
| `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart` | `:129, :137` | 同步 `d3-motion-curve-banner` 与 `motion-fx-honesty-badge` 整串 |
| `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart` | `:188, :194` | 同步 `d3-motion-curve-banner` 与 `motion-fx-honesty-badge` 整串 |
| `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart` | `:140, :148` | 同步 `d3-motion-curve-banner` 与 `motion-fx-honesty-badge` 整串 |
| `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart` | `:83` | 同步 `motion-fx-honesty-badge` 整串 |

---

## §7 验证矩阵（T1–T10）

| 编号 | 覆盖包 / 模块 | 验证内容与通过标准 |
| --- | --- | --- |
| **T1** | `studio_document` | `RetimeMap.toFrameSegments` 单测：多段有理数节点（48 kHz & 44.1 kHz）总帧数严格等于 `destFrames`、源边界严格落在 `[0, srcFrames]` 且单调不减、单段/零长度退化安全 |
| **T2** | `studio_audio_dsp` | `wsolaTimeScalePiecewiseStereoPcm` 单测（`wsola_time_scale_20261231_test.dart` 扩展）：<br>1. **基频保调**：440 Hz 立体声正弦波经 2 段（`0.5x -> 2.0x`）与 3 段（`0.75x -> 1.0x -> 1.5x`）后，各段稳态区过零/DFT 主频保持 440 Hz（误差 <= ±15 Hz）；<br>2. **无段界咔哒声**：段边界 5 ms 淡入淡出窗内最大相邻样本跳变显著小于硬拼接对照组且幅度无凹陷；<br>3. **恒等与退化**：全 1x 分段与输入有限 PCM 一致；全源单段与 `wsolaTimeScaleStereoPcm` 逐字节一致；**存在被过滤零目标段（`destLen == 0, srcLen > 0`）后退化为单活跃段时，1x 直通与 WSOLA 委派均严格仅切取 `active.single` 的 `[srcStartFrame, srcEndFrame)` 源区间**；短于 20 ms 分段安全降级；含 `NaN`/`Infinity` 输入输出全有限；极端速率（0.25x / 4.0x）精确输出 `destFrames * 2`；44.1 kHz 与 48 kHz 均通过 |
| **T3** | `studio_media` | `mapProgramAudioSegmentStereoPcm` 单测（`clip_preserve_pitch_audio_pcm_20261231_test.dart`）：`piecewise + pecPreservePitch` 逐样本对齐 `wsolaTimeScalePiecewiseStereoPcm`；叠加 `pecReverse` 精确帧对倒序（不换 L/R）；叠加 `pecFreeze`/`'silence'` 返回全零无 NaN；`speedCurvePoints + preservePitch` 与「同时含 `speedCurvePoints` + `piecewise`」均抛 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED`；非 bool `pecPreservePitch` 抛 `CLIP_RETIME_INVALID` |
| **T4** | `studio_sdk` | 节目音频 PEC 端到端链路测试（`clip_preserve_pitch_program_audio_pec_20261231_test.dart` 扩展）：`planProductShellProgramAudioRetime` + `nestedAudioSegmentFields` + `mapProgramAudioSegmentStereoPcm` 对 `piecewise` 片段正常产出；`audio.gainDb` 曲线与 `officialClipGain` 仍在正向 clip-local 时间生效；`linkGroups` 继承与冲突校验及内嵌音频模式正常；字幕轨零副作用 |
| **T5** | `studio_sdk` | Fail-closed 守卫回归：`piecewise + preservePitch`（含 `preservePitch`-only，无 reverse/freeze）在嵌套序列路径抛 `UNSUPPORTED_EDIT_TECHNIQUE`，在原生转场端点（直接及经 `linkGroups` 继承）抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED` |
| **T6** | `studio_editor_ui` | `evaluateTimelineMix` & `runMixerTwoPassLufs` 一致性测试（`group_b_pec_preserve_pitch_20261231_test.dart` 扩展）：文档含 `timeMap.kind == 'piecewise'` 且开启 `preservePitch` 时，覆盖**「平均速率 == 1.0 但各段速率不同（如 `0.5x -> 2.0x`）」**与**「平均速率 != 1.0（含 `pecReverse`、验证不被线性 WSOLA 覆盖）」**两类用例，48 kHz 与 44.1 kHz 均与 `wsolaTimeScalePiecewiseStereoPcm` 逐样本对齐（含 `pecFreeze` 及单声道输入），`runMixerTwoPassLufs` 正常完成；文档含 `studio.fx/speedCurve` 时仍失败并报 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED` |
| **T7** | `studio_editor_ui` | UI 诚实文案、Widget Key、`Semantics(liveRegion: true)`、390×844 / 1280×800 零溢出；同步跑全部 6 个既有 UI 测试文件（含 `motion_fx_inspector_panel_m30_20261226_test.dart`、`group_b_audio_pec_20261228_test.dart`、`group_b_step1_motion_mask_pec_20261228_test.dart`）及 `u3` 守卫（`LD_LIBRARY_PATH=/tmp/sqlite-3541-step5`） |
| **T8** | `studio_nle_ops` | 回归运行 `studio_nle_ops` 测试，确认 `PITCH_PRESERVE_RUNTIME_CLOSED` 零变化 |
| **T9** | `apps/studio_web` | Chrome Web 验证：确认 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`、`WEB_WASM_EXPORT_RETIME_NOT_MAPPED`、`CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` 守卫全绿，且 `studio_document` / `studio_audio_dsp` 零 `dart:io` 导入 |
| **T10** | 全涉改包 | `dart analyze` / `flutter analyze` 覆盖 `studio_document`、`studio_audio_dsp`、`studio_media`、`studio_sdk`、`studio_editor_ui`、`apps/studio_web`，0 新 warning/error |

---

## §8 完整文件变更清单

> 零 `pubspec.yaml` 改动、零新第三方依赖、零 `dart:io` 新增。

### 8.1 实现文件（6 个修改，另确认 `studio_audio_dsp.dart` 导出）
1. `packages/studio_document/lib/retime.dart` — 新增 `RetimeMap.toFrameSegments`
2. `packages/studio_audio_dsp/lib/src/wsola_time_scale.dart` — 新增 `WsolaPiecewiseSegment` 与 `wsolaTimeScalePiecewiseStereoPcm`（`studio_audio_dsp.dart` 已整文件导出 `src/wsola_time_scale.dart`，必要时补齐导出）
3. `packages/studio_media/lib/audio_pipeline.dart` — 在 `mapProgramAudioSegmentStereoPcm` 中为 `retime.kind == 'piecewise'` 接入逐段 WSOLA
4. `packages/studio_editor_ui/lib/professional_workbench_controller.dart` — 在 `_evaluateTimelineMixCore` 中为 `timeMap.kind == 'piecewise'` 接入逐段 WSOLA 并更新 `speedCurve` 拒绝文案
5. `packages/studio_editor_ui/lib/professional_workbench_panels.dart` — 同步 3 处诚实文案（`:671, :683, :709`）
6. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart` — 同步 `motion-fx-honesty-badge` 诚实文案（`:113`）

### 8.2 测试文件（10 个，均为修改 / 扩展）
1. `packages/studio_document/test/preview_export_consistency/s5_piecewise_retime_source_at_test.dart` — 补充 T1 `toFrameSegments` 单测
2. `packages/studio_audio_dsp/test/wsola_time_scale_20261231_test.dart` — 补充 T2 分段 WSOLA 单测
3. `packages/studio_media/test/clip_preserve_pitch_audio_pcm_20261231_test.dart` — 同步并补充 T3 分段 + 倒放/定格 + `speedCurvePoints` 拒绝单测
4. `packages/studio_sdk/test/preview_export_consistency/clip_preserve_pitch_program_audio_pec_20261231_test.dart` — 补充 T4/T5 分段端到端与嵌套/转场守卫单测
5. `packages/studio_editor_ui/test/group_b_pec_preserve_pitch_20261231_test.dart` — 补充 T6 分段混音/LUFS 与 T7 文案同步
6. `packages/studio_editor_ui/test/capability_d3_motion_mask_20261228_test.dart` — 同步 `:144` 开关文案断言
7. `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart` — 同步 `:129, :137` 文案断言
8. `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart` — 同步 `:188, :194` 文案断言
9. `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart` — 同步 `:140, :148` 横幅与 badge 断言
10. `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart` — 同步 `:83` badge 断言

---

## §9 风险与回滚

1. **短分段（< 20 ms）音质退化与极短段硬拼接**：分段短于 WSOLA 窗长 `N`（48 kHz 下 960 帧）时走线性插值重采样，不保证保调，已在 `d3-preserve-pitch-note` 中诚实披露；常规短分段（`>= 4` 帧）边界仍受对称淡入淡出保护，极端极短段（`< 4` 帧，`L ~/ 4 == 0`）则自动退化为无重叠硬拼接以确保不越界。
2. **极短段导致源上下文不足**：当首/尾段极短且速率极大时，`H[b]` 会按 `hSrcLeft/hSrcRight` 自动收缩（最低至 0），确保绝不越界访问 `source` 或引入零填充爆音。
3. **回滚成本极低**：全部改动集中在 6 个实现文件、零 schema / 零 `pubspec.yaml` / 零持久化格式变更；若需回滚，`git revert` 对应提交即可立即恢复为 `piecewise` 显式拒绝 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED`。
