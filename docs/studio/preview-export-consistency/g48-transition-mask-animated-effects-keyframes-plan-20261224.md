# PEC G48 纯文档规划 R1：转场窗口腿上静态遮罩（恒等 / 非恒等 mask.transform）+ 同片段动画 crop / transform2d / colorBasic 关键帧的预览 == 导出一致（2026-12-24 Asia/Shanghai）

> **状态**：R1 纯文档规划，提交 Studio开发 四方 4/4 审阅。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：规划工作区 /workspace/studio-pec-g48-plan-20261224，分支 jiujiu/pec-g48-transition-mask-animated-effects-keyframes-plan-20261224，基线 **88e20244**（feat/studio-foundation-20261125），remote.origin.pushurl = DISABLED。下文实码行号以 G47 代码 **302a5982** 为准（只读核验 /workspace/studio-pec-g47-code-20261219）；编码阶段在 G47 302a5982 经 4/4 复测合入主线后的最新 HEAD 起分支，按符号名重新定位行号。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理下述子集。仅云端 Linux CPU 本机验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。
> **核验方式**：R1 依据 302a5982 实码静态核对；SDK 层现状以编码 RED 阶段实测为准并记录。

---

## 1. 背景与实码锚点（302a5982）

G46 准入了「恒等 mask.transform 静态遮罩 + 同片段动画 crop / transform2d / colorBasic 关键帧」，G47 准入了「非恒等静态 mask.transform + 同片段动画关键帧」，两者都只覆盖**转场窗口之外**的片段；转场腿上的同一组合仍被 SDK 外层守卫拒绝（见 §4.1 的 9 处旧断言）。G48 的缺口就是这一交集：转场腿上「静态遮罩 + 动画同片段效果关键帧」。

| 锚点 | 位置（302a5982） | 含义 |
| --- | --- | --- |
| 逐帧求值 | packages/studio_document/lib/timeline_graph.dart:252–263 | 按片段本地时间 clipCrop / clipTransform2d / clipRasterEffects 求值关键帧，产出该帧的静态效果值 |
| 隔离腿烘焙 | packages/studio_document/lib/s5_upper_dissolve_layer.dart:74–77、239–308 | projectJsonWithIsolatedTransitionLeg 把腿上 opacity / transform2d / crop / colorBasic 及其关键帧替换为 [leg] 已求值的静态值（opacity 固定 1.0），避免范围扩展改变关键帧本地时间原点；:70、:211–216 只保留腿片段并移除本轨转场 |
| 转场腿遮罩状态 | packages/studio_sdk/lib/studio_sdk.dart:1955 _transitionLegMaskState；:1970 | 仅当 !clipMaskHasAnimatedSameClipEffects 时返回 g34Effects |
| 同上 | :1992–1996 | PEC G47 注释：非恒等 mask.transform 腿上的动画同片段效果关键帧仍拒绝（G41 只覆盖静态效果） |
| 外窗守卫 1 | :1447–1454 | 捕获后按 outerJson = assetDocument 判定转场腿并 rethrow |
| 外窗守卫 2 | :2116–2121 | 恒等遮罩 + 同片段效果准入判定，动画且为转场腿时返回 false |
| 外窗守卫 3 | :2141–2146 | 非恒等 mask.transform + 同片段效果准入判定，同上 |
| 外窗守卫 4 | :2173–2178 | _applyTransformedClipMaskWithEffectsIfAny 内，动画且为转场腿时抛 UNSUPPORTED_EDIT_TECHNIQUE |
| 外窗守卫 5 | :2614–2619 | 恒等遮罩 + 同片段效果应用路径，同上 |
| 透明静帧 | :2408–2415 _clipAllowsTransparentStillMaskTransform | 非 dissolve 转场腿返回 false；非转场或 dissolve-only 腿放行（G45） |
| 隔离腿回调（预览） | :1252–1261，:1256 assetDocument: doc，:1259–1260 allowTransparentStillMaskTransform: _isolatedLegIsDissolveOnly(...) | 多轨上层轨隔离腿采样传入的 doc 是隔离腿文档 |
| 隔离腿回调（导出） | :5548–5567，:5559 assetDocument: sampledLeg，:5562–5566 同上 | 同上 |

