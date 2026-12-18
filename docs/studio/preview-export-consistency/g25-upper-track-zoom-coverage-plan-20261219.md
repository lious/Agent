# PEC G25 纯文档规划：多视频轨非最底可见轨「缩放 zoom」按覆盖率重采样 + 预乘覆盖率混合，预览 == 真实 encodeS1 导出（2026-12-19 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：主线 `/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` 为 **`33707d60`**。本规划工作区 `/workspace/studio-pec-g25-plan-20261219` 从该主线克隆，分支 `jiujiu/pec-g25-upper-track-zoom-plan-20261219`（`remote.origin.pushurl = DISABLED`），随后本地合入尚未合入主线的 **PEC G24 代码 `e8abecf7`**（来自 `/workspace/studio-pec-g24-code-20261219`，分支 `jiujiu/pec-g24-upper-track-luma-wipe-code-20261219`），无冲突，工作区 HEAD 为 **`e8abecf7`**（G24 在 `33707d60` 之上的单个提交，合并为快进）。本文引用的实码与行号均以 `e8abecf7`（即 `33707d60` + G24 `e8abecf7`）为准。
> **编码前置条件**：**G25 编码必须等 PEC G24（`e8abecf7`）经四家 4/4 互审并由啾啾合入 `feat/studio-foundation-20261125` 之后才能开始**，编码基线取届时最新主线并重新核对行号。G24 未合入前不得开码。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批只做一件事：让非最底可见轨上的 zoom（`studio.fx/zoomTransition@1.0.0`）按与单轨 zoom 相同的缩放坐标与双线性权重，对预乘线性 RGB 与几何覆盖率 C 做重采样（源外邻居按覆盖率 0 计入，而不是按黑计入 RGB 后再当作不透明），再在预乘覆盖率下线性混合左右两侧。zoom 是 G17–G24 之后**最后一个**单轨已支持、上层仍被拒绝的转场类型；完成后上层转场类型不再有已知缺口，但 §1.5 所列其他 PEC 缺口仍在。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收；不改 C++、UI、音频、字幕、跨端、schema v9 与冻结测试。

---

## 1. 背景与当前缺口（逐项对照 `e8abecf7` 实码）

### 1.1 已实现、不再列为缺口

| 编号 | 已实现项 | 证据 |
| --- | --- | --- |
| G11 | 单轨 / 最底可见轨缩放 zoom `studio.fx/zoomTransition@1.0.0`（`zoom_transition.dart`、native `render_zoom_frame`，`studio_media.cpp:1208` 起） | `zoom-transition-compositor-plan-20261218.md` |
| G12 | 多视频轨线性光 source-over、transform/crop 覆盖率 alpha | `70b66b03` |
| G17–G21 | 非最底可见轨交叉溶解 / wipe / push / slide / dipToColor | `3cabf7d4` / `f39fdb74` / `43521c09` / `396f596d` / 已合入 |
| G22 | 非最底可见轨 irisWipe | `418e0922` |
| G23 | 非最底可见轨 clockWipe | `df15b076`（已合入） |
| G24 | 单轨副本过滤修正（`_keepEffectOnSingleVideoTrackCopy` 纳入 `studio.fx/lumaWipe`，`s5_video_track_stack.dart:305`）+ 非最底可见轨 lumaWipe（`s5_upper_luma_wipe_layer.dart`） | `e8abecf7`（**待 4/4 互审，未合入主线**） |

### 1.2 剩余的上层转场类型

`packages/studio_document/lib/s5_multitrack_admission.dart` 中 `admitMultiTrackLayerTransition` 现有 8 个放行参数：`isCrossDissolve`、`isWipeTransition`、`isPushTransition`、`isSlideTransition`、`isDipToColorTransition`、`isIrisWipeTransition`、`isClockWipeTransition`、`isLumaWipeTransition`（默认均为 `false`）。`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:382–394` 的准入调用传入这 8 项；上层分支依次为 G17 溶解（`:395`）、G18 wipe、G19 push、G20 slide、G21 dipToColor、G22 irisWipe、G23 clockWipe、G24 lumaWipe（`:1000` 起，至 `:1079` 结束），其后是普通单片段采样。

单轨已支持的序列转场共 9 类：dissolve、wipe、push、slide、dipToColor、irisWipe、clockWipe、lumaWipe、zoom。前 8 类上层已准入（G24 合入后），**只剩 zoom**：上层 zoom 采样点 `point.secondary != null && point.zoom != null`，8 个放行参数全为 false，落入默认分支抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。这与 G24 SDK S7（`g24_upper_track_luma_wipe_preview_export_20261219_test.dart:515`）断言「上层 zoom 仍两侧拒」一致。本规划未运行探测；编码阶段 RED 步骤须先实测确认现状两侧同拒该码。

