# 组 B #1（PEC）与组 B #3（音频）：`studio.fx/speedCurve` 变速曲线纯 Dart WSOLA 变速保调规划（R2）

- **日期**：2026-12-31
- **基线提交**：`origin/feat/studio-foundation-20261125` @ `7ef1a153b05a8af668545617afb8cd881f5036c0`（`origin/main` = `5b753f0d`，不合入）
- **规划文件**：`docs/plans/2026-12-31-group-b-pec-speed-curve-preserve-pitch-r2.md`（修订自 R1 `631de76f`）
- **审核状态**：R2 待四方复核（须经字幕导出、音频、跨端、美术设计 **4/4 同意** 后方可编码）。已全量闭合 R1 音频与跨端必改项（二次误差公式 `sqrt(8 * err * sr * L / ds)`、慢速区间源窗下限 `effectiveMinFrames` 与后置合并保护防 WSOLA 退化）及四方全部非阻塞提醒（多点恒速收敛单段、`minFrames` 偶校验、44.1 kHz 覆盖、`:3498` 行号与命名参数笔误、`motion_fx_inspector_panel.dart:113` 去重「变速」、390×844/1280×800 零溢出回归与 §2.1.3 节目音频界定）。
- **多账号防撞车核对**：已 `git fetch` 并核对 `7ef1a153` 处 `docs/plans/HANDOFF.md`。另一个 bot 账号主攻 M/X/A/C 商业化 UI polish、快捷键（`professional_keymaps.dart` / `desktop_interaction.dart`）、预览画布变换引导（`preview_transform_handle_overlay.dart`）、UndoHistoryPanel、Agent 标记、归档重连（`offline_media_relink_panel.dart`）、A35（`inspector_audio_gain_keyframe_controls.dart`）、检视器滑块撤销合并（`studio_workbench_inspector.dart`）、C37（`caption_batch_diagnostics_panel.dart`）、X38（`compute_live_failover_runner.dart`）、多皮肤令牌与 i18n。本切片只改 `studio_document/lib/speed_curve.dart`、`studio_media/lib/audio_pipeline.dart`、`studio_editor_ui` 的 `professional_workbench_controller.dart`（仅 `_evaluateTimelineMixCore` 保调分支）、`professional_workbench_panels.dart`（仅 3 处文案）、`motion_fx_inspector_panel.dart`（仅 1 处 badge 文案）及对应测试，**与对方认领文件零重叠**。`workbench_session.dart`、`desktop_workbench_shell.dart`、`studio_desktop_shell_app.dart` 一律不改。

---

## §1 背景与现网缺口（基于 `7ef1a153` 逐行核对）

已闭环：恒定速率保调（`5ba35588`..`1885dfe3`）、分段线性 `timeMap.kind == 'piecewise'` 保调（`6ec25273`..`f7b2093e`）。现网对 `studio.fx/speedCurve`（剪映式曲线变速：蒙太奇快切 / 英雄时刻 / 子弹时间 / 缓入加速 / 高潮减速）叠加「变速保调」仍**显式拒绝**，创作者打开开关后节目音频与混音页直接失败。

### 1.1 曲线模型的真实数学语义（消除「Bezier」歧义）

`packages/studio_document/lib/speed_curve.dart`：
- `SpeedCurvePoint`（`:95-106`）：`(u, rate)`，JSON 键为 **`'u'`** 与 `'rate'`（`toJson` `:100`）。
- `SpeedCurveMap`（`:108`）：控制点之间**速率对时间线性插值**，因此源位置是时间的**二次函数**（`:135-168` `sourceAt`）：
  `v(u) = v_i + du·s_i + du²·(s_{i+1} − s_i) / (2·Δu_i)`；`ds == 0` 时退化为精确线性 `v_i + du·s_i`。
- `duration`（`:130`）= 末点 `u`；`sourceDuration`（`:131`）；`averageRate`（`:132`）。
- 速率范围 `[1/4, 4]`，全部 `> 0`，曲线**严格单调递增**，不存在曲线内倒放/定格。
- `speedCurveMapForClip`（`:306`）只承认 `studio.fx/speedCurve@1.0.0`、clip 归属、无 extensions/keyframes、`enabled != false` 的效果。
- 写入曲线时 `edit_algebra.dart:1467-1471` 把片段 `timeMap` 写成 `{'kind':'linear','rate': averageRate}`，所以工作台 `WorkbenchClip.rate`（`professional_nle_adapter.dart:1086-1092`）= 平均速率。

