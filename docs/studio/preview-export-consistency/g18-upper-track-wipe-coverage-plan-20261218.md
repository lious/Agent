# PEC G18 纯文档规划：多视频轨非最底可见轨「方向擦除 wipe（wipeTransition）」带覆盖率参与叠加，预览 == 真实 encodeS1 导出（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`origin/feat/studio-foundation-20261125` = **`4e09b1b9`**（Merge 跨端 Batch 13）。
> **编码阶段前置依赖**：PEC G17 代码 **`3cabf7d4`**（`/workspace/studio-pec-g17-20261218` · `jiujiu/pec-g17-upper-track-dissolve-20261218`，已送四家互审，**尚未合入 `4e09b1b9`**）。G18 复用 G17 新增的 `s5_upper_dissolve_layer.dart`（`projectJsonWithIsolatedTransitionLeg`）与 `s5_multitrack_admission.dart` 的 G17 放行参数，因此 **G18 编码必须在 G17 合入主线之后**，基于届时最新主线开工；本规划中的 G17 符号、行号均按 `3cabf7d4` 实码核对，`4e09b1b9` 本身的 wipe / G12 实码与 `3cabf7d4` 一致。
> **与队友分支零冲突**：@字幕导出 Batch 10 代码 `8c4eac14`、@美术设计 UI Batch 10 代码 `fdfab439`、@音频 V-024 Slice 5 规划 `f259a214`、@跨端 Batch 14 规划 `d70b8a01` 均不涉及本规划文档路径；编码阶段 G18 预计只改 `packages/studio_document/lib/s5_multitrack_admission.dart`、`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 并新增 G18 文件，其中 `studio_document.dart` 若新增 1 行导出，与字幕 Batch 10 的导出行相邻但不重叠语义，合入时保留全部导出行。
> **工作区 / 分支**：`/workspace/studio-pec-g18-plan-20261218` · `jiujiu/pec-g18-upper-track-wipe-coverage-plan-20261218`（基线 `4e09b1b9`，`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批只让多视频轨中**非最底可见轨**上的**方向擦除 `studio.fx/wipeTransition`** 以带几何覆盖率的图层参与 G12 线性光叠加；非最底可见轨上的 push、slide、dipToColor、iris、clock、zoom、lumaWipe 继续两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收；不改 C++、UI、音频、字幕、跨端、schema v9 与冻结测试。

---

## 1. 背景与当前缺口（逐项对照 `4e09b1b9` / G17 `3cabf7d4` 实码）

### 1.1 已实现、不再列为缺口

| 编号 | 已实现项 | 证据 |
| --- | --- | --- |
| G7 | 单轨 / 最底可见轨硬边方向擦除 `studio.fx/wipeTransition`（`wipe_transition.dart`、native `render_wipe_frame`） | `765cb080`；规划 `wipe-transition-compositor-plan-20261217.md` |
| G12 | 多视频轨线性光 source-over、transform/crop 覆盖率 alpha（PiP 露出下层） | `70b66b03` |
| G15 / G16 | 不透明 `sequence.backgroundRGBA` 与可逆 `SetSequenceBackgroundRgba` | `39503834` / `ba729f71` |
| G17 | 非最底可见轨交叉溶解：两侧单片段覆盖率采样 + 纯 Dart 带覆盖率溶解合成 | `3cabf7d4`（审查中，未合入） |

### 1.2 本批选中的真实缺口

