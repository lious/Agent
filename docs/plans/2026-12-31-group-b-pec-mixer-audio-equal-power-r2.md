# 组 B #1（PEC）兼组 B #3 音频：混音页离线混音与两遍 LUFS 对齐 audioEqualPower 等功率交叉淡化 R2

- **状态**：R2（已闭合 R1 跨端 2 项必改与音频/跨端/字幕导出/美术设计全部非阻塞建议），待 4/4 复核；获 4/4 同意前不编码。
- **R1 → R2 修订摘要**：①（必改 #1）输出缓冲 `frames` 分配前若存在活跃 `audioEqualPower` 转场，将 `frames` 扩展至至少覆盖各计划片段最大 `Q` `tiesToEven` 量化终点（无活跃转场时保持原值不变），避免 44.1 kHz / 24 fps 合法工程误报 `AUDIO_SEGMENT_RANGE`，T2 补末尾转场用例；②（必改 #2）保持零 `pubspec.yaml` / 零 `dart:io`，§3.4 与 T1 改为在测试内直接用显式 `cos`/`sin` 等功率参考公式逐样本断言（不再引用 `studio_editor_ui` 不可见的 `applyAudioEqualPowerCrossfadeStereoPcm`）；③（非阻塞采纳）§3.5 `curveIndex` 尾手柄钳位改为 `origClipFrames` 实现与节目音频 0 样本对齐；T1 补 `A -> B -> C` 连续转场；T5 注明「手柄恰好足够」为样本对齐情形；§3.2 注明 `:3569–3570` `startFrame`/`clipFrames` 改为可变声明；全稿 3 处分支名笔误更正为 `feat/studio-foundation-20261125`。
- **仓库 / 分支**：lious/Agent / feat/studio-foundation-20261125；不合入 main。
- **基线提交**：f298c48b8466ea162116700e1b439b21bd4a8181（起草时 origin/main 为 5b753f0df4f8fa6b2f4fc940017defd486822ab0）。下文行号均基于此提交。
- **规划路径**：docs/plans/2026-12-31-group-b-pec-mixer-audio-equal-power-r2.md。
- **前置规划**：docs/plans/2026-12-31-group-b-pec-audio-equal-power-crossfade-r2.md（节目音频预览、SDK playTimeline、桌面离线导出已合入 43460755..95a82d17）。
- **并发认领核对**：已 git fetch 并核对 docs/plans/HANDOFF.md 前 30 行。另一账号认领预览画布、字幕、离线素材重链、音频诊断、快捷键等文件；本账号当前「无进行中独占文件」，下一步即为本切片。professional_workbench_controller.dart 与新测试文件均**零重叠**。
- **约束**：零新增 pubspec.yaml 改动、零新增 dart:io、零 UI 改动；既有 UI 文案与既有测试不改。

## §1 现状与精确清单

### 1.1 packages/studio_editor_ui/lib/professional_workbench_controller.dart

三个入口共用同一个混音核心。该核心目前不读取 document['transitions']，相邻音频片段在切点处硬切。

