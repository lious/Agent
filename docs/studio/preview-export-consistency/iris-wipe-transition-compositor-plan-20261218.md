# 圆形虹膜擦除转场（Iris / Circle Wipe）进入节目合成器 · 预览↔导出一致性规划（G9，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（字幕导出、音频、美术设计、跨端）审核；四家同意之前不编码。
> 基线：`feat/studio-foundation-20261125` = `2c4d20d9`（已合入 G1–G4、G3 变速曲线、G5 push、G6 slide、G7 硬边方向擦除 wipe、**G8 Dip-to-Color 纯色过渡转场**、File LUT、S4 字幕、多轨 source-over、视觉/字幕轨 M/S、字幕 Batch 2 Slice 1–2、音频 VoiceClone Slice 2 与 I-023 PulseAudio 启动/恢复预填充 Slice 1、跨端 Batch 3 与 Batch 4 Slice A–B、美术 UI Batch 2 Slice 1–2）。
> 工作区：`/workspace/studio-pec-g9-plan-20261218`，分支 `jiujiu/pec-g9-plan-20261218`。不推送，不合入 `main`，不触碰共享检出 `/workspace/agent-foundation-20261125` 或任何其他工作区。
> **全局红线**：不改 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试、`packages/studio_editor_ui/`（**本刀零 UI**）；`packages/studio_document/lib/` 与 `packages/studio_sdk/lib/` 零新增 `dart:io` / `dart:ffi`；不接付费 API；不下载大模型权重。
> **口径诚实**：**预览与导出仍然不一致。** 本文通过及后续 Linux 实测全绿也不等于预览与导出整体一致，也不等于六端真机或商店发行已验收。Web 按用户 t581u 降低优先级，**不作为本批阻塞项**。

---

## 1. 基线 `2c4d20d9` 只读代码盘点与缺口审计

> 对照 `docs/studio/preview-export-consistency/design.md`、`inventory.md`、`wipe-transition-compositor-plan-20261217.md`（G7）、`dip-to-color-transition-compositor-plan-20261218.md`（G8）及 `2c4d20d9` 真实代码。**不以**过时清单把已合入能力重列为待做缺口。

### 1.1 已经合入 `2c4d20d9`、不要再当待做缺口

| 项 | 证据（`2c4d20d9`） |
| --- | --- |
| 一份状态、一个合成器、两个出口 | `S1ProgramCompositor`；`ProgramCompositorMonitor`；`encodeS1ProgramFrameSequence` |
| 最终节目帧 YUV420 + BT.709 limited | `composeProgramYuv420` / `program-yuv420-before-first-encode` |
| `opacity` / `transform2d` / `colorBasic` / `crop` | `s2AdmittedEffectTypes`（`packages/studio_document/lib/s2_program_effects.dart`） |
| `dissolve` + `lumaWipe` + `push`（G5）+ `slide`（G6）+ `wipe`（G7）+ **`dipToColor`（G8）** | `hasLumaWipe` / `hasPushTransition` / `hasSlideTransition` / `hasWipeTransition` / `hasDipToColorTransition`；`render_dissolve_frame` / `render_luma_wipe_frame` / `render_push_frame` / `render_slide_frame` / `render_wipe_frame` / `render_dip_to_color_frame` |
| 文件 LUT 读取 + 产品写入 | `SetFileLut` / `RemoveFileLut`；合成器内字幕前应用 |
| 尺寸 remap（缩小 / 放大 / 补黑边） | `same-aspect-proportional-*` / `different-aspect-fit-black-pad` |
| G1 H.264 CRF 码率档；G4 ProRes 口径 | 已合入；ProRes 格式变化记「未一致」 |
| 多轨 source-over；linear + piecewise；G3 变速曲线 | `s5_video_track_stack.dart`；`RetimeMap`；`studio.fx/speedCurve@1.0.0` |
| S3 节目声音；S4 字幕（有字体）；视觉/字幕轨 M/S | 已合入；无字体诚实拒 `S1_CAPTIONS_UNSUPPORTED` |
| 导出克隆 / 任务内固定 / 钉住 bake 诚实失败 | 已合入 |
| 字幕 Batch 2 Slice 1–2（动效 ASS 往返 + ASR 不覆盖手改） | 已合入 |
| 音频 VoiceClone Slice 2 + I-023 PulseAudio 预填充 Slice 1 | `7c641b28` 已合入 |
| 跨端 Batch 3 + Batch 4 Slice A–B（`fromJson` / `ComputeCapabilityRouter`） | `bf6123c3` 已合入 |
| 美术设计 UI Batch 2 Slice 1–2（G6 控件 + File LUT 透传 + 跨端只读诊断卡片） | `46dcc431` 已合入 |