1. **非最底可见轨上的 wipe 在 G17 之后仍被拒绝**：G17 `packages/studio_document/lib/s5_multitrack_admission.dart:30–46` `admitMultiTrackLayerTransition` 仅在 `isCrossDissolve == true` 时放行；G17 `isCrossDissolvePoint`（`s5_upper_dissolve_layer.dart:53–62`）要求 `point.wipe == null`，所以 wipe 点 `isCrossDissolve == false`，非最底可见轨仍抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。调用点为 G17 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:381–387`（`_composeStackedVideoTracks`）；预览与 `encodeS1` 共用 `S1NativeCpuFrameSource`（`studio_sdk.dart:1241`、`3823` 的 `previewLayerDocumentAt` 接线），两侧同拒。
2. **native 覆盖率入口对转场只输出不透明帧**：`native/studio_media/src/studio_media.cpp:1945–1980` `preview_layer_coverage` 在有 `secondary` 时注释为「Bottom-track transition: opaque C = 255 via existing transition + preview_pixels」，`1960` 调 `render_wipe_frame(..., 65536, second_opacity, ...)` 后返回不透明 RGBA。上层 wipe 不能直接用该输出；但无 `secondary` 的单片段采样（`1982–2019`）输出直线 RGB + 几何覆盖率 C（恒等变换 C = 255，非恒等变换 / crop 输出 C），G17 的隔离两侧采样正是复用这一点。
3. **单轨 wipe 的几何完全由硬边选择决定，没有混合**：native `render_wipe_frame`（`studio_media.cpp:929–969`）：
   - 两侧尺寸不同 → `DISSOLVE_SOURCE_MISMATCH`（`930`）；
   - `horizontal = direction ∈ {left, right}`，`extent = horizontal ? W : H`（`932–933`）；
   - `boundary = wipe_even_boundary(p, extent)` = `push_even_displacement`（`913–915`），即 `2 * round_half_even(p * extent / 2)`，Dart 对应 `wipe_transition.dart:44–45` `wipeEvenBoundary({p, extent})`（`push_transition.dart:47–54`：`extent < 2` 或奇数抛 `UNSUPPORTED_EDIT_TECHNIQUE`）；
   - `boundary == 0` → 整帧出画（左片段，按 `opacity_a`）；`boundary == extent` → 整帧入画（右片段，按 `opacity_b`）（`935–936`）；
   - 逐像素选择（`946–954`）：`left` → `x < boundary`；`right` → `x >= W - boundary`；`up` → `y < boundary`；`down`（其余）→ `y >= H - boundary` 取入画；
   - 输出 alpha 恒为 255（`960`）。
   - **没有羽化**：G7 规划 §2.3 / §7 明确 wipe 参数封闭，`softness` / `feather` 不得出现，硬边无羽化；因此不存在需要定义的软边权重。
4. **wipe 采样点信息齐全**：`TimelineVideoPoint.wipe`（`timeline_graph.dart:42`，类型 `WipeTransitionSample`，`wipe_transition.dart:197–205`：`progress: Q`、`direction: String`）由 `timeline_graph.dart:724–754` 在窗口 `[cut - before, cut + after)` 内生成，`secondary` 为右片段点；左右两侧各自携带 `sourceTime`、`opacityQ16`、`transform2d`、`rasterEffects`。覆盖率入口对转场把左片段 opacity 固定为 `65536`（`1960`），左片段 opacity 由叠层以 `point.opacityQ16` 施加一次。

**结论**：G18 = 在非最底可见轨的 wipe 窗口内，复用 G17 的两侧「隔离单片段」覆盖率采样，再用与单轨 wipe **完全相同**的偶数边界与方向规则逐像素选择一侧，保留被选一侧的覆盖率（入画侧乘右片段 opacity），作为图层交给 G12 线性光叠加。零 C++ 改动。

### 1.3 其余仍存在的 PEC 缺口（记录，不在本刀）

- 非最底可见轨上的 push / slide（位移搬运覆盖率）、dipToColor（经颜色过渡）、iris / clock / lumaWipe（几何或亮度权重）、zoom（缩放搬运）——G18 之后按类型另起切片；
- 静帧素材（PNG / WebP）自身 alpha 在 `ensure_yuv420p_bt709_limited` 转 YUV420P 时丢失，需 native 改动；
- `mask` 效果仍为 `UNSUPPORTED_EDIT_TECHNIQUE`；视频轨无 `blendMode`；
- 倒放 / 定格受 schema v9 `TimeMap` 限制。

---

## 2. 目标与数学契约

### 2.1 准入

多轨叠加中，某可见视频轨 `point.secondary != null`：

- 该轨是最底可见轨 → 行为不变（wipe 作为不透明层，走 native）；
- 非最底可见轨，且 `isCrossDissolvePoint(point)` → G17 路径，不变；
- 非最底可见轨，且 `isWipeTransitionPoint(point)`（`secondary != null` 且 `point.wipe != null`）→ **G18 新路径**；
- 非最底可见轨，其余转场（`push` / `slide` / `dipToColor` / `irisWipe` / `clockWipe` / `zoom` / `lumaWipe`）→ 继续抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（两侧同拒）。

新路径要求 `previewLayerDocumentAt` 可用；缺失时 fail-closed 抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`（与 `packages/studio_media/lib/studio_media_io.dart:414` 等能力缺失码一致），不得退回不透明采样。
两侧图层尺寸不同 → 抛 `DISSOLVE_SOURCE_MISMATCH`（与 native `render_wipe_frame:930` 同码）。
`direction` 不在 `wipeTransitionDirections`（`wipe_transition.dart:19` `{left, right, up, down}`）→ 抛 `UNSUPPORTED_EDIT_TECHNIQUE`。

