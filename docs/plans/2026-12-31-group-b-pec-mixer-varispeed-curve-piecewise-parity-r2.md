# 组 B #1（PEC）兼组 B #3 音频专项：混音页离线混音与两遍 LUFS 对 `studio.fx/speedCurve` 与 `timeMap.kind == 'piecewise'` 片段的 varispeed（`preservePitch == false`）对齐（R2）

- **状态**：R2 规划稿（根据跨端 R1 必改项与音频/跨端非阻塞建议修订；待字幕导出、音频、跨端、美术设计 **4/4 审核同意**后方可编码）
- **目标分支**：`feat/studio-foundation-20261125`（严禁合入 `main`）
- **基线提交**：`origin/feat/studio-foundation-20261125` = `f7c60f9125cd4dbf5129166315b41ca12f78749f`（父提交 `5506c90f`，新增 R1 规划稿；`origin/main` = `5b753f0df4f8fa6b2f4fc940017defd486822ab0`）。修订前已 `git fetch`，`/tmp/agent-repo` 工作树保持只读、未改动。
- **规划文件路径**：`docs/plans/2026-12-31-group-b-pec-mixer-varispeed-curve-piecewise-parity-r2.md`（草稿暂存 `/workspace/agent-planning-drafts/2026-12-31-group-b-pec-mixer-varispeed-curve-piecewise-parity-r2.md`）
- **来源缺口**：`docs/plans/2026-12-31-group-b-pec-speed-curve-preserve-pitch-r2.md` §1.3「附带发现（不在本切片，登记为后续缺口）」，`HANDOFF.md` 双账号分工表本账号行「下一步推进混音页曲线/分段 varispeed 与节目音频对齐（§1.3 遗留缺口）」。
- **跨账号零重叠核验**（已只读核对 `5506c90f` 的 `docs/plans/HANDOFF.md`）：另一账号主攻组 B #2/#3 商业化 UI polish（M/X/A/C 系列）、快捷键线、预览画布交互线与 i18n 线；当前未完成认领为组 A #3 桌面宿主归档接线（`native_workbench_archive_port.dart`、`main.dart`、`offline_media_relink_panel.dart`、`streaming_project_archive.dart`）、Slice A37（`audio_mixer_keyframes_strip.dart`）、Slice C39（`caption_batch_diagnostics_panel.dart`）、Slice X40（`compute_live_failover_runner.dart`）、Slice M48（`workbench_theme_switcher_panel.dart`、`prefab_shell_wiring.dart`）。本切片只改 `packages/studio_editor_ui/lib/professional_workbench_controller.dart` 并新增 1 个测试文件，与另一账号所有认领文件**零重叠**。
- **依赖与平台守卫**：零 `pubspec.yaml` 改动，零新增依赖，零新增 `dart:io`；不改 `studio_document`、`studio_media`、`studio_audio_dsp`、`studio_motion_fx`、`studio_nle_ops`、`studio_sdk`、任何 UI 面板文案。

---

## R2 修订说明（回应 R1 审核意见）

R1（`f7c60f91`）获字幕导出、音频、美术设计 3/4 同意，跨端指出 **1 项必改**：
1. **（必改，跨端）分段保调分支 `:3596-3598` 补 `preservePitch` 门控**：R1 将 `:3501` 放宽为 `if (document != null)` 后，分段保调分支原条件 `preservePitchStereo == null && piecewiseRetime != null && clipFrames > 0` 缺少 `preservePitch` 检查，会导致 `preservePitch == false` 的分段片段被抢先送入 WSOLA 保调分支、无法落入新 varispeed 分支。R2 在 §3.1/§3.2 明确将 `:3596-3598` 收紧为 `if (preservePitch && mappedStereo == null && piecewiseRetime != null && clipFrames > 0)`。
2. **（采纳非阻塞建议，音频/跨端）**：
   - 保持首推的 controller 内私有 `_mapSourceAtStereoPcmAtRate` 方案（音频明确赞同，字幕导出与跨端均认可，零改 `studio_document`）；并在入口补 `sampleRate < 1` 守卫（抛 `AUDIO_PCM_INVALID`）。
   - 将局部变量 `preservePitchStereo` 统一重命名为 `mappedStereo`（同步 `:3542/:3594/:3596/:3649/:3651/:3698/:3770-3774`）。
   - §3.2 示例代码中的 `Q` 修正为 `doc.Q`（匹配文件第 13 行 `as doc` 导入）。
   - T1/T2 补充非零 `sourceIn`（如 `sourceInUs > 0`）验证用例。

