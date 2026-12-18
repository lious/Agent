# PEC G17 纯文档规划：多视频轨非最底可见轨「交叉溶解（cross dissolve）」带覆盖率参与叠加，预览↔导出一致（2026-12-18 Asia/Shanghai）

> **阶段**：编码与 Linux 本地核验完成（四家互审 4/4 通过后，基于最新主线 `ae72acae` 按严格先红后绿 TDD 落地；未推送、未合入）。
> **基线**：`origin/feat/studio-foundation-20261125` = `3c157b67`（已含 PEC G1–G15）；PEC G16 代码 `ba729f71`（可逆 `SetSequenceBackgroundRgba`）仍在四家审查中，**G17 不依赖 G16**，两者改动文件不重叠。
> **工作区 / 分支**：`/workspace/studio-pec-g17-20261218` · `jiujiu/pec-g17-upper-track-dissolve-20261218`（基线 `ae72acae`，`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批只让多视频轨中**非最底可见轨**上的**交叉溶解**以带几何覆盖率的图层参与 G12 线性光叠加；非最底可见轨上的 luma wipe、push、slide、wipe、dip-to-color、iris、clock、zoom 转场继续两侧同拒。仅云端 Linux 本地验证，不宣称六端真机、UI 已接线或商店发行验收。

---

## 1. 背景与当前缺口（逐项对照 `3c157b67` 实码）

### 1.1 已实现、不再列为缺口

| 编号 | 已实现项 | 证据（`3c157b67` / G16 工作区） |
| --- | --- | --- |
| G1 / G4 | H.264 CRF 码率档位与 ProRes 记录策略 | `29338f4d` |
| G2、G6–G11 | push、slide、wipe、dip-to-color、iris、clock、zoom 转场 + 既有 dissolve / lumaWipe（单轨或最底轨） | `29338f4d` … `b9fc7dd5` |
| G3 | 速度曲线预览↔导出一致 | `b8d7c337` |
| G12 | 多视频轨线性光 source-over、transform/crop 覆盖率 alpha（PiP 露出下层） | `70b66b03` |
| G13 / G14 | crop / colorBasic 关键帧采样；`SetRasterEffectKeyframe` / `RemoveRasterEffectKeyframe` | `6168599a` / `d7bf42cc` |
| G15 | 不透明 `sequence.backgroundRGBA` 预览↔导出一致 | `39503834` → `7828f614` |
| G16 | 可逆 `SetSequenceBackgroundRgba` 编辑命令 | `ba729f71`（审查中，2/4） |

### 1.2 本批选中的真实缺口

1. **非最底可见轨上的转场目前一律拒绝**：
   - `packages/studio_document/lib/s5_multitrack_admission.dart:19–31` `admitMultiTrackLayerTransition`：`hasTransition` 且该轨不是 `visibleVideoTracks.first`（按 `order` 升序的最底可见视频轨）时抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；
   - 调用点 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:381–385`（`_composeStackedVideoTracks`），`hasTransition: point.secondary != null`。预览与 `encodeS1` 共用 `S1NativeCpuFrameSource`（`studio_sdk.dart:1232`、`3820`），所以两侧同拒；
   - G12 规划 §1 第 4 条写明原因：「转场节点输出的也是合成到黑底的不透明帧；转场位移露出的黑边在上层轨会盖住下层」。
2. **native 层覆盖率入口对转场只输出不透明帧**：`native/studio_media/src/studio_media.cpp:1944–1976` `preview_layer_coverage` 在 `recipe.contains("secondary")` 时注释为「Bottom-track transition: opaque C = 255 via existing transition + preview_pixels」，直接返回不透明 RGBA。因此上层转场不能直接复用该输出。
3. **但每一侧（leg）单独采样时已有覆盖率**：同一函数在无 `secondary` 时输出直线编码 RGB + 几何覆盖率 C（`studio_media.cpp:1996` 起；恒等变换 C = 255，非恒等变换 / crop 输出 C）。G12 叠层正是通过 `previewLayerDocumentAt`（`layerCoverage: true`，`studio_sdk.dart:1241–1247`、`1507`）取得该输出。
4. **交叉溶解的数学是逐像素线性混合**：`render_dissolve_frame`（`studio_media.cpp:646–676`）先分别得到两侧「线性光、已乘各自 opacity、合成到黑底」的缓冲，再按 `x = mix/65536.f` 做 `(1-x)*left + x*right`，最后编码 BT.709。逐像素运算可在纯 Dart 中用两侧覆盖率图层精确重建，并把覆盖率一并线性混合。
5. **溶解采样点已带两侧完整信息**：`timeline_graph.dart:613–632` 在溶解窗口内返回左片段点，`secondary` 为右片段点（各自含 `assetId`、`sourceVersion`、`sourceTime`、`opacityQ16`、`transform2d`、`rasterEffects`），`mixQ16 = dissolveMixQ16(...)`（`timeline_graph.dart:916–919`）；`sampleFrame` 先按交付帧网格 floor 量化。`requireDissolveProfile`（`local_admission.dart:343` 起）保证溶解两侧为线性 `rate == 1` 的素材片段、无速度曲线。

