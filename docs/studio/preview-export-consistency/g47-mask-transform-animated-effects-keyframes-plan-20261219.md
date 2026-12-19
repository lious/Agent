# PEC G47 纯文档规划 R1：非恒等 mask.transform + 同片段动画 crop / transform2d / colorBasic 关键帧的预览 == 导出一致（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**35e56a13**（feat/studio-foundation-20261125，已合入 PEC G46 d70fa3d6）。规划工作区 /workspace/studio-pec-g47-plan-20261219，分支 jiujiu/pec-g47-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **35e56a13** 实码为准，编码时按符号名重新定位。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理下述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。
> **核验方式**：R1 依据 35e56a13 实码静态核对；本轮文档层基线实测见 §4.2，SDK 层现状以编码 RED 阶段实测为准并记录。

---

## 0. 缺口确认：G38 与 G46 之间尚未闭合的交集

| 已合入切片 | 覆盖 | 未覆盖 |
| --- | --- | --- |
| G38（+G41 转场、G42 透明静帧） | 非恒等、可逆、静态 mask.transform + 同片段**静态**非恒等 crop / transform2d / colorBasic | 同片段效果带关键帧：s5_clip_mask_transform_effects.dart:120–121 仍拒绝 |
| G46 | **恒等** mask.transform 的静态 mask + 同片段**动画** crop / transform2d / colorBasic 关键帧 | 非恒等 mask.transform：s5_clip_mask_effects.dart:92–96 要求 mask.transform 恒等 |

**G47 = 非恒等、可逆、静态 mask.transform + 同片段动画 crop / transform2d / colorBasic 关键帧**（转场窗外，单轨与多轨，视频 / 不透明静帧，以及 G27 / G29 / G31 可解码透明静帧）。G46 规划 §2.2 明确把「非恒等 mask.transform + 动画效果关键帧」留作 UNSUPPORTED_EDIT_TECHNIQUE；G46 D4（:243–259）与 S7（:837–858）锁定了这一拒绝。G47 闭合此交集。

---

## 1. 35e56a13 实码锚点