---

## §1 现状分歧（精确文件与行号，只读实查 `5506c90f`）

### 1.1 节目音频基准（节目监视器播放与桌面离线导出共用 prepareAudio）

`packages/studio_media/lib/audio_pipeline.dart` 的 `mapProgramAudioSegmentStereoPcm`（`:43-199`）：

1. **优先级**：`:70-73` 先看 `segment['speedCurvePoints']`（非空即走曲线），否则 `:105` 看 `segment['timeMap']`。`speedCurvePoints` 由 `audio_mix_recipe.dart:87-99`（`officialClipGainForAudioSegment` → `speedCurveMapForClip`）写入，曲线片段的 `timeMap` 是平均速率 linear。
2. **曲线 varispeed**：`:98-103` 在 `wantPreservePitch == false` 时调用 `mapSpeedCurveStereoPcm`（`packages/studio_document/lib/audio_mix_recipe.dart:261-271` → 共享取样器 `mapSourceAtStereoPcm` `:229-259`）。
3. **分段 varispeed**：`:113-114` `retime.kind == 'piecewise'`，`:135-141` 在 `wantPreservePitch == false` 时调用 `mapRetimeStereoPcm`（`audio_mix_recipe.dart:189-226`）。
4. **取样算法（两者一致，均为最近邻，无线性插值）**：对目标帧 `i`，`local = Q.of(i, 48000)`，`u = min(local, duration)`（曲线为 `map.duration`，分段为 `map.duration`），`sourceOffset = sourceAt(u)`，`srcIndex = sampleIndex(sourceOffset, 48000, Rounding.tiesToEven)`；若 `srcIndex == srcFrames && srcFrames > 0` 则钳到 `srcFrames - 1`；仍越界则抛 `AUDIO_PCM_INVALID`；输出 `out[2i] = source[2·srcIndex]`、`out[2i+1] = source[2·srcIndex+1]`（立体声帧对整体搬运，不交换 L/R）。
5. **源窗**：解码窗口从 `sourceStart` 起、长度 `decodeSampleCount = sampleIndex(leafSourceDuration, 48000, tiesToEven)`（`product_shell_program_audio_evaluator.dart:147-151`），即映射索引相对片段源入点。原生 `sm_decode_audio` 固定输出 48 kHz 立体声（`native/studio_media/src/audio_io.inc:193`、`:245`），所以节目音频路径恒为 48 kHz。
6. **`pecReverse` / `pecFreeze`**：`:191-197` 在映射**之后**调用 `applyPecAudioRetimeStereoPcm`（`:12-35`）：`'reverse'` 按立体声帧对倒序（`destFrames <= 1` 不变）；`'silence'` 返回全新零填充。`wantPreservePitch = pecPreservePitch && pecAudioRetime != 'silence'`（`:67`），定格优先于倒放。
7. **`audio.gainDb` 曲线、推子、声像**：在映射后的目标时间轴上由混音阶段施加（片段本地时间），与变速映射正交。

### 1.2 混音页离线混音 / 两遍 LUFS（`packages/studio_editor_ui/lib/professional_workbench_controller.dart`）

- `evaluateTimelineMix()`（`:3303-3307`）、`runMixerTwoPassLufs()`（`:4060`，`:4069` 调用核心）与 `runMixerTwoPassLufsScheduled()`（`:4358`，`:4288` 调用核心）共用 `_evaluateTimelineMixCore`（`:3309`）。
- `:3501` **`if (preservePitch && document != null)`**：曲线与分段 `timeMap` 只在 `preservePitch == true` 时解析（`:3505` `doc.speedCurveMapForClip`，`:3515-3517` `rawTimeMap['kind'] == 'piecewise'` → `doc.RetimeMap.fromClipTimeMap`）。
- `:3543-3595` 曲线保调、`:3596-3650` 分段保调、`:3651-3679` 恒定速率保调，结果写入 `preservePitchStereo`。
- **分歧点 `:3720-3726`**：`preservePitchStereo == null` 时
  `sourceIndex = (sourceStart + (clipRetime.reverse ? (clipFrames - 1 - i) : i) * clip.rate).round()`。
  因此 `preservePitch == false` 时：
  - `studio.fx/speedCurve` 片段按 `clip.rate` 线性取样；`clip.rate` 来自 `professional_nle_adapter.dart:1086-1092` 读取的 `timeMap.rate`，曲线片段即**平均速率**，曲线形状完全丢失；
  - `piecewise` 片段同样按 `clip.rate` 线性取样，忽略全部节点；
  - 舍入用 Dart `double.round()`（半数远离零），与节目音频 `tiesToEven` 不同；倒放通过反向源索引实现（线性映射下与输出倒序等价）。
