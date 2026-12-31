# 组 B #1（PEC）：原生转场端点支持视频与节目音频倒放 / 定格 / 变速保调（R1）

- **状态**：R1 规划稿（待字幕导出、音频、跨端、美术设计 **4/4 审核同意**后方可编码）
- **目标分支**：`feat/studio-foundation-20261125`（严禁合入 `main`）
- **基线提交**：`origin/feat/studio-foundation-20261125` = `d88af386ea7dead3eb4c4f38ae6d991fc3d181e9`（`origin/main` = `5b753f0df4f8fa6b2f4fc940017defd486822ab0`）
- **规划文件路径**：`docs/plans/2026-12-31-group-b-pec-native-transition-retime-r1.md`（草稿暂存 `/workspace/agent-planning-drafts/2026-12-31-group-b-pec-native-transition-retime-r1.md`）
- **跨账号零重叠核验**（已只读核对 `d88af386` 的 `docs/plans/HANDOFF.md`）：当前其他活跃认领为 Slice A37（`audio_mixer_keyframes_strip.dart`）与 Slice C39（`caption_batch_diagnostics_panel.dart`）；X39（`compute_live_failover_runner.dart`）已合入。本切片仅改动 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`、`packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`、`packages/studio_editor_ui/lib/professional_workbench_panels.dart` 及对应测试文件，与另一账号所有认领文件**零重叠**。
- **依赖与平台守卫**：零 `pubspec.yaml` 改动，零新增 `dart:io` 导入，不改动 `studio_document`、`studio_media`、`studio_audio_dsp`、`studio_motion_fx`、`studio_nle_ops`、`studio_sdk/lib/studio_sdk.dart` 或 `apps/studio_web`。

---

## 1. 现状盘点与核心数学边界

### 1.1 现网 `CLIP_RETIME_TRANSITION_UNSUPPORTED` 全部拒绝点（只读实查 `d88af386`）

| 层级 | 文件与精确行号 | 现状逻辑 |
| --- | --- | --- |
| **视频合成（单轨）** | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:317-319` | `if (!point.isGap && point.secondary != null) _refuseNativeTransitionIfRetimed(point, input.snapshot);` |
| **视频合成（上轨多轨）** | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:1735-1737` | 多轨循环中 `if (point.secondary != null) _refuseNativeTransitionIfRetimed(point, input.snapshot);`（位于上轨转场分发之前） |
| **视频合成（底轨多轨）** | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:1839-1840` | 底轨转场分支再次调用 `_refuseNativeTransitionIfRetimed(point, input.snapshot);` |
| **视频拒绝辅助函数** | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:1302-1312` | `_refuseNativeTransitionIfRetimed` 对 `point.clipId` / `secondary.clipId` 任一非恒等 `pecReverse`/`pecFreeze` 抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED`（且 `||` 短路，未先校验右腿畸形配置） |
| **节目音频规划** | `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart:478-483`, `:724-766` | `_refuseTransitionProgramAudioClipRetime` 扫描启用态 `projectDocument['transitions']`（`:750`）与 `projectDocument['effects']`（`:762`）的 `leftClipId`/`rightClipId`，若端点直接或经 `linkGroups` 继承非恒等 `pecReverse`/`pecFreeze` 或非 1 倍速 `pecPreservePitch`，均抛 `CLIP_RETIME_TRANSITION_UNSUPPORTED` |

### 1.2 视频转场手柄区（Handle）时间映射数学（关键防越界设计）

原生视频转场（`CrossDissolve` + 8 类序列级转场效果，共 9 类）在切点 `cut` 的重叠窗口 `[cut - before, cut + after)` 内对左右腿同时采样：
- 文档层准入（`ProjectDocument` 与 `push_transition.dart:187-205` 等 8 类转场校验）已强制要求视频转场端点满足 `timeMap.kind == 'linear'`、`rate == 1`、`source.kind == 'asset'`、无 `speedCurve`，且左腿具备右媒体手柄（`s0_A + D_A + after <= M_A`）、右腿具备左媒体手柄（`s0_B - before >= 0`）。
- 设片段原始未扩展区间为 `timelineRange = [t0, t0 + D)`、`sourceRange = [s0, s0 + D)`，帧格 `delta = fps.frameTime(1)`，首尾帧时刻 `tFirst = t0`、`tLast = floor(t0 + D)`（若等于 `t0 + D` 则减 `delta`，且不小于 `tFirst`）。
- **直接套用现网 `computeClipRetimeSourceTime`（`s1_native_cpu_frame_source.dart:1376-1414`）在手柄区会越界**：
  - 左腿（Clip A）倒放在切点后 `[cut, cut + after)` 处于 `tq > tLast_A`，`tFirst_A + tLast_A - tq < tFirst_A`；当 `s0_A == 0`（最常见的起始片段）时直接算出**负源时间** `targetSourceTime < 0`；
  - 右腿（Clip B）倒放在切点前 `[cut - before, cut)` 处于 `tq < tFirst_B`，`tFirst_B + tLast_B - tq > tLast_B`；当右腿无右媒体手柄（`s0_B + D_B == M_B`）时直接**超出源媒总时长 EOF**。
