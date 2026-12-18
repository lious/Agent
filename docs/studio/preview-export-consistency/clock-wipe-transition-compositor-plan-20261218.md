# 时钟径向擦除转场（Clock / Radial Wipe）进入节目合成器 · 预览↔导出一致性规划（G10，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（字幕导出、音频、美术设计、跨端）审核；四家同意之前不编码。
> 基线：`feat/studio-foundation-20261125` = `193af34c`（已合入 G1–G4、G3 变速曲线、G5 push、G6 slide、G7 硬边方向擦除 wipe、G8 Dip-to-Color 纯色过渡转场、**G9 圆形虹膜擦除转场 irisWipe**、File LUT、S4 字幕、多轨 source-over、视觉/字幕轨 M/S、字幕 Batch 2 Slice 1–2、音频 VoiceClone Slice 2 与 I-023 PulseAudio 启动/恢复预填充 Slice 1、跨端 Batch 3–4 与 **Batch 5 Slice 1 `ComputeSessionDispatcher`**、美术 UI Batch 2 与 **Batch 3 Slice 1 G7 wipe 检查器控件**）。
> 工作区：`/workspace/studio-pec-g10-plan-20261218`，分支 `jiujiu/pec-g10-plan-20261218`。不推送，不合入 `main`，不触碰共享检出 `/workspace/agent-foundation-20261125` 或任何其他工作区。
> **全局红线**：不改 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试、`packages/studio_editor_ui/`（**本刀零 UI**）；`packages/studio_document/lib/` 与 `packages/studio_sdk/lib/` 零新增 `dart:io` / `dart:ffi`；不接付费 API；不下载大模型权重。
> **口径诚实**：**预览与导出仍然不一致。** 本文通过及后续 Linux 实测全绿也不等于预览与导出整体一致，也不等于六端真机或商店发行已验收。Web 按用户 t581u 降低优先级，**不作为本批阻塞项**。

---

## 1. 基线 `193af34c` 只读代码盘点与缺口审计

> 对照 `docs/studio/preview-export-consistency/design.md`、`inventory.md`、`wipe-transition-compositor-plan-20261217.md`（G7）、`dip-to-color-transition-compositor-plan-20261218.md`（G8）、`iris-wipe-transition-compositor-plan-20261218.md`（G9）及 `193af34c` 真实代码。**不以**过时清单把已合入能力重列为待做缺口。

### 1.1 已经合入 `193af34c`、不要再当待做缺口

| 项 | 证据（`193af34c`） |
| --- | --- |
| 一份状态、一个合成器、两个出口 | `S1ProgramCompositor`；`ProgramCompositorMonitor`；`encodeS1ProgramFrameSequence` |
| 最终节目帧 YUV420 + BT.709 limited | `composeProgramYuv420` / `program-yuv420-before-first-encode` |
| `opacity` / `transform2d` / `colorBasic` / `crop` | `s2AdmittedEffectTypes`（`packages/studio_document/lib/s2_program_effects.dart`） |
| `dissolve` + `lumaWipe` + `push`（G5）+ `slide`（G6）+ `wipe`（G7）+ `dipToColor`（G8）+ **`irisWipe`（G9）** | `hasLumaWipe` / `hasPushTransition` / `hasSlideTransition` / `hasWipeTransition` / `hasDipToColorTransition` / `hasIrisWipeTransition`；`render_dissolve_frame` / `render_luma_wipe_frame` / `render_push_frame` / `render_slide_frame` / `render_wipe_frame` / `render_dip_to_color_frame` / `render_iris_wipe_frame` |
| 文件 LUT 读取 + 产品写入 | `SetFileLut` / `RemoveFileLut`；合成器内字幕前应用 |
| 尺寸 remap（缩小 / 放大 / 补黑边） | `same-aspect-proportional-*` / `different-aspect-fit-black-pad` |
| G1 H.264 CRF 码率档；G4 ProRes 口径 | 已合入；ProRes 格式变化记「未一致」 |
| 多轨 source-over；linear + piecewise；G3 变速曲线 | `s5_video_track_stack.dart`；`RetimeMap`；`studio.fx/speedCurve@1.0.0` |
| S3 节目声音；S4 字幕（有字体）；视觉/字幕轨 M/S | 已合入；无字体诚实拒 `S1_CAPTIONS_UNSUPPORTED` |
| 导出克隆 / 任务内固定 / 钉住 bake 诚实失败 | 已合入 |
| 字幕 Batch 2 Slice 1–2（动效 ASS 往返 + ASR 不覆盖手改） | 已合入 |
| 音频 VoiceClone Slice 2 + I-023 PulseAudio 预填充 Slice 1 | `7c641b28` 已合入 |
| 跨端 Batch 3–4 + **Batch 5 Slice 1（`ComputeSessionDispatcher`）** | `50815dc9` 已合入 |
| 美术设计 UI Batch 2 + **Batch 3 Slice 1（G7 wipe 检查器控件）** | `cb0a6cd4` 已合入 |

### 1.2 尚未进入同一节目合成器的真实缺口（对照 `193af34c`）