它不是三次 Bezier；剪映预设在本产品中以「分段线性速率折线」表达（`inspector_speed_curve_editor.dart:82-118`）。本规划按现网二次映射做微段量化，不引入新的曲线系数。

### 1.2 现网阻塞点（精确文件与行号）

1. **`packages/studio_media/lib/audio_pipeline.dart:70-75`**：`speedCurvePoints` 非空且 `wantPreservePitch` 时直接抛 `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED`；`:76-84` 未开保调时走 `mapSpeedCurveStereoPcm`（`audio_mix_recipe.dart:261`，逐样本最近邻 varispeed，音调随速率变化）。
2. **同文件 `:122-127`**：非 linear 且非 piecewise 的 `timeMap` 在保调时仍抛同一码（本轮保持）。
3. **`packages/studio_editor_ui/lib/professional_workbench_controller.dart:3500-3509`**：`_evaluateTimelineMixCore` 在 `preservePitch && document != null` 时，`speedCurveMapForClip(...) != null` 即 `writeFailure(... CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED)` 并返回 `null`（混音页与双遍 LUFS 整体失败）。
4. **UI 诚实文案**：`professional_workbench_panels.dart:671`（开关标题）、`:683`（`d3-motion-curve-banner`）、`:709`（`d3-preserve-pitch-note`）。`motion_fx_inspector_panel.dart:113`（badge）只写「恒定速率与分段 timeMap」，未提曲线。
5. **节目音频链路**：`product_shell_program_audio_evaluator.dart:91` 调 `planProductShellProgramAudioRetime`（`:433`），`:191/:232` 展开 `nestedAudioSegmentFields`（`nest_render_projection.dart:170`）；非嵌套分支转 `officialClipGainForAudioSegment`（`audio_mix_recipe.dart:75`），`:96-99` 已把 `speedCurvePoints`（键 `'u'`）写入 segment。因此 **SDK 与 `studio_document` 的 segment 组装无需改动**，只需在 `audio_pipeline.dart` 消费。

### 1.3 附带发现（不在本切片，登记为后续缺口）

`_evaluateTimelineMixCore` 在 `preservePitch == false` 时按 `clip.rate` 线性取样（`:3662-3667`），而曲线片段的 `clip.rate` 是平均速率；分段 `piecewise` 在未开保调时同样按 `clip.rate`。因此**混音页离线求值 / 双遍 LUFS 分析**对曲线与分段片段不等于节目监视器与导出的曲线映射。节目监视器播放走 `programAudioEvaluator`（与导出共用 prepareAudio），不受影响。建议作为后续独立切片「混音页曲线/分段 varispeed 对齐」。

---

## §2 目标、非目标、依赖与零 `dart:io` 边界

### 2.1 目标
1. `speedCurvePoints` 非空且 `pecPreservePitch == true` 时，用纯 Dart、确定性的**微段量化 + 逐段 WSOLA** 输出保调音频，节目音频（监视器播放与桌面导出共用）与混音页 / 双遍 LUFS 使用**同一个** `SpeedCurveMap.toFrameSegments` 量化结果。
2. 与 `pecReverse`（先正向保调，再按立体声帧对倒序）和 `pecFreeze` / `'silence'`（全新零填充）保持正交。
3. 曲线各点速率相同（含 ≥ 3 个等速控制点的恒速曲线）时，在**节目音频路径**（`audio_pipeline` / T3）与现有恒定速率 WSOLA 路径**逐样本一致**（注：混音页恒定速率路径用 `:3535` 浮点 `clipFrames * clip.rate`，而曲线路径用精确 `sourceDuration`，二者偶有 1 帧窗口舍入差，因此逐样本一致严格界定在节目音频路径）。
4. 同步 4 处 UI 文案与 controller 报错文案，并同步既有测试断言；不改 Widget Key、布局、Semantics。