| 位置（35e56a13） | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask_transform_effects.dart:53–129 clipMaskTransformWithSameClipEffectsSpec | G38 查询：:77–78 mask 自身 keyframes 非空拒绝；:99 恒等 mask.transform 返回 null；:100–101 奇异矩阵拒绝；**:114–122 同片段 crop / transform2d / colorBasic 关键帧非空即 _refuse()（:121），注释「keyframes stay refused」**。 |
| packages/studio_document/lib/s5_clip_mask_transform.dart:130–131 | G36 查询对同片段效果关键帧拒绝；G36 同时要求同片段效果恒等。 |
| packages/studio_document/lib/s5_clip_mask.dart:102–111 | clipMaskSpec :111 对同片段效果关键帧拒绝（保证 G26 路径不会在效果之后施加 mask）。 |
| packages/studio_document/lib/s5_clip_mask.dart:127 起 isSkippableClipMask | clipMaskSpec 拒绝 → G34/G46 查询 → G36 查询 → **:168–174 G38 查询**（clipMaskTransformWithSameClipEffectsSpec != null && clipMaskSameClipEffectsActive）。G38 查询放开后 mask 才会被 admittedClipEffects 跳过。 |
| packages/studio_document/lib/s5_clip_mask_effects.dart:92–96 | clipMaskWithSameClipEffectsSpec 要求 mask.transform 恒等（G46 仅覆盖恒等 mask）。 |
| 同文件 :110–126 | G46：同片段 crop / transform2d / colorBasic 关键帧改为调用 validatedTransformPoints（:122）/ validatedRasterPoints（:124），非法关键帧维持 G13 错误码。G47 在 G38 查询中复用同一写法。 |
| 同文件 :133–149 clipMaskHasAnimatedSameClipEffects、:153–172 clipMaskSameClipEffectsActive | G46 新增 / 扩展，后者在启用的同片段效果带非空 keyframes 时返回 true（:165–166），因此路由判定已感知关键帧。 |
| 同文件 :220–232 resampleMaskedSourceWithEffects 的 maskTransform 参数 | G38：非空时 :224–232 校验长度、有限性与可逆性；:307–314 / :320–323 maskAt 经 clipMaskCoverageAt 做 G36 逆映射双线性采样；效果值取传入的 transform2d / rasterEffects（SDK 传入已按交付帧采样的 point 值）。 |
| packages/studio_document/lib/s5_still_alpha_mask_transform_effects.dart:60 resampleStillAlphaTransformedMaskWithEffects | G42：透明静帧 + 变换 mask + 同片段效果的预乘重采样，同样接收逐帧采样的效果值。 |
| packages/studio_sdk/lib/studio_sdk.dart:1846–1874 | 非转场分支：clipMaskTransformSpec 拒绝后取 G38 查询（:1857），g38Spec != null && clipMaskSameClipEffectsActive（:1861–1862）时进入 _applyTransformedClipMaskWithEffectsIfAny（:1863）。 |
| **:2131–2241** _applyTransformedClipMaskWithEffectsIfAny | G38 像素路径：:2150–2182 静帧透明度判定；:2160–2178 可解码透明静帧在 allowTransparentStill 且 _clipAllowsTransparentStillMaskTransform 时转 :2172 _applyStillAlphaTransformedMaskWithEffectsIfAny（G42，:2247–2292）；否则拒绝。:2189–2190 mask 尺寸 ≠ 帧尺寸拒绝；:2198–2199 源帧尺寸不符拒绝；**:2201–2214** resampleMaskedSourceWithEffects(..., point.transform2d, point.rasterEffects, ..., maskTransform: spec.transform)。 |
| :2243–2292 _applyStillAlphaTransformedMaskWithEffectsIfAny | G42：:2260–2261 mask 尺寸拒绝；:2263–2274 调用 resampleStillAlphaTransformedMaskWithEffects 并传入 point.transform2d / point.rasterEffects；:2275–2282 coverage / 黑底合成，opacity 只施加一次。 |
| :1443–1461 | _applyStillAlphaIfAny 中 stillImageAlphaEffectsEligible 拒绝后的放行：:1444–1454 G46 用外层 assetDocument 守住转场腿；:1455–1460 G38 查询拒绝后经 _clipMaskTransformEffectsAdmitted 放行。 |
| :1484–1495、:1630–1644 | stillImageAlphaEligible / stillImageAlphaMaskEligible 拒绝后的放行条件含 _clipMaskTransformEffectsAdmitted（:1488、:1636）。 |
| :2112–2122 _clipMaskTransformEffectsAdmitted | G38 放行判定，**不区分转场腿、不区分动画**。 |
| :1941–1990 _transitionLegMaskState | :1950–1956 G46 已把恒等 mask 的动画效果排除出 g34Effects；**:1977–1981 G41 回退到 G38 查询**，若 G38 查询放开关键帧，转场腿会被误判为 g38TransformEffects。 |
| :2571–2580 | G46 在 _applyClipMaskWithEffectsIfAny 中以**外层完整工程文档** assetDocument 判定转场腿（隔离腿文档已移除本轨转场）并拒绝 mask + 动画效果。 |
| :2296 _clipIsTransitionLeg、:2308 _clipIsNonDissolveTransitionLeg、:2368 _clipAllowsTransparentStillMaskTransform | 转场腿判定工具。 |

**结论**：像素算法（G38 / G42）已接收逐帧采样的效果值并支持变换 mask；缺口集中在 G38 查询的关键帧拒绝，以及需要防止转场腿经 G41 回退和静帧放行判定被顺带放开。

---

## 2. 范围

