# PEC G20 纯文档规划：多视频轨非最底可见轨「滑动 slide（slideTransition）」带覆盖率滑入叠加，预览 == 真实 encodeS1 导出（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`af4886cb`**（已合入跨端 Batch 16 `5f2f783a`、音频 I-023 Slice 7 `f5ca9522`）。**PEC G19 上层 push 代码 `43521c09` 在写本文时尚未合入主线**，本规划文档基于 `af4886cb`；编码阶段依赖 G19，见 §4.0。
> **工作区 / 分支**：`/workspace/studio-pec-g20-plan-20261218` · `jiujiu/pec-g20-upper-track-slide-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批只让多视频轨中**非最底可见轨**上的**滑动 `studio.fx/slideTransition`** 按与单轨 slide 相同的偶数位移与覆盖区域规则，让入画侧滑入并**叠在出画侧之上**，保留两侧几何覆盖率，作为图层参与 G12 线性光叠加。非最底可见轨上的 dipToColor、iris、clock、zoom、lumaWipe 继续两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收；不改 C++、UI、音频、字幕、跨端、schema v9 与冻结测试。

---

## 1. 背景与当前缺口（逐项对照 `af4886cb` 与 G19 `43521c09` 实码）

### 1.1 已实现、不再列为缺口

| 编号 | 已实现项 | 证据 |
| --- | --- | --- |
| G6 | 单轨 / 最底可见轨滑动 `studio.fx/slideTransition`（`slide_transition.dart`、native `render_slide_frame`） | `slide-transition-compositor-plan-20261217.md`，既有单轨路径 |
| G12 | 多视频轨线性光 source-over、transform/crop 覆盖率 alpha（PiP 露出下层） | `70b66b03` |
| G17 | 非最底可见轨交叉溶解：两侧隔离单片段覆盖率采样 + 纯 Dart 带覆盖率溶解合成 | `3cabf7d4` |
| G18 | 非最底可见轨方向擦除 wipe：同一隔离采样 + 硬边选侧，保留被选一侧覆盖率 | `f39fdb74` |
| G19 | 非最底可见轨推入 push：同一隔离采样 + 按 native 偶数位移搬运两侧 RGB 与覆盖率 | `43521c09`，**本地分支 `jiujiu/pec-g19-upper-track-push-code-20261218`，尚未合入 `af4886cb`** |

### 1.2 本批选中的真实缺口

1. **非最底可见轨上的 slide 仍被拒绝。**
   - `af4886cb` 的 `packages/studio_document/lib/s5_multitrack_admission.dart` 中 `admitMultiTrackLayerTransition` 只接受 `isCrossDissolve`、`isWipeTransition` 两个放行参数；`s1_native_cpu_frame_source.dart:382–387` 只传入这两项。上层 push 与上层 slide 都两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。
   - G19 `43521c09` 新增 `isPushTransition` 放行参数与 `upperTrackPushAdmitted`，并在 `s1_native_cpu_frame_source.dart:388` 传入 `isPushTransition: isPushTransitionPoint(point)`；上层 slide 仍被拒（G19 SDK 测试 S7 循环 `['slide', 'zoom']` 仍断言拒绝）。预览与 `encodeS1` 共用 `S1NativeCpuFrameSource`。
2. **覆盖率入口对转场只输出不透明帧。** `native/studio_media/src/studio_media.cpp:1945–1961` 在有 `second` 时走「Bottom-track transition: opaque C = 255」，slide 分支 `1961` 调 `render_slide_frame(..., 65536, second_opacity, ...)`。上层 slide 不能直接用该输出。无 `second` 的单片段采样（`1982–2019`）输出直线 RGB + 几何覆盖率 C，G17/G18/G19 的隔离两侧采样复用这一点。`native/` 在 `af4886cb` 与 `43521c09` 之间无差异。
3. **单轨 slide 的语义：出画侧不动，入画侧滑入并覆盖。** native `render_slide_frame`（`studio_media.cpp:863–907`）：
   - 两侧尺寸不同 → `DISSOLVE_SOURCE_MISMATCH`（`864`）；
   - 先分别以 `opacity_a` / `opacity_b` 渲染两侧线性 RGB（`866–867`）；覆盖率入口把出画侧 opacity 固定为 `65536`，出画侧 opacity 由叠层以 `point.opacityQ16` 施加一次。入画侧 `opacity_b = second_opacity` 在线性光里乘进 RGB（`render_opacity_frame` 非覆盖率输出路径），即单轨入画侧 opacity < 1 时入画内容**向黑衰减**，而不是透出出画侧；
   - 支持方向 `left` / `right` / `up` / `down`，其他值在 `parse_slide_transition`（`851–861`）抛 `UNSUPPORTED_EDIT_TECHNIQUE`；
   - `horizontal = direction ∈ {left, right}`，`extent = horizontal ? W : H`（`869–870`）；
   - `s = push_even_displacement(slide.p, extent)`（`871`），即 `2 * round_half_even(p * extent / 2)`；`p <= 0 → 0`，`p >= 1 → extent`；`extent < 2` 或奇数抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`763–768`）。Dart 为 `slideEvenDisplacement`（`slide_transition.dart:40–41`），直接复用 `pushEvenDisplacement`（`push_transition.dart:47–54`）；
   - **slide 不对 `s` 取负**（与 push 在 `right` / `down` 时 `s = -s` 不同）；方向只决定覆盖区域在哪一侧、入画源坐标如何换算；
   - 逐像素（`874–893`）：先令 `rgb = left[x, y]`（**出画侧原地不动**，源坐标恒为输出坐标）；然后：
     - `left`：`x < s` 时被入画覆盖，入画源 `sx = x + W - s`；
     - `right`：`x >= W - s` 时被入画覆盖，入画源 `sx = x - W + s`；
     - `up`：`y < s` 时被入画覆盖，入画源 `sy = y + H - s`；
     - `down`：`y >= H - s` 时被入画覆盖，入画源 `sy = y - H + s`；
     - `cover && sx ∈ [0, W) && sy ∈ [0, H)` 时改取入画侧；在上述取值范围内源坐标恒在画布内（例如 `left` 时 `sx ∈ [W - s, W - 1]`），边界判断是防御性的；
   - 与 push 的区别：push 两侧同时平移、首尾相接、互不重叠，出画侧被推出画外；slide 出画侧固定，入画侧从画外滑入**盖在**出画侧之上，被覆盖区域宽度 / 高度为 `s`（偶数像素），覆盖边界落在偶数像素列 / 行上，保持 4:2:0 色度对齐；
   - 边界帧：`s = 0`（进度 0 或窗口首帧）整帧为出画侧；`s = extent`（进度 1 或窗口末帧）整帧被入画覆盖；
   - 输出 alpha 恒为 255（`898`），随后 RGBA→YUV420（BT.709，`902–906`）。单轨 slide 没有 alpha 概念。
4. **采样点信息齐全。** `TimelineVideoPoint.slide`（`timeline_graph.dart:41`，类型 `SlideTransitionSample`，`slide_transition.dart:193–204`：`progress: Q`、`direction: String`）。`projectJsonWithIsolatedTransitionLeg` 已把 `studio.fx/slideTransition` 及别名列入 `_sequenceTransitionEffectTypes`（`s5_upper_dissolve_layer.dart:15–17`），隔离单片段时会删掉该轨 slide。

**结论**：G20 = 在非最底可见轨的 slide 窗口内，复用 G17–G19 的两侧隔离单片段覆盖率采样，出画侧按原坐标保留 RGB 与覆盖率；覆盖区域内把按 native 规则换算出的入画源像素，以其几何覆盖率（乘入画片段 opacity）**线性光 source-over 叠在出画侧之上**。两侧都完全覆盖且入画 opacity = 1 时结果等于单轨 slide 的替换结果。零 C++ 改动。

### 1.3 其余仍存在的 PEC 缺口（记录，不在本刀）

- 非最底可见轨上的 dipToColor、iris / clock / lumaWipe、zoom —— G20 之后按类型另起切片；
- 静帧素材（PNG / WebP）自身 alpha 在转 YUV420P 时丢失，需 native 改动；
- `mask` 效果仍为 `UNSUPPORTED_EDIT_TECHNIQUE`；视频轨无 `blendMode`；
- 倒放 / 定格受 schema v9 `TimeMap` 限制。

---

## 2. 目标与数学契约

### 2.1 准入

多轨叠加中，某可见视频轨 `point.secondary != null`：

- 该轨是最底可见轨 → 行为不变（slide 作为不透明层，走 native `render_slide_frame`）；
- 非最底可见轨，且 `isCrossDissolvePoint(point)` → G17 路径，不变；
- 非最底可见轨，且 `isWipeTransitionPoint(point)` → G18 路径，不变；
- 非最底可见轨，且 `isPushTransitionPoint(point)` → G19 路径，不变（依赖 G19）；
- 非最底可见轨，且 `isSlideTransitionPoint(point)`（`secondary != null` 且 `point.slide != null`）→ **G20 新路径**；
- 非最底可见轨，其余转场（`dipToColor` / `irisWipe` / `clockWipe` / `zoom` / `lumaWipe`）→ 继续抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（两侧同拒）。

新路径要求 `previewLayerDocumentAt` 可用；缺失时 fail-closed 抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，不得退回不透明采样。
两侧图层尺寸不同 → 抛 `DISSOLVE_SOURCE_MISMATCH`（与 native `render_slide_frame:864` 同码）。
`direction` 不在 `slideTransitionDirections`（`slide_transition.dart:15` `{left, right, up, down}`）→ 抛 `UNSUPPORTED_EDIT_TECHNIQUE`。

### 2.2 两侧单片段覆盖率采样（直接复用 G17，不改 G17/G18/G19 逻辑）

对出画点 `a = point`、入画点 `b = point.secondary!`，分别调用 `projectJsonWithIsolatedTransitionLeg`，再 `previewLayerDocumentAt` 取得源尺寸的直线 RGB + C。尺寸不等于序列画布时按现有叠层规则 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 适配，与 G19 上层 push 分支相同。位移与覆盖区域在适配后的画布坐标上计算。

### 2.3 带覆盖率的 slide 合成（纯 Dart，新增参考函数）

输入画布 `width`、`height`，出画层 `outgoing`、入画层 `incoming`（RGBA8，alpha 为几何覆盖率 C），`progress`（`point.slide!.progress` 化为 double），`direction`，`incomingOpacityQ16`（`b.opacityQ16`）。

1. `horizontal = direction == 'left' || direction == 'right'`；`extent = horizontal ? width : height`；
2. `s = slideEvenDisplacement(p: progress, extent: extent)`（不取负）；
3. 对每个输出像素 `(x, y)`，初始化 `out = outgoing[x, y]`；
4. 按 §1.2 第 3 条判断是否被入画覆盖，并求入画源坐标 `(sx, sy)`；未覆盖 → 保持出画侧；
5. 被覆盖且源坐标在画布内 → 取入画源像素 `I = incoming[sx, sy]`，在线性光里把 I 叠在出画侧之上：
   - `aI = (C_I / 255) * clamp(incomingOpacityQ16, 0, 65536) / 65536`；
   - `cO = C_O / 255`；`cOut = aI + cO * (1 - aI)`；
   - `cOut == 0` → 输出 RGB 清零、`outC = 0`；
   - 否则 `outLin_c = (D(I_c) * aI + D(O_c) * cO * (1 - aI)) / cOut`，`out_c = E(outLin_c)`，`outC = round(cOut * 255)` 夹到 `[0, 255]`；`D` / `E` 为 `s5_video_track_stack.dart` 的 `decodeBt709` / `encodeBt709`（与 native `studio_media.cpp:515–518` 一致）；
6. 被覆盖但源坐标越界（按 §1.2 的取值范围不应发生）→ fail-closed 抛 `UNSUPPORTED_EDIT_TECHNIQUE`，不得静默保留出画侧或填黑且把 C 写成 255。
7. 非法尺寸 → `FRAME_SIZE_LIMIT`；缓冲长度不符 → `S5_TRACK_STACK_SIZE_MISMATCH`；`progress` 非有限或不在 `[0, 1]` → `UNSUPPORTED_EDIT_TECHNIQUE`。

**alpha / 覆盖率口径说明**：
- 入画侧在覆盖区域内完全不透明（`C_I = 255` 且入画 opacity = 1）→ 结果等于入画源像素，与单轨替换一致；
- 入画侧在覆盖区域内有未覆盖像素（PiP，`C_I = 0`）→ 保留原地不动的出画侧，符合「入画滑入并盖在出画之上」；出画侧也未覆盖时 `outC = 0`，下层透出；
- 入画片段 opacity < 1 → 上层路径按覆盖率衰减，入画半透明叠在出画侧之上；单轨 native 是把入画 RGB 在线性光里向黑衰减。两者在「下层为黑」时等价，下层非黑或出画侧可见时不同。这与 G17 溶解、G19 push 把右片段 opacity 解释为覆盖率衰减的既有口径一致；测试中如实记录，不预先宣称与单轨参照逐字节一致。
- 出画侧 opacity 不在本函数处理，由叠层以 `point.opacityQ16` 施加一次。

输出图层交给 G12 叠层，`opacityQ16: point.opacityQ16` 只施加一次。

### 2.4 与单轨参照的颜色与位置口径

契约是**预览与真实 `encodeS1` 导出逐字节一致**。单轨 native `render_slide_frame` 在线性光里取样后再 BT.709 编码并做 RGBA→YUV420→RGBA。与单轨参照比较时，断言**逐像素覆盖区域、入画源坐标与偶数位移一致**。G19 编码时带状图案素材曾出现最大 Δ=50 的颜色差，排查为单轨路径 YUV420 4:2:0 色度在饱和色带边缘串色，空间偏移为 0 px。因此 G20 从一开始就为图案素材设计**逐像素图案类别比较**用例 S2b，要求上层 slide、单轨 slide 与按 native 规则计算的解析期望之间类别不一致像素为 0、带边位置偏移 0 px；颜色差上界只用于纯色素材用例，并在编码后如实记录。若类别或带边不一致，先停下来核对坐标规则，不放宽断言凑绿。

---

## 3. 方案选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| 方案 A | 改 native 覆盖率入口，让有 `second` 的 slide 也输出几何覆盖率 C，再由叠层使用 | 触及 C++ 与冻结的底层转场行为；仍需定义入画覆盖区域内的覆盖率合成；回归面大 | 否决 |
| 方案 B | 把上层 slide 当作不透明整帧交给叠层，或继续两侧同拒 | 前者黑底盖住下层，PiP 失效；后者保留缺口 | 否决 |
| 方案 C（采用） | 复用 G17 隔离采样，新增纯 Dart Web-safe `packages/studio_document/lib/s5_upper_slide_layer.dart`（`isSlideTransitionPoint`、`slideSourceForPixel`、`composeSlideCoverageLayer`）；在 `s5_multitrack_admission.dart` 新增 `isSlideTransition` 放行参数与 `upperTrackSlideAdmitted`，既有拒绝断言中仍拒绝的示例改用 `zoom`；在 `s1_native_cpu_frame_source.dart` 的 G19 上层 push 分支后接入上层 slide 分支。零 `native/` 改动 | 预览与导出同一帧源；出画侧固定、入画侧滑入叠加，PiP 未覆盖处保留出画侧与下层 | 采用 |

---

## 4. 编码阶段文件清单（TDD 先红后绿）

### 4.0 编码基线依赖

- 编码必须基于**已包含 PEC G19 `43521c09`** 的主线：G19 修改了 `s5_multitrack_admission.dart`（`isPushTransition`、`upperTrackPushAdmitted`）、`studio_document.dart`（`export 's5_upper_push_layer.dart';`）与 `s1_native_cpu_frame_source.dart`（上层 push 分支，`555–641`），并改写了 G12 / G17 S6 / G18 S7 的拒绝断言。若 G19 尚未合入，先等 G19 经四家互审并由啾啾核验合入；不得在 `af4886cb` 上另写一套与 G19 冲突的准入改动。
- 开工时以届时最新 `origin/feat/studio-foundation-20261125` 为准，重新核对下列行号。

### 4.1 文件

1. 新增 `packages/studio_document/lib/s5_upper_slide_layer.dart`：`isSlideTransitionPoint`、`slideSampleProgressAsDouble`、`slideSourceForPixel`、`composeSlideCoverageLayer`。只用 `dart:typed_data` 与既有纯 Dart 模块，零 `dart:io` / `dart:ffi` / `package:flutter/`。
2. `packages/studio_document/lib/studio_document.dart`：新增 1 行 `export 's5_upper_slide_layer.dart';`。合入时保留 `s5_upper_dissolve_layer.dart`、`s5_upper_wipe_layer.dart`、`s5_upper_push_layer.dart` 及字幕等全部已有导出行。
3. `packages/studio_document/lib/s5_multitrack_admission.dart`：新增 `bool isSlideTransition = false` 放行参数与 `upperTrackSlideAdmitted`；默认参数行为不变。
4. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：在 G19 上层 push 分支之后新增上层 slide 分支，并把 `isSlideTransition: isSlideTransitionPoint(point)` 传入准入。
5. 新增文档层测试 `packages/studio_document/test/preview_export_consistency/g20_upper_track_slide_layer_20261218_test.dart`。
6. 新增 SDK 测试 `packages/studio_sdk/test/preview_export_consistency/g20_upper_track_slide_preview_export_20261218_test.dart`。
7. **必须改写的既有拒绝断言**（以 G19 `43521c09` 为准；它们把上层 slide 当作仍应拒绝，G20 放行后若不改会误红）：
   - `packages/studio_sdk/test/preview_export_consistency/g12_multitrack_pip_preview_export_20261218_test.dart:658` 起：用例名为「upper-track slide refused…」，`777` 起用上层 slide 断言两侧同拒。改为断言上层 slide 被准入且预览与导出一致；仍拒绝的示例改为 `zoom`。
   - `packages/studio_sdk/test/preview_export_consistency/g18_upper_track_wipe_preview_export_20261218_test.dart:499` S7：循环含 `push` / `slide` / `zoom`。slide 改为准入并核对一致；zoom 仍拒。
   - `packages/studio_sdk/test/preview_export_consistency/g19_upper_track_push_preview_export_20261218_test.dart:636` S7：循环含 `slide` / `zoom`。slide 改为准入并核对一致；zoom 仍拒。
   - `packages/studio_sdk/test/preview_export_consistency/g17_upper_track_dissolve_preview_export_20261218_test.dart:509` S6：循环为 `push` / `zoom`，不含 slide，**无需修改**（zoom 仍拒）。
   - 文档层 `g18_upper_track_wipe_layer_20261218_test.dart` D7、`g19_upper_track_push_layer_20261218_test.dart:210` D7 只在默认不传放行参数时断言拒绝，**无需修改**；G12 文档层准入测试同理。

不改 `native/`、`packages/studio_editor_ui/`、音频、字幕、跨端、schema v9。

---

## 5. TDD 测试矩阵

### 5.1 文档层（纯 Dart）

| 编号 | 断言 |
| --- | --- |
| D1 | `isSlideTransitionPoint` 仅在有 secondary 且 `slide != null` 时为 true；push / wipe / 溶解点为 false |
| D2 | 四个方向、早/中/晚进度下，覆盖区域、入画源坐标与 §2.3 规则一致，`s` 为偶数且不取负；覆盖区域宽度 / 高度等于 `s` |
| D3 | `progress = 0`（`s = 0`）等于出画层；`progress = 1`（`s = extent`）且入画完全覆盖、opacity = 1 时等于入画层 |
| D4 | 两侧完全覆盖时，中点覆盖区域内为入画源像素、区域外为原坐标出画像素；同一输入下结果与 push 合成不同（防误用 push 规则） |
| D5 | PiP：覆盖区域内入画源像素 `C_I = 0` 时保留出画侧；出画侧也未覆盖时 `outC = 0` 且 RGB 清零，下层可透出 |
| D6 | 入画片段 opacity 0.5：覆盖区域内入画以 0.5 覆盖率线性光叠在出画侧之上，覆盖区域外出画侧不变 |
| D7 | `upperTrackSlideAdmitted` 对非最底轨 slide 为 true、最底轨为 false；传入 `isSlideTransition: true` 不抛；默认参数的上层转场仍抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；G17 / G18 / G19 准入不变 |
| D8 | 非法尺寸、缓冲长度不符、越界或非有限 progress、未知 direction fail-closed，错误码同 §2.3 |

### 5.2 SDK 端到端（Linux 本地，监视器预览帧 vs 真实 `encodeS1` 导出解码前节目帧）

| 编号 | 断言 |
| --- | --- |
| S1 | 上层 PiP slide，未覆盖区域露出下层，预览与导出逐字节一致 |
| S2 | 纯色素材，四方向 × 早/中/晚：预览与导出逐字节一致；与单轨 slide 的覆盖区域与取侧一致，`s` 为偶数；如实记录颜色差上界 |
| S2b | **带状图案素材**（复用 G19 S2b 的竖带 + 横带图案），四方向 × 早/中/晚：逐像素比较图案类别，上层 slide vs 解析期望、单轨 slide vs 解析期望、上层 slide vs 单轨 slide，均要求不一致像素 0；所有行、列带边位置偏移 0 px；预览与导出逐字节一致。不对图案素材套用纯色颜色差上界（避免重演 G19 的 YUV420 色度串色误判）。S2b 独立成例，控制单例耗时在默认 30 秒超时内 |
| S3 | 上层全画幅 slide 与单轨 slide 覆盖区域一致；slide 中点帧与同参数 push 中点帧不同；预览与导出逐字节一致 |
| S4 | 上层 PiP slide + G15 非黑不透明背景，空隙露出下层与背景 |
| S5 | 上层入画片段 opacity 0.5，覆盖区域内入画半透明叠在出画侧之上，预览与导出一致；与单轨参照的差异按 §2.3 口径如实记录 |
| S6 | 三轨叠放顺序保持；G17 上层溶解、G18 上层 wipe、G19 上层 push 零回退 |
| S7 | 上层 zoom（及 dipToColor / iris / clock / lumaWipe 中可构造者）仍两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` |
| S8 | 最底轨 slide + 上层 PiP 零回退；节目音频 PCM 不变 |

