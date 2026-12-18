# PEC G23 纯文档规划：多视频轨非最底可见轨「时钟擦除 clockWipe（clockWipeTransition）」带覆盖率硬边扇形选侧，预览 == 真实 encodeS1 导出（2026-12-19 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：任务下发时主线 `/workspace/agent-foundation-20261125` 的 `feat/studio-foundation-20261125` 为 **`6da64dfb`**（已合入 PEC G22 `418e0922`）；起草过程中主线前进到 **`0460ee99`**（合入美术设计 P0 UI Batch 18 `624911e5`）。本规划工作区 `/workspace/studio-pec-g23-plan-20261219` 从该主线克隆，`HEAD = 0460ee99`。已核对 `git diff --stat 6da64dfb 0460ee99` 只含美术 P0 UI Batch 18 的 3 个文件（`packages/studio_editor_ui/` 与其规划文档），`packages/studio_document`、`packages/studio_sdk`、`native/` 与 `docs/studio/preview-export-consistency/` 在两者之间**零差异**，因此本文引用的 PEC 实码与行号对 `6da64dfb` 与 `0460ee99` 同样成立。编码阶段以届时最新主线为准并重新核对行号。
> **工作区 / 分支**：`/workspace/studio-pec-g23-plan-20261219` · `jiujiu/pec-g23-upper-track-clock-wipe-plan-20261219`（`remote.origin.pushurl = DISABLED`）。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批只让多视频轨中**非最底可见轨**上的**时钟擦除 `studio.fx/clockWipeTransition`** 按与单轨 clockWipe 完全相同的硬边 12 点起始极角扇形选侧规则，逐像素从左 / 右隔离单片段覆盖率层中取一侧（入画侧覆盖率乘右片段 opacity），作为图层参与 G12 线性光叠加。非最底可见轨上的 **zoom** 继续在预览与导出两侧以 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` 拒绝；非最底可见轨上的 **lumaWipe** 仍被拒绝，但按 G22 R2 实测，其实际错误码是 **`REF_NOT_FOUND`**（路径 `/effects`），不是 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（原因见 §1.4）。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收；不改 C++、UI、音频、字幕、跨端、schema v9 与冻结测试。

---

## 1. 背景与当前缺口（逐项对照 `0460ee99` 实码）

### 1.1 已实现、不再列为缺口

| 编号 | 已实现项 | 证据 |
| --- | --- | --- |
| G10 | 单轨 / 最底可见轨时钟擦除 `studio.fx/clockWipeTransition@1.0.0`（`clock_wipe_transition.dart`、native `render_clock_wipe_frame`） | `clock-wipe-transition-compositor-plan-20261218.md`，既有单轨路径 |
| G11 | 单轨 / 最底可见轨缩放 zoom `studio.fx/zoomTransition@1.0.0`（`zoom_transition.dart`、native `render_zoom_frame`） | `zoom-transition-compositor-plan-20261218.md`，既有单轨路径 |
| G12 | 多视频轨线性光 source-over、transform/crop 覆盖率 alpha（PiP 露出下层） | `70b66b03` |
| G17 | 非最底可见轨交叉溶解：两侧隔离单片段覆盖率采样 + 纯 Dart 带覆盖率溶解合成 | `3cabf7d4` |
| G18 | 非最底可见轨方向擦除 wipe：同一隔离采样 + 硬边选侧，保留被选一侧覆盖率 | `f39fdb74` |
| G19 | 非最底可见轨推入 push | `43521c09` |
| G20 | 非最底可见轨滑动 slide | `396f596d` |
| G21 | 非最底可见轨闪色 dipToColor：两段预乘 BT.709 线性光闪色 | 已合入主线 |
| G22 | 非最底可见轨圆形光圈 irisWipe：硬边圆形选侧，保留被选一侧覆盖率 | `418e0922`，已合入 `6da64dfb` |

### 1.2 剩余的上层转场类型（逐项核对）

`packages/studio_document/lib/s5_multitrack_admission.dart`（128 行）中 `admitMultiTrackLayerTransition` 现有 6 个放行参数：`isCrossDissolve`、`isWipeTransition`、`isPushTransition`、`isSlideTransition`、`isDipToColorTransition`、`isIrisWipeTransition`（默认均为 `false`），对应 `upperTrackDissolveAdmitted` … `upperTrackIrisWipeAdmitted`。`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:382–392` 的准入调用只传这 6 项；上层分支依次为 G17 溶解（`:393`）、G18 wipe（`:477`）、G19 push（`:564`）、G20 slide（`:650`）、G21 dipToColor（`:737`）、G22 irisWipe（`:824`，分支在 `:903` 结束）。

因此单轨已支持、上层仍被拒绝的转场只剩三类：

| 类型 | 单轨纯 Dart 参考 | 单轨 CPU 实现 | 上层现状（预览与导出） | 与上层覆盖率路径的匹配度 |
| --- | --- | --- | --- | --- |
| **clockWipe** | `clockWipeSelectsIncoming(x, y, width, height, p, direction)`（`clock_wipe_transition.dart:61–90`） | `render_clock_wipe_frame`（`studio_media.cpp:1140` 起） | 两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（G22 S7 `:620–623`） | **硬边逐像素选侧**，与 G18 wipe / G22 irisWipe 同一结构，可直接复用「逐字节复制被选一侧 + 保留覆盖率」口径 |
| zoom | `zoomTransitionScales` / `zoomTransitionSampleCoords` / `zoomTransitionSampleLinearBilinear` / `zoomTransitionBlendPixelLinear`（`zoom_transition.dart:55–170`） | `render_zoom_frame`（`studio_media.cpp:1208` 起） | 两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（G12 / G17–G22 的拒绝示例） | **双线性重采样 + 线性光交叉溶解**：上层需同时对直线 RGB 与几何覆盖率做亚像素重采样，并在预乘覆盖率下做两侧混合；源外邻居按黑计入（`zoom_transition.dart:94–95` 注释），上层应改为按覆盖率 0 计入，语义需要单独设计 |
| lumaWipe | 有单轨实现 | `render_luma_wipe_frame`（`studio_media.cpp:712` 起） | 两侧同拒，但实际错误码为 `REF_NOT_FOUND`（见 §1.4） | 在到达多轨准入之前就已失败，需先修正单轨副本的效果过滤，范围超出「只加一个上层分支」 |

**结论：G23 选 clockWipe。** 理由：它是剩余三类中唯一与 G22 irisWipe 同为「硬边逐像素选侧」的类型，单轨已有与 native 逐条一致的纯 Dart 判定函数 `clockWipeSelectsIncoming`，可以沿用 G22 已过审的实现结构与 YUV420p 色度带口径，零 C++ 改动；zoom 需要新的覆盖率重采样与混合设计，lumaWipe 需要先修副本过滤，均另起切片更稳妥。

### 1.3 本批选中的真实缺口

1. **非最底可见轨上的 clockWipe 仍被拒绝。** 上层 clockWipe 采样点 `point.clockWipe != null` 且 `point.secondary != null`，在准入调用中 6 个放行参数全为 false，落入默认分支，抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。预览与 `encodeS1` 共用 `S1NativeCpuFrameSource`。
2. **覆盖率入口对转场只输出不透明帧。** `native/studio_media/src/studio_media.cpp:1946` 注释「Bottom-track transition: opaque C = 255」，clockWipe 分支 `:1957` 调 `render_clock_wipe_frame(..., 65536, second_opacity, ...)`。上层 clockWipe 不能直接用该输出。无 `second` 的单片段采样输出直线 RGB + 几何覆盖率 C。G17–G22 的隔离两侧采样复用这一点。
3. **单轨 clockWipe 的语义：硬边 12 点起始极角扇形，逐像素选一侧，输出不透明。**
   - **注册与参数**：`clockWipeTransitionEffectType = 'studio.fx/clockWipeTransition'`（`clock_wipe_transition.dart:20`），`pluginVersion = '1.0.0'`（`:21`），`requiredFeature = 'studio.craft.clock-wipe-transition.v1'`（`:22–23`）。序列自有效果插件，不是 `Transition.kind`。参数为封闭集合 `{sequenceId, trackId, leftClipId, rightClipId, cut, before, after, direction}`（`requireClosedClockWipeParameters`，`:92–107`）。唯一可变几何参数是 `direction ∈ {'clockwise', 'counterClockwise'}`（`clockWipeTransitionDirections`，`:25–27`），默认 `'clockwise'`（`:29`）；非法 direction 抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`requireValidClockWipeDirection`，`:52–57`）。**没有 softness / feather / startAngle 参数**：零羽化、零平移（文件头注释 `:17–19`）。
   - **进度**：`p = clamp((t - (cut - before)) / (before + after), 0, 1)`（`clockWipeTransitionProgress`，`:47–48`，复用 `lumaWipeProgress`）。采样点 `TimelineVideoPoint.clockWipe`（构造参数第 16 位，`timeline_graph.dart:28`；字段 `:45`）为 `ClockWipeTransitionSample{progress: Q, direction}`（`clock_wipe_transition.dart:284–292`）；`timeline_graph.dart:820–853` 在 `cut - before <= t < cut + after` 内返回左片段点，`secondary` 为右片段点，`opacityQ16` 与 `transform2d` 取左片段，`direction` 经 `requireValidClockWipeDirection` 校验。
   - **选侧规则**（纯 Dart 参考 `clockWipeSelectsIncoming`，`:61–90`；native `render_clock_wipe_frame`，`studio_media.cpp:1140–1189`，二者逐条一致）：
     - `direction` 非法、`p` 非有限或不在 `[0, 1]`、尺寸非正 → `UNSUPPORTED_EDIT_TECHNIQUE`；
     - `p <= 0` 返回 false（出画 A）；`p >= 1` 返回 true（入画 B）；
     - `cx = W * 0.5`，`cy = H * 0.5`；像素中心 `dx = (x + 0.5) - cx`，`dy = (y + 0.5) - cy`；
     - `clockwise`：`theta = atan2(dx, -dy)`；`counterClockwise`：`theta = atan2(-dx, -dy)`；`theta < 0` 时加 `2π`（`kTwoPi = 6.28318530717958647692`），`theta >= 2π` 时归 0。即 **12 点方向为 0，顺时针（或逆时针镜像）增大**；
     - 像素中心恰为画布中心（`dx == 0 && dy == 0`，只在宽高均为奇数时出现）时 `theta = 0`；
     - `sweep = p * 2π`；**`theta < sweep` 取入画 B，否则取 A**。**边界相等 `theta == sweep` 归 A（出画侧）**，两种 direction 相同，必须原样保留；
     - **硬边、零抗锯齿**：每个像素只取一侧，不做两侧混合。
   - **native 渲染** `render_clock_wipe_frame`：
     - 两侧尺寸不同 → `DISSOLVE_SOURCE_MISMATCH`（`:1141–1142`）；
     - `clock.p <= 0.0` 直接 `render_opacity_frame(dst, a, opacity_a, ..., ta)`；`clock.p >= 1.0` 直接渲染右片段 `opacity_b`（`:1143–1144`）；
     - 其余进度：以 `linear_capture` 取两侧已合成到黑底的场景线性 BT.709 缓冲 `left` / `right`（`:1145–1147`），逐像素按上述规则选一侧，再按 BT.709 编码并 `lround` 夹到 `[0, 255]`，**输出 alpha 恒为 255**，随后 RGBA→YUV420P（BT.709，`SWS_BILINEAR`）。因为是选侧而非混合，**clockWipe 本身不做跨侧颜色混合**。
   - 覆盖率入口把左片段 opacity 固定为 `65536`（`:1957`），左片段 opacity 由叠层以 `point.opacityQ16` 施加一次；右片段 `opacity_b = second_opacity`。
4. **采样与隔离信息齐全。** `projectJsonWithIsolatedTransitionLeg` 所在文件已把 `studio.fx/clockWipeTransition`、`clockWipeTransition`、`clock_wipe_transition` 列入转场效果类型集合（`s5_upper_dissolve_layer.dart:27–29`），并把 `studio.craft.clock-wipe-transition.v1` 列入特性映射（`:42`）；`projectJsonWithSingleVideoTrack` 按 `trackId` 过滤其他轨的 clockWipe（`s5_video_track_stack.dart:301`），并在该轨无 clockWipe 时去掉 requiredFeature（`:229–236`）。`isCrossDissolvePoint` 已排除 `clockWipe != null`（`s5_upper_dissolve_layer.dart:63`）。

**结论**：G23 = 在非最底可见轨的 clockWipe 窗口内，复用 G17–G22 的两侧隔离单片段覆盖率采样；逐像素按 `clockWipeSelectsIncoming` 同一规则从左层或右层**逐字节复制**直线 RGB 与几何覆盖率 C（入画侧覆盖率乘右片段 opacity，结果 `C = 0` 时 RGB 清零，与 G22 `composeIrisWipeCoverageLayer` 同口径）；输出图层以 `opacityQ16: point.opacityQ16` 交给 G12 叠层一次。零 C++ 改动。

### 1.4 lumaWipe 在上层的实际拒绝路径（按实码核对，不粉饰）

`projectJsonWithSingleVideoTrack` 在构造每条视频轨的单轨副本时，会丢弃其他视频轨上的序列自有转场效果，但只列举了 push / slide / wipe / dipToColor / irisWipe / clockWipe / zoom（`s5_video_track_stack.dart:296–302`），**没有列举 `studio.fx/lumaWipe`**。因此当上层轨带 lumaWipe 时，另一条视频轨的单轨副本仍保留该 lumaWipe，而其左 / 右片段已被移除；`luma_wipe.dart:383–387` 在左 / 右片段或轨道查不到时以路径 `/effects` 记 `REF_NOT_FOUND`，`ProjectDocument.fromJson` 在构造采样文档时即失败。这发生在 `admitMultiTrackLayerTransition` 之前，所以 lumaWipe 仍被拒绝，但错误码是 `REF_NOT_FOUND` 而不是 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。G22 R2 的 S7 实测记录与此一致（`REF_NOT_FOUND at /effects`）。G23 不改动该路径，只如实记录。

### 1.5 其余仍存在的 PEC 缺口（记录，不在本刀）

- 非最底可见轨上的 zoom（覆盖率重采样 + 预乘覆盖率混合）与 lumaWipe（先需修正单轨副本过滤）——G23 之后按类型另起切片；
- 静帧素材（PNG / WebP）自身 alpha 在转 YUV420P 时丢失，需 native 改动；
- `mask` 效果仍为 `UNSUPPORTED_EDIT_TECHNIQUE`；视频轨无 `blendMode`；
- 倒放 / 定格受 schema v9 `TimeMap` 限制。

---

## 2. 目标与数学契约

### 2.1 准入

多轨叠加中，某可见视频轨 `point.secondary != null`：

- 该轨是最底可见轨 → 行为不变（clockWipe 作为不透明层，走 native `render_clock_wipe_frame`）；
- 非最底可见轨，且 `isCrossDissolvePoint` / `isWipeTransitionPoint` / `isPushTransitionPoint` / `isSlideTransitionPoint` / `isDipToColorTransitionPoint` / `isIrisWipeTransitionPoint` → G17–G22 路径，不变；
- 非最底可见轨，且 `isClockWipeTransitionPoint(point)`（`point.secondary != null && point.clockWipe != null`）→ **G23 新路径**；
- 非最底可见轨，zoom → 继续抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`（两侧同拒）；
- 非最底可见轨，lumaWipe → 仍被拒绝，实际错误码 `REF_NOT_FOUND`（§1.4），G23 不改。