**上层轨 1256 / 5559 核验结果（静态核对，待 RED 实测确认）**：两处隔离腿回调都把**隔离腿文档自身**作为 assetDocument 传入，而隔离腿文档已移除本轨转场（s5_upper_dissolve_layer.dart:70、:211–216）。因此 5 处「外窗守卫」在上层轨隔离腿采样中读到的 outerJson 很可能看不到本轨转场；单轨与多轨底层可见轨转场则走完整工程文档，守卫生效。推论：上层轨转场腿 + 遮罩 + 动画关键帧在 G47 上**可能已经不被拒绝**，或由其他路径拒绝。编码 RED 阶段须先实测上层轨 dissolve / wipe 用例的当前行为并记录；若已成功，G48 对该形态只补「预览 == 导出」一致性断言，不重复放行。

## 2. 范围与非目标

### 2.1 G48 纳入
- 转场窗口腿上的**静态遮罩**（恒等与非恒等可逆 mask.transform）+ **同片段动画** crop / transform2d / colorBasic 关键帧。
- dissolve 与 8 种非 dissolve 转场（wipe / luma wipe / push / slide / dip to color / iris wipe / clock wipe / zoom）的**不透明视频与不透明静帧**腿；左腿、右腿、双腿。
- **dissolve** 腿上的**可解码透明静帧**（沿用 G43 / G45 的 dissolve-only 放行）。
- 单轨与多轨（底层可见轨、上层轨）转场；窗内帧与窗外帧（含此前「预览可用 / 导出拒绝」或相反的窗外帧）。
- 静态 opacity（只应用一次）、invert 遮罩。

### 2.2 保持 fail-closed（非目标）
- mask 自身关键帧；遮罩尺寸不匹配；损坏遮罩；奇异（不可逆）或非法 mask.transform：UNSUPPORTED_EDIT_TECHNIQUE。
- 不可判定静帧：保持拒绝。
- 非 dissolve 转场腿上的透明静帧：保持 HANDLE_UNAVAILABLE。
- 两个遮罩、缺失遮罩 blob 等既有拒绝不变。
- 不改音频链路、不改 UI、不改转场像素合成器。

## 3. 方案对比与选型

### 3.1 方案 A（推荐）：仅放行准入守卫，复用现有逐帧隔离腿采样
- 放行 §1 中的守卫：_transitionLegMaskState :1970 与 :1992–1996 允许动画同片段效果进入对应腿状态；5 处外窗守卫（:1447–1454、:2116–2121、:2141–2146、:2173–2178、:2614–2619）不再因「动画 + 转场腿」拒绝。
- 像素路径复用现状：timeline_graph.dart:252–263 逐帧求值关键帧；隔离腿文档在 s5_upper_dissolve_layer.dart:74–77、239–308 烘焙为该帧静态值；随后走 G37 / G41 / G43 / G45 已验证的腿上遮罩 + 静态效果路径。
- 透明静帧仍由 :2408–2415 与 _isolatedLegIsDissolveOnly（:1259、:5562）限定为 dissolve-only。
- 零像素引擎改动，改动面最小，易回归。

### 3.2 方案 B（放弃）：重写转场像素合成器
在转场合成器内重新实现逐帧关键帧 + 遮罩采样，改动面大、与既有腿路径重复、回归风险高，放弃。

## 4. 既有测试迁移审计

### 4.1 预期需迁移（均为本线非冻结 SDK 测试，302a5982 行号；目录 packages/studio_sdk/test/preview_export_consistency/）