### 1.2 已经定下边界、不要当新规则重送审或重开

| 边界 | 依据 |
| --- | --- |
| 不合入 `main`；真机 / 付费 API / 商店发行不得标通过 | 用户长期约束 |
| Web 低优先级（非删除、非标通过） | t581u |
| 导出克隆不给用户单独编辑 UI | t561u |
| **音频片段淡化（G5）暂不实现** | `clip-fade-separate-storage-draft-20261211.md` 四家同意；**本刀 G9 是双视频片段切点转场，不碰音频片段淡化与 `clipGainsByClipId`** |
| 不发明音频码率档 kbps | `design.md` §3.10 |
| 全量跨平台 ≥10000 用例仍暂停 | t460u / t472u |
| 倒放 / 定格 / 光流 / 保调 | 仍拒绝；G3 明确未开 |
| 非黑序列背景色（`backgroundRGBA != [0,0,0,1]`）；总线音频效果；视频轨 `blendMode` | `design.md` §3.3 / §4.7 明确当前拒绝，本刀不碰 |
| Finisher bake 进合成器 | 钉住即拒；另案 |

### 1.3 与四位队友在途工作零重叠核对

| 队友 | 当前在途范围 | 本刀 G9 是否触碰 |
| --- | --- | --- |
| **字幕导出** | 基于主线盘点下一批字幕导出与样式规划（I-010） | **零触碰**（不改 `caption*`、`exportAnimatedAss`、`_plainCaptionControls`、不烧录） |
| **美术设计** | UI Batch 2 Slice 3（`TouchTrimPreviewOverlay`）及后续 UI Batch 3 规划（G7/G8 检查器控件接入） | **零触碰**（**本刀零 UI**，不改 `packages/studio_editor_ui/` 任何文件） |
| **跨端** | XD10 同会话跨设备算力调度下一批纯 Dart 规划（批量队列防超卖编排与对端断线重调度） | **零触碰**（不改 `studio_hw_codec_ports` / `studio_peer_ui` / `studio_peer_io` / `TrimPlanner` / XD10） |
| **音频** | I-023 PulseAudio 后续切片 / VoiceClone / Limiter / `SetAudioTrackState` | **零触碰**（不改 `pulse_playback.inc`、音频包与节目音轨求值，转场不修改音频 PCM） |

### 1.4 本刀对象选择（G9）与方案比较

在 `2c4d20d9` 中，`packages/` 与 `native/` 均无任何 `irisWipe` / `iris_wipe` / `circleWipe` 实现；G8 规划（`dip-to-color-transition-compositor-plan-20261218.md` §1.4 候选 C）已明确将**圆形虹膜擦除（iris / circle wipe）**列为 G8 之后的真实剩余 `BOTH_REFUSE` 缺口。

**候选比较（按 `brainstorming` 评估 3 个剩余 PEC 候选缺口）：**

| 候选 | 产品价值（剪映 / Adobe 对齐） | 边界清晰度与风险 | 结论 |
| --- | --- | --- | --- |
| **A. 圆形虹膜擦除转场 Iris / Circle Wipe（`studio.fx/irisWipeTransition@1.0.0`）** | **高**：对齐 Adobe Premiere Pro 内置「Iris Round」与剪映「圆形擦除 / 虹膜开合」，补齐继溶解、亮度擦除、推镜、滑入、线性方向擦除、纯色过渡之后的经典中心径向几何转场 | **极清**：完全沿用 G5 push / G6 slide / G7 wipe / G8 dipToColor 的 sequence 效果插件先例；像素中心欧氏距离正圆硬边，4 向镜像对称，防冒充判定与所有已有转场正交；零 schema / 零 UI 改动 | **选定（G9）** |
| B. 非黑序列背景色（`backgroundRGBA`，`design.md` §3.3） | 中高 | 横跨 `TimelineVideoGraph`、`s5_video_track_stack`、`render_opacity_frame`（预乘黑底）、`different-aspect-fit-black-pad` 与导出补边，耦合面广且需单独审查预乘与补边语义 | 延后 |
| C. 多轨视频混合模式（`blendMode`：multiply / screen / overlay） | 中高 | `design.md` §4.7 明确时间线视频轨无 `blendMode` 字段，须先就轨道级数据契约单独送审，范围更大 | 延后 |