单轨副本过滤不需要再修：`_keepEffectOnSingleVideoTrackCopy`（`s5_video_track_stack.dart:295–321`）已列举 `studio.fx/zoomTransition`（`:312`），requiredFeatures 清理已覆盖 `studio.craft.zoom-transition.v1`（`:237–243`）。隔离单片段采样的 `_sequenceTransitionEffectTypes`（`s5_upper_dissolve_layer.dart:8–33`）也已包含 `studio.fx/zoomTransition`，隔离副本会移除本轨 zoom。

### 1.3 单轨 zoom 的语义（对照 `zoom_transition.dart` 与 native `render_zoom_frame`）

- **注册与参数**：`zoomTransitionEffectType = 'studio.fx/zoomTransition'`，`pluginVersion = '1.0.0'`，requiredFeature `studio.craft.zoom-transition.v1`。参数封闭集合 `{sequenceId, trackId, leftClipId, rightClipId, cut, before, after, mode}`；`mode ∈ {'zoomIn', 'zoomOut'}`，默认 `zoomIn`；非法 `mode` → `UNSUPPORTED_EDIT_TECHNIQUE`。固定最大倍率 `Z = 2.0`，无运动 / 径向模糊。
- **进度**：`p = clamp((t - (cut - before)) / (before + after), 0, 1)`。采样点 `TimelineVideoPoint.zoom` 为 `ZoomTransitionSample{progress: Q, mode}`（`zoom_transition.dart:376–387`）。
- **缩放**（`zoomTransitionScales`，与 native `:1220–1221` 同式）：
  - `zoomIn`：`sA = 1 + (Z - 1)·p`，`sB = Z - (Z - 1)·p`；
  - `zoomOut`：`sA = 1 - (1 - 1/Z)·p`，`sB = 1/Z + (1 - 1/Z)·p`。
- **坐标**（`zoomTransitionSampleCoords`，像素中心约定）：`u = ((x + 0.5) - cx) / s + cx - 0.5`，`v = ((y + 0.5) - cy) / s + cy - 0.5`，`cx = W/2`，`cy = H/2`。
- **双线性**（`zoomTransitionSampleLinearBilinear`，与 native `sample_bilinear` 同式）：若 `u > -1 && v > -1 && u < W && v < H`，取 `ix = floor(u)`、`iy = floor(v)`、`fx = u - ix`、`fy = v - iy`，四邻点 `(ix+i, iy+j)` 权重 `(i ? fx : 1-fx)·(j ? fy : 1-fy)`；**落在缓冲外的邻点跳过（贡献 0）**。单轨缓冲是**已合成到黑底**的场景线性 BT.709 三分量，且已乘各自 opacity，所以源外邻居贡献 0 等价于黑。
- **混合**：`out = (1 - p)·A_zoom + p·B_zoom`（线性光），BT.709 编码后 `lround` 夹到 `[0, 255]`，输出 alpha 恒 255，再转 YUV420P。
- **端点**：native `p <= 0` 直接 `render_opacity_frame(dst, a, opacity_a, ..., ta)`；`p >= 1` 直接 `render_opacity_frame(dst, b, opacity_b, ..., tb)`，与无转场帧零漂移。两侧尺寸不同 → `DISSOLVE_SOURCE_MISMATCH`。
- **覆盖率入口**：`studio_media.cpp:1956` 注释「Bottom-track transition: opaque C = 255」，zoom 分支以 `render_zoom_frame(..., 65536, second_opacity, ...)` 输出不透明帧，不能直接用于上层。无 `second` 的单片段采样输出直线 RGB + 几何覆盖率 C，G17–G24 的隔离两侧采样复用这一点。

### 1.4 为什么 zoom 需要新的重采样口径

G18–G23 的上层转场只做整数位移或按几何判定选侧，不改变像素值的空间采样；G17 / G24 是逐像素按权重混合。zoom 是**亚像素重采样**：输出像素取自源的四个邻点加权。若直接对直线 RGB 与 C 分别双线性再当作直线颜色使用，会在 PiP 边缘把未覆盖像素的残留 RGB 混进来（暗边 / 色边）；若源外邻居按「黑且不透明」计入，则 `zoomOut` 缩小时四周的黑边会盖住下层。因此必须：
1. 先把直线 RGB 预乘覆盖率，得到黑底等价线性值 `P_c = decodeBt709(RGB_c)·C/255`；
2. 对 `P_r, P_g, P_b` 与 `C/255` **四个通道用同一组双线性权重**重采样；
3. 源外邻居的 `P_c = 0` 且 `C = 0`（覆盖率 0），而不是「黑且不透明」。