### 2.2 非目标
- 不开放文档级 `RateStretch(preservePitch: true)`：`packages/studio_nle_ops/lib/src/engine.dart:323-324` 的 `PITCH_PRESERVE_RUNTIME_CLOSED` 零改动。
- 不改 `preservePitch == false` 的 varispeed 路径（含 §1.3 混音页问题）。
- 不开放嵌套序列内曲线音频（`nest_render_projection.dart:525-529, 942-946` 的 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED` 保持）、嵌套保调（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）与原生转场端点倒放/定格/保调（`CLIP_RETIME_TRANSITION_UNSUPPORTED`）。曲线与转场在编辑期本就互斥。
- 不改 Web 导出视频守卫、字幕链路、schema、`pubspec.yaml`。
- 不改 `studio_audio_dsp` 的 `wsolaTimeScalePiecewiseStereoPcm`（直接复用）。

### 2.3 依赖
- 零新增依赖、零 `dart:io`：`speed_curve.dart` 已 `import 'time.dart'`（`Q`、`sampleIndex`、`Rounding`）；`studio_media` 与 `studio_editor_ui` 已依赖 `studio_document` 与 `studio_audio_dsp`；`wsola_time_scale.dart` 已由 `studio_audio_dsp.dart:75` 导出。

---

## §3 算法设计

### 3.1 唯一事实源：`SpeedCurveMap.toFrameSegments`（新增于 `speed_curve.dart`，紧随 `sourceAt`/`invert` 之后）

```dart
List<({int srcStartFrame, int srcEndFrame, int destStartFrame, int destEndFrame})>
toFrameSegments({
  required int srcFrames,
  required int destFrames,
  required int sampleRate,
  double maxTimingErrorSeconds = 0.002,
});
```

返回记录类型与 `RetimeMap.toFrameSegments`（`retime.dart:217`）完全一致，调用方可原样包装为 `WsolaPiecewiseSegment`。

**步骤**
1. `destFrames <= 0 || srcFrames <= 0 || sampleRate <= 0` → 返回 `const []`。
2. **任意点数全恒速单段收敛**：若 `points.every((p) => p.rate == points.first.rate)`，直接返回单段 `[(srcStartFrame: 0, srcEndFrame: srcFrames, destStartFrame: 0, destEndFrame: destFrames)]`（任意 ≥ 2 点的恒速曲线均不产生冗余控制点边界，不引入 5 ms 交叉淡化）。对一般曲线，先折叠中间冗余恒速控制点：若 `points[i-1].rate == points[i].rate && points[i].rate == points[i+1].rate`，跳过 `points[i]`，得到有效控制点序列 `effPoints`。
3. 常量（与 `wsola_time_scale.dart:55-57` 窗长规则完全同步）：
   - `nominalFrames = (sampleRate * 0.040).round()`（48 kHz 下 1920，44.1 kHz 下 1764）：目标微段时长 40 ms。
   - `minFrames = (sampleRate * 0.020).round()`；若 `minFrames < 2` 取 `2`；若 `minFrames.isOdd` 则 `minFrames += 1`（48 kHz 下 960，44.1 kHz 下 882）：精确对齐 WSOLA 窗长 `N`（`wsola_time_scale.dart:62` 在 `srcFrames < N || destFrames < N` 时退化为不保调线性重采样）。
4. 控制点目标帧：`D_i = sampleIndex(effPoints[i].u, sampleRate, tiesToEven)`，并依次 `clamp(D_{i-1}, destFrames)`；`D_0 = 0`，`D_last = destFrames`。
5. 对每个有效控制区间 `i`（`L = D_{i+1} − D_i`，`minRate = min(rate_i, rate_{i+1})`）：
   - `L <= 0`：不产生边界。
   - **慢速区间源窗下限**：`effectiveMinFrames = minRate < 1.0 ? (minFrames / minRate).ceil() : minFrames`（如 `0.5x` 至少 40 ms、`0.25x` 至少 80 ms），确保慢速微段同时满足 `destLen >= minFrames` 与 `srcLen >= minFrames`，彻底避免命中 `wsola_time_scale.dart:62` 线性回退。
   - `ds = |rate_{i+1} − rate_i|`（double）。`ds == 0`（恒速区间）或 `L <= effectiveMinFrames`：不再细分。
   - **二次曲线精确时间偏差上界**：区间 `[u_i, u_{i+1}]` 时长 `Δu_i = L / sampleRate`，二阶导 `v''(u) = ds / Δu_i`；单个时长 `Δt` 的微段内，二次曲线与弦的最大时间偏差为 `(ds / Δu_i) · (Δt)² / 8` 秒。令其 `<= maxTimingErrorSeconds`，反解微段帧数上限：
     `errFrames = math.sqrt(8.0 * maxTimingErrorSeconds * sampleRate * L / ds).floor()`；
     `step = math.max(effectiveMinFrames, math.min(nominalFrames, errFrames))`
     （当慢速源窗下限或 20 ms 窗长与 2 ms 误差目标冲突时，优先保证 WSOLA 源/目标双窗生效、保调不退化，残余偏差由 §9 如实披露）。
   - `n = (L + step - 1) ~/ step`，再 `n = math.min(n, math.max(1, L ~/ effectiveMinFrames))`，保证每片目标长 `>= effectiveMinFrames`（进而源长 `>= minFrames`）。
   - 内部边界 `D_i + ((2 * j * L + n) ~/ (2 * n))`，`j = 1..n−1`。
6. 去重相邻相同目标边界，得到 `destB[0..K]`，`destB[0] = 0`，`destB[K] = destFrames`。
7. 源边界：`srcB[0] = 0`，`srcB[K] = srcFrames`；内部 `u = Q.of(destB[k], sampleRate)`，若 `u > duration` 取 `duration`；
   `srcB[k] = sampleIndex(sourceAt(u), sampleRate, tiesToEven).clamp(srcB[k−1], srcFrames)`。
8. **后置双窗兜底合并（处理短控制区间或边界 1 帧舍入）**：若 `srcFrames >= minFrames && destFrames >= minFrames` 且当前段数 `> 1`，检查是否存在任一段满足 `(srcEnd - srcStart) < minFrames || (destEnd - destStart) < minFrames`；若有，将其与相邻段中**目标帧长较短的一侧**合并（仅一侧相邻则与该侧合并），循环直至全部微段均满足 `srcLen >= minFrames && destLen >= minFrames` 或仅剩 1 段。由此保证：**只要片段自身源/目标时长均 ≥ 20 ms，零微段退化为线性重采样**。
9. 输出 `K'` 段 `(srcStartFrame, srcEndFrame, destStartFrame, destEndFrame)`，目标区间连续覆盖 `[0, destFrames)`，源区间单调且落在 `[0, srcFrames]`。

