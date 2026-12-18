# 多视频轨叠加（PiP 与 Alpha-Over）预览↔导出一致性规划（PEC G12，2026-12-18 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans`）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（字幕导出、音频、美术设计、跨端）审核；四家同意之前不编码。
> 基线：`origin/feat/studio-foundation-20261125` = `3e5bcd2f`（已含 G1–G10，含 G10 `clockWipe` `6fab3e59`；**不含** G11 `zoomTransition`。写本文期间，本地 `feat/studio-foundation-20261125` 已合入 G11 等为 `0d5db6f8`，但 `origin/feat/studio-foundation-20261125` 仍为 `3e5bcd2f`；`0d5db6f8` 未改多轨叠放数学与 `s1_native_cpu_frame_source.dart`，只在 `s5_video_track_stack.dart` 增加 zoom 的单轨副本保留，本文结论不受影响）。
> 工作区：`/workspace/studio-pec-g12-plan-20261218`，分支 `jiujiu/pec-g12-plan-20261218`，`remote.origin.pushurl = DISABLED`。不推送，不合入 `main`，不触碰共享检出 `/workspace/agent-foundation-20261125` 或任何其他工作区。
> **全局红线**：不改 `schemas/project.schema.json`、SQLite `user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试、`packages/studio_editor_ui/`（**本刀零 UI**）、`native/studio_media/src/pulse_playback.inc`、字幕导出/样式、`studio_peer_*`；`packages/studio_document/lib/` 零新增 `dart:io` / `dart:ffi`；不接付费 API；不下载大模型权重。
> **口径诚实**：**预览与导出仍然不一致。** 本文通过及后续 Linux 实测全绿也不等于预览与导出整体一致，也不等于六端真机或商店发行已验收。Web 按用户 t581u 降低优先级，**不作为本批阻塞项**。

---

## 1. 目标与范围

### 1.1 目标

让时间线上**两条及以上视频轨**叠加（含上层缩小/位移形成的画中画 PiP）时，监视器预览与 `encodeS1ProgramFrameSequence` 导出在同一交付帧上逐像素一致，并且叠加结果符合设计 `design.md` §4.7 已审核的规则：按 `Track.order` 升序、**source-over（预乘 alpha）**、clip opacity 只施加一次；同时与 native 单片段路径「linear Rec.709」的工作色彩一致（序列 `workingColor = 'linear-rec709'`）。

### 1.2 Slice 1 范围（本刀只做这些）

- 2 轨及 N 轨、确定性 CPU、**线性光** Porter-Duff `source-over` 叠加，带 clip `opacity`（含 opacity 关键帧采样值 `opacityQ16`）与 clip `transform2d` / `crop` 的**几何覆盖率 alpha**。
- 覆盖两条共用出口：`S1NativeCpuFrameSource._composeStackedVideoTracks`（产品监视器 `ProgramCompositorMonitor`、Foundation `previewTimelineAt` / 音频时钟帧、`encodeS1` 导出都经它）。
- 保持 `user_version=9`，零 schema 改动，零 UI。
- Linux 本地 TDD 测试（纯 Dart 数学、native 层输出与叠加、预览↔导出像素一致、负例/防冒充、既有 S5 多轨回归）。

### 1.3 非目标

- 不做多轨 `blendMode`（multiply / screen 等）。时间线 `Track` schema 没有 `blendMode` 字段（`blendMode` 只属于图像文档 `Layer`），本刀不新增字段。
- 不做 PNG / WebP 等静帧素材自身的 alpha 通道（见 §2.3 第 6 条，现状是解码即丢弃）。
- 不支持「非最底可见轨上的转场参与叠加」：这类情况预览与导出**两侧同拒**（§3.6）。
- 不做非黑 `backgroundRGBA`，不改尺寸 remap 的取样方式（仍为最近邻），不改单视频轨路径的任何像素。
- 不改视频/字幕轨 mute/solo 语义（`visibleVideoTrackIds` 原样复用）。
- `TimelineVideoGraph` / `admitS5ProgramScope` 的单轨拒绝 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED` 保留不动（adopt 等调用方仍依赖）。

