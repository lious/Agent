# 硬边方向擦除转场进入节目合成器 · 预览↔导出一致性规划（G7，2026-12-17 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（美术设计、音频、字幕导出、跨端）审核；四家同意之前不编码。
> 基线：`feat/studio-foundation-20261125` = `e07a8904ee354c473c082677ff4fc0cc8942ad17`（含已合入 G1–G4、G3 变速曲线、G6 slide、File LUT、S4、视觉/字幕轨 M/S、美术 UI Slice A/B/C、`I-061` L1、跨端 Batch 3 Slice A/B、字幕 Slice 2）。
> 工作区：`/workspace/studio-pec-g7-wipe-20261217`，分支 `jiujiu/pec-g7-wipe-20261217`；`origin` push URL = `DISABLED`。不推送，不合入 `main`。
> 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、SQLite `user_version=9`、`schemas/project.schema.json`。
> **预览与导出仍然不一致。** 本文通过也不等于预览与导出整体一致，也不等于六端已验证。Web 按用户 t581u 降低优先级，**不作为本批阻塞项**。
> **本刀不做任何 UI 入口**，零重叠：美术设计检查器/工作台面板与 `I-061`；字幕导出 Slice 2/3（`SetCaptionMotion` / `exportAnimatedAss`）；音频 VoiceCloneSurface / `prepare/poll/dispatch` / Limiter；跨端 Batch 3 Slice C / XD10。

---

## 1. 基线 `e07a8904` 只读代码盘点

> 对照 `docs/studio/preview-export-consistency/design.md`、`slide-transition-compositor-plan-20261217.md`（G6）、`push-transition-compositor-plan-20261217.md`、`PEC-INVENTORY-74c9a490.md`，以及本 HEAD 真实代码。**不以** `design.md` §9.3 / 2026-12-08 `inventory.md` 的过时「仍为缺口」清单重列。

### 1.1 已经合入 `e07a8904`、不要再当待做缺口

| 项 | 证据（HEAD） |
| --- | --- |
| 一份状态、一个合成器、两个出口 | `S1ProgramCompositor`；`ProgramCompositorMonitor`；`encodeS1ProgramFrameSequence` |
| 最终节目帧 YUV420 + BT.709 limited | `composeProgramYuv420` / `program-yuv420-before-first-encode` |
| opacity / transform2d / colorBasic / crop | `s2AdmittedEffectTypes` |
| dissolve + luma wipe + **push** + **slide（G6）** | `hasLumaWipe` / `hasPushTransition` / `hasSlideTransition`；`render_dissolve_frame` / `render_luma_wipe_frame` / `render_push_frame` / `render_slide_frame` |
| 文件 LUT 读取 + 产品写入 | `SetFileLut` / `RemoveFileLut`；合成器内字幕前应用 |
| 尺寸 remap（缩小/放大/补黑边） | `same-aspect-proportional-*` / `different-aspect-fit-black-pad` |
| G1 H.264 CRF 码率档；G4 ProRes 口径 | 已合入；ProRes 格式变化记「未一致」 |
| 多轨 source-over；linear + piecewise；G3 变速曲线 | `s5_video_track_stack`；`RetimeMap`；`studio.fx/speedCurve@1.0.0` |
| S3 节目声音；S4 字幕（有字体）；视觉/字幕轨 M/S | 已合入 |
| 导出克隆 / 任务内固定 / 钉住 bake 诚实失败 | 已合入 |
| 美术 UI Slice A/B/C；`I-061` L1 诚实拒绝面板 | `e07a8904` 含 `2d96ccf0` |
| 字幕 Slice 2 `SetCaptionMotion` | `a982450f` 已合入主线 |
| 跨端 Batch 3 Slice A/B | 已合入；Slice C 另线待齐票，本刀不碰 |

### 1.2 已经讨论定下、不要当新规则重送审或当 Linux 待做