### 2.1 G47 纳入
- 单轨，以及多轨上层轨（PiP，coverage 模式）：clip 带非恒等、可逆、静态 mask.transform、无 mask 关键帧的 clip mask；
- 同片段至少一个启用的 crop / transform2d / colorBasic 带 G13 已准入的 hold / linear 关键帧（可与其他静态非恒等同片段效果并存）；
- 素材为视频、不透明静帧，以及 G27 / G29 / G31 解码子集的可解码透明静帧（经 G42 路径）；
- 含 invert mask 与静态 opacity（opacity 只施加一次）；平移、缩放、旋转、剪切等可逆非恒等 mask.transform。

### 2.2 保持 fail-closed
- mask 自身关键帧：UNSUPPORTED_EDIT_TECHNIQUE（G38 查询 :77–78 不变）；
- 任何转场腿（叠化与 wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom）上的非恒等 mask.transform + 动画效果关键帧，窗内与窗外：维持现状拒绝，非叠化转场维持既有 HANDLE_UNAVAILABLE / UNSUPPORTED_EDIT_TECHNIQUE 错误码；
- mask 尺寸 ≠ 帧尺寸、静帧 / 源帧尺寸 ≠ 帧尺寸：UNSUPPORTED_EDIT_TECHNIQUE；
- 无法判定透明度的静帧、originalBlobHash 缺失：UNSUPPORTED_EDIT_TECHNIQUE；
- 奇异 / 非有限 / 非 6 元 mask.transform、双 mask、blob 缺失（REF_NOT_FOUND）、role 不符（RESOURCE_ROLE_MISMATCH）；
- 非法关键帧（非 hold / linear、越界、重复、不在帧上）维持既有 G13 错误码；损坏 mask PNG 两侧同码非成功；
- G38 / G41 / G42 静态组合、G46 恒等 mask 动画组合、G13 无 mask 动画效果：逐字节不变；
- previewExportConsistent 整体仍为 false。

---

## 3. 设计方案

### 3.1 方案 A（推荐）：纯 Dart 放开 G38 查询关键帧 + 转场腿守卫
1. **studio_document / s5_clip_mask_transform_effects.dart**：:114–122 不再因同片段 crop / transform2d / colorBasic 关键帧拒绝，改为与 G46（s5_clip_mask_effects.dart:110–126）相同：关键帧非空时 transform2d 调 validatedTransformPoints、crop / colorBasic 调 validatedRasterPoints，非法关键帧维持 G13 错误码；该文件已导入 s5_clip_mask_effects.dart（:3），按编码实测确认校验函数可见性，必要时经既有导出复用，不复制校验逻辑。mask 自身关键帧（:77–78）继续拒绝。
2. **isSkippableClipMask（s5_clip_mask.dart:168–174）**：已回退到 G38 查询，G38 查询放开后自然跳过该 mask，无需改动，编码时以测试确认。
3. **studio_sdk / studio_sdk.dart 非转场渲染**：:1855–1871 无需改路由；像素路径复用 :2201–2214 与 G42 :2263–2274，不新增像素算法，预览与导出共用同一采样路径。
4. **转场腿守卫**：
   - _transitionLegMaskState :1977–1981 的 G41 回退增加 !clipMaskHasAnimatedSameClipEffects(json, clipId)，使转场腿上的非恒等 mask.transform + 动画效果继续走原拒绝；
   - _applyTransformedClipMaskWithEffectsIfAny 入口增加与 G46 :2574–2580 同构的守卫：动画且该 clip 在外层完整工程文档 assetDocument 中是任一转场腿（_clipIsTransitionLeg 或 _clipIsNonDissolveTransitionLeg）时抛 UNSUPPORTED_EDIT_TECHNIQUE；
   - _clipMaskTransformEffectsAdmitted（:2112）增加外层 assetDocument 参数（或新增并列判定），动画且为外层转场腿时返回 false；:1443–1461、:1484–1495、:1630–1644 的放行处同步使用，避免静帧在转场窗外被放行后又进入其他路径。
5. 透明静帧：G42 条件 :2166–2171 已要求非隔离腿且非外层转场腿，保持不变。