- **本方案确定性手柄钳位公式**（纯有理数 `Q` 运算，零漂移）：
  1. **定格优先**（`spec.freeze == true`，含 `freeze && reverse`）：`targetTimelineTime = tFirst`，即无论处于片段正文还是转场手柄区，始终锁定采样 `F(tFirst) = s0`；
  2. **倒放手柄钳位**（`spec.reverse == true && !spec.freeze`）：先对量化时刻做闭区间钳位 `tqClamped = clamp(tq, tFirst, tLast)`，再取 `targetTimelineTime = tFirst + tLast - tqClamped`，返回 `s0 + clipSourceOffsetAt(clip, targetTimelineTime - t0, project: docJson)`：
     - 片段正文 `[tFirst, tLast]` 内 `tqClamped == tq`，与现网非转场倒放 **0-LSB 完全一致**；
     - 左腿倒放出画手柄 `[cut, cut + after)` 保持最终倒放帧 `F(tFirst) = s0` 平滑淡出/擦除，永不出现负源时间；
     - 右腿倒放入画手柄 `[cut - before, cut)` 保持首帧倒放帧 `F(tLast)` 平滑淡入/擦入，到达 `cut` 后无跳变衔接倒放正文，永不越过媒体 EOF；
  3. **必须基于未扩展的 `singleTrackJson` 计算覆写**：`projectJsonWithIsolatedTransitionLeg`（`s5_upper_dissolve_layer.dart:130-150`）在手柄区会临时扩展单腿副本的 `timelineRange`/`sourceRange`，因此 `_computeClipRetimeSourceOverride` 必须读取原始 `singleTrackJson` 中该 `clipId` 的未扩展区间，确保 `tFirst`/`tLast`/`s0` 在整条转场与正文间严格恒定。

### 1.3 节目音频转场路径实查结论

- 实查 `packages/studio_document/lib/audio_mix_recipe.dart`（475 行，零 `transition` 分支）、`packages/studio_document/lib/nest_render_projection.dart:1443`（`resolveNestedProgramAudioContributions`）与 `packages/studio_media/lib/audio_pipeline.dart`（零转场淡入淡出改写）：原生视频转场不改写也不叠加节目音频片段区间，每个根序列片段仍按自身 `[rootStart, rootStart + rootDuration)`、`leafSourceStart`、`leafSourceDuration` 独立生成一条音频段。
- `audio_pipeline.dart` 已对每条音频段依次确定性执行：`pecPreservePitch`（恒定/分段/曲线 WSOLA，定格时自动跳过）→ `pecAudioRetime`（`'reverse'` 按立体声采样帧倒序 / `'silence'` 归零静音）→ `audioGainCurve` 与通道条混音。
- 因此，移除 `product_shell_program_audio_evaluator.dart` 中的 `_refuseTransitionProgramAudioClipRetime` 门控后，转场端点的直接配置与 `linkGroups` 继承配置（`pecReverse`、`pecFreeze`、`pecPreservePitch`）均自动获得与非转场片段 0-LSB 一致的纯 Dart 节目音频求值，无双重淡化、无帧长漂移、无 `linkGroup` 冲突漏检。

---

## 2. 目标、非目标与边界约束

### 2.1 目标（In Scope）