**存储与实现方案比较：**

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| 1. 扩展 `Transition.kind` = `irisWipe` | 改 `schemas/project.schema.json` | 字段名直观 | 破坏 schema `kind` 枚举与 `additionalProperties: false`，触发 `user_version=9` 风险 | **否** |
| **2. Sequence 效果插件 `studio.fx/irisWipeTransition@1.0.0`（推荐）** | 完全沿用 G5 push / G6 slide / G7 wipe / G8 dipToColor 先例 | 不改 schema / `user_version=9`；命令、准入、指纹、多轨副本与 native 管线全部有现网验证模式 | 存储上位于 `effects[]` 而非 `transitions[]`，文档须写清 | **采用** |
| 3. FFmpeg `xfade=circleopen/circleclose` | 导出滤镜图 | 写法短 | 违反 `design.md` §4.5，且监视器无法共用同一合成器 | **否** |
| 4. 借用 `render_wipe_frame` / `render_dip_to_color_frame` 冒充 | 省 C++ | — | **几何语义完全错误**（线性 wipe 切分半平面，dipToColor 中点全帧纯色，均无法画出中心圆形孔径与四角保留原画） | **否** |

---

## 2. 数据契约、编辑代数、准入与双向互斥

### 2.1 常量与封闭参数（拟新增 `packages/studio_document/lib/iris_wipe_transition.dart`，纯 Dart 零 `dart:io` / `dart:ffi`）

| 符号 | 值 |
| --- | --- |
| `irisWipeTransitionEffectType` | `'studio.fx/irisWipeTransition'` |
| `irisWipeTransitionPluginVersion` | `'1.0.0'` |
| `irisWipeTransitionRequiredFeature` | `'studio.craft.iris-wipe-transition.v1'` |
| `irisWipeTransitionModes` | `const {'open', 'close'}` |
| `irisWipeTransitionDefaultMode` | `'open'`（默认：中心圆形向外展开露出入画 B） |
| `irisWipeTransitionCpuReferenceEnabled` | `true` |

**封闭参数集合**（严格 8 键，多键、缺键或类型非法一律抛 `StudioException('UNSUPPORTED_EDIT_TECHNIQUE')`）：

- `sequenceId`：非空 `String`
- `trackId`：非空 `String`
- `leftClipId`：非空 `String`
- `rightClipId`：非空 `String`
- `cut`：有理时间 `Q`
- `before`：有理时间 `Q`（`>= 0`）
- `after`：有理时间 `Q`（`>= 0` 且 `before + after > 0`）
- `mode`：`String`，严格属于 `{'open', 'close'}`（默认 `'open'`）。
- **禁止额外参数**：`centerX` / `centerY` / `feather` / `softness` / `aspect` / `shape` / `invert` / `direction` / `colorRgb` / `easing` 等均不得出现，违者一律抛 `UNSUPPORTED_EDIT_TECHNIQUE`。

### 2.2 进度与圆形虹膜几何语义

- **进度函数**（与 luma wipe / push / slide / wipe / dipToColor 完全同源）：
  - `irisWipeProgress(Q t, Q cut, Q before, Q after) = clamp((t - (cut - before)) / (before + after), 0.0, 1.0)`
  - 端点精确：`t <= cut - before` → `0.0`；`t >= cut + after` → `1.0`。
- **正圆几何规则（像素坐标空间、`pixelAspect == 1`，零羽化硬边、两侧画面均静止无平移无缩放）**：
  - 设画布尺寸为 `W × H`，画布几何中心为 `cx = W * 0.5`、`cy = H * 0.5`。
  - 最大角点欧氏距离（半对角线）：`R_max = hypot(cx, cy) = sqrt((W * 0.5)^2 + (H * 0.5)^2)`。
  - 像素 `(x, y)`（`0 <= x < W, 0 <= y < H`）取像素中心 `(x + 0.5, y + 0.5)`，其到画布中心距离平方为：
    - `dx = (x + 0.5) - cx`，`dy = (y + 0.5) - cy`，`d2 = dx * dx + dy * dy`。
  - **四象限精确镜像对称**：对任意 `(x, y)`，`(x, y)`、`(W - 1 - x, y)`、`(x, H - 1 - y)`、`(W - 1 - x, H - 1 - y)` 具有完全相同的 `d2`。
  - **`mode == 'open'`（中心展开）**：
    - 孔径半径 `r = p * R_max`，`r2 = r * r`；
    - `d2 <= r2` 取入画 B（`right`），`d2 > r2` 取出画 A（`left`）。
    - `p == 0.5` 时：画布中心严格取 B，四个角点 `(0, 0)` / `(W-1, 0)` / `(0, H-1)` / `(W-1, H-1)` 严格取 A。
  - **`mode == 'close'`（向心收缩）**：
    - 孔径半径 `r_close = (1.0 - p) * R_max`，`r2 = r_close * r_close`；
    - `d2 <= r2` 取出画 A（`left`），`d2 > r2` 取入画 B（`right`）。
    - `p == 0.5` 时：画布中心严格取 A，四个角点严格取 B。