### 3.2 方案 B / C（不选）
| 方案 | 不选理由 |
| --- | --- |
| B：在 native C++ 新增「变换 mask + 关键帧」渲染路径 | 需改 native/ 与 FFI、重建各端库；G38 / G42 已有等价纯 Dart 逐帧实现，超出本线纯 Dart 范围 |
| C：把 mask 自身关键帧或转场腿一并纳入 G47 | mask 自身关键帧需要 mask 参数（含 transform）按帧插值，G45 D3 / S7 锁定拒绝；转场腿需要隔离腿文档与把手语义，扩大回归面，不符合最小切片 |
| 只放开 G38 查询，不加转场腿守卫 | :1977–1981 会把转场腿误判为 g38TransformEffects，破坏 G41 等转场 fail-closed 断言 |

---

## 4. 既有测试迁移审计

### 4.1 预期需迁移（均为本线非冻结测试，35e56a13 行号）
1. packages/studio_document/test/preview_export_consistency/g38_mask_transform_effects_20261219_test.dart:593–610：非恒等 mask.transform + crop 关键帧由「G38 查询拒绝、isSkippableClipMask 为 false」迁移为「准入成功、可跳过」。
2. packages/studio_document/test/preview_export_consistency/g46_static_mask_animated_effects_keyframes_20261219_test.dart:243–259：clipMaskWithSameClipEffectsSpec 拒绝保持不变；:256–259 对 clipMaskTransformWithSameClipEffectsSpec 的拒绝断言迁移为准入成功。
3. packages/studio_sdk/test/preview_export_consistency/g38_mask_transform_effects_preview_export_20261219_test.dart:954–972（s7-effectkf，单轨视频）：迁移为两侧 NO_ERROR 且预览 == 导出。
4. packages/studio_sdk/test/preview_export_consistency/g46_static_mask_animated_effects_keyframes_preview_export_20261219_test.dart:837–858（S7 第 1 项）：迁移为成功且一致。
5. packages/studio_sdk/test/preview_export_consistency/g42_transparent_still_mask_transform_effects_preview_export_20261219_test.dart:1011–1025（透明静帧 + 效果关键帧）：若夹具无转场则迁移为成功且一致，编码时核实。
6. packages/studio_sdk/test/preview_export_consistency/g40_transparent_still_mask_transform_preview_export_20261219_test.dart:1070–1080：同上，编码时核实夹具是否带非恒等静态效果与转场。
7. 转场相关断言（G41 文档 D4 :396–400、G41 SDK :976、G39 文档 :325、G39 SDK :953）因转场腿守卫继续拒绝，不迁移。

### 4.2 基线实测发现（35e56a13，文档层 dart test packages/studio_document/test/preview_export_consistency/，仓库根目录运行）
- 结果 532 通过 / 2 失败。两处失败均为 **G46 遗留**：G46 放开 clipMaskWithSameClipEffectsSpec 的效果关键帧后，文档层查询不感知转场，但以下断言仍期望文档层拒绝：
  - g37_transition_clip_mask_effects_20261219_test.dart D4 :254–282（crop keyframes）；
  - g43_transition_transparent_still_mask_effects_20261219_test.dart D5 :270–285（crop keyframes）。
- 这两处不在 G47 范围内，但会使「G37–G46 全部通过」的回归口径不成立。建议在 G47 编码前提请审核决定：作为独立的测试迁移小刀处理，或在 G47 编码中一并迁移并在 R2 记录。G47 不擅自修改它们。

---

## 5. 先红后绿 TDD 矩阵

RED：先落盘测试并运行，确认因现状 UNSUPPORTED_EDIT_TECHNIQUE 拒绝而失败，再实现。