- 结果：混音页离线混音与两遍 LUFS 的响度分析、标准化增益对曲线/分段 varispeed 片段与节目监视器、桌面导出不一致；平均速率为 1 的曲线（如英雄时刻 `0.5x → 2.0x`）在混音页几乎按原速播放。

### 1.3 附带发现的既有差异（本切片不改，登记）

1. **恒定速率 varispeed 舍入**：混音页线性路径 `:3721-3725` 用浮点 `* clip.rate` + `.round()`，节目音频 `mapConstantRateStereoPcm`（`audio_mix_recipe.dart:146-183`）用有理数 + `tiesToEven`，半数边界可能差 1 个源样本。本切片只处理曲线与分段。
2. **44.1 kHz 混音页 PCM**：`mapSourceAtStereoPcm` / `mapRetimeStereoPcm` 把时间轴硬编码为 `Q.of(i, 48000)` 与 `sampleIndex(..., 48000, ...)`。节目音频恒为 48 kHz，无影响；但混音页 PCM 由宿主注入的 `pcmLoader` 决定，可为 44.1 kHz（既有混音页保调测试覆盖 44.1 kHz）。若在 44.1 kHz 直接调用这两个函数，时间轴会被按 48 kHz 解释而错位。见 §3.3 的处理。
3. **越界策略**：节目音频源索引越界抛 `AUDIO_PCM_INVALID`；混音页线性路径 `:3726` 越界 `continue`（该目标帧静音）。

---

## §2 目标、非目标、依赖与零 `dart:io` 边界

### 2.1 目标
1. `_evaluateTimelineMixCore` 在 `preservePitch == false` 时，对 `studio.fx/speedCurve` 片段按 `SpeedCurveMap.sourceAt`、对 `timeMap.kind == 'piecewise'` 片段按 `RetimeMap.sourceAt` 做与节目音频**同一算法**的最近邻 varispeed 取样（`tiesToEven`、末端钳位、立体声帧对搬运）。
2. 48 kHz 下与 `mapSpeedCurveStereoPcm` / `mapRetimeStereoPcm` 输出**逐样本一致**；44.1 kHz 下使用同一算法、以混音页实际采样率解释时间轴。
3. 平均速率为 1 的曲线与分段（英雄时刻类）同样生效，不受 `clip.rate == 1.0` 影响。
4. 与 `pecReverse`（映射后按帧对倒序）、`pecFreeze`（跳过片段，零贡献）、`audio.gainDb` 曲线、片段增益关键帧、轨道推子/声像保持正交。
5. 畸形曲线 / 分段 `timeMap` 在 `preservePitch == false` 时同样 Fail-Closed，不再静默退化为平均速率线性取样。
6. 两遍 LUFS（同步与后台调度）自动获得同一结果。