1. **视频原生转场（单轨 / 底轨 / 上轨 / 上轨混合调节图层）全面支持 `pecReverse` 与 `pecFreeze`**：
   - 单轨与多轨底轨：9 类原生转场（`CrossDissolve`、`LumaWipe`、`Push`、`Slide`、`Wipe`、`DipToColor`、`IrisWipe`、`ClockWipe`、`Zoom`）任意端点（左腿、右腿或双腿）启用 `pecReverse` / `pecFreeze` 时，进入 `_composeIsolatedTransitionCoverageLayer` 隔离双腿采样，每条腿在独立 `runWithClipRetimeSourceOverride` Zone 内经 `previewIsolatedTransitionLegAt ?? previewLayerDocumentAt` 解码，再叠加片段调色、动效/蒙版与调节图层，Preview（`S1ProgramCompositor`）与桌面导出（`encodeS1ProgramFrameSequence`）**0-LSB 一致**。
   - 多轨上轨普通转场（9 类）与上轨混合调节图层转场（6 类原地转场，一端调节图层 + 一端倒放/定格普通视频腿）：均在隔离腿解码处包裹 `runWithClipRetimeSourceOverride`。
   - **单轨/底轨 0-LSB 连续性适用边界**（延续 R2 诚实口径）：全画幅不透明覆盖且无透明外边时，转场首尾边界与非转场帧严格 0-LSB 连续；含非黑底信箱或半透明外边时，延续既有单/底轨转场 `padAlpha: 255` 压黑边语义，不推翻既有路径。
2. **节目音频同步解除 `CLIP_RETIME_TRANSITION_UNSUPPORTED`**：
   - `planProductShellProgramAudioRetime` 移除 `_refuseTransitionProgramAudioClipRetime` 调用与定义，允许转场端点直接或经 `linkGroups` 继承 `pecReverse`、`pecFreeze`（静音）及 `pecPreservePitch`（含恒定速率、分段 `timeMap`、`studio.fx/speedCurve`）。
   - 注：视频侧转场端点仍由文档层限定 `rate == 1`，故音频侧 `preservePitch` 解除转场拒绝主要用于（a）纯音轨/链接音频片段在含视频转场工程中开启 `preservePitch` 与（b）未来或纯音频规划测试场景下不再被误拦。
3. **非短路 Fail-Closed 校验**：任一端点存在畸形 retime 配置（如非 bool 字段、`linkGroups` 成员间 `pecReverse`/`pecFreeze`/`preservePitch` 冲突）时，无论另一端是否有效，必须确定性抛出 `CLIP_RETIME_INVALID`。
4. **诚实 UI 文案同步**：仅移除 `professional_workbench_panels.dart:683`（`Key('d3-motion-curve-banner')`）括号内过时的「或已启用倒放/定格」表述，完整保留其余全部说明、Widget Key、双回归子串与无障碍结构。

### 2.2 明确非目标（Out of Scope，100% 保持 Fail-Closed）

- **嵌套序列**：根/嵌套片段含 `pecReverse`/`pecFreeze`/`pecPreservePitch` 或嵌套转场继续抛出 `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED` / `NEST_TRANSITION_UNSUPPORTED`）。
- **上轨调节图层几何转场**：上轨任一端启用调节图层且转场为 `Push`/`Slide`/`Zoom` 时，继续抛出 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`。
- **Web 导出守卫**：`apps/studio_web/lib/wasm_program_compositor.dart` 中的 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED`、`CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED`、`CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED`、`CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED`、`CAPTION_BURN_WEB_EXPORT_UNSUPPORTED` 全部保持不动。
- **Web 预览差异说明**：单轨、底轨及上轨含常规视频腿的倒放/定格转场均依赖离轨采样器（`previewIsolatedTransitionLegAt ?? previewLayerDocumentAt`），Web 预览无该适配器时继续抛出 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`。
- **文档级操作**：`studio_nle_ops` 的 `PITCH_PRESERVE_RUNTIME_CLOSED` 与旧文档级 `reverse`/`freeze` 禁用开关全部保持不动。
- **字幕轨与字幕烧录**：不触碰字幕轨、源锚定字幕区间裁切与桌面 MP4 字幕烧录；`projectJsonWithIsolatedTransitionLeg` 已清理采样副本的字幕/效果/链接组，最终帧仍由外层 `S1ProgramCompositor` 经 `coverageForCaption` 绘制字幕。

---

## 3. 精确技术设计

### 3.1 视频侧：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`

