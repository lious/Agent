# PEC G19 纯文档规划：多视频轨非最底可见轨「推入 push（pushTransition）」带覆盖率位移参与叠加，预览 == 真实 encodeS1 导出（2026-12-18 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`origin/feat/studio-foundation-20261125` = **`8a4ee61f`**（已合入 PEC G18 `f39fdb74`、跨端 Batch 15 `c5e96623`、音频 I-023 Slice 6 `51661012`）。
> **工作区 / 分支**：`/workspace/studio-pec-g19-plan-20261218` · `jiujiu/pec-g19-upper-track-push-plan-20261218`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批只让多视频轨中**非最底可见轨**上的**推入 `studio.fx/pushTransition`** 按与单轨 push 相同的偶数位移搬运两侧几何覆盖率，作为图层参与 G12 线性光叠加。非最底可见轨上的 slide、dipToColor、iris、clock、zoom、lumaWipe 继续两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收；不改 C++、UI、音频、字幕、跨端、schema v9 与冻结测试。

---

## 1. 背景与当前缺口（逐项对照 `8a4ee61f` 实码）

### 1.1 已实现、不再列为缺口

| 编号 | 已实现项 | 证据 |
| --- | --- | --- |
| G2 | 单轨 / 最底可见轨推入 `studio.fx/pushTransition`（`push_transition.dart`、native `render_push_frame`） | 既有单轨路径 |
| G12 | 多视频轨线性光 source-over、transform/crop 覆盖率 alpha（PiP 露出下层） | `70b66b03` |
| G17 | 非最底可见轨交叉溶解：两侧隔离单片段覆盖率采样 + 纯 Dart 带覆盖率溶解合成 | `3cabf7d4`，已合入 `cc3c75ee` |
| G18 | 非最底可见轨方向擦除 wipe：同一隔离采样 + 硬边选侧，保留被选一侧覆盖率 | `f39fdb74`，已合入 `1045b0f2`，主线 `8a4ee61f` |

### 1.2 本批选中的真实缺口

1. **非最底可见轨上的 push 在 G18 之后仍被拒绝。** `packages/studio_document/lib/s5_multitrack_admission.dart` 的 `admitMultiTrackLayerTransition` 只在 `isCrossDissolve` 或 `isWipeTransition` 时放行上层转场。调用点 `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:382–388` 只传入这两项。`point.push != null` 且 `point.secondary != null` 的上层 push 因此两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。预览与 `encodeS1` 共用 `S1NativeCpuFrameSource`。
2. **覆盖率入口对转场只输出不透明帧。** `native/studio_media/src/studio_media.cpp:1945–1962` 在有 `second` 时走「Bottom-track transition: opaque C = 255」，push 分支 `1962` 调 `render_push_frame(..., 65536, second_opacity, ...)`。上层 push 不能直接用该输出。无 `second` 的单片段采样（`1982–2019`）输出直线 RGB + 几何覆盖率 C，G17/G18 的隔离两侧采样复用这一点。
3. **单轨 push 是位移搬运，不是硬边选侧。** native `render_push_frame`（`studio_media.cpp:784–842`）：
   - 两侧尺寸不同 → `DISSOLVE_SOURCE_MISMATCH`（`785`）；
   - 先分别以 `opacity_a` / `opacity_b` 渲染两侧线性 RGB（`787–788`）；覆盖率入口把左片段 opacity 固定为 `65536`，左片段 opacity 由叠层以 `point.opacityQ16` 施加一次；
   - `horizontal = direction ∈ {left, right}`，`extent = horizontal ? W : H`（`790–791`）；
   - `s = push_even_displacement(push.p, extent)`（`792`），即 `2 * round_half_even(p * extent / 2)`；Dart 为 `push_transition.dart:47–54`，`extent < 2` 或奇数抛 `UNSUPPORTED_EDIT_TECHNIQUE`；
   - `direction` 为 `right` 或 `down` 时 `s = -s`（`793`）；
   - 逐像素取样（`801–826`）：
     - `left`：`sx = x + s`，`ox = x + s - W`；
     - `right`：`sx = x + s`，`ox = x + s + W`（此时 `s` 为负）；
     - `up`：`sy = y + s`，`oy = y + s - H`；
     - `down`：`sy = y + s`，`oy = y + s + H`（此时 `s` 为负）；
     - 水平：`sx ∈ [0, W)` 取左层 `(sx, y)`，否则 `ox ∈ [0, W)` 取右层 `(ox, y)`；
     - 垂直：`sy ∈ [0, H)` 取左层 `(x, sy)`，否则 `oy ∈ [0, H)` 取右层 `(x, oy)`；
   - 输出 alpha 恒为 255（`833`），随后 RGBA→YUV420（`837–841`）。