### 2.2 非目标
- 不改 `preservePitch == true` 的任何分支（曲线/分段/恒定 WSOLA 保调）。
- 不改恒定速率 varispeed 线性路径（§1.3 第 1 项）。
- 不改节目音频路径：`audio_pipeline.dart`、`audio_mix_recipe.dart`、`product_shell_program_audio_evaluator.dart` 零改动。
- 不改嵌套序列音频守卫（`NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`、`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）、`studio_nle_ops` 的 `PITCH_PRESERVE_RUNTIME_CLOSED`、Web 导出守卫、字幕链路。
- 不改任何 UI 文案、Widget Key、布局、Semantics（见 §5.3）。

### 2.3 依赖
- 仅使用 `studio_editor_ui` 已依赖的 `studio_document`（`doc.speedCurveMapForClip`、`doc.SpeedCurveMap`、`doc.RetimeMap`、`doc.Q`、`doc.sampleIndex`、`doc.Rounding.tiesToEven`）与 `dart:typed_data`（已导入）。零新依赖。

---

## §3 `_evaluateTimelineMixCore` 精确算法与接线

### 3.1 解析范围扩展（`:3499-3533`）

将 `:3501` 的条件由 `if (preservePitch && document != null)` 改为 `if (document != null)`，使曲线与分段 `timeMap` 在 `preservePitch == false` 时也被解析；其余解析逻辑、优先级与报错文案不变：

- 先 `speedCurve = doc.speedCurveMapForClip(document, docClip)`；`StudioException` → `writeFailure('片段 ${clip.id} 变速曲线配置非法（${e.code}）…')` 并 `return null`。
- `speedCurve == null` 且 `rawTimeMap is Map && rawTimeMap['kind'] != 'linear'`：
  - `kind == 'piecewise'` → `piecewiseRetime = doc.RetimeMap.fromClipTimeMap(docClip)`；`StudioException` → `writeFailure('片段 ${clip.id} 分段 timeMap 配置非法（${e.code}）…')` 并 `return null`。
  - 其他非 linear kind：`preservePitch == true` 保持现有 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED` 文案；`preservePitch == false` 时 `writeFailure('片段 ${clip.id} 变速不支持非分段线性 timeMap（RETIME_RENDER_NOT_IMPLEMENTED）')` 并 `return null`（与节目音频 `RetimeMap.fromClipTimeMap` 对未知 kind 抛 `RETIME_RENDER_NOT_IMPLEMENTED` 一致，Fail-Closed）。
- `clipRetime.freeze` 仍在 `:3498` 提前 `continue`，定格片段不解析曲线（零贡献，与节目音频映射后静音等价）。
- `document == null`（无已存储 NLE 文档）时无法得知曲线/分段，保持既有线性路径。
- **同步收紧分段保调分支 `:3596-3598` 门控（R2 必改）**：原代码依赖 `:3501` 的 `preservePitch` 过滤，因此 `:3596-3598` 仅写了 `if (mappedStereo == null && piecewiseRetime != null && clipFrames > 0)`。放宽 `:3501` 后必须同步改为 `if (preservePitch && mappedStereo == null && piecewiseRetime != null && clipFrames > 0)`，确保 `preservePitch == false` 的分段片段不会误入 WSOLA 保调分支，而是落入 §3.2 的新 varispeed 分支。

### 3.2 varispeed 分支（新增，位于 `:3650` 分段保调块之后、`:3651` 恒定速率保调块之前）

将原局部变量 `preservePitchStereo` 重命名为 `mappedStereo`（语义为「已按保调或曲线/分段 varispeed 映射好的目标立体声交错 PCM」），同步更新 `:3542`、`:3594`、`:3596`（同时加 `preservePitch &&` 门控）、`:3649`、`:3651`、`:3698` 及 `:3770-3774` 读取处。

```dart
if (mappedStereo == null &&
    !preservePitch &&
    clipFrames > 0 &&
    (speedCurve != null || piecewiseRetime != null)) {
  final doc.Q srcDuration =
      speedCurve?.sourceDuration ?? piecewiseRetime!.sourceDuration;
  final doc.Q duration = speedCurve?.duration ?? piecewiseRetime!.duration;
  final doc.Q Function(doc.Q) sourceAt =
      speedCurve != null ? speedCurve.sourceAt : piecewiseRetime!.sourceAt;
  final windowFrames = math.max(
    0,
    doc.sampleIndex(srcDuration, sampleRate, doc.Rounding.tiesToEven).toInt(),
  );
  try {
    if (windowFrames < 1) throw const StudioException('AUDIO_PCM_INVALID');
    final srcStartFrame = sourceStart.round(); // 与既有保调分支同一源窗提取
    final interleaved = Float32List(windowFrames * 2);
    final leftPlane = buffer.planes[0];
    final rightPlane =
        buffer.planes.length > 1 ? buffer.planes[1] : buffer.planes[0];
    for (var s = 0; s < windowFrames; s++) {
      final idx = srcStartFrame + s;
      if (idx >= 0 && idx < buffer.frames) {
        interleaved[s * 2] = leftPlane[idx];
        interleaved[s * 2 + 1] = rightPlane[idx];
      }
    }
    var mapped = _mapSourceAtStereoPcmAtRate(
      source: interleaved,
      destFrames: clipFrames,
      duration: duration,
      sourceAt: sourceAt,
      sampleRate: sampleRate,
    );
    if (clipRetime.reverse && clipFrames > 1) {
      final rev = Float32List(clipFrames * 2);
      for (var k = 0; k < clipFrames; k++) {
        final mirror = clipFrames - 1 - k;
        rev[k * 2] = mapped[mirror * 2];
        rev[k * 2 + 1] = mapped[mirror * 2 + 1];
      }
      mapped = rev;
    }
    mappedStereo = mapped;
  } on StudioException catch (e) {
    writeFailure(
      '片段 ${clip.id} 变速曲线/分段 timeMap 音频映射失败（${e.code}）'
      '${e.path.isEmpty ? '' : '：${e.path}'}',
    );
    return null;
  }
}
```