| 函数 / 区域 | 行号 | 现状 |
| --- | --- | --- |
| evaluateTimelineMix() | 3331–3335 | 使旧 LUFS 任务失效后调用 _evaluateTimelineMixCore()。 |
| _evaluateTimelineMixCore({_TimelineMixScratch? scratch}) | 3337–4013 | 同步时写入控制器状态；有 scratch 时写入隔离缓存。3374 行 document = _storedNleJson()；3384–3388 行取首个已加载缓冲的 sampleRate，采样率不一致即失败。 |
| 局部 writeFailure(String note) | 3338–3347 | 有 scratch 时清空 scratch.buffer、scratch.audibleTracks 并写 scratch.note；否则写 timelineMixNote 并调用 status。 |
| 重定时解析 | 3400–3488 | resolveClipRetime / resolvePreservePitch 支持片段自身与 linkGroups 继承配置。 |
| 输出分配、轨道与片段筛选 | 3492–3526 | 输出长度取已加载片段最大 endUs；至少 2 声道。!session.trackAudible(track.id) 跳过静音或被 solo 排除的轨道；片段取 loaded 中 !c.muted；clipRetime.freeze 直接 continue。 |
| 变速与保调预处理 | 3527–3766 | speedCurve、piecewise、非 1x 保调生成 mappedStereo。3573–3575 行表明 1x 且源窗口等长时 usePreservePitch == false。 |
| 片段增益 | 3767–3802、3815–3854 | _clipGainEffectIn 读取关键帧（仅 linear / hold）；audioGainCurves[clip.id] 为 audio.gainDb；两者相加后钳位到 [-96, 12] dB。 |
| 逐样本循环 | 3803–3874 | for (var i = 0; i < clipFrames; i++)。正向源索引 (sourceStart + i * clip.rate).round()，倒放为 (sourceStart + (clipFrames - 1 - i) * clip.rate).round()；越界 PCM 静默 continue。3855–3872 叠加片段增益、faderLinear、panGains；单声道复制到其他声道。 |
| 轨道与总线后处理 | 3876–4012 | EQ、压缩、门限、ducking、总线，随后发布结果；3992–4001 写成功说明。 |
| runMixerTwoPassLufs() | **4147–4166** | 未开启两遍 LUFS 时直接返回；否则 4156 行重新混音。4157–4160：mixed == null 时复制 timelineMixNote 并返回；成功则 4162 行调用 _computeTwoPassLufs(mixed, spec)。 |
| 调度任务混音与发布 | 4373–4438 | 4375 行 _evaluateTimelineMixCore(scratch: scratch)；4381–4397 仅 mixed != null 时执行第二阶段；4408–4434 发布结果，混音为 null 时发布 scratch.note。 |
| runMixerTwoPassLufsScheduled() | **4445 起** | 公共调度入口；4452 行已有活动任务时不重复启动；4464 行捕获输入基线。 |

两个 LUFS 公共函数实际位于 4147 行与 4445 行，不在 3350–3800 行范围内。

### 1.2 共享规划器 packages/studio_document/lib/audio_equal_power_transition.dart

由 packages/studio_document/lib/studio_document.dart:111 导出；控制器 13 行已以 doc 导入 studio_document，无需新增导入。

- 12–41：AudioEqualPowerContribution，必填 leafClipId、rootTrackId、rootStart、rootDuration、leafSourceStart、leafSourceDuration、isNested、embeddedFromVideo；可选 reverse、freeze。
- 44–69：AudioEqualPowerWindow（start、end、role 为 left / right）与 AudioEqualPowerSegmentPlan（headExt、tailExt、windows，按时间线方向定义）。
- **88–91 真实签名**：

```dart
List<AudioEqualPowerSegmentPlan?> planAudioEqualPowerTransitions({
  required Map<String, dynamic> document,
  required List<AudioEqualPowerContribution> contributions,
})
```

不存在接受 track / activeClips 命名参数的形式，因此调用真实签名，一次传入全部轨道的活跃片段。

- 96–102：只处理 enabled == true && kind == 'audioEqualPower'。
- 137–221：读取素材流 duration；要求线性 1x、source.kind == 'asset'、片段启用且无 speedCurve。转场必须 curve == 'linear' 且 missingHandlePolicy == 'reject'，否则 TRANSITION_PROFILE_UNSUPPORTED；不相邻或轨道 / 序列不符为 TRANSITION_NOT_ADJACENT；窗口非法为 TRANSITION_RANGE；嵌套或视频内嵌音频为 UNSUPPORTED_EDIT_TECHNIQUE（NEST_TRANSITION_UNSUPPORTED）。
- 204–208：任一侧没有 contribution 时跳过该转场，保持硬切（静音轨、静音片段、solo 排除、禁用片段）。
- 225–258：核对 assets[].streams[].duration。正向左片段需 dur - ss - sd，正向右片段需 ss；倒放镜像。freeze 跳过运行时媒体手柄校验，但文档语义层仍须通过正向手柄校验。
- 260–289：左片段 tailExt += after，右片段 headExt += before，窗口为 [cut - before, cut + after)。
- 71、297–339：_si 与 applyAudioEqualPowerSegmentPlan **固定 48000 Hz**，混音器不直接调用后者，按同样规则使用混音器采样率。