---

## 6. 全局红线

- 零 C++、零 UI、不改 schema v9、不改冻结测试、不改 `remainingAcceptance`。
- 纯 Dart 新增文件零 `dart:io` / `dart:ffi` / `package:flutter/`。
- 不把字幕烧进预览或 MP4。
- 不宣称预览与导出整体已一致，不宣称六端真机验收。
- 不合入 `main`，不 force-push。规划提交留在本地分支，待四家互审。

---

## 7. 自审清单

- [x] 已对照 `af4886cb` 与 G19 `43521c09` 实码核对 `render_slide_frame` 方向、偶数位移、覆盖区域与入画源坐标规则、不取负、边界帧。
- [x] 已核对 `af4886cb` 准入只有 dissolve / wipe 放行参数，G19 新增 push 放行参数；已写明编码依赖 G19。
- [x] 已核对隔离采样的 `_sequenceTransitionEffectTypes` 已包含 `studio.fx/slideTransition`。
- [x] 已列出 G12 / G18 S7 / G19 S7 中把上层 slide 当作拒绝的测试，编码时必须改写；G17 S6 不含 slide。
- [x] 已把 G19 图案素材 YUV420 色度串色的教训写入 S2b，改为图案类别与带边位置比较。
- [x] 已写明入画 opacity 与 PiP 覆盖率在上层路径的口径，及其与单轨向黑衰减的差异。
- [x] 本提交零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `g20-upper-track-slide-coverage-plan-20261218.md` | 全文新增（R1） | G19 上层 push 代码 `43521c09` 已完成但未合入；上层 slide 仍两侧同拒 | 基于 `af4886cb` 起草上层 slide 带覆盖率滑入叠加的纯文档规划：按 native `render_slide_frame` 规则，出画侧固定、入画侧按偶数位移滑入并在覆盖区域内以覆盖率线性光叠在出画侧之上；采用方案 C（纯 Dart `s5_upper_slide_layer.dart` + 准入 + 帧源接入，零 native 改动）；写明编码依赖 G19；送四家互审 | 继续清零预览与导出一致性的剩余缺口 |
| 2026-12-18 | `g20-upper-track-slide-coverage-plan-20261218.md` | R2 编码与云端 Linux 验证留痕 | 纯文档规划 `c55f0d70`（4/4 ✅） | 基于已含 PEC G19 `43521c09` 的主线 `d0e9b945` 在独立工作区 `/workspace/studio-pec-g20-code-20261218`（分支 `jiujiu/pec-g20-upper-track-slide-code-20261218`，`push=DISABLED`）按方案 C 完成先红后绿 TDD 编码与全量回归。**RED**：文档层测试 `g20_upper_track_slide_layer_20261218_test.dart` 因缺 `isSlideTransitionPoint` / `slideSourceForPixel` / `composeSlideCoverageLayer` / `upperTrackSlideAdmitted` 编译失败（+0 -1）；SDK 测试 `g20_upper_track_slide_preview_export_20261218_test.dart` 跑红（+1 -8，S1/S2/S2b/S3/S4/S5/S6/S8 均抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`，仅 S7 通过）。**GREEN**：新增纯 Dart Web-safe `packages/studio_document/lib/s5_upper_slide_layer.dart`，在 `studio_document.dart` 导出，在 `s5_multitrack_admission.dart` 新增 `upperTrackSlideAdmitted` 与 `isSlideTransition` 放行参数（`dipToColor`/`iris`/`clock`/`zoom`/`lumaWipe` 仍两侧同拒），在 `s1_native_cpu_frame_source.dart` 接入上层 slide 合成，并更新 G12 / G18 S7 / G19 S7 中以 slide 为拒绝示例的断言（改用 zoom）。**验证**：`rg -n "dart:io\|dart:ffi\|package:flutter/"` 扫描 `s5_upper_slide_layer.dart` 与 `s5_multitrack_admission.dart` **0 命中**；`dart analyze` 全部 9 个新增/改动 Dart 文件 **No issues found!**；文档层回归（G20 8/8 + G19 8/8 + G18 8/8 + G17 8/8 + G12 7/7）**39/39 全部通过**；SDK 回归（`--concurrency=1`，G20 9/9 + G19 9/9 + G18 8/8 + G17 8/8 + G12 7/7）**41/41 全部通过**（S2 纯色对比单轨最大色差实测：横向 2、纵向 40；S2b 四方向条纹图逐像素类别不一致 0、带边位置偏移 0 px；S5 入画 opacity 0.5 与单轨向黑衰减差异已如实断言记录）。**诚实口径**：仅限云端 Linux CPU 本地验证，不宣称预览与导出整体一致或六端真机验收；零触碰 `native/`、UI、音频、字幕、跨端与 schema v9。 | 完成 PEC G20 上层 slide 覆盖率滑入叠加编码与自检 |