1. **手柄钳位倒放计算（`computeClipRetimeSourceTime`，`:1376-1414`）**：
   - 在 `else if (spec.reverse)` 分支增加闭区间钳位：
     ```dart
     var tqClamped = tq;
     if (tqClamped < tFirst) tqClamped = tFirst;
     if (tqClamped > tLast) tqClamped = tLast;
     targetTimelineTime = tFirst + tLast - tqClamped;
     ```
   - 非转场片段满足 `tFirst <= tq <= tLast`，行为 0-LSB 不变；转场手柄区自动钳位到安全边界帧，零负源时间、零 EOF 越界。
2. **非短路转场 retime 判定（替换 `_refuseNativeTransitionIfRetimed`，`:1302-1312`）**：
   - 删除 `_refuseNativeTransitionIfRetimed` 及 3 处调用（`:318`、`:1736`、`:1840`）。
   - 新增 `_transitionHasNonIdentityRetime(TimelineVideoPoint point, NormalizedTimelineSnapshot snapshot)`：
     ```dart
     static bool _transitionHasNonIdentityRetime(
       TimelineVideoPoint point,
       NormalizedTimelineSnapshot snapshot,
     ) {
       final secondary = point.secondary;
       if (secondary == null) return false;
       final left = _hasNonIdentityClipRetime(point.clipId, snapshot);
       final right = _hasNonIdentityClipRetime(secondary.clipId, snapshot);
       return left || right;
     }
     ```
   - 两端均先求值，确保右腿畸形配置（`CLIP_RETIME_INVALID`）不被左腿短路掩盖。
3. **单轨与底轨转场准入隔离合成路径**：
   - **单轨**（`:341-355`）：新增 `singleHasRetime = singleTransitionActive && _transitionHasNonIdentityRetime(point, input.snapshot);`，将其并入 `singleTransitionGradedOrMasked`（重命名为 `singleTransitionNeedsIsolatedCompose` 或并入条件），使仅含倒放/定格（无调色/动效/调节层）的单轨转场同样进入 `_composeIsolatedTransitionCoverageLayer`。
   - **多轨底轨**（`:1841-1865`）：在 `if (!point.isNestedResolved && !point.secondary!.isNestedResolved)` 内新增 `final hasRetime = _transitionHasNonIdentityRetime(point, input.snapshot);`，并入 `if (hasColorGrade || hasMotionMask || hasAdjustmentLayer || hasRetime)`。
   - **多轨上轨**（`:1786-1837`）：
     - 上轨普通转场本就走 `_composeIsolatedTransitionCoverageLayer`（`mode: upperCoverage`），只需在调用前保证两端 retime 已非短路校验（`_transitionHasNonIdentityRetime`）即可；
     - 上轨调节图层转场（`:1787-1827`）：在检查 `Push`/`Slide`/`Zoom` 拒绝之前，先对两端调用 `_transitionHasNonIdentityRetime(point, input.snapshot)`，确保畸形 retime 配置优先报 `CLIP_RETIME_INVALID`（与既有 `CLIP_ADJUSTMENT_LAYER_INVALID` 优先级一致）。
4. **隔离双腿采样包裹 Zone 覆写**：
   - **`_composeIsolatedTransitionCoverageLayer`（`:763-795`）**：新增必填参数 `required FrameRate fps`（调用点单轨 `:368`、上轨 `:1829`、底轨 `:1855` 均已有 `fps`）。在构造 `leftDoc`/`rightDoc` 后，基于**未扩展的 `singleTrackJson`** 分别计算 `leftRetimeOverrides` 与 `rightRetimeOverrides`：
     ```dart
     final leftRetimeOverrides = _computeClipRetimeSourceOverride(
       docJson: singleTrackJson,
       clipId: point.clipId,
       fps: fps,
       time: time,
       snapshot: snapshot,
     );
     final rightRetimeOverrides = _computeClipRetimeSourceOverride(
       docJson: singleTrackJson,
       clipId: rightPoint.clipId,
       fps: fps,
       time: time,
       snapshot: snapshot,
     );
     final leftPreview = await runWithClipRetimeSourceOverride(
       leftRetimeOverrides,
       () => coverageSampler(leftDoc, time),
     );
     final rightPreview = await runWithClipRetimeSourceOverride(
       rightRetimeOverrides,
       () => coverageSampler(rightDoc, time),
     );
     ```
   - **`_composeUpperAdjustmentTransitionLayer`（`:1071-1115`）**：新增必填参数 `required FrameRate fps`。在 `evalUpperLeg` 的常规视频腿分支（`:1108`）包裹：
     ```dart
     final legRetimeOverrides = _computeClipRetimeSourceOverride(
       docJson: singleTrackJson,
       clipId: leg.clipId,
       fps: fps,
       time: time,
       snapshot: snapshot,
     );
     final legPreview = await runWithClipRetimeSourceOverride(
       legRetimeOverrides,
       () => coverageSampler(legDoc, time),
     );
     ```
   - **未知转场类型兜底**（`_dispatchNativeTransitionCoverageLayer`，`:1058-1068`）：保留 colorGrade → adjustmentLayer → 新增 `if (_transitionHasNonIdentityRetime(point, snapshot)) throw const StudioException('CLIP_RETIME_TRANSITION_UNSUPPORTED');` → motionMask 兜底，确保未来新增未支持转场类型时依然 Fail-Closed。
   - **Preview == Export 闭环核验**：已实查 `studio_sdk.dart:1298`（`S1ProgramCompositor` 预览）与 `studio_sdk.dart:6329`（`encodeS1ProgramFrameSequence` 离线导出），两者的 `previewIsolatedTransitionLegAt` 均调用 `_previewTimelineDocument` → `resolveClipRetimeSourceTime(point.clipId, point.sourceTime)`（`studio_sdk.dart:3874` 及蒙版路径 `:2416/:2786/:3197`），因此无需修改 `studio_sdk.dart` 即可实现预览与导出 0-LSB 逐像素一致。