### 1.3 PCM 参考实现 packages/studio_media/lib/audio_pipeline.dart

- 727–775：applyAudioEqualPowerCrossfadeStereoPcm。要求 ws < we、ws >= destStart、we <= destStart + destFrames，否则 TRANSITION_RANGE；p = (s - ws) / (we - ws)，左 cos(pi/2 * p)，右 sin(pi/2 * p)。
- 777–794：audioEqualPowerCurveTimeSeconds 将曲线时间锚定到原片段起点并钳位在原片段范围，固定 48000 Hz。

## §2 目标与非目标

### 2.1 In Scope

1. 在 _evaluateTimelineMixCore 中接入共享规划器，使混音页离线混音对合法 audioEqualPower 做等功率交叉淡化。
2. evaluateTimelineMix()、同步两遍 LUFS 和调度两遍 LUFS 自动消费同一份混音结果。
3. 支持正向、pecReverse、pecFreeze、1x preservePitch == true 和单声道；支持 48 kHz、44.1 kHz 及任意整数 sampleRate >= 1。
4. 文档素材时长与实际加载 PCM 双重手柄校验；错误时整体失败，不发布部分结果。

### 2.2 Out of Scope / Fail-Closed

- 非 1x 速率、speedCurve、piecewise 或其他非线性 timeMap 上的等功率转场：Fail-Closed。不参与此类转场的变速片段保持原有混音行为。
- missingHandlePolicy == 'freeze' 或其他非 reject 策略、非线性转场曲线：Fail-Closed。该策略与静音的定格片段 pecFreeze 是两回事。
- 嵌套序列和视频内嵌音频转场：Fail-Closed。
- 不改 dissolve 及其他视频转场；不新增自动重采样（已加载缓冲采样率不同仍按 3385–3388 失败）；不改 LUFS、EQ、压缩、门限、ducking、总线算法。
- 不改文档、不新增转场编辑 UI、不改节目预览 / SDK / 桌面导出实现。
- 本切片为纯 Dart 混音。若本机仍无 libstudio_media.so，不宣称完成原生音频实测。

## §3 技术设计

### 3.1 入口与 contribution 收集

在 3503 行轨道循环之前做一次性预检。文档为 null，或不存在已启用的 audioEqualPower 时，完全走原路径。

只收集已启用等功率转场的端点，且端点须位于可听音频轨（session.trackAudible(track.id)）；排除 clip.muted 和文档中 enabled != true 的片段，与共享规划器 204–208 行注释一致。其他片段的规划结果本来就是 null。对收集到的片段调用现有 resolveClipRetime 和 resolvePreservePitch，重定时异常按现有消息 writeFailure 后返回 null。

```dart
final plans = doc.planAudioEqualPowerTransitions(
  document: document,
  contributions: contributions,
);
```

字段映射：leafClipId = clip.id；rootTrackId = track.id；rootStart / rootDuration 取 _documentClipIn 返回文档片段的 timelineRange.start / timelineRange.duration；leafSourceStart / leafSourceDuration 取 sourceRange.start / sourceRange.duration；reverse = clipRetime.reverse；freeze = clipRetime.freeze。定格片段保留在 contributions 中，以免另一侧误判为无 contribution。isNested 为片段所在序列不是根序列；根序列取 document['rootSequenceId']，缺失时取第一个序列。embeddedFromVideo 对混音页顶层音频轨为 false。

可听端点缺少 PCM 时仍须加入 contributions，避免规划器把转场静默判为不活跃。端点字段无法解析时，用零值占位并记录无效字段，让共享规划器先抛出原有结构错误；若规划器仍返回计划，则时间线无效时以 TRANSITION_RANGE 失败，非定格片段源范围无效时以 TRANSITION_HANDLE_MISSING 失败。

按 clip id 建立 Map<String, _MixerEqualPowerClip>，辅助类只定义在同一控制器文件内。