新路径要求 `previewLayerDocumentAt` 可用；缺失时 fail-closed 抛 `S5_TRACK_STACK_ADAPTER_UNAVAILABLE`，不得退回不透明采样。
两侧图层尺寸不同 → 抛 `DISSOLVE_SOURCE_MISMATCH`（与 native `render_clock_wipe_frame:1141–1142` 同码）。
`direction` 非法或 `progress` 非法 → `UNSUPPORTED_EDIT_TECHNIQUE`（文档准入已先行校验，此处为防御）。

### 2.2 两侧单片段覆盖率采样（直接复用 G17，不改 G17–G22 逻辑）

对出画点 `a = point`、入画点 `b = point.secondary!`，分别调用 `projectJsonWithIsolatedTransitionLeg`，再 `previewLayerDocumentAt` 取得源尺寸的直线 RGB + C。尺寸不等于序列画布时按现有叠层规则 `fitProgramRgbaIntoOutput(..., padAlpha: 0)` 适配，与 G22 上层分支相同。尺寸校验同 G22（适配后仍不等于输出尺寸或缓冲长度不符 → `S5_TRACK_STACK_SIZE_MISMATCH`）。**扇形角度在输出画布坐标上计算**（与单轨在输出帧尺寸上计算一致）。

### 2.3 带覆盖率的 clockWipe 合成（纯 Dart，新增参考函数 `composeClockWipeCoverageLayer`）