4. **采样点信息齐全。** `TimelineVideoPoint.push`（`timeline_graph.dart:40`，类型 `PushTransitionSample`，`push_transition.dart:210–216`：`progress: Q`、`direction: String`）。`projectJsonWithIsolatedTransitionLeg` 已把 `studio.fx/pushTransition` 列入 `_sequenceTransitionEffectTypes`（`s5_upper_dissolve_layer.dart:12`），隔离单片段时会删掉该轨 push。

**结论**：G19 = 在非最底可见轨的 push 窗口内，复用 G17/G18 的两侧隔离单片段覆盖率采样，再按与单轨 push **完全相同**的偶数位移与方向规则，从被搬到该像素的源位置复制 RGB 与覆盖率；取右层时覆盖率乘右片段 opacity。零 C++ 改动。

### 1.3 其余仍存在的 PEC 缺口（记录，不在本刀）

- 非最底可见轨上的 slide（入画侧滑入、出画侧不动，native `render_slide_frame` `863–907`）、dipToColor、iris / clock / lumaWipe、zoom —— G19 之后按类型另起切片；
- 静帧素材（PNG / WebP）自身 alpha 在转 YUV420P 时丢失，需 native 改动；
- `mask` 效果仍为 `UNSUPPORTED_EDIT_TECHNIQUE`；视频轨无 `blendMode`；
- 倒放 / 定格受 schema v9 `TimeMap` 限制。

---

## 2. 目标与数学契约

### 2.1 准入

多轨叠加中，某可见视频轨 `point.secondary != null`：

- 该轨是最底可见轨 → 行为不变（push 作为不透明层，走 native）；
- 非最底可见轨，且 `isCrossDissolvePoint(point)` → G17 路径，不变；
- 非最底可见轨，且 `isWipeTransitionPoint(point)` → G18 路径，不变；
- 非最底可见轨，且 `isPushTransitionPoint(point)`（`secondary != null` 且 `point.push != null`）→ **G19 新路径**；
- 非最底可见轨，其余转场（`slide` / `dipToColor` / `irisWipe` / `clockWipe` / `zoom` / `lumaWipe`）→ 继续抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（两侧同拒）。

新路径要求 `previewLayerDocumentAt` 可用；缺失时 fail-closed 抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，不得退回不透明采样。
两侧图层尺寸不同 → 抛 `DISSOLVE_SOURCE_MISMATCH`（与 native `render_push_frame:785` 同码）。
`direction` 不在 `pushTransitionDirections`（`push_transition.dart:13` `{left, right, up, down}`）→ 抛 `UNSUPPORTED_EDIT_TECHNIQUE`。

### 2.2 两侧单片段覆盖率采样（直接复用 G17，不改 G17/G18 逻辑）

对左点 `a = point`、右点 `b = point.secondary!`，分别调用 `projectJsonWithIsolatedTransitionLeg`，再 `previewLayerDocumentAt` 取得源尺寸的直线 RGB + C。尺寸不等于序列画布时按现有叠层规则 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 适配，与 G18 `s1_native_cpu_frame_source.dart` 上层 wipe 分支相同。位移在适配后的画布坐标上计算。

### 2.3 带覆盖率的 push 合成（纯 Dart，新增参考函数）