- **本刀不做**：自定义圆心偏移、椭圆/星形/菱形异形擦除、边缘羽化/抗锯齿半透明混合、缓动曲线、音频交叉淡化、UI 入口。

### 2.3 编辑代数（`packages/studio_document/lib/edit_algebra.dart`）

- 新增两条命令（对齐 `SetDipToColorTransition` / `RemoveDipToColorTransition`）：
  - `SetIrisWipeTransition({required String sequenceId, required String trackId, required String leftClipId, required String rightClipId, required Q cut, required Q before, required Q after, String mode = irisWipeTransitionDefaultMode})`
  - `RemoveIrisWipeTransition({required String sequenceId, required String trackId, required String leftClipId, required String rightClipId})`
- 规则完全对齐 `_dipToColorTransitionEdit` / `_wipeTransitionEdit`：
  - 校验 `mode ∈ {'open', 'close'}`，非法抛 `UNSUPPORTED_EDIT_TECHNIQUE`。
  - 写入时把效果挂到 `sequences[0]`（`owner: {'kind': 'sequence', 'id': sequenceId}`），同步向 `requiredFeatures` 加入 `studio.craft.iris-wipe-transition.v1`；移除后若工程不再存在任何 `irisWipeTransition` 效果则摘除该 feature。
  - 同值重复写入为真 no-op（不递增序列版本）；正常变更递增序列版本，完整支持逆操作 / undo / redo / 快照。**不触碰 `field_invert.dart`。**

### 2.4 准入、S2 表面、指纹、资源闭包与多轨副本

1. **本地准入**（`packages/studio_document/lib/local_admission.dart`）：
   - 在已准入 sequence 效果白名单中加入 `isAdmittedSequenceIrisWipeTransition(d, e)`；调用 `requireIrisWipeTransitionProfile(d)`。
   - `requireIrisWipeTransitionProfile(d)` 校验规则与 `requireDipToColorTransitionProfile` 逐项对齐：
     - `pluginVersion == '1.0.0'`；`owner == {'kind': 'sequence', 'id': seq['id']}`；`extensions` 空；`keyframes` 空。
     - `requireClosedIrisWipeParameters(p)` 通过。
     - `left` / `right` / `track` 存在（缺则 `REF_NOT_FOUND`）；同轨相邻（`track['sequenceId'] == p['sequenceId']`、`left['trackId'] == track['id']`、`right['trackId'] == track['id']`、`leftEnd == cut == rightStart`，否则 `UNSUPPORTED_EDIT_TECHNIQUE`）。
     - `before >= 0`、`after >= 0`、`before + after > 0`；`cut` / `before` / `after` 按序列帧率 `Rounding.tiesToEven` 帧对齐（否则 `UNSUPPORTED_EDIT_TECHNIQUE`）。
     - 两侧 clip 均满足：`timeMap.kind == 'linear'` 且 `rate == 1`、`source.kind == 'asset'`、未挂 `studio.fx/speedCurve`（否则 `UNSUPPORTED_EDIT_TECHNIQUE`）。
     - 句柄校验复用 `lumaHandlesAvailable(left, right, before, after, assets)`（不足抛 `HANDLE_UNAVAILABLE`）。
     - 同轨转场窗口不可重叠（复用 `lumaWindowsOverlap`，重叠抛 `UNSUPPORTED_EDIT_TECHNIQUE`）。
2. **S2 表面**（`packages/studio_document/lib/s2_program_effects.dart`）：
   - `admitS2ProgramEffects` 新增可选参数 `bool hasIrisWipeTransition = false`（保持向后兼容）。
   - `admitS2ProgramEffectsFromProjectJson` 识别 `{'studio.fx/irisWipeTransition', 'irisWipeTransition', 'iris_wipe_transition'}` 并将其归入 `hasIrisWipeTransition`（独立于 `s2AdmittedEffectTypes`）。
   - `s2AdmittedTransitionKinds` **仍仅含** `{'dissolve'}`；`transitions[].kind` 为 `iris` / `irisWipe` / `circleWipe` / `dipToColor` / `wipe` / 其它均继续抛 `S2_TRANSITION_KIND_UNSUPPORTED`。
3. **定义指纹与资源闭包**：
   - `definition_fingerprint.dart`：按 push / slide / wipe / dipToColor 同类方式纳入 `requireIrisWipeTransitionProfile` 挂钩（参数 `mode` 与窗口进入指纹）。
   - `resource_closure.dart`：无新外部资源引用，仅依赖已有 `left` / `right` clip 资产。
4. **多轨单轨切片副本**（`packages/studio_document/lib/s5_video_track_stack.dart`）：
   - 构造单轨临时工程用于逐轨取帧时，按 `wipeTransitionEffectType` / `dipToColorTransitionEffectType` 同类方式仅保留归属当前 `trackId` 的 `irisWipeTransitionEffectType`，并正确维护 `requiredFeatures`。