输入画布 `width`、`height`，左层 `left`、右层 `right`（RGBA8，alpha 为几何覆盖率 C），`progress`（`point.clockWipe!.progress` 化为 double），`direction`（`point.clockWipe!.direction`），`rightOpacityQ16`（`b.opacityQ16`）。记 `oR = clamp(rightOpacityQ16, 0, 65536) / 65536`。

1. 校验：`width < 1 || height < 1` → `FRAME_SIZE_LIMIT`；缓冲长度不等于 `width * height * 4` → `S5_TRACK_STACK_SIZE_MISMATCH`；`progress` 非有限或不在 `[0, 1]` → `UNSUPPORTED_EDIT_TECHNIQUE`；`direction` 经 `requireValidClockWipeDirection` 校验。
2. **`p == 0`**：逐字节复制左层（RGB 与 C），与普通上层出画片段覆盖率层完全一致。
3. **`p == 1`**：右层 RGB 不变，覆盖率 `round(C_R * oR)` 夹到 `[0, 255]`（`oR = 1` 时逐字节等于右层）；结果覆盖率为 0 的像素 RGB 清零。
4. **`0 < p < 1`**：对每个像素 `(x, y)`，`incoming = clockWipeSelectsIncoming(x, y, width, height, progress, direction)`（直接调用既有纯 Dart 参考函数，不另写一份几何，保证与 native 同一规则，含 `theta == sweep` 归 A）：
   - `!incoming`：`outC = C_L`；`outC == 0` 时 RGB 清零，否则 RGB 逐字节复制左层；
   - `incoming`：`outC = round(C_R * oR)` 夹到 `[0, 255]`；`outC == 0` 时 RGB 清零，否则 RGB 逐字节复制右层。
