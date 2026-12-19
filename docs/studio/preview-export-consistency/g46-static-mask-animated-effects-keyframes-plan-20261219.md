# PEC G46 纯文档规划 R1：静态恒等 transform 的 clip mask + 同片段动画 crop / transform2d / colorBasic 关键帧的预览 == 导出一致（2026-12-19 Asia/Shanghai）

> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**86cdf9ae**（feat/studio-foundation-20261125，已合入 PEC G45 b73535b7）。规划工作区 /workspace/studio-pec-g46-plan-20261219，分支 jiujiu/pec-g46-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **86cdf9ae** 实码为准，编码时按符号名重新定位。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理下述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。
> **核验方式**：R1 依据 86cdf9ae 实码静态核对；本轮未做运行时探针，RED 阶段以测试实际输出为准并记录。

---

## 0. 缺口确认与候选比较

| 候选 | 内容 | 判断 |
| --- | --- | --- |
| **1（选定）** | 静态、恒等 mask.transform 的 mask + 同片段动画 crop / transform2d / colorBasic 关键帧 | 文档层在 s5_clip_mask.dart:111 与 s5_clip_mask_effects.dart:117 直接拒绝；像素路径 G34 / G35 已按帧使用采样后的效果值，改动集中在准入与路由，范围最小 |
| 2 | mask 自身 transform / feather / opacity 关键帧 | 需要新增 mask 参数按帧插值与采样，且 G45 D3 / S7 锁定拒绝，范围更大，留后续 |
| 3 | mask 尺寸 ≠ 帧尺寸 | 改变 mask 语义（缩放 / 对齐策略），不是放开一个已定义子集，留后续 |

---

## 1. 86cdf9ae 实码锚点

| 位置（86cdf9ae） | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask.dart:102–116 | clipMaskSpec 要求同片段 crop / transform2d / colorBasic 缺省、禁用或恒等且静态；**:111** 效果 keyframes 非空即 UNSUPPORTED_EDIT_TECHNIQUE。该文件本身没有转场腿判定；转场腿判定在 SDK（见下）。 |
| packages/studio_document/lib/s5_clip_mask_effects.dart:110–118 | clipMaskWithSameClipEffectsSpec 允许非恒等静态效果，**:116–117** 效果关键帧仍拒绝（注释「keyframes stay refused」）。 |
| 同文件 **:125–142** clipMaskSameClipEffectsActive | 只看静态 parameters 是否非恒等（:138–139），不看 keyframes。动画效果若静态参数恒等、仅靠关键帧变化，会被判为「无效」，走不到 G34 路径。 |
| packages/studio_document/lib/s5_clip_mask.dart:148–176 isSkippableClipMask | clipMaskSpec 拒绝后依次尝试 G34 / G36 / G38 查询；G34 查询放开后 mask 才会被 admittedClipEffects 跳过。 |
| packages/studio_sdk/lib/studio_sdk.dart:1430–1448 | _applyStillAlphaIfAny 中 stillImageAlphaEffectsEligible 经 clipMaskSpec 抛出后，:1440 依赖 clipMaskSameClipEffectsActive 决定是否放行到后续 mask 路径。 |
| :1866–1872 | 非转场分支：clipMaskSameClipEffectsActive 为真时进入 _applyClipMaskWithEffectsIfAny。 |
| **:2513–2625** _applyClipMaskWithEffectsIfAny | :2520 取 G34 spec；:2534–2551 静帧透明度判定，可解码透明静帧转 :2546 _applyStillAlphaMaskWithEffectsIfAny（:2626，G35），无法判定透明度的静帧拒绝；:2564–2565 mask 尺寸 ≠ 帧尺寸拒绝；:2566–2572 重新采样未加效果的源帧；**:2574–2586** resampleMaskedSourceWithEffects 使用 **point.transform2d / point.rasterEffects**（已按交付帧采样的 G13 动画值）在源坐标施加 mask 后重采样。 |
| :2626 起 _applyStillAlphaMaskWithEffectsIfAny | G35 同样把 point.transform2d / point.rasterEffects 传入 resampleStillAlphaMaskWithEffects（约 :2653–2654）。 |
| :2247–2257 _clipIsTransitionLeg | 片段是 transitions 中任一转场的 leftClipId / rightClipId。 |
| :2262 _clipIsNonDissolveTransitionLeg | G45 新增，覆盖非叠化转场及 8 类以效果形式挂载的非叠化转场。 |
| packages/studio_document/test/preview_export_consistency/g34_clip_mask_effects_20261219_test.dart:344–359、:361–377 | D3 锁定 mask + crop 关键帧、mask + transform2d 关键帧拒绝。 |
| packages/studio_sdk/test/preview_export_consistency/g34_clip_mask_effects_preview_export_20261219_test.dart:941–956 | S8 锁定「Keyframed crop + mask」两侧非 NO_ERROR 且同码。 |
| packages/studio_sdk/test/preview_export_consistency/g35_still_alpha_mask_effects_preview_export_20261219_test.dart:912–937 | S7 锁定「Keyframed crop + mask on transparent still」两侧非 NO_ERROR 且同码。 |