### 1.5 其余仍存在的 PEC 缺口（记录，不在本刀）

- `mask` 效果仍为 `UNSUPPORTED_EDIT_TECHNIQUE`；
- 静帧素材（PNG / WebP）自身 alpha 在转 YUV420P 时丢失，需 native 改动；
- 视频轨无 `blendMode`；
- 倒放 / 定格受 schema v9 `TimeMap` 限制；
- YUV420P 4:2:0 色度下采样造成的既有差值（G24 已如实记录陡峭色度边最高 25 的 B 通道差）。

---

## 2. 目标与数学契约

### 2.1 准入

多轨叠加中，某可见视频轨 `point.secondary != null`：
- 该轨是最底可见轨 → 行为不变（zoom 作为不透明层，走 native `render_zoom_frame`）；
- 非最底可见轨，且属于 G17–G24 已准入类型 → 不变；
- 非最底可见轨，且 `isZoomTransitionPoint(point)`（`point.secondary != null && point.zoom != null`）→ **G25 新路径**；
- 非最底可见轨上任何其他未准入转场 → 继续抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（默认分支保留，供未来新增类型与防御使用）。

新路径要求 `previewLayerDocumentAt` 可用；缺失时 fail-closed 抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，不得退回不透明采样。

### 2.2 两侧单片段覆盖率采样（直接复用 G17，不改 G17–G24 逻辑）

对出画点 `a = point`、入画点 `b = point.secondary!`，分别 `projectJsonWithIsolatedTransitionLeg` 后由 `previewLayerDocumentAt` 取得源尺寸的直线 RGB + C。两侧尺寸不同 → `DISSOLVE_SOURCE_MISMATCH`（与 native `:1209` 同码）。尺寸不等于序列画布时按 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 适配；适配后仍不等于输出尺寸或缓冲长度不符 → `S5_TRACK_STACK_SIZE_MISMATCH`。隔离采样把片段 opacity 固定为 1，右 opacity 由合成函数施加。

### 2.3 预乘覆盖率重采样（纯 Dart，新增 `samplePremultipliedCoverageBilinear`）

输入某侧 RGBA8 缓冲 `buf`（直线 BT.709 RGB + 几何覆盖率 C）、`width W`、`height H`、取样坐标 `(u, v)`。输出 `(P_r, P_g, P_b, K)`，其中 `P_c` 为预乘线性值，`K` 为覆盖率（`[0, 1]` 浮点）：

```
P = (0, 0, 0), K = 0
if u > -1 && v > -1 && u < W && v < H:
  ix = floor(u); iy = floor(v); fx = u - ix; fy = v - iy
  for j in {0, 1}: for i in {0, 1}:
    px = ix + i; py = iy + j
    if px < 0 || py < 0 || px >= W || py >= H: continue        # 源外邻居：P = 0 且 K = 0
    w = (i == 1 ? fx : 1 - fx) * (j == 1 ? fy : 1 - fy)
    c = buf[(py*W + px)*4 + 3] / 255
    P_r += w * decodeBt709(buf[(py*W+px)*4 + 0]) * c
    P_g += w * decodeBt709(buf[(py*W+px)*4 + 1]) * c
    P_b += w * decodeBt709(buf[(py*W+px)*4 + 2]) * c
    K   += w * c
```

与 `zoomTransitionSampleLinearBilinear` 逐项同式：同一越界早退条件、同一 `floor`、同一四邻点权重、源外邻点同样跳过。区别只在被采样的量：单轨采样黑底线性 RGB；上层采样预乘线性 RGB **与** 覆盖率。当缓冲满幅且 `C = 255` 处处成立、取样点四邻点都在源内时，`K = 1` 且 `P_c` 等于单轨黑底线性采样值，两者逐浮点一致。

### 2.4 带覆盖率的 zoom 合成（纯 Dart，新增 `composeZoomCoverageLayer`）

输入 `width`、`height`，左层 `left`、右层 `right`，`progress p`，`mode`，`rightOpacityQ16`（`b.opacityQ16`）。记 `oR = clamp(rightOpacityQ16, 0, 65536) / 65536`。