5. 输出图层以 `(rgba: out, opacityQ16: point.opacityQ16)` 加入 `layers`，左片段 opacity 由 G12 叠层施加一次，与 G17–G22 一致。

实现结构与 `packages/studio_document/lib/s5_upper_iris_wipe_layer.dart`（108 行）逐段对应，只把 `irisWipeSelectsIncoming` / `requireValidIrisWipeMode` / `mode` 换成 `clockWipeSelectsIncoming` / `requireValidClockWipeDirection` / `direction`。

**为什么不做颜色混合**：单轨 native 对 clockWipe 是逐像素选侧后直接编码被选一侧的线性值，不跨侧插值；上层逐字节复制被选一侧的直线 RGB，满幅且 opacity = 1 时与单轨一致。选侧发生在**输出画布**坐标，transform / crop 造成的 PiP 形状随各侧自身覆盖率一起被选中，不做额外几何变换。

### 2.4 方案比较：上层 clockWipe 的选侧与覆盖率口径

| 方案 | 做法 | 分析 | 结论 |
| --- | --- | --- | --- |
| 方案甲 | 硬边选侧，输出被选一侧的直线 RGB 与覆盖率（入画侧乘 `oR`） | 与单轨硬边选侧逐像素同规则；PiP 未覆盖处保留被选一侧的 `C = 0`，透出下层；与 G18 / G22 同口径，端点连续 | **采用** |
| 方案乙 | 给扇形边界加抗锯齿 / 羽化，在边缘像素混合两侧 | 实码无 softness / feather，native 零抗锯齿；引入会让满幅结果偏离单轨 | 否决 |
| 方案丙 | 照搬单轨黑底，输出 C = 255 | 上层黑底不透明，盖住下层，PiP 失效 | 否决 |

### 2.5 与单轨参照的差异（如实记录，不预先宣称逐字节一致）

契约是**预览与真实 `encodeS1` 导出逐字节一致**。与单轨 clockWipe 参照比较时：