| 剩余缺口 | 现状 |
| --- | --- |
| **时钟径向擦除转场（Clock / Radial Wipe，12 点钟起顺/逆时针硬边扇形扫掠）** | **本刀 G10 目标**：`studio.fx/clockWipeTransition@1.0.0` 尚未存在；既有转场仅覆盖溶解、亮度擦除、推镜、滑入、线性四向擦除、纯色过渡、圆形虹膜，尚缺 12 点钟角向扇形扫掠转场 |
| 非黑序列背景色（`backgroundRGBA`） | 当前仅支持黑底；延后另案（需同步审查预乘黑底与补边语义） |
| 多轨混合模式（`blendMode`：multiply / screen / overlay） | `design.md` §4.7 明确时间线视频轨无 `blendMode` 字段；延后另案 |
| 音频片段交叉淡化（G5 音频侧） | 不在本刀范围；音频侧仍由音频助手把关 |
| Finisher bake 进合成器 | 钉住即拒；另案 |

### 1.3 与四位队友在途工作零重叠核对

| 队友 | 当前在途范围 | 本刀 G10 是否触碰 |
| --- | --- | --- |
| **字幕导出** | 基于主线盘点下一批字幕导出与样式规划（I-010） | **零触碰**（不改 `caption*`、`exportAnimatedAss`、`_plainCaptionControls`、不烧录） |
| **美术设计** | UI Batch 3 Slice 2（G8 `dipToColor` 检查器控件）及后续 Batch 4（G9 `irisWipe` 检查器控件） | **零触碰**（**本刀零 UI**，不改 `packages/studio_editor_ui/` 任何文件） |
| **跨端** | XD10 Batch 5 后续纯 Dart 切片（基于 `50815dc9`） | **零触碰**（不改 `studio_hw_codec_ports` / `studio_peer_ui` / `studio_peer_io` / `TrimPlanner` / XD10） |
| **音频** | I-023 PulseAudio 后续切片 / VoiceClone / Limiter / `SetAudioTrackState` | **零触碰**（不改 `pulse_playback.inc`、音频包与节目音轨求值，转场不修改音频 PCM） |

### 1.4 本刀对象选择（G10）与方案比较

**候选比较（按 `brainstorming` 评估 3 个剩余 PEC 候选缺口）：**

| 候选 | 产品价值（剪映 / Adobe 对齐） | 边界清晰度与风险 | 结论 |
| --- | --- | --- | --- |
| **A. 时钟径向擦除转场 Clock / Radial Wipe（`studio.fx/clockWipeTransition@1.0.0`）** | **高**：对齐 Adobe Premiere Pro 内置「Clock Wipe」与剪映「时钟擦除 / 扇形旋转擦除」，补齐时间线几何转场家族中与线性擦除、圆形虹膜完全正交的**角向极坐标扇形扫掠**能力 | **极清**：完全沿用 G5 push / G6 slide / G7 wipe / G8 dipToColor / G9 irisWipe 的 sequence 效果插件先例；像素中心 12 点钟起 `atan2` 硬边角向判定，顺/逆时针水平镜像对称，1/4、1/2、3/4 象限防冒充判定与所有已有 7 类转场完全正交；零 schema / 零 UI 改动 | **选定（G10）** |
| B. 非黑序列背景色（`backgroundRGBA`，`design.md` §3.3） | 中高 | 横跨 `TimelineVideoGraph`、`s5_video_track_stack`、`render_opacity_frame`（预乘黑底）、`different-aspect-fit-black-pad` 与导出补边，耦合面广且需单独审查预乘与补边语义 | 延后 |
| C. 多轨视频混合模式（`blendMode`：multiply / screen / overlay） | 中高 | `design.md` §4.7 明确时间线视频轨无 `blendMode` 字段，须先就轨道级数据契约单独送审，范围更大 | 延后 |

**存储与实现方案比较：**

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| 1. 扩展 `Transition.kind` = `clockWipe` | 改 `schemas/project.schema.json` | 字段名直观 | 破坏 schema `kind` 枚举与 `additionalProperties: false`，触发 `user_version=9` 风险 | **否** |
| **2. Sequence 效果插件 `studio.fx/clockWipeTransition@1.0.0`（推荐）** | 完全沿用 G5 push / G6 slide / G7 wipe / G8 dipToColor / G9 irisWipe 先例 | 不改 schema / `user_version=9`；命令、准入、指纹、多轨副本与 native 管线全部有现网验证模式 | 存储上位于 `effects[]` 而非 `transitions[]`，文档须写清 | **采用** |
| 3. FFmpeg `xfade=radial` | 导出滤镜图 | 写法短 | 违反 `design.md` §4.5，且监视器无法共用同一合成器 | **否** |
| 4. 借用 `render_wipe_frame` / `render_iris_wipe_frame` 冒充 | 省 C++ | — | **几何语义完全错误**（线性 wipe 切半平面、irisWipe 四象限镜像对称，均无法在 `p = 0.25` 时仅揭开右上单象限 Q1 或左上单象限 Q4） | **否** |

---

