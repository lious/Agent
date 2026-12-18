# PEC G21 纯文档规划：多视频轨非最底可见轨「闪色 dipToColor（dipToColorTransition）」带覆盖率两段线性光闪色，预览 == 真实 encodeS1 导出（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` = **`16379669`**（已合入 PEC G19 `d0e9b945`、字幕导出 Batch 14 `16379669`）。**PEC G20 上层 slide 代码 `396f596d` 在写本文时位于本地分支 `jiujiu/pec-g20-upper-track-slide-code-20261218`，正在四家代码互审，尚未合入主线**；本规划文档基于 `16379669` 起草，G20 对本文引用的 dipToColor、准入默认拒绝逻辑与 native 代码均无改动，编码阶段依赖 G20，见 §4.0。
> **工作区 / 分支**：`/workspace/studio-pec-g21-plan-20261218` · `jiujiu/pec-g21-upper-track-dip-to-color-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批只让多视频轨中**非最底可见轨**上的**闪色 `studio.fx/dipToColorTransition`** 按与单轨 dipToColor 相同的两段相位权重，在 BT.709 线性光里把当前一侧的「直线 RGB × 几何覆盖率」（预乘）与闪色做插值，并把覆盖率在当前一侧覆盖率与 1 之间插值，使中点整层为不透明闪色，作为图层参与 G12 线性光叠加。非最底可见轨上的 iris、clock、zoom、lumaWipe 继续两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收；不改 C++、UI、音频、字幕、跨端、schema v9 与冻结测试。

---

## 1. 背景与当前缺口（逐项对照 `16379669` 与 G20 `396f596d` 实码）

### 1.1 已实现、不再列为缺口

| 编号 | 已实现项 | 证据 |
| --- | --- | --- |
| G8 | 单轨 / 最底可见轨闪色 `studio.fx/dipToColorTransition@1.0.0`（`dip_to_color_transition.dart`、native `render_dip_to_color_frame`） | `dip-to-color-transition-compositor-plan-20261218.md`，既有单轨路径 |
| G12 | 多视频轨线性光 source-over、transform/crop 覆盖率 alpha（PiP 露出下层） | `70b66b03` |
| G17 | 非最底可见轨交叉溶解：两侧隔离单片段覆盖率采样 + 纯 Dart 带覆盖率溶解合成 | `3cabf7d4` |
| G18 | 非最底可见轨方向擦除 wipe：同一隔离采样 + 硬边选侧，保留被选一侧覆盖率 | `f39fdb74` |
| G19 | 非最底可见轨推入 push：同一隔离采样 + 按 native 偶数位移搬运两侧 RGB 与覆盖率 | `43521c09`，已合入 `d0e9b945` |
| G20 | 非最底可见轨滑动 slide：出画侧不动，入画侧滑入并线性光叠在出画侧之上 | `396f596d`，**本地分支，四家代码互审中，未合入 `16379669`** |

### 1.2 本批选中的真实缺口

1. **非最底可见轨上的 dipToColor 仍被拒绝。**
   - `16379669` 的 `packages/studio_document/lib/s5_multitrack_admission.dart`（80 行）中 `admitMultiTrackLayerTransition` 只接受 `isCrossDissolve`、`isWipeTransition`、`isPushTransition` 三个放行参数（默认均为 `false`）；`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:382–389` 只传入这三项。上层 slide 与上层 dipToColor 都两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（`admitMultiTrackLayerTransition` 第 78 行）。
   - G20 `396f596d` 新增 `isSlideTransition` 放行参数（默认 `false`）与 `upperTrackSlideAdmitted`，在帧源 G19 上层 push 分支之后接入上层 slide 分支；G20 SDK 测试 S7（`g20_upper_track_slide_preview_export_20261218_test.dart:644`）循环 `['zoom', 'dipToColor']` 仍断言上层 dipToColor 两侧同拒。预览与 `encodeS1` 共用 `S1NativeCpuFrameSource`。
2. **覆盖率入口对转场只输出不透明帧。** `native/studio_media/src/studio_media.cpp:1945–1959` 在有 `second` 时走「Bottom-track transition: opaque C = 255」，dipToColor 分支 `1959` 调 `render_dip_to_color_frame(..., 65536, second_opacity, ...)`。上层 dipToColor 不能直接用该输出。无 `second` 的单片段采样（`1982–2019`）输出直线 RGB + 几何覆盖率 C：恒等变换且无 crop/raster 时 C = 255（`1982–1983`），否则以 `opacity = 65536` 调 `render_opacity_frame` 取 `layer_rgba_out`（`2005`）。G17–G20 的隔离两侧采样复用这一点。`native/` 在 `16379669` 与 `396f596d` 之间无差异。
3. **单轨 dipToColor 的语义：两段式、场景线性 BT.709 混合、输出不透明。**
   - **注册与参数**：`dipToColorTransitionEffectType = 'studio.fx/dipToColorTransition'`（`dip_to_color_transition.dart:16`），`pluginVersion = '1.0.0'`（`:17`），`requiredFeature = 'studio.craft.dip-to-color-transition.v1'`（`:18–19`）。它是序列自有效果插件，不是 `Transition.kind`。参数为封闭集合 `{sequenceId, trackId, leftClipId, rightClipId, cut, before, after, colorRgb}`（`requireClosedDipToColorParameters`，`:110–131`）：**没有 `color` / `dipColor` / `hold` 参数**，颜色键名固定为 `colorRgb`。`colorRgb` 必须是长度 3 的 List，元素为 `int` 且在 `[0, 255]`（`requireValidDipToColorRgb`，`:86–98`），**没有 alpha 分量**，闪色恒为不透明纯色；默认 `dipToColorDefaultRgb = [0, 0, 0]`（黑），另有 `dipToColorWhiteRgb`。
   - **进度**：`p = clamp((t - (cut - before)) / (before + after), 0, 1)`（`dipToColorTransitionProgress`，`:42–43`，复用 `lumaWipeProgress`）。采样点 `TimelineVideoPoint.dipToColor` 为 `DipToColorTransitionSample{progress: Q, colorRgb}`（`:260–271`），`timeline_graph.dart:755–786` 在 `cut - before <= t < cut + after` 内返回左片段点，`secondary` 为右片段点，`opacityQ16` 与 `transform2d` 取左片段（`:771–772`）。
   - **相位权重**：`dipToColorPhaseWeights`（`:62–82`）：`p` 非有限或不在 `[0, 1]` 抛 `UNSUPPORTED_EDIT_TECHNIQUE`；`p <= 0.5` 为相位 1，`colorWeight = 2p`、`leftWeight = 1 - 2p`、`rightWeight = 0`，**`p == 0.5` 恰为 100% 闪色**；`p > 0.5` 为相位 2，`rightWeight = 2(p - 0.5)`、`colorWeight = 1 - rightWeight`、`leftWeight = 0`。
   - **native 渲染** `render_dip_to_color_frame`（`studio_media.cpp:993–1045`）：
     - 两侧尺寸不同 → `DISSOLVE_SOURCE_MISMATCH`（`994`）；
     - **`p <= 0` 直接 `render_opacity_frame(dst, a, opacity_a, ..., ta)`；`p >= 1` 直接渲染右片段 `opacity_b`**（`995–996`），即端点不做闪色混合；
     - 闪色先解码到线性：`enc = colorRgb[c] / 255`，`dip_linear = enc < 0.081 ? enc / 4.5 : ((enc + 0.099) / 1.099) ^ (1 / 0.45)`（`998–1002`），与 Dart `decodeBt709`（`s5_video_track_stack.dart:340–345`）同一 BT.709 传递函数，**是线性光混合，不是 sRGB，也不是编码值直接插值**；
     - **`p == 0.5`**：整帧逐字节写 `colorRgb`，alpha 255（`1004–1014`），不经解码再编码；
     - **`0 < p < 0.5`**：`render_opacity_frame(dst, a, opacity_a, ..., ta, &left)` 取左片段场景线性缓冲（`1016`），`w = p * 2`，逐通道 `(1 - w) * left + w * dip_linear`（`1017–1021`）；
     - **`0.5 < p < 1`**：取右片段线性缓冲，`w = (p - 0.5) * 2`，`(1 - w) * dip_linear + w * right`（`1025–1034`）；
     - 编码 `linear < 0.018 ? linear * 4.5 : 1.099 * linear ^ 0.45 - 0.099`，`lround` 后夹到 `[0, 255]`（与 Dart `encodeBt709` 一致）；**输出 alpha 恒为 255**，随后 RGBA→YUV420（BT.709）。
   - **opacity / transform / crop 在单轨里如何进入**：`linear_capture` 路径输出的是**已合成到黑底**的线性值。无 raster（crop / colorBasic）时：无矩阵变换则 `linear = D(rgb) * opacity`（`588`）；有矩阵变换则在源范围内双线性取样后乘 `opacity`，源范围外为 0（黑）（`616–629`）。有 raster 时：先得到覆盖内直线颜色并做曝光 / 对比度 / 饱和度，再乘几何覆盖率 `alpha` 与 `opacity`（`560–569`）。也就是说，单轨里未覆盖像素与 opacity 衰减都表现为**向黑**，并且黑底本身也会被闪色「染」向闪色。
   - 覆盖率入口把左片段 opacity 固定为 `65536`（`1959`），左片段 opacity 由叠层以 `point.opacityQ16` 施加一次；右片段 `opacity_b = second_opacity`。
4. **采样与隔离信息齐全。** `projectJsonWithIsolatedTransitionLeg` 已把 `studio.fx/dipToColorTransition` 及别名列入 `_sequenceTransitionEffectTypes`（`s5_upper_dissolve_layer.dart:21–23`），隔离单片段时会删掉该轨 dipToColor，并把 opacity 固定为 1、把该采样点已求值的 transform2d / crop / colorBasic 写成静态值；`projectJsonWithSingleVideoTrack` 也按 `trackId` 过滤其他轨的 dipToColor（`s5_video_track_stack.dart:210–218`、`299`）。

**结论**：G21 = 在非最底可见轨的 dipToColor 窗口内，复用 G17–G20 的两侧隔离单片段覆盖率采样；相位 1 只取左片段，相位 2 只取右片段（右片段覆盖率乘右片段 opacity），在线性光的**预乘**空间里与不透明闪色插值，覆盖率在当前一侧覆盖率与 1 之间按同一权重插值；`p = 0` 输出左片段覆盖率层，输出图层以 `opacityQ16: point.opacityQ16` 交给 G12 叠层一次。零 C++ 改动。

### 1.3 其余仍存在的 PEC 缺口（记录，不在本刀）

- 非最底可见轨上的 iris / clock / lumaWipe、zoom —— G21 之后按类型另起切片；
- 静帧素材（PNG / WebP）自身 alpha 在转 YUV420P 时丢失，需 native 改动；
- `mask` 效果仍为 `UNSUPPORTED_EDIT_TECHNIQUE`；视频轨无 `blendMode`；
- 倒放 / 定格受 schema v9 `TimeMap` 限制。

---

## 2. 目标与数学契约

### 2.1 准入

多轨叠加中，某可见视频轨 `point.secondary != null`：

- 该轨是最底可见轨 → 行为不变（dipToColor 作为不透明层，走 native `render_dip_to_color_frame`）；
- 非最底可见轨，且 `isCrossDissolvePoint(point)` → G17 路径，不变；
- 非最底可见轨，且 `isWipeTransitionPoint(point)` → G18 路径，不变；
- 非最底可见轨，且 `isPushTransitionPoint(point)` → G19 路径，不变；
- 非最底可见轨，且 `isSlideTransitionPoint(point)` → G20 路径，不变（依赖 G20）；
- 非最底可见轨，且 `isDipToColorTransitionPoint(point)`（`secondary != null` 且 `point.dipToColor != null`）→ **G21 新路径**；
- 非最底可见轨，其余转场（`irisWipe` / `clockWipe` / `zoom` / `lumaWipe`）→ 继续抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（两侧同拒）。

新路径要求 `previewLayerDocumentAt` 可用；缺失时 fail-closed 抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，不得退回不透明采样。
两侧图层尺寸不同 → 抛 `DISSOLVE_SOURCE_MISMATCH`（与 native `render_dip_to_color_frame:994` 同码）。
`colorRgb` 非法 → `requireValidDipToColorRgb` 抛 `UNSUPPORTED_EDIT_TECHNIQUE`（文档准入已先行校验，此处为防御）。

### 2.2 两侧单片段覆盖率采样（直接复用 G17，不改 G17–G20 逻辑）

对出画点 `a = point`、入画点 `b = point.secondary!`，分别调用 `projectJsonWithIsolatedTransitionLeg`，再 `previewLayerDocumentAt` 取得源尺寸的直线 RGB + C。尺寸不等于序列画布时按现有叠层规则 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 适配，与 G19 / G20 上层分支相同。两侧都采样，即使某一相位只用其中一侧，以便统一做尺寸校验，并让 `p = 0` / 相位切换的行为可测。

### 2.3 带覆盖率的 dipToColor 合成（纯 Dart，新增参考函数）

输入画布 `width`、`height`，左层 `left`、右层 `right`（RGBA8，alpha 为几何覆盖率 C），`progress`（`point.dipToColor!.progress` 化为 double），`colorRgb`（`point.dipToColor!.colorRgb`），`rightOpacityQ16`（`b.opacityQ16`）。

记 `D` / `E` 为 `decodeBt709` / `encodeBt709`；`K_c = D(colorRgb[c])`；`oR = clamp(rightOpacityQ16, 0, 65536) / 65536`。

1. 校验：`width < 1 || height < 1` → `FRAME_SIZE_LIMIT`；缓冲长度不等于 `width * height * 4` → `S5_TRACK_STACK_SIZE_MISMATCH`；`progress` 非有限或不在 `[0, 1]` → `UNSUPPORTED_EDIT_TECHNIQUE`；`colorRgb` 经 `requireValidDipToColorRgb` 校验。
2. **`p == 0`**：逐字节复制左层（RGB 与 C）。与端点处普通上层片段的覆盖率层完全一致，不做任何混合或舍入。
3. **`p == 0.5`**：每个像素输出 `(colorRgb[0], colorRgb[1], colorRgb[2], 255)`，逐字节写闪色，与 native `1004–1014` 一致。
4. **`0 < p < 0.5`（相位 1）**：令 `u = 2p`，当前一侧 `X = left`，`aX = C_L / 255`。
5. **`0.5 < p < 1`（相位 2）**：令 `u = uColor = 2(1 - p) = 1 - 2(p - 0.5)`（闪色权重由中点的 1 递减到末端的 0；右片段权重 `2(p - 0.5)` 由 0 递增到 1），当前一侧 `X = right`，`aX = (C_R / 255) * oR`。**`p == 1`**：右层覆盖率乘 `oR`、RGB 不变（`oR = 1` 时逐字节等于右层），与 native 端点直接渲染右片段一致（R2 澄清）。
6. 相位 1 / 2 内，对每个像素，在**预乘线性光**里插值：
   - 输出覆盖率 `cOut = (1 - u) * aX + u * 1`（即任务所述 `alphaX * (1 - 2p) + 1.0 * 2p` 在相位 1 的形式；相位 2 对称，`u` 从闪色一侧回到入画侧）；
   - 输出直线颜色 `outLin_c = ((1 - u) * aX * D(X_c) + u * K_c) / cOut`；
   - `out_c = E(outLin_c)`，`outC = round(cOut * 255)` 夹到 `[0, 255]`；
   - `cOut > 0` 在 `u > 0` 时恒成立（`cOut >= u`）；若出现 `cOut <= 0`（只可能在相位 2 `u = 0` 的不可达分支），输出 RGB 清零、`outC = 0`。
7. 输出图层以 `(rgba: out, opacityQ16: point.opacityQ16)` 加入 `layers`，左片段 opacity 由 G12 叠层施加一次，与 G17–G20 一致。

**为什么在预乘空间插值**：单轨 `linear_capture` 给出的正是「直线颜色 × 覆盖率 × opacity，未覆盖处为黑」的预乘黑底值，再与闪色线性插值。上层路径把其中的「黑底」换成覆盖率：预乘值插值决定颜色，覆盖率插值决定该层遮住下层的程度。两侧满幅（`C = 255`）、两侧 opacity = 1、下层为黑时，上层结果与单轨预乘黑底结果一致。

### 2.4 方案比较：上层 dipToColor 的颜色与覆盖率口径

| 方案 | 做法 | 分析 | 结论 |
| --- | --- | --- | --- |
| 方案甲（任务 Option A） | 闪色发生在上层片段覆盖范围内并向整层扩展：`cOut = aX * (1 - u) + 1 * u`，颜色按预乘线性插值（§2.3 第 6 条） | 满幅且 opacity = 1 时与单轨一致；PiP 未覆盖处随 `u` 逐渐被闪色覆盖，中点整层不透明闪色，与「闪到某个颜色」的定义一致；`p = 0` 与普通上层片段一致；覆盖率连续、确定 | **采用** |
| 方案乙 | 直接以片段 opacity 铺闪色：颜色 `(1 - u) * D(X) + u * K`（不预乘），覆盖率保持 `aX`（或 `aX * o`） | PiP 未覆盖处永远透出下层，中点也不会整层闪色，dipToColor 退化为「片段自身变色」；未覆盖像素的 RGB 无定义（覆盖率采样在 C = 0 处 RGB 为 0），直接插值会把闪色拉向黑；满幅时与单轨一致，但 PiP 与单轨「整帧闪色」语义冲突更大 | 否决 |
| 方案丙 | 照搬单轨：把未覆盖处当黑，输出 C = 255 | 上层黑底不透明，盖住下层，PiP 失效；G17 § 方案 B 同类问题 | 否决 |

### 2.5 与单轨参照的差异（如实记录，不预先宣称逐字节一致）

契约是**预览与真实 `encodeS1` 导出逐字节一致**。与单轨 dipToColor 参照比较时：

1. **满幅、无 transform/crop、两侧 opacity = 1、下层为黑**：上层结果应与单轨一致（允许 YUV420 往返带来的 ≤ 1 量级差，编码后如实记录上界）。
2. **左片段 opacity < 1**：单轨在 `0 < p < 0.5` 内把左片段线性值先乘 opacity（向黑衰减）再与闪色插值，`p == 0.5` 写纯闪色，与 opacity 无关；多轨叠层则在转场结果之后以左片段 `opacityQ16` 整层施加一次。因此上层左 opacity = 0.5 时，**中点闪色也会以 0.5 覆盖率叠在下层之上**，而下层非黑时单轨中点是纯闪色。这与 G17–G20「左 opacity 由叠层施加一次」的既有口径一致，本刀不另改。
3. **右片段 opacity < 1**：单轨把右片段线性值乘 `opacity_b`（向黑衰减）；上层把右片段覆盖率乘 `oR`（透出下层）。下层为黑时等价。`p → 1` 时上层覆盖率为 `C_R * oR`，再乘左 opacity，与 G18 / G19 入画侧口径一致；若 `oR != 1`，跨过窗口末端进入普通右片段（覆盖率 `C_R`、叠层 opacity 为右片段 opacity）时可能出现既有的不连续，如实记录。
4. **PiP（transform / crop 使部分像素 C < 255）**：单轨未覆盖处是黑并被闪向闪色；上层未覆盖处在 `p = 0` 透出下层，随后覆盖率升到 `u` 并显示闪色，中点整层闪色。相位 2 反向：中点整层闪色，随后未覆盖处逐渐透出下层，`p → 1` 时恢复入画 PiP 形状。
5. 部分覆盖的边缘像素（`0 < C < 255`）按预乘插值，覆盖率与颜色同步变化。

---

## 3. 方案选型（工程落点）

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| 方案 A | 改 native 覆盖率入口，让有 `second` 的 dipToColor 输出几何覆盖率 | 触及 C++ 与冻结的底层转场行为；native 仍需定义闪色对覆盖率的作用；回归面大 | 否决 |
| 方案 B | 把上层 dipToColor 当作不透明整帧交给叠层，或继续两侧同拒 | 前者在非中点帧以黑底盖住下层；后者保留缺口 | 否决 |
| 方案 C（采用） | 复用 G17 隔离采样，新增纯 Dart Web-safe `packages/studio_document/lib/s5_upper_dip_to_color_layer.dart`（`isDipToColorTransitionPoint`、`dipToColorSampleProgressAsDouble`、`composeDipToColorCoverageLayer`）；在 `s5_multitrack_admission.dart` 新增 `isDipToColorTransition = false` 放行参数与 `upperTrackDipToColorAdmitted`；在 `s1_native_cpu_frame_source.dart` 的 G20 上层 slide 分支之后接入上层 dipToColor 分支。零 `native/` 改动 | 预览与导出同一帧源；相位、权重、线性光与端点规则与单轨一致；PiP 覆盖率按 §2.3 连续过渡 | 采用 |

---

## 4. 编码阶段文件清单（TDD 先红后绿）

### 4.0 编码基线依赖

- **G21 依赖 G20 `396f596d`。** G21 会修改 G20 同样修改的 `s5_multitrack_admission.dart`（新增放行参数）、`studio_document.dart`（新增 export 行）与 `s1_native_cpu_frame_source.dart`（在 G20 上层 slide 分支之后接入），并需要改写 G20 SDK 测试 S7 中对上层 dipToColor 的拒绝断言。因此编码必须在 G20 经四家代码互审并由啾啾核验合入 `feat/studio-foundation-20261125` 之后，基于届时最新主线 rebase / 开工；不得在 `16379669` 上另写一套与 G20 冲突的准入改动。
- 开工时以届时最新主线为准，重新核对本文引用的行号。

### 4.1 文件

1. 新增 `packages/studio_document/lib/s5_upper_dip_to_color_layer.dart`：`isDipToColorTransitionPoint`、`dipToColorSampleProgressAsDouble`、`composeDipToColorCoverageLayer`。只用 `dart:typed_data` 与既有纯 Dart 模块（`dip_to_color_transition.dart` 的 `requireValidDipToColorRgb`、`s5_video_track_stack.dart` 的 `decodeBt709` / `encodeBt709`），零 `dart:io` / `dart:ffi` / `package:flutter/`。
2. `packages/studio_document/lib/studio_document.dart`：新增 1 行 `export 's5_upper_dip_to_color_layer.dart';`。合入时保留 dissolve / wipe / push / slide 及字幕等全部已有导出行。
3. `packages/studio_document/lib/s5_multitrack_admission.dart`：新增 `bool isDipToColorTransition = false` 放行参数（在函数体内 `if (isDipToColorTransition) return;`）与 `upperTrackDipToColorAdmitted`；默认参数行为不变。
4. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：准入调用新增 `isDipToColorTransition: isDipToColorTransitionPoint(point)`；在 G20 上层 slide 分支之后新增上层 dipToColor 分支（隔离采样、尺寸校验、画布适配与 G20 相同，调用 `composeDipToColorCoverageLayer`，以 `opacityQ16: point.opacityQ16` 加入 `layers` 后 `continue`）。
5. 新增文档层测试 `packages/studio_document/test/preview_export_consistency/g21_upper_track_dip_to_color_layer_20261218_test.dart`。
6. 新增 SDK 测试 `packages/studio_sdk/test/preview_export_consistency/g21_upper_track_dip_to_color_preview_export_20261218_test.dart`。
7. **必须改写的既有拒绝断言**（以 G20 `396f596d` 为准）：
   - `packages/studio_sdk/test/preview_export_consistency/g20_upper_track_slide_preview_export_20261218_test.dart:644` S7：循环 `['zoom', 'dipToColor']` 断言两者仍拒。dipToColor 改为准入并核对预览与导出一致；**zoom 仍拒**。
   - G12 上层转场用例（G20 后名为「upper-track zoom refused…」）、G17 S6、G18 S7、G19 S7 的仍拒示例均为 `zoom`（或不含 dipToColor），**预计无需修改**，编码时逐一复核。
   - 文档层 G12 / G18 D7 / G19 D7 / G20 D7 只在默认不传放行参数时断言拒绝，**无需修改**。

不改 `native/`、`packages/studio_editor_ui/`、音频、字幕、跨端、schema v9。

---

## 5. TDD 测试矩阵

### 5.1 文档层（纯 Dart）

| 编号 | 断言 |
| --- | --- |
| D1 | `isDipToColorTransitionPoint` 仅在有 secondary 且 `dipToColor != null` 时为 true；溶解 / wipe / push / slide 点为 false；`isCrossDissolvePoint` 对 dipToColor 点为 false |
| D2 | `dipToColorSampleProgressAsDouble` 与 `dipToColorPhaseWeights` 相位一致：`p = 0.25` 时 `u = 0.5`，`p = 0.75` 时 `u = 0.5` |
| D3 | `p = 0` 输出逐字节等于左层（含 PiP 覆盖率）；`p = 1` 且右 opacity = 1 时逐字节等于右层；`p = 1` 且右 opacity = 0.5 时右层覆盖率乘 0.5、RGB 不变 |
| D4 | `p = 0.5`：每个像素逐字节等于 `colorRgb` 且 C = 255，黑 / 白 / 自定义色（如 `[200, 30, 90]`）均成立，与两侧内容无关 |
| D5 | 满幅两侧、相位 1 `p = 0.25` 与相位 2 `p = 0.75`：逐通道等于 `E((1 - u) * D(X) + u * K)`，C = 255；相位 1 改右层输入结果不变，相位 2 改左层输入结果不变 |
| D6 | PiP：左层某像素 `C_L = 0`，`p = 0.25` 时该像素 `cOut = 0.5`（约 128）且 RGB 为闪色；`C_L = 255` 的像素按 D5 混合；部分覆盖 `C_L = 128` 按预乘公式核对 |
| D7 | `upperTrackDipToColorAdmitted` 对非最底轨 dipToColor 为 true、最底轨为 false；传入 `isDipToColorTransition: true` 不抛；默认参数的上层转场仍抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；G17–G20 准入不变 |
| D8 | 非法尺寸、缓冲长度不符、越界或非有限 progress、非法 `colorRgb`（长度不为 3、非 int、越界）fail-closed，错误码同 §2.3 |

### 5.2 SDK 端到端（Linux 本地，监视器预览帧 vs 真实 `encodeS1` 导出解码前节目帧）

| 编号 | 断言 |
| --- | --- |
| S1 | 上层 PiP dipToColor（黑与白各一），早 / 中 / 晚进度：预览与导出逐字节一致；中点整帧为闪色；`p = 0` 附近未覆盖处露出下层 |
| S2 | 上层满幅、opacity = 1、自定义闪色，早 / 中 / 晚：预览与导出逐字节一致；与同一 dipToColor 在单轨渲染的结果比较并如实记录颜色差上界 |
| S3 | 相位隔离：`p < 0.5` 改右片段素材结果不变；`p > 0.5` 改左片段素材结果不变；预览与导出一致 |
| S4 | 上层 PiP dipToColor + G15 非黑不透明背景：未覆盖处露出下层与背景，中点为闪色，预览与导出一致 |
| S5 | 上层左片段 opacity 0.5、右片段 opacity 0.5：预览与导出一致；与单轨参照的差异按 §2.5 第 2、3 条如实记录（含中点闪色被左 opacity 衰减） |
| S6 | 三轨叠放顺序保持；G17 上层溶解、G18 上层 wipe、G19 上层 push、G20 上层 slide 零回退 |
| S7 | 上层 zoom（及 iris / clock / lumaWipe 中可构造者）仍两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` |
| S8 | 最底轨 dipToColor + 上层 PiP 零回退；节目音频 PCM 不变 |