输入画布 `width`、`height`，左层 `left`、右层 `right`（RGBA8，alpha 为几何覆盖率 C），`progress`（`point.push!.progress` 化为 double），`direction`，`rightOpacityQ16`（`b.opacityQ16`）。

1. `horizontal = direction == 'left' || direction == 'right'`；`extent = horizontal ? width : height`；
2. `s = pushEvenDisplacement(p: progress, extent: extent)`；若 `direction` 为 `right` 或 `down`，`s = -s`；
3. 对每个输出像素 `(x, y)`，按 §1.2 第 3 条的源坐标规则决定取左层还是右层，以及源坐标；
4. 取左层源像素：逐字节复制 RGB，`outC = C_left`；
5. 取右层源像素：逐字节复制 RGB，`outC = round(C_right * rightOpacityQ16 / 65536)`，夹到 `[0, 255]`；
6. `outC == 0` 时 RGB 清零，与 G18 `composeWipeCoverageLayer` 一致；
7. 若某像素两侧源坐标都不在画布内（按 §1.2 的位移范围不应发生），fail-closed 抛 `UNSUPPORTED_EDIT_TECHNIQUE`，不得静默填黑且把 C 写成 255。

输出图层交给 G12 叠层，`opacityQ16: point.opacityQ16` 只施加一次。

### 2.4 与单轨参照的颜色口径

契约是**预览与真实 `encodeS1` 导出逐字节一致**。单轨 native `render_push_frame` 在线性光里取样后再 BT.709 编码并做 RGBA→YUV420→RGBA，上层路径在已编码的直线 RGB 上按源坐标复制。因此与单轨参照比较时，断言**逐像素取侧与源坐标一致、位移为偶数**，不预先宣称颜色逐字节一致。编码后如实记录水平/垂直通道差上界；若实测偏差超出可解释的往返色差，先停下来核对坐标规则，不放宽断言凑绿。

---

## 3. 方案选型

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| 方案 A（采用） | 复用 G17 隔离采样，新增纯 Dart `composePushCoverageLayer`，按 native 位移规则搬运 RGB 与 C | 零 C++，预览与导出同一帧源，PiP 未覆盖处保留下层 | 采用 |
| 方案 B | 改 native 覆盖率入口，让转场也输出 C | 触及 C++ 与冻结行为，超出本刀 | 否决 |
| 方案 C | 把上层 push 当不透明整帧，或继续拒绝 | 前者黑底盖住下层；后者保留缺口 | 否决 |
| 方案 D | 本刀同时放行 slide | slide 的出画侧不动、入画侧滑入，坐标规则与 push 不同，混在一刀会扩大回归面 | 否决，slide 另起切片 |

---

## 4. 编码阶段文件清单（TDD 先红后绿；规划 4/4 后再基于届时最新主线开工）

1. 新增 `packages/studio_document/lib/s5_upper_push_layer.dart`：`isPushTransitionPoint`、`composePushCoverageLayer`。
2. `packages/studio_document/lib/studio_document.dart`：新增 1 行 `export 's5_upper_push_layer.dart';`。合入时保留已有 `caption_style_subset_audit.dart`、`s5_upper_dissolve_layer.dart`、`s5_upper_wipe_layer.dart` 等全部导出行。
3. `packages/studio_document/lib/s5_multitrack_admission.dart`：新增 `isPushTransition` 放行参数与 `upperTrackPushAdmitted`。
4. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：在 G18 上层 wipe 分支之后新增上层 push 分支，并把 `isPushTransition` 传入准入。
5. 新增文档层测试 `packages/studio_document/test/preview_export_consistency/g19_upper_track_push_layer_20261218_test.dart`。
6. 新增 SDK 测试 `packages/studio_sdk/test/preview_export_consistency/g19_upper_track_push_preview_export_20261218_test.dart`。
7. **必须改写的既有拒绝断言**（它们把上层 push 当作仍应拒绝；G19 放行后若不改会误红）：
   - `packages/studio_sdk/test/preview_export_consistency/g12_multitrack_pip_preview_export_20261218_test.dart:658` 起：上层拒绝用例使用 `studio.fx/pushTransition`。改为断言上层 push 被准入，且预览与导出一致；另用仍拒绝的 slide 或 zoom 保住「其余上层转场仍拒」。
   - `packages/studio_sdk/test/preview_export_consistency/g17_upper_track_dissolve_preview_export_20261218_test.dart:509` S6：循环含 `push` 与 `zoom`。push 改为准入并核对一致；zoom 仍拒。
   - `packages/studio_sdk/test/preview_export_consistency/g18_upper_track_wipe_preview_export_20261218_test.dart:499` S7：循环含 `push` / `slide` / `zoom`。push 改为准入；slide 与 zoom 仍拒。
   - `packages/studio_document/test/preview_export_consistency/g18_upper_track_wipe_layer_20261218_test.dart` D7：默认不传放行参数的上层转场仍应拒绝，**无需修改**。G12 文档层准入测试同样只测默认参数，无需修改。

