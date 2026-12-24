# PEC G49 纯文档规划 R1：clip mask 自身 transform 关键帧（hold / linear）的预览 == 导出一致（2026-12-24 Asia/Shanghai）

> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：规划工作区 /workspace/studio-pec-g49-plan-20261224（由 /workspace/studio-pec-g48-code-20261224 以 --no-hardlinks 克隆），分支 jiujiu/pec-g49-mask-own-keyframes-plan-20261224，基线 **93672c27**（PEC G48 代码，尚未 4/4 合入）。已推送主线为 bac8aaf4。下文实码行号以 93672c27 为准；编码阶段在 G48 经 4/4 复测合入主线后的最新 HEAD 起分支，按符号名重新定位行号。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理下述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema 改动、零新增第三方依赖。
> **核验方式**：R1 依据 93672c27 实码与规格静态核对；另复跑两组既有测试确认基线（见 §1.3）。未另写探针；SDK 层现状以编码 RED 阶段实测为准并记录。

---

## 0. 缺口确认：mask 自身关键帧是否为真实的规划缺口

| 依据 | 位置（93672c27） | 内容 |
| --- | --- | --- |
| 规格：Effect 模型 | docs/studio/spec/FULL-SPEC.md:229 | Effect 含 keyframes:[]，type 注册表含 mask；Keyframe{param, localTime, value: number\|number[], interpolation: hold\|linear, easing: null}。schema 允许 6 元数组 value（schemas/project.schema.json:1198 起 Keyframe.value）。 |
| 规格：mask 参数 | schemas/project.schema.json:1644 起 | mask 参数恰为 blobHash、transform[6]、invert。语义校验要求 keyframe.param 必须是该效果 parameters 的键（packages/studio_document/lib/project_semantics.dart:474–476，否则 KEYFRAME_PARAMETER_MISSING）。因此 mask 自身关键帧只能以 param ∈ {transform, invert, blobHash} 存储。 |
| 规格：mask 坐标 | FULL-SPEC.md:311 | 「mask 为灰度线性 coverage，尺寸/变换固定绑定原图坐标」。「固定」应理解为坐标系固定在原图坐标，而非「不可随时间变化」；但规格没有逐字写明 mask 可动画（见 §8 待审问题 1）。 |
| 规格：关键帧插值 | FULL-SPEC.md:277 | 区间外 hold 端值；线性 v = v0 + (v1 − v0)·(u − u0)/(u1 − u0)。 |
| 既有规划 | g26 规划 :104、:149；g36 :140；g40 :18、:171；g41 :148；g46 §0 候选 2；g47 :58 | 从 G26 起 mask 关键帧（含 transform 关键帧）一直列为「本刀不做、留后续」的缺口；g46 指出需要新增 mask 参数按帧插值与采样。 |
| 实码 | s5_clip_mask.dart:72–73；s5_clip_mask_effects.dart:80–81；s5_clip_mask_transform.dart:84–85；s5_clip_mask_transform_effects.dart:78–79 | 四个 mask 准入查询都要求 mask 的 keyframes 为空，否则 UNSUPPORTED_EDIT_TECHNIQUE。 |

**结论**：mask 自身关键帧尚未实现，且被既有 PEC 规划多次列为后续缺口，属于真实缺口，选为 G49。其余候选：「mask 尺寸 ≠ 帧尺寸」会改变 mask 语义（缩放 / 对齐策略，g46 §0 候选 3），「单轨实时播放」不经过共享采样路径（g33 / g36 / g41 列为范围外），两者都不适合作为紧接 G48 的最小切片。

**子集界定**：三个可存储参数中，只有 transform 是数值 6 元数组，可按规格的逐分量线性 / hold 规则插值。invert 是布尔值、blobHash 是资源引用，规格未定义其插值或切换语义，且全部既有「mask keyframes」旧断言的夹具都是 param: 'invert'（见 §4）。因此 G49 只准入 **param 全为 'transform'** 的 mask 自身关键帧；invert / blobHash 关键帧继续拒绝。

## 1. 背景与实码锚点（93672c27）

### 1.1 准入（文档层）