## 2. 数据契约、编辑代数、准入与八向双向互斥

### 2.1 常量与封闭参数（拟新增 `packages/studio_document/lib/clock_wipe_transition.dart`，纯 Dart 零 `dart:io` / `dart:ffi`）

| 符号 | 值 |
| --- | --- |
| `clockWipeTransitionEffectType` | `'studio.fx/clockWipeTransition'` |
| `clockWipeTransitionPluginVersion` | `'1.0.0'` |
| `clockWipeTransitionRequiredFeature` | `'studio.craft.clock-wipe-transition.v1'` |
| `clockWipeTransitionDirections` | `const {'clockwise', 'counterClockwise'}` |
| `clockWipeTransitionDefaultDirection` | `'clockwise'`（默认：从 12 点钟顺时针扫掠露出入画 B） |
| `clockWipeTransitionCpuReferenceEnabled` | `true` |

**封闭参数集合**（严格 8 键，多键、缺键或类型非法一律抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE')`）：

- `sequenceId`：非空 `String`
- `trackId`：非空 `String`
- `leftClipId`：非空 `String`
- `rightClipId`：非空 `String`
- `cut`：有理时间 `Q`
- `before`：有理时间 `Q`（`>= 0`）
- `after`：有理时间 `Q`（`>= 0` 且 `before + after > 0`）
- `direction`：`String`，严格属于 `{'clockwise', 'counterClockwise'}`（默认 `'clockwise'`）。
- **禁止额外参数**：`startAngle` / `centerX` / `centerY` / `feather` / `softness` / `mode` / `colorRgb` / `easing` / `invert` / `spokes` / `aspect` 等均不得出现，违者一律抛 `UNSUPPORTED_EDIT_TECHNIQUE`。

### 2.2 进度与 12 点钟时钟径向扫掠几何语义（Dart 与 C++ 共享同一数学定义）

- **进度函数**（与 luma wipe / push / slide / wipe / dipToColor / irisWipe 完全同源）：
  - `clockWipeProgress(Q t, Q cut, Q before, Q after) = clamp((t - (cut - before)) / (before + after), 0.0, 1.0)`
  - 端点精确：`t <= cut - before` → `0.0`；`t >= cut + after` → `1.0`。
- **像素中心极角规则（像素坐标空间 `+x` 向右、`+y` 向下，零羽化硬边、两侧画面均静止无平移无缩放）**：
  - 设画布尺寸为 `W × H`，画布几何中心为 `cx = W * 0.5`、`cy = H * 0.5`。
  - 像素 `(x, y)`（`0 <= x < W, 0 <= y < H`）取像素中心 `px = x + 0.5`、`py = y + 0.5`，相对中心位移：
    - `dx = px - cx`，`dy = py - cy`。
  - **端点短路**（确保端点 0 漂移）：
    - `p <= 0.0` → 100% 取出画 A（`left`）；
    - `p >= 1.0` → 100% 取入画 B（`right`）。
  - **12 点钟基准角（方向向量 `(0, -1)` 对应 `theta = 0`）**：
    - 常量 `kTwoPi = 2.0 * pi`（`6.28318530717958647692`）。
    - **中心点确定性决胜**：当 `dx == 0.0 && dy == 0.0`（仅在 `W` 与 `H` 同为奇数时的唯一中心像素）显式令 `theta = 0.0`（在 `0 < p < 1` 时恒满足 `theta < sweep` → 确定性选 B，消除任何平台 `atan2(0, -0)` 符号差异）。
    - 非中心像素：
      - `direction == 'clockwise'`：`theta = atan2(dx, -dy)`；
      - `direction == 'counterClockwise'`：`theta = atan2(-dx, -dy)`；
      - 归一化至 `[0, 2π)`：若 `theta < 0.0` 则 `theta += kTwoPi`；若因浮点极近 `0` 舍入导致 `theta >= kTwoPi` 则夹紧为 `0.0`。
    - 扫掠角：`sweep = p * kTwoPi`。
    - 像素选择规则：`theta < sweep` 取入画 B（`right`），否则取出画 A（`left`）。
  - **方向水平镜像对称性质**：
    - 对任意不在射线边界上的像素 `(x, y)`，`clockwise` 在 `(x, y)` 的 A/B 选择与 `counterClockwise` 在水平镜像像素 `(W - 1 - x, y)` 的选择完全一致。
  - **关键进度防冒充象限矩阵**（Q1 右上 `dx>0, dy<0`；Q2 右下 `dx>0, dy>0`；Q3 左下 `dx<0, dy>0`；Q4 左上 `dx<0, dy<0`）：
    - `p = 0.25`（`sweep = π/2`）：`clockwise` 仅 **Q1 = B**、Q2/Q3/Q4 = A；`counterClockwise` 仅 **Q4 = B**、Q1/Q2/Q3 = A。
    - `p = 0.50`（`sweep = π`）：`clockwise` 右半（Q1+Q2）= B、左半（Q3+Q4）= A；`counterClockwise` 左半（Q4+Q3）= B、右半（Q1+Q2）= A。
    - `p = 0.75`（`sweep = 3π/2`）：`clockwise` 三象限（Q1+Q2+Q3）= B、仅 **Q4 = A**；`counterClockwise` 三象限（Q4+Q3+Q2）= B、仅 **Q1 = A**。
