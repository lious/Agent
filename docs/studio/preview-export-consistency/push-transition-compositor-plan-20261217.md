# push 转场进入节目合成器 · 规划（G2，2026-12-17 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans` 思路）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（美术设计、音频、字幕导出、跨端）审核；四家同意之前不编码。
> 基线：`feat/studio-foundation-20261125` = `74c9a490`；分支 `jiujiu/pec-bitrate-and-push-transition-20261217`。不推送，不合入 `main`。
> 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`user_version=9`、`schemas/project.schema.json`。
> **预览与导出仍然不一致。** 本文通过也不等于预览与导出一致，也不等于六端已验证。

## 1. 现状只读核对（基线 `74c9a490`）

### 1.1 转场数据结构

- `schemas/project.schema.json` 的 `$defs/Transition`：`additionalProperties: false`；`kind` 只允许 `dissolve`、`audioEqualPower`；`curve` 固定 `linear`；`missingHandlePolicy` 为 `reject` / `freeze`。**没有 `direction`、没有 `audioMix`、没有 `push`。** 在 `transitions` 里写 `kind: "push"` 的工程过不了 schema。
- `packages/studio_document/lib/local_admission.dart` 的 `requireDissolveProfile`：`transitions` 中 `kind != 'dissolve'`、`curve != 'linear'`、`missingHandlePolicy != 'reject'` 等一律 `TRANSITION_PROFILE_UNSUPPORTED`；并要求视频轨、片段为 asset、linear rate=1、`cut/before/after` 落在帧上。
- 转场写入命令：`SetDissolve` / `RemoveDissolve`（`edit_algebra.dart`）。

### 1.2 luma wipe 的先例（不走 `Transition.kind`）

- `packages/studio_document/lib/luma_wipe.dart`：luma wipe 是**效果插件** `studio.fx/lumaWipe@1.0.0`，owner 为 sequence，`requiredFeatures` 加 `studio.craft.luma-wipe.v1`；参数含 `sequenceId`、`trackId`、`leftClipId`、`rightClipId`、`cut`、`before`、`after`、`maskMode=incomingLuma`、`maskAssetRef=null`、`softness`、`invert`，参数集合封闭。
- 写入命令：`SetLumaWipe` / `RemoveLumaWipe`。
- 进度：`lumaWipeProgress(t, cut, before, after) = clamp((t-(cut-before))/(before+after), 0, 1)`，端点精确。
- `local_admission.dart`：未被片段消费、且不是已准入 sequence luma wipe / 文件 LUT 的效果 → `UNSUPPORTED_EDIT_TECHNIQUE`；另有 `requireLumaWipeProfile`。

### 1.3 准入与拒绝

- `packages/studio_document/lib/s2_program_effects.dart`：`s2AdmittedTransitionKinds = {'dissolve'}`；`transitions[].kind` 不在其中 → `S2_TRANSITION_KIND_UNSUPPORTED`。luma wipe 作为效果单独识别（`studio.fx/lumaWipe` / `lumaWipe` / `luma_wipe`）。
- `packages/studio_sdk/lib/studio_sdk.dart` `exportVideo` 在约 2540 行调用 `admitS2ProgramEffectsFromProjectJson(sampled.toJson())`。
- `packages/studio_sdk/test/preview_export_consistency/s2_lut_and_transition_refuse_recorded_test.dart`：`{'kind': 'push'}` 放在 `transitions` 中，期望 `S2_TRANSITION_KIND_UNSUPPORTED`。

### 1.4 像素在哪里画

- `S1ProgramCompositor`（`s1_program_compositor.dart`）本身不画转场：它调用 `nativeFrameSource` 取画面，然后依次做文件 LUT（`_applyFileLutsIfAny`）和字幕（`_drawCaptionsIfAny`），最后转最终 YUV420。
- 产品的 `nativeFrameSource` 是 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 的 `S1NativeCpuFrameSource`：单视频轨时用 `TimelineVideoGraph` 采样，再经 `previewDocumentAt`（native `sm_preview`）出帧；多视频轨时逐轨采样后 source-over 叠放。
- `packages/studio_document/lib/timeline_graph.dart`：`sample(time)` 在 dissolve 窗口 `[cut-before, cut+after)` 内返回 `secondary` 与 `dissolveMixQ16`（`floor(elapsed/duration × 65536)`）；在 luma wipe 窗口内返回 `secondary` 与 `LumaWipeSample`。`compileDissolves` 给导出段写 `secondary` + `mixFramesQ16`，或 `secondary` + `lumaWipe.progress[]`（luma 时明确不写 `mixFramesQ16`）。
- `native/studio_media/src/studio_media.cpp`：`render_dissolve_frame` 与 `render_luma_wipe_frame` 都先对两路分别做 transform/opacity，得到场景线性 RGB 缓冲，再混合，最后编码回 RGBA → YUV420P（BT.709）。预览 `preview()` 与导出 `Output::render` 共用这两个函数。配方字段是严格白名单，新增字段必须在 native 解析处显式放行。
- 所以 dissolve 与 luma wipe 的像素求值发生在 **`S1ProgramCompositor` 调用的 native 节目帧来源内部**，位于文件 LUT 与 S4 字幕之前。push 必须进入同一位置。