**性质**
- 全部控制点速率相同（任意点数）⇒ 步骤 2 直接产出单段 ⇒ `wsolaTimeScalePiecewiseStereoPcm` 的 `active.length == 1` 分支切整段并委派 `wsolaTimeScaleStereoPcm`（或等长直通），在节目音频路径与恒定速率路径逐样本一致。
- 段边界严格落在真实曲线 `sourceAt` 上，累计时长不漂移；段内用恒定速率近似二次曲线。
- 速率在 `[0.25, 4]`，相邻微段速率差小，5 ms 对称升余弦交叉淡化足以消除段界不连续。

### 3.2 复用逐段 WSOLA
直接调用现有 `wsolaTimeScalePiecewiseStereoPcm(source: ..., destFrames: ..., sampleRate: ..., segments: ...)`（`wsola_time_scale.dart:192`，命名参数）：单段退化切片、`< 20 ms` 线性回退、`< 4` 帧 `L ~/ 4 == 0` 硬拼接、源上下文不足时收缩交叉淡化，全部沿用，不改 DSP。

### 3.3 与倒放 / 定格的正交
- 导出 / 节目播放：`audio_pipeline.dart:171-176` 在映射之后调用 `applyPecAudioRetimeStereoPcm`；`'silence'` 时 `wantPreservePitch` 为 false（`:66`），定格仍输出静音。
- 混音页：沿用分段分支的做法，保调结果生成后若 `clipRetime.reverse && clipFrames > 1` 再按帧对倒序；`clipRetime.freeze` 在 `:3498` 已 `continue`。

---

## §4 管线接线

### 4.1 `packages/studio_media/lib/audio_pipeline.dart`（`:70-84`）
将 `:73-75` 的抛错替换为：
```dart
if (wantPreservePitch) {
  final frameSegments = curve.toFrameSegments(
    srcFrames: pcm.length ~/ 2,
    destFrames: destFrames,
    sampleRate: sampleRate,
  );
  pcm = wsolaTimeScalePiecewiseStereoPcm(
    source: pcm,
    destFrames: destFrames,
    sampleRate: sampleRate,
    segments: [for (final s in frameSegments) WsolaPiecewiseSegment(...)],
  );
} else {
  pcm = mapSpeedCurveStereoPcm(...); // 原样
}
```
`curve` 的构造（`:76-80`）提前到分支之前。`speedCurvePoints` 优先于 `timeMap` 的既有顺序不变（曲线片段的 `timeMap` 是平均速率 linear）。`destFrames < 1` 时沿用后续混音的 `AUDIO_SEGMENT_RANGE` 校验；`toFrameSegments` 返回空且 `destFrames > 0` 时 piecewise 引擎返回零填充。