| 边界 | 依据 |
| --- | --- |
| 不合入 `main`；真机/商店/付费 API 不得标通过 | 用户长期约束 |
| Web 低优先级（非删除、非标通过） | t581u |
| 导出克隆不给用户单独编辑 UI | t561u |
| **片段淡化（G5）暂不实现** | `clip-fade-separate-storage-draft-20261211.md` 四家同意 |
| 不发明音频码率档 kbps | design 3.10 |
| 全量跨平台 ≥10000 用例仍暂停 | t460u / t472u |
| 倒放 / 定格 / 光流 / 保调 | 仍拒绝；G3 明确未开 |
| 非默认 canvas；总线音频效果 | 既有拒绝码，本刀不碰 |
| Finisher bake 进合成器 | 钉住即拒；另案 |
| `I-007` 嵌套序列像素合成 | 归美术/更大刀；本刀不抢 |
| luma wipe 的 `assetLuma` / `assetAlpha` | 仍 `MASK_MEDIA_UNSUPPORTED`；本刀不开放 |
| crop / colorBasic 关键帧动画 | 仍 `RASTER_ANIMATION_NOT_IMPLEMENTED`；本刀不做 |

### 1.3 当前真实剩余的预览↔导出一致性缺口（Linux 可验证）与本刀选择

| ID | 项 | 现状 | 本刀 |
| --- | --- | --- | --- |
| **G7** | **硬边方向擦除（directional wipe）** | dissolve / luma wipe / push / slide 已进同一合成器；硬边轴向 wipe / zoom / iris / dip-to-color 等仍 BOTH_REFUSE（G6 计划 §1.3 / §6 明确延期） | **本刀规划对象** |
| — | 其它转场（zoom、iris、dip-to-color、circle open/close 等） | 仍 BOTH_REFUSE | 本刀不做 |
| G5 | 片段淡化 | 四家暂不实现 | 不重开 |
| — | Finisher bake 进合成器；嵌套序列像素；Web wasm | 另案 / 低优先 | 不做 |
| — | 六端真机 / 全量用例 / 合入 main | 长期红线 | 不做 |

### 1.4 本刀对象定义（G7）与为何选它

产品壳时间线需要 **剪映/CapCut 常见的硬边「擦除」转场**：出画与入画 **都不平移**，仅用一条 **轴对齐硬边界** 把画布切成两侧——一侧显示出画（left clip）像素，一侧显示入画（right clip）**同坐标**像素。边界随进度沿 `direction` 扫过画布。

这与已合入的两类几何 **必须区分**：

| 转场 | 出画 | 入画 | 取样 |
| --- | --- | --- | --- |
| **push** | 平移 | 平移 | 两路同移、首尾相接、不重叠 |
| **slide** | **固定** | **平移滑入并覆盖** | 入画有位移采样 |
| **wipe（本刀）** | **固定** | **固定** | **两侧都不位移**；硬边界一侧取 left 同坐标，另一侧取 right 同坐标 |

当前：无 `studio.fx/wipeTransition`；若把 `kind: "wipe"` 写入 `transitions` → schema 枚举仅 `dissolve` / `audioEqualPower`，或 S2 路径 `S2_TRANSITION_KIND_UNSUPPORTED`。预览与导出同拒，属 **能力缺口（BOTH_REFUSE）**，不是「预览有导出无」。

**为何下一批选 G7 而不是嵌套序列 / bake / 其它转场：**

1. 沿用 luma wipe / push / slide 已审先例（sequence 效果插件），单刀可审可测，Linux 双出口 0 差矩阵成熟。
2. 可在云端 Linux 验证，不需付费 API、大模型权重、非 Linux 硬件。
3. **零 UI** → 不与美术检查器 push 四向控件、Slice C 变速曲线编辑器、`I-061` 面板抢线；不碰字幕 Slice 3、音频 VoiceClone、跨端 Slice C。
4. 几何与 push/slide 正交，可用「wipe 中点 ≠ push 中点 ≠ slide 中点」做防回归硬条件。

---

## 2. 设计目标与数据模型

### 2.1 目标