| 锚点 | 位置 | 含义 |
| --- | --- | --- |
| G26 查询 | packages/studio_document/lib/s5_clip_mask.dart:51 clipMaskSpec；:72–73 | mask keyframes 非空即拒绝；:84–89 还要求 transform 恒等 |
| G34 / G46 查询 | s5_clip_mask_effects.dart:80–81 | mask 自身 keyframes 非空拒绝；:110–126 同片段 crop / transform2d / colorBasic 允许 G13 关键帧 |
| G36 查询 | s5_clip_mask_transform.dart:60 clipMaskTransformSpec；:84–85 | mask 自身 keyframes 非空拒绝；:106–108 奇异矩阵拒绝 |
| G38 / G47 查询 | s5_clip_mask_transform_effects.dart:78–79 | mask 自身 keyframes 非空拒绝 |
| 路由 | s5_clip_mask.dart:127 isSkippableClipMask；effect_registry.dart:208–209 | 准入的 mask 被 admittedClipEffects 跳过；不准入则落入 UNSUPPORTED_EDIT_TECHNIQUE |
| 关键帧校验 / 求值范式 | effect_registry.dart:313 validatedTransformPoints、:358 transformValueAt、:570 validatedRasterPoints | 逐参数 hold / linear，片段本地时间，端点 hold，半开区间 [a,b) |
| 逐帧时间 | timeline_graph.dart:226–229 sampleFrame 按交付帧 floor 对齐；:237–263 以 time − timelineRange.start 作为片段本地时间求值 opacity / transform2d / raster 关键帧 | mask 关键帧须用同一本地时间 |

### 1.2 像素路径（SDK，预览与导出共用）

| 锚点 | 位置（packages/studio_sdk/lib/studio_sdk.dart） | 含义 |
| --- | --- | --- |
| 共享采样入口 | :3187 _previewTimelineDocument(document, Q time, …) | time 为时间线时间；previewTimelineAt（:1180）、S1 合成器（:1237–1261）、导出 encodeS1（:5501–5520）都经此入口 |
| 施加 mask | :3298–3307 调用 :1717 _applyClipMaskIfAny(…, time: time, assetDocument: …) | mask 施加点拿得到 time |
| 路由 | :1852–1903 | G36 → G38 → G34 → G26 顺序尝试 |
| G26 像素 | :1903–1929 | 恒等遮罩，按帧尺寸逐像素乘 coverage |
| G36 像素 | :2472 _applyTransformedClipMaskIfAny；:2533 / :2543 applyTransformedClipMaskToCoverageLayer / BlackComposite | 接收静态 spec.transform；clipMaskCoverageAt（s5_clip_mask_transform.dart:172–203）逆映射双线性采样 |
| G38 像素 | :2138 _applyTransformedClipMaskWithEffectsIfAny；:2208 resampleMaskedSourceWithEffects(…, maskTransform: spec.transform) | 同上，带同片段效果 |
| 尺寸校验 | s5_clip_mask.dart:227、s5_clip_mask_transform.dart:165、s5_clip_mask_effects.dart:239；studio_sdk.dart:2196–2198 | mask 尺寸 ≠ 帧尺寸拒绝 |
| 解码 | packages/studio_sdk/lib/s5_mask_png_decoder.dart:52 decodeMaskGrayPng | 8 位灰度非隔行 PNG，与时间无关，可按 blobHash 缓存 |
| 静帧 alpha 前置判定 | :1406 _applyStillAlphaIfAny；:1421–1430、:1471–1480 调 stillImageAlphaEffectsEligible / stillImageAlphaEligible（内部调 clipMaskSpec，s5_still_image_alpha.dart:37、:131，s5_still_alpha_effects.dart:40）；:1431–1460、:1481–1498 捕获拒绝 | mask 自身关键帧会让 clipMaskSpec 抛错；若后续放行判定不识别 G49，会在此处提前 rethrow |
| 转场腿分类 | :1947 _transitionLegMaskState；:1952–1993 | 依赖四个查询，mask 自身关键帧时最终 rethrow |
| 转场腿判定 | :2303 _clipIsTransitionLeg(json, clipId) | 读 json['transitions'] 的 leftClipId / rightClipId |
| 隔离腿文档 | packages/studio_document/lib/s5_upper_dissolve_layer.dart:70 移除本轨转场；:74–77、:224–247 只烘焙 opacity / transform2d / crop / colorBasic，**不烘焙 mask**；:123–136 左把手区把 timelineRange.start 前移 | 隔离腿文档看不到本轨转场，且把手区片段本地时间原点被移动，mask 关键帧在隔离腿上会按错误时间求值 |
| 上层轨隔离腿回调 | :1252–1261（assetDocument: doc 为隔离腿文档）；导出侧 :5505–5520（assetDocument: sampledLeg） | 上层轨隔离腿采样无法从 assetDocument 判定转场腿 |
| 单轨隔离腿 | :2845 _sampleIsolatedTransitionLeg | 单轨转场腿隔离采样 |