### 2.2 两侧单片段覆盖率采样（直接复用 G17，不改 G17 逻辑）

对左点 `a = point`、右点 `b = point.secondary!`，分别调用 G17 `projectJsonWithIsolatedTransitionLeg(singleJson, leg: ..., time: time)`（`s5_upper_dissolve_layer.dart:76–359`）：只保留目标片段、删除该轨转场（含 `studio.fx/wipeTransition`，已列入 `_sequenceTransitionEffectTypes`，`s5_upper_dissolve_layer.dart:20`）、手柄区扩展范围并保持 rate = 1 线性映射、把 opacity / transform2d / crop / colorBasic 改写为采样点已求值静态值（opacity 固定 1）、经 `ProjectDocument.fromJson` 复核。源时间为负抛 `HANDLE_UNAVAILABLE`。

然后调用 `previewLayerDocumentAt(isolatedDoc, time)` 取得源尺寸的直线 RGB + C 图层；尺寸不等于序列画布时按现有叠层规则 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 适配（与 G17 `s1_native_cpu_frame_source.dart:424–447` 相同）。

### 2.3 带覆盖率的硬边 wipe 合成（纯 Dart，新增参考函数）

输入画布尺寸 `width`、`height`，左层 `left`、右层 `right`（RGBA8，alpha 通道为几何覆盖率 C），`progress`（`point.wipe!.progress`，double 取 `progress.n.toDouble() / progress.d.toDouble()`），`direction`（`point.wipe!.direction`），`rightOpacityQ16`（`b.opacityQ16`）。

1. `horizontal = direction == 'left' || direction == 'right'`；`extent = horizontal ? width : height`；
2. `boundary = wipeEvenBoundary(p: p, extent: extent)`——与单轨 wipe 同一函数；
3. 对画布像素 `(x, y)`：
   - `boundary == 0` → 取左层；
   - `boundary == extent` → 取右层；
   - 否则 `useIncoming`：`left` → `x < boundary`；`right` → `x >= width - boundary`；`up` → `y < boundary`；`down` → `y >= height - boundary`；
4. 取左层像素：`outRGB = leftRGB`（逐字节复制），`outC = CL`；
   取右层像素：`outRGB = rightRGB`（逐字节复制），`oR = clamp(rightOpacityQ16, 0, 65536) / 65536`，`outC = round(CR * oR).clamp(0, 255)`；
5. `outC == 0` 时 `outRGB = 0`（与 G17 溶解在 `C' <= 0` 时清零一致，避免未覆盖像素携带无意义颜色）。