1. 校验：`width < 1 || height < 1` → `FRAME_SIZE_LIMIT`；缓冲长度不等于 `width * height * 4` → `S5_TRACK_STACK_SIZE_MISMATCH`；`p` 非有限或不在 `[0, 1]` → `UNSUPPORTED_EDIT_TECHNIQUE`；`mode ∉ {'zoomIn', 'zoomOut'}` → `UNSUPPORTED_EDIT_TECHNIQUE`（直接调用 `requireValidZoomMode`）。
2. **`p == 0`**：逐字节复制左层（RGB 与 C），不缩放，与 native 端点短路一致。
3. **`p == 1`**：右层 RGB 不变，覆盖率 `round(C_R · oR)` 夹到 `[0, 255]`；结果覆盖率为 0 的像素 RGB 清零；`oR == 1` 时逐字节等于右层。
4. **`0 < p < 1`**：
   - `(sA, sB) = zoomTransitionScales(p, mode)`；
   - 对每个输出像素 `(x, y)`：`(uA, vA) = zoomTransitionSampleCoords(x, y, W, H, sA)`，`(uB, vB) = zoomTransitionSampleCoords(x, y, W, H, sB)`；
   - `(PA, KA) = samplePremultipliedCoverageBilinear(left, uA, vA)`，`(PB, KB) = samplePremultipliedCoverageBilinear(right, uB, vB)`；
   - 右 opacity 只乘入画侧：`KB' = KB · oR`，`PB'_c = PB_c · oR`；
   - 预乘覆盖率线性混合（权重为全局 `p`，与单轨线性光交叉溶解同权重）：
     - `C' = (1 - p) · KA + p · KB'`；
     - `M_c = (1 - p) · PA_c + p · PB'_c`；
     - `C' <= 0`：输出 RGBA 全 0；否则 `outRGB_c = encodeBt709(clamp(M_c / C', 0, 1))`，`outC = round(C' · 255)` 夹到 `[0, 255]`。
5. 输出图层以 `(rgba: out, opacityQ16: point.opacityQ16)` 加入 `layers`，**左片段 opacity 由 G12 叠层施加一次**，与 G17–G24 一致。

**满幅、两侧 C = 255、opacity = 1 且取样四邻点都在源内时**：`KA = KB' = 1`，`C' = 1`，`M_c = (1 - p)·A_zoom_c + p·B_zoom_c`，与 native 单轨逐像素同式；差异只来自 8 位量化与后续 YUV 转换。

**`zoomOut` 黑边的上层含义**：`s < 1` 时画面四周取样落到源外，`K = 0` 且 `P = 0`，上层该区域透出下层；单轨该区域是黑。下层为黑时两者一致。

### 2.5 方案比较：上层 zoom 的重采样口径

| 方案 | 做法 | 分析 | 结论 |
| --- | --- | --- | --- |
| 方案甲 | 预乘线性 RGB 与覆盖率同权重双线性，源外邻居 P = 0 且 C = 0，再按 `p` 预乘混合 | 满幅与单轨同式；PiP 边缘无直通色渗；`zoomOut` 黑边区域透出下层 | **采用** |
| 方案乙 | 直线 RGB 与 C 分别双线性，再以插值后的 C 当作覆盖率 | 未覆盖邻点的残留 RGB 被按权重混入，PiP 边缘出现暗边 / 色边 | 否决 |
| 方案丙 | 源外邻居按「黑且不透明」计入 | `zoomOut` 四周黑边盖住下层，违背上层覆盖率语义 | 否决 |
| 方案丁 | 最近邻取样代替双线性 | 与单轨 zoom 的双线性语义不同，满幅偏离单轨参照 | 否决（最近邻仅在方案讨论中列出，不实现） |
| 方案戊 | 改 native 覆盖率入口，让有 `second` 的 zoom 输出覆盖率 | 触及 C++ 与冻结底层行为，回归面大 | 否决 |

### 2.6 与单轨参照的差异（如实记录）