- **本刀不做**：自定义起始角度（非 12 点钟）、自定义圆心偏移、多扇叶/风车（multi-spoke）、边缘羽化/抗锯齿半透明混合、缓动曲线、音频交叉淡化、UI 入口。

### 2.3 编辑代数（`packages/studio_document/lib/edit_algebra.dart`）

- 新增两条命令（对齐 `SetIrisWipeTransition` / `RemoveIrisWipeTransition`）：
  - `SetClockWipeTransition({required String sequenceId, required String trackId, required String leftClipId, required String rightClipId, required Q cut, required Q before, required Q after, String direction = clockWipeTransitionDefaultDirection})`
  - `RemoveClockWipeTransition({required String sequenceId, required String trackId, required String leftClipId, required String rightClipId})`
- 规则完全对齐 `_irisWipeTransitionEdit` / `_dipToColorTransitionEdit` / `_wipeTransitionEdit`：
  - 校验 `direction ∈ {'clockwise', 'counterClockwise'}`，非法抛 `UNSUPPORTED_EDIT_TECHNIQUE`。
  - 写入时把效果挂到 `sequences[0]`（`owner: {'kind': 'sequence', 'id': sequenceId}`），同步向 `requiredFeatures` 加入 `studio.craft.clock-wipe-transition.v1`；移除后若工程不再存在任何 `clockWipeTransition` 效果则摘除该 feature。
  - 同值重复写入为真 no-op（不递增序列版本）；正常变更递增序列版本，完整支持逆操作 / undo / redo / 快照。**不触碰 `field_invert.dart`。**

### 2.4 准入、S2 表面、指纹、资源闭包与多轨副本

1. **本地准入**（`packages/studio_document/lib/local_admission.dart`）：
   - 在已准入 sequence 效果白名单中加入 `isAdmittedSequenceClockWipeTransition(d, e)`；调用 `requireClockWipeTransitionProfile(d)`。
   - `requireClockWipeTransitionProfile(d)` 校验规则与 `requireIrisWipeTransitionProfile` 逐项对齐：
     - `pluginVersion == '1.0.0'`；`owner == {'kind': 'sequence', 'id': seq['id']}`；`extensions` 空；`keyframes` 空。
     - `requireClosedClockWipeParameters(p)` 通过。
     - `left` / `right` / `track` 存在（缺则 `REF_NOT_FOUND`）；同轨相邻（`track['sequenceId'] == p['sequenceId']`、`left['trackId'] == track['id']`、`right['trackId'] == track['id']`、`leftEnd == cut == rightStart`，否则 `UNSUPPORTED_EDIT_TECHNIQUE`）。
     - `before >= 0`、`after >= 0`、`before + after > 0`；`cut` / `before` / `after` 按序列帧率 `Rounding.tiesToEven` 帧对齐（否则 `UNSUPPORTED_EDIT_TECHNIQUE`）。
     - 两侧 clip 均满足：`timeMap.kind == 'linear'` 且 `rate == 1`、`source.kind == 'asset'`、未挂 `studio.fx/speedCurve`（否则 `UNSUPPORTED_EDIT_TECHNIQUE`）。
     - 句柄校验复用 `lumaHandlesAvailable(left, right, before, after, assets)`（不足抛 `HANDLE_UNAVAILABLE`）。
     - 同轨转场窗口不可重叠（复用 `lumaWindowsOverlap`，重叠抛 `UNSUPPORTED_EDIT_TECHNIQUE`）。
2. **S2 表面**（`packages/studio_document/lib/s2_program_effects.dart`）：
   - `admitS2ProgramEffects` 新增可选参数 `bool hasClockWipeTransition = false`（保持向后兼容）。
   - `admitS2ProgramEffectsFromProjectJson` 识别 `{'studio.fx/clockWipeTransition', 'clockWipeTransition', 'clock_wipe_transition'}` 并将其归入 `hasClockWipeTransition`（独立于 `s2AdmittedEffectTypes`）。
   - `s2AdmittedTransitionKinds` **仍仅含** `{'dissolve'}`；`transitions[].kind` 为 `clockWipe` / `radialWipe` / `clock` / `irisWipe` / `dipToColor` / `wipe` / 其它均继续抛 `S2_TRANSITION_KIND_UNSUPPORTED`。
3. **定义指纹与资源闭包**：
   - `definition_fingerprint.dart`：按 push / slide / wipe / dipToColor / irisWipe 同类方式纳入 `requireClockWipeTransitionProfile` 挂钩（参数 `direction` 与窗口进入指纹）。
   - `resource_closure.dart`：无新外部资源引用，仅依赖已有 `left` / `right` clip 资产。
4. **多轨单轨切片副本**（`packages/studio_document/lib/s5_video_track_stack.dart`）：
   - 构造单轨临时工程用于逐轨取帧时，按 `irisWipeTransitionEffectType` / `dipToColorTransitionEffectType` 同类方式仅保留归属当前 `trackId` 的 `clockWipeTransitionEffectType`，并正确维护 `requiredFeatures`。