### 3.2 时间转换与扩展范围

```dart
int toFrame(doc.Q t) =>
    doc.sampleIndex(t, sampleRate, doc.Rounding.tiesToEven).toInt();
```

存在已启用等功率转场且 sampleRate < 1 时，Fail-Closed AUDIO_PCM_INVALID。每个绝对边界独立转换，区间长度取两个边界之差。

仅对有计划且非定格的片段：

- origStartFrame = toFrame(rootStart)
- origEndFrame = toFrame(rootStart + rootDuration)
- origClipFrames = origEndFrame - origStartFrame
- startFrame = toFrame(rootStart - headExt)
- endFrame = toFrame(rootStart + rootDuration + tailExt)
- clipFrames = endFrame - startFrame

源起点取 toFrame(sourceRange.start)，与节目音频使用整数 startSample 一致（共享规划器 320–324 行）。逐样本映射：

```dart
final local = dest - origStartFrame;
final sourceIndex = clipRetime.reverse
    ? sourceStartFrame + (origClipFrames - 1 - local)
    : sourceStartFrame + local;
```

- **正向**：左片段在时间线尾部读取原源范围之后的素材；右片段在时间线头部读取原源范围之前的素材。
- **pecReverse**：时间线向后推进时源索引递减。右片段的时间线头部扩展（local < 0）读取原源范围之后的较高索引；左片段的时间线尾部扩展（local >= origClipFrames）读取原源范围之前的较低索引。
- **pecFreeze**：预检完成后保留 3526 行的 continue，整个片段含手柄贡献为零。另一侧活跃片段仍按自身完整窗口淡入或淡出。
- **preservePitch == true 且 1x**：按原速逐样本读取，不进入 WSOLA，正向与倒放同上。
- **单声道**：沿用 3863–3864 行，buffer.channels == 1 时右声道及额外声道复制左声道。
- 无计划片段保留 3569–3572 行的原有计算，行为不变；3569–3570 行的 `startFrame` / `clipFrames` 由 `final` 改为可变声明（`var`），有计划片段直接覆写为其扩展区间。
- **输出缓冲区长度对齐（R2 必改 #1）**：3493–3496 行原有 `totalFrames` 按分别取整到微秒的 `clip.startUs + clip.durationUs` 计算，而 44.1 kHz / 24 fps 下精确 `Q` + `tiesToEven` 量化终点可能比微秒和结果多 1 帧（例如左片段起于 `5/24 s`、两片段各长 `0.5 s` 时，右片段精确终点 `53287.5 -> 53288` 而原 `totalFrames` 为 `53287`）。因此在 3498 行分配输出缓冲前，仅当存在活跃 `audioEqualPower` 转场时，将 `frames` 扩展为 `math.max(frames, maxPlannedEndFrame)`（取全部活跃非定格计划片段 `endFrame` 的最大值；无活跃转场时保持原 `frames` 不变；`startFrame < 0`、`endFrame <= startFrame`、`origClipFrames <= 0` 或仍越界的情形继续 Fail-Closed 报 `AUDIO_SEGMENT_RANGE`）。

### 3.3 双重手柄校验

1. **文档层**：共享规划器按 assets[].streams[].duration 校验，缺失或不足抛 TRANSITION_HANDLE_MISSING。
2. **实际 PCM 层**：对每个活跃、非定格且参与转场的片段，在渲染前检查所需扩展。每个源索引必须满足 0 <= sourceIndex < buffer.frames 且位于所用声道 plane 长度内。
   - 正向：左片段检查尾部扩展 after，右片段检查头部扩展 before。
   - 倒放：左片段检查源范围之前的索引，右片段检查源范围之后的镜像索引。
   - 任一索引不足，或可听端点没有 PCM：writeFailure(...TRANSITION_HANDLE_MISSING...) 并 return null，禁止沿用 3813 行的静默跳过。
   - 恰好足够（最后一个所需索引为 buffer.frames - 1，或首个为 0）应通过。
   - 文档手柄不足与实际 PCM 不足同时存在时，优先报告规划器错误。

### 3.4 窗口与包络