### 5.1 文档层 D1–D5（packages/studio_document/test/preview_export_consistency/g47_mask_transform_animated_effects_keyframes_20261219_test.dart）
| 编号 | 断言 |
| --- | --- |
| D1 | 非恒等 mask.transform + 动画 crop（linear / hold）：clipMaskTransformWithSameClipEffectsSpec 准入并返回原 transform，isSkippableClipMask 为 true |
| D2 | 非恒等 mask.transform + 动画 colorBasic、动画 transform2d、三者混合及与静态非恒等效果并存：同上；clipMaskSameClipEffectsActive 在静态参数恒等但有关键帧时为 true |
| D3 | clipMaskTransformSpec、clipMaskSpec 对同一组合仍拒绝；clipRasterEffects / clipTransform2d 在给定 localTime 返回按帧采样值 |
| D4 | mask 自身关键帧、双 mask、奇异 mask.transform 维持 UNSUPPORTED_EDIT_TECHNIQUE；REF_NOT_FOUND / RESOURCE_ROLE_MISMATCH 不变；非法关键帧维持 G13 原错误码 |
| D5 | G38 静态组合、G46 恒等 mask 动画组合、无 mask G13 动画效果的准入结果不变 |

### 5.2 SDK 端到端 S1–S8（packages/studio_sdk/test/preview_export_consistency/g47_mask_transform_animated_effects_keyframes_preview_export_20261219_test.dart；三路一致指合成器 previewFrame（_preview）== previewTimelineAt == 真实 exportVideo encodeS1 的 preEncoderRgbaDiagnostic；--concurrency=1 --timeout 2x）
| 编号 | 断言 |
| --- | --- |
| S1 | 单轨视频 + 非恒等 mask.transform（平移）+ 动画 crop：多帧三路 NO_ERROR 且一致，mask 边界固定在源坐标、随 crop 变化 |
| S2 | 单轨视频 + 非恒等 mask.transform（缩放 / 旋转）+ 动画 colorBasic / 动画 transform2d：多帧三路一致 |
| S3 | 不透明静帧 + 非恒等 mask.transform + 动画效果；invert mask；静态 opacity 0.5 只施加一次 |
| S4 | 可解码透明静帧（G27 / G29 / G31）+ 非恒等 mask.transform + 动画效果：三路一致，透明区保留 |
| S5 | 多轨上层轨视频 / 透明静帧 + 非恒等 mask.transform + 动画效果：下层在遮罩区透出，三路一致 |
| S6 | 不变量：全 255 mask + 非恒等 mask.transform + 动画效果 == 无 mask 同动画效果逐字节；动画退化为常量 == 对应静态 G38 / G42 逐字节；mask.transform 取恒等 == G46 同组合逐字节；关键帧取值随帧变化（首尾帧不同） |
| S7 | fail-closed：mask 自身关键帧、叠化 / wipe 等转场腿非恒等 mask.transform + 动画效果（窗内外）、mask 尺寸不符、无法判定透明度静帧、奇异 mask.transform 维持拒绝与原错误码；§4.1 迁移后的用例 |
| S8 | 节目音频 PCM：有 / 无 非恒等 mask.transform + 动画效果逐字节一致，打印 G47_S8_PCM_BYTES |

回归：G13、G26、G28、G33–G46 全部通过；§4.2 两处 G46 遗留失败按审核决定处理后再判定。

---

## 6. 红线与变更记录

- 零触碰 native/、schemas/、LICENSE.core、docs/implementation/、studio_editor_ui/、studio_peer_*、apps/ 与冻结测试；本提交零改动任何代码文件。
- 不把字幕或标记烧进预览或 MP4；不改音频链路。
- 仅云端 Linux CPU 本机口径；previewExportConsistent 整体仍为 false。
- **R1 自审**：基于 35e56a13 实码静态核对，确认缺口为 G38（非恒等 mask.transform + 静态效果）与 G46（恒等 mask.transform + 动画效果）的交集；给出方案 A（放开 G38 查询关键帧 + 三处转场腿守卫）、列出 §4.1 迁移清单，并如实记录 §4.2 在基线上实测到的 G37 D4 / G43 D5 两处 G46 遗留文档层失败。SDK 层现状以编码 RED 阶段实测为准。


---