1. **满幅、无 transform/crop、两侧 opacity = 1、下层为黑**：上层结果应与单轨一致。扇形边界是硬边，经 YUV420 4:2:0 色度抽样后边界附近会出现色度串色带（G22 S2 在 irisWipe 圆边实测到 2 px 带内最大通道差最高 228），因此比较按 §2.6 的色度带口径判定，不写「整帧原始 RGB 0 差」。
2. **左片段 opacity < 1**：单轨在被选为左片段的像素上把线性值乘 opacity（向黑衰减）；多轨叠层在转场结果之后以左片段 `opacityQ16` 整层施加一次。下层为黑时等价；下层非黑时上层被选为左片段的像素以左 opacity 叠在下层之上。与 G17–G22「左 opacity 由叠层施加一次」口径一致，本刀不另改。
3. **右片段 opacity < 1**：单轨把被选为右片段的像素线性值乘 `opacity_b`（向黑衰减）；上层把右片段覆盖率乘 `oR`（透出下层）。下层为黑时等价。跨过窗口末端进入普通右片段时可能出现既有的不连续，如实记录。
4. **PiP（transform / crop 使部分像素 C < 255）**：单轨未覆盖处是黑；上层被选一侧若未覆盖则透出下层。
5. 部分覆盖的边缘像素（`0 < C < 255`）随被选一侧原样保留，不做跨侧平均。
6. **偶数 / 奇数尺寸**：宽高均为奇数时，画布中心落在中心像素中心，`dx = dy = 0`，`theta = 0`，该像素在任意 `p > 0` 取 B（`0 < sweep`）；宽或高为偶数时没有像素中心恰在画布中心。`counterClockwise` 是 `clockwise` 关于竖直中线的水平镜像。上层与单轨同一规则，测试需覆盖至少一种奇数尺寸。
7. **特殊进度**：`p = 0.25 / 0.5 / 0.75` 时 `sweep = π/2 / π / 3π/2`，边界分别落在 3 点 / 6 点 / 9 点方向（逆时针时为 9 点 / 6 点 / 3 点）。边界线上的像素按 `theta < sweep` 归 A。浮点 `atan2` 在轴向上的结果可能有极小误差，上层与单轨调用同一判定，且比较一律以 `clockWipeSelectsIncoming` 为准，不自行重算角度。

### 2.6 H.264 YUV420p 色度带与容差口径（沿用 G22 实测结论）

- **预览 == 导出**是硬契约：同一工程、同一帧，监视器预览帧与真实 `encodeS1` 导出的解码前节目帧**逐字节一致**，不放宽容差。
- **与单轨参照的比较**经过节目帧输出，硬边两侧颜色不同，4:2:0 色度在边界附近串色。G23 采用 G22 S2 的判定方式：
  1. 像素「靠近边界」定义为：在其 2 px 邻域（`dx, dy ∈ [-2, 2]`，裁到画布内）内存在 `clockWipeSelectsIncoming` 结果不同的像素；
  2. 2 px 带**以外**，上层输出的选侧分类必须逐像素等于 `clockWipeSelectsIncoming`；上层与单轨参照的选侧分类差异像素数必须为 **0**；
  3. 2 px 带以外的内部像素，上层与单轨参照的最大通道差 **≤ 3**；
  4. 带内差值与带内分类差异只**如实记录**，不作为失败条件，也不宣称整帧 0 差。
- 该口径比逐像素原始比较弱，规划与编码记录都要写明这一点，交审核确认。

---

## 3. 方案选型（工程落点）

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| 方案 A | 改 native 覆盖率入口，让有 `second` 的 clockWipe 输出几何覆盖率 | 触及 C++ 与冻结的底层转场行为；回归面大 | 否决 |
| 方案 B | 把上层 clockWipe 当作不透明整帧交给叠层，或继续两侧同拒 | 前者以黑底盖住下层；后者保留缺口 | 否决 |
| 方案 C（采用） | 复用 G17 隔离采样，新增纯 Dart Web-safe `packages/studio_document/lib/s5_upper_clock_wipe_layer.dart`（`isClockWipeTransitionPoint`、`clockWipeSampleProgressAsDouble`、`composeClockWipeCoverageLayer`，内部调用 `clockWipeSelectsIncoming`）；在 `s5_multitrack_admission.dart` 新增 `isClockWipeTransition = false` 放行参数与 `upperTrackClockWipeAdmitted`；在 `s1_native_cpu_frame_source.dart` 的 G22 上层 irisWipe 分支之后接入上层 clockWipe 分支。零 `native/` 改动 | 预览与导出同一帧源；几何、端点与边界归属与单轨同一函数 | 采用 |

---

## 4. 编码阶段文件清单（TDD 先红后绿）

### 4.0 编码基线依赖

- G22 已合入主线（`6da64dfb`），G23 无未合入的前置依赖。编码基于届时最新主线，开工时重新核对本文行号。
- 使用独立工作区与独立分支，不改 `/workspace/agent-foundation-20261125`，不推送；完成后送四家代码互审，由啾啾核验合入 `feat/studio-foundation-20261125`。

### 4.1 文件