### 2.5 七向双向互斥（预览与导出 `BOTH_REFUSE`，统一沿用 `UNSUPPORTED_EDIT_TECHNIQUE`）

在以下 7 处双向登记互斥，不发明新拒绝码：

- `iris_wipe_transition.dart`、`dip_to_color_transition.dart`、`wipe_transition.dart`、`slide_transition.dart`、`push_transition.dart`、`luma_wipe.dart`、`speed_curve.dart`：
  - 同一对 `(leftClipId, rightClipId)` 上，`irisWipe` 与 `dissolve`（`transitions[]`）/ `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / 另一 `irisWipe` 均互斥 → `UNSUPPORTED_EDIT_TECHNIQUE`。
  - 同轨所有转场窗口（跨 `dissolve` / `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe`）两两不可重叠 → `UNSUPPORTED_EDIT_TECHNIQUE`。
  - 任一侧 clip 挂 `studio.fx/speedCurve` 或变速 `rate != 1` → `UNSUPPORTED_EDIT_TECHNIQUE`。

---

## 3. 原生合成器数学、配方契约与管线次序

### 3.1 配方与能力键（`studio_media_io.dart` / `studio_sdk.dart` / `timeline_graph.dart`）

1. **原生能力键**（`native/studio_media/src/studio_media.cpp` `sm_capabilities`）：新增 `{"irisWipeTransitionCpuV1", true}`。
2. **预览单帧配方**（`studio_media_io.dart` `previewFrame`）：
   - 新增可选参数 `Map<String, dynamic>? irisWipe`；互斥计数纳入 `irisWipe`（任两类转场键同现即抛 `UNSUPPORTED_EDIT_TECHNIQUE`）；能力校验要求 `secondary != null && capabilities['irisWipeTransitionCpuV1'] == true`。
   - JSON 键：`'irisWipe': {'mode': mode, 'progress': p}`（`mode ∈ {'open', 'close'}`，`0.0 <= p <= 1.0`）。
3. **导出分片配方**（`studio_sdk.dart` / `timeline_graph.dart`）：
   - 与 `dipToColor` / `wipe` 同一结构：`'irisWipe': {'mode': mode, 'progress': [p_0, ..., p_{L-1}]}`（数组长度必须等于分片帧数 `length`，否则 native 拒 `UNSUPPORTED_EDIT_TECHNIQUE`）。
   - 无 `secondary` 时携带 `irisWipe` 同样拒 `UNSUPPORTED_EDIT_TECHNIQUE`（复用导出无 secondary 守卫）。

### 3.2 `render_iris_wipe_frame` 精确算法（`native/studio_media/src/studio_media.cpp`）

```cpp
struct IrisWipeTransition {
  double p = 0.0;
  std::string mode = "open"; // "open" | "close"
};
```

1. **参数解析** `parse_iris_wipe_transition(const J &v, const J *progress = nullptr)`：
   - 校验 `v` 为对象且含字符串 `mode ∈ {"open", "close"}`；`p` 为有限实数且 `0.0 <= p <= 1.0`；违者抛 `Error("UNSUPPORTED_EDIT_TECHNIQUE")`。
2. **源画幅校验与端点短路**（保证端点 0 漂移）：
   - 若 `!a || !b || a->width != b->width || a->height != b->height` → 抛 `Error("DISSOLVE_SOURCE_MISMATCH")`。
   - `iris.p <= 0.0` → 直接调用 `render_opacity_frame(dst, a, opacity_a, scaler, check, ta)` 返回（100% A，0 漂移）；
   - `iris.p >= 1.0` → 直接调用 `render_opacity_frame(dst, b, opacity_b, scaler, check, tb)` 返回（100% B，0 漂移）。
3. **双路线性 RGB 采样**：
   - 调用 `render_opacity_frame(dst, a, opacity_a, scaler, check, ta, &left)` 与 `render_opacity_frame(dst, b, opacity_b, scaler, check, tb, &right)`（完整继承各片段已准入的 `crop -> transform2d -> colorBasic -> opacity`）。
4. **逐像素硬边圆形选择**：
   - `const double cx = W * 0.5, cy = H * 0.5;`
   - `const double r_max = std::hypot(cx, cy);`
   - `const bool is_open = (iris.mode == "open");`
   - `const double radius = is_open ? (iris.p * r_max) : ((1.0 - iris.p) * r_max);`
   - `const double r2 = radius * radius;`
   - 对 `y ∈ [0, H)`（每 32 行调用 `if (check) check();` 响应取消），对 `x ∈ [0, W)`：
     - `const double dx = (x + 0.5) - cx, dy = (y + 0.5) - cy;`
     - `const double d2 = dx * dx + dy * dy;`
     - `const bool use_incoming = is_open ? (d2 <= r2) : (d2 > r2);`
     - `const float *src = use_incoming ? &right[at * 3] : &left[at * 3];`
     - 按与 `render_wipe_frame` 完全相同的 BT.709 正向 OETF（`src[c] < 0.018f ? src[c] * 4.5f : 1.099f * std::pow(src[c], 0.45f) - 0.099f`）量化到 `uint8_t`，`alpha = 255`。
5. **统一输出转换**：
   - 通过与 `render_wipe_frame` / `render_dip_to_color_frame` 完全相同的 `SwsContext`（`AV_PIX_FMT_RGBA -> AV_PIX_FMT_YUV420P`，`SWS_CS_ITU709` full→limited）输出到 `dst`。

### 3.3 节目合成管线次序与节目音频不变性

- **画面管线次序**（严格保持不回退）：
  `单片段 crop -> transform2d -> colorBasic -> opacity` → **`render_iris_wipe_frame`** → `多轨 source-over` → **`File LUT`** → **`S4 工程字幕`** → 单张最终 BT.709 limited YUV420p 节目帧（由 `ProgramCompositorMonitor` 与 `encodeS1ProgramFrameSequence` 共用）。
- **节目音频不变性**：`irisWipeTransition` 仅作用于视频轨两片段切点；**绝不**添加音频交叉淡化、**绝不**改动节目音频求值（`product_shell_program_audio_evaluator.dart`）、`pulse_playback.inc`、`SetAudioTrackState`、`syncLock` 或 Limiter；有/无 `irisWipe` 转场时，节目音频 PCM 逐样本比特级一致。

---

## 4. 拟改动文件清单与明确不触碰边界（编码阶段，四家齐票后实施）

### 4.1 拟新增 / 修改文件

| 层级 | 文件 | 变更说明 |
| --- | --- | --- |
| 纯 Dart 文档层 | `packages/studio_document/lib/iris_wipe_transition.dart`（新增） | 常量、8 键封闭校验、`irisWipeProgress`、`requireIrisWipeTransitionProfile`、与其余 6 类转场及 speedCurve 互斥校验（零 `dart:io` / `dart:ffi`） |
| 纯 Dart 文档层 | `packages/studio_document/lib/studio_document.dart` | 导出 `iris_wipe_transition.dart` |
| 纯 Dart 文档层 | `packages/studio_document/lib/edit_algebra.dart` | 新增 `SetIrisWipeTransition` / `RemoveIrisWipeTransition` 及逆操作/快照支持 |
| 纯 Dart 文档层 | `packages/studio_document/lib/local_admission.dart` | 接入 `isAdmittedSequenceIrisWipeTransition` 与 `requireIrisWipeTransitionProfile` |
| 纯 Dart 文档层 | `packages/studio_document/lib/s2_program_effects.dart` | 新增 `hasIrisWipeTransition` 可选参数与插件 id 识别 |
| 纯 Dart 文档层 | `packages/studio_document/lib/definition_fingerprint.dart` | 纳入 `irisWipeTransition` 指纹挂钩 |
| 纯 Dart 文档层 | `packages/studio_document/lib/s5_video_track_stack.dart` | 单轨切片副本保留归属当前 `trackId` 的 `irisWipeTransition` |
| 纯 Dart 文档层 | `packages/studio_document/lib/timeline_graph.dart` | 采样与编译透传 `irisWipe` 转场参数 |
| 纯 Dart 互斥登记 | `dip_to_color_transition.dart` / `wipe_transition.dart` / `slide_transition.dart` / `push_transition.dart` / `luma_wipe.dart` / `speed_curve.dart` | 双向登记与 `irisWipeTransition` 的切点/窗口互斥 |
| 媒体与 SDK 桥接 | `packages/studio_media/lib/studio_media_io.dart`、`packages/studio_sdk/lib/studio_sdk.dart` | `previewFrame` 与导出分片透传 `irisWipe` 配方与互斥/能力守卫（`studio_sdk/lib/` 零新增 `dart:io`） |
| 原生合成器 | `native/studio_media/src/studio_media.cpp` | `IrisWipeTransition`、`parse_iris_wipe_transition`、`render_iris_wipe_frame`、预览/导出分发与无 secondary 守卫、`irisWipeTransitionCpuV1` |
| 测试（新增 3 文件） | `packages/studio_document/test/iris_wipe_transition_math_20261218_test.dart`、`packages/studio_document/test/iris_wipe_transition_admit_edit_20261218_test.dart`、`packages/studio_sdk/test/preview_export_consistency/iris_wipe_transition_compositor_20261218_test.dart` | 见 §5 验收矩阵 |

### 4.2 明确不触碰边界

- `packages/studio_editor_ui/`（零 UI 改动，不与美术设计 UI Batch 2/3 冲突）
- `schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、`field_invert.dart`、所有冻结测试
- `native/studio_media/src/pulse_playback.inc`、`audio_io.inc`、`product_shell_program_audio_evaluator.dart`、VoiceClone、Limiter、`SetAudioTrackState`、`syncLock`
- 字幕导出侧车（`caption_motion_ass` / `writeAnimatedAssSidecar`）、`_plainCaptionControls()`、烧录路径
- `packages/studio_hw_codec_ports/`、`packages/studio_peer_ui/`、`packages/studio_peer_io/`、XD10 跨端调度与 `TrimPlanner`