**结论**：G17 = 在非最底可见轨的交叉溶解窗口内，分别以覆盖率方式采样左、右两侧单片段，纯 Dart 重建带覆盖率的溶解图层，再按左片段 `opacityQ16` 交给 G12 线性光叠加。零 C++ 改动。

### 1.3 其余仍存在的 PEC 缺口（记录，不在本刀）

- 非最底可见轨上的 luma wipe / push / slide / wipe / dip-to-color / iris / clock / zoom（空间位移或非线性权重，需逐类定义覆盖率搬运规则）——G17 之后按类型另起切片；
- 静帧素材（PNG / WebP）自身 alpha：`ensure_yuv420p_bt709_limited`（`studio_media.cpp:1448`）转 YUV420P 时丢弃 alpha，需 native 改动；
- `mask` 效果仍为 `UNSUPPORTED_EDIT_TECHNIQUE`；视频轨无 `blendMode`（`s5_video_track_stack.dart:9`）；
- 倒放 / 定格受 schema v9 `TimeMap` 限制；
- 字幕动效 / 烧录归字幕导出助手；音频 underrun / limiter 归音频助手。

---

## 2. 目标与数学契约

### 2.1 准入

- 多轨叠加中，某可见视频轨 `point.secondary != null`：
  - 该轨是最底可见轨 → 行为不变（转场作为不透明层）；
  - 非最底可见轨，且该点是**交叉溶解**（`lumaWipe`、`push`、`slide`、`wipe`、`dipToColor`、`irisWipe`、`clockWipe`、`zoom` 全为 `null`）→ G17 新路径；
  - 非最底可见轨，且为其他任一转场 → 继续抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（两侧同拒）。