| # | 文件:行号 | 所在用例 | 当前预期 | 迁移后预期 |
| --- | --- | --- | --- | --- |
| 1 | g37_transition_clip_mask_effects_preview_export_20261219_test.dart:968–993 | S7（:917 fail-closed boundaries…）「Effect keyframes + mask inside window」，dissolve，恒等遮罩 + crop 关键帧，f15 | 两侧非 NO_ERROR 且错误码相同 | 两侧 NO_ERROR，预览 == 导出 |
| 2 | g39_transition_mask_transform_preview_export_20261219_test.dart:953–982 | S7（:850 fail-closed boundaries and regressions）第 6 项「Effect keyframes」，dissolve，非恒等 mask.transform [1,0,0,1,4,0] + crop 关键帧，f15 | 同上拒绝 | 两侧 NO_ERROR，预览 == 导出 |
| 3 | g41_transition_mask_transform_effects_preview_export_20261219_test.dart:976–1005 | S7（:885 fail-closed boundaries and regressions）第 5 项「Effect keyframes + mt」，dissolve，非恒等 mask.transform + crop 关键帧，f15 | 同上拒绝 | 两侧 NO_ERROR，预览 == 导出 |
| 4 | g43_transition_transparent_still_mask_effects_preview_export_20261219_test.dart:1071–1094 | S7（:1024 fail-closed boundaries…）第 3 项「Effect keyframes」，dissolve，透明静帧 + 恒等遮罩 + crop 关键帧，f15 | refusedSame 拒绝 | 两侧 NO_ERROR，预览 == 导出 |
| 5 | g44_no_mask_dissolve_transparent_still_alpha_preview_export_20261219_test.dart:1114–1135 | S7（:1073 fail-closed…）第 3 项「Keyframed effect with mask on transparent still dissolve leg」，f15 | refusedSame 拒绝 | 两侧 NO_ERROR，预览 == 导出 |
| 6 | g46_static_mask_animated_effects_keyframes_preview_export_20261219_test.dart:886–898 | S7（:833 fail-closed boundaries…）第 3 项，dissolve 腿 + 恒等遮罩 + 动画 crop，f15 / f2 | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 两侧 NO_ERROR，预览 == 导出 |
| 7 | g46_static_mask_animated_effects_keyframes_preview_export_20261219_test.dart:900–912 | 同 S7 第 4 项，wipe 腿 + 恒等遮罩 + 动画 crop，f15 / f2 | 两侧非 NO_ERROR 且错误码相同 | 两侧 NO_ERROR，预览 == 导出 |
| 8 | g47_mask_transform_animated_effects_keyframes_preview_export_20261219_test.dart:926–938 | S7（:876 fail-closed boundaries…）第 3 项，dissolve 腿 + 非恒等 mask.transform（默认 _tf = [1,0,0,1,10,0]）+ 动画 crop，f15 / f2 | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 两侧 NO_ERROR，预览 == 导出 |
| 9 | g47_mask_transform_animated_effects_keyframes_preview_export_20261219_test.dart:940–952 | 同 S7 第 4 项，wipe 腿 + 非恒等 mask.transform + 动画 crop，f15 / f2 | 两侧非 NO_ERROR 且错误码相同 | 两侧 NO_ERROR，预览 == 导出 |

迁移规则：只改上述断言与相邻注释，保留用例名中的其余失败闭合项（mask 自身关键帧、尺寸不匹配、损坏 / 不可判定、奇异变换）继续断言拒绝；每处在注释中标注「PEC G48 migration」。若 RED 实测发现其他旧断言受影响，按同样规则补记。

### 4.2 文档层零迁移
文档层查询不感知转场：G47 已把 g37 D4、g39 D4、g41 D4、g43 D5 中「转场腿 + 效果关键帧」的文档层断言迁移为「文档层准入、animated 标志为真，转场腿拒绝由 SDK 外层守卫执行」。转场腿拒绝只存在于 studio_sdk 的 5 处守卫与 _transitionLegMaskState，因此 G48 预期文档层零迁移、零新增文档层产品改动；编码时以 studio_document PEC 全套回归实测确认。

## 5. 严格先红后绿 TDD 验收计划