对每个窗口：

```dart
final wStartFrame = toFrame(w.start);
final wEndFrame = toFrame(w.end);
if (wEndFrame <= wStartFrame ||
    wStartFrame < startFrame ||
    wEndFrame > startFrame + clipFrames ||
    wStartFrame < 0 ||
    wEndFrame > frames) {
  throw const StudioException('TRANSITION_RANGE');
}
```

规划器只在 48 kHz 下检查量化后窗口非空，因此必须在混音器采样率下重查。扩展片段本身也须满足 0 <= startFrame < endFrame <= frames，否则 AUDIO_SEGMENT_RANGE；原片段长度为 0 时同样失败。同一片段的头部与尾部窗口交叉时报告 TRANSITION_RANGE。

```dart
var crossfade = 1.0;
for (final w in windows) {
  if (dest >= w.wStartFrame && dest < w.wEndFrame) {
    final p = (dest - w.wStartFrame) /
        (w.wEndFrame - w.wStartFrame).toDouble();
    crossfade *= w.role == 'left'
        ? math.cos(math.pi / 2 * p)
        : math.sin(math.pi / 2 * p);
  }
}
```

窗口外为 1。第 3866 行仅对有计划的片段计算 `rawSample * crossfade * clipGain * faderLinear`，再应用声像。（R2 必改 #2）`applyAudioEqualPowerCrossfadeStereoPcm` 位于 `studio_media`（含 `dart:ffi`/`dart:io`），`studio_editor_ui` 不依赖 `studio_media` 且 `studio_sdk.dart:56` 未导出该函数；为严格保持零 `pubspec.yaml`、零新增 `dart:io` 边界，控制器与测试均不依赖 `studio_media`，新测试文件内直接以显式等功率参考公式 `cos(pi/2 * p)` / `sin(pi/2 * p)`（与 `audio_pipeline.dart:727-775` 数学定义完全一致）做逐样本断言。

### 3.5 增益、推子与声像锚定（对应节目音频规划 §3.8）

手柄扩展区的自动化锚定原始片段 [origStartFrame, origStartFrame + origClipFrames)。为尽量对齐节目音频：

```dart
final int curveIndex;
if (dest < origStartFrame) {
  curveIndex = 0;
} else if (dest >= origStartFrame + origClipFrames) {
  curveIndex = origClipFrames;
} else {
  curveIndex = dest - origStartFrame;
}
```

- 用 curveIndex 替换该分支中关键帧 localSeconds（3822）和 audio.gainDb 求值（3847）里的 i，保持现有微秒取整和 [-96, 12] dB 合成规则。
- 轨道推子 faderLinear（3508）和声像 panGains（3509）当前为整轨常量，在原片段与手柄上施加同一个值，仅施加一次。
- 无计划片段继续使用原 i。
- （R2 采纳音频建议）`curveIndex` 仅用于时间求值（`localSeconds` 与 `audioCurve`），不作 PCM 数组下标；尾部扩展区钳位至 `origClipFrames`（对应原片段终点 `clip.duration`），与节目音频 `audio_pipeline.dart:777-794`（`audioEqualPowerCurveTimeSeconds` 的 `curveEndSample` 钳位）实现 **0 样本完全对齐**，且确保贴在片段终点的 `hold`/淡出关键帧在尾手柄区命中。

### 3.6 一致性补充检查

共享规划器读取文档 timeMap。对参与转场的片段，混音器还需以 TRANSITION_PROFILE_UNSUPPORTED 拒绝会话 clip.rate != 1.0，以及混音器检测到的 speedCurve、piecewise 或其他非线性 timeMap（复用 doc.speedCurveMapForClip 与 timeMap['kind']）。

### 3.7 失败传播

私有辅助函数抛出 StudioException，_evaluateTimelineMixCore 捕获后调用局部 writeFailure 并 return null，消息格式与 3535–3536 行一致：

```dart
on StudioException catch (e) {
  var message = '音频等功率转场无法混音（' + e.code + '）';
  if (e.path.isNotEmpty) message += '：' + e.path;
  writeFailure(message);
  return null;
}
```