1. 硬边方向擦除进入 **同一节目合成器**：`ProgramCompositorMonitor` 与 `encodeS1ProgramFrameSequence` 对同一交付帧画出同一张带 wipe 的最终 YUV420 节目帧（Linux）。
2. 存储与准入沿用 luma wipe / push / slide 先例：**sequence 所属效果插件** `studio.fx/wipeTransition@1.0.0`，**不改 schema、不改 `user_version=9`**。
3. `transitions.kind = "wipe"`（及任何非 dissolve）继续拒绝 `S2_TRANSITION_KIND_UNSUPPORTED`。
4. 与 dissolve / luma wipe / push / slide / speedCurve 的互斥与拒绝码写死，预览与导出 **BOTH_REFUSE** 一致。
5. **本刀零 UI**；零新增 `import 'dart:io'`（`studio_document` / `studio_sdk` / `studio_editor_ui` pure-Dart libs）；不接付费 API；不拉大模型权重。

### 2.2 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A. 扩展 `Transition.kind` = `wipe` + `direction` | 改 schema | 语义上是「转场」 | 破 `additionalProperties: false` / kind 枚举；`user_version=9` 风险 | **否** |
| **B. 效果插件 `studio.fx/wipeTransition@1.0.0`（推荐）** | 对齐 push/slide | 不改 schema；命令/准入/多轨副本模式已验证 | 数据上是效果不是 `transitions` 条目，文档须写清 | **采用** |
| C. ffmpeg `xfade=wipe*` | 滤镜图 | 快 | 设计 4.5 禁止导出另走 xfade；监视器无法共用 | **否** |
| D. 复用 `render_slide_frame` / `render_push_frame` 冒充 | 省 native | — | **几何语义错误**（slide 入画位移；push 两路同移；wipe 两侧均固定） | **否** |
| E. 开放 luma wipe 的 `assetLuma`/`assetAlpha` 冒充硬边 wipe | 已有插件 | — | 仍是 luma 权重混合，不是硬边轴向切分；且 mask 媒体仍拒 | **否** |

### 2.3 效果常量与封闭参数（拟新增 `packages/studio_document/lib/wipe_transition.dart`）

| 符号 | 值 |
| --- | --- |
| `wipeTransitionEffectType` | `'studio.fx/wipeTransition'` |
| `wipeTransitionPluginVersion` | `'1.0.0'` |
| `wipeTransitionRequiredFeature` | `'studio.craft.wipe-transition.v1'` |
| `wipeTransitionDirections` | `{'left','right','up','down'}` |
| `wipeTransitionDefaultDirection` | `'left'` |

参数集合封闭（对齐 push/slide）：`sequenceId`、`trackId`、`leftClipId`、`rightClipId`、`cut`、`before`、`after`、`direction`。禁止额外键；`maskMode` / `softness` / `invert` / `feather` 等 **不得**出现在 wipe 参数里（硬边无羽化）。

### 2.4 编辑代数

- `SetWipeTransition(...)` / `RemoveWipeTransition(...)`（`edit_algebra.dart`），含逆操作 / 撤销 / 快照，**不碰** `field_invert`。
- 写入时把效果挂到 sequence；同步 `requiredFeatures` 含 `studio.craft.wipe-transition.v1`；移除时在无剩余 wipe 效果时摘掉该 feature。
- 同值真 no-op；递增序列版本。

### 2.5 进度与方向含义

- **进度**（与 luma wipe / push / slide **同一公式**）：
  - `wipeTransitionProgress(t, cut, before, after) = clamp((t - (cut - before)) / (before + after), 0, 1)`
  - 端点精确：`t = cut - before` → 0；`t = cut + after` → 1。
- **方向** `direction ∈ {left, right, up, down}`，默认 `left`。含义：**硬边界沿该方向扫过，露出入画（right clip）**。
  - `left`：边界从左缘向右扫；`x < boundary` → 入画；`x ≥ boundary` → 出画。
  - `right`：从右缘向左扫；`x ≥ W - boundary` → 入画；其余 → 出画。
  - `up`：从上缘向下扫；`y < boundary` → 入画；其余 → 出画。
  - `down`：从下缘向上扫；`y ≥ H - boundary` → 入画；其余 → 出画。