### 4.2 `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart` 与 `nest_render_projection.dart`
**零代码改动**。`pecPreservePitch` 已随 segment 传递（`:190/:231`），`speedCurvePoints` 已由 `officialClipGainForAudioSegment` 写入。只新增 SDK 端到端测试。

### 4.3 `professional_workbench_controller.dart` `_evaluateTimelineMixCore`
1. `:3500-3509`：把 `hasSpeedCurve` 命中时的 `writeFailure` 改为记录 `speedCurve = doc.speedCurveMapForClip(document, docClip)`，不返回。曲线解析抛 `StudioException` 时 `writeFailure('片段 ${clip.id} 变速曲线配置非法（${e.code}）...')` 并返回 `null`。
2. `:3511-3527` 的非 linear `timeMap` 判定保持；但当 `speedCurve != null` 时跳过 `timeMap` 的 piecewise 解析（曲线优先，与 `audio_pipeline` 顺序一致；曲线片段 `timeMap` 恒为 linear）。
3. 在 `:3539` `Float32List? preservePitchStereo;` 之后、`:3540` 分段分支之前新增曲线分支：
   - 条件：`speedCurve != null && preservePitch && clipFrames > 0`（**不受** `:3536-3538` `usePreservePitch` 的平均速率门控约束，平均速率为 1 的曲线如「英雄时刻」也必须处理）。
   - `scSrcWindowFrames = sampleIndex(speedCurve.sourceDuration, sampleRate, tiesToEven)`；按分段分支 `:3546-3556` 同样方式从 `buffer.planes` 以 `sourceStart.round()` 起交错拷贝，越界补 0。
   - `speedCurve.toFrameSegments(srcFrames: scSrcWindowFrames, destFrames: clipFrames, sampleRate: sampleRate)` → `wsolaTimeScalePiecewiseStereoPcm` → 倒序处理 → 赋给 `preservePitchStereo`。
4. `:3540` 分段分支条件追加 `preservePitchStereo == null &&`；`:3593` 恒定速率块已有 `preservePitchStereo == null &&` 守卫，保持。
5. `:3662` 之后读取 `preservePitchStereo` 的逻辑不变。
6. `:3524` 非分段非 linear `timeMap` 的报错文案改为「片段 X 变速保调不支持非分段线性 timeMap（CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED）」。
7. `runMixerTwoPassLufs` 复用 `_evaluateTimelineMixCore`，自动一致。

---

## §5 Fail-Closed 守卫矩阵（零放宽）

| 场景 | 现网 | 本轮 |
| --- | --- | --- |
| 顶层曲线 + 保调（节目音频 / 导出 / 混音 / LUFS） | 拒绝 | **接入微段 WSOLA** |
| 曲线 + 保调 + 倒放 | 拒绝 | 正向保调后帧对倒序 |
| 曲线 + 保调 + 定格 | 静音 | 静音（不变） |
| 非 linear 非 piecewise `timeMap` + 保调 | `CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED` | 不变 |
| 嵌套序列内曲线音频 | `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED` | 不变 |
| 嵌套路径保调 | `NEST_SNAPSHOT_EFFECT_UNSUPPORTED` | 不变 |
| 转场端点倒放/定格/保调 | `CLIP_RETIME_TRANSITION_UNSUPPORTED` | 不变 |
| 非 bool `pecPreservePitch` | `CLIP_RETIME_INVALID` | 不变 |
| 非法曲线点（点数、范围、单调性） | `UNSUPPORTED_EDIT_TECHNIQUE` | 不变（解析阶段） |
| 文档级 RateStretch 保调 | `PITCH_PRESERVE_RUNTIME_CLOSED` | 不变 |

---

## §6 UI 诚实文案与既有测试断言同步