### 1.3 基线复跑（云端 Linux CPU 本机）
- studio_document g26_clip_mask_20261219_test.dart（D1–D8，含 D2 对 mask 'keyframes'（param invert）断言拒绝）：**8/8 All tests passed!**
- studio_sdk g36_clip_mask_transform_preview_export_20261219_test.dart（含 S7 's7-maskkf' 拒绝）：全部通过（尾部输出为通过计数，未记录失败）。

## 2. 范围与非目标

### 2.1 G49 纳入
- 单个启用的 clip mask，其自身 keyframes 非空且**每个关键帧 param 均为 'transform'**，value 为 6 元有限数值数组，interpolation 为 hold 或 linear，easing 为 null。
- 静态 parameters.transform 可为恒等或非恒等；某一帧求值结果为恒等时走恒等像素路径，为非恒等时走 G36 变换路径。
- 视频与不透明静帧；单轨，以及多轨的底层可见轨与上层轨（coverage 模式）。
- 同片段 crop / transform2d / colorBasic 缺失、禁用或恒等且静态（与 G36 同口径）。
- invert 为静态布尔；静态 opacity（含 opacity 关键帧，沿用既有逐帧 opacity）。
- 片段**不是任何转场的腿**（含转场腿的窗外帧，避免预览窗外可用而导出扫到窗内被拒的不一致）。

### 2.2 保持 fail-closed（非目标）
- mask 自身 invert 关键帧、blobHash 关键帧，或同一 mask 上 transform 与其他 param 混合的关键帧：UNSUPPORTED_EDIT_TECHNIQUE。
- 任一关键帧的矩阵奇异，或任一交付帧插值结果奇异（|det| ≤ 1e-12）：UNSUPPORTED_EDIT_TECHNIQUE。
- 非法关键帧：value 非 6 元或非数值、easing 非 null、interpolation 非 hold/linear、localTime 超出 [0, duration]、同 param 同时间重复；不新增错误码，沿用语义校验或 G13 同类错误码，编码 RED 时记录实际错误码。
- 属于转场的腿（单轨、多轨底层、上层轨；窗内与窗外）：UNSUPPORTED_EDIT_TECHNIQUE。
- 透明静帧 + mask 自身关键帧：UNSUPPORTED_EDIT_TECHNIQUE（G49 不纳入）。
- 同片段非恒等或带动画关键帧的 crop / transform2d / colorBasic + mask 自身关键帧：UNSUPPORTED_EDIT_TECHNIQUE（留后续）。
- mask 尺寸 ≠ 帧尺寸、损坏 mask、双 mask、缺失 blob（REF_NOT_FOUND）、role 不符（RESOURCE_ROLE_MISMATCH）：现状不变。
- 单轨实时播放：不在范围。
- 不改音频链路、不改 UI、不改 schema。

## 3. 方案对比与选型

### 3.1 方案 A（推荐）：新增 mask transform 关键帧查询，按交付帧求值后复用 G36 静态变换像素路径
1. **文档层**：新增 packages/studio_document/lib/s5_clip_mask_keyframes.dart（新文件，经 studio_document.dart 导出），提供：
   - ClipMaskKeyframesSpec? clipMaskTransformKeyframesSpec(project, clipId)：复刻 G36 的 mask 校验，但要求 keyframes 非空且全部 param == 'transform'；校验每个 value 为 6 元有限数、hold/linear、easing null、时间范围与唯一性、关键帧矩阵非奇异；blob 与 role 校验同 G36；同片段 crop / transform2d / colorBasic 须缺失、禁用或恒等且静态。无 mask 或 keyframes 为空时返回 null。
   - List<double> clipMaskTransformAt(spec, localTime)：逐分量 hold / linear 求值，语义同 transformValueAt（端点 hold、半开 [a,b)）；没有关键帧的分量取静态 parameters.transform。
   - 并在 isSkippableClipMask 的回退链末尾追加该查询，使 admittedClipEffects 跳过此类 mask。四个既有查询**不改**，继续对 mask 自身关键帧拒绝，从而旧断言与转场腿分类保持原状。