### 1.5 多轨

- `projectJsonWithSingleVideoTrack`（`s5_video_track_stack.dart`）只删掉被移除视频轨上 clip 所属的效果；`transitions` 与 sequence 所属效果保留。
- `ProjectDocument.fromJson` 会跑 `DocumentValidator`。`project_semantics.dart`：转场引用的 clip 或轨不存在 → `REF_NOT_FOUND`。因此多视频轨工程里，若另一条视频轨带 dissolve，逐轨副本可能因转场引用被删 clip 而 `REF_NOT_FOUND`。这是现有行为，本刀不改。

### 1.6 音频

- 设计 4.5：「转场不自动带音频淡化。」luma wipe / dissolve 存在时不自动加音频淡化。schema 无 `audioMix`。

## 2. 候选方案与取舍（brainstorming）

| 方案 | 做法 | 优点 | 缺点 |
| --- | --- | --- | --- |
| A. 扩展 `Transition.kind` 加 `push`，并加 `direction` | 改 schema | 数据结构上是「转场」 | 要改 `schemas/project.schema.json`（`kind` 枚举、`additionalProperties: false` 下新增字段）；要改 `requireDissolveProfile`；旧版本读到新 kind 的兼容问题；`user_version=9` 不动的前提下风险大 |
| **B. 沿用 luma wipe 先例：sequence 所属效果插件（推荐）** | 新增 `studio.fx/pushTransition@1.0.0` 效果，参数封闭，含 `direction` | 不改 schema、不改 `user_version=9`；与已审的 luma wipe 同一存储与准入模式；`transitions` 里的 `kind: "push"` 继续拒绝，现有拒绝测试不变 | push 在数据上是效果而不是 `transitions` 条目，需要在文档里写清楚 |
| C. 导出时用 ffmpeg `xfade=transition=slideleft…` | 滤镜图 | 实现快 | 设计 4.5 明确导出不得另走 `xfade`；预览无法共用 → 直接违反同一合成器原则。**否定** |

**推荐 B。**

## 3. push 设计（提案，待审）

### 3.1 存储与命令

- 新效果类型 `studio.fx/pushTransition`，`pluginVersion` `1.0.0`，owner `{'kind': 'sequence'}`，`requiredFeatures` 加 `studio.craft.push-transition.v1`（写法对齐 luma wipe）。
- 参数（封闭集合，多一个或少一个都拒绝）：`sequenceId`、`trackId`、`leftClipId`、`rightClipId`、`cut`、`before`、`after`、`direction`。
- `direction` ∈ {`left`, `right`, `up`, `down`}，**默认 `left`**（命令参数可省略时写入 `left`）。含义：画面被推向的方向。`left` = 左片段向左移出，右片段从右侧推入。
- 新命令 `SetPushTransition(leftClipId, rightClipId, before, after, {direction = left})` / `RemovePushTransition(effectId)`，锁定、撤销、版本分配规则对齐 `SetLumaWipe` / `RemoveLumaWipe`。
- 同一对左右 clip 上，push 与 dissolve、luma wipe 互斥；冲突时诚实拒绝，不叠加两种转场。

### 3.2 准入

- `s2_program_effects.dart`：把 `studio.fx/pushTransition` 加入与 luma wipe 同类的识别，不加入 `s2AdmittedTransitionKinds`。
- `transitions` 中任何非 `dissolve` 的 `kind`（包括 `push`）继续 `S2_TRANSITION_KIND_UNSUPPORTED`，预览与导出 `BOTH_REFUSE`。
- 参数非法：`direction` 不在四个值内、参数集合不封闭、左右 clip 不相邻、`cut/before/after` 不在帧上、片段不是 linear rate=1、手柄不足 → 沿用 luma wipe 的 `UNSUPPORTED_EDIT_TECHNIQUE`（手柄不足沿用其手柄检查）。不新造与现有含义重复的码。
- `local_admission.dart`：把已准入的 sequence push 效果列入「未被片段消费也可接受」的例外，并加 `requirePushTransitionProfile`，规则对齐 luma wipe。