### 2.5 八向双向互斥（预览与导出 `BOTH_REFUSE`，统一沿用 `UNSUPPORTED_EDIT_TECHNIQUE`）

在以下 8 处双向登记互斥，不发明新拒绝码：

- `clock_wipe_transition.dart`、`iris_wipe_transition.dart`、`dip_to_color_transition.dart`、`wipe_transition.dart`、`slide_transition.dart`、`push_transition.dart`、`luma_wipe.dart`、`speed_curve.dart`：
  - 同一对 `(leftClipId, rightClipId)` 上，`clockWipe` 与 `dissolve`（`transitions[]`）/ `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / 另一 `clockWipe` 均互斥 → `UNSUPPORTED_EDIT_TECHNIQUE`。
  - 同轨所有转场窗口（跨 `dissolve` / `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `clockWipe`）两两不可重叠 → `UNSUPPORTED_EDIT_TECHNIQUE`。
  - 任一侧 clip 挂 `studio.fx/speedCurve` 或变速 `rate != 1` → `UNSUPPORTED_EDIT_TECHNIQUE`。

---

## 3. 原生合成器数学、配方契约与管线次序

### 3.1 配方与能力键（`packages/studio_media/lib/studio_media_io.dart` / `studio_sdk.dart` / `timeline_graph.dart`）

1. **原生能力键**（`native/studio_media/src/studio_media.cpp` `sm_capabilities`）：新增 `{"clockWipeTransitionCpuV1", true}`。
2. **预览单帧配方**（`studio_media_io.dart` `previewFrame`）：
   - 新增可选参数 `Map<String, dynamic>? clockWipe`；互斥计数纳入 `clockWipe`（任两类转场键同现即抛 `UNSUPPORTED_EDIT_TECHNIQUE`）；能力校验要求 `secondary != null && capabilities['clockWipeTransitionCpuV1'] == true`。
   - JSON 键：`'clockWipe': {'direction': direction, 'progress': p}`（`direction ∈ {'clockwise', 'counterClockwise'}`，`0.0 <= p <= 1.0`）。
3. **导出分片配方**（`studio_sdk.dart` / `timeline_graph.dart`）：
   - 与 `irisWipe` / `dipToColor` / `wipe` 同一结构：`'clockWipe': {'direction': direction, 'progress': [p_0, ..., p_{L-1}]}`（数组长度必须等于分片帧数 `length`，否则 native 拒 `UNSUPPORTED_EDIT_TECHNIQUE`）。
   - 无 `secondary` 时携带 `clockWipe` 同样拒 `UNSUPPORTED_EDIT_TECHNIQUE`（复用导出无 secondary 守卫与 `DISSOLVE_RECIPE_FIELDS` 校验）。

### 3.2 `render_clock_wipe_frame` 精确算法（`native/studio_media/src/studio_media.cpp`）

```cpp
struct ClockWipeTransition {
  double p = 0.0;
  std::string direction = "clockwise"; // "clockwise" | "counterClockwise"
};
```

1. **参数解析** `parse_clock_wipe_transition(const J &v, const J *progress = nullptr)`：
   - 校验 `v` 为对象且含字符串 `direction ∈ {"clockwise", "counterClockwise"}`；`p` 为有限实数且 `0.0 <= p <= 1.0`；违者抛 `Error("UNSUPPORTED_EDIT_TECHNIQUE")`。
2. **源画幅校验与端点短路**（保证端点 0 漂移）：
   - 若 `!a || !b || a->width != b->width || a->height != b->height` → 抛 `Error("DISSOLVE_SOURCE_MISMATCH")`。
   - `clock.p <= 0.0` → 直接调用 `render_opacity_frame(dst, a, opacity_a, scaler, check, ta)` 返回（100% A，0 漂移）；
   - `clock.p >= 1.0` → 直接调用 `render_opacity_frame(dst, b, opacity_b, scaler, check, tb)` 返回（100% B，0 漂移）。
3. **双路线性 RGB 采样**：
   - 调用 `render_opacity_frame(dst, a, opacity_a, scaler, check, ta, &left)` 与 `render_opacity_frame(dst, b, opacity_b, scaler, check, tb, &right)`（完整继承各片段已准入的 `crop -> transform2d -> colorBasic -> opacity`）。