## 7. R2 先红后绿 TDD 编码与验证实证（2026-12-20 Asia/Shanghai，仅限云端 Linux CPU 本机口径）

- **独立工作区 / 分支 / 基线**：`/workspace/studio-pec-g47-code-20261219`，分支 `jiujiu/pec-g47-mask-transform-animated-effects-keyframes-code-20261219`，基线 `35e56a13`，`remote.origin.pushurl = DISABLED`，本地提交，未推送、未合入。

### 7.1 变更文件
| 文件 | 变更 |
| --- | --- |
| `packages/studio_document/lib/s5_clip_mask_transform_effects.dart` | +14/-4：`clipMaskTransformWithSameClipEffectsSpec` 对同片段 crop / transform2d / colorBasic 的非空关键帧不再直接拒绝，改为复用 G13/G46 校验（`validatedTransformPoints` / `validatedRasterPoints`），非法关键帧维持 G13 原错误码；mask 自身关键帧仍在上方拒绝。新增 `import 'effect_registry.dart';`。 |
| `packages/studio_sdk/lib/studio_sdk.dart` | +45/-5：`_clipMaskTransformEffectsAdmitted` 增加 `assetDocument` 参数，动画同片段效果且该 clip 为外层完整工程文档中的转场腿（叠化或非叠化）时返回 false；`_transitionLegMaskState` 对动画同片段效果不归入 `g38TransformEffects`；`_applyTransformedClipMaskWithEffectsIfAny` 入口用外层完整工程文档保持转场腿「非恒等 mask.transform + 动画效果」fail-closed（隔离腿文档会剥离轨道转场）。 |
| `packages/studio_document/test/preview_export_consistency/g47_mask_transform_animated_effects_keyframes_20261219_test.dart` | 新增，D1–D5（360 行）。 |
| `packages/studio_sdk/test/preview_export_consistency/g47_mask_transform_animated_effects_keyframes_preview_export_20261219_test.dart` | 新增，S1–S8（1045 行）。 |

### 7.2 §4.1 旧断言迁移（均为本线非冻结测试）
文档层（5 个文件）：
1. §4.1 #1 `g38_mask_transform_effects_20261219_test.dart`：非恒等 mask.transform + crop 关键帧由拒绝迁移为 G38/G47 查询准入、`isSkippableClipMask` 为 true。
2. §4.1 #2 `g46_static_mask_animated_effects_keyframes_20261219_test.dart`：`clipMaskWithSameClipEffectsSpec` 拒绝保持不变；`clipMaskTransformWithSameClipEffectsSpec` 迁移为准入成功。
3. §4.2 G46 遗留 `g37_transition_clip_mask_effects_20261219_test.dart` D4（crop keyframes）：文档层查询不感知转场，迁移为文档层准入；转场腿拒绝仍由 SDK 外层文档守卫执行（G37 SDK 套件继续拒绝转场腿）。
4. §4.2 G46 遗留 `g43_transition_transparent_still_mask_effects_20261219_test.dart` D5（crop keyframes）：同上。
5. 回归中新发现 `g41_transition_mask_transform_effects_20261219_test.dart`（effect keyframes）：文档层 G38 查询迁移为准入；G41 SDK 套件继续拒绝转场腿。

SDK 层（4 个文件）：
6. §4.1 #3 `g38_mask_transform_effects_preview_export_20261219_test.dart` `s7-effectkf`（单轨视频）：由 `refused` 迁移为 `bothSides` 成功且预览 == 导出。
7. §4.1 #4 `g46_static_mask_animated_effects_keyframes_preview_export_20261219_test.dart` S7 第 1 项 `s7-tf`：迁移为两侧 `NO_ERROR`，并加三路一致断言。
8. §4.1 #5 `g42_transparent_still_mask_transform_effects_preview_export_20261219_test.dart` `s7-effectkf`：核实夹具为单轨透明静帧、无转场，迁移为 `bothSides`。
9. §4.1 #6 `g40_transparent_still_mask_transform_preview_export_20261219_test.dart` `s7-effectkf`：同上，迁移为 `bothSides`。