**结论**：像素算法已能按帧处理动画效果；缺口在文档层准入（两处关键帧拒绝）、路由判定不感知关键帧，以及需要防止转场腿被顺带放开。

---

## 2. 范围

### 2.1 G46 纳入
- 单轨，以及多轨上层轨（PiP，coverage 模式）：clip 带静态、恒等 mask.transform、无 mask 关键帧的 clip mask；
- 同片段至少一个启用的 crop / transform2d / colorBasic 带 G13 已准入的 hold / linear 关键帧（可与其他静态非恒等同片段效果并存）；
- 素材为视频、不透明静帧，以及 G27 / G29 / G31 解码子集的可解码透明静帧（经 G35）；
- 含 invert mask 与静态 opacity（opacity 只施加一次）。

### 2.2 保持 fail-closed
- 非恒等 mask.transform + 动画效果关键帧（G36 / G38 路径）：UNSUPPORTED_EDIT_TECHNIQUE；
- mask 自身关键帧：UNSUPPORTED_EDIT_TECHNIQUE；
- 任何转场腿（叠化与 wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom）上的 mask + 动画效果关键帧，窗内与窗外：维持现状拒绝；非叠化转场维持既有 HANDLE_UNAVAILABLE / UNSUPPORTED_EDIT_TECHNIQUE 错误码；
- mask 尺寸 ≠ 帧尺寸、静帧尺寸 ≠ 帧尺寸：UNSUPPORTED_EDIT_TECHNIQUE；
- 无法判定透明度的静帧、originalBlobHash 缺失：UNSUPPORTED_EDIT_TECHNIQUE；
- 非法关键帧（非 hold / linear、越界、不在帧上）维持既有 G13 错误码；损坏 mask PNG 两侧同码非成功；
- 静态效果组合（G34 / G35 / G37 / G43）与 G13 无 mask 动画效果：逐字节不变。

---

## 3. 设计方案

### 3.1 方案 A（推荐）：纯 Dart 准入放开 + 路由感知关键帧 + 转场腿守卫
1. **studio_document / s5_clip_mask_effects.dart**：clipMaskWithSameClipEffectsSpec 的 :116–117 不再因同片段 crop / transform2d / colorBasic 关键帧拒绝；改为调用 G13 既有关键帧校验（validatedRasterPoints / validatedTransformPoints），非法关键帧维持原错误码。mask 自身关键帧（:80–81）继续拒绝。
2. **studio_document / s5_clip_mask.dart**：clipMaskSpec :111 保持拒绝（保证 G26 路径不会在效果之后施加 mask）；isSkippableClipMask 已在 clipMaskSpec 拒绝后回退到 G34 查询，无需额外改动，编码时以测试确认。
3. **clipMaskSameClipEffectsActive（:125–142）**：增加关键帧感知——启用的同片段 crop / transform2d / colorBasic 带非空 keyframes 时返回 true，使静态参数恒等的动画效果也进入 G34 / G35 路径。
4. **studio_sdk / studio_sdk.dart 转场腿守卫**：在进入 G34 路径前，若该 clip 在**外层完整工程文档**（assetDocument ?? document）中是任一转场腿（_clipIsTransitionLeg 或 _clipIsNonDissolveTransitionLeg），且其同片段效果带动画关键帧，则抛 UNSUPPORTED_EDIT_TECHNIQUE（非叠化转场保持既有错误码）。必须用外层文档判断，因为隔离腿文档已移除本轨转场。:1440 路由处同样受此守卫约束。
5. 像素路径完全复用 :2574–2586 与 G35，不新增像素算法；预览与导出共用同一采样路径，天然一致。