所有新增预检在进入逐样本输出和轨道后处理之前完成。失败后不回退硬切：

- evaluateTimelineMix() 返回 null。
- runMixerTwoPassLufs() 在 4157–4160 返回，不调用 _computeTwoPassLufs。
- 调度任务在 4381 跳过第二阶段，4408–4418 发布 null 缓冲和相同错误说明。保留取消、过期与抢占逻辑。

### 3.8 最小改动范围

- 修改 packages/studio_editor_ui/lib/professional_workbench_controller.dart。
- 新增 packages/studio_editor_ui/test/group_b_pec_mixer_audio_equal_power_20261231_test.dart。

## §4 Fail-Closed 守卫矩阵

| 条件 | 处理 / 错误码 |
| --- | --- |
| 无转场、转场未启用、其他 kind | 原行为不变 |
| 任一侧轨道静音、被 solo 排除、片段静音或禁用 | 该转场不生效；保留规划器此前的结构校验 |
| curve != 'linear'、missingHandlePolicy != 'reject'（含 freeze） | TRANSITION_PROFILE_UNSUPPORTED |
| 非 1x、speedCurve、piecewise、其他非线性 timeMap、非 asset 源 | TRANSITION_PROFILE_UNSUPPORTED |
| 片段或轨道缺失、跨轨、跨序列、不相邻 | TRANSITION_NOT_ADJACENT |
| before / after 非法、超出片段、量化后窗口为空、窗口越出扩展片段或输出、窗口交叉 | TRANSITION_RANGE |
| 扩展片段超出 [0, frames) 或为空 | AUDIO_SEGMENT_RANGE |
| 文档素材时长缺失或手柄不足 | TRANSITION_HANDLE_MISSING |
| 已加载 AudioBuffer.frames 短于所需手柄，或可听端点缺 PCM | TRANSITION_HANDLE_MISSING |
| 嵌套序列、视频内嵌音频 | UNSUPPORTED_EDIT_TECHNIQUE |
| 已启用等功率转场下 sampleRate < 1 | AUDIO_PCM_INVALID |
| 定格片段 pecFreeze | 文档层要求照常；运行时零贡献 |
| 重定时配置非法或链接组冲突 | 沿用现有重定时失败消息 |
| 已加载缓冲采样率不一致 | 沿用 3385–3388，早期失败 |

以上转场错误均通过 writeFailure + return null 传到三个入口。

## §5 UI 诚实文案与既有测试断言清单

本切片零 UI、零文案、零既有测试改动。

- 控制器 3992–3997：保留「仅混音页离线求值，未连接设备播放，未进入节目预览与导出」。
- 3998–4001：保留未加载 PCM 的提示。
- 4147–4152、4447–4451：保留两遍 LUFS 默认关闭的提示。
- 4142：保留「页内分析不连接设备播放」。
- 新增失败沿用 timelineMixNote / mixerTwoPassNote 展示通道，暴露真实错误码。
- 既有测试，只运行、不修改：
  - packages/studio_editor_ui/test/capability_d5_audio_20261228_test.dart：384、387、745、751、769、780 行调用同步两遍 LUFS。
  - packages/studio_editor_ui/test/group_a_mixer_two_pass_lufs_task_center_20261231_test.dart：163 行起断言调度结果与同步结果完全一致，且不改变项目 JSON 或 undoDepth；覆盖静音、空 PCM、无加载器、采样率不一致。
  - packages/studio_editor_ui/test/group_b_pec_mixer_varispeed_curve_piecewise_20261231_test.dart：无等功率转场时的曲线 / 分段变速回归。
  - packages/studio_editor_ui/test/u3_workbench_coverage_and_bypass_guard_20261224_test.dart：12/12 守卫。
  - packages/studio_editor_ui/test/workbench/group_b_honesty_strips_alignment_20261230_test.dart：诚实文案。
- packages/studio_editor_ui/lib/professional_workbench_panels.dart:1200 对调度入口的调用不变。

## §6 验证矩阵