- **不做**：缓动曲线、边缘羽化、半透明混合、两路平移、转场音频交叉淡化、`audioMix`、UI 入口。

---

## 3. 准入、指纹、闭包与互斥

### 3.1 本地准入

- `local_admission.dart`：未消费且非已准入 sequence 效果（luma wipe / push / slide / **wipe** / file LUT）及 clip 归属 speed curve → `UNSUPPORTED_EDIT_TECHNIQUE`。
- `requireWipeTransitionProfile`（对齐 `requirePushTransitionProfile` / `requireSlideTransitionProfile`）：
  - `pluginVersion == 1.0.0`；`owner.kind == sequence` 且 id 为根序列；`extensions` 空；`keyframes` 空。
  - 参数封闭；`direction` ∈ 四向。
  - `cut` / `before` / `after` 与 dissolve 同类帧对齐（`tiesToEven`）；`before ≥ 0`、`after ≥ 0`、`before + after > 0`。
  - 左右 clip 存在、同轨相邻视频、`leftEnd == cut == rightStart`；两侧 `timeMap` 为恒定 linear `rate=1` 且 **无** `studio.fx/speedCurve`；`source.kind == asset`；handle 充足（复用 `lumaHandlesAvailable`），否则 `HANDLE_UNAVAILABLE`。
  - 同轨窗口不重叠（同 push/slide）。

### 3.2 S2 表面

- `s2_program_effects.dart`：识别 `studio.fx/wipeTransition`（及兼容别名 `wipeTransition` / `wipe_transition` 若需要）；`hasWipeTransition` 并列于 `hasSlideTransition`。
- `s2AdmittedTransitionKinds` **仍仅** `{'dissolve'}`；`transitions[].kind` 为 `wipe` / `slide` / `push` / 其它 → `S2_TRANSITION_KIND_UNSUPPORTED`。

### 3.3 定义指纹与资源闭包

- `definition_fingerprint.dart`：wipe 效果纳入与 push/slide 同类的 profile 挂钩（参数与 owner 进入指纹；不因 wipe 扩展未知表）。
- `resource_closure.dart`：wipe **不**引入新 blob / mask 资产引用（无 `maskAssetRef`）；闭包规则与 push/slide 相同——仅依赖已有 left/right clip 的 asset 句柄。

### 3.4 双向互斥（预览与导出同一拒绝）

| 冲突 | 行为 |
| --- | --- |
| 同一对 `leftClipId`+`rightClipId` 上同时存在 dissolve（`transitions`）/ luma wipe / push / slide / **另一 wipe** | `UNSUPPORTED_EDIT_TECHNIQUE`（精确码对齐 push/slide 现网冲突路径，**不得发明第三套**） |
| 任一端 clip 挂 `studio.fx/speedCurve`，或 rate≠1 / piecewise | 与 push/slide 相同：`UNSUPPORTED_EDIT_TECHNIQUE`（或现网 `SetPushTransition` 实际抛出的码——编码时逐字对齐） |
| `transitions.kind = "wipe"` | `S2_TRANSITION_KIND_UNSUPPORTED` |
| 参数不封闭 / 非法 direction | `UNSUPPORTED_EDIT_TECHNIQUE` |
| 奇数画布 | 既有 `PROGRAM_FRAME_ODD_DIMENSION` |

speedCurve 侧亦须识别 `studio.fx/wipeTransition`，避免被当成可合成滤镜；转场互斥表加入 wipe（对称于 slide 已加入 push 表）。

### 3.5 多轨副本

同 push/slide：逐轨副本中 `trackId` 非保留轨的 wipe 效果从该副本移除；保留轨正常求值；**不**因此拒整条多轨工程；**不**改 dissolve 多轨既有行为。

---

## 4. Native / Dart 合成器算法（`render_wipe_frame`）

### 4.1 管线位置

与 push / slide **相同阶段**：