§4.1 #7 所列转场相关断言（G41 SDK、G39 文档/SDK 等）未迁移，继续保持拒绝。

### 7.3 先红后绿 TDD
- **RED（实现前，测试先落盘）**：
  - 文档层 D1–D5：`+1 -4`，`Some tests failed.`；D1、D2、D3 因现状 `UNSUPPORTED_EDIT_TECHNIQUE` 失败，D4 因非法关键帧实际抛 `UNSUPPORTED_EDIT_TECHNIQUE` 而非期望的 `KEYFRAME_OUT_OF_RANGE` 失败，D5 通过。
  - SDK S1–S8：`+1 -7`，`Some tests failed.`；S1–S6、S8 因 `UNSUPPORTED_EDIT_TECHNIQUE` 失败，S7（fail-closed）通过。
  - 基线文档层回归：`preview_export_consistency` 532 通过 / 2 失败（§4.2 两处 G46 遗留）。
- **GREEN（实现后）**：文档层 D1–D5 **5/5 All tests passed!**；SDK S1–S8 **8/8 All tests passed!**，`G47_S8_PCM_BYTES=768000`。

### 7.4 最终验证（2026-12-20 00:38–01:40 Asia/Shanghai）
- `dart analyze`：`studio_document` 改动实现 + 5 个迁移测试 + G47 新测试 → **No issues found!**；`studio_sdk` 改动实现 + 4 个迁移测试 + G47 新测试 → 0 error，`lib/studio_sdk.dart` 报 5 条 warning + 1 条 info（:731 unnecessary_non_null_assertion、:4914/:5374/:5422 unnecessary_cast、:5622 dead_code、:1268 implicit_call_tearoffs），与基线 `35e56a13` 同一文件的同 6 条诊断逐条一致（基线行号 :731/:4874/:5334/:5382/:5582/:1268），**G47 零新增**。
- `studio_document`：`dart test packages/studio_document/test/preview_export_consistency`（仓库根目录）→ **539/539 All tests passed!**。另跑整包 `dart test packages/studio_document/test` → 3508 通过 / 3 失败，3 处失败均为 `test/s1_offline_program_frame_export_test.dart` 的 `S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE`（`rgbaToYuv420 == null`，原生转换器未注册），加上 `LD_LIBRARY_PATH`/`STUDIO_MEDIA_LIBRARY` 仍失败；该文件不在 G47 改动范围。
- `studio_sdk` G34–G47 回归（`flutter test --no-pub --concurrency=1 --timeout 2x`，逐文件）：G34 9/9、G35 8/8、G36 8/8、G38 8/8、G39 8/8、G40 8/8、G41 8/8、G42 8/8、G43 8/8、G44 8/8、G45 8/8、G46 8/8、G47 8/8 均 EXIT=0；G37 在该轮因 S5 超过默认 1 分钟用例超时（`TimeoutException after 0:01:00`，S5 实测约 64 秒）EXIT=1，随后按同一 `--timeout 2x` 参数单独补跑 G37 → **8/8 All tests passed!**，EXIT=0。G37 文件本身未被 G47 修改。
- 迁移过程记录：第二轮回归中 G38/G40 SDK 迁移曾出现 `bothSides` 参数不足的编译错误，修正后第三轮及补跑均通过。
- 边界门禁：`s5_clip_mask_transform_effects.dart` 零 `dart:io` / `dart:ffi` / `dart:isolate` / `package:flutter/` import（仅第 11 行注释提及）；零触碰 `docs/implementation/`、`LICENSE.core`、`schemas/`、`apps/`、`native/`、`remainingAcceptance` 与冻结测试。

### 7.5 诚实口径
仅云端 Linux CPU 本机测试与静态分析口径；未完成六端真机、UI 接线、付费接口与商店发行验收；`previewExportConsistent` 整体仍为 **false**。