要点：
1. **优先级** `speedCurve` > `piecewise` > 线性：解析阶段已保证 `speedCurve != null` 时 `piecewiseRetime == null`（`:3512`），与 `audio_pipeline.dart:73/:105` 一致。
2. **`preservePitch == true`**：新分支条件含 `!preservePitch`，既有三个保调分支完全不变。
3. **`preservePitch == false` 且无曲线/分段**：`mappedStereo` 仍为 `null`，走 `:3720-3726` 既有线性路径，逐样本不变。
4. **源窗**：与既有曲线/分段保调分支相同，长度取 `sampleIndex(sourceDuration, sampleRate, tiesToEven)`，起点 `sourceStart.round()`，单声道复制到右声道，越出缓冲的源帧保持 0（既有行为）。节目音频源窗长度为 `sampleIndex(leafSourceDuration, 48000, tiesToEven)`，曲线片段 `sourceDuration == sourceRange.duration`（`speed_curve.dart:575-576` 校验），分段同理，因此 48 kHz 下源窗一致。
5. **单声道 `AudioBuffer`**：提取时 `rightPlane = planes[0]`，映射后 `:3770-3774` 按 `ch == 0 → L`、`ch >= 1 → R` 写入，单声道自然复制到双声道；输出声道数 `channels = max(2, 首个已加载 PCM 的声道数)`（`:3469`）。
6. **`pecReverse`**：映射完成后按立体声帧对倒序，`clipFrames > 1` 才倒序，与 `applyPecAudioRetimeStereoPcm` 一致；不交换 L/R。
7. **`pecFreeze`**：`:3498` 已跳过，零贡献。
8. **`audio.gainDb` 曲线 / 片段增益关键帧 / 推子 / 声像**：`:3728-3784` 在目标时间轴逐帧施加，读取 `mappedStereo[i*2(+1)]`，无需改动；倒放不反转增益曲线，与节目音频一致。
9. **平均速率 == 1**：新分支不以 `clip.rate` 或 `usePreservePitch`（`:3539-3541`）为门控，英雄时刻类曲线与「各段速率不同但总源时长 == 时间线时长」的分段均生效。

### 3.3 采样率感知的最近邻取样器（controller 内私有顶层函数）

不修改 `studio_document`，在 `professional_workbench_controller.dart` 内新增私有函数，逐行复刻 `mapSourceAtStereoPcm`（`audio_mix_recipe.dart:229-259`），仅把硬编码 `48000` 换成参数 `sampleRate`：

```dart
Float32List _mapSourceAtStereoPcmAtRate({
  required Float32List source,
  required int destFrames,
  required doc.Q duration,
  required doc.Q Function(doc.Q u) sourceAt,
  required int sampleRate,
}) {
  if (sampleRate < 1 || destFrames < 1 || source.length % 2 != 0) {
    throw const StudioException('AUDIO_PCM_INVALID');
  }
  final srcFrames = source.length ~/ 2;
  final out = Float32List(destFrames * 2);
  for (var i = 0; i < destFrames; i++) {
    final local = doc.Q.of(i, sampleRate);
    final u = local > duration ? duration : local;
    final sourceOffset = sourceAt(u);
    var srcIndex =
        doc.sampleIndex(sourceOffset, sampleRate, doc.Rounding.tiesToEven).toInt();
    if (srcIndex == srcFrames && srcFrames > 0) srcIndex = srcFrames - 1;
    if (srcIndex < 0 || srcIndex >= srcFrames) {
      throw const StudioException('AUDIO_PCM_INVALID');
    }
    out[i * 2] = source[srcIndex * 2];
    out[i * 2 + 1] = source[srcIndex * 2 + 1];
  }
  return out;
}
```