- 新路径要求 `previewLayerDocumentAt` 可用（覆盖率采样）；缺失时 fail-closed 抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`（与 `studio_media_io.dart` 能力缺失码一致），不得退回不透明 `previewDocumentAt` 造成黑底盖下层。
- 两侧图层尺寸不同 → 抛 `DISSOLVE_SOURCE_MISMATCH`（与 native `render_dissolve_frame` 同码）。

### 2.2 两侧单片段覆盖率采样（纯 Dart 文档副本，不改工程）

对左点 `a = point`、右点 `b = point.secondary!`，在该轨的单轨副本 `singleJson` 上各构造一份「隔离单片段」文档：

1. 该视频轨 `items` 只保留目标片段；删除 `transitions` 中涉及该轨的条目，删除 `owner` 为被移除片段的效果，以及 `parameters.trackId` 为该轨的序列级转场效果；
2. 扩展目标片段时间范围使其包含采样时刻 `time`，同时保持原有 rate = 1 线性映射（`sourceTime = sourceRange.start + (time - timelineRange.start)`）不变：
   - `time` 已在片段范围内：范围不变；
   - 右片段手柄区 `time < timelineRange.start`：令 `delta = timelineRange.start - time`，`timelineRange.start -= delta`、`timelineRange.duration += delta`、`sourceRange.start -= delta`、`sourceRange.duration += delta`；
   - 左片段手柄区 `time >= timelineRange.start + timelineRange.duration`：只延长 `timelineRange.duration` 与 `sourceRange.duration` 至覆盖 `time`；
   - 扩展后 `sourceRange.start < 0` 则 fail-closed 抛 `HANDLE_UNAVAILABLE`；扩展后的 `sourceRange` 仍须落在素材时长内，否则按既有源范围校验错误码透传。
   由此隔离副本在 `time` 处的源时间恰等于该侧 `leg.sourceTime`。
3. 删除目标片段上的 opacity / transform2d / crop / colorBasic 效果及其关键帧，改写为该采样点**已求值**的静态值：opacity 固定为 1（覆盖率采样本就不接受 opacity），`transform2d` 取 `leg.transform2d`（为空则不写），crop / colorBasic 取 `leg.rasterEffects`（G13 已在采样点求值）；这样关键帧本地时间原点不会因范围改写而错位；
4. 经 `ProjectDocument.fromJson` 复核；失败按原错误码透传（fail-closed）。

然后调用 `previewLayerDocumentAt(isolatedDoc, time)` 得到源尺寸的直线 RGB + C 图层；若尺寸不等于序列画布，按现有叠层规则 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 适配到画布（两侧同尺寸，故适配后的内容区与补边位置一致）。

### 2.3 带覆盖率的溶解合成（纯 Dart，新增参考函数）

对每个画布像素，记左层 `(rgbL, CL)`、右层 `(rgbR, CR)`，`x = mixQ16 / 65536`，右片段不透明度 `oR = b.opacityQ16 / 65536`：

- 线性光黑底贡献：`L = decodeBt709(rgbL) * (CL / 255)`，`R = decodeBt709(rgbR) * (CR / 255) * oR`（右片段 opacity 在 native 转场内已乘入，左片段 opacity 由叠层施加一次，与现有 `_composeStackedVideoTracks` 对 `point.opacityQ16` 的处理一致）；
- 覆盖率：`C' = (1 - x) * (CL / 255) + x * (CR / 255) * oR`；
- 黑底线性混合：`M = (1 - x) * L + x * R`；
- 输出直线色：`C' > 0` 时 `straight = M / C'`，否则 0；`outRGB = encodeBt709(straight)`，`outC = round(C' * 255)` 夹取到 `[0, 255]`；
- 复用 `s5_video_track_stack.dart:340` `decodeBt709` 与 `:349` `encodeBt709`（注释标明与 native `studio_media.cpp:515–518` 一致）。

**一致性性质**：当两层在该像素均完全覆盖（`CL = CR = 255`）且 `oR = 1` 时，`C' = 1`，输出 RGB 与 native 不透明溶解结果一致（仅浮点精度差异）；当某侧未覆盖时，覆盖率按权重下降，下层轨或 G15 底色可透出，而不是黑底。

### 2.4 叠层

合成得到的溶解图层以 `(rgba: out, opacityQ16: point.opacityQ16)`（左片段不透明度）加入 `layers`，其余叠层、G15 底布、LUT 顺序均不变。

---

## 3. 方案选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| **方案 A（采用）** | 纯 Dart：隔离两侧单片段文档 → 既有 `previewLayerDocumentAt` 覆盖率采样 → 纯 Dart 覆盖率溶解合成 → 交给 G12 叠层 | 零 C++ 改动；预览与 `encodeS1` 共用同一 `S1NativeCpuFrameSource`，天然两侧一致；完全覆盖像素与 native 溶解一致；改动集中在叠层分支 | **采用** |
| 方案 B | 修改 native `preview_layer_coverage` 的转场分支，输出带覆盖率的转场结果 | 需改 C++ 与各转场渲染函数，影响面大、需重建 native 库；超出「纯 Dart + 既有 native 路径」范围 | 否决 |
| 方案 C | 继续拒绝，或把上层溶解当作不透明层叠加 | 前者保留缺口；后者黑底盖住下层，结果错误 | 否决 |

---

## 4. 编码阶段文件清单与接口（TDD 先红后绿）

1. **新增** `packages/studio_document/lib/s5_upper_dissolve_layer.dart`（纯 Dart，零 `dart:io`/`dart:ffi`/`package:flutter/`），并在 `packages/studio_document/lib/studio_document.dart` 增加 1 行 `export`：
   - `bool isCrossDissolvePoint(TimelineVideoPoint point)`：`secondary != null` 且八类具名转场采样均为 `null`；
   - `Map<String, dynamic> projectJsonWithIsolatedTransitionLeg(Map<String, dynamic> singleTrackJson, {required TimelineVideoPoint leg, required Q time})`：实现 §2.2；
   - `Uint8List composeDissolveCoverageLayer({required int width, required int height, required Uint8List left, required Uint8List right, required int mixQ16, required int rightOpacityQ16})`：实现 §2.3；长度不符抛 `S5_TRACK_STACK_SIZE_MISMATCH`，`mixQ16` 不在 `[0, 65536]` 抛 `DISSOLVE_POINT_INVALID`。