---

## 5. 验证与防冒充验收矩阵（仅 Linux 本地验证）

### 5.1 纯 Dart 数学、准入与编辑代数单测

1. `iris_wipe_transition_math_20261218_test.dart`：
   - `irisWipeProgress` 端点精确（`0.0` / `0.5` / `1.0`、越界截断、非整数帧率 `30000/1001`）；
   - 封闭参数校验（缺键、多余键如 `feather`/`centerX`、非法 `mode` 均抛 `UNSUPPORTED_EDIT_TECHNIQUE`）。
2. `iris_wipe_transition_admit_edit_20261218_test.dart`：
   - `SetIrisWipeTransition` / `RemoveIrisWipeTransition` 写入、同值真 no-op、版本递增、undo/redo/快照、`requiredFeatures` 增删；
   - `REF_NOT_FOUND`、`HANDLE_UNAVAILABLE`、非相邻切点、非帧对齐、`rate != 1`、`speedCurve` 互斥；
   - 7 向双向互斥（`dissolve` / `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / 同切点重复 `irisWipe`）与同轨重叠窗口拒 `UNSUPPORTED_EDIT_TECHNIQUE`；
   - `transitions[].kind = 'irisWipe'` / `'circleWipe'` 仍拒 `S2_TRANSITION_KIND_UNSUPPORTED`。

### 5.2 端到端预览↔导出一致性与防冒充矩阵（`iris_wipe_transition_compositor_20261218_test.dart`）

| # | 场景 | 必须断言的硬条件 |
| --- | --- | --- |
| 1 | `mode = 'open'` 中点 `p = 0.5` 预览↔导出一致 | 同一交付帧上 `ProgramCompositorMonitor` 节目帧与 `encodeS1ProgramFrameSequence` 导出节目帧 YUV420p 逐字节 0 差；抽帧 PSNR 达标 |
| 2 | `mode = 'open'` 中心入画 + 四角出画（**防冒充**） | `p = 0.5` 时画布中心像素精确落入 B 色域，**四个角点 `(0,0)/(W-1,0)/(0,H-1)/(W-1,H-1)` 全部精确落入 A 色域** → 数学上不可能被 `dissolve` / `push` / `slide` / 四向 `wipe` / `dipToColor` 冒充 |
| 3 | `mode = 'close'` 中心出画 + 四角入画（**防冒充**） | `p = 0.5` 时画布中心精确落入 A 色域，四个角点全部精确落入 B 色域；且与 `mode = 'open'` 逐像素互补（中心/角点严格反转） |
| 4 | 四象限镜像对称校验 | 任意对称采样对 `(x, y)` 与 `(W-1-x, y)` / `(x, H-1-y)` / `(W-1-x, H-1-y)` 在纯色 A/B 下像素完全一致 |
| 5 | 端点短路 0 漂移 | `p = 0.0` 与单播 A 逐字节 0 差；`p = 1.0` 与单播 B 逐字节 0 差 |
| 6 | 多轨 `source-over` 叠加 | 底轨带 `irisWipe`、顶轨带半透明覆盖层时，预览与导出 YUV420p 0 差 |
| 7 | `irisWipe -> File LUT -> S4 字幕` 管线次序 | 带文件 LUT 与工程字幕（有字体）时，LUT 先于字幕生效、预览与导出 YUV420p 0 差 |
| 8 | 节目音频 PCM 不变性 | 含音频轨工程在有/无 `irisWipe` 下，节目音频 PCM 逐样本比特级一致（0 差异） |
| 9 | 7 向互斥 `BOTH_REFUSE` | 与 `dissolve` / `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `speedCurve` 共存时，预览与导出均抛 `UNSUPPORTED_EDIT_TECHNIQUE` |
| 10 | 无字体诚实拒收回归 | 含 `irisWipe` + 工程字幕且无可用字体时，仍诚实抛 `S1_CAPTIONS_UNSUPPORTED` |
| 11 | 既有 G7 `wipe` / G8 `dipToColor` 回归 | `wipe_transition_compositor_20261217_test.dart` 与 `dip_to_color_transition_compositor_20261218_test.dart` 全绿 |