**为何不需要 BT.709 线性光混合**：硬边 wipe 每个像素只来自一侧，没有两侧加权；直线编码 RGB 可逐字节搬运，因此与 native `render_wipe_frame` 的逐像素选择在完全覆盖像素上**逐字节一致**（不存在 G17 溶解的 Δ ≤ 1 浮点差）。唯一的数值运算是右片段 opacity 对覆盖率的乘法。被选一侧的覆盖率原样保留，未覆盖区由 G12 叠层露出下层轨或 G15 底色，而不是黑底。

**一致性性质**：
- 两层在该像素均完全覆盖且 `oR = 1` → 输出与同一 wipe 单轨 / 最底轨渲染结果逐字节一致；
- `boundary == 0` → 输出等于左层覆盖率图层（左 opacity 由叠层施加）；`boundary == extent` → 输出等于右层覆盖率图层按 `oR` 衰减；
- 边界为偶数，色度对齐与单轨 wipe 相同。

### 2.4 叠层

合成得到的 wipe 图层以 `(rgba: out, opacityQ16: point.opacityQ16)`（左片段不透明度）加入 `layers`，其余叠层、G15 底布、字幕与 LUT 顺序均不变。

---

## 3. 方案选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 纯 Dart：复用 G17 隔离两侧单片段 → 既有 `previewLayerDocumentAt` 覆盖率采样 → 纯 Dart 按单轨 wipe 同一偶数边界 / 方向规则硬边选择并保留覆盖率 → 交给 G12 叠层 | 零 C++ 改动；预览与 `encodeS1` 共用同一 `S1NativeCpuFrameSource`，天然两侧一致；完全覆盖像素与 native wipe 逐字节一致；复用 G17 已审路径，改动集中在叠层分支 | **采用** |
| 方案 B | 修改 native `preview_layer_coverage` 的转场分支，让 `render_wipe_frame` 输出覆盖率 | 需改 C++、重建 native 库，影响最底轨与单轨路径；超出「纯 Dart + 既有 native 路径」范围 | 否决 |
| 方案 C | 把上层 wipe 当作不透明整帧叠加，或继续拒绝 | 前者黑底盖住下层，PiP 结果错误；后者保留缺口 | 否决 |

---

## 4. 编码阶段文件清单与接口（TDD 先红后绿；G17 合入后开工）

1. **新增** `packages/studio_document/lib/s5_upper_wipe_layer.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`），并在 `packages/studio_document/lib/studio_document.dart` 增加 1 行 `export 's5_upper_wipe_layer.dart';`（G17 导出行在 `studio_document.dart:69`）：
   - `bool isWipeTransitionPoint(TimelineVideoPoint point)`：`point.secondary != null && point.wipe != null`；
   - `double wipeSampleProgressAsDouble(WipeTransitionSample wipe)`：`wipe.progress.n.toDouble() / wipe.progress.d.toDouble()`（若内联则不导出）；
   - `bool wipeUsesIncomingPixel({required int x, required int y, required int width, required int height, required int boundary, required String direction})`：实现 §2.3 第 3 条（调用方先处理 `boundary == 0 / extent`）；
   - `Uint8List composeWipeCoverageLayer({required int width, required int height, required Uint8List left, required Uint8List right, required double progress, required String direction, required int rightOpacityQ16})`：实现 §2.3 全部；长度不符抛 `S5_TRACK_STACK_SIZE_MISMATCH`；`progress` 非有限或不在 `[0, 1]`、`direction` 非法抛 `UNSUPPORTED_EDIT_TECHNIQUE`；`width < 1 || height < 1` 抛 `FRAME_SIZE_LIMIT`（与 G17 `composeDissolveCoverageLayer` 一致）。