### 1.4 验证边界

编码与测试只在云端 Linux 执行并报告（`dart analyze` + `dart test` / `flutter test --no-pub` + 重编 Linux `libstudio_media.so`）。**不宣称** Windows / macOS / iOS / Android / Web 通过。

---

## 2. 基线 `3e5bcd2f` 只读代码盘点

### 2.1 已经实现、不要再当待做缺口

| 项 | 证据（`3e5bcd2f`） |
| --- | --- |
| 多视频轨可写入工程 | `packages/studio_document/lib/local_admission.dart:185–192`：多视频轨与多音频轨已准入；只有多字幕轨或首轨非 video 才 `FEATURE_NOT_IMPLEMENTED` |
| 叠放顺序 | `packages/studio_document/lib/s5_video_track_stack.dart` `videoTracksSortedByOrder`：`kind=='video'` 按 `order` 升序（小在下）；`validator.dart:196` 保证同一序列 `order` 唯一（`DUPLICATE_ORDER`） |
| 产品监视器 / 导出多轨叠放 | `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:127–134` 多轨走 `_composeStackedVideoTracks`（192–290 行）；预览与导出共用同一 `S1NativeCpuFrameSource` |
| Foundation 静止预览与音频时钟多轨 | `packages/studio_sdk/lib/studio_sdk.dart:706–724`、`1472–1493` 多轨走 `_composeS1StackedProgramFrame`（1182 行起） |
| 导出多轨路由 | `studio_sdk.dart:3316` `multiVideoTracks`；`3351` 多轨不构造 `TimelineVideoGraph`；`3541` 多轨不建 native encoder segment；多轨一律 encodeS1 |
| 上层空隙不盖下层 | `_composeStackedVideoTracks` 中 `if (point.isGap) continue;` |
| 不同尺寸源的透明补边 | 同函数 `fitProgramRgbaIntoOutput(..., padAlpha: 0)`（`packages/studio_interchange/lib/src/render/export_post_compose.dart:97–106`） |
| opacity 只施加一次 | `projectJsonWithFullOpacityForTrackStack` 把该 clip opacity 改为 1 再采样，随后 `sourceOverVideoTrackRgba(..., opacityQ16: point.opacityQ16)` 施加一次 |
| 可见性 | `visibleVideoTrackIds`（`visual_track_visibility.dart`）先过滤 muted/solo，再叠放 |
| 既有专测 | `packages/studio_sdk/test/preview_export_consistency/{s5_multi_video_track_stack_test,s5_export_multi_track_test,s5_letterbox_stack_does_not_cover_lower_test,s5_letterbox_native_image_stack_test,s5_multi_video_different_size_stack_test,foundation_multi_video_track_preview_test,foundation_multi_track_delivery_floor_test}.dart` |

结论：**「多轨叠加完全没有」已经不成立**（`inventory.md` §3.7 是早期盘点，已被后续 S5 实现取代）。G12 只处理下面仍然存在的真实差异。

### 2.2 单视频轨假设仍在的位置（保留，不在本刀放开）