### 5.3 诚实声明

- 编码与测试仅在云端 Linux 环境（`dart analyze` + `flutter test --no-pub` + 重编 Linux `libstudio_media.so`）执行与报告。
- **不宣称** Windows / macOS / iOS / Android / Web 真机通过，**不宣称**时间线预览与导出整体已一致，**不修改** `remainingAcceptance`。

---

## 6. 风险与回滚策略

- **风险 1**：与 G5–G8 互斥漏登记导致某对转场在预览或导出单边放行 → 通过 7 处双向登记 + 单元测试矩阵 + native 配方互斥守卫三重兜底。
- **风险 2**：非偶数画布或奇偶中心导致四象限不对称 → 强制采用像素中心 `(x + 0.5, y + 0.5)` 相对 `(W * 0.5, H * 0.5)` 距离公式，数学上对任意正整数 `W, H` 恒成立四象限对称，且用对称用例直接锁定。
- **回滚**：全改动聚焦单一独立插件 `studio.fx/irisWipeTransition@1.0.0`，零 schema / 零迁移 / 零 UI 变更，可整提交安全 `git revert`。

---

## 7. 提请四家互审关注点

1. **@字幕导出**：是否确认本刀零触碰字幕侧车导出（`caption_motion_ass` / `writeAnimatedAssSidecar`）、`_plainCaptionControls()` 与烧录路径，且严格保留 `irisWipe -> File LUT -> S4 字幕` 次序与无字体 `S1_CAPTIONS_UNSUPPORTED`？
2. **@音频**：是否确认本刀仅作用于双视频片段切点，零触碰 `pulse_playback.inc`、`SetAudioTrackState`、`syncLock`、Limiter、VoiceClone 与音频片段淡化（G5），并包含节目音频 PCM 逐样本不变回归？
3. **@美术设计**：是否确认本刀零 UI 改动（不触碰 `packages/studio_editor_ui/`），与 UI Batch 2/3 零重叠，且纯 Dart `SetIrisWipeTransition` / `RemoveIrisWipeTransition` + `mode ∈ {'open', 'close'}` 便于后续检查器动效页自然接入？
4. **@跨端**：是否确认 `packages/studio_document/lib/` 与 `packages/studio_sdk/lib/` 零新增 `dart:io` / `dart:ffi`，仅声明 Linux 本地实测、不宣称六端真机通过，且与 XD10 / `studio_hw_codec_ports` / `studio_peer_ui` 零冲突？