2. **修改** `packages/studio_document/lib/s5_multitrack_admission.dart`：
   - `admitMultiTrackLayerTransition` 新增可选命名参数 `bool isUpperCoverageTransition = false`（或 `bool isWipeTransition = false`），在 `hasTransition` 后与 `isCrossDissolve` 并列放行；默认值保持 G12 / G17 既有语义；
   - 新增 `bool upperTrackWipeAdmitted({required List<Map<String, dynamic>> visibleVideoTracks, required String trackId, required bool isWipeTransition})`：`isWipeTransition && !isBottomVisibleVideoTrack(...)`。
3. **修改** `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：`_composeStackedVideoTracks` 在 G17 溶解分支（`381–466`）之后、普通采样之前，非最底可见轨且 `isWipeTransitionPoint(point)` 时走 §2.2–§2.4；其余保持原逻辑。
4. **既有测试是否需要调整（已核对 G17 `3cabf7d4`）**：
   - `packages/studio_sdk/test/preview_export_consistency/g12_multitrack_pip_preview_export_20261218_test.dart`：G17 修改后，上层非溶解拒绝用例使用 **push**（`studio.fx/pushTransition`），G18 不放行 push，**无需修改**；
   - `packages/studio_document/test/preview_export_consistency/g12_multitrack_linear_source_over_math_20261218_test.dart:188–225`：上层拒绝断言不传 `isCrossDissolve`，G18 新参数有默认值，**无需修改**；可选在同处追加 wipe 放行断言，但不改既有断言；
   - `packages/studio_sdk/test/preview_export_consistency/g17_upper_track_dissolve_preview_export_20261218_test.dart:509` S6：只断言上层 **push、zoom** 仍拒，**无需修改**；G17 文档层 D1 断言 wipe 点 `isCrossDissolvePoint == false`，G18 不改变该语义。
5. **新增测试**：
   - `packages/studio_document/test/preview_export_consistency/g18_upper_track_wipe_layer_20261218_test.dart`
   - `packages/studio_sdk/test/preview_export_consistency/g18_upper_track_wipe_preview_export_20261218_test.dart`

不涉及编辑命令，无撤销/重做语义变化；wipe 仍由既有 `SetWipeTransition`（`edit_algebra.dart:292`）写入。

---

## 5. TDD 测试矩阵

### 5.1 文档层（纯 Dart）

| 编号 | 场景 | 断言 |
| --- | --- | --- |
| D1 | `isWipeTransitionPoint` | wipe 点为 true；溶解点与其余七类具名转场点为 false；无 `secondary` 为 false |
| D2 | `wipeUsesIncomingPixel` 四方向 | 与 G7 规则逐点一致：`left` → `x < boundary`；`right` → `x >= W - boundary`；`up` → `y < boundary`；`down` → `y >= H - boundary`；`boundary` 等于 `wipeEvenBoundary` 且为偶数 |
| D3 | `boundary == 0` / `boundary == extent`（`progress = 0` / `1`） | 分别逐字节等于左层 / 右层（`oR = 1`） |
| D4 | 两层完全覆盖、`oR = 1`、四方向中点 | 输出 RGB 等于按方向选择的左 / 右像素，输出 C = 255；与单轨 wipe 几何一致 |
| D5 | PiP 覆盖率：左层部分区域 `CL = 0`，右层满覆盖 | 选出左层的未覆盖像素 `outC = 0` 且 RGB 清零；选出右层的像素 `outC = 255` |
| D6 | 右片段 `rightOpacityQ16 = 32768` | 取右层像素 `outC = round(CR * 0.5)`，RGB 不变；取左层像素不受影响 |
| D7 | 准入 | `upperTrackWipeAdmitted` 对非最底轨 wipe 为 true、最底轨为 false；`admitMultiTrackLayerTransition` 传 wipe 放行参数不抛，对上层 push 仍抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` |
| D8 | 非法输入 | 长度不符 → `S5_TRACK_STACK_SIZE_MISMATCH`；非法 direction / progress 越界 → `UNSUPPORTED_EDIT_TECHNIQUE`；奇数 extent → `UNSUPPORTED_EDIT_TECHNIQUE`（来自 `wipeEvenBoundary`） |