不改 `native/`、`packages/studio_editor_ui/`、音频、字幕、跨端、schema v9。

---

## 5. TDD 测试矩阵

### 5.1 文档层（纯 Dart）

| 编号 | 断言 |
| --- | --- |
| D1 | `isPushTransitionPoint` 仅在有 secondary 且 `push != null` 时为 true；wipe / slide / 溶解点为 false |
| D2 | 四个方向、早/中/晚进度下，逐像素取侧与源坐标与 §2.3 规则一致，位移为偶数 |
| D3 | `progress = 0` 等于左层；`progress = 1` 等于右层（右 opacity = 1） |
| D4 | 完全覆盖（C = 255）时，中点两侧内容按位移落位 |
| D5 | PiP：被搬来的未覆盖源像素 `outC = 0` 且 RGB 清零，下层可透出 |
| D6 | 右片段 opacity 0.5 只衰减取自右层的覆盖率，RGB 不变 |
| D7 | `upperTrackPushAdmitted` 对非最底轨 push 为 true、最底轨为 false；传入 `isPushTransition: true` 不抛；上层 slide 仍抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` |
| D8 | 非法尺寸、越界 progress、未知 direction、缓冲长度不符 fail-closed |

### 5.2 SDK 端到端（Linux 本地，监视器预览帧 vs 真实 `encodeS1` 导出解码前节目帧）

| 编号 | 断言 |
| --- | --- |
| S1 | 上层 PiP push，未覆盖区域露出下层，预览与导出逐字节一致 |
| S2 | 四方向 × 早/中/晚：预览与导出逐字节一致；与单轨 push 的取侧和源坐标一致，位移为偶数 |
| S3 | 上层全画幅 push 与单轨 push 取侧一致；预览与导出逐字节一致 |
| S4 | 上层 PiP push + G15 非黑不透明背景，空隙露出下层与背景 |
| S5 | 上层右片段 opacity 0.5，入画侧覆盖率衰减，下层透出，预览与导出一致 |
| S6 | 三轨叠放顺序保持；G17 上层溶解与 G18 上层 wipe 零回退 |
| S7 | 上层 slide / zoom 仍两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` |
| S8 | 最底轨 push + 上层 PiP 零回退；节目音频 PCM 不变 |

---

## 6. 全局红线

- 零 C++、零 UI、不改 schema v9、不改冻结测试、不改 `remainingAcceptance`。
- 纯 Dart 新增文件零 `dart:io` / `dart:ffi` / `package:flutter/`。
- 不把字幕烧进预览或 MP4。
- 不宣称预览与导出整体已一致，不宣称六端真机验收。
- 不合入 `main`，不 force-push。规划提交留在本地分支，待四家互审。

---

## 7. 自审清单