`S1NativeCpuFrameSource` / `TimelineVideoGraph.sample` → native **`render_wipe_frame`**（新建，**禁止**调用 `render_push_frame` / `render_slide_frame` 冒充）→ 回到 `S1ProgramCompositor`：**文件 LUT → S4 字幕 → 最终 YUV420**。

- 各路 crop / transform2d / opacity / colorBasic 在进入 wipe **之前**照常施加。
- 文件 LUT 在 wipe **之后**对整帧生效。
- S4 字幕在 LUT **之后**绘制，**不随 wipe 边界移动、不被擦除切分**。
- 尺寸/帧率 remap 在合成之后照常。
- **音频**：wipe **不改变**节目声音；去掉 wipe 后 PCM 应逐样本相同。
- **绝不**使用 ffmpeg `xfade`。

> 说明：本刀「字幕不随 wipe 移动」的产品不变量，由「wipe → LUT → 字幕」次序保证；与 G6 slide 文首「字幕不随转场平移」同口径。不把 wipe 挪到 LUT 之后另开一刀。

### 4.2 偶数边界（色度安全）

画布宽高均为偶数（奇数已由 `PROGRAM_FRAME_ODD_DIMENSION` 拒绝）。水平 `extent = W`，竖直 `extent = H`。

```
wipeEvenBoundary(p, extent) =
  2 * round_half_even(p * extent / 2)   // 与 push_even_displacement / slideEvenDisplacement 同一偶数规则
```

约束：`boundary ∈ {0, 2, 4, …, extent}`，保证 YUV420p 色度子采样边界落在偶数列/行，避免半像素色度撕裂。

Dart 侧提供 `wipeEvenBoundary`（可委托现有 `pushEvenDisplacement`），native 侧复用 `push_even_displacement` 或同名 `wipe_even_boundary`（实现必须字节级同公式）。

### 4.3 像素规则（场景线性 RGB，再同一编码曲线回 RGBA → 同一 YUV420）

设出画采样缓冲 `left[y*W+x]`、入画 `right[y*W+x]`（均已经过该路 transform/opacity；**不再**对采样坐标做平移）。

```
boundary = wipeEvenBoundary(p, extent)

for each pixel (x, y):
  useIncoming =
    direction=="left"  → (x <  boundary)
    direction=="right" → (x >= W - boundary)
    direction=="up"    → (y <  boundary)
    direction=="down"  → (y >= H - boundary)

  rgb = useIncoming ? right[y*W+x] : left[y*W+x]   // 同坐标，零位移
  encode Rec.709 + write opaque RGBA → sws → YUV420P BT.709 limited
```

端点：

- `p = 0` → `boundary = 0` → 全出画（与无转场左片段逐字节相同，在相同 opacity/transform 前提下）。
- `p = 1` → `boundary = extent` → 全入画。

### 4.4 与 push / slide 的防冒充不变量

| 中点对照（同一对 clip、同一 `direction=left`、同一 `p=0.5`、同一画布） | 期望 |
| --- | --- |
| wipe vs push | 最终 YUV420 / RGBA **不得**逐字节相同 |
| wipe vs slide | 最终 YUV420 / RGBA **不得**逐字节相同 |
| wipe 取样 | 边界两侧均为 **identity 坐标**；slide 入画区有 `sx = x + W - s` 类位移；push 两路均有位移 |

### 4.5 配方与 native 接线

- `TimelineVideoPoint` 新增可空 `wipe`（`direction` + `progress`），与 `lumaWipe` / `push` / `slide` 并列。
- 导出段配方新增 `wipe`（`direction` + `progress[]`），不写 `mixFramesQ16`。
- native 拒绝 `wipe` 与 `mix*` / `lumaWipe` / `push` / `slide` 同时出现。
- 能力位 `wipeTransitionCpuV1`。
- `studio_sdk.dart` / `s1_native_cpu_frame_source.dart`：预览与导出配方传 `wipe`；多轨叠放传递。

---

## 5. 改动文件清单（仅审核通过后的编码阶段；本提交不含产品代码）