### 6.1 源码文案（4 处）
1. `professional_workbench_panels.dart:671`：`'变速保调（该片段节目音频，恒定速率与分段 timeMap）'` → `'变速保调（该片段节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线）'`
2. `:683` `d3-motion-curve-banner`：`恒定速率与分段 timeMap 变速保调已接入该片段节目音频（studio.fx/speedCurve 变速曲线保调显式拒绝；` → `恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频（`，其后「原生转场…」原文保留。
3. `:709` `d3-preserve-pitch-note`：`studio.fx/speedCurve 变速曲线显式拒绝；` → `studio.fx/speedCurve 变速曲线按约 40 ms（不短于 20 ms，慢速区间按速率自适应拉长以满足 20 ms WSOLA 源窗下限）的微段量化后逐段 WSOLA，段边界 5 ms 淡入淡出衔接；`；并将既有「短于 20 ms 的极短片段…」更新为明确披露片段本身源或目标时长不足 20 ms 时走线性重采样（不保调），并补「曲线微段内部相对真实曲线的时间偏差目标不超过 2 ms，慢速或速率变化极快的区间可能略大。」
4. `motion_fx_inspector_panel.dart:113`：`恒定速率与分段 timeMap 变速保调已接入该片段节目音频` → `恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频`（去除 R1 重复的「变速」二字，§6.2 对应 4 处 badge 测试断言同步对齐）。

### 6.2 既有测试断言
| 文件 | 行 | 处理 |
| --- | --- | --- |
| `packages/studio_editor_ui/test/capability_d3_motion_mask_20261228_test.dart` | `:144` | 同步开关标题 |
| `packages/studio_editor_ui/test/group_b_pec_preserve_pitch_20261231_test.dart` | `:386`, `:389`, `:394` | 同步开关标题、note、banner |
| 同上 | `:290-321` | 曲线 + 保调由「期望失败」改为「期望成功且非静音」，并与节目音频路径逐样本比对 |
| `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart` | `:140`, `:148` | 同步 banner、badge |
| `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart` | `:188`, `:194` | 同步 banner、badge |
| `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart` | `:129`, `:137` | 同步 banner、badge |
| `packages/studio_editor_ui/test/motion_fx_inspector_panel_m30_20261226_test.dart` | `:83` | 同步 badge |
| `packages/studio_media/test/clip_preserve_pitch_audio_pcm_20261231_test.dart` | `:138-158`, `:242-263` | 由期望抛错改为期望成功；**注意现有 fixture 用 `'t'` 键，而 `SpeedCurvePoint.fromJson` 读 `'u'`，改为成功路径时必须改成 `'u'`**，否则解析失败 |

编码前再 `rg` 一次全仓，确认没有遗漏的文案断言。

---

## §7 验证矩阵（T1–T10）