| 位置 | 行为 |
| --- | --- |
| `packages/studio_document/lib/s5_program_scope.dart:14–16` `admitS5ProgramScope` | `videoTrackCount > 1` 抛 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED` |
| `packages/studio_document/lib/timeline_graph.dart:96–107` `TimelineVideoGraph` 构造 | 先调 `admitS5ProgramScope`，再用 `tracks.single` |
| `native/studio_media/src/studio_media.cpp:1545` | 单个素材含多条视频流时 `MULTI_VIDEO_STREAM_PREVIEW_UNSUPPORTED`（素材流问题，不是时间线多轨；不改） |

多轨叠放的做法是：对每条可见视频轨用 `projectJsonWithSingleVideoTrack` 生成单轨副本，再各自构造单轨 `TimelineVideoGraph` 采样。

### 2.3 仍然存在的真实缺口（G12 要解决的）

1. **叠加在编码值空间进行，不是线性光。** `sourceOverVideoTrackRgba`（`s5_video_track_stack.dart:11–47`）直接对 8-bit 编码 RGB 做 `sr*a + dr*(1-a)` 整数混合。native 单片段 opacity 与全部转场则在 linear Rec.709 中计算（`studio_media.cpp:451–452` 注释「linear Rec.709 premultiplied opacity over black」；`513–519` 的解码/编码传递函数）。同一 opacity=0.5 的白色叠黑底：编码空间得 128，线性光再编码约 188。多轨半透明叠加与单轨 opacity 语义不一致，也不符合 `workingColor = 'linear-rec709'`。
2. **层 alpha 在采样后丢失。** 每层经 `sm_preview` → `preview()` → `render_opacity_frame` 输出 YUV420，再由 `preview_pixels` 转 RGBA，alpha 恒为 255。`render_opacity_frame` 内部明明算出了 transform/crop 的覆盖率（`studio_media.cpp:523` 起「out-of-source neighbours have transparent coverage0」，并按预乘线性色合成到黑底），但覆盖率没有输出，非覆盖区被写成不透明黑（`rgba[at+3]=255`）。
3. **PiP 黑边盖住下层。** 因第 2 条，上层 clip 的 `transform2d` 缩小（`sx, sy < 1`）、位移或旋转后，画面外区域是不透明黑；上层 `crop` 裁掉的区域同理。叠放时这些黑边覆盖下层，画中画无法露出下层画面。只有「尺寸不同源的等比 letterbox 补边」因 `padAlpha: 0` 是透明的。
4. **上层轨转场的黑底同样盖住下层。** 转场节点（`render_dissolve_frame` 等）输出的也是合成到黑底的不透明帧；转场位移露出的黑边在上层轨会盖住下层。
5. **既有 50% opacity 专测以编码空间混合为参考。** `s5_multi_video_track_stack_test.dart` 「upper 50% opacity applies once」用 `sourceOverVideoTrackRgba` 生成参考并允许 Δ≤8。改为线性光后该参考必须同步改为线性光参考，否则测试会把正确结果判错；这不是放宽断言，而是参考口径随设计改变，须在送审代码时明确写出。
6. **静帧素材自身 alpha 不解出。** `ensure_yuv420p_bt709_limited`（`studio_media.cpp:1317` 起）把 PNG 等静帧转成 YUV420P，alpha 被丢弃。本刀**不**解决，列为后续切片，文档与测试不得声称支持素材 alpha。

---

## 3. 数学契约

### 3.1 叠放顺序

- 只使用工程 `Track.order`（schema 已有，序列内唯一）。可见视频轨（`visibleVideoTrackIds` 过滤后）按 `order` **升序**：最小 order 先画（最底），最大 order 后画（最顶）。不发明 zIndex。
- 可见视频轨为 0 条：维持现状输出不透明黑。可见视频轨为 1 条且工程视频轨总数为 1：走现有单轨路径，**像素不变**。工程视频轨总数 > 1 但只有 1 条可见：走叠放路径，单层叠到不透明黑底（结果须与该轨单独渲染一致，见 §5.3）。

### 3.2 层的定义（straight，未预乘）

每条可见轨在交付帧 `k` 产生一层 `L = (R, G, B, C)`，尺寸等于序列画布 `W×H`：

- `R, G, B`：8-bit 编码 BT.709（straight，未乘覆盖率）。
- `C`：8-bit 几何覆盖率 alpha，`C = round(coverage × 255)`，`coverage ∈ [0,1]` 为 `render_opacity_frame` 已计算的 transform/crop 双线性覆盖率。恒等 transform 且无 crop 时 `C = 255`。
- 层内**不含** clip opacity。opacity 只在叠加时施加一次（沿用现状「opacity once」）。
- 该轨在 `k` 为空隙：该层不参与叠加（等价于整层 `C = 0`）。
- 源尺寸 ≠ 画布：等比适配并居中，补边区 `C = 0`，内容区保留自身 `C`（沿用 `padAlpha: 0` 语义）。
- 该轨在 `k` 处于转场窗口：若该轨是**最底可见视频轨**，层为转场结果，`C = 255`（其黑底即节目黑底）；否则两侧同拒（§3.6）。

### 3.3 传递函数（与 native 完全相同的常量）

- 解码 `D(e)`，`e = v / 255`：`e < 0.081 ? e / 4.5 : pow((e + 0.099) / 1.099, 1 / 0.45)`。
- 编码 `E(l)`：`l < 0.018 ? 4.5 l : 1.099 · pow(l, 0.45) − 0.099`，再 `clamp(round(E·255), 0, 255)`。
- 常量逐字取自 `studio_media.cpp:515–518`，Dart 参考实现使用同一常量，不改用 sRGB 标准分段函数。

### 3.4 线性光预乘 source-over

累加器 `A` 为线性光、straight、不透明，初始为线性黑 `(0, 0, 0)`。自底向顶对每层：

```
a      = (C / 255) × (opacityQ16 / 65536)          // 有效覆盖，0..1
for c in {R, G, B}:
    A_c = D(L_c) × a + A_c × (1 − a)
