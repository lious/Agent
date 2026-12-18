# PEC G24 纯文档规划：先修正多轨单轨副本对 \`studio.fx/lumaWipe\` 的过滤，再让多视频轨非最底可见轨「亮度擦除 lumaWipe」按入画亮度权重带覆盖率混合，预览 == 真实 encodeS1 导出（2026-12-19 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：\`brainstorming\` + \`writing-plans\`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：主线 \`/workspace/agent-foundation-20261125\` 的 \`feat/studio-foundation-20261125\` 为 **\`f01e55a6\`**。本规划工作区 \`/workspace/studio-pec-g24-plan-20261219\` 从该主线克隆，分支 \`jiujiu/pec-g24-upper-track-plan-20261219\`（\`remote.origin.pushurl = DISABLED\`），随后本地合入尚未合入主线的 **PEC G23 代码 \`df15b076\`**（来自 \`/workspace/studio-pec-g23-code-20261219\`，分支 \`jiujiu/pec-g23-upper-track-clock-wipe-code-20261219\`），无冲突，得到本地合并提交 **\`0c224820\`**。本文引用的实码与行号均以 \`0c224820\`（即 \`f01e55a6\` + G23 \`df15b076\`）为准。
> **编码前置条件**：**G24 编码必须等 PEC G23（\`df15b076\`）经四家 4/4 互审并由啾啾合入 \`feat/studio-foundation-20261125\` 之后才能开始**，编码基线取届时最新主线并重新核对行号。G23 未合入前不得开码。
> **诚实口径**：**预览与导出整体仍然不一致。** 本批只做两件事：(1) 修正每条视频轨单轨副本未过滤其他轨 \`studio.fx/lumaWipe\` 的缺陷，使「最底可见轨 lumaWipe + 其他视频轨」不再以 \`REF_NOT_FOUND\` 失败；(2) 让非最底可见轨上的 lumaWipe 按与单轨 lumaWipe 相同的入画亮度权重，在预乘覆盖率下混合左右隔离覆盖率层。非最底可见轨上的 **zoom** 继续在预览与导出两侧以 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\` 拒绝。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收；不改 C++、UI、音频、字幕、跨端、schema v9 与冻结测试。

---

## 1. 背景与当前缺口（逐项对照 \`0c224820\` 实码）

### 1.1 已实现、不再列为缺口

| 编号 | 已实现项 | 证据 |
| --- | --- | --- |
| — | 单轨 / 最底可见轨亮度擦除 \`studio.fx/lumaWipe@1.0.0\`（\`luma_wipe.dart\`、native \`render_luma_wipe_frame\`） | 既有单轨路径 |
| G11 | 单轨 / 最底可见轨缩放 zoom \`studio.fx/zoomTransition@1.0.0\` | \`zoom-transition-compositor-plan-20261218.md\` |
| G12 | 多视频轨线性光 source-over、transform/crop 覆盖率 alpha | \`70b66b03\` |
| G17 | 非最底可见轨交叉溶解：两侧隔离单片段覆盖率采样 + 纯 Dart 预乘覆盖率混合 | \`3cabf7d4\` |
| G18–G21 | 非最底可见轨 wipe / push / slide / dipToColor | \`f39fdb74\` / \`43521c09\` / \`396f596d\` / 已合入 |
| G22 | 非最底可见轨 irisWipe | \`418e0922\` |
| G23 | 非最底可见轨 clockWipe | \`df15b076\`（**待 4/4 互审，未合入主线**） |

### 1.2 剩余的上层转场类型（逐项核对）

\`packages/studio_document/lib/s5_multitrack_admission.dart\`（144 行）中 \`admitMultiTrackLayerTransition\` 现有 7 个放行参数：\`isCrossDissolve\`、\`isWipeTransition\`、\`isPushTransition\`、\`isSlideTransition\`、\`isDipToColorTransition\`、\`isIrisWipeTransition\`、\`isClockWipeTransition\`（默认均为 \`false\`）。\`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:382–391\` 的准入调用只传这 7 项；上层分支依次为 G17 溶解（\`:393\`）、G18 wipe（\`:477\`）、G19 push（\`:564\`）、G20 slide（\`:650\`）、G21 dipToColor（\`:737\`）、G22 irisWipe（\`:824\`）、G23 clockWipe（\`:918\` 附近，至 \`:991\` 结束），其后是普通单片段采样。

单轨已支持、上层仍不可用的转场只剩两类：

| 类型 | 单轨纯 Dart 参考 | 单轨 CPU 实现 | 上层现状（预览与导出，实测） | 与上层覆盖率路径的匹配度 |
| --- | --- | --- | --- | --- |
| **lumaWipe** | \`lumaWipeWeight(p, r, g, b, softness, invert)\`（\`luma_wipe.dart\`） | \`render_luma_wipe_frame\`（\`studio_media.cpp:712–745\`） | 两侧同拒 **\`REF_NOT_FOUND\`**（\`path=/effects\`），在 \`ProjectDocument.fromJson(singleJson)\`（\`s1_native_cpu_frame_source.dart:370\`）即失败，到不了多轨准入 | 逐像素**按权重混合**，权重只取决于入画侧颜色、进度、softness、invert；混合结构与 G17 溶解（\`composeDissolveCoverageLayer\`）相同，只需把全局 mix 换成逐像素 w。前置条件是先修单轨副本过滤（§1.4） |
| zoom | \`zoomTransitionScales\` / \`zoomTransitionSampleCoords\` / \`zoomTransitionSampleLinearBilinear\`（\`zoom_transition.dart:55–120\`） | \`render_zoom_frame\`（\`studio_media.cpp:1208\` 起） | 两侧同拒 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\`（G23 S7 实测） | 双线性重采样 + 线性光交叉溶解：需同时对直线 RGB 与几何覆盖率做亚像素重采样，源外邻居按覆盖率 0 计入，属新的重采样语义设计，且缩放后 PiP 边缘覆盖率插值口径需单独论证 |

**结论：G24 选 lumaWipe（含前置的单轨副本过滤修正）。** 理由（基于代码证据）：

1. **两者都能在纯 Dart + \`studio_document\` / \`studio_sdk\` 内完成，零 native、零 schema 改动**；但 lumaWipe 在过滤修正后是「G17 溶解的逐像素权重版」：两侧隔离采样、尺寸校验、画布适配、预乘覆盖率混合、反预乘与 BT.709 编码全部复用 G17 已过审口径，新增的只有逐像素 \`w\` 的计算，而 \`lumaWipeWeight\` 已有与 native 同式的纯 Dart 实现。
2. **过滤修正本身修复一个更大的既有缺口**：实测「最底轨 lumaWipe + 上层 PiP」在 \`0c224820\` 上预览与导出**两侧同拒 \`REF_NOT_FOUND\`**（见 §1.4 探测），即只要工程里有第二条视频轨，最底轨的 lumaWipe 也无法渲染。修过滤后该场景两侧均成功渲染。
3. zoom 需要新设计覆盖率重采样与源外覆盖率口径，风险与篇幅更大，留作后续切片。

### 1.3 本批选中的真实缺口

1. **多轨单轨副本不过滤其他轨的 lumaWipe。** \`_keepEffectOnSingleVideoTrackCopy\`（\`s5_video_track_stack.dart:292–311\`）只列举 push / slide / wipe / dipToColor / irisWipe / clockWipe / zoom（\`:296–302\`），**没有 \`studio.fx/lumaWipe\`**；同时 requiredFeatures 清理只覆盖 push / slide / wipe / dipToColor / irisWipe / clockWipe / zoom（及 speedCurve），没有 \`studio.craft.luma-wipe.v1\`。
2. **非最底可见轨上的 lumaWipe 没有覆盖率合成路径。** 过滤修正后，上层 lumaWipe 采样点 \`point.lumaWipe != null\` 且 \`point.secondary != null\`，准入 7 个放行参数全为 false，落入默认分支抛 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\`。
3. **覆盖率入口对转场只输出不透明帧。** \`studio_media.cpp:1946\` 注释「Bottom-track transition: opaque C = 255」，lumaWipe 分支 \`:1963\` 调 \`render_luma_wipe_frame(..., 65536, second_opacity, ...)\`。上层 lumaWipe 不能直接用该输出；无 \`second\` 的单片段采样输出直线 RGB + 几何覆盖率 C，G17–G23 的隔离两侧采样复用这一点。

### 1.4 lumaWipe 在多轨下的实测拒绝路径（云端 Linux，\`0c224820\` 与仅加过滤修正的临时探测副本）

探测方式：复制 G23 SDK 测试夹具为临时探测文件（运行后已删除，未进入本提交），分别在 \`0c224820\` 与「仅在 \`_keepEffectOnSingleVideoTrackCopy\` 加入 \`studio.fx/lumaWipe\` 并在副本无 lumaWipe 时去掉 \`studio.craft.luma-wipe.v1\`」的临时副本上运行：

| 场景 | \`0c224820\` 现状 | 仅加过滤修正后 |
| --- | --- | --- |
| 单轨 lumaWipe | 预览 OK | 预览 OK |
| 最底轨 lumaWipe + 上层 PiP 红 | 预览与导出均拒 \`REF_NOT_FOUND\`（\`/effects\`） | 预览与导出均成功渲染（**本探测未比较二者字节**，编码阶段由 S6 断言逐字节一致） |
| 上层 lumaWipe + 最底轨普通片段 | 预览与导出均拒 \`REF_NOT_FOUND\`（\`/effects\`） | 预览与导出均拒 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\` |
| 上层 zoom | 拒 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\` | 同左 |

原因（实码）：上层轨带 lumaWipe 时，最底轨的单轨副本仍保留该 lumaWipe，而其左右片段已被移除；\`luma_wipe.dart:383–387\` 在左 / 右片段或轨道查不到时以路径 \`/effects\` 记 \`REF_NOT_FOUND\`。最底轨带 lumaWipe、上层轨有片段时，上层轨的单轨副本同理保留最底轨的 lumaWipe。\`requireAdmittedRequiredFeatures\`（\`luma_wipe.dart\`）要求 \`studio.craft.luma-wipe.v1\` 的存在与 lumaWipe 效果的存在一致，所以去掉其他轨 lumaWipe 后必须同步去掉该 requiredFeature，否则副本会以 \`UNSUPPORTED_EDIT_TECHNIQUE\` 失败。

另外，在临时副本上尝试复跑文档层与 SDK 层回归时进程被中止（\`Error: Aborted\`），**本规划没有过滤修正后的回归结果**；编码阶段必须完整复跑并如实记录。

### 1.5 单轨 lumaWipe 的语义（对照实码）

- **注册与参数**：\`lumaWipeEffectType = 'studio.fx/lumaWipe'\`，\`pluginVersion = '1.0.0'\`，\`lumaWipeRequiredFeature = 'studio.craft.luma-wipe.v1'\`。参数封闭集合 \`{sequenceId, trackId, leftClipId, rightClipId, cut, before, after, maskMode, maskAssetRef, softness, invert}\`；只有 \`maskMode = 'incomingLuma'\` 且 \`maskAssetRef = null\` 准入（\`assetLuma\` / \`assetAlpha\` → \`MASK_MEDIA_UNSUPPORTED\`）；\`softness ∈ [0.001, 0.5]\`；\`invert\` 为 bool。
- **进度**：\`p = clamp((t - (cut - before)) / (before + after), 0, 1)\`（\`lumaWipeProgress\`）。采样点 \`TimelineVideoPoint.lumaWipe\`（\`timeline_graph.dart:39\`）为 \`LumaWipeSample{progress: Q, softness, invert}\`（\`luma_wipe.dart:408\`）。
- **权重**（\`lumaWipeWeight\`，与 native \`:726–733\` 同式）：\`p <= 0\` 时 \`w = 0\`；\`p >= 1\` 时 \`w = 1\`；否则 \`m = 0.2126·R + 0.7152·G + 0.0722·B\`（入画侧**场景线性** RGB），\`invert\` 时 \`m = 1 - m\`，\`m\` 夹到 \`[0, 1]\`；\`threshold = 1 + softness - p·(1 + 2·softness)\`；\`w = smoothstep(threshold - softness, threshold + softness, m)\`。
- **native 渲染** \`render_luma_wipe_frame\`：两侧尺寸不同 → \`DISSOLVE_SOURCE_MISMATCH\`；\`left\` / \`right\` 由 \`render_opacity_frame(..., linear_capture)\` 取得，是**已合成到黑底**的场景线性 BT.709 缓冲，且**已乘各自 opacity**（左 \`opacity_a\`，右 \`opacity_b\`）；逐像素 \`rgb = (1 - w)·left + w·right\`，BT.709 编码后 \`lround\` 夹到 \`[0, 255]\`，输出 alpha 恒 255，再转 YUV420P。
- **对上层设计的直接含义**：
  1. 入画侧 luma 取自黑底合成结果，所以未覆盖处（黑）luma = 0；上层覆盖率层的未覆盖像素按黑底等价处理。
  2. 入画侧 luma 受**右片段 opacity** 影响（黑底上变暗），上层计算权重时须把入画黑底线性值乘 \`oR\`。
  3. 入画侧 luma **不受左片段 opacity 影响**（权重只看 right）；左片段 opacity 由叠层施加一次，与 G17–G23 一致。

### 1.6 其余仍存在的 PEC 缺口（记录，不在本刀）

- 非最底可见轨上的 zoom（覆盖率重采样 + 预乘覆盖率混合，源外邻居按覆盖率 0 计入）；
- 静帧素材（PNG / WebP）自身 alpha 在转 YUV420P 时丢失，需 native 改动；
- \`mask\` 效果仍为 \`UNSUPPORTED_EDIT_TECHNIQUE\`；视频轨无 \`blendMode\`；
- 倒放 / 定格受 schema v9 \`TimeMap\` 限制。

---

## 2. 目标与数学契约

### 2.1 单轨副本过滤修正

\`projectJsonWithSingleVideoTrack\`：
1. \`_keepEffectOnSingleVideoTrackCopy\` 的序列自有转场类型列表加入 \`studio.fx/lumaWipe\`：当 \`params['trackId'] != keptVideoTrackId\` 时丢弃。
2. 副本 \`effects\` 中不再有 \`studio.fx/lumaWipe\` 时，从 \`requiredFeatures\` 去掉 \`studio.craft.luma-wipe.v1\`（与其他类型同写法）。
3. 单视频轨工程不经过该副本路径，行为不变；保留轨自身的 lumaWipe 不受影响。

### 2.2 准入

多轨叠加中，某可见视频轨 \`point.secondary != null\`：
- 该轨是最底可见轨 → 行为不变（lumaWipe 作为不透明层，走 native \`render_luma_wipe_frame\`）；
- 非最底可见轨，且属于 G17–G23 已准入类型 → 不变；
- 非最底可见轨，且 \`isLumaWipeTransitionPoint(point)\`（\`point.secondary != null && point.lumaWipe != null\`）→ **G24 新路径**；
- 非最底可见轨，zoom → 继续抛 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\`。

新路径要求 \`previewLayerDocumentAt\` 可用；缺失时 fail-closed 抛 \`S5_TRACK_STACK_ADAPTER_UNAVAILABLE\`，不得退回不透明采样。两侧图层尺寸不同 → \`DISSOLVE_SOURCE_MISMATCH\`（与 native \`:713\` 同码）。

### 2.3 两侧单片段覆盖率采样（直接复用 G17，不改 G17–G23 逻辑）

对出画点 \`a = point\`、入画点 \`b = point.secondary!\`，分别 \`projectJsonWithIsolatedTransitionLeg\` 后由 \`previewLayerDocumentAt\` 取得源尺寸的直线 RGB + C。\`_sequenceTransitionEffectTypes\` 已含 \`'studio.fx/lumaWipe'\`（\`s5_upper_dissolve_layer.dart:9\`），隔离副本会移除本轨 lumaWipe。尺寸不等于序列画布时按 \`fitProgramRgbaIntoOutput(..., padAlpha: 0)\` 适配；适配后仍不等于输出尺寸或缓冲长度不符 → \`S5_TRACK_STACK_SIZE_MISMATCH\`。隔离采样把片段 opacity 固定为 1，右 opacity 由合成函数施加。

### 2.4 带覆盖率的 lumaWipe 合成（纯 Dart，新增 \`composeLumaWipeCoverageLayer\`）

输入 \`width\`、\`height\`，左层 \`left\`、右层 \`right\`（RGBA8，alpha 为几何覆盖率 C），\`progress\`、\`softness\`、\`invert\`（来自 \`point.lumaWipe!\`），\`rightOpacityQ16\`（\`b.opacityQ16\`）。记 \`oR = clamp(rightOpacityQ16, 0, 65536) / 65536\`，\`cL = C_L / 255\`，\`cR = C_R / 255\`。

1. 校验：\`width < 1 || height < 1\` → \`FRAME_SIZE_LIMIT\`；缓冲长度不等于 \`width * height * 4\` → \`S5_TRACK_STACK_SIZE_MISMATCH\`；\`progress\` 非有限或不在 \`[0, 1]\`、\`softness\` 非有限或不在 \`[0.001, 0.5]\` → \`UNSUPPORTED_EDIT_TECHNIQUE\`。
2. **\`p == 0\`**：逐字节复制左层（RGB 与 C）。
3. **\`p == 1\`**：右层 RGB 不变，覆盖率 \`round(C_R · oR)\` 夹到 \`[0, 255]\`；结果覆盖率为 0 的像素 RGB 清零。
4. **\`0 < p < 1\`**，逐像素：
   - 入画黑底线性值 \`B_c = decodeBt709(right_c) · cR · oR\`（未覆盖处 \`cR = 0\` → 黑，与 native 黑底一致）；
   - \`w = lumaWipeWeight(p: p, red: B_r, green: B_g, blue: B_b, softness: softness, invert: invert)\`（直接调用既有纯 Dart 函数）；
   - 预乘覆盖率混合（与 G17 \`composeDissolveCoverageLayer\` 同式，仅把全局 \`x\` 换成逐像素 \`w\`）：
     - \`L_c = decodeBt709(left_c) · cL\`，\`R_c = B_c\`；
     - \`C' = (1 - w) · cL + w · cR · oR\`；
     - \`M_c = (1 - w) · L_c + w · R_c\`；
     - \`C' <= 0\`：输出 RGBA 全 0；否则 \`outRGB_c = encodeBt709(M_c / C')\`，\`outC = round(C' · 255)\` 夹到 \`[0, 255]\`。
5. 输出图层以 \`(rgba: out, opacityQ16: point.opacityQ16)\` 加入 \`layers\`，左片段 opacity 由 G12 叠层施加一次。

**满幅、两侧 C = 255、opacity = 1 时**，上式退化为 \`M = (1 - w)·decode(left) + w·decode(right)\`，与 native 单轨逐像素同式；差异只来自 8 位量化与后续 YUV 转换。

### 2.5 方案比较：上层 lumaWipe 的权重与覆盖率口径

| 方案 | 做法 | 分析 | 结论 |
| --- | --- | --- | --- |
| 方案甲 | 权重用入画黑底线性值（含 \`cR\` 与 \`oR\`），按 G17 预乘覆盖率混合 | 满幅时与单轨同式；PiP 未覆盖处透出下层；端点连续 | **采用** |
| 方案乙 | 权重用入画直线 RGB（不乘覆盖率、不乘 \`oR\`） | PiP 未覆盖像素的残留 RGB 会改变权重；右 opacity < 1 时与单轨不一致 | 否决 |
| 方案丙 | 把 w 阈值化为硬边选侧，逐字节复制一侧 | 改变 lumaWipe 的 softness 渐变语义，满幅偏离单轨 | 否决 |
| 方案丁 | 照搬单轨黑底输出 C = 255 | 上层黑底不透明盖住下层 | 否决 |

### 2.6 与单轨参照的差异（如实记录）

契约是**预览与真实 \`encodeS1\` 导出逐字节一致**。与单轨 lumaWipe 参照比较时：
1. 满幅、无 transform/crop、两侧 opacity = 1、下层黑：应一致；lumaWipe 有 softness 渐变，不是硬边，预期不出现 G22/G23 那种硬边色度串色带，但仍按容差口径判定，不预先宣称整帧 0 差。
2. 左片段 opacity < 1：单轨在左贡献上乘 opacity（向黑）；上层由叠层施加，下层非黑时叠在下层之上。与 G17–G23 口径一致。
3. 右片段 opacity < 1：单轨把右贡献向黑衰减，同时改变权重用的入画 luma；上层把右覆盖率乘 \`oR\`（透出下层），权重同样用乘了 \`oR\` 的黑底入画值。下层为黑时等价。
4. PiP：单轨未覆盖处是黑；上层未覆盖处透出下层；未覆盖的入画像素 luma = 0，invert = true 时该处 \`m = 1\`，与单轨黑底一致。
5. 部分覆盖像素（\`0 < C < 255\`）：覆盖率层存的是直线 RGB，黑底等价线性值为 \`decode(RGB)·C/255\`；native 单轨黑底线性值由预乘插值直接得到，两者在部分覆盖边缘可能有 8 位量化级差异，如实记录。

### 2.7 容差口径

- **预览 == 导出**：硬契约，同一工程同一帧逐字节一致，不放宽容差。
- **与单轨参照**：满幅 opacity = 1 下层黑时，报告整帧最大通道差与平均差；判定阈值 **最大通道差 ≤ 3**（与 G23 内部像素口径一致）。若实测超出，如实记录并分析来源，不放宽阈值凑通过。lumaWipe 非硬边，不使用 2 px 色度带选侧口径。

---

## 3. 方案选型（工程落点）

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| 方案 A | 改 native 覆盖率入口，让有 \`second\` 的 lumaWipe 输出几何覆盖率 | 触及 C++ 与冻结底层行为，回归面大 | 否决 |
| 方案 B | 只修过滤，不加上层 lumaWipe 合成 | 修复最底轨 lumaWipe + 多轨，但上层 lumaWipe 仍拒 | 作为 G24 的第一步保留，但不单独成刀 |
| 方案 C（采用） | 过滤修正 + 新增纯 Dart Web-safe \`packages/studio_document/lib/s5_upper_luma_wipe_layer.dart\`（\`isLumaWipeTransitionPoint\`、\`lumaWipeSampleProgressAsDouble\`、\`composeLumaWipeCoverageLayer\`）+ \`s5_multitrack_admission.dart\` 新增 \`isLumaWipeTransition = false\` 与 \`upperTrackLumaWipeAdmitted\` + \`s1_native_cpu_frame_source.dart\` 在 G23 上层 clockWipe 分支之后接入上层 lumaWipe 分支 | 预览与导出同一帧源；零 native 改动 | 采用 |

---

## 4. 编码阶段文件清单（TDD 先红后绿）

### 4.0 编码基线依赖

- **必须等 G23 \`df15b076\` 合入 \`feat/studio-foundation-20261125\` 后开工**；基于届时最新主线，重新核对行号。
- 独立工作区与独立分支，不改 \`/workspace/agent-foundation-20261125\`，不推送；完成后送四家代码互审，由啾啾核验合入。

### 4.1 文件

1. \`packages/studio_document/lib/s5_video_track_stack.dart\`：§2.1 两处过滤修正。
2. 新增 \`packages/studio_document/lib/s5_upper_luma_wipe_layer.dart\`：\`isLumaWipeTransitionPoint\`、\`lumaWipeSampleProgressAsDouble\`、\`composeLumaWipeCoverageLayer\`。只用 \`dart:typed_data\` 与既有纯 Dart 模块（\`luma_wipe.dart\` 的 \`lumaWipeWeight\` / \`LumaWipeSample\`、\`timeline_graph.dart\`、BT.709 编解码），零 \`dart:io\` / \`dart:ffi\` / \`package:flutter/\`。
3. \`packages/studio_document/lib/studio_document.dart\`：新增 1 行 \`export 's5_upper_luma_wipe_layer.dart';\`，保留全部已有导出行。
4. \`packages/studio_document/lib/s5_multitrack_admission.dart\`：新增 \`bool isLumaWipeTransition = false\`（\`if (isLumaWipeTransition) return;\`）与 \`upperTrackLumaWipeAdmitted(...)\`。
5. \`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart\`：准入调用新增 \`isLumaWipeTransition: isLumaWipeTransitionPoint(point)\`；在 G23 上层 clockWipe 分支之后、普通单片段采样之前新增上层 lumaWipe 分支（隔离采样、尺寸校验、画布适配与 G23 相同）。
6. 新增文档层测试 \`packages/studio_document/test/preview_export_consistency/g24_upper_track_luma_wipe_layer_20261219_test.dart\`（含过滤修正用例）。
7. 新增 SDK 测试 \`packages/studio_sdk/test/preview_export_consistency/g24_upper_track_luma_wipe_preview_export_20261219_test.dart\`。
8. **既有断言复核与需改写处**：
   - SDK \`g22_upper_track_iris_wipe_preview_export_20261218_test.dart:627–647\` S7 与 SDK \`g23_upper_track_clock_wipe_preview_export_20261219_test.dart:602–621\` S7：上层 lumaWipe 探测目前只打印拒绝码并在「成功渲染」时 \`fail('upper lumaWipe must not render')\`。G24 后上层 lumaWipe 会成功渲染，**这两处必须改写**为：上层 lumaWipe 准入且预览 == 导出；上层 zoom 仍拒 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\`。属既有断言的行为变更，送审时单独说明。
   - 文档层 G22 D1（\`:72\`）、G23 D1（\`:100\`）只用 \`LumaWipeSample\` 构造采样点断言其他判定函数为 false，预期不受影响，编码时复跑确认。
   - 过滤修正会让此前失败的「最底轨 lumaWipe + 其他视频轨」变为可渲染；编码时用 \`rg\` 查找是否有测试断言该场景失败，若有按新行为改写并单独列出。
   - 其余上层拒绝示例均为 zoom，不受影响。

不改 \`native/\`、\`packages/studio_editor_ui/\`、音频、字幕、跨端、schema v9、\`remainingAcceptance\`、\`docs/implementation/\`。

---

## 5. TDD 测试矩阵

### 5.1 文档层（纯 Dart，Web-safe）\`g24_upper_track_luma_wipe_layer_20261219_test.dart\`

| 编号 | 断言 |
| --- | --- |
| D1 | \`isLumaWipeTransitionPoint\` 仅在 \`secondary != null\` 且 \`lumaWipe != null\` 时为 true；溶解 / wipe / push / slide / dipToColor / irisWipe / clockWipe / zoom / 普通点为 false |
| D2 | 过滤修正：两视频轨工程中，保留轨 A 的单轨副本不含轨 B 的 lumaWipe，且无 lumaWipe 时不含 \`studio.craft.luma-wipe.v1\`；保留轨自身的 lumaWipe 与其 requiredFeature 保留；副本可通过 \`ProjectDocument.fromJson\` |
| D3 | \`p = 0\` 输出逐字节等于左层（含 PiP 覆盖率）；\`p = 1\` 且右 opacity = 1 时逐字节等于右层；\`p = 1\` 且右 opacity = 0.5 时右覆盖率乘 0.5、RGB 不变 |
| D4 | 满幅 C = 255、opacity = 1：逐像素与 \`(1 - w)·L + w·R\` 在线性光下一致（容许 8 位量化误差 ≤ 1），\`softness ∈ {0.001, 0.1, 0.5}\`、\`invert ∈ {false, true}\`、\`p ∈ {0.25, 0.5, 0.75}\` |
| D5 | \`lumaWipeSampleProgressAsDouble\` 与 \`Q\` 比值一致；invert 翻转：同一帧 invert = true 的权重等于以 \`1 - m\` 计算的权重 |
| D6 | PiP：左层 \`C_L = 0\` 且 \`w = 0\` 处 → 输出 \`C = 0\`、RGB 清零；右层 \`C_R = 0\` 且 \`w = 1\` 处 → 同理；右 opacity = 0.5 且 \`C_R = 255\`、\`w = 1\` → \`C = 128\`；入画未覆盖像素按 luma 0（invert 时 1）参与权重 |
| D7 | \`upperTrackLumaWipeAdmitted\` 对非最底轨 lumaWipe 为 true、最底轨为 false；传入 \`isLumaWipeTransition: true\` 不抛；默认参数的上层转场仍抛 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\`；G17–G23 准入不变 |
| D8 | 非法尺寸、缓冲长度不符、越界或非有限 progress、越界或非有限 softness fail-closed，错误码同 §2.4 |

### 5.2 SDK 端到端（Linux 本地，监视器预览帧 vs 真实 \`encodeS1\` 导出解码前节目帧，\`--concurrency=1\`）\`g24_upper_track_luma_wipe_preview_export_20261219_test.dart\`

| 编号 | 断言 |
| --- | --- |
| S1 | 上层 PiP lumaWipe，invert false / true，早 / 中 / 晚进度：预览与导出逐字节一致；PiP 未覆盖处露出下层 |
| S2 | 上层满幅、opacity = 1，invert false / true，早 / 中 / 晚：预览与导出逐字节一致；与同一 lumaWipe 单轨渲染结果按 §2.7 比较（最大通道差 ≤ 3，超出如实记录）；含一种奇数尺寸源素材（沿用 G23：\`127×71\` 源置于 \`128×72\` 节目画布，奇数源用无损编码） |
| S3 | softness 最小 0.001 与最大 0.5：预览与导出一致 |
| S4 | 上层 PiP lumaWipe + G15 非黑不透明背景：未覆盖处露出下层与背景，预览与导出一致 |
| S5 | 上层左片段 opacity 0.5、右片段 opacity 0.5：预览与导出一致；与单轨参照差异按 §2.6 第 2、3 条如实记录 |
| S6 | **最底轨 lumaWipe + 上层 PiP**：预览与导出均成功且逐字节一致（过滤修正前两侧拒 \`REF_NOT_FOUND\`） |
| S7 | 三轨叠放顺序保持；G17–G23 上层转场零回退；上层 zoom 仍两侧拒 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\`；同步改写 G22 S7、G23 S7 的上层 lumaWipe 探测（§4.1 第 8 条） |
| S8 | 最底轨 lumaWipe 单轨零回退；节目音频 PCM 在有 / 无上层 lumaWipe 时不变 |

RED 预期：过滤修正前，D2 与 S6 以 \`REF_NOT_FOUND\` 失败；实现前文档层因缺少新符号与 \`isLumaWipeTransition\` 参数编译失败；SDK 层上层 lumaWipe 用例在过滤修正后以 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\` 失败。

回归：文档层 G12–G24 与 SDK 层 G17–G24 全量复跑，并复跑 \`luma_wipe_test.dart\`、\`luma_wipe_render_test.dart\`、\`s5_video_track_stack_test.dart\`、\`s5_multi_video_track_stack_test.dart\`；\`rg -n "dart:io|dart:ffi|package:flutter/"\` 扫描新增纯 Dart 文件 0 命中；\`dart analyze\` 无问题。

---

## 6. 全局红线

- 零 C++、零 UI、不改 \`schemas/project.schema.json\` 与 schema v9、不改 SQLite \`user_version\` 9、不改冻结测试、不改 \`remainingAcceptance\`、不改 \`LICENSE.core\`、不改 \`docs/implementation/\`。
- 改动范围严格限于 \`packages/studio_document/\`、\`packages/studio_sdk/\` 与本规划文档；G22 S7 / G23 S7 的既有断言改写须在送审时单独列出。
- 纯 Dart 新增文件零 \`dart:io\` / \`dart:ffi\` / \`package:flutter/\`。
- 字幕零烧录：不把字幕烧进预览或 MP4。
- 不宣称预览与导出整体已一致，不宣称六端真机验收；仅云端 Linux 本地 CPU SDK 验证。
- 不合入 \`main\`，不 force-push。规划提交留在本地分支，待四家互审。

---

## 7. 自审清单

- [x] 已对照实码核对 \`_keepEffectOnSingleVideoTrackCopy\`（\`s5_video_track_stack.dart:292–311\`）未列举 lumaWipe，requiredFeatures 清理也未覆盖 \`studio.craft.luma-wipe.v1\`。
- [x] 已实测：现状上层 lumaWipe 与「最底轨 lumaWipe + 上层 PiP」均两侧拒 \`REF_NOT_FOUND\`；仅加过滤修正后前者变为 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\`，后者两侧成功渲染。
- [x] 已对照 \`lumaWipeWeight\` 与 native \`render_luma_wipe_frame\` 核对权重公式、黑底线性缓冲、opacity 乘入与输出不透明。
- [x] 已选定 lumaWipe 并说明 zoom 不在本刀的原因。
- [x] 已写明基线 \`f01e55a6\` + G23 \`df15b076\` = 本地 \`0c224820\`，并写明 G24 编码须等 G23 合入。
- [x] 已核对既有断言：G22 S7、G23 S7 的上层 lumaWipe 探测需改写。
- [ ] 过滤修正后的回归尚未取得结果（临时探测回归进程被中止），编码阶段必须补跑。
- [x] 本提交零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | \`g24-upper-track-luma-wipe-coverage-plan-20261219.md\` | 全文新增（R1） | G23 上层 clockWipe 代码 \`df15b076\` 待互审；上层 lumaWipe 两侧拒 \`REF_NOT_FOUND\`，上层 zoom 两侧拒 \`S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED\` | 基于 \`f01e55a6\` + G23 \`df15b076\`（本地 \`0c224820\`）起草 G24：先修单轨副本对 \`studio.fx/lumaWipe\` 及其 requiredFeature 的过滤，再以 G17 预乘覆盖率混合 + 逐像素 \`lumaWipeWeight\`（入画黑底线性值含覆盖率与右 opacity）实现上层 lumaWipe；采用方案 C，零 native 改动；写明需改写 G22 S7、G23 S7 的上层 lumaWipe 探测；送四家互审 | 继续清零预览与导出一致性的剩余缺口 |
| 2026-12-19 | `g24-upper-track-luma-wipe-coverage-plan-20261219.md` | R2 编码落地与云端 Linux 实测记录 | R1 纯文档规划（`525ee1c4`）已齐 4/4 互审；PEC G23（`df15b076`）已合入主线 `feat/studio-foundation-20261125`（基线 `33707d60`） | 在独立克隆 `/workspace/studio-pec-g24-code-20261219`（分支 `jiujiu/pec-g24-upper-track-luma-wipe-code-20261219`，`push=DISABLED`）严格按先红后绿 TDD 落地：1) 修正 `s5_video_track_stack.dart`（`_keepEffectOnSingleVideoTrackCopy` 纳入 `studio.fx/lumaWipe`，无 lumaWipe 时清理 `studio.craft.luma-wipe.v1`）；2) 新增纯 Dart Web-safe `s5_upper_luma_wipe_layer.dart` 并在 `studio_document.dart` 导出；3) `s5_multitrack_admission.dart` 新增 `isLumaWipeTransition` / `upperTrackLumaWipeAdmitted`；4) `s1_native_cpu_frame_source.dart` 接入上层 lumaWipe 分支；5) 新增文档层 D1–D8 与 SDK 层 S1–S8 测试，并同步改写 G22 S7、G23 S7 的上层 lumaWipe 探测（由拒渲染改为准入且预览 == 导出，上层 zoom 仍拒 `S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED`；全仓扫描未发现其他断言「最底轨 lumaWipe + 其他视频轨」失败的既有测试）。**云端 Linux 实测（仅限云端 Linux 本机 CPU 验证，预览与导出整体仍不一致，不宣称六端真机验收或 UI 接线）**：先红后绿 RED 阶段文档层因缺失新符号编译失败、SDK S6 报 `REF_NOT_FOUND at /effects`；落地后禁止导入扫描 `rg -n "dart:io|dart:ffi|package:flutter/"` 0 命中；`dart analyze` 全部 9 个新增/改动 `.dart` 文件 `No issues found!`；文档层全量 PEC 回归 + `luma_wipe_test.dart` **421/421** 全绿（含 G24 D1–D8 **8/8**）；SDK G24 S1–S8 **8/8** 全绿（S2 单轨参照：`blue-green` 最大通道差 1–2、均值 0.67–1.33，`gray-grad` 全幅 smoothstep 渐变最大通道差 **1**、均值 0.44–0.94，均 ≤ 3；另实测饱和蓝到灰度渐变在陡峭色度边因单轨 `render_luma_wipe_frame` 多经一次 YUV420P 4:2:0 色度下采样会在 B 通道产生最高 25 差而 R/G ≤ 2，如实记录）；SDK G17–G23 全量回归 **58/58** 全绿（含改写后 G22 S7、G23 S7）；`s5_multi_video_track_stack_test.dart` **4/4** 全绿。注：历史旧测试 `packages/studio_sdk/test/luma_wipe_render_test.dart:98` 读取已废弃字段 `out['preEncoderSamples'][i]['rgba']`（返回 null）属既有基线状态，本批未触碰该历史文件。 | 按 G24 规划完成编码与验证，待四家互审后入库 |