1. 新增 `packages/studio_document/lib/s5_upper_clock_wipe_layer.dart`：`isClockWipeTransitionPoint`、`clockWipeSampleProgressAsDouble`、`composeClockWipeCoverageLayer`。只用 `dart:typed_data` 与既有纯 Dart 模块（`clock_wipe_transition.dart` 的 `clockWipeSelectsIncoming` / `requireValidClockWipeDirection` / `ClockWipeTransitionSample`、`timeline_graph.dart` 的 `TimelineVideoPoint`），零 `dart:io` / `dart:ffi` / `package:flutter/`。
2. `packages/studio_document/lib/studio_document.dart`：新增 1 行 `export 's5_upper_clock_wipe_layer.dart';`（现有 S5 导出行在 `:74–82`）。合入时保留 dissolve / wipe / push / slide / dipToColor / irisWipe 及字幕等全部已有导出行。
3. `packages/studio_document/lib/s5_multitrack_admission.dart`：新增 `bool isClockWipeTransition = false` 放行参数（函数体内 `if (isClockWipeTransition) return;`）与 `upperTrackClockWipeAdmitted({required visibleVideoTracks, required trackId, required isClockWipeTransition})`（`isClockWipeTransition && !isBottomVisibleVideoTrack(...)`）；默认参数行为不变。
4. `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`：准入调用（`:382–392`）新增 `isClockWipeTransition: isClockWipeTransitionPoint(point)`；在 G22 上层 irisWipe 分支（`:818–903`）之后、普通单片段采样（`:905` 起）之前新增上层 clockWipe 分支（隔离采样、尺寸校验、画布适配与 G22 相同，调用 `composeClockWipeCoverageLayer(..., progress: clockWipeSampleProgressAsDouble(point.clockWipe!), direction: point.clockWipe!.direction, rightOpacityQ16: rightPoint.opacityQ16)`，以 `opacityQ16: point.opacityQ16` 加入 `layers` 后 `continue`）。
5. 新增文档层测试 `packages/studio_document/test/preview_export_consistency/g23_upper_track_clock_wipe_layer_20261219_test.dart`。
6. 新增 SDK 测试 `packages/studio_sdk/test/preview_export_consistency/g23_upper_track_clock_wipe_preview_export_20261219_test.dart`。
7. **既有拒绝断言复核**：已用 `rg` 核对 G12–G22 中引用 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` 的测试。
   - SDK 层 `g22_upper_track_iris_wipe_preview_export_20261218_test.dart:606–623` 的 S7 用 `SetClockWipeTransition` 在上层构造 clockWipe，并断言预览与导出两侧均以 `_unsupported`（`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`）拒绝。**G23 必须改写这一处**：上层 clockWipe 改为准入，并断言预览 == 导出；同用例中的上层 zoom 仍断言 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`，上层 lumaWipe 仍只记录实测拒绝码。这是对既有断言的行为变更，需在送审时单独说明。
   - 其余拒绝示例均为 zoom（G12 SDK「upper-track zoom refused…」、G17 S6、G18 S7、G19 S7、G20 S7、G21 S7）或默认参数的准入调用（文档层 G12、G18–G22 的 D7 类用例），不受影响。文档层 G18 D1、G22 D1 只用 clock 采样点断言其他判定函数为 false，不受影响。
   - 编码时逐一复跑确认；若发现遗漏，按「clockWipe 改为准入并核对预览 == 导出，zoom 仍拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`，lumaWipe 仍拒并如实记录 `REF_NOT_FOUND`」改写。

不改 `native/`、`packages/studio_editor_ui/`、音频、字幕、跨端、schema v9、`remainingAcceptance`、`docs/implementation/`。

---

## 5. TDD 测试矩阵

### 5.1 文档层（纯 Dart，Web-safe）`g23_upper_track_clock_wipe_layer_20261219_test.dart`

| 编号 | 断言 |
| --- | --- |
| D1 | `isClockWipeTransitionPoint` 仅在 `secondary != null` 且 `clockWipe != null` 时为 true；溶解 / wipe / push / slide / dipToColor / irisWipe / zoom / lumaWipe / 普通点为 false；`isCrossDissolvePoint`、`isIrisWipeTransitionPoint` 对 clockWipe 点为 false |
| D2 | `clockWipeSampleProgressAsDouble` 与 `Q` 比值一致；对 `clockwise` / `counterClockwise`、`p ∈ {0.1, 0.25, 0.5, 0.75, 0.9}`、偶数 `16×12` 与奇数 `15×11` 画布，合成结果的选侧逐像素等于 `clockWipeSelectsIncoming` |
| D3 | `p = 0` 输出逐字节等于左层（含 PiP 覆盖率）；`p = 1` 且右 opacity = 1 时逐字节等于右层；`p = 1` 且右 opacity = 0.5 时右层覆盖率乘 0.5、RGB 不变 |
| D4 | 镜像与象限：同一 `p` 下 `counterClockwise` 的选侧图是 `clockwise` 选侧图关于竖直中线的水平镜像；`clockwise`、`p = 0.25` 时右上象限内部取右层、其余象限内部取左层；`p = 0.5` 时上半部（12 点到 6 点顺时针一侧）取右层 |
| D5 | 边界归属：`p = 0.25 / 0.5 / 0.75` 时落在 3 点 / 6 点 / 9 点边界线上的像素（`theta == sweep`）归左层 A；若给定尺寸下不存在恰在边界线上的像素，则以与 `clockWipeSelectsIncoming` 逐像素比对代替并如实说明；被选像素 RGB 与覆盖率逐字节来自该侧 |
| D6 | PiP：左层某像素 `C_L = 0` 且被选为左 → 输出 `C = 0`、RGB 清零；右层某像素 `C_R = 0` 且被选为右 → 同理；右 opacity = 0.5 且 `C_R = 255` 被选为右 → `C = 128`；部分覆盖原样保留 |
| D7 | `upperTrackClockWipeAdmitted` 对非最底轨 clockWipe 为 true、最底轨为 false；传入 `isClockWipeTransition: true` 不抛；默认参数的上层转场仍抛 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；G17–G22 准入不变 |
| D8 | 非法尺寸、缓冲长度不符、越界或非有限 progress、非法 direction（非字符串、不在 `{'clockwise','counterClockwise'}`，含 G18/G22 测试夹具里出现过的 `'cw'`）fail-closed，错误码同 §2.3 |

### 5.2 SDK 端到端（Linux 本地，监视器预览帧 vs 真实 `encodeS1` 导出解码前节目帧，`--concurrency=1`）`g23_upper_track_clock_wipe_preview_export_20261219_test.dart`

| 编号 | 断言 |
| --- | --- |
| S1 | 上层 PiP clockWipe，`clockwise` 与 `counterClockwise` 各一，早 / 中 / 晚进度：预览与导出逐字节一致；扇形内 / 外被选侧与 `clockWipeSelectsIncoming` 一致；PiP 未覆盖处露出下层 |
| S2 | 上层满幅、opacity = 1，两种 direction 早 / 中 / 晚：预览与导出逐字节一致；与同一 clockWipe 在单轨渲染的结果按 §2.6 比较（2 px 带外选侧差异 0、内部最大通道差 ≤ 3，带内如实记录）；含一种奇数尺寸源素材（沿用 G22：`127×71` 源置于 `128×72` 节目画布；libx264 yuv420p 不支持奇数尺寸，奇数源用无损编码；SDK 层不构造奇数节目画布） |
| S3 | 选侧隔离：被选为左的像素改右片段素材结果不变；被选为右的像素改左片段素材结果不变；预览与导出一致 |
| S4 | 上层 PiP clockWipe + G15 非黑不透明背景：未覆盖处露出下层与背景，预览与导出一致 |
| S5 | 上层左片段 opacity 0.5、右片段 opacity 0.5：预览与导出一致；与单轨参照的差异按 §2.5 第 2、3 条如实记录 |
| S6 | 三轨叠放顺序保持；G17 上层溶解、G18 上层 wipe、G19 上层 push、G20 上层 slide、G21 上层 dipToColor、G22 上层 irisWipe 零回退 |
| S7 | 上层 zoom 仍在预览与导出两侧以 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` 拒绝；上层 lumaWipe 探测并**如实记录**实测拒绝码（按 §1.4 预期为 `REF_NOT_FOUND`，若实测不同以实测为准记录，不改路径）；上层 clockWipe 准入且预览 == 导出；同步改写 G22 S7 的上层 clockWipe 断言（§4.1 第 7 条） |
| S8 | 最底轨 clockWipe + 上层 PiP 零回退；节目音频 PCM 在有 / 无上层 clockWipe 时不变 |