```

- 这就是 Porter-Duff `source-over` 在背景不透明时的形式 `out = fg·a + bg·(1 − a)`，在**线性光**中计算。
- 因为背景始终不透明，输出 alpha 恒为 1，无需单独维护累加器 alpha；预乘与 straight 在此等价，但层输入按 straight 存储，叠加时乘以 `a`，不得把已预乘的颜色再乘一次 `a`。
- `a <= 0`：跳过该像素（结果不变）。
- 全部层叠加完：`out_c = E(A_c)`，`out_a = 255`。
- 之后次序不变：叠加结果 → File LUT → S4 字幕 → 最终 YUV420 BT.709 limited。

### 3.5 与 transform / 尺寸适配的交互

- `transform2d` 与 `crop` 仍由 native `render_opacity_frame` 在层内求值，G12 只把其覆盖率作为 `C` 输出；不改变几何、取样或颜色计算。
- PiP：上层 `sx = sy = 0.5` 时，缩小画面之外 `C = 0`，露出下层；边缘双线性部分覆盖 `0 < C < 255` 按 §3.4 混合。
- 尺寸适配继续使用 `fitProgramRgbaIntoOutput` 最近邻，alpha 通道随像素一起搬运；补边 `C = 0`。
- 单轨路径（工程只有 1 条视频轨）不输出层，像素与 `3e5bcd2f` 完全相同。

### 3.6 拒绝规则（预览与导出 `BOTH_REFUSE`）

| 情况 | 规则 |
| --- | --- |
| 多轨 `blendMode` | schema 不允许该字段，工程无法携带；不新增拒绝码。图像 `Layer.blendMode` 不得当作视频轨规则 |
| 非最底可见视频轨在交付帧处于任一转场窗口（`dissolve` / `lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `clockWipe`；若 G11 已合入，还包括 `zoomTransition`） | 预览与导出同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（新码）。判定依据：该轨单轨副本 `TimelineVideoGraph.sampleFrame(time).secondary != null` |
| 最底可见视频轨的转场 | 允许，按 §3.2 作为不透明层 |
| 变速 | 不新增拒绝：恒定 linear 与 piecewise 已由 `RetimeMap.fromClipTimeMap` 在每轨采样时处理（`s1_native_cpu_frame_source.dart:85–91`）；未知 kind / 倒放 / 定格维持既有 `FEATURE_NOT_IMPLEMENTED` / `RETIME_*`。任务描述中的「non-1.0 speed 拒绝」与现状冲突，若照做会回退已合入能力，故不采纳 |
| native 能力缺失（`videoTrackLayerCoverageV1` 或 `videoTrackStackLinearSourceOverV1` 不为 true） | 多轨叠放抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`（新码），不退回编码空间旧叠放，避免同一工程在不同 native 版本下画面不同 |
| 层尺寸与累加器不一致 | 维持 `S5_TRACK_STACK_SIZE_MISMATCH` |
| `TimelineVideoGraph` 直接构造多轨工程 | 维持 `S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED` |

---

## 4. 架构与文件级改动计划（编码阶段，四家齐票后实施）

### 4.1 数据流

```
可见视频轨（order 升序）
  → 单轨副本 projectJsonWithSingleVideoTrack
  → TimelineVideoGraph.sampleFrame(time)（空隙跳过；secondary != null 且非最底 → 拒绝）
  → 采样时 opacity 置满（projectJsonWithFullOpacityForTrackStack）
  → 新增 native 层输出：straight 编码 RGB + 覆盖率 C
  → fitProgramRgbaIntoOutput(padAlpha: 0) 到画布
  → 新增 native 线性光多层 source-over（带每层 opacityQ16）
  → 不透明节目 RGBA → File LUT → S4 字幕 → YUV420