- [x] 已对照 `8a4ee61f` 实码核对 `render_push_frame` 位移与取样规则、准入参数、隔离采样已包含 push 效果类型。
- [x] 已列出 G12 / G17 / G18 中把上层 push 当作拒绝的测试，编码时必须改写，避免把已放行行为继续断言为拒绝。
- [x] slide 坐标规则不同，本刀不放行。
- [x] 本提交零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `g19-upper-track-push-coverage-plan-20261218.md` | 全文新增（R1） | G18 已合入，上层 push 仍两侧同拒 | 起草上层 push 带覆盖率位移的纯文档规划，送四家互审 | 继续清零预览与导出一致性的剩余缺口 |
| 2026-12-18 | `g19-upper-track-push-coverage-plan-20261218.md` | §5 / §8（R2 编码记录） | 规划 4/4 过审，上层 push 仍两侧同拒 | 按 4/4 过审规划在独立工作区 `jiujiu/pec-g19-upper-track-push-code-20261218` 以基线 **`8a4ee61f`** 先红后绿 TDD 实现：新增纯 Dart `s5_upper_push_layer.dart`（`isPushTransitionPoint`、`pushSourceForPixel`、`composePushCoverageLayer`，按 native `render_push_frame` 的偶数位移与源坐标规则搬运 RGB 与覆盖率，右层覆盖率乘右片段 opacity，`outC==0` 清零 RGB，两侧源坐标均越界时 fail-closed 抛 `UNSUPPORTED_EDIT_TECHNIQUE`），`studio_document.dart` +1 行导出，`s5_multitrack_admission.dart` 新增 `isPushTransition` 放行参数与 `upperTrackPushAdmitted`，`s1_native_cpu_frame_source.dart` 在 G18 上层 wipe 分支后新增上层 push 分支；按规划改写 G12 / G17 S6 / G18 S7 中把上层 push 当作拒绝的断言（push 改为准入并核对预览 == 导出，slide / zoom 仍两侧同拒）。RED：文档层测试因符号缺失加载失败；SDK S1–S8 均因 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` 失败。GREEN（仅云端 Linux CPU 本地验证）：`dart analyze` 9 个文件 No issues found；`rg` 禁词 0 命中；零 C++ 改动；文档层 G19 8/8、G18 8/8、G17 8/8、G12 7/7（合计 31/31）；SDK G19 9/9（S1–S8 加 S2b）、G18 8/8、G17 8/8、G12 7/7（合计 32/32）。**S2 源坐标核对（如实记录）**：纯色素材只能区分取侧，故新增带状图案素材用例 S2b（四方向 × 早/中/晚）。初版 S2b 沿用纯色用例对单轨参照的颜色差上界（水平 Δ≤2），实测 `pattern left frame 12` 最大 Δ=50 而失败。逐像素排查结论：不是位移或源坐标错误——四方向 × 3 帧共 12 组中，上层 push、单轨 push 的每个像素图案类别都与按 native 规则计算的解析期望完全一致（不一致像素 0），所有行、列的带边位置完全一致（空间偏移 0 px），预览与真实 `encodeS1` 导出逐字节一致。Δ=50 出现在饱和色带（品红、黄、黑带）内部及其水平边缘上下各 2 行，是单轨 `render_push_frame` 额外经过 RGBA→YUV420→RGBA 往返、4:2:0 色度在水平带边缘上下方向串色所致，类别不变。因此 S2b 改为逐像素比较图案类别（上层 vs 解析期望、单轨 vs 解析期望、上层 vs 单轨，均要求 0 不一致），不再对图案素材套用纯色素材的颜色差上界；纯色 S2/S3 仍保留原颜色差上界。**单轨参照色差（纯色素材）**：水平方向（left/right）最大 Δ=2，垂直方向（up/down）最大 Δ=40，S3（right）Δ=2，与 G18 相同。S2b 从 S2 拆为独立用例，因为合并后 S2 单独运行约 26 秒，接近默认 30 秒超时，曾在四文件并行联跑时出现一次超时（伴随 `PREVIEW_SUPERSEDED`）；拆分后 S2 约 13 秒、S2b 约 14 秒，默认并行联跑连续两次 32/32。预览与导出整体仍未一致。 | 啾啾 PEC G19 编码 |