- `sampleRate == 48000` 时与 `mapSourceAtStereoPcm` 完全相同，因此与 `mapSpeedCurveStereoPcm`（曲线）和 `mapRetimeStereoPcm`（分段，非 linear 分支）逐样本一致。
- `sampleRate == 44100` 时按 44.1 kHz 解释目标时间与源偏移，避免 §1.3 第 2 项错位。
- 选型定案（R2）：保持 controller 内私有 `_mapSourceAtStereoPcmAtRate` 方案（音频首推，字幕导出与跨端均认可），零改动 `studio_document` 且 T1/T2 在 48 kHz 下直接与 `doc.mapSpeedCurveStereoPcm` / `doc.mapRetimeStereoPcm` 做逐样本交叉验证，无漂移风险。

### 3.4 两遍 LUFS

`runMixerTwoPassLufs` 与 `runMixerTwoPassLufsScheduled` 都经 `_evaluateTimelineMixCore` 取得混音 PCM，自动获得对齐后的曲线/分段 varispeed 结果；畸形配置时核心返回 `null`，LUFS 按既有失败路径记录说明。

---

## §4 Fail-Closed 守卫矩阵

| 场景 | 现网（`preservePitch == false`） | R2 后 |
| --- | --- | --- |
| 合法 `studio.fx/speedCurve`，未开保调 | 按平均速率线性取样（分歧） | 曲线最近邻 varispeed，48 kHz 与节目音频逐样本一致 |
| 合法 `piecewise`，未开保调 | 按 `clip.rate` 线性取样（分歧） | 分段最近邻 varispeed，48 kHz 与节目音频逐样本一致 |
| 曲线 + 保调 / 分段 + 保调 | 逐段 WSOLA | **不变** |
| 恒定速率 linear，未开保调 | 线性路径 | **不变** |
| 畸形曲线参数（`requireClosedSpeedCurveParameters` 失败、重复曲线 `UNSUPPORTED_EDIT_TECHNIQUE`） | 未解析，静默线性取样 | `writeFailure('… 变速曲线配置非法（code）')`，返回 `null` |
| 畸形 `piecewise`（节点不足、非单调、端点不符、非 linear 插值） | 未解析，静默线性取样 | `writeFailure('… 分段 timeMap 配置非法（code）')`，返回 `null` |
| 其他非 linear `timeMap` kind，未开保调 | 线性取样 | `writeFailure('… RETIME_RENDER_NOT_IMPLEMENTED')`，返回 `null` |
| 映射越界 / 源窗为空（`AUDIO_PCM_INVALID`） | 不适用 | `writeFailure('… 音频映射失败（AUDIO_PCM_INVALID）')`，返回 `null` |
| `pecFreeze`（含叠加曲线/分段） | 跳过片段 | **不变**（零贡献） |
| `pecReverse` | 线性反向索引 | 映射后帧对倒序 |
| `CLIP_RETIME_INVALID`（倒放/定格/保调配置非法、链接组冲突） | 失败 | **不变** |
| 嵌套序列非线性音频 / 嵌套保调 | 节目音频拒绝 | **不变**（混音页不展开嵌套） |
| 无 PCM 加载器 / 采样率不一致 / 缺 PCM | 失败 | **不变** |

---

## §5 验证矩阵（T1–T7）

新增测试文件 `packages/studio_editor_ui/test/group_b_pec_mixer_varispeed_curve_piecewise_20261231_test.dart`，沿用 `group_b_pec_preserve_pitch_20261231_test.dart` 的夹具写法（`DesktopWorkbenchSession`、`professionalPanelPreview['nleDocument']` 注入曲线/分段、`c.pcm['clip-a1']` 注入正弦 PCM）。

