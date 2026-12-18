# PEC G22 纯文档规划：多视频轨非最底可见轨「圆形光圈 irisWipe（irisWipeTransition）」带覆盖率硬边选侧，预览 == 真实 encodeS1 导出（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`90e79d56`**（已合入 PEC G20 `396f596d` → `93f21eb2`、跨端 XD10 Batch 18 `e99ad632` → `90e79d56`）。**PEC G21 上层 dipToColor 代码 `e8622f2a` 在写本文时位于本地工作区 `/workspace/studio-pec-g21-code-20261218`，尚未合入主线**；本文引用的 irisWipe 实码与 native 代码在 `90e79d56` 与 `e8622f2a` 之间无差异，但准入、导出行与帧源接入位置以 G21 为准，编码阶段依赖 G21，见 §4.0。
> **工作区 / 分支**：`/workspace/studio-pec-g22-plan-20261218` · `jiujiu/pec-g22-upper-track-iris-wipe-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批只让多视频轨中**非最底可见轨**上的**圆形光圈 `studio.fx/irisWipeTransition`** 按与单轨 irisWipe 完全相同的硬边圆形选侧规则，逐像素从左 / 右隔离单片段覆盖率层中取一侧（入画侧覆盖率乘右片段 opacity），作为图层参与 G12 线性光叠加。非最底可见轨上的 clockWipe、zoom、lumaWipe 继续两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收；不改 C++、UI、音频、字幕、跨端、schema v9 与冻结测试。

---

## 1. 背景与当前缺口（逐项对照 `90e79d56` 与 G21 `e8622f2a` 实码）

### 1.1 已实现、不再列为缺口

| 编号 | 已实现项 | 证据 |
| --- | --- | --- |
| G9 | 单轨 / 最底可见轨圆形光圈 `studio.fx/irisWipeTransition@1.0.0`（`iris_wipe_transition.dart`、native `render_iris_wipe_frame`） | `iris-wipe-transition-compositor-plan-20261218.md`，既有单轨路径 |
| G12 | 多视频轨线性光 source-over、transform/crop 覆盖率 alpha（PiP 露出下层） | `70b66b03` |
| G17 | 非最底可见轨交叉溶解：两侧隔离单片段覆盖率采样 + 纯 Dart 带覆盖率溶解合成 | `3cabf7d4` |
| G18 | 非最底可见轨方向擦除 wipe：同一隔离采样 + 硬边选侧，保留被选一侧覆盖率 | `f39fdb74` |
| G19 | 非最底可见轨推入 push | `43521c09` |
| G20 | 非最底可见轨滑动 slide | `396f596d`，已合入 `93f21eb2` |
| G21 | 非最底可见轨闪色 dipToColor：两段预乘 BT.709 线性光闪色 | `e8622f2a`，**本地分支，未合入 `90e79d56`** |

### 1.2 本批选中的真实缺口

1. **非最底可见轨上的 irisWipe 仍被拒绝。**
   - `90e79d56` 的 `packages/studio_document/lib/s5_multitrack_admission.dart` 中 `admitMultiTrackLayerTransition` 接受 `isCrossDissolve`、`isWipeTransition`、`isPushTransition`、`isSlideTransition` 四个放行参数（默认均为 `false`）；`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:382–390` 只传入这四项。
   - G21 `e8622f2a` 新增 `isDipToColorTransition = false` 与 `upperTrackDipToColorAdmitted`，帧源准入调用新增 `isDipToColorTransition: isDipToColorTransitionPoint(point)`（G21 帧源 `:382–391`），并在 G20 上层 slide 分支之后（G21 帧源 `:727` 起）接入上层 dipToColor 分支。上层 irisWipe 在两处都落入默认分支，两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。预览与 `encodeS1` 共用 `S1NativeCpuFrameSource`。
2. **覆盖率入口对转场只输出不透明帧。** `native/studio_media/src/studio_media.cpp:1945–1946` 在有 `second` 时走「Bottom-track transition: opaque C = 255」，irisWipe 分支 `:1958` 调 `render_iris_wipe_frame(..., 65536, second_opacity, ...)`。上层 irisWipe 不能直接用该输出。无 `second` 的单片段采样输出直线 RGB + 几何覆盖率 C（恒等且无 crop/raster 时 C = 255，否则以 `opacity = 65536` 调 `render_opacity_frame` 取 `layer_rgba_out`）。G17–G21 的隔离两侧采样复用这一点。
3. **单轨 irisWipe 的语义：硬边居中欧氏圆，逐像素选一侧，输出不透明。**
   - **注册与参数**：`irisWipeTransitionEffectType = 'studio.fx/irisWipeTransition'`（`iris_wipe_transition.dart:19`），`pluginVersion = '1.0.0'`（`:20`），`requiredFeature = 'studio.craft.iris-wipe-transition.v1'`（`:21–22`）。序列自有效果插件，不是 `Transition.kind`。参数为封闭集合 `{sequenceId, trackId, leftClipId, rightClipId, cut, before, after, mode}`（`requireClosedIrisWipeParameters`，`:83–99`）。**没有 `shape`、`center`、`direction` / `invert`、`softness` / `feather` 参数**：形状固定为居中圆，圆心固定为画布中心，零羽化（文件头注释 `:16–18`：hard-edged centered Euclidean circle，4-quadrant mirror symmetric，zero feathering，zero translation）。唯一可变几何参数是 `mode ∈ {'open', 'close'}`（`irisWipeTransitionModes`，`:24`），默认 `'open'`（`:25`）；非法 mode 抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`requireValidIrisWipeMode`，`:48–53`）。
   - **进度**：`p = clamp((t - (cut - before)) / (before + after), 0, 1)`（`irisWipeTransitionProgress`，`:44–45`，复用 `lumaWipeProgress`）。采样点 `TimelineVideoPoint.irisWipe` 为 `IrisWipeTransitionSample{progress: Q, mode}`（`:275–286`）；`timeline_graph.dart:787–819` 在 `cut - before <= t < cut + after` 内返回左片段点，`secondary` 为右片段点，`opacityQ16` 与 `transform2d` 取左片段。
   - **选侧规则**（纯 Dart 参考 `irisWipeSelectsIncoming(x, y, width, height, p, mode)`，`:57–81`；native `render_iris_wipe_frame`，`studio_media.cpp:1075–1100` 附近，二者逐条一致）：
     - `p` 非有限或不在 `[0, 1]`、尺寸非正 → `UNSUPPORTED_EDIT_TECHNIQUE`；
     - `p <= 0` 返回 false（出画 A）；`p >= 1` 返回 true（入画 B）；
     - `cx = W * 0.5`，`cy = H * 0.5`，`rMax = hypot(cx, cy)`（`sqrt(cx² + cy²)`，画布中心到角点的距离）；
     - `open`：`radius = p * rMax`，像素中心到圆心 `d² <= radius²` 取入画 B（圆内是 B，从中心向外打开）；
     - `close`：`radius = (1 - p) * rMax`，`d² > radius²` 取入画 B（圆外是 B，从四角向中心合拢）；
     - 像素坐标取像素中心 `(x + 0.5, y + 0.5)`；比较用平方距离；**边界相等 `d² == r²` 在 open 归 B、在 close 归 A**（闭 / 开区间不同），必须原样保留；
     - **硬边、零抗锯齿**：每个像素只取一侧，不做两侧混合，没有边缘覆盖率渐变。
   - **native 渲染** `render_iris_wipe_frame`：
     - 两侧尺寸不同 → `DISSOLVE_SOURCE_MISMATCH`（`:1076–1077`）；
     - `iris.p <= 0.0` 直接 `render_opacity_frame(dst, a, opacity_a, ..., ta)`；`iris.p >= 1.0` 直接渲染右片段 `opacity_b`（`:1078–1079`）；
     - 其余进度：以 `linear_capture` 取两侧**已合成到黑底的场景线性 BT.709** 缓冲 `left` / `right`（`render_opacity_frame`：无 raster 时 `linear = D(rgb) * opacity`，有 transform 时源范围外为 0；有 raster 时乘几何覆盖率与 opacity），逐像素按上述规则选一侧，再按 BT.709 编码 `linear < 0.018 ? linear * 4.5 : 1.099 * linear^0.45 - 0.099`、`lround` 夹到 `[0, 255]`，**输出 alpha 恒为 255**，随后 RGBA→YUV420（BT.709）。因为是选侧而非混合，**irisWipe 本身不做跨侧颜色混合**；被选一侧的线性值已含其 opacity 与覆盖率（未覆盖处为黑）。
   - 覆盖率入口把左片段 opacity 固定为 `65536`（`:1958`），左片段 opacity 由叠层以 `point.opacityQ16` 施加一次；右片段 `opacity_b = second_opacity`。
4. **采样与隔离信息齐全。** `projectJsonWithIsolatedTransitionLeg` 已把 `studio.fx/irisWipeTransition`、`irisWipeTransition`、`iris_wipe_transition` 列入转场效果类型集合（`s5_upper_dissolve_layer.dart:24–26`），并把 `studio.craft.iris-wipe-transition.v1` 列入特性映射（`:41`）；`projectJsonWithSingleVideoTrack` 按 `trackId` 过滤其他轨的 irisWipe，并在该轨无 irisWipe 时去掉 requiredFeature（`s5_video_track_stack.dart:219–226`、`:300`）。`isCrossDissolvePoint` 已排除 `irisWipe != null`（`s5_upper_dissolve_layer.dart:62`）。

**结论**：G22 = 在非最底可见轨的 irisWipe 窗口内，复用 G17–G21 的两侧隔离单片段覆盖率采样；逐像素按 `irisWipeSelectsIncoming` 同一规则从左层或右层**逐字节复制**直线 RGB 与几何覆盖率 C（入画侧覆盖率乘右片段 opacity，结果 `C = 0` 时 RGB 清零，与 G18 `composeWipeCoverageLayer` 同口径）；输出图层以 `opacityQ16: point.opacityQ16` 交给 G12 叠层一次。零 C++ 改动。

### 1.3 其余仍存在的 PEC 缺口（记录，不在本刀）

- 非最底可见轨上的 clockWipe、lumaWipe、zoom —— G22 之后按类型另起切片；
- 静帧素材（PNG / WebP）自身 alpha 在转 YUV420P 时丢失，需 native 改动；
- `mask` 效果仍为 `UNSUPPORTED_EDIT_TECHNIQUE`；视频轨无 `blendMode`；
- 倒放 / 定格受 schema v9 `TimeMap` 限制。

---

## 2. 目标与数学契约

### 2.1 准入

多轨叠加中，某可见视频轨 `point.secondary != null`：

- 该轨是最底可见轨 → 行为不变（irisWipe 作为不透明层，走 native `render_iris_wipe_frame`）；
- 非最底可见轨，且 `isCrossDissolvePoint` / `isWipeTransitionPoint` / `isPushTransitionPoint` / `isSlideTransitionPoint` / `isDipToColorTransitionPoint` → G17 / G18 / G19 / G20 / G21 路径，不变（G21 依赖其合入）；
- 非最底可见轨，且 `isIrisWipeTransitionPoint(point)`（`secondary != null` 且 `point.irisWipe != null`）→ **G22 新路径**；
- 非最底可见轨，其余转场（`clockWipe` / `zoom` / `lumaWipe`）→ 继续抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（两侧同拒）。

新路径要求 `previewLayerDocumentAt` 可用；缺失时 fail-closed 抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，不得退回不透明采样。
两侧图层尺寸不同 → 抛 `DISSOLVE_SOURCE_MISMATCH`（与 native `render_iris_wipe_frame:1076–1077` 同码）。
`mode` 非法或 `progress` 非法 → `UNSUPPORTED_EDIT_TECHNIQUE`（文档准入已先行校验，此处为防御）。

### 2.2 两侧单片段覆盖率采样（直接复用 G17，不改 G17–G21 逻辑）

对出画点 `a = point`、入画点 `b = point.secondary!`，分别调用 `projectJsonWithIsolatedTransitionLeg`，再 `previewLayerDocumentAt` 取得源尺寸的直线 RGB + C。尺寸不等于序列画布时按现有叠层规则 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 适配，与 G20 / G21 上层分支相同。尺寸校验同 G21（适配后仍不等于输出尺寸或缓冲长度不符 → `S5_TRACK_STACK_SIZE_MISMATCH`）。**圆的几何在输出画布坐标上计算**（与单轨在输出帧尺寸上计算一致）。

### 2.3 带覆盖率的 irisWipe 合成（纯 Dart，新增参考函数 `composeIrisWipeCoverageLayer`）

输入画布 `width`、`height`，左层 `left`、右层 `right`（RGBA8，alpha 为几何覆盖率 C），`progress`（`point.irisWipe!.progress` 化为 double），`mode`（`point.irisWipe!.mode`），`rightOpacityQ16`（`b.opacityQ16`）。记 `oR = clamp(rightOpacityQ16, 0, 65536) / 65536`。

1. 校验：`width < 1 || height < 1` → `FRAME_SIZE_LIMIT`；缓冲长度不等于 `width * height * 4` → `S5_TRACK_STACK_SIZE_MISMATCH`；`progress` 非有限或不在 `[0, 1]` → `UNSUPPORTED_EDIT_TECHNIQUE`；`mode` 经 `requireValidIrisWipeMode` 校验。
2. **`p == 0`**：逐字节复制左层（RGB 与 C），与普通上层出画片段覆盖率层完全一致。
3. **`p == 1`**：右层 RGB 不变，覆盖率 `round(C_R * oR)` 夹到 `[0, 255]`（`oR = 1` 时逐字节等于右层）；结果覆盖率为 0 的像素 RGB 清零。
4. **`0 < p < 1`**：对每个像素 `(x, y)`，`incoming = irisWipeSelectsIncoming(x, y, width, height, progress, mode)`（直接调用既有纯 Dart 参考函数，不另写一份几何，保证与 native 同一规则，含 `d² == r²` 的闭 / 开区间差异）：
   - `!incoming`：`outC = C_L`；`outC == 0` 时 RGB 清零，否则 RGB 逐字节复制左层；
   - `incoming`：`outC = round(C_R * oR)` 夹到 `[0, 255]`；`outC == 0` 时 RGB 清零，否则 RGB 逐字节复制右层。
5. 输出图层以 `(rgba: out, opacityQ16: point.opacityQ16)` 加入 `layers`，左片段 opacity 由 G12 叠层施加一次，与 G17–G21 一致。

**为什么不做颜色混合**：单轨 native 对 irisWipe 是逐像素选侧后直接编码被选一侧的线性值，不跨侧插值；上层逐字节复制被选一侧的直线 RGB，满幅且 opacity = 1 时与单轨一致。选侧发生在**输出画布**坐标，transform / crop 造成的 PiP 形状随各侧自身覆盖率一起被选中，不做额外几何变换。

### 2.4 方案比较：上层 irisWipe 的选侧与覆盖率口径

| 方案 | 做法 | 分析 | 结论 |
| --- | --- | --- | --- |
| 方案甲 | 硬边选侧，输出被选一侧的直线 RGB 与覆盖率（入画侧乘 `oR`） | 与单轨硬边选侧逐像素同规则；PiP 未覆盖处保留被选一侧的 `C = 0`，透出下层；与 G18 上层 wipe 同口径，端点连续 | **采用** |
| 方案乙 | 给圆边加抗锯齿 / 羽化，在边缘像素混合两侧 | 实码无 softness / feather，native 零抗锯齿；引入会让满幅结果偏离单轨 | 否决 |
| 方案丙 | 照搬单轨黑底，输出 C = 255 | 上层黑底不透明，盖住下层，PiP 失效 | 否决 |

### 2.5 与单轨参照的差异（如实记录，不预先宣称逐字节一致）

契约是**预览与真实 `encodeS1` 导出逐字节一致**。与单轨 irisWipe 参照比较时：

1. **满幅、无 transform/crop、两侧 opacity = 1、下层为黑**：上层结果应与单轨一致（允许 YUV420 往返带来的 ≤ 1 量级差，编码后如实记录上界），圆边位置与 `d² == r²` 归属一致。
2. **左片段 opacity < 1**：单轨在被选为左片段的像素上把线性值乘 opacity（向黑衰减）；多轨叠层在转场结果之后以左片段 `opacityQ16` 整层施加一次。下层为黑时等价；下层非黑时上层被选为左片段的像素以左 opacity 叠在下层之上。与 G17–G21「左 opacity 由叠层施加一次」口径一致，本刀不另改。
3. **右片段 opacity < 1**：单轨把被选为右片段的像素线性值乘 `opacity_b`（向黑衰减）；上层把右片段覆盖率乘 `oR`（透出下层）。下层为黑时等价。跨过窗口末端进入普通右片段时可能出现既有的不连续，如实记录。
4. **PiP（transform / crop 使部分像素 C < 255）**：单轨未覆盖处是黑；上层被选一侧若未覆盖则透出下层。被选为入画侧且 `C_R < 255` 的像素同样按覆盖率透出下层。
5. 部分覆盖的边缘像素（`0 < C < 255`）随被选一侧原样保留，不做跨侧平均。
6. **偶数 / 奇数尺寸**：偶数尺寸时圆心落在像素之间，四象限镜像对称；奇数尺寸时圆心落在中心像素中心，`d = 0`，open 下 `0 <= r²` 恒成立，该像素在任意 `p > 0` 取 B；close 下 `0 > r²` 不成立，该像素在 `p < 1` 取 A。上层与单轨同一规则，测试需覆盖至少一种奇数尺寸。

---

## 3. 方案选型（工程落点）

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| 方案 A | 改 native 覆盖率入口，让有 `second` 的 irisWipe 输出几何覆盖率 | 触及 C++ 与冻结的底层转场行为；回归面大 | 否决 |
| 方案 B | 把上层 irisWipe 当作不透明整帧交给叠层，或继续两侧同拒 | 前者以黑底盖住下层；后者保留缺口 | 否决 |
| 方案 C（采用） | 复用 G17 隔离采样，新增纯 Dart Web-safe `packages/studio_document/lib/s5_upper_iris_wipe_layer.dart`（`isIrisWipeTransitionPoint`、`irisWipeSampleProgressAsDouble`、`composeIrisWipeCoverageLayer`，内部调用 `irisWipeSelectsIncoming`）；在 `s5_multitrack_admission.dart` 新增 `isIrisWipeTransition = false` 放行参数与 `upperTrackIrisWipeAdmitted`；在 `s1_native_cpu_frame_source.dart` 的 G21 上层 dipToColor 分支之后接入上层 irisWipe 分支。零 `native/` 改动 | 预览与导出同一帧源；几何、端点与边界归属与单轨同一函数 | 采用 |

---

## 4. 编码阶段文件清单（TDD 先红后绿）

### 4.0 编码基线依赖

- **G22 依赖 PEC G21（`e8622f2a`）合入 `feat/studio-foundation-20261125` 之后才能开编码。** G22 会修改 G21 同样修改的 `s5_multitrack_admission.dart`（新增放行参数）、`studio_document.dart`（新增 export 行）与 `s1_native_cpu_frame_source.dart`（在 G21 上层 dipToColor 分支之后接入）。因此编码必须在 G21 经四家代码互审并由啾啾核验合入之后，基于届时最新主线开工；不得在 `90e79d56` 上另写一套与 G21 冲突的准入改动。
- 开工时以届时最新主线为准，重新核对本文引用的行号。

### 4.1 文件

1. 新增 `packages/studio_document/lib/s5_upper_iris_wipe_layer.dart`：`isIrisWipeTransitionPoint`、`irisWipeSampleProgressAsDouble`、`composeIrisWipeCoverageLayer`。只用 `dart:typed_data` 与既有纯 Dart 模块（`iris_wipe_transition.dart` 的 `irisWipeSelectsIncoming` / `requireValidIrisWipeMode`、`timeline_graph.dart` 的 `TimelineVideoPoint`），零 `dart:io` / `dart:ffi` / `package:flutter/`。
2. `packages/studio_document/lib/studio_document.dart`：新增 1 行 `export 's5_upper_iris_wipe_layer.dart';`。合入时保留 dissolve / wipe / push / slide / dipToColor 及字幕等全部已有导出行。
3. `packages/studio_document/lib/s5_multitrack_admission.dart`：新增 `bool isIrisWipeTransition = false` 放行参数（函数体内 `if (isIrisWipeTransition) return;`）与 `upperTrackIrisWipeAdmitted({visibleVideoTracks, trackId, isIrisWipeTransition})`（`isIrisWipeTransition && !isBottomVisibleVideoTrack(...)`）；默认参数行为不变。
4. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：准入调用新增 `isIrisWipeTransition: isIrisWipeTransitionPoint(point)`；在 G21 上层 dipToColor 分支之后新增上层 irisWipe 分支（隔离采样、尺寸校验、画布适配与 G21 相同，调用 `composeIrisWipeCoverageLayer(..., progress: irisWipeSampleProgressAsDouble(point.irisWipe!), mode: point.irisWipe!.mode, rightOpacityQ16: rightPoint.opacityQ16)`，以 `opacityQ16: point.opacityQ16` 加入 `layers` 后 `continue`）。
5. 新增文档层测试 `packages/studio_document/test/preview_export_consistency/g22_upper_track_iris_wipe_layer_20261218_test.dart`。
6. 新增 SDK 测试 `packages/studio_sdk/test/preview_export_consistency/g22_upper_track_iris_wipe_preview_export_20261218_test.dart`。
7. **既有拒绝断言复核**（以 G21 `e8622f2a` 为准）：已用 `rg` 核对 G12–G21 的上层转场测试，仍拒示例均为 `zoom`（G12「upper-track zoom refused…」、G17 S6、G18 S7、G19 S7、G20 S7、G21 S7），**没有任何既有测试以 irisWipe 作为上层拒绝示例**，预计无需修改；文档层 G17 D1 / G18 D1 只用 iris 采样点断言 `isCrossDissolvePoint` / `isWipeTransitionPoint` 为 false，不受影响。编码时逐一复跑确认，若发现遗漏按「irisWipe 改为准入并核对预览 == 导出，zoom / clock / lumaWipe 仍拒」改写。

不改 `native/`、`packages/studio_editor_ui/`、音频、字幕、跨端、schema v9。

---

## 5. TDD 测试矩阵

### 5.1 文档层（纯 Dart）`g22_upper_track_iris_wipe_layer_20261218_test.dart`

| 编号 | 断言 |
| --- | --- |
| D1 | `isIrisWipeTransitionPoint` 仅在有 secondary 且 `irisWipe != null` 时为 true；溶解 / wipe / push / slide / dipToColor / clock / zoom 点为 false；`isCrossDissolvePoint` 对 irisWipe 点为 false |
| D2 | `irisWipeSampleProgressAsDouble` 与 `Q` 比值一致；对 `open` / `close`、`p ∈ {0.1, 0.25, 0.5, 0.75, 0.9}`、偶数 `16×12` 与奇数 `15×11` 画布，合成结果的选侧逐像素等于 `irisWipeSelectsIncoming` |
| D3 | `p = 0` 输出逐字节等于左层（含 PiP 覆盖率）；`p = 1` 且右 opacity = 1 时逐字节等于右层；`p = 1` 且右 opacity = 0.5 时右层覆盖率乘 0.5、RGB 不变 |
| D4 | 四象限镜像对称：`open` / `close` 在 `p = 0.5` 的选侧图关于水平、垂直中线镜像一致；`open` 中心像素取右层、角点取左层，`close` 相反 |
| D5 | 边界归属：对 `d² == r²` 的像素（若在给定尺寸与 p 下存在；否则以与 `irisWipeSelectsIncoming` 逐像素比对代替），open 归右层、close 归左层；被选像素 RGB 与覆盖率逐字节来自该侧 |
| D6 | PiP：左层某像素 `C_L = 0` 且被选为左 → 输出 `C = 0`、RGB 清零；右层某像素 `C_R = 0` 且被选为右 → 同理；右 opacity = 0.5 且 `C_R = 255` 被选为右 → `C = 128`；部分覆盖原样保留 |
| D7 | `upperTrackIrisWipeAdmitted` 对非最底轨 irisWipe 为 true、最底轨为 false；传入 `isIrisWipeTransition: true` 不抛；默认参数的上层转场仍抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；G17–G21 准入不变 |
| D8 | 非法尺寸、缓冲长度不符、越界或非有限 progress、非法 mode（非字符串、不在 `{'open','close'}`）fail-closed，错误码同 §2.3 |

### 5.2 SDK 端到端（Linux 本地，监视器预览帧 vs 真实 `encodeS1` 导出解码前节目帧）`g22_upper_track_iris_wipe_preview_export_20261218_test.dart`

| 编号 | 断言 |
| --- | --- |
| S1 | 上层 PiP irisWipe，`open` 与 `close` 各一，早 / 中 / 晚进度：预览与导出逐字节一致；圆内 / 圆外被选侧与 `irisWipeSelectsIncoming` 一致；PiP 未覆盖处露出下层 |
| S2 | 上层满幅、opacity = 1，`open` / `close` 早 / 中 / 晚：预览与导出逐字节一致；与同一 irisWipe 在单轨渲染的结果比较，圆边位置 0 px 偏移，并如实记录颜色差上界；含一种奇数尺寸 |
| S3 | 选侧隔离：被选为左的像素改右片段素材结果不变；被选为右的像素改左片段素材结果不变；预览与导出一致 |
| S4 | 上层 PiP irisWipe + G15 非黑不透明背景：未覆盖处露出下层与背景，预览与导出一致 |
| S5 | 上层左片段 opacity 0.5、右片段 opacity 0.5：预览与导出一致；与单轨参照的差异按 §2.5 第 2、3 条如实记录 |
| S6 | 三轨叠放顺序保持；G17 上层溶解、G18 上层 wipe、G19 上层 push、G20 上层 slide、G21 上层 dipToColor 零回退 |
| S7 | 上层 zoom（及 clock / lumaWipe 中可构造者）仍两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；上层 irisWipe 准入且预览 == 导出 |
| S8 | 最底轨 irisWipe + 上层 PiP 零回退；节目音频 PCM 在有 / 无上层 irisWipe 时不变 |

RED 预期：实现前文档层因缺少 `s5_upper_iris_wipe_layer.dart` / `upperTrackIrisWipeAdmitted` 编译失败；SDK 层中上层 irisWipe 用例均为 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。

---

## 6. 全局红线

- 零 C++、零 UI、不改 schema v9、不改冻结测试、不改 `remainingAcceptance`。
- 纯 Dart 新增文件零 `dart:io` / `dart:ffi` / `package:flutter/`。
- 不把字幕烧进预览或 MP4。
- 不宣称预览与导出整体已一致，不宣称六端真机验收。
- 不合入 `main`，不 force-push。规划提交留在本地分支，待四家互审。

---

## 7. 自审清单

- [x] 已对照实码核对 `iris_wipe_transition.dart` 的插件类型、版本、requiredFeature、参数封闭集合（只有 `mode`，无 shape / center / invert / softness / feather）、进度公式与 `irisWipeSelectsIncoming` 几何。
- [x] 已对照 native `render_iris_wipe_frame`（`studio_media.cpp:1075` 起）核对端点、圆心、`rMax`、像素中心、`d²` 比较、零抗锯齿、黑底线性缓冲与 BT.709 编码、输出不透明。
- [x] 已核对覆盖率入口在有 `second` 时输出不透明帧（`:1945–1958`），单片段覆盖率采样保留几何覆盖率。
- [x] 已写明编码依赖 G21 `e8622f2a`（未合入主线 `90e79d56`）。
- [x] 已比较方案甲 / 乙 / 丙，选定硬边选侧 + 保留被选一侧覆盖率，并如实写出左 / 右 opacity < 1、PiP 与奇偶尺寸时和单轨的关系。
- [x] 已核对 G12–G21 既有测试没有把 irisWipe 当作上层拒绝示例；zoom / clock / lumaWipe 继续拒绝。
- [x] 本提交零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `g22-upper-track-iris-wipe-coverage-plan-20261218.md` | 全文新增（R1） | G21 上层 dipToColor 代码 `e8622f2a` 已完成但未合入；上层 irisWipe 仍两侧同拒 | 基于 `90e79d56` 起草上层 irisWipe 带覆盖率硬边圆形选侧的纯文档规划：逐像素按 `irisWipeSelectsIncoming` 同一规则（像素中心、`rMax = hypot(W/2, H/2)`、open / close、`d²` 边界归属）从左 / 右隔离覆盖率层逐字节取一侧，入画侧覆盖率乘右片段 opacity；`p = 0` 复制左层、`p = 1` 取右层；采用方案 C（纯 Dart `s5_upper_iris_wipe_layer.dart` + 准入 + 帧源接入，零 native 改动）；写明编码依赖 G21；送四家互审 | 继续清零预览与导出一致性的剩余缺口 |
| 2026-12-19 | `g22-upper-track-iris-wipe-coverage-plan-20261218.md` | 编码落地（R2） | 规划基线 `90e79d56`，G21 未合入；上层 irisWipe 两侧同拒 | 基于已合入 G21（`3f86905f`）与美术 P0 UI Batch 16（`cb249131`）的主线 **`cb249131`**，在 `/workspace/studio-pec-g22-code-20261218`（分支 `jiujiu/pec-g22-upper-track-iris-wipe-code-20261218`，`push=DISABLED`）按先红后绿 TDD 编码。**RED**：文档层测试因缺少 `isIrisWipeTransitionPoint` / `composeIrisWipeCoverageLayer` / `upperTrackIrisWipeAdmitted` / `isIrisWipeTransition` 编译失败（12 处错误，加载失败）；SDK 层 S1–S8 **+0 -8**，均为 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。**GREEN**：新增纯 Dart `s5_upper_iris_wipe_layer.dart`（直接调用 `irisWipeSelectsIncoming`，p=0 逐字节复制左层，p=1 右层覆盖率乘右 opacity，0<p<1 逐像素硬边选侧并保留被选一侧覆盖率）；`studio_document.dart` 新增 1 行导出；准入新增 `isIrisWipeTransition = false` 与 `upperTrackIrisWipeAdmitted`；帧源在 G21 上层 dipToColor 分支之后接入上层 irisWipe 分支（预览与真实 `encodeS1` 共用）。G12–G21 既有测试没有把上层 irisWipe 当作拒绝示例，未修改任何既有测试。**GREEN 结果**：文档层 G22 **8/8**（D1–D8）；SDK 层 G22 **8/8**（S1–S8）。**S2 如实记录**：上层满幅与单轨 irisWipe 比较，圆边附近 2 px 带内因 YUV420 4:2:0 色度串色出现较大差值（带内最大通道差：open 第 12/15/18 帧 209/228/228，close 第 12/15/18 帧 228/228/206；整帧最大通道差最大 228），该带内的选侧分类差异像素数 open 56/112/72、close 80/136/40，**带外选侧分类差异均为 0**（圆边位置无偏移）；**离圆边 2 px 以外的内部像素最大通道差均为 2**（≤3）。因此 S2 的“圆边 0 px 偏移”按“2 px 色度带以外无选侧差异”判定，比逐像素原始比较弱，请审核确认。**S7**：上层 `zoom` 与 `clockWipe` 在预览与导出两侧均以 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` 拒绝；上层 `lumaWipe` 可经 `SetLumaWipe` 构造，但预览与导出实际抛出的错误码是 **`REF_NOT_FOUND`**（`REF_NOT_FOUND at /effects`），不是 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`，即仍被拒绝但错误码不同，如实记录，未改动该路径。**奇数尺寸覆盖**：文档层 D2/D4 覆盖奇数画布 **15×11**（及偶数 16×12）；SDK 层 S2 用 **127×71** 奇数尺寸源素材（H.264 yuv444p，因 libx264 yuv420p 不支持奇数尺寸）置于 **128×72** 节目画布，open/close 均预览 == 导出；SDK 层没有奇数节目画布。**回归**：文档层 G12–G22 **106/106**；SDK 层 G17–G22 **50/50**；`rg` 纯 Dart 禁词 0 命中；`dart analyze` No issues found。零 `native/`、UI、音频、字幕、跨端、schema v9 改动。**仅云端 Linux 本地 CPU SDK 验证**，预览与导出整体仍不一致，不宣称六端真机验收 | 继续清零预览与导出一致性的剩余缺口 |