### 5.1 SDK 端到端 S1–S8（packages/studio_sdk/test/preview_export_consistency/g48_transition_mask_animated_effects_keyframes_20261224_test.dart；三路一致指合成器 previewFrame == previewTimelineAt == 真实 exportVideo encodeS1 的 preEncoderRgbaDiagnostic；--concurrency=1 --timeout 2x）
- **S1**：单轨 dissolve，左腿视频 + 恒等遮罩 + 动画 crop：窗内 f12 / f15 / f18 三路一致，且关键帧使帧随时间变化。
- **S2**：单轨 dissolve，右腿 / 双腿 + 非恒等 mask.transform + 动画 colorBasic / transform2d；invert；静态 opacity 0.5 只应用一次。
- **S3**：8 种非 dissolve 转场，左 / 右腿，恒等与非恒等 mask.transform + 动画关键帧：窗内三路一致。
- **S4**：不透明静帧腿 + 遮罩 + 动画关键帧（dissolve 与非 dissolve）。
- **S5**：dissolve 腿透明静帧 + 恒等 / 非恒等 mask.transform + 动画关键帧；多轨底层可见轨与上层轨转场（上层轨先记录 RED 现状，见 §1）。
- **S6**：窗外帧 f2 / f28 与 S1–S5 同工程三路一致；不变量：全 255 遮罩 == 无遮罩；常量关键帧 == 对应静态 G37 / G41 / G43 结果；恒等 mask.transform == 恒等遮罩路径。
- **S7**：失败闭合保留：mask 自身关键帧、尺寸不匹配、损坏遮罩、奇异 mask.transform、不可判定静帧两侧同码拒绝；非 dissolve 腿透明静帧 HANDLE_UNAVAILABLE；G46 / G47 非转场用例回归。
- **S8**：节目音频 PCM 逐字节一致（有 / 无腿上遮罩 + 动画关键帧），G48_S8_PCM_BYTES=768000。

### 5.2 回归
- studio_document：PEC 全套 539/539 通过（文档层预期零迁移）。
- studio_sdk：G34–G47 全套 PEC 回归通过（含 §4.1 迁移后的 9 处）。
- dart analyze 对改动文件 No issues found。
- 先红：S1–S6 与 §4.1 迁移断言在 G47 代码上失败；后绿：实现方案 A 后全部通过。RED / GREEN 输出记入本文档 §7。

## 6. 红线与变更记录

- 零触碰 native/、schemas/、LICENSE.core、docs/implementation/、studio_editor_ui/、studio_peer_*、apps/ 与冻结测试；本提交零改动任何代码文件。
- 不把字幕或标记烧进预览或 MP4；不改音频链路。
- 仅云端 Linux CPU 本机口径；previewExportConsistent 整体仍为 false。
- **R1**：基于 302a5982 实码静态核对，确认缺口为转场腿上「静态遮罩（恒等 / 非恒等 mask.transform）+ 动画同片段效果关键帧」；给出方案 A、§4.1 的 9 处 SDK 迁移清单，并记录上层轨 1256 / 5559 隔离腿回调以隔离腿文档作为 assetDocument 的核验结果（待 RED 实测）。

---

## 7. R2 编码与先红后绿 TDD 实测留证（2026-12-24 Asia/Shanghai）