| 文件 | 改动 |
| --- | --- |
| 新增 `packages/studio_document/lib/wipe_transition.dart` | 常量、进度、`wipeEvenBoundary`、profile、`WipeTransitionSample` |
| `packages/studio_document/lib/edit_algebra.dart` | `SetWipeTransition` / `RemoveWipeTransition` |
| `packages/studio_document/lib/local_admission.dart` | 准入例外 + `requireWipeTransitionProfile` |
| `packages/studio_document/lib/s2_program_effects.dart` | `hasWipeTransition` |
| `packages/studio_document/lib/timeline_graph.dart` | `TimelineVideoPoint.wipe`、sample、导出段配方 |
| `packages/studio_document/lib/s5_video_track_stack.dart` | 逐轨副本移除非本轨 wipe |
| `packages/studio_document/lib/definition_fingerprint.dart` | profile 挂钩 |
| `packages/studio_document/lib/resource_closure.dart` | 与 push/slide 同类（无新 mask 资源） |
| `packages/studio_document/lib/speed_curve.dart` / `push_transition.dart` / `slide_transition.dart` / `luma_wipe.dart` | 互斥表加入 wipe |
| `packages/studio_sdk/lib/studio_sdk.dart`、`s1_native_cpu_frame_source.dart` | 配方传递 |
| `native/studio_media/src/studio_media.cpp`（+ 既有 native 测夹具） | `parse_wipe_transition` + `render_wipe_frame`；能力位 |
| 新增 Linux 测 | 见 §6 |