2. **SDK 层**：在 _applyClipMaskIfAny 的 G26 分支之前（约 :1852）加入 G49 分支：若 clipMaskTransformKeyframesSpec 非空，则：
   - 若 point.secondary != null，或 _clipIsTransitionLeg(assetDocument ?? document, clipId)，或本次采样来自隔离腿回调，拒绝；
   - 透明或不可判定静帧拒绝（口径同 G36）；
   - 以 fps.quantize(time, floor) − clip.timelineRange.start 作为本地时间，调用 clipMaskTransformAt；结果奇异则拒绝；
   - 恒等结果走 G26 像素函数，非恒等结果走 G36 的 applyTransformedClipMaskTo*，mask 解码与尺寸校验复用现状。
3. **隔离腿标记**：给 _previewTimelineDocument 增加内部布尔参数（默认 false），由 previewIsolatedTransitionLegAt（:1252、导出 :5505）与 _sampleIsolatedTransitionLeg（:2845）置 true；G49 分支在该标记为 true 时拒绝。这样上层轨隔离腿即使 assetDocument 已剥离转场也不会被放行。
4. **静帧 alpha 前置判定**：在 :1431–1460 与 :1481–1498 的捕获分支中，对 G49 准入的非转场腿放行到 _applyClipMaskIfAny（透明静帧随后在 G49 分支拒绝）。
- 优点：像素算法零改动，四个既有查询零改动，旧测试预期零迁移；预览与导出共用同一采样入口与同一求值函数。

### 3.2 方案 B（备选）：在隔离腿烘焙阶段把 mask transform 关键帧烘焙为该帧静态值
在 projectJsonWithIsolatedTransitionLeg 中按原始片段本地时间求值 mask transform 并清空 mask keyframes，从而同时纳入转场腿。需要改 studio_document 隔离腿构建并处理把手区时间原点，且要重新审视转场腿分类与 G48 路径，改动面更大，留作 G49 之后的切片。

### 3.3 方案 C（放弃）：放开四个既有查询的 keyframes 为空要求
会让 G36 / G38 路径拿到静态 parameters.transform 而忽略关键帧，产生错误画面；同时会连带放开转场腿，放弃。

## 4. 既有测试迁移审计

静态核对结果：**预期零迁移**。所有提及「mask keyframes」的旧断言夹具都使用 param: 'invert'，按 §2.2 继续拒绝。

| 层 | 文件 | 位置 | 夹具 | 预期 |
| --- | --- | --- | --- | --- |
| document | g26_clip_mask_20261219_test.dart | :140 | param 'invert' | 不变 |
| document | g34_clip_mask_effects_20261219_test.dart | :323 | param 'invert' | 不变 |
| document | g37_transition_clip_mask_effects_20261219_test.dart | :298 | param 'invert'，转场腿 | 不变 |
| document | g38_mask_transform_effects_20261219_test.dart | :562 | param 'invert' | 不变 |
| document | g39_transition_mask_transform_20261219_test.dart | :289 起 | param 'invert' | 不变 |
| document | g41_transition_mask_transform_effects_20261219_test.dart | :369 | param 'invert' | 不变 |
| document | g43_transition_transparent_still_mask_effects_20261219_test.dart | :298 | param 'invert' | 不变 |
| document | g45_transition_transparent_still_mask_transform_20261219_test.dart | :151 | param 'invert' | 不变 |
| document | g46_static_mask_animated_effects_keyframes_20261219_test.dart | :231–235 | param 'invert' | 不变 |
| document | g47_mask_transform_animated_effects_keyframes_20261219_test.dart | :241–245 | param 'invert' | 不变 |
| sdk | g36_clip_mask_transform_preview_export_20261219_test.dart | :847–860 | param 'invert' | 不变 |
| sdk | g39 / g40 / g41 / g42 SDK S7 | g39 :925、g40 :1053、g41 :947、g42 :992 | param 'invert' | 不变 |
| sdk | g45 SDK S7 | :841 起（keyframes 在其后约 40 行） | param 'invert' | 不变 |
| sdk | g46 / g47 / g48 SDK S7 | g46 :863、g47 :903、g48 :914 | param 'invert' | 不变 |