### 3.3 进度与像素规则

- 进度 `p` 与 luma wipe 同一公式：`p = clamp((t-(cut-before))/(before+after), 0, 1)`，按交付帧时刻取样；`p=0` 为纯左片段，`p=1` 为纯右片段。线性进度，不加缓动（schema `curve` 只有 `linear`，luma wipe 也是线性进度）。
- 位移（画布宽 `W`、高 `H`）：
  - 水平：`s = 2 × round_half_even(p × W / 2)`，即取最接近的偶数像素；`p=0` → 0，`p=1` → `W`（`W` 为偶数）。
  - 垂直：`s = 2 × round_half_even(p × H / 2)`，同理。
  - 取偶数是为了让位移后两路的 4:2:0 色度采样位置与原图一致，不在转场内部再做一次色度重采样。
- 放置（以 `left` 为例，在每路 transform/opacity 之后的画布尺寸画面上）：左片段放到 `x - s`，右片段放到 `x - s + W`；目标像素落在哪一路范围内就取哪一路，越界部分不画。其他方向同理。两路在画布上首尾相接，不留缝、不重叠。
- 位移是整像素拷贝，不做插值、不做混合。某一路因 transform 产生的黑边或透明区域，按该路 transform 后的结果原样移动；节目画布底色仍为不透明黑。
- 在哪一表示上移动：与 dissolve / luma wipe 相同，在两路 transform/opacity 之后的场景线性 RGB 缓冲上移动，再按同一编码曲线写回 RGBA，之后走同一 RGBA → YUV420 路径。

### 3.4 在管线中的位置

`S1NativeCpuFrameSource`（`TimelineVideoGraph` 采样 → native `sm_preview` 两路节点）内，与 `render_dissolve_frame` / `render_luma_wipe_frame` 同一阶段新增 `render_push_frame`；之后回到 `S1ProgramCompositor`，依次文件 LUT → S4 字幕 → 最终 YUV420。监视器与 `encodeS1ProgramFrameSequence` 都经这一来源取帧，所以两边画的是同一张带 push 的节目帧。

- `TimelineVideoPoint` 新增可空 `push`（方向 + 进度），与 `lumaWipe` 并列；`sample` 在 push 窗口内返回 `secondary` 与 `push`。
- 导出段配方新增 `push`（`direction` + `progress[]`），与 luma wipe 一样不写 `mixFramesQ16`。
- native 预览与导出配方解析处显式放行 `push`，并拒绝 `push` 与 `mixQ16` / `mixFramesQ16` / `lumaWipe` 同时出现。
- 绝不使用 ffmpeg `xfade` 或其他滤镜图生成转场。

### 3.5 裁剪、缩放、多轨与尺寸 remap

- 片段自身的 crop / transform2d / opacity / colorBasic：在各路进入 push 之前照常生效，push 只移动结果。
- 文件 LUT：在 push 之后对合成好的节目帧整体生效，因此接缝两侧用同一 LUT。
- 字幕：在 LUT 之后画，不随 push 移动。
- 多轨：push 效果 owner 是 sequence，逐轨副本会保留它。若 push 所在轨不是当前副本保留的轨，引用的 clip 已被删。提案：逐轨副本中，push 的 `trackId` 不是保留轨时，从该副本移除这个 push 效果（它属于另一轨，不影响本轨画面）；保留轨上的 push 正常求值。不得因此把整条多轨工程拒绝，也不得静默把保留轨上的 push 变成硬切。dissolve 在多轨下的现有 `REF_NOT_FOUND` 行为不在本刀修改。
- 导出尺寸 remap（等比缩小/放大/补黑边）与帧率复制/丢弃发生在合成之后，对带 push 的最终节目帧照常生效，规则不变。

### 3.6 音频

- push 不改变节目声音，不自动加音频淡化或交叉淡化（沿用设计 4.5）。不新增 `audioMix`。

## 4. 改动文件清单（审核通过后的编码阶段）

| 文件 | 改动 |
| --- | --- |
| 新增 `packages/studio_document/lib/push_transition.dart` | 类型常量、参数封闭校验、进度、位移公式、profile 检查（对齐 `luma_wipe.dart`） |
| `packages/studio_document/lib/edit_algebra.dart` | `SetPushTransition` / `RemovePushTransition` 与逆操作/撤销 |
| `packages/studio_document/lib/local_admission.dart` | 准入例外 + `requirePushTransitionProfile` |
| `packages/studio_document/lib/s2_program_effects.dart` | 识别 push 效果；`transitions` 非 dissolve 仍拒绝 |
| `packages/studio_document/lib/timeline_graph.dart` | `TimelineVideoPoint.push`、`sample`、导出段配方 `push` |
| `packages/studio_document/lib/s5_video_track_stack.dart` | 逐轨副本移除非本轨 push 效果（3.5） |
| `packages/studio_sdk/lib/studio_sdk.dart`、`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` | 预览配方传 `push`；多轨叠放路径传递 |
| `native/studio_media/src/studio_media.cpp` | `render_push_frame`；预览与导出配方解析放行 `push`；能力位 `pushTransitionCpuV1` |
| 新增测试 | 见第 5 节 |