| 编号 | 包 | 内容 | 判定 |
| --- | --- | --- | --- |
| T1 | `studio_editor_ui` | `studio.fx/speedCurve` + `preservePitch == false`：缓入加速、子弹时间、英雄时刻（平均速率 == 1，`0.5x → 2.0x`）及非零 `sourceInUs` 偏移，48 kHz 与 44.1 kHz | 48 kHz 与 `doc.mapSpeedCurveStereoPcm` 逐样本相等；44.1 kHz 与按 44.1 kHz 计算的参考最近邻逐样本相等；英雄时刻结果与「按平均速率线性取样」的旧结果明显不同 |
| T2 | `studio_editor_ui` | `piecewise` + `preservePitch == false`：平均速率 == 1（`0.5x → 2.0x`）与平均速率 != 1（`1.0x → 3.0x`）及非零 `sourceInUs` 偏移，48 kHz 与 44.1 kHz | 48 kHz 与 `doc.mapRetimeStereoPcm` 逐样本相等；44.1 kHz 与采样率感知参考相等 |
| T3 | `studio_editor_ui` | 曲线/分段 + `pecReverse`（含单声道 PCM 复制到右声道） | 等于正向映射结果按立体声帧对倒序，L/R 不交换；单声道左右相等 |
| T4 | `studio_editor_ui` | 曲线/分段 + `pecFreeze`（叠加 `pecReverse`） | 片段区间全零 |
| T5 | `studio_editor_ui` | 曲线/分段 + `audio.gainDb` 曲线与轨道推子/声像 | 等于映射结果逐帧乘以同一增益/声像系数；倒放时增益曲线保持正向 |
| T6 | `studio_editor_ui` | `runMixerTwoPassLufs` 与 `runMixerTwoPassLufsScheduled`：曲线/分段 varispeed 片段；畸形曲线、畸形分段、未知非 linear kind | LUFS 成功且分析基于对齐后的混音；畸形配置 `evaluateTimelineMix()` 返回 `null` 且 `timelineMixNote` 含对应错误码 |
| T7 | 回归 | `group_b_pec_preserve_pitch_20261231_test.dart`、`group_b_audio_pec_20261228_test.dart`、`group_b_pec_audio_reverse_freeze_20261231_test.dart`、`capability_d5_audio_20261228_test.dart`、`group_a_mixer_two_pass_lufs_task_center_20261231_test.dart`、`u3_workbench_coverage_and_bypass_guard_20261224_test.dart`；`flutter analyze` | 全部通过；静态分析 0 新增问题；零 `dart:io` |

### 5.3 UI 诚实文案与既有断言

- `professional_workbench_panels.dart:683`（`d3-motion-curve-banner`）、`:709`（`d3-preserve-pitch-note`）、`:1044`（混音页试听说明）与 `motion_fx_inspector_panel.dart:113` 均未声称混音页曲线/分段 varispeed 的行为，也未声称其与节目音频不一致；本切片修复后它们不产生新的不实表述，**零文案改动**，因此 `group_b_pec_adjustment_layer`、`group_b_pec_audio_reverse_freeze:188` 等整串断言不受影响。
- 既有测试中没有断言曲线/分段 varispeed 在混音页按平均速率线性取样的用例（已检索 `evaluateTimelineMix` 相关测试），预期零回归。

---

## §6 改动文件与回滚

### 6.1 文件清单

1. `packages/studio_editor_ui/lib/professional_workbench_controller.dart` — 解析条件扩展、收紧分段保调分支 `:3596` `preservePitch` 门控、重命名 `mappedStereo`、新增 varispeed 分支、新增私有 `_mapSourceAtStereoPcmAtRate`（含 `sampleRate < 1` 守卫）。
2. `packages/studio_editor_ui/test/group_b_pec_mixer_varispeed_curve_piecewise_20261231_test.dart` — 新增 T1–T6。

共 2 个文件。`studio_document`、`studio_media`、`studio_audio_dsp`、`studio_sdk`、UI 面板、`pubspec.yaml` 零改动。

### 6.2 回滚

按提交逆序 `git revert` 本切片提交即可恢复现网行为；不涉及 schema、持久化数据或依赖变更，无迁移。