### 3.2 方案 B（不选）
| 方案 | 不选理由 |
| --- | --- |
| 在 native C++ 新增 mask + 关键帧渲染路径 | 需改 native/ 与 FFI、重建各端库；G34 已有等价纯 Dart 逐帧实现，超出本线纯 Dart 范围 |
| 把 mask 自身关键帧一并纳入 G46 | 需要 mask 参数按帧插值，且与 mask.transform 动画耦合，扩大回归面，不符合最小切片 |
| 只放开 clipMaskWithSameClipEffectsSpec，不改 clipMaskSameClipEffectsActive | 静态参数恒等的动画效果仍被路由拒绝，缺口未闭合 |

---

## 4. 既有测试迁移审计（86cdf9ae，均为本线非冻结测试）

1. g34_clip_mask_effects_20261219_test.dart D3 :344–359（crop 关键帧）与 :361–377（transform2d 关键帧）：由「拒绝 UNSUPPORTED_EDIT_TECHNIQUE」迁移为「clipMaskWithSameClipEffectsSpec 准入成功、isSkippableClipMask 为 true、admittedClipEffects 不抛」。
2. g34_clip_mask_effects_preview_export_20261219_test.dart S8 :941–956：迁移为三路 NO_ERROR 且预览 == 导出；同测试中 mask 尺寸不符等其余边界不变。
3. g35_still_alpha_mask_effects_preview_export_20261219_test.dart S7 :912–937：透明静帧纳入时迁移为成功且一致。
4. 转场相关的「effect keyframes」拒绝断言（G37 / G39 / G41 / G42 / G43 等）因转场腿守卫继续成立，不迁移。编码回归若发现其他锁定用例，先停下并在 R2 列出再送审。

---

## 5. 先红后绿 TDD 矩阵

RED：先落盘测试并运行，确认因现状 UNSUPPORTED_EDIT_TECHNIQUE 拒绝而失败，再实现。

### 5.1 文档层 D1–D5（packages/studio_document/test/preview_export_consistency/g46_static_mask_animated_effects_keyframes_20261219_test.dart）
| 编号 | 断言 |
| --- | --- |
| D1 | mask + 动画 crop（linear / hold）：clipMaskWithSameClipEffectsSpec 准入成功，isSkippableClipMask 为 true |
| D2 | mask + 动画 colorBasic、mask + 动画 transform2d、三者混合：同上；clipMaskSameClipEffectsActive 在静态参数恒等但有关键帧时为 true |
| D3 | clipMaskSpec 对 mask + 动画效果仍拒绝；clipRasterEffects / clipTransform2d 在给定 localTime 时返回按帧采样值 |
| D4 | mask 自身关键帧、非恒等 mask.transform + 动画效果、双 mask 维持 UNSUPPORTED_EDIT_TECHNIQUE；非法关键帧维持原错误码 |
| D5 | 静态 G34 组合与无 mask G13 动画效果的准入结果不变 |

### 5.2 SDK 端到端 S1–S8（packages/studio_sdk/test/preview_export_consistency/g46_static_mask_animated_effects_keyframes_preview_export_20261219_test.dart；预览取合成器帧与 previewTimelineAt，导出取真实 exportVideo preEncoderRgbaDiagnostic；--concurrency=1 --timeout 2x）
| 编号 | 断言 |
| --- | --- |
| S1 | 单轨视频 + mask + 动画 crop：多帧三路 NO_ERROR 且预览 == 导出，mask 边界随 crop 在源坐标移动 |
| S2 | 单轨视频 + mask + 动画 colorBasic / 动画 transform2d：多帧三路一致 |
| S3 | 不透明静帧 + mask + 动画效果；invert mask；静态 opacity 0.5 只施加一次 |
| S4 | 可解码透明静帧（G27 / G29 / G31）+ mask + 动画效果：三路一致，透明区保留 |
| S5 | 多轨上层轨视频 / 透明静帧 + mask + 动画效果：下层在遮罩区透出，previewTimelineAt == 导出 |
| S6 | 不变量：全 255 mask + 动画效果 == 无 mask 同动画效果逐字节；动画退化为常量 == 对应静态 G34 / G35 逐字节；关键帧取值随帧变化（首尾帧不同） |
| S7 | fail-closed：非恒等 mask.transform + 动画效果、mask 自身关键帧、叠化 / wipe 转场腿 mask + 动画效果（窗内外）、mask 尺寸不符、无法判定透明度静帧维持拒绝与原错误码；§4 迁移后的用例 |
| S8 | 节目音频 PCM：有 / 无 mask + 动画效果逐字节一致 |