| 编号 | 层级 | 用例 | 断言 |
| --- | --- | --- | --- |
| T1 | `studio_document` | `toFrameSegments` 基本性质：覆盖连续、源单调、端点固定；2 点与 3+ 点全恒速曲线均只返回 1 段；`destFrames<=0`/`srcFrames<=0` 返回空 | 结构相等 |
| T2 | `studio_document` | 五个预设（缓入加速、高潮减速、蒙太奇快切、英雄时刻、子弹时间）与持续低速曲线 `0.25 -> 0.3 -> 0.25` 在 4 s 片段上（分别测 **48 kHz** 与 **44.1 kHz**）：**全部微段同时满足 `destLen >= minFrames` 且 `srcLen >= minFrames`**（48 kHz ≥ 960，44.1 kHz ≥ 882），零 WSOLA 线性退化；短控制区间被后置合并兜底；边界源位置等于 `sampleIndex(sourceAt(u))` | 数值断言 |
| T3 | `studio_media` | 曲线 + `pecPreservePitch` 不再抛错；恒速曲线（rate 2）输出与恒定速率保调逐样本一致；恒速 1 且等长时逐样本等于源 | 逐样本相等 |
| T4 | `studio_media` | 曲线 + 保调 + `pecAudioRetime: 'reverse'` = 正向结果帧对倒序；`'silence'` = 全零；曲线与 piecewise 同时存在时曲线优先 | 逐样本相等 |
| T5 | `studio_sdk` | 节目音频 prepare 与导出前 PCM 对曲线 + 保调逐样本一致（preview == export）；链接组继承保调 | 逐样本相等 |
| T6 | `studio_sdk` | 嵌套内曲线仍 `NEST_AUDIO_NONLINEAR_OR_AUTOMATION_UNSUPPORTED`；嵌套保调仍 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`；转场端点仍 `CLIP_RETIME_TRANSITION_UNSUPPORTED`；非 bool 仍 `CLIP_RETIME_INVALID` | 错误码不变 |
| T7 | `studio_editor_ui` | 混音页曲线 + 保调在 **48 kHz 与 44.1 kHz** 均成功；平均速率为 1 的曲线（英雄时刻类）不被 `usePreservePitch` 门控跳过；平均速率不为 1 且含 `pecReverse`；与 T3 同一量化结果逐样本一致；双遍 LUFS 不再失败 | 逐样本相等 |
| T8 | `studio_media` / `studio_editor_ui` | 音调保持客观指标（走节目音频路径）：440 Hz 正弦分别经**子弹时间**、**缓入加速**与**持续低速曲线 `0.25 -> 0.3 -> 0.25`** + 保调后，各微段主频均在 440 Hz ± 3%；未开保调的节目音频 varispeed 输出主频随速率偏移（对照组） | 频谱峰值 |
| T9 | `studio_editor_ui` | 4 处文案与 §6.2 全部断言同步；`group_b_pec_preserve_pitch_20261231_test.dart` 与 `group_b_pec_adjustment_layer_20261231_test.dart` 的 **390×844 / 1280×800 视口零溢出** 用例通过；`PITCH_PRESERVE_RUNTIME_CLOSED` 相关测试不变 | Widget 文本与布局 |
| T10 | 回归 | `studio_document`、`studio_audio_dsp`、`studio_media`、`studio_sdk` PEC、`studio_editor_ui` 既有保调/倒放/定格/调节层/转场套件全绿；`flutter analyze` 0 错误 0 警告；`u3` 守卫零新增违规；`rg "dart:io"` 新增文件为零 | 全绿 |

---

## §8 文件变更清单

**实现（3 个修改）**
1. `packages/studio_document/lib/speed_curve.dart` — 新增 `SpeedCurveMap.toFrameSegments`
2. `packages/studio_media/lib/audio_pipeline.dart` — 曲线保调分支
3. `packages/studio_editor_ui/lib/professional_workbench_controller.dart` — `_evaluateTimelineMixCore` 曲线分支

**文案（2 个修改）**
4. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`（`:671`, `:683`, `:709`）
5. `packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart`（`:113`）

**测试**
- 新增 `packages/studio_document/test/speed_curve_frame_segments_20261231_test.dart`（T1/T2）
- 修改 `packages/studio_media/test/clip_preserve_pitch_audio_pcm_20261231_test.dart`（T3/T4）
- 修改 `packages/studio_sdk/test/preview_export_consistency/clip_preserve_pitch_program_audio_pec_20261231_test.dart`（T5/T6）
- 修改 `packages/studio_editor_ui/test/group_b_pec_preserve_pitch_20261231_test.dart`（T7/T8/T9）
- 同步 §6.2 其余 5 个文案断言文件

**明确不改**：`studio_audio_dsp`、`studio_sdk/lib`、`nest_render_projection.dart`、`studio_nle_ops`、`workbench_session.dart`、任何对方账号认领文件、`pubspec.yaml`。

---

## §9 风险与回滚

1. **近似误差**：微段内以恒定速率近似二次曲线，边界精确落在曲线上；目标偏差 ≤ 2 ms。慢速区间为满足 20 ms WSOLA 源窗下限需自适应拉长微段（如 0.25x 至少 80 ms），或速率变化极快的区间受窗长下限约束时，微段内部偏差可能略超 2 ms，文案如实披露。
2. **短段退化**：当片段自身总源时长或总目标时长 `< 20 ms` 时不可避免地命中 WSOLA 线性重采样回退（不保证保调）；`< 4` 帧 `L ~/ 4 == 0` 退化为硬拼接。只要片段自身源/目标时长均 ≥ 20 ms，后置合并保证零微段退化。
3. **性能**：4 s 片段约 100 个微段，每段一次 WSOLA；成本与分段 piecewise 同量级，随时长线性增长。T7 记录耗时，若超出现有分段用例 3 倍再评估合并相邻近似同速微段。
4. **测试 fixture 键名**：现有拒绝用例使用 `'t'`，改成功路径时必须换成 `'u'`。
5. **回滚**：3 个实现文件、零 schema、零依赖；`git revert` 即恢复显式拒绝。