### 3.2 节目音频侧：`packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`

1. 删除 `planProductShellProgramAudioRetime` 内 `:478-483` 对 `_refuseTransitionProgramAudioClipRetime` 的调用，并删除 `:724-766` 的 `_refuseTransitionProgramAudioClipRetime` 函数定义。
2. 同步更新 `planProductShellProgramAudioRetime` 顶部的文档注释（`:420-423`），不再宣称拒绝原生转场端点。
3. 完整保留：
   - `_parseClipRetimeAndPreservePitchByClipId`（`:457`，解析并校验全部 `_clipRetimeByClipId` 条目，畸形抛 `CLIP_RETIME_INVALID`）；
   - `_buildClipRetimeResolver` / `_buildClipPreservePitchResolver`（`:461-468`，支持直接配置与 `linkGroups` 继承，同组冲突抛 `CLIP_RETIME_INVALID`）；
   - `_refuseNestedProgramAudioClipRetime`（`:471-477`，嵌套片段含倒放/定格/保调继续抛 `UNSUPPORTED_EDIT_TECHNIQUE` / `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`）；
   - 音频段计划输出（`:486-504`）：`pecAudioRetime`（`'silence'` 优先于 `'reverse'`）与 `pecPreservePitch` 照常逐片段输出至 `audio_pipeline.dart`。

---

## 4. Fail-Closed 守卫矩阵

| 场景 | 预期结果 / 错误码 | 负责位置 |
| --- | --- | --- |
| 单/底/上轨 9 类原生转场端点启用 `pecReverse` / `pecFreeze`（含与调色/动效/蒙版/调节层叠加） | **放行**，Preview == Export 0-LSB | `s1_native_cpu_frame_source.dart` |
| 上轨混合转场（一端调节图层 + 一端倒放/定格常规腿，6 类原地转场） | **放行**，下方画面静止、常规腿倒放/定格生效 | `s1_native_cpu_frame_source.dart` |
| 上轨任一端启用调节图层 + `Push`/`Slide`/`Zoom`（即使另一端启用倒放/定格） | **拒绝** `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED` | `s1_native_cpu_frame_source.dart:1798` |
| 转场任一端（含右腿）存在畸形 retime 配置或 `linkGroups` 冲突 | **拒绝** `CLIP_RETIME_INVALID`（非短路，优先于转场分发） | `s1_native_cpu_frame_source.dart` / `product_shell_program_audio_evaluator.dart` |
| 节目音频转场端点（直接或 `linkGroups` 继承）启用 `pecReverse` / `pecFreeze` / `pecPreservePitch` | **放行**，`audio_pipeline.dart` 逐段求值 | `product_shell_program_audio_evaluator.dart` |
| 嵌套序列片段（视频或音频）含 `pecReverse`/`pecFreeze`/`pecPreservePitch` 或嵌套转场 | **拒绝** `UNSUPPORTED_EDIT_TECHNIQUE`（`NEST_SNAPSHOT_EFFECT_UNSUPPORTED` / `NEST_TRANSITION_UNSUPPORTED`） | `s1_native_cpu_frame_source.dart` / `product_shell_program_audio_evaluator.dart` / `nest_render_projection.dart` |
| 缺少离轨采样适配器（含 Web 预览常规视频腿） | **拒绝** `S5_TRACK_STACK_ADAPTER_UNAVAILABLE` | `s1_native_cpu_frame_source.dart:776, 1100` |
| Web 导出含非恒等 retime / 调色 / 动效 / 调节图层 / 字幕烧录 | **拒绝** `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED` 等既有 5 项 Web 守卫 | `apps/studio_web/lib/wasm_program_compositor.dart:247-298`（不改） |
| 文档级 `RateStretch` 保调 | **拒绝** `PITCH_PRESERVE_RUNTIME_CLOSED` | `packages/studio_nle_ops`（不改） |