编码 RED / 回归阶段须实测 studio_document PEC 全套与 studio_sdk G34–G48 全套；若出现任何受影响的旧断言，按 G48 迁移规则补记并标注「PEC G49 migration」，且不得改动冻结测试。

## 5. 严格先红后绿 TDD 验收计划

### 5.1 文档层 D1–D5（packages/studio_document/test/preview_export_consistency/g49_mask_transform_keyframes_20261224_test.dart）
- **D1**：非空 transform 关键帧的 mask → clipMaskTransformKeyframesSpec 返回 spec；isSkippableClipMask 为 true；admittedClipEffects 不再抛错；四个既有查询仍拒绝。
- **D2**：clipMaskTransformAt 求值：首帧前与末帧后 hold 端值；linear 中点逐分量等于线性插值；hold 段取左值；恰在关键帧时刻取该关键帧值；未动画分量取静态值。
- **D3**：恒等静态 transform + transform 关键帧、非恒等静态 transform + transform 关键帧都准入。
- **D4**：invert 关键帧、blobHash 关键帧、transform 与 invert 混合、非 6 元 value、奇异关键帧矩阵、easing 非 null、重复时间、越界时间继续拒绝并保持原错误码。
- **D5**：双 mask、同片段非恒等或动画 crop / transform2d / colorBasic、缺失 blob、role 不符保持原拒绝与错误码。

### 5.2 SDK 端到端 S1–S8（packages/studio_sdk/test/preview_export_consistency/g49_mask_transform_keyframes_preview_export_20261224_test.dart；三路一致指合成器 previewFrame == previewTimelineAt == 真实 exportVideo encodeS1 的 preEncoderRgbaDiagnostic；--concurrency=1 --timeout 2x）
- **S1**：单轨视频，恒等静态 transform，translateX 从 0 linear 到 8：多个交付帧三路一致，且帧随时间变化。
- **S2**：非恒等静态 transform + 旋转 / 缩放 linear 关键帧；hold 段；invert = true。
- **S3**：不透明静帧 + transform 关键帧；上层轨（coverage）与多轨底层可见轨。
- **S4**：关键帧使某帧恰为恒等：该帧逐字节等于同 mask 的 G26 输出；常量 transform 关键帧逐字节等于对应静态 G36 输出。
- **S5**：首帧前与末帧后 hold；关键帧恰在交付帧上。
- **S6**：fail-closed：invert 关键帧、blobHash 关键帧、奇异插值中间帧、透明静帧、同片段动画 crop、mask 尺寸不符两侧同码拒绝。
- **S7**：转场腿：单轨 dissolve / wipe 腿，多轨底层与上层轨腿，窗内帧与窗外帧两侧同码拒绝（重点验证上层轨隔离腿不被放行）。
- **S8**：节目音频 PCM 逐字节一致（有 / 无 mask transform 关键帧）。

### 5.3 回归
- studio_document：PEC 全套通过（基线 539/539，加新增 D1–D5）。
- studio_sdk：G34–G48 全套通过（基线 121/121），加新增 S1–S8。
- dart analyze 对改动文件无新增诊断。
- 先红：D1–D3、S1–S5 在 93672c27（或 G48 合入后的主线）上失败；S6–S7 预期先通过。RED / GREEN 输出记入本文档修改记录之后的实测留证小节。

## 6. 文件结构与任务拆分（编码阶段，须待本规划 4/4 通过后开始）
- 新增 packages/studio_document/lib/s5_clip_mask_keyframes.dart；修改 packages/studio_document/lib/s5_clip_mask.dart（仅 isSkippableClipMask 回退链末尾）与 packages/studio_document/lib/studio_document.dart（仅新增 export）。
- 修改 packages/studio_sdk/lib/studio_sdk.dart：G49 分支、隔离腿标记、静帧 alpha 前置放行。
- 新增上述两份测试文件。
- Task 1：文档层 D1–D5 先红 → 实现查询与求值 → 后绿。
- Task 2：SDK S1–S8 先红 → 实现 G49 分支、隔离腿标记与前置放行 → 后绿。
- Task 3：全量回归、analyze、记录实测留证、提交并送 4/4 复测。