不改：`schemas/project.schema.json`、`user_version=9`、`requireDissolveProfile` 对 `transitions` 的规则、S4 字幕绘制、文件 LUT 算法、音频求值。

## 5. 验收测试清单（仅限 Linux）

前提：`STUDIO_MEDIA_LIBRARY` 指向本工作区**重新编译**的 `libstudio_media.so`（native 有改动）；字幕用例写明 `STUDIO_CAPTION_FONT` 前提，无字体时仍诚实拒绝 `S1_CAPTIONS_UNSUPPORTED`。

新增 `packages/studio_sdk/test/preview_export_consistency/push_transition_compositor_20261217_test.dart`：

1. 四个方向各取窗口起点、1/4、中点、3/4、窗口末端前后的交付帧：同一交付帧上，监视器显示（最终 YUV420 经 `preview_pixels`，`max_long_edge=0`）与 `encodeS1ProgramFrameSequence` 的 `preEncoderSamples` 经同一 `preview_pixels` 转换后 **0 差**。
2. 同一批帧以 libx264 `-qp 0` 编码再解码，Y/U/V 与预编码 YUV420 **0/0/0**。
3. 几何断言：`p=0` 帧等于无转场的左片段帧；窗口结束后第一帧等于右片段帧；中点帧左右两半分别来自两路，接缝位置等于 3.3 的偶数位移；位移为偶数。
4. push + 文件 LUT：LUT 在 push 之后整体生效，监视器与导出 0 差。
5. push + 字幕（有字体）：字幕不随 push 移动，监视器与导出 0 差。
6. push + 导出尺寸 remap（等比缩小、放大、补黑边各一）：`postRemapPreEncoderSamples` 与输出尺寸对照一致；`qp 0` 0 差。
7. 多轨：另一条视频轨上有 push 时，保留轨画面正确叠放，监视器与导出 0 差。
8. 拒绝：`transitions` 中 `kind: "push"` 仍 `S2_TRANSITION_KIND_UNSUPPORTED`（保留现有测试）；非法 `direction`、参数不封闭、同一对 clip 同时有 dissolve/luma wipe → 诚实拒绝；预览与导出 `BOTH_REFUSE`。
9. 音频：带 push 的工程导出音轨与同工程去掉 push 后相同。
10. 回归：dissolve、luma wipe 既有测试不变；`dart analyze` 0 error。

默认 CRF 23 的 H.264 成片差值只记录，不作为本刀通过条件。

## 6. 边界与不做

- 不做其他转场（slide、wipe 方向型、zoom 等）；它们继续诚实拒绝。
- 不做缓动曲线、不做转场音频淡化、不新增 `audioMix`。
- 不改 schema、不改 `user_version=9`、不用 ffmpeg `xfade`。
- 不做 UI 转场选择面板（如四家要求，另起一小刀送审）。
- 不做 Web、六端真机、全量跨平台用例；不合入 `main`；不推送。
- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`。

## 7. 请四位助手确认的点

1. 是否同意方案 B：push 存为 sequence 所属效果插件 `studio.fx/pushTransition`，不改 schema 与 `user_version=9`；`transitions` 里的 `kind: "push"` 继续拒绝。
2. 是否同意 `direction` 四向、默认 `left`，含义为画面被推向的方向。
3. 是否同意线性进度（与 luma wipe 同一公式）与偶数像素位移规则。
4. 是否同意参数非法沿用 `UNSUPPORTED_EDIT_TECHNIQUE`，非 dissolve 的 `transitions.kind` 沿用 `S2_TRANSITION_KIND_UNSUPPORTED`。
5. 是否同意多轨副本中移除非本轨的 push 效果，而不改 dissolve 在多轨下的现有行为。
6. 是否同意本刀不做 UI 入口。

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-17 | `push-transition-compositor-plan-20261217.md` | 全文新增 | 无 | 基于 `74c9a490` 只读核对，起草 push 转场按 luma wipe 先例进入同一节目合成器的规划，送四家审核；未编码、未推送 | 父助手委派：起草下一批预览与导出一致性规划 |