---

## 5. UI 诚实文案与既有测试断言同步清单

### 5.1 唯一 UI 文案改动（`packages/studio_editor_ui/lib/professional_workbench_panels.dart:683`）

- Widget：`Key('d3-motion-curve-banner')`（不改布局、不改 Key、不改外层结构、不触碰 `motion-fx-honesty-badge` / `d3-reverse-freeze-reason` / `d3-preserve-pitch-note`）。
- 变更前末尾括号：`（原生转场含上轨调节图层 Push/Slide/Zoom 或已启用倒放/定格，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）`
- 变更后末尾括号：`（原生转场含上轨调节图层 Push/Slide/Zoom，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）`
- 文案缩短 8 字，完整保留两条既有回归子串与 390×844 / 1280×800 零溢出余量。

### 5.2 既有测试文件精确同步清单（共 8 个测试文件，全仓零遗漏）

| 测试文件 | 精确行号 | 同步方式 |
| --- | --- | --- |
| `packages/studio_sdk/test/preview_export_consistency/clip_retime_compositor_pec_20261231_test.dart` | `:701`, `:782`, `:831` | 原单/底/上轨 `CLIP_RETIME_TRANSITION_UNSUPPORTED` 断言更新为正向转场合成像素与连续性断言 |
| `packages/studio_sdk/test/preview_export_consistency/clip_retime_program_audio_pec_20261231_test.dart` | `:753`, `:803`, `:837` | 原转场 `transitions` / `effects`（直接与 `linkGroup`）拒绝断言更新为正向 `planProductShellProgramAudioRetime` 输出断言 |
| `packages/studio_sdk/test/preview_export_consistency/clip_preserve_pitch_program_audio_pec_20261231_test.dart` | `:614`, `:693`, `:714`, `:1057`, `:1307`, `:1371` | 原恒定/分段/曲线 `preservePitch` 转场端点拒绝断言更新为正向规划放行断言 |
| `packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_adjustment_layer_20261231_test.dart` | `:1378`, `:1413` | 原 6c 调节图层+倒放转场拒绝断言更新为正向混合/同腿放行与畸形 `CLIP_RETIME_INVALID` 校验断言 |
| `packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_grade_motion_20261231_test.dart` | `:1153` | 原调色/动效+倒放转场拒绝断言更新为正向调色+倒放联合转场断言 |
| `packages/studio_editor_ui/test/group_b_pec_adjustment_layer_20261231_test.dart` | `:129` | 同步 `d3-motion-curve-banner` 整串文案 |
| `packages/studio_editor_ui/test/group_b_pec_audio_reverse_freeze_20261231_test.dart` | `:188` | 同步 `d3-motion-curve-banner` 整串文案 |
| `packages/studio_editor_ui/test/group_b_pec_reverse_freeze_20261231_test.dart` | `:140` | 同步 `d3-motion-curve-banner` 整串文案 |

---

## 6. 验证矩阵（T1–T9）

新增主测试文件：`packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_retime_20261231_test.dart`，与既有回归一并运行：