### 5.2 SDK 端到端（Linux 本地，监视器预览帧 vs 真实 `encodeS1` 导出解码前节目帧）

| 编号 | 场景 | 断言 |
| --- | --- | --- |
| S1 | 下层红色满幅；上层蓝→绿 wipe（`direction = left`），上层两侧 `sx = sy = 0.5`（PiP），窗口中点帧 | 预览 == 导出逐字节；PiP 画面外露出下层红色，而非黑色 |
| S2 | 同 S1，四方向 `left / right / up / down` 各取窗口前段、中点、后段帧 | 预览 == 导出；边界位置与同一 wipe 单轨渲染一致，边界为偶数 |
| S3 | 上层两侧满幅、无 transform/crop、opacity = 1 | 预览 == 导出；结果与同一 wipe 单轨渲染逐字节一致 |
| S4 | 上层 wipe + 非黑不透明 `backgroundRGBA`（G15） | 预览 == 导出；未覆盖区露出下层，下层空隙处露出底色 |
| S5 | 上层右片段 opacity 0.5 | 预览 == 导出；入画侧覆盖率按 0.5 衰减、透出下层 |
| S6 | 三轨：中间轨 wipe、上层不透明 PiP；以及上层 G17 溶解回归 | 叠放顺序正确，预览 == 导出；G17 溶解结果不变 |
| S7 | 上层 push / slide / zoom 等其余非溶解转场 | 预览与导出仍同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` |
| S8 | 最底可见轨 wipe + 上层 PiP；含音频轨工程 | 最底轨 wipe 与 G18 前逐字节一致（零回归）；节目音频 PCM 预览与导出一致且不变 |

---

## 6. 全局红线与零冲突核对

- **零跨线改动**：零改动 `native/studio_media/`、`studio_editor_ui`、`studio_audio_dsp`、`SetAudioTrackState`、`syncLock`、字幕导出、`studio_peer_*`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/` 与任何冻结测试；
- **不打开关闭项**：不触碰 `ExplicitSourceCaptionCrop`；不改变视频/字幕轨 mute/solo 准入语义；不烧录字幕进 MP4 或预览；不给 wipe 增加羽化 / 软边参数；
- **纯 Dart 约束**：`packages/studio_document/` 新增/修改文件零 `dart:io`/`dart:ffi`/`package:flutter/`；
- **fail-closed**：覆盖率采样缺失、两侧尺寸不同、源时间为负、隔离副本校验失败、非法方向或进度一律抛错，不退回不透明黑底；
- **依赖顺序**：G18 编码以 G17 `3cabf7d4` 合入主线为前提；G17 未合入前只做本纯文档规划与互审；
- **零冲突核对（`4e09b1b9`）**：本提交只新增 `docs/studio/preview-export-consistency/g18-upper-track-wipe-coverage-plan-20261218.md`，与字幕 Batch 10、UI Batch 10、音频 V-024 Slice 5 规划、跨端 Batch 14 规划及 G17 代码均无同名文件；
- **诚实范围**：仅云端 Linux CPU 本地 `dart analyze` + `dart test` 验证；不宣称其余上层转场已支持，不宣称六端真机或整包预览与导出一致。

---

## 7. 自审清单