RED 预期：实现前文档层因缺少 `s5_upper_clock_wipe_layer.dart` / `upperTrackClockWipeAdmitted` / `isClockWipeTransition` 编译失败；SDK 层中上层 clockWipe 用例均为 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`。

回归：文档层 G12–G23 与 SDK 层 G17–G23 全量复跑；`rg -n "dart:io|dart:ffi|package:flutter/"` 扫描新增纯 Dart 文件 0 命中；`dart analyze` 无问题。

---

## 6. 全局红线

- 零 C++、零 UI、不改 schema v9、不改冻结测试、不改 `remainingAcceptance`、不改 `docs/implementation/`。
- 改动范围严格限于 `packages/studio_document/`、`packages/studio_sdk/` 与本规划文档；G22 S7 的既有断言改写属于 `packages/studio_sdk/test/`，须在送审时单独列出。
- 纯 Dart 新增文件零 `dart:io` / `dart:ffi` / `package:flutter/`。
- 不把字幕烧进预览或 MP4。
- 不宣称预览与导出整体已一致，不宣称六端真机验收；仅云端 Linux 本地 CPU SDK 验证。
- 不合入 `main`，不 force-push。规划提交留在本地分支，待四家互审。

---

## 7. 自审清单

- [x] 已对照实码核对 `clock_wipe_transition.dart` 的插件类型、版本、requiredFeature、参数封闭集合（只有 `direction`，无 softness / feather / startAngle）、进度公式与 `clockWipeSelectsIncoming` 几何（12 点起始、`atan2` 约定、`theta < sweep`、边界归 A、中心像素 `theta = 0`）。
- [x] 已对照 native `render_clock_wipe_frame`（`studio_media.cpp:1140–1189`）核对端点、中心、像素中心、角度归一、`theta < sweep`、零抗锯齿、黑底线性缓冲与 BT.709 编码、输出不透明、`DISSOLVE_SOURCE_MISMATCH`。
- [x] 已核对覆盖率入口在有 `second` 时输出不透明帧（`:1946`、clockWipe 分支 `:1957`）。
- [x] 已核对上层仍被拒绝的三类：clockWipe / zoom 为 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；lumaWipe 为 `REF_NOT_FOUND`（`s5_video_track_stack.dart:296–302` 未过滤 lumaWipe + `luma_wipe.dart:383–387`），与 G22 R2 实测一致。
- [x] 已选定 clockWipe，并说明 zoom 与 lumaWipe 不在本刀的原因。
- [x] 已写明基线：任务给定 `6da64dfb`，实际克隆 HEAD `0460ee99`，两者 PEC 相关文件零差异。
- [x] 已沿用 G22 的 YUV420p 2 px 色度带口径，预览 == 导出仍为逐字节一致。
- [x] 已核对既有拒绝断言：只有 G22 S7 把上层 clockWipe 当作拒绝示例，需改写。
- [x] 本提交零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `g23-upper-track-clock-wipe-coverage-plan-20261219.md` | 全文新增（R1） | G22 上层 irisWipe 已合入 `6da64dfb`；上层 clockWipe / zoom 两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`，上层 lumaWipe 两侧同拒但实码为 `REF_NOT_FOUND` | 基于主线 `0460ee99`（PEC 文件与 `6da64dfb` 零差异）起草上层 clockWipe 带覆盖率硬边扇形选侧的纯文档规划：逐像素按 `clockWipeSelectsIncoming` 同一规则（12 点起始、像素中心、`theta < sweep`、`theta == sweep` 归 A、clockwise / counterClockwise 镜像）从左 / 右隔离覆盖率层逐字节取一侧，入画侧覆盖率乘右片段 opacity；`p = 0` 复制左层、`p = 1` 取右层；采用方案 C（纯 Dart `s5_upper_clock_wipe_layer.dart` + 准入 + 帧源接入，零 native 改动）；沿用 G22 YUV420p 2 px 色度带口径；写明需改写 G22 S7 的上层 clockWipe 拒绝断言；送四家互审 | 继续清零预览与导出一致性的剩余缺口 |
| 2026-12-19 | `g23-upper-track-clock-wipe-coverage-plan-20261219.md` | 阶段 3/4 编码与实测记录（R2） | 纯文档规划 `a4d0f3ce` 获四家 4/4 通过，尚未落码 | 在独立工作区 `/workspace/studio-pec-g23-code-20261219`（分支 `jiujiu/pec-g23-upper-track-clock-wipe-code-20261219`，基线 `0460ee99`，`push=DISABLED`）按先红后绿 TDD 完成方案 C：新增纯 Dart Web-safe `packages/studio_document/lib/s5_upper_clock_wipe_layer.dart`（`isClockWipeTransitionPoint` / `clockWipeSampleProgressAsDouble` / `composeClockWipeCoverageLayer`，复用 `clockWipeSelectsIncoming`）、`studio_document.dart` +1 行导出、`s5_multitrack_admission.dart` 新增 `isClockWipeTransition` 与 `upperTrackClockWipeAdmitted`、`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart` 接入上层 clockWipe 分支；按 §4.1 第 7 条同步改写 `g22_upper_track_iris_wipe_preview_export_20261218_test.dart` S7（上层 clockWipe 改为准入且预览 == 导出，上层 zoom 仍拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`，上层 lumaWipe 仍拒并记录 `REF_NOT_FOUND`）。**RED**：文档层因缺失新符号与 `isClockWipeTransition` 参数编译失败；SDK 层 S1–S8 上层 clockWipe 均以 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED` 失败。**GREEN**（仅限云端 Linux CPU 本地验证，不宣称六端真机验收或预览与导出整体已一致）：`rg -n "dart:io|dart:ffi|package:flutter/"` 扫描 `s5_upper_clock_wipe_layer.dart` 与 `s5_multitrack_admission.dart` **0 命中**；`dart analyze` 全部 7 个新增/修改 Dart 文件 **No issues found!**；文档层 G23 **8/8** 通过、G12–G23 全量回归 **113/113** 通过（12 个测试文件全部 exit 0：G12 7/7、G13 10/10、G14 14/14、G15–G23 82/82）；SDK 层（`--concurrency=1`）G23 **8/8** 通过、G17–G23 全量回归 **58/58** 通过。实测细节：S2 `clockwise` 与 `counterClockwise` 对称，2 px 色度带外选侧差异均为 **0**、`interiorMaxDelta = 2`（≤ 3）；带内 `frame 12 (p=0.200)` `edgeBandMaxDelta = 209 / sideMismatchPixels = 40`、`frame 15 (p=0.500)` `edgeBandMaxDelta = 2 / sideMismatchPixels = 0`、`frame 18 (p=0.800)` `edgeBandMaxDelta = 209 / sideMismatchPixels = 44`；`127×71` 奇数源素材预览 == 导出逐字节一致；S5 左右 opacity 0.5 预览 == 导出逐字节一致（`maxDelta = 221` vs 单轨黑底参考，左选像素透出下层红色）；S7 上层 zoom 仍两侧同拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`，上层 lumaWipe 实测两侧均拒 `REF_NOT_FOUND`（`path=/effects`），与 §1.4 一致。 | 按四步流程完成 PEC G23 TDD 编码并提交本地待互审 |