| 编号 | 验证目标与断言 |
| --- | --- |
| **T1** | **单轨全 9 类原生转场 × 倒放/定格 + 手柄钳位**：覆盖左腿倒放（`s0_A == 0`，验证 `after` 手柄无负源时间且锁定 `F(tFirst)`）、右腿倒放（无右媒体手柄，验证 `before` 手柄无 EOF 越界且锁定 `F(tLast)`）、定格优先于倒放、双腿同时倒放/定格，以及全画幅不透明覆盖下边界帧 0-LSB 连续与非黑底 `padAlpha: 255` 边界行为。 |
| **T2** | **多轨底轨全 9 类原生转场 × 倒放/定格（含叠加片段调色/动效蒙版/调节图层）**：验证底轨倒放/定格转场与上轨叠加合成正确，全画幅不透明覆盖端点 0-LSB 连续。 |
| **T3** | **多轨上轨全 9 类普通转场 + 6 类混合调节图层转场**：验证上轨倒放/定格与下方视频栈正确叠轨；验证上轨「调节图层 + 倒放/定格常规视频腿」在 6 类原地转场下下方画面静止且常规腿倒放/定格生效。 |
| **T4** | **Preview == Export 0-LSB 一致性（PEC 核心）**：真实媒体/合成源驱动 `S1ProgramCompositor` 预览与 `encodeS1ProgramFrameSequence` 离线导出帧序列，验证单轨与多轨倒放/定格转场逐像素 0-LSB 完全一致。 |
| **T5** | **节目音频转场端点全组合**：覆盖 `transitions` 与 `effects` 端点直接配置及 `linkGroups` 继承的 `pecReverse`（采样帧倒序）、`pecFreeze`（归零静音，优先于 `reverse`）、`pecPreservePitch`（恒定速率、分段 `timeMap`、`studio.fx/speedCurve`），经 `planProductShellProgramAudioRetime` + `audio_pipeline` 验证确定性输出与无帧漂移。 |
| **T6** | **Fail-Closed 守卫矩阵全绿**：验证非短路右腿畸形 `CLIP_RETIME_INVALID`、同 `linkGroup` 冲突 `CLIP_RETIME_INVALID`、上轨调节图层 `Push`/`Slide`/`Zoom` 继续 `CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED`、嵌套序列继续 `NEST_SNAPSHOT_EFFECT_UNSUPPORTED`/`NEST_TRANSITION_UNSUPPORTED`、缺适配器继续 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`。 |
| **T7** | **既有 `studio_sdk` / `studio_media` / `studio_nle_ops` 回归**：跑齐 5 个同步更新的 `studio_sdk` 测试文件、`studio_media` 音频管线测试与 `studio_nle_ops` `PITCH_PRESERVE_RUNTIME_CLOSED` 守卫。 |
| **T8** | **UI 诚实文案 + 视口零溢出 + `u3` 守卫**：跑齐 `studio_editor_ui` 3 个文案测试文件（含 390×844 与 1280×800 视口零溢出用例）、`group_b_audio_pec_20261228_test.dart`、`group_b_step1_motion_mask_pec_20261228_test.dart`、`motion_fx_inspector_panel_m30_20261226_test.dart` 与 `u3` 守卫。 |
| **T9** | **Web Chrome 守卫 + 静态分析**：跑齐 `apps/studio_web` Chrome 导出守卫测试（确认 `CLIP_RETIME_WEB_EXPORT_UNSUPPORTED` 等 5 项守卫零回归），并对改动包运行 `dart analyze` / `flutter analyze` 确认 0 新增问题、零 `dart:io`。 |

---

## 7. 改动文件总表与回滚策略

### 7.1 改动文件总表（3 个生产文件 + 9 个测试文件 = 12 个文件）

- **生产文件（3）**：
  1. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`
  2. `packages/studio_sdk/lib/product_shell_program_audio_evaluator.dart`
  3. `packages/studio_editor_ui/lib/professional_workbench_panels.dart`
- **新增测试（1）**：
  4. `packages/studio_sdk/test/preview_export_consistency/group_b_pec_native_transition_retime_20261231_test.dart`
- **同步更新测试（8）**：
  5–9. §5.2 所列 5 个 `packages/studio_sdk/test/preview_export_consistency/*_test.dart`
  10–12. §5.2 所列 3 个 `packages/studio_editor_ui/test/group_b_pec_*_test.dart`

### 7.2 回滚策略

- 所有改动集中于纯 Dart 合成/音频规划层与 1 处 UI 诚实横幅文案，无 schema 变更、无依赖变更、无持久化格式变更；单次 `git revert` 即可完整无损回退至 `d88af386` 并恢复 `CLIP_RETIME_TRANSITION_UNSUPPORTED` 拒绝行为。