**不改**：`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、冻结测试、`remainingAcceptance`、S4 字幕绘制算法、文件 LUT 算法、音频 `prepare/poll/dispatch`、`SetAudioTrackState`、Limiter、声线克隆、XD10 / schema v10、**任何**工作台 / 检查器 UI 控件（含美术 push 四向与 Slice C 曲线编辑器）。

---

## 6. Linux 验证矩阵

前提：`STUDIO_MEDIA_LIBRARY` 指向本工作区**重新编译**的 `libstudio_media.so`；字幕用例写明 `STUDIO_CAPTION_FONT`；无字体仍 `S1_CAPTIONS_UNSUPPORTED`。

新增例如：

- `packages/studio_document/test/preview_export_consistency/wipe_transition_math_20261217_test.dart`
- `packages/studio_sdk/test/preview_export_consistency/wipe_transition_admit_edit_20261217_test.dart`
- `packages/studio_sdk/test/preview_export_consistency/wipe_transition_compositor_20261217_test.dart`

| # | 断言 |
| --- | --- |
| 1 | **四向** × 窗口关键交付帧：监视器最终 YUV420→`preview_pixels(max_long_edge=0)` 与 `encodeS1` `preEncoderSamples` 同转换后 **0 差** |
| 2 | 同批帧 libx264 `-qp 0` 编解码后 Y/U/V 与预编码 **0/0/0** |
| 3 | 几何：`p=0` = 无转场左片段；窗口结束后 = 右片段；中点 `boundary` 为偶数；**两侧采样坐标无位移**（抽查边界两侧像素等于同坐标 left/right） |
| 4 | **防回归**：同一工程分别挂 wipe vs push、wipe vs slide，中点帧 **不得**逐字节相同 |
| 5 | wipe + 文件 LUT：LUT 在 wipe 后整体生效，双出口 0 差 |
| 6 | wipe + 字幕（有字体）：字幕不随 wipe 边界移动/被切，双出口 0 差；无字体诚实拒绝 |
| 7 | wipe + 尺寸 remap（缩小/放大/补黑边）：`postRemapPreEncoderSamples` 一致；`qp 0` 0 差 |
| 8 | 多轨：另一视频轨上的 wipe 不影响保留轨正确叠放，双出口 0 差 |
| 9 | 拒绝：`transitions.kind=wipe` → `S2_TRANSITION_KIND_UNSUPPORTED`；非法 direction / 参数不封闭 / 与 dissolve·luma·push·slide 双向冲突 / speed curve clip → 诚实拒绝且 **BOTH_REFUSE** |
| 10 | 音频：带 wipe 导出音轨 PCM 与去掉 wipe 后 **逐样本相同** |
| 11 | 回归：dissolve / luma wipe / push / slide / G3 变速曲线既有测；相关包 `dart analyze` 0 error |

默认 CRF23 残差只记录，不作本刀通过条件。**不得**宣称预览与导出整体已一致；**不得**标六端真机通过。

---

## 7. 边界与不做

- 不做其它转场（zoom、iris、dip-to-color、circle open/close、smooth wipe 等）。
- 不做羽化 / 软边 / 缓动 / 转场音频淡化 / `audioMix`。
- **不做任何 UI 入口**（避免与美术检查器抢线；四家若要求 UI，另起一小刀送审）。
- 不开放 luma wipe `assetLuma` / `assetAlpha`。
- 不改 schema、不改 `user_version=9`、不用 ffmpeg `xfade`。
- 不做 Web、六端真机、全量跨平台用例；不合入 `main`；不推送。
- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`docs/implementation/`。
- 不抢：字幕 Slice 3、音频 VoiceClone Slice 2、跨端 Slice C、美术 `I-061` 后续、`I-007` 嵌套。

---

## 8. 请四位助手确认的点

1. 是否同意方案 B：`studio.fx/wipeTransition@1.0.0` sequence 效果插件，不改 schema / `user_version=9`；`transitions.kind=wipe` 继续 `S2_TRANSITION_KIND_UNSUPPORTED`。
2. 是否同意 wipe **几何**：两侧均固定、硬轴对齐边界、`wipeEvenBoundary` 偶数规则；与 push（两路同移）和 slide（入画位移覆盖）明确三分。
3. 是否同意进度公式与 luma wipe / push / slide 相同；不做缓动与转场音频淡化。
4. 是否同意互斥与拒绝码对齐 push/slide 现网，不发明第三套码表；与 dissolve / luma / push / slide / speedCurve 双向互斥。
5. 是否同意多轨副本移除非本轨 wipe，不改 dissolve 多轨既有行为。
6. 是否同意本刀 **不做 UI 入口**。
7. 是否同意验收 #4（wipe 中点不得与 push、slide 逐字节相同）作为防回归硬条件。
8. 是否同意管线次序与 push/slide 相同：wipe → 文件 LUT → S4 字幕（字幕不被擦除切分）。

---

## 9. 自审记录

| 检查 | 结果 |
| --- | --- |
| 是否把已合入 G1–G6 / File LUT / 多轨 / S3 / S4 / M/S / 曲线 / 美术 UI / I-061 L1 / 字幕 Slice 2 再列成缺口？ | **否** — §1.1 |
| 是否重开 G5 淡化或 canvas 非默认？ | **否** — §1.2 |
| 是否抢美术 UI / I-061、字幕 Slice 3、音频 underrun/声线、XD10/Slice C？ | **否** — 文首与 §7；**零 UI** |
| 是否用 xfade 或复用 push/slide 节点冒充 wipe？ | **否** — §2.2 D/C；§4.4；§6 #4 |
| 是否改 schema / user_version / LICENSE / remainingAcceptance？ | **否** |
| 是否宣称整体预览=导出或六端通过？ | **否** — 文首与 §6 |
| 占位符 / TBD？ | **无** — 互斥精确码要求编码时对齐 push/slide 现网 |
| 范围是否单刀可审可测？ | **是** — 仅 G7 wipe |

---

## 10. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-17 | `wipe-transition-compositor-plan-20261217.md` | 全文新增 | 无 | 基于 `e07a8904` 只读盘点选定 G7 硬边方向擦除按 push/slide 先例进入同一节目合成器；明确两侧固定 + 偶数硬边界、与 push/slide 三分几何、接口/互斥/Linux 矩阵；零 UI、零产品代码、未推送 | 父助手确认：G7 wipe；用户持续推进预览↔导出一致性；四家互审前纯文档 |