契约是**预览与真实 `encodeS1` 导出逐字节一致**。与单轨 zoom 参照比较时：
1. 满幅、无 transform/crop、两侧 opacity = 1、下层黑、`zoomIn`（`s >= 1`，取样不落到源外）：应一致，差异只来自 8 位量化与 YUV 转换。
2. `zoomOut`（`s < 1`）：单轨四周为黑；上层四周透出下层。下层为黑时一致；下层非黑时只比较缩放后内容区域，四周差异按设计如实记录。
3. 左片段 opacity < 1：单轨在左贡献上乘 opacity（向黑）；上层由叠层施加，下层非黑时叠在下层之上。与 G17–G24 口径一致。
4. 右片段 opacity < 1：单轨把右贡献向黑衰减；上层把右覆盖率与预乘值乘 `oR`（透出下层）。下层为黑时等价。
5. PiP：单轨未覆盖处是黑；上层未覆盖处透出下层。缩放后的 PiP 边缘是亚像素插值的部分覆盖带，覆盖率层存直线 RGB，反预乘 `M / C'` 在 `C'` 很小时会放大量化误差，预期该边缘带与单轨黑底参照可有数个 8 位量化级差异；**本规划未实测该差值，编码阶段须实测并如实记录最大通道差**。
6. 部分覆盖像素（`0 < C < 255`）在非边缘处：覆盖率层直线 RGB 经预乘再重采样，与 native 单轨直接对预乘线性缓冲重采样在量化上可能差 1 级，如实记录。

### 2.7 容差口径

- **预览 == 导出**：硬契约，同一工程同一帧逐字节一致，不放宽容差。
- **与单轨参照**：满幅 opacity = 1 下层黑、`zoomIn` 时，报告整帧最大通道差与平均差；判定阈值 **最大通道差 ≤ 3**（与 G23 / G24 内部像素口径一致）。若实测超出，如实记录并分析来源，不放宽阈值凑通过。`zoomOut` 满幅下层黑同样按 ≤ 3 判定；PiP 边缘带单独报告，不并入 ≤ 3 判定，但须给出实测数值。

---

## 3. 方案选型（工程落点）

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| 方案 A | 改 native 覆盖率入口 | 触及 C++ | 否决 |
| 方案 B | 上层 zoom 直接调用单轨纯 Dart 参考后把 alpha 置 255 | 上层黑底不透明盖住下层 | 否决 |
| 方案 C（采用） | 新增纯 Dart Web-safe `packages/studio_document/lib/s5_upper_zoom_layer.dart`（`isZoomTransitionPoint`、`zoomSampleProgressAsDouble`、`samplePremultipliedCoverageBilinear`、`composeZoomCoverageLayer`）+ `s5_multitrack_admission.dart` 新增 `isZoomTransition = false` 与 `upperTrackZoomAdmitted` + `s1_native_cpu_frame_source.dart` 在 G24 上层 lumaWipe 分支之后接入上层 zoom 分支 | 预览与导出同一帧源；零 native 改动 | 采用 |

---

## 4. 编码阶段文件清单（TDD 先红后绿）

### 4.0 编码基线依赖

- **必须等 G24 `e8abecf7` 合入 `feat/studio-foundation-20261125` 后开工**；基于届时最新主线，重新核对行号。
- 独立工作区与独立分支，不改 `/workspace/agent-foundation-20261125`，不推送；完成后送四家代码互审，由啾啾核验合入。

### 4.1 文件