```

预览与导出都只经 `S1NativeCpuFrameSource`，因此两条出口天然共用同一实现。

### 4.2 拟新增 / 修改文件

| 文件 | 变更 |
| --- | --- |
| `packages/studio_document/lib/s5_video_track_stack.dart` | 新增纯 Dart 参考实现 `sourceOverVideoTrackLinearLightReference`（§3.3–3.4，输入 straight RGBA 层 + 覆盖率 + `opacityQ16`）与 `decodeBt709` / `encodeBt709`；保留 `sourceOverVideoTrackRgba` 供旧参考对照，但叠放生产路径不再调用它。零 `dart:io` / `dart:ffi` |
| `packages/studio_document/lib/s5_multitrack_admission.dart`（新增） | 纯 Dart：`isBottomVisibleVideoTrack`、`admitMultiTrackLayerTransition`（非最底可见轨转场 → `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`）。零 `dart:io` / `dart:ffi` |
| `packages/studio_document/lib/studio_document.dart` | 导出新文件 |
| `packages/studio_media/lib/studio_media_io.dart` | 新增 `previewLayerCoverageAsync(recipe)`（调用 `sm_preview_layer_coverage`）与 `composeVideoTrackStackAsync({width,height,layers})`；层像素经临时文件传递，沿用 `programRgbaToYuv420Async` 的 `rgbaPath` 文件方式；能力检查 |
| `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` | `_composeStackedVideoTracks` 改为层输出 + native 线性光叠加；加入上层转场拒绝与能力缺失拒绝；单轨分支不改 |
| `packages/studio_sdk/lib/studio_sdk.dart` | 仅在 `_previewTimelineDocument` 采样回调需要区分「层输出」时增加参数透传；不改导出路由、字幕门控、音频 |
| `native/studio_media/src/studio_media.cpp` | ① `render_opacity_frame` 增加可选覆盖率输出（straight 编码色 + `C`），默认关闭，原有调用像素不变；② 转场节点在「最底轨」场景输出 `C = 255`；③ 新函数 `compose_video_track_stack`；④ 新导出 `sm_preview_layer_coverage`、`sm_compose_video_track_stack`；⑤ 能力键 `videoTrackLayerCoverageV1`、`videoTrackStackLinearSourceOverV1`。`preview()` 的 recipe 键白名单不放宽，层输出走独立入口 |
| `native/studio_media/studio_media.map` | 已是 `global: sm_*;`，新入口以 `sm_` 开头即被导出，无需改 |
| 测试（新增） | `packages/studio_document/test/preview_export_consistency/g12_multitrack_linear_source_over_math_20261218_test.dart`、`packages/studio_sdk/test/preview_export_consistency/g12_multitrack_pip_preview_export_20261218_test.dart`；native 层输出与叠加行为由上述 SDK 测试经 `studio_media_io.dart` 调用覆盖（`native/studio_media/tests/` 现只有 `abi_test.cpp`，不新增 native 测试入口） |
| 测试（修改参考） | `s5_multi_video_track_stack_test.dart` 中 50% opacity 用例的参考由编码空间 `sourceOverVideoTrackRgba` 改为线性光参考；Δ≤8 容差与「非双重变暗」断言保留 |

### 4.3 native 细节

- `sm_preview_layer_coverage`：接受与 `sm_preview` 相同的单层 recipe（`path`、`time`、`indexed`、`transform2d`、`rasterEffects`，可含 `secondary` + 转场键），但**不接受** `opacityQ16`（opacity 在叠加时施加；若出现则拒绝 `RECIPE_TYPE`）。输出 `{width, height, rgba}`，其中 alpha 为 `C`。
- 覆盖率量化：`C = clamp(round(coverage × 255), 0, 255)`。颜色为 straight 编码：transform 分支中已有「straight LINEAR within covered content」，编码前不再乘覆盖率；非覆盖像素颜色写 0、`C = 0`。
- 无 transform、无 crop、无 raster 效果的普通视频层：`C = 255`，颜色与现有 `preview_pixels` 输出一致（允许 YUV 往返）。
- `sm_compose_video_track_stack`：输入 `{width, height, layers: [{rgbaPath, opacityQ16}]}`（自底向顶），输出 `{width, height, rgba}` 不透明节目帧；逐层按 §3.4 计算；层数上限沿用工程轨道上限，不另设。
- 浮点：FP32，逐层顺序固定，保证同输入同输出。

### 4.4 明确不触碰

`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、冻结测试断言、`packages/studio_editor_ui/`、`native/studio_media/src/pulse_playback.inc`、节目声音与 limiter、字幕导出/样式/ASS 侧车、`studio_hw_codec_ports` / `studio_peer_*` / XD10、`visual_track_visibility.dart`、`admitS5ProgramScope`。