4. **逐像素硬边时钟角向选择**：
   - `constexpr double kTwoPi = 6.28318530717958647692;`
   - `const double cx = W * 0.5, cy = H * 0.5;`
   - `const bool is_cw = (clock.direction == "clockwise");`
   - `const double sweep = clock.p * kTwoPi;`
   - 对 `y ∈ [0, H)`（每 32 行调用 `if (check) check();` 响应取消），对 `x ∈ [0, W)`：
     - `const double dx = (x + 0.5) - cx, dy = (y + 0.5) - cy;`
     - `double theta = 0.0;`
     - `if (dx != 0.0 || dy != 0.0) {`
     - `  theta = is_cw ? std::atan2(dx, -dy) : std::atan2(-dx, -dy);`
     - `  if (theta < 0.0) theta += kTwoPi;`
     - `  if (theta >= kTwoPi) theta = 0.0;`
     - `}`
     - `const bool use_incoming = (theta < sweep);`
     - `const float *src = use_incoming ? &right[at * 3] : &left[at * 3];`
     - 按与 `render_iris_wipe_frame` / `render_wipe_frame` 完全相同的 BT.709 正向 OETF（`src[c] < 0.018f ? src[c] * 4.5f : 1.099f * std::pow(src[c], 0.45f) - 0.099f`）量化到 `uint8_t`，`alpha = 255`。
5. **统一输出转换**：
   - 通过与 `render_iris_wipe_frame` / `render_dip_to_color_frame` / `render_wipe_frame` 完全相同的 `SwsContext`（`AV_PIX_FMT_RGBA -> AV_PIX_FMT_YUV420P`，`SWS_CS_ITU709` full→limited）输出到 `dst`。

### 3.3 节目合成管线次序与节目音频不变性

- **画面管线次序**（严格保持不回退）：
  `单片段 crop -> transform2d -> colorBasic -> opacity` → **`render_clock_wipe_frame`** → `多轨 source-over` → **`File LUT`** → **`S4 工程字幕`** → 单张最终 BT.709 limited YUV420p 节目帧（由 `ProgramCompositorMonitor` 与 `encodeS1ProgramFrameSequence` 共用）。
- **节目音频不变性**：`clockWipeTransition` 仅作用于视频轨两片段切点；**绝不**添加音频交叉淡化、**绝不**改动节目音频求值（`product_shell_program_audio_evaluator.dart`）、`pulse_playback.inc`、`SetAudioTrackState`、`syncLock` 或 Limiter；有/无 `clockWipe` 转场时，节目音频 PCM 逐样本比特级一致。

---

## 4. 拟改动文件清单与明确不触碰边界（编码阶段，四家齐票后实施）

### 4.1 拟新增 / 修改文件

| 层级 | 文件 | 变更说明 |
| --- | --- | --- |
| 纯 Dart 文档层 | `packages/studio_document/lib/clock_wipe_transition.dart`（新增） | 常量、8 键封闭校验、`clockWipeProgress`、像素中心角向参考函数、`requireClockWipeTransitionProfile`、与其余 7 类转场及 speedCurve 互斥校验（零 `dart:io` / `dart:ffi`） |
| 纯 Dart 文档层 | `packages/studio_document/lib/studio_document.dart` | 导出 `clock_wipe_transition.dart` |
| 纯 Dart 文档层 | `packages/studio_document/lib/edit_algebra.dart` | 新增 `SetClockWipeTransition` / `RemoveClockWipeTransition` 及逆操作/快照支持 |
| 纯 Dart 文档层 | `packages/studio_document/lib/local_admission.dart` | 接入 `isAdmittedSequenceClockWipeTransition` 与 `requireClockWipeTransitionProfile` |
| 纯 Dart 文档层 | `packages/studio_document/lib/s2_program_effects.dart` | 新增 `hasClockWipeTransition` 可选参数与插件 id 识别 |
| 纯 Dart 文档层 | `packages/studio_document/lib/definition_fingerprint.dart` | 纳入 `clockWipeTransition` 指纹挂钩 |
| 纯 Dart 文档层 | `packages/studio_document/lib/s5_video_track_stack.dart` | 单轨切片副本保留归属当前 `trackId` 的 `clockWipeTransition` |
| 纯 Dart 文档层 | `packages/studio_document/lib/timeline_graph.dart` | 采样与编译透传 `clockWipe` 转场参数 |
| 纯 Dart 互斥登记 | `iris_wipe_transition.dart` / `dip_to_color_transition.dart` / `wipe_transition.dart` / `slide_transition.dart` / `push_transition.dart` / `luma_wipe.dart` / `speed_curve.dart` | 双向登记与 `clockWipeTransition` 的切点/窗口互斥 |
| 媒体与 SDK 桥接 | `packages/studio_media/lib/studio_media_io.dart`、`packages/studio_sdk/lib/studio_sdk.dart` | `previewFrame` 与导出分片透传 `clockWipe` 配方与互斥/能力守卫（`studio_sdk/lib/` 零新增 `dart:io`） |
| 原生合成器 | `native/studio_media/src/studio_media.cpp` | `ClockWipeTransition`、`parse_clock_wipe_transition`、`render_clock_wipe_frame`、预览/导出分发与无 secondary 守卫、`clockWipeTransitionCpuV1` |
| 测试（新增 3 文件） | `packages/studio_document/test/clock_wipe_transition_math_20261218_test.dart`、`packages/studio_document/test/clock_wipe_transition_admit_edit_20261218_test.dart`、`packages/studio_sdk/test/preview_export_consistency/clock_wipe_transition_compositor_20261218_test.dart` | 见 §5 验收矩阵 |

### 4.2 明确不触碰边界