---

## 6. 全局红线

- 零 C++、零 UI、不改 schema v9、不改冻结测试、不改 `remainingAcceptance`。
- 纯 Dart 新增文件零 `dart:io` / `dart:ffi` / `package:flutter/`。
- 不把字幕烧进预览或 MP4。
- 不宣称预览与导出整体已一致，不宣称六端真机验收。
- 不合入 `main`，不 force-push。规划提交留在本地分支，待四家互审。

---

## 7. 自审清单

- [x] 已对照 `16379669` 实码核对 `dip_to_color_transition.dart` 的插件类型、版本、参数封闭集合（键名为 `colorRgb`，无 alpha、无 hold）、进度与相位权重，以及 native `render_dip_to_color_frame` 的端点、中点逐字节写色、线性 BT.709 混合。
- [x] 已核对覆盖率入口在有 `second` 时输出不透明帧，单片段覆盖率采样保留几何覆盖率。
- [x] 已写明编码依赖 G20 `396f596d`（四家代码互审中，未合入主线）。
- [x] 已比较方案甲 / 乙 / 丙，选定预乘线性插值 + 覆盖率向 1 插值，并如实写出左 / 右 opacity < 1 与 PiP 时和单轨的差异。
- [x] 已列出 G20 S7 中把上层 dipToColor 当作拒绝的测试，编码时必须改写；zoom 继续作为仍拒示例。
- [x] 本提交零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `g21-upper-track-dip-to-color-coverage-plan-20261218.md` | 全文新增（R1） | G20 上层 slide 代码 `396f596d` 已完成但在四家代码互审中、未合入；上层 dipToColor 仍两侧同拒 | 基于 `16379669` 起草上层 dipToColor 带覆盖率两段线性光闪色的纯文档规划：相位 1 / 2 在 BT.709 预乘线性光里把当前一侧与不透明闪色插值，覆盖率 `cOut = (1 - u) * aX + u`，`p = 0` 复制左层、`p = 0.5` 逐字节写闪色；采用方案 C（纯 Dart `s5_upper_dip_to_color_layer.dart` + 准入 + 帧源接入，零 native 改动）；写明编码依赖 G20；送四家互审 | 继续清零预览与导出一致性的剩余缺口 |
| 2026-12-18 | `g21-upper-track-dip-to-color-coverage-plan-20261218.md` | §2.3 第 5 条、编码落地（R2） | 编码基线 `16379669`，G20 未合入；§2.3 第 5 条把相位 2 的 `u = 2(p - 0.5)` 写成与第 6 条闪色权重同名的 `u`，易被读成相位 2 闪色权重递增 | 基于已合入 G20 与跨端 Batch 18 的最新主线 **`90e79d56`** 在 `/workspace/studio-pec-g21-code-20261218`（分支 `jiujiu/pec-g21-upper-track-dip-to-color-code-20261218`，`push=DISABLED`）按先红后绿 TDD 编码。**RED**：文档层测试因缺少 `isDipToColorTransitionPoint` / `dipToColorSampleProgressAsDouble` / `composeDipToColorCoverageLayer` / `upperTrackDipToColorAdmitted` / `isDipToColorTransition` 编译失败（25 处错误，+0 -1 加载失败）；SDK 层 S1–S8 **+0 -8**，均为 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。**GREEN**：新增 `s5_upper_dip_to_color_layer.dart`，`studio_document.dart` 新增 1 行导出，准入新增 `isDipToColorTransition = false` 与 `upperTrackDipToColorAdmitted`，帧源在 G20 上层 slide 分支之后接入上层 dipToColor 分支；G20 SDK S7 去掉 `dipToColor` 拒绝断言，仅保留 `zoom` 两侧同拒（G12/G17/G18/G19 无 dipToColor 拒绝断言）。首版实现把相位 2 的 `u` 取为 `2(p - 0.5)`，导致 SDK S2 第 18 帧与单轨相差 31；按 §1.2 相位权重与 native `render_dip_to_color_frame` 更正为 **`uColor = 2(1 - p)`**，并把 §2.3 第 5 条改写明确；新增文档层 D5b（`p = 0.625 / 0.875` 非对称相位 2，区分 `uColor` 与反向权重，`p → 1` 趋近右层）。S1 白色闪色早期帧 PiP 外角落按方案甲被白色以 `cOut = uColor = 0.2` 染色为 `[255, 115, 111]`，改为断言预览 == 导出、`p = 0`（第 10 帧）角落为底部纯红、第 11 帧角落等于以 `p = 0` 实测底部像素为底的方案甲解析值（黑 `[228, 18, 0]`、白 `[255, 115, 111]`，逐通道完全相等），中点整帧为闪色。**GREEN 结果**：文档层 G21 **9/9**（D1–D8 + D5b）；SDK 层 G21 **8/8**；S2 上层满幅与单轨 dipToColor 最大通道差：第 12 帧 3、第 15 帧 0、第 18 帧 3；S5 左/右 opacity 0.5 时与单轨差异（§2.5 第 2、3 条如实记录）最大通道差第 12 帧 80、第 15 帧 31、第 18 帧 102，预览与导出仍逐字节一致。回归：文档层 G21+G20+G19+G18+G17+G12 **48/48**，SDK 层 **49/49**；`rg` 纯 Dart 禁词 0 命中；`dart analyze` No issues found。零 `native/`、UI、音频、字幕、跨端、schema v9 改动。仅云端 Linux CPU 验证，预览与导出整体仍不一致，不宣称六端真机验收 | 继续清零预览与导出一致性的剩余缺口 |