---

## 5. TDD 验证计划（先红后绿，仅 Linux）

### 5.1 纯 Dart 数学（`g12_multitrack_linear_source_over_math_20261218_test.dart`）

1. `decodeBt709` / `encodeBt709` 在 0、255、阈值附近与往返误差 ≤ 1。
2. 白色上层 opacity 0.5 叠黑底：线性光结果约为 188，**不等于**编码空间的 128（防冒充编码空间混合）。
3. `C = 0` 或 `opacityQ16 = 0`：结果等于背景。`C = 255` 且 `opacityQ16 = 65536`：结果等于上层。
4. 三层叠放顺序：交换两层顺序结果不同；按 order 升序叠放与手算一致。
5. 部分覆盖 `C = 128` 与 opacity 0.5 组合的有效 `a` 为两者乘积。
6. 非最底可见轨转场 → `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；最底轨转场准入；muted 轨不计入可见集合。

### 5.2 native 层输出与叠加

1. 恒等 transform 视频层 `C = 255`，RGB 与 `sm_preview` 输出逐字节相同。
2. `sx = sy = 0.5` 居中：中心区域 `C = 255`，四角 `C = 0`，边缘存在 `0 < C < 255`。
3. `crop` 裁掉区域 `C = 0`。
4. `sm_compose_video_track_stack` 与 Dart 参考实现逐通道 Δ ≤ 1。
5. 负例：层 recipe 带 `opacityQ16`、层尺寸不符、能力缺失。

### 5.3 预览↔导出一致性与防冒充（`g12_multitrack_pip_preview_export_20261218_test.dart`）

1. 两轨：下层红色满幅，上层蓝色 `sx = sy = 0.5`（PiP）。监视器帧与 `encodeS1` 导出解码前节目帧逐字节相同；PiP 画面外露出下层红色，**不是黑色**。
2. 上层位移 + 旋转 PiP：露出下层，预览与导出一致。
3. 上层 50% opacity：结果符合线性光参考（Δ≤8，含 YUV 往返），且与编码空间参考可区分。
4. 三轨叠放，中间轨空隙、上层半透明：顺序正确，预览与导出一致。
5. 不同尺寸源 + PiP：letterbox 透明补边与 transform 覆盖率同时生效。
6. 上层 opacity 关键帧：采样值只施加一次。
7. 两轨工程中仅一条可见（另一条 muted）：结果与该轨单独渲染一致；mute/solo 语义不变。
8. 非最底轨转场：预览与导出同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；最底轨 dissolve 叠加上层不透明 PiP 正常。
9. 单视频轨工程全部既有像素测试不变（回归）。
10. 多轨 + File LUT + S4 字幕：次序不变；无字体仍 `S1_CAPTIONS_UNSUPPORTED`。
11. 节目音频 PCM 在 G12 前后逐样本一致。
12. 既有 S5 多轨测试、G7–G10 转场测试全部通过（50% opacity 参考按 §4.2 改为线性光参考并在送审说明中写明）。
13. Foundation `previewTimelineAt` 与音频时钟帧在 PiP 工程上与同一交付帧的合成器输出一致。

### 5.4 诚实声明

- 以上只代表云端 Linux 本地结果；不代表六端真机、Web、商店发行验收。
- 即使全部通过，也只说明多轨叠加这一项在 Linux 上预览与导出一致；**预览与导出整体仍不一致**。
- 静帧素材自身 alpha 仍不解出（§2.3 第 6 条），不声称支持带透明通道的 PNG 叠加。

---

## 6. 队友边界与零重叠核对

| 队友 | 边界 | G12 |
| --- | --- | --- |
| 字幕导出 | 字幕导出/样式/ASS 侧车、字幕烧录 | 不改；叠加在 File LUT 与 S4 字幕之前，字幕绘制次序不变 |
| 音频 | Pulse、节目声音、limiter、`SetAudioTrackState`、`syncLock` | 不改 `pulse_playback.inc` 与音频求值；附 PCM 不变回归 |
| 美术设计 | `packages/studio_editor_ui/` | 零 UI 改动 |
| 跨端 | `studio_peer_*`、XD10 | 不改；`studio_document` 零新增 `dart:io` / `dart:ffi` |
| 音频 / 视觉轨可见性 | 视频与字幕轨 mute/solo | `visual_track_visibility.dart` 不改，只复用 `visibleVideoTrackIds` |
| 啾啾 G11 | `zoomTransition` 代码 `b9fc7dd5` 已在本地合入为 `0d5db6f8`（尚未推送到 origin），同样修改 `studio_media.cpp`、`s5_video_track_stack.dart`、`studio_sdk.dart` | G12 编码基线须在 G11 合入或明确不合入之后确定；若 G11 已合入，上层转场判定须包含 `zoomTransition` 的 `secondary`，并在 `preview()` 之外的新入口接受 `zoom` 键 |

---

## 7. 方案比较（brainstorming）

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A | 继续 Dart 编码空间叠放，只在 Dart 里把黑边猜成透明 | 改动小 | 无法区分「素材本身是黑」与「transform 外黑边」，会误抠黑色画面；仍非线性光 | 不选 |
| B（推荐） | native 输出层覆盖率 `C`，native 线性光多层 source-over；Dart 保留参考实现用于测试 | 覆盖率来自真实 transform/crop 计算；与单片段 linear Rec.709 一致；预览导出共用 | 新增两个 native 入口；需重编 `libstudio_media.so` | 选 |
| C | 放开 `TimelineVideoGraph` 直接支持多轨，在 graph 内叠放 | 入口统一 | 触碰 adopt 等依赖单轨拒绝的调用方，改动面大，且仍需解决覆盖率输出 | 不选 |

---

## 8. 实施任务（writing-plans，编码阶段执行）

### Task 1：纯 Dart 线性光参考与多轨准入
- 新增 `g12_multitrack_linear_source_over_math_20261218_test.dart`，先运行确认失败。
- 实现 `decodeBt709` / `encodeBt709` / `sourceOverVideoTrackLinearLightReference` 与 `s5_multitrack_admission.dart`，运行至通过。
- 提交：`feat(pec): G12 linear-light source-over reference and multitrack admission`。

### Task 2：native 层覆盖率输出
- 先写 native/SDK 层输出测试（§5.2 第 1–3 条），确认失败。
- 实现 `render_opacity_frame` 可选覆盖率输出、`sm_preview_layer_coverage`、能力键 `videoTrackLayerCoverageV1`；重编 Linux `libstudio_media.so`，测试通过；确认单轨既有输出逐字节不变。
- 提交。

### Task 3：native 线性光多层叠加
- 先写 §5.2 第 4–5 条测试，确认失败。
- 实现 `compose_video_track_stack`、`sm_compose_video_track_stack`、能力键 `videoTrackStackLinearSourceOverV1` 与 `studio_media_io.dart` 包装；测试通过。
- 提交。

### Task 4：SDK 叠放接线
- 先写 §5.3 第 1–8 条测试，确认失败。
- `_composeStackedVideoTracks` 改为层输出 + native 叠加，加入上层转场与能力缺失拒绝；把 50% opacity 旧参考改为线性光参考。
- 运行 §5.3 全部与既有 S5 / G7–G10 回归。
- 提交。

### Task 5：验证与送审
- `dart analyze` 改动文件 0 issues；记录全部测试计数与命令。
- `git diff --stat` 确认未触碰 §4.4 文件；确认 `studio_document` 无 `dart:io` / `dart:ffi`。
- 代码送 `Studio开发` 四家审查，齐票前不合入、不推送。

---

## 9. 送审问题

1. **@字幕导出**：是否确认叠加位于 File LUT 与 S4 字幕之前，字幕导出/样式零触碰？
2. **@音频**：是否确认零触碰 Pulse、节目声音、limiter 与 mute/solo 可见性规则，并接受 PCM 不变回归？
3. **@美术设计**：是否接受零 UI，以及「非最底可见轨上的转场在多轨叠加中两侧同拒」这一 Slice 1 限制？
4. **@跨端**：是否确认纯 Dart 包零新增 `dart:io` / `dart:ffi`、仅声明 Linux 本地实测，与 XD10 零冲突？
5. **四家**：是否同意把既有多轨叠放从编码空间改为线性光（半透明叠加的像素值会变化，更亮），并把 50% opacity 专测参考同步改为线性光参考？是否同意「变速不新增拒绝」的判断（§3.6）？

---

## 10. 自审清单

| 检查项 | 结果 |
| --- | --- |
| 是否把已合入的多轨 source-over 叠放重列为「未实现」？ | 否（§2.1 明确已实现，G12 只处理线性光、覆盖率、PiP 黑边） |
| 接口名、拒绝码、行号是否对照 `3e5bcd2f` 实码？ | 是：`sourceOverVideoTrackRgba`、`videoTracksSortedByOrder`、`_composeStackedVideoTracks`、`admitS5ProgramScope`、`render_opacity_frame`、`preview_pixels`、`fitProgramRgbaIntoOutput` 均已读取；新名字（两个能力键、两个新拒绝码、两个新 native 入口）为本规划定义 |
| 是否改 schema / `user_version=9` / UI / 音频 / 字幕 / 跨端？ | 否 |
| 是否存在 `TBD` / `TODO`？ | 无 |
| 是否诚实保持「仅 Linux、未宣称整体一致」？ | 是 |

---

## 11. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `multi-video-track-compositing-plan-20261218.md` | 全文新增 | 无 | 基于 `3e5bcd2f` 只读盘点：确认多轨 source-over 已合入，定位真实缺口为编码空间混合、层覆盖率丢失导致 PiP / crop 黑边盖住下层、上层转场黑底盖住下层；规划 Slice 1 以 native 层覆盖率输出 + native 线性光预乘 source-over 统一预览与导出；写明拒绝规则、文件计划、TDD 矩阵与队友边界；纯文档、零产品代码、未推送 | 持续推进时间线预览↔导出一致性；四步流程 Stage 1（`brainstorming` + `writing-plans`），送四家互审 |
| 2026-12-18 | `multi-video-track-compositing-plan-20261218.md` | 文首基线、§6 | 写 G11 仍在审查中 | 更正为：G11 已在本地 `feat/studio-foundation-20261125` 合入为 `0d5db6f8`，origin 仍为 `3e5bcd2f`；核对 `0d5db6f8` 未改多轨叠放数学 | 基线事实核对 |