回归：G13、G26、G28、G33、G34、G35、G36、G37、G38 及 G39–G45 全部通过。

---

## 6. 红线与变更记录

- 零触碰 native/、schemas/project.schema.json、LICENSE.core、docs/implementation/、remainingAcceptance 与冻结测试；不改 studio_editor_ui / studio_peer_ui / studio_peer_io。
- 不把字幕或标记烧进预览或 MP4；不改音频链路。
- 仅云端 Linux CPU 本机口径；previewExportConsistent 整体仍为 false。
- R1：基于 86cdf9ae 实码静态核对选定候选 1，给出方案 A、迁移清单与 TDD 矩阵；运行时现状以编码 RED 阶段实测为准。

---

## 7. R2 先红后绿 TDD 编码实证（2026-12-19 Asia/Shanghai，仅限云端 Linux CPU 本机口径）

- **独立工作区 / 分支 / 基线**：`/workspace/studio-pec-g46-code-20261219`，分支 `jiujiu/pec-g46-static-mask-animated-effects-keyframes-code-20261219`，基线 `86cdf9ae`，`remote.origin.pushurl = DISABLED`，未推送、未合入。
- **RED 实证（改产品代码前先写测试并运行）**：
  - `studio_document` D1–D5：`RED_DOC_EXIT=1`（D1–D4 均因 `s5_clip_mask_effects.dart:117` 现状 `UNSUPPORTED_EDIT_TECHNIQUE` 失败，D5 通过）；
  - `studio_sdk` S1–S8：`RED_SDK_EXIT=1`（S1–S6、S8 均因 `UNSUPPORTED_EDIT_TECHNIQUE` 失败）。
- **GREEN 实现（方案 A，纯 Dart）**：
  1. `packages/studio_document/lib/s5_clip_mask_effects.dart`：`clipMaskWithSameClipEffectsSpec` 放开同片段 `crop` / `transform2d` / `colorBasic` 关键帧并接入既有 G13 校验（`validatedTransformPoints` / `validatedRasterPoints`，非法关键帧维持原错误码）；新增 `clipMaskHasAnimatedSameClipEffects`；`clipMaskSameClipEffectsActive` 增加非空关键帧感知；
  2. `packages/studio_sdk/lib/studio_sdk.dart`：在 `_transitionLegMaskState`、`_applyClipMaskWithEffectsIfAny` 及 `_applyStillAlphaIfAny` / `_applyStillAlphaMaskIfAny`（经 `_clipMaskEffectsAdmittedOutsideTransitions`，使用外层完整工程文档 `assetDocument`）守住转场腿（叠化与非叠化）的 mask + 动画效果关键帧 fail-closed，同时放行静帧在单帧采样值恰好退化为恒等时的 G27/G28 路由；
  3. 仅迁移 §4 列出的 3 处非冻结断言（G34 D3 `:344–359`/`:361–377`、G34 S8 `:941–956`、G35 S7 `:912–937`），其余转场与 fail-closed 断言零改动。
- **GREEN 验证与回归（云端 Linux CPU 本机口径）**：
  - `dart analyze`：`studio_document`（`s5_clip_mask_effects.dart` + G46/G34 测试）与 `studio_sdk`（G46/G34/G35 测试）均 **`No issues found!`**（`lib/studio_sdk.dart` 0 新增告警）；
  - `studio_document`：G46 D1–D5 **`5/5 All tests passed!`**；G34 + G45 回归 **`11/11 All tests passed!`**；
  - `studio_sdk`（`--concurrency=1 --timeout 2x`）：G46 S1–S8 **`8/8 All tests passed!`**（S8 节目音频 PCM 逐字节一致：`G46_S8_PCM_BYTES=768000`）；G34 + G35 + G45 回归 **`25/25 All tests passed!`**；
  - 边界检查：`BOUNDARY_CLEAN_0_HITS`、`DOCS_IMPL_0_HITS`，零触碰 `native/`、`schemas/project.schema.json`、`LICENSE.core`、`docs/implementation/`、`studio_editor_ui`、`studio_peer_ui`、`studio_peer_io`、`apps/` 与冻结测试；`previewExportConsistent` 整体仍为 `false`。