2. **修改** `packages/studio_document/lib/s5_multitrack_admission.dart`：新增 `bool upperTrackDissolveAdmitted(...)` 或在调用点判定；`admitMultiTrackLayerTransition` 对非溶解转场保持原拒绝语义。
3. **修改** `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：`_composeStackedVideoTracks` 中，非最底可见轨且 `isCrossDissolvePoint(point)` 时走 §2.2–§2.4；其余保持原逻辑。
4. **需四家确认的既有非冻结测试调整**（两文件均不在 `docs/implementation/` 冻结清单）：
   - `packages/studio_sdk/test/preview_export_consistency/g12_multitrack_pip_preview_export_20261218_test.dart:658–747`：上层 dissolve 由「两侧同拒」改为「两侧放行且预览 == 导出」；同文件若含上层其他转场拒绝断言则保持；
   - `packages/studio_document/test/preview_export_consistency/g12_multitrack_linear_source_over_math_20261218_test.dart:180–225`：保留 `admitMultiTrackLayerTransition` 对非溶解语义的断言，新增上层溶解放行判定断言。
5. **新增测试**：
   - `packages/studio_document/test/preview_export_consistency/g17_upper_track_dissolve_layer_20261218_test.dart`
   - `packages/studio_sdk/test/preview_export_consistency/g17_upper_track_dissolve_preview_export_20261218_test.dart`

不涉及编辑命令，无撤销/重做语义变化；溶解本身仍由既有 `SetDissolve` / `RemoveDissolve` 写入。

---

## 5. TDD 测试矩阵

### 5.1 文档层（纯 Dart）
| 编号 | 场景 | 断言 |
| --- | --- | --- |
| D1 | `isCrossDissolvePoint` | 溶解点为 true；八类具名转场点为 false；无 `secondary` 为 false |
| D2 | 隔离左/右片段副本 | `TimelineVideoGraph(isolated).sample(time)` 的 `assetId`、`sourceTime`、`transform2d`、`rasterEffects` 与原溶解点对应侧一致，且 `secondary == null` |
| D3 | 含 opacity / transform / crop 关键帧的右片段 | 隔离副本在手柄区采样得到的是该时刻已求值静态值，不因范围改写错位 |
| D4 | 源时间将为负 | 抛 `HANDLE_UNAVAILABLE` |
| D5 | 溶解合成：`mixQ16 = 0` / `65536` | 分别等于左层 / 右层（右 opacity = 1） |
| D6 | 溶解合成：两层完全覆盖 | 与 native 不透明溶解公式 `(1-x)L + xR` 编码结果逐通道一致（Δ ≤ 1） |
| D7 | 溶解合成：左层 PiP 缩小（C = 0 区域） | 该区域输出 C 随 `x` 增大而增大；`x = 0` 时 C = 0 |
| D8 | 长度不符 / mix 越界 | `S5_TRACK_STACK_SIZE_MISMATCH` / `DISSOLVE_POINT_INVALID` |

### 5.2 SDK 端到端（Linux 本地，监视器预览帧 vs 真实 `encodeS1` 导出解码前节目帧）
| 编号 | 场景 | 断言 |
| --- | --- | --- |
| S1 | 下层红色满幅；上层蓝→绿交叉溶解，上层两侧 `sx = sy = 0.5`（PiP） | 预览 == 导出逐字节；溶解窗口内 PiP 画面外露出下层红色，而非黑色 |
| S2 | 同 S1，上层两侧满幅、无 transform/crop、opacity = 1 | 预览 == 导出；结果与同一溶解在单轨渲染的结果一致（Δ ≤ 1） |
| S3 | 上层溶解 + 非黑不透明 `backgroundRGBA`（G15） | 预览 == 导出；未覆盖区露出下层，下层空隙处露出底色 |
| S4 | 上层右侧片段 opacity 0.5 | 预览 == 导出；右片段贡献按覆盖率衰减，透出下层 |
| S5 | 三轨：中间轨溶解、上层不透明 PiP | 叠放顺序正确，预览 == 导出 |
| S6 | 上层 luma wipe / push / zoom 等非溶解转场 | 预览与导出仍同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` |
| S7 | 最底可见轨溶解 + 上层 PiP（G12 Case B） | 结果与 G12 基线逐字节一致（零回归） |
| S8 | 含音频轨工程 | 节目音频 PCM 预览与导出一致且与 G17 前相同 |