## 7. 边界与红线
- 零触碰 native/、schemas/、LICENSE.core、docs/implementation/、studio_editor_ui/、studio_peer_*、apps/ 与冻结测试；本提交只新增本文档。
- 不触碰其他 bot 的工作区与 /workspace/agent-foundation-20261125；不推送、不合入。
- 仅云端 Linux CPU 本机口径；previewExportConsistent 整体仍为 false。

## 8. 待四方审阅的问题
1. 规格 FULL-SPEC.md:311「尺寸/变换固定绑定原图坐标」是否允许 mask transform 随时间变化。本规划按「坐标系固定在原图」理解，并结合 Effect 通用 keyframes 模型与历次规划把 mask 关键帧列为后续缺口，判定其为真实缺口；若审阅认为规格禁止 mask 动画，则 G49 应改为「mask 尺寸 ≠ 帧尺寸」或「单轨实时播放」并先补规格。
2. transform 以单个 6 元数组关键帧存储、逐分量插值，是否符合各方对 mask 动画的预期（对比 transform2d 的逐参数关键帧）。
3. invert / blobHash 关键帧继续拒绝是否可接受。
4. 转场腿、透明静帧、同片段非恒等或动画效果与 mask transform 关键帧的组合留后续（方案 B 方向）是否可接受。
5. 插值中间帧出现奇异矩阵时整段拒绝，是否可接受。

## 9. 修改记录

| 版本 | 日期 | 修改内容 |
| --- | --- | --- |
| R1 | 2026-12-24 | 基于 93672c27 实码与规格静态核对，确认 mask 自身关键帧为真实后续缺口；界定 G49 只准入 param 全为 'transform' 的 mask 关键帧；给出方案 A（新增查询 + 按交付帧求值 + 复用 G36 像素路径 + 隔离腿标记）、预期零迁移清单、D1–D5 与 S1–S8 TDD 计划及待审问题。 |

## 实施与先红后绿实测留证（2026-12-24 Asia/Shanghai）

- **实施分支 / 基线**：`jiujiu/pec-g49-mask-own-keyframes-code-20261224`（基于主线 `cd531be7`，`push=DISABLED`）。
- **RED（未改任何产品代码前）**：
  - `studio_document` D1–D5：`dart test -j 1 test/preview_export_consistency/g49_mask_transform_keyframes_20261224_test.dart` → `exit 1`（`Method not found: 'clipMaskTransformKeyframesSpec'`）。
  - `studio_sdk` S1–S8：`dart test -j 1 --timeout=2m test/preview_export_consistency/g49_mask_transform_keyframes_preview_export_20261224_test.dart` → `exit 1`（`+3 -5`：S5/S6/S7 保持 fail-closed 通过；S1/S2/S3/S4/S8 均因 `UNSUPPORTED_EDIT_TECHNIQUE` 失败）。
- **GREEN（云端 Linux CPU 本机实测，零既有测试迁移）**：
  - `dart analyze`：`studio_document`（4 个新增/改动文件）→ **`No issues found!`**；`studio_sdk` G49 测试文件 → **`No issues found!`**；`studio_sdk.dart` → 0 新增诊断（仅 6 处既有诊断）。
  - `studio_document` PEC 全套（仓库根目录 `dart test -j 1 packages/studio_document/test/preview_export_consistency`）：**`544/544 All tests passed!`**（基线 539 + 新增 D1–D5）。
  - `studio_sdk` G49 S1–S8（`dart test -j 1 --timeout=2m test/preview_export_consistency/g49_mask_transform_keyframes_preview_export_20261224_test.dart`）：**`8/8 All tests passed!`**。
    - S7 标记：`G49_S7_ST_DISSOLVE` / `G49_S7_ST_WIPE` / `G49_S7_MT_BOTTOM_DISSOLVE` / `G49_S7_MT_UPPER_DISSOLVE` / `G49_S7_MT_UPPER_WIPE` 全部为 `out:UNSUPPORTED_EDIT_TECHNIQUE/in:UNSUPPORTED_EDIT_TECHNIQUE/exp:UNSUPPORTED_EDIT_TECHNIQUE`。
    - S8 标记：`G49_S8_PCM_BYTES=384000`（有无 mask transform 关键帧 PCM 逐字节一致）。
  - `studio_sdk` G34–G48 全套回归：**`121/121 All tests passed!`**（零迁移）。
- **口径**：仅云端 Linux CPU 本机实测，整体 `previewExportConsistent` 仍为 `false`。