T1–T5 写入新测试文件；T6 运行新测试，T7 运行既有回归与静态分析。

| 编号 | 内容 | 通过标准 |
| --- | --- | --- |
| T1 | 48 kHz 逐样本一致性与连续转场 | 左右立体声混音与测试内显式 `cos(pi/2 * p)` / `sin(pi/2 * p)` 等功率参考公式逐样本一致（误差 ≤ 1e-6）；覆盖对称与不对称 `before` / `after` 及 **连续转场 `A -> B -> C`**（中间片段 B 同时具备入向与出向手柄）；窗口起点左增益 1、右增益 0，窗口终点之后只有右片段；无转场、禁用转场时保持原硬切。 |
| T2 | 44.1 kHz 等功率与 24 fps 末尾舍入一致性 | 左右各用单位常量信号验证 `gL² + gR² ≈ 1`，窗口按 44.1 kHz `tiesToEven` 计算；**显式覆盖 44.1 kHz / 24 fps 时间线末尾转场**（如左片段起于 `5/24 s`、两片段各长 `0.5 s`，精确终点 `53288 > 53287` 时成功扩展输出缓冲不误报 `AUDIO_SEGMENT_RANGE`）；另测 1、8、22050 Hz，量化为空的窗口必须失败。 |
| T3 | 倒放、定格、单声道、保调、增益与声像 | 使用可区分源索引的斜坡 PCM 验证正向 / 倒放组合及镜像手柄；pecFreeze 贡献为零；单声道左右相同；1x preservePitch == true 与不保调结果相同；audio.gainDb 与片段增益关键帧在手柄内保持原片段首尾值；推子和声像仅施加一次；静音、solo、禁用片段使转场不活跃。 |
| T4 | 同步与调度两遍 LUFS | 同一含转场工程开启两遍 LUFS 后，两者输出逐样本一致、说明一致；结果对应交叉淡化后的混音，且不同于硬切混音；项目 JSON 与撤销深度不变。 |
| T5 | Fail-Closed 错误码 | 覆盖 missingHandlePolicy: 'freeze'、非线性曲线、非 1x、speedCurve、piecewise、文档 TRANSITION_HANDLE_MISSING、实际 AudioBuffer 短一个手柄样本（正向与倒放）、缺失可听端点 PCM、TRANSITION_NOT_ADJACENT、TRANSITION_RANGE、越界和嵌套。三个入口均不发布混音或 LUFS 缓冲，说明含对应错误码，调度任务不进入第二阶段；**样本对齐情形下**手柄恰好足够时成功（44.1 kHz 非样本对齐小数帧边界导致首源索引 `< 0` 时与节目音频一致 Fail-Closed 报 `TRANSITION_HANDLE_MISSING`）。 |
| T6 | 新测试运行 | 新文件全部通过。 |
| T7 | 既有回归与分析 | u3_workbench_coverage_and_bypass_guard_20261224_test.dart **12/12**；§5 其余既有测试通过；对两个改动文件运行 flutter analyze，**0 问题**；git diff 确认零 pubspec.yaml、零新增 dart:io、零 UI 改动。 |

## §7 文件清单与回滚

| 文件 | 操作 |
| --- | --- |
| packages/studio_editor_ui/lib/professional_workbench_controller.dart | 修改，仅混音核心及同文件私有辅助代码 |
| packages/studio_editor_ui/test/group_b_pec_mixer_audio_equal_power_20261231_test.dart | 新增 |
| docs/plans/2026-12-31-group-b-pec-mixer-audio-equal-power-r2.md | 规划文档 |

- **开工前**：再次 git fetch origin feat/studio-foundation-20261125，核对 HANDOFF.md 与远端新增提交。若上述文件有并发改动，合并后重新核对行号和设计，不覆盖他人提交。
- **回滚**：revert 本切片代码与新测试的提交，即可恢复三个入口原有的硬切混音。项目文档格式未变，无需数据迁移。
- **推送**：只推 feat/studio-foundation-20261125，推送前再次 fetch；禁止 force push，不合入 main。回滚以新的 revert 提交推送，并更新交接记录。