---

## 8. 自审清单

| 检查项 | 核查结果 |
| --- | --- |
| 是否把已合入 `2c4d20d9` 的 G1–G8 / File LUT / 多轨 / S3 / S4 / 队友已合入切片重列为待做缺口？ | **否**（§1.1 已逐项核对） |
| 是否与四位队友在途工作（字幕下一批规划、美术 UI Batch 2/3、跨端 XD10 下一批、音频 I-023/VoiceClone）重叠？ | **否**（§1.3 + 零 UI） |
| 是否重开音频片段淡化（G5）或修改 schema / `user_version=9` / `LICENSE.core` / `remainingAcceptance` / 冻结测试？ | **否**（§1.2 / §4.2） |
| 所有接口名、符号、拒绝码、C++ 配方键是否均已对照 `2c4d20d9` 实码核实？ | **是**（已核对 `dip_to_color_transition.dart`、`wipe_transition.dart`、`s2_program_effects.dart`、`studio_media_io.dart`、`studio_media.cpp`） |
| 是否存在 `TBD` / `TODO` / 模糊占位符？ | **无** |
| 是否诚实保持「仅 Linux 验证、未宣称整体一致或六端通过」口径？ | **是**（文首 + §5.3） |

---

## 9. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `iris-wipe-transition-compositor-plan-20261218.md` | 全文新增 | 无 | 基于 `2c4d20d9` 只读盘点选定 G9 圆形虹膜擦除转场（`studio.fx/irisWipeTransition@1.0.0`，承接 G8 §1.4 候选 C 剩余缺口）进入同一节目合成器；明确 8 键封闭参数（`mode ∈ {'open', 'close'}`）、像素中心欧氏正圆四象限对称硬边算法、7 向双向互斥、管线次序与 Linux 11 项防冒充验收矩阵；纯文档零产品代码、零 UI、未推送 | 持续推进时间线预览↔导出一致性；遵循四步流程 Stage 1（`brainstorming` + `writing-plans`），送四家互审 |