---

## 6. 全局红线与诚实边界

- **零跨线改动**：零改动 `native/studio_media/`、`studio_editor_ui`、`studio_audio_dsp`、`SetAudioTrackState`、`syncLock`、字幕导出、`studio_peer_*`、`schemas/project.schema.json`、`user_version=9`、`LICENSE.core`、`docs/implementation/` 与任何冻结测试；
- **不打开关闭项**：不触碰 `ExplicitSourceCaptionCrop`；不改变视频/字幕轨 mute/solo 的准入语义（可见性仍由既有 `visibleVideoTrackIds` 决定）；不烧录字幕进 MP4 或预览；
- **纯 Dart 约束**：`packages/studio_document/` 新增/修改文件零 `dart:io`/`dart:ffi`/`package:flutter/`；
- **fail-closed**：覆盖率采样缺失、两侧尺寸不同、源时间为负、隔离副本校验失败一律抛错，不退回不透明黑底；
- **诚实范围**：仅云端 Linux 本地 `dart analyze` + `dart test` 验证；部分覆盖边缘允许编码往返 Δ ≤ 1，须在送审时如实写出；不宣称非溶解上层转场已支持，不宣称六端真机或整包预览与导出一致。

---

## 7. 自审清单

- [x] 已对照 `3c157b67` 确认上层转场拒绝点（`s5_multitrack_admission.dart:19–31`、`s1_native_cpu_frame_source.dart:381–385`）；
- [x] 已确认 native 覆盖率入口对转场输出不透明帧（`studio_media.cpp:1944`），单片段覆盖率可用；
- [x] 已确认溶解为逐像素线性光混合（`render_dissolve_frame`），可纯 Dart 重建；
- [x] 已确认溶解点携带两侧 `sourceTime`、opacity、transform、raster 与 `mixQ16`，且两侧 rate = 1 线性；
- [x] 隔离副本将关键帧替换为采样点已求值静态值，避免本地时间原点错位；
- [x] 左 opacity 由叠层施加一次、右 opacity 在溶解内乘入，与现有叠层语义一致；
- [x] 非溶解上层转场保持原拒绝码；
- [x] 已列出需调整的 G12 非冻结测试并说明理由；
- [x] 不与 G16 改动文件重叠；不重复 G1–G16 已完成内容；
- [x] 本提交仅 1 份文档，零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `g17-upper-track-dissolve-coverage-plan-20261218.md` | 全文新增 | G12 起多视频轨非最底可见轨上的所有转场（含交叉溶解）在预览与导出两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`，因为 native 转场层输出为不透明黑底帧 | 起草 PEC G17 纯文档规划：非最底可见轨交叉溶解改为两侧单片段覆盖率采样 + 纯 Dart 带覆盖率溶解合成，再参与 G12 线性光叠层；其他上层转场继续同拒；零 C++ / schema v9 改动；送四家互审（零产品代码、未推送） | 啾啾接续 PEC G17 规划推进 |
| 2026-12-18 | `g17-upper-track-dissolve-coverage-plan-20261218.md` | 状态与实现记录 | 纯文档规划待四家互审 | 四家 4/4 通过后基于 `ae72acae` 完成先红后绿 TDD 编码与 Linux 本地核验：新增 `s5_upper_dissolve_layer.dart`、更新 `studio_document.dart` / `s5_multitrack_admission.dart` / `s1_native_cpu_frame_source.dart`，新增 D1–D8 与 S1–S8 测试并按四家同意更新两处非冻结 G12 测试；`rg` 零原生/Flutter 依赖、`dart analyze` 0 issues、`studio_document` G17+G12+G15+G16 40/40 通过、`studio_sdk` G17+G12+G15+G16 28/28 通过（仅云端 Linux 本地验证，未推送） | PEC G17 TDD 实现与核验 |