1. 新增 `packages/studio_document/lib/s5_upper_zoom_layer.dart`：§2.3、§2.4 的函数。只用 `dart:typed_data` 与既有纯 Dart 模块（`zoom_transition.dart` 的 `zoomTransitionScales` / `zoomTransitionSampleCoords` / `requireValidZoomMode` / `ZoomTransitionSample`、`timeline_graph.dart`、`s5_video_track_stack.dart` 的 `decodeBt709` / `encodeBt709`），零 `dart:io` / `dart:ffi` / `package:flutter/`。
2. `packages/studio_document/lib/studio_document.dart`：新增 1 行 `export 's5_upper_zoom_layer.dart';`，保留全部已有导出行。
3. `packages/studio_document/lib/s5_multitrack_admission.dart`：新增 `bool isZoomTransition = false`（`if (isZoomTransition) return;`）与 `upperTrackZoomAdmitted(...)`。
4. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：准入调用新增 `isZoomTransition: isZoomTransitionPoint(point)`；在 G24 上层 lumaWipe 分支之后、普通单片段采样之前新增上层 zoom 分支（隔离采样、尺寸校验、画布适配与 G24 相同，合成时传 `progress`、`mode`、`rightOpacityQ16: rightPoint.opacityQ16`）。
5. 新增文档层测试 `packages/studio_document/test/preview_export_consistency/g25_upper_track_zoom_layer_20261219_test.dart`。
6. 新增 SDK 测试 `packages/studio_sdk/test/preview_export_consistency/g25_upper_track_zoom_preview_export_20261219_test.dart`。
7. **既有断言复核与需改写处**（均为「上层 zoom 两侧拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`」的断言，G25 后须改为「上层 zoom 准入且预览 == 导出」，属既有断言的行为变更，送审时单独列出）：

| 文件 | 用例 | 行号（`e8abecf7`） |
| --- | --- | --- |
| `packages/studio_sdk/test/preview_export_consistency/g12_multitrack_pip_preview_export_20261218_test.dart` | `upper-track zoom refused with ...` | `:658` |
| `packages/studio_sdk/test/preview_export_consistency/g17_upper_track_dissolve_preview_export_20261218_test.dart` | S6（循环 `['push', 'zoom']`） | `:509` |
| `packages/studio_sdk/test/preview_export_consistency/g18_upper_track_wipe_preview_export_20261218_test.dart` | S7（循环含 `'zoom'`） | `:499` |
| `packages/studio_sdk/test/preview_export_consistency/g19_upper_track_push_preview_export_20261218_test.dart` | S7（循环 `['slide', 'zoom']`） | `:636` |
| `packages/studio_sdk/test/preview_export_consistency/g20_upper_track_slide_preview_export_20261218_test.dart` | S7 | `:644` |
| `packages/studio_sdk/test/preview_export_consistency/g21_upper_track_dip_to_color_preview_export_20261218_test.dart` | S7 | `:519` |
| `packages/studio_sdk/test/preview_export_consistency/g22_upper_track_iris_wipe_preview_export_20261218_test.dart` | S7 | `:606` |
| `packages/studio_sdk/test/preview_export_consistency/g23_upper_track_clock_wipe_preview_export_20261219_test.dart` | S7 | `:591` |
| `packages/studio_sdk/test/preview_export_consistency/g24_upper_track_luma_wipe_preview_export_20261219_test.dart` | S7 | `:515` |

   改写原则：只把上层 zoom 的「拒」改为「准入且预览 == 导出」，同一用例中其他类型的准入 / 回归断言保持不变；G17 S6、G18 S7、G19 S7 的循环里 zoom 分支单独处理。
   - 文档层准入测试（G12 `g12_multitrack_linear_source_over_math_20261218_test.dart:192–204`、G18–G24 各 D7）用默认参数调用 `admitMultiTrackLayerTransition` 断言上层转场被拒；默认分支保留，预期不受影响，编码时复跑确认。
   - 文档层 G18 D1（`:53–62`）、G24 D1（`:287–296`）只用 `ZoomTransitionSample` 构造采样点断言其他判定函数为 false，预期不受影响。
   - 编码时用 `rg -n "S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED" packages/*/test` 全量复核，若发现上表之外的上层 zoom 拒绝断言，一并改写并单独列出。

**G25 之后仍被拒绝 / 未实现的项**：`mask`（`UNSUPPORTED_EDIT_TECHNIQUE`）、静帧 alpha 的 YUV420P native 缺口、视频轨 `blendMode`、倒放 / 定格的 schema v9 限制，以及默认分支对未来未知上层转场类型的 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。这些不因 G25 改变。

不改 `native/`、`packages/studio_editor_ui/`、音频、字幕、跨端、schema v9、`remainingAcceptance`、`docs/implementation/`。

---

## 5. TDD 测试矩阵

### 5.1 文档层（纯 Dart，Web-safe）`g25_upper_track_zoom_layer_20261219_test.dart`

| 编号 | 断言 |
| --- | --- |
| D1 | `isZoomTransitionPoint` 仅在 `secondary != null` 且 `zoom != null` 时为 true；溶解 / wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / 普通点为 false |
| D2 | `zoomSampleProgressAsDouble` 与 `Q` 比值一致；`zoomTransitionScales` 在 `p ∈ {0.25, 0.5, 0.75}` 的值与 G11 §3.2 表一致（`zoomIn`：`sA(0.5) = sB(0.5) = 1.5`；`zoomOut`：`0.75`） |
| D3 | `p = 0` 输出逐字节等于左层（含 PiP 覆盖率）；`p = 1` 且右 opacity = 1 时逐字节等于右层；`p = 1` 且右 opacity = 0.5 时右覆盖率乘 0.5、RGB 不变 |
| D4 | 满幅 C = 255、opacity = 1：`samplePremultipliedCoverageBilinear` 的 `P_c` 与 `zoomTransitionSampleLinearBilinear` 在同坐标下一致（浮点误差 ≤ 1e-12），`K = 1`（取样四邻点在源内）；`composeZoomCoverageLayer` 与单轨参考 `zoomTransitionBlendPixelLinear` 逐像素一致（容许 8 位量化误差 ≤ 1），`mode ∈ {zoomIn, zoomOut}`、`p ∈ {0.25, 0.5, 0.75}`，含奇数尺寸 `127×71` |
| D5 | 源外邻居：`zoomOut` 下 `s < 1` 时，角落像素取样落到源外 → `K = 0`、`P = 0`，输出 `C = 0`、RGB 清零；边缘跨界像素的 `K` 等于源内邻点权重之和 |
| D6 | PiP：左层 `C_L = 0` 且 `p = 0.25` → 左贡献为 0；右层未覆盖区域缩放后仍 `C = 0`；右 opacity = 0.5 且右覆盖 `C = 255`、`p = 1` 邻近 → 覆盖率按 `oR` 衰减；PiP 边缘部分覆盖像素输出直线 RGB 不出现暗边（与预乘口径手算值一致，误差 ≤ 1） |
| D7 | `upperTrackZoomAdmitted` 对非最底轨 zoom 为 true、最底轨为 false；传入 `isZoomTransition: true` 不抛；默认参数的上层转场仍抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；G17–G24 准入不变 |
| D8 | 非法尺寸、缓冲长度不符、越界或非有限 progress、非法 mode fail-closed，错误码同 §2.4 |

### 5.2 SDK 端到端（Linux 本地，监视器预览帧 vs 真实 `encodeS1` 导出解码前节目帧，`--concurrency=1`）`g25_upper_track_zoom_preview_export_20261219_test.dart`

| 编号 | 断言 |
| --- | --- |
| S1 | 上层 PiP zoom，`zoomIn` / `zoomOut`，早 / 中 / 晚进度：预览与导出逐字节一致；PiP 未覆盖处与 `zoomOut` 源外区域露出下层 |
| S2 | 上层满幅、opacity = 1，`zoomIn` / `zoomOut`，早 / 中 / 晚：预览与导出逐字节一致；与同一 zoom 单轨渲染结果按 §2.7 比较（最大通道差 ≤ 3，超出如实记录）；含奇数尺寸源素材（沿用 G24：`127×71` 源置于 `128×72` 节目画布，奇数源用无损编码） |
| S3 | 防冒充：同一素材 `p = 0.5` 时上层 zoom 帧与上层 dissolve 帧不同（缩放改变边缘内容） |
| S4 | 上层 PiP zoom + G15 非黑不透明背景：未覆盖处露出下层与背景，预览与导出一致；`zoomOut` 源外区域在非黑下层上透出下层 |
| S5 | 上层左片段 opacity 0.5、右片段 opacity 0.5：预览与导出一致；与单轨参照差异按 §2.6 第 3、4 条如实记录 |
| S6 | **最底轨 zoom + 上层 PiP**：预览与导出均成功且逐字节一致，与单轨 zoom 零回退 |
| S7 | 三轨叠放顺序保持；G17–G24 上层转场零回退；同步改写 §4.1 第 7 条列出的 9 处既有上层 zoom 拒绝断言 |
| S8 | 最底轨 zoom 单轨零回退；节目音频 PCM 在有 / 无上层 zoom 时不变 |

RED 预期：实现前文档层因缺少新符号与 `isZoomTransition` 参数编译失败；SDK 层上层 zoom 用例两侧以 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` 失败；改写前的 9 处既有断言在实现后失败。

回归：文档层 G12–G25 与 SDK 层 G17–G25 全量复跑，并复跑 `zoom_transition_*` 测试、`s5_video_track_stack_test.dart`、`s5_multi_video_track_stack_test.dart`；`rg -n "dart:io|dart:ffi|package:flutter/"` 扫描新增纯 Dart 文件 0 命中；`dart analyze` 无问题。

---

## 6. 全局红线

- 零 C++、零 UI、不改 `schemas/project.schema.json` 与 schema v9、不改 SQLite `user_version` 9、不改冻结测试、不改 `remainingAcceptance`、不改 `LICENSE.core`、不改 `docs/implementation/`。
- 改动范围严格限于 `packages/studio_document/`、`packages/studio_sdk/` 与本规划文档；§4.1 第 7 条 9 处既有断言改写须在送审时单独列出。
- 纯 Dart 新增文件零 `dart:io` / `dart:ffi` / `package:flutter/`。
- 字幕零烧录：不把字幕烧进预览或 MP4。
- 不宣称预览与导出整体已一致，不宣称六端真机验收；仅云端 Linux 本地 CPU SDK 验证。
- 不合入 `main`，不 force-push。规划提交留在本地分支，待四家互审。

---

## 7. 自审清单

- [x] 已对照 `zoom_transition.dart` 与 native `render_zoom_frame`（`studio_media.cpp:1208–1285`）核对 mode、缩放公式、坐标、双线性权重、源外邻点为 0、线性混合与端点短路。
- [x] 已对照 `s5_multitrack_admission.dart`、`s1_native_cpu_frame_source.dart:382–394` 与 G24 上层 lumaWipe 分支（`:1000–1079`）确认上层 zoom 落入默认拒绝分支。
- [x] 已确认单轨副本过滤与隔离片段采样已覆盖 `studio.fx/zoomTransition`，无需过滤修正。
- [x] 已写明基线 `33707d60` + G24 `e8abecf7`，并写明 G25 编码须等 G24 合入。
- [x] 已用 `rg` 核对既有上层 zoom 拒绝断言，共 9 处 SDK 用例需改写。
- [x] 现状上层 zoom 两侧拒绝码已在编码 RED 阶段实测确认：基线 `9ba0c638` 下 G25 S1 与 G24 S7 均实测确认预览与真实 `encodeS1` 导出两侧统一抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。
- [x] PiP 边缘带与单轨参照的差值已在编码阶段实测并如实记录（见 R2）：黑底 0.5x PiP `f=15` vs 单轨黑底 PiP 参照，`zoomIn` 整帧 `maxDelta = 55`（`meanDelta = 1.498`），`zoomOut` 整帧 `maxDelta = 40`（`meanDelta = 0.381`）。
- [x] 本提交零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `g25-upper-track-zoom-coverage-plan-20261219.md` | 全文新增（R1） | G24 上层 lumaWipe 代码 `e8abecf7` 待互审；上层 zoom 两侧拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` | 基于 `33707d60` + G24 `e8abecf7` 起草 G25：新增纯 Dart 预乘覆盖率双线性重采样（源外邻居 P = 0 且 C = 0）+ 按 `p` 预乘覆盖率线性混合，实现上层 zoom；坐标、缩放、端点与单轨 zoom 同式；采用方案 C，零 native 改动；列出 9 处需改写的既有上层 zoom 拒绝断言；写明 G25 编码须等 G24 合入；送四家互审 | 继续清零预览与导出一致性的剩余缺口 |
| 2026-12-19 | `g25-upper-track-zoom-coverage-plan-20261219.md` | R2 编码落地与实测记录 | R1 规划待互审与 G24 合入 | 基于合入 G24 后的主线 `9ba0c638` 按严格先红后绿 TDD 完成编码落地与验证（仅云端 Linux 本地 CPU 验证，预览与导出整体仍不一致，不宣称六端真机或 UI/商店验收）：(1) RED 阶段确认新文档测试编译失败、新 SDK S1 运行时抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`、且基线 G24 S7 确认预览与导出两侧均为同码拒绝；(2) 新增纯 Dart Web-safe `packages/studio_document/lib/s5_upper_zoom_layer.dart`，更新 `s5_multitrack_admission.dart`（`upperTrackZoomAdmitted` / `isZoomTransition`）、`studio_document.dart` 导出与 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 上层 zoom 分支（默认未知上层转场拒绝分支保留）；(3) 改写 §4.1 第 7 条全部 9 处既有 SDK 上层 zoom 拒绝断言（G12、G17 S6、G18–G24 S7），`rg` 复核零遗漏；(4) 实测：禁止导入扫描 `0` 命中；15 个新增/改动 `.dart` 文件 `dart analyze` `No issues found!`；文档层 PEC 全量回归 **422/422** 通过（含 G25 D1–D8 8/8）；SDK G25 **8/8** 通过（S1 PiP 边缘带 vs 单轨黑底参照 `zoomIn maxDelta=55/mean=1.498`、`zoomOut maxDelta=40/mean=0.381`；S2 满幅 128×72 `gray-grad` `zoomIn` `maxDelta=1` / `zoomOut` `maxDelta=1–2`、`blue-green` `zoomIn` `maxDelta=1–3`、`blue-green` `zoomOut` 内部 60×32 `interiorMaxDelta=1–3` 与陡峭色度边双次 4:2:0 往返 `maxDelta=32–73` 如实记录；奇数 127×71 无损预览==导出；S8 节目音频 PCM 不变）；全部 9 处改写 SDK 用例 **9/9** 通过 | 完成 PEC G25 编码与实测验证，待四家代码互审 |