- **编码工作区 / 分支 / 基线**：`/workspace/studio-pec-g48-code-20261224`，分支 `jiujiu/pec-g48-transition-mask-animated-effects-keyframes-code-20261224`，基线 `a334744e`（G47 合入主线 HEAD），`remote.origin.pushurl = DISABLED`，未推送。
- **新增 SDK 测试**：`packages/studio_sdk/test/preview_export_consistency/g48_transition_mask_animated_effects_keyframes_preview_export_20261224_test.dart`（S1–S8）。
- **严格先红（RED，改动 `studio_sdk.dart` 之前实测）**：
  - 命令：`flutter test --no-pub --concurrency=1 --timeout 2x test/preview_export_consistency/g48_transition_mask_animated_effects_keyframes_preview_export_20261224_test.dart`
  - 结果：**`exit=1`（`+1 -7`）**：
    - S1（dissolve + 恒等遮罩 + 动画 crop）：`UNSUPPORTED_EDIT_TECHNIQUE`（`studio_sdk.dart:2618` `_applyClipMaskWithEffectsIfAny`）；
    - S2（dissolve + 非恒等 `mask.transform` + 动画 transform2d/colorBasic）：`UNSUPPORTED_EDIT_TECHNIQUE`（`studio_sdk.dart:2177` `_applyTransformedClipMaskWithEffectsIfAny`）；
    - S3（8 种非 dissolve 转场）：`UNSUPPORTED_EDIT_TECHNIQUE`（`studio_sdk.dart:2618`）；
    - S4（dissolve + 透明静帧 G27）：`UNSUPPORTED_EDIT_TECHNIQUE`（`studio_sdk.dart:1481` 外窗守卫 1 rethrow）；
    - S5（多轨底层可见轨与上层轨）：`UNSUPPORTED_EDIT_TECHNIQUE`（`studio_sdk.dart:2177`）；
    - **上层轨 `:1256` / `:5559` RED 实测结论**：
      - `G48_S5_UPPER_DISSOLVE_F15_CODES=NO_ERROR/UNSUPPORTED_EDIT_TECHNIQUE`
      - `G48_S5_UPPER_WIPE_F15_CODES=NO_ERROR/UNSUPPORTED_EDIT_TECHNIQUE`
      - 证实 §1 静态核验推论并细化：在 G47（`a334744e`）上，上层轨转场腿在窗内 `f15` 预览时因 `:1256` 传入已剥离本轨转场的隔离腿文档而返回 `NO_ERROR`，但真实 `exportVideo` 扫描全片（含窗外帧走完整工程文档）时仍于 `studio_sdk.dart:2177` 抛 `UNSUPPORTED_EDIT_TECHNIQUE`，存在窗内预览可用 / 导出拒绝的不一致；
    - S6（不变量）：`UNSUPPORTED_EDIT_TECHNIQUE`（`studio_sdk.dart:2177`）；
    - S7（失败闭合边界）：**PASSED**（6 项 fail-closed 全部维持）；
    - S8（节目音频 PCM）：在单轨视频带效果上被 `admittedAudioClipEffects` 拒绝后改按 G45/G47 口径（底层纯音视频轨 + 上层转场不透明静帧腿）。
- **最小方案 A 放行与先红后绿（GREEN）**：
  - 仅修改 `packages/studio_sdk/lib/studio_sdk.dart` 7 处 `clipMaskHasAnimatedSameClipEffects` 转场腿拒绝守卫（`_transitionLegMaskState` 2 处 + 5 处外窗守卫），完整保留 `mask` 自身关键帧、尺寸不匹配、损坏遮罩、奇异 `mask.transform`、不可判定静帧与非 dissolve 腿透明静帧 `HANDLE_UNAVAILABLE`。
  - G48 S1–S8：**`8/8 All tests passed!`**，`G48_S5_UPPER_DISSOLVE_F15_CODES=NO_ERROR/NO_ERROR`、`G48_S5_UPPER_WIPE_F15_CODES=NO_ERROR/NO_ERROR`、`G48_S8_PCM_BYTES=768000`。
- **§4.1 9 处非冻结 SDK S7 迁移**：已按计划逐一迁移 G37（1）、G39（1）、G41（1）、G43（1）、G44（1）、G46（2）、G47（2）共 9 处，均附 `PEC G48 migration` 注释并保留其余 fail-closed 断言，零触碰冻结测试。
- **静态分析与全量回归（仅云端 Linux CPU 本机口径）**：
  - `dart analyze`：全部 8 份新增/迁移测试文件 **`No issues found!`**；`lib/studio_sdk.dart` 相对 `a334744e` **0 新增诊断**（仅保留 6 处既有告警/提示）。
  - `studio_document` PEC 全套（工作区根目录执行）：**`539/539 All tests passed!`**（零文档层改动与迁移）。
  - `studio_sdk` PEC G34–G48 全部 15 套（`flutter test --no-pub --concurrency=1 --timeout 2x`）：
    - G34 `9/9`、G35 `8/8`、G36 `8/8`、G37 `8/8`、G38 `8/8`、G39 `8/8`、G40 `8/8`、G41 `8/8`、G42 `8/8`、G43 `8/8`、G44 `8/8`、G45 `8/8`、G46 `8/8`、G47 `8/8`、G48 `8/8` → 合计 **`121/121 All tests passed!`**。
- **边界与诚实口径**：零触碰 `native/`、`schemas/`、`LICENSE.core`、`docs/implementation/`、`studio_editor_ui/`、`studio_peer_*`、`apps/`、`studio_document/` 与冻结测试；仅限云端 Linux CPU 本机验证，不宣称六端真机或 UI 接线验收，`previewExportConsistent` 整体仍为 `false`。