- [x] 已对照 G17 `3cabf7d4` 确认上层 wipe 仍被拒绝（`s5_multitrack_admission.dart:30–46`、`s5_upper_dissolve_layer.dart:53–62`、`s1_native_cpu_frame_source.dart:381–387`）；
- [x] 已确认 native 覆盖率入口对转场输出不透明帧（`studio_media.cpp:1945–1980`），单片段覆盖率可用（`1982–2019`）；
- [x] 已逐行核对单轨 wipe 几何（`render_wipe_frame` `929–969`、`wipe_even_boundary` `913–915`、`wipeEvenBoundary` `wipe_transition.dart:44–45`），确认硬边、无羽化；
- [x] 已确认 wipe 点携带 `point.wipe.progress` / `direction` 与两侧 `sourceTime`、opacity、transform、raster（`timeline_graph.dart:42`、`724–754`）；
- [x] 已确认 G17 隔离函数会删除该轨 `studio.fx/wipeTransition` 效果（`s5_upper_dissolve_layer.dart:20`、`252–257`），可直接复用；
- [x] 已核对两处 G12 测试与 G17 S6：上层拒绝用例均使用 push / zoom 或默认参数，G18 无需修改；
- [x] 硬边逐像素选择，无线性混合，完全覆盖像素与 native 逐字节一致；
- [x] 左 opacity 由叠层施加一次、右 opacity 乘入入画侧覆盖率，与 G17 及 native 覆盖率入口语义一致；
- [x] 其余上层转场保持原拒绝码；不与队友分支文件重叠；不重复 G1–G17 已完成内容；
- [x] 本提交仅 1 份文档，零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `g18-upper-track-wipe-coverage-plan-20261218.md` | 全文新增（R1） | G17 之后，多视频轨非最底可见轨上的方向擦除 wipe 仍在预览与导出两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`，因为 native 转场层输出为不透明帧 | 起草 PEC G18 纯文档规划：非最底可见轨 wipe 复用 G17 两侧单片段覆盖率采样，纯 Dart 按单轨 wipe 同一偶数边界与四方向规则硬边选择并保留被选侧覆盖率，再参与 G12 线性光叠层；其余上层转场继续同拒；零 C++ / schema v9 改动；编码依赖 G17 `3cabf7d4` 先合入；送四家互审（零产品代码、未推送） | 啾啾接续 PEC G18 规划推进 |
| 2026-12-18 | `g18-upper-track-wipe-coverage-plan-20261218.md` | §5 / §8（R2 编码记录） | 规划基线 `4e09b1b9`，G17 尚未合入 | 按 4/4 过审规划在独立工作区 `jiujiu/pec-g18-upper-track-wipe-code-20261218` 以实际编码基线 **`cc3c75ee`**（G17 已于 `cc3c75ee` 合入）先红后绿 TDD 实现：新增纯 Dart `s5_upper_wipe_layer.dart`，`studio_document.dart` +1 行导出，`s5_multitrack_admission.dart` 新增 `isWipeTransition` 放行参数与 `upperTrackWipeAdmitted`，`s1_native_cpu_frame_source.dart` 在 G17 溶解分支后新增上层 wipe 分支。RED：文档层测试因符号缺失加载失败；SDK S1–S6 与 S8 均因 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` 失败。GREEN（仅云端 Linux CPU 本地验证）：`dart analyze` 6 个文件 No issues found；文档层 G18 8/8、G17 8/8、G12 7/7；SDK G18 8/8、G17 8/8、G12 7/7；`rg` 禁词 0 命中；零 C++ 改动。**与规划偏差（如实记录）**：规划 §2.3 / S3 称完全覆盖像素与单轨 wipe 逐字节一致，实测上层 wipe 与同一 wipe 单轨渲染的边界位置与逐像素选侧完全一致，但颜色并非逐字节一致：水平方向（left/right）最大通道差 Δ=2，垂直方向（up/down）在边界相邻行因 native `render_wipe_frame` 额外经过 RGBA→YUV420→RGBA 往返与色度抽样，最大 Δ=40。因此 S2/S3 对单轨参照改为断言逐像素选侧一致（leg mismatch = 0）、边界为偶数，并限制水平 Δ≤2、垂直 Δ≤40；预览与真实 `encodeS1` 导出之间仍逐字节一致。该单轨参照色差是否需要进一步对齐 native，留待互审判断。预览与导出整体仍未一致。 | 啾啾 PEC G18 编码 |