- `packages/studio_editor_ui/`（零 UI 改动，不与美术设计 UI Batch 3/4 冲突）
- `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、`field_invert.dart`、所有冻结测试
- `native/studio_media/src/pulse_playback.inc`、`audio_io.inc`、`product_shell_program_audio_evaluator.dart`、VoiceClone、Limiter、`SetAudioTrackState`、`syncLock`
- 字幕导出侧车（`caption_motion_ass` / `writeAnimatedAssSidecar`）、`_plainCaptionControls()`、烧录路径
- `packages/studio_hw_codec_ports/`、`packages/studio_peer_ui/`、`packages/studio_peer_io/`、XD10 跨端调度与 `TrimPlanner`

---

## 5. 验证与防冒充验收矩阵（仅 Linux 本地验证，严格 TDD）

### 5.1 纯 Dart 数学、准入与编辑代数单测

1. `clock_wipe_transition_math_20261218_test.dart`：
   - `clockWipeProgress` 端点精确（`0.0` / `0.25` / `0.5` / `0.75` / `1.0`、越界截断、非整数帧率 `30000/1001`）；
   - 像素中心角向参考函数：`p = 0.25 / 0.5 / 0.75` 四象限归属、`clockwise` 与 `counterClockwise` 水平镜像对称、奇数画布中心 `(dx==0 && dy==0)` 确定性选 B；
   - 封闭参数校验（缺键、多余键如 `startAngle` / `feather` / `centerX`、非法 `direction` 均抛 `UNSUPPORTED_EDIT_TECHNIQUE`）。
2. `clock_wipe_transition_admit_edit_20261218_test.dart`：
   - `SetClockWipeTransition` / `RemoveClockWipeTransition` 写入、同值真 no-op、版本递增、undo/redo/快照、`requiredFeatures` 增删；
   - `REF_NOT_FOUND`、`HANDLE_UNAVAILABLE`、非相邻切点、非帧对齐、`rate != 1`、`speedCurve` 互斥；
   - 8 向双向互斥（`dissolve` / `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / 同切点重复 `clockWipe`）与同轨重叠窗口拒 `UNSUPPORTED_EDIT_TECHNIQUE`；
   - `transitions[].kind = 'clockWipe'` / `'radialWipe'` / `'clock'` 仍拒 `S2_TRANSITION_KIND_UNSUPPORTED`。

### 5.2 端到端预览↔导出一致性与防冒充矩阵（`clock_wipe_transition_compositor_20261218_test.dart`）

| # | 场景 | 必须断言的硬条件 |
| --- | --- | --- |
| 1 | `direction = 'clockwise'` `p = 0.25` 单象限防冒充 + 预览↔导出一致 | 同一交付帧上 `ProgramCompositorMonitor` 与 `encodeS1ProgramFrameSequence` YUV420p 逐字节 0 差；**仅 Q1 右上采样点精确落入 B 色域，Q2 右下 / Q3 左下 / Q4 左上全部精确落入 A 色域** → 数学上不可能被 `dissolve` / `push` / `slide` / 四向 `wipe` / `dipToColor` / `irisWipe` 冒充 |
| 2 | `direction = 'counterClockwise'` `p = 0.25` 单象限防冒充 + 水平镜像对称 | **仅 Q4 左上精确落入 B 色域，Q1 / Q2 / Q3 全部精确落入 A 色域**；与 `clockwise` 呈严格水平镜像对称且预览↔导出 YUV420p 0 差 |
| 3 | `p = 0.50` 半幅扫掠（`clockwise` 右半 vs `counterClockwise` 左半） | `clockwise` 时 Q1+Q2 = B、Q3+Q4 = A；`counterClockwise` 时 Q4+Q3 = B、Q1+Q2 = A；预览↔导出 0 差 |
| 4 | `p = 0.75` 三象限扫掠（`clockwise` 仅留 Q4 vs `counterClockwise` 仅留 Q1） | `clockwise` 时 Q1+Q2+Q3 = B、仅 Q4 = A；`counterClockwise` 时 Q4+Q3+Q2 = B、仅 Q1 = A；预览↔导出 0 差 |
| 5 | 端点短路 0 漂移 | `p = 0.0` 与单播 A 逐字节 0 差；`p = 1.0` 与单播 B 逐字节 0 差 |
| 6 | 多轨 `source-over` 叠加 | 底轨带 `clockWipe`、顶轨带半透明覆盖层时，预览与导出 YUV420p 0 差 |
| 7 | `clockWipe -> File LUT -> S4 字幕` 管线次序 | 带文件 LUT 与工程字幕（有字体）时，LUT 先于字幕生效、预览与导出 YUV420p 0 差 |
| 8 | 节目音频 PCM 不变性 | 含音频轨工程在有/无 `clockWipe` 下，节目音频 PCM 逐样本比特级一致（0 差异） |
| 9 | 8 向互斥 `BOTH_REFUSE` | 与 `dissolve` / `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `speedCurve` 共存时，预览与导出均抛 `UNSUPPORTED_EDIT_TECHNIQUE` |
| 10 | 无字体诚实拒收回归 | 含 `clockWipe` + 工程字幕且无可用字体时，仍诚实抛 `S1_CAPTIONS_UNSUPPORTED` |
| 11 | 既有 G7 `wipe` / G8 `dipToColor` / G9 `irisWipe` 回归 | `wipe_transition_compositor_20261217_test.dart`、`dip_to_color_transition_compositor_20261218_test.dart` 与 `iris_wipe_transition_compositor_20261218_test.dart` 全绿 |

### 5.3 诚实声明

- 编码与测试仅在云端 Linux 环境（`dart analyze` + `flutter test --no-pub` + 重编 Linux `libstudio_media.so`）执行与报告。
- **不宣称** Windows / macOS / iOS / Android / Web 真机通过，**不宣称**时间线预览与导出整体已一致，**不修改** `remainingAcceptance`。

---

## 6. 风险与回滚策略

- **风险 1**：与 G5–G9 互斥漏登记导致某对转场在预览或导出单边放行 → 通过 8 处双向登记 + 单元测试矩阵 + native 配方互斥守卫三重兜底。
- **风险 2**：`atan2` 在 12 点钟（`dx = 0, dy < 0`）、`-0.0` 或奇数画布中心 `(dx = 0, dy = 0)` 产生边界漂移 → 显式中心决胜（`theta = 0.0`）、负角加 `kTwoPi` 且对 `>= kTwoPi` 夹紧回 `0.0`、端点 `p <= 0 / p >= 1` 短路，并以奇数/偶数画布单测直接锁定。
- **回滚**：全改动聚焦单一独立插件 `studio.fx/clockWipeTransition@1.0.0`，零 schema / 零迁移 / 零 UI 变更，可整提交安全 `git revert`。

---

## 7. 提请四家互审关注点

1. **@字幕导出**：是否确认本刀零触碰字幕侧车导出（`caption_motion_ass` / `writeAnimatedAssSidecar`）、`_plainCaptionControls()` 与烧录路径，且严格保留 `clockWipe -> File LUT -> S4 字幕` 次序与无字体 `S1_CAPTIONS_UNSUPPORTED`？
2. **@音频**：是否确认本刀仅作用于双视频片段切点，零触碰 `pulse_playback.inc`、`SetAudioTrackState`、`syncLock`、Limiter、VoiceClone 与音频片段淡化（G5），并包含节目音频 PCM 逐样本不变回归？
3. **@美术设计**：是否确认本刀零 UI 改动（不触碰 `packages/studio_editor_ui/`），与 UI Batch 3/4 零重叠，且纯 Dart `SetClockWipeTransition` / `RemoveClockWipeTransition` + `direction ∈ {'clockwise', 'counterClockwise'}` 便于后续检查器动效页自然接入？
4. **@跨端**：是否确认 `packages/studio_document/lib/` 与 `packages/studio_sdk/lib/` 零新增 `dart:io` / `dart:ffi`，仅声明 Linux 本地实测、不宣称六端真机通过，且与 XD10 Batch 5 / `studio_hw_codec_ports` / `studio_peer_ui` 零冲突？

---

## 8. 自审清单

| 检查项 | 核查结果 |
| --- | --- |
| 是否把已合入 `193af34c` 的 G1–G9 / File LUT / 多轨 / S3 / S4 / 队友已合入切片重列为待做缺口？ | **否**（§1.1 已逐项核对） |
| 是否与四位队友在途工作（字幕下一批规划、美术 UI Batch 3 Slice 2/Batch 4、跨端 Batch 5 后续切片、音频 I-023/VoiceClone）重叠？ | **否**（§1.3 + 零 UI） |
| 是否重开音频片段淡化（G5）或修改 schema / `user_version=9` / `LICENSE.core` / `remainingAcceptance` / 冻结测试？ | **否**（§1.2 / §4.2） |
| 所有接口名、符号、拒绝码、C++ 配方键是否均已对照 `193af34c` 实码核实？ | **是**（已核对 `iris_wipe_transition.dart`、`dip_to_color_transition.dart`、`s2_program_effects.dart`、`studio_media_io.dart`、`studio_media.cpp`） |
| 是否存在 `TBD` / `TODO` / 模糊占位符？ | **无** |
| 是否诚实保持「仅 Linux 验证、未宣称整体一致或六端通过」口径？ | **是**（文首 + §5.3） |

---

## 9. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `clock-wipe-transition-compositor-plan-20261218.md` | 全文新增 | 无 | 基于 `193af34c` 只读盘点选定 G10 时钟径向擦除转场（`studio.fx/clockWipeTransition@1.0.0`）进入同一节目合成器；明确 8 键封闭参数（`direction ∈ {'clockwise', 'counterClockwise'}`）、像素中心 12 点钟起 `atan2` 硬边角向扫掠算法、8 向双向互斥、管线次序与 Linux 11 项防冒充验收矩阵（覆盖 `p=0.25/0.50/0.75` 象限矩阵）；纯文档零产品代码、零 UI、未推送 | 持续推进时间线预览↔导出一致性；遵循四步流程 Stage 1（`brainstorming` + `writing-plans`），送四家互审 |
