# PEC G39 纯文档规划：转场窗口内非恒等、可逆、静态 mask.transform（同片段效果恒等 / 缺省）的预览==导出一致（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待 @字幕导出 @音频 @跨端 @美术设计 四方审阅齐 4/4 后，再基于届时最新主线进入 TDD 编码）。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**ef7191bd**（feat/studio-foundation-20261125 当前 HEAD；已合入 PEC G37 99535d02 → 3bb10d50、PEC G38 76cc8962 → 1e8f1e3f）。规划工作区 /workspace/studio-pec-g39-plan-20261219，分支 jiujiu/pec-g39-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **ef7191bd** 为准；后续合入可能使行号平移，编码时按符号名定位。
> **与 G36 / G37 / G38 的关系**：G36 处理非恒等 mask.transform（非转场）；G37 处理转场窗口内恒等 transform 的 mask + 非恒等静态效果；G38 处理非恒等 mask.transform + 同片段非恒等静态效果（非转场）。G39 处理**转场窗口内、非恒等可逆静态 mask.transform、同片段效果恒等 / 缺省**，与 G36 / G37 / G38 零重叠。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理上述子集。探针在 **1e8f1e3f**（G38 合入后、ef7191bd 之前）执行；git diff 1e8f1e3f..ef7191bd 仅含 UI / 跨端合入，不涉及 studio_document 的 mask 文件与 studio_sdk.dart 采样路径，故结论适用于 ef7191bd。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 0. 缺口选择依据

| 候选 | 实码核对 | 结论 |
| --- | --- | --- |
| 转场窗口内非恒等 mask.transform，同片段效果恒等 / 缺省 | _transitionLegMaskState（studio_sdk.dart:1840–1865）只接受 G26 mask 与 G34 mask + 非恒等静态效果；clipMaskSpec 在 s5_clip_mask.dart:83–88 拒绝非恒等 transform 后，:1850–1861 只尝试 clipMaskWithSameClipEffectsSpec，从不尝试 G36 clipMaskTransformSpec，随后 rethrow | **未实现，选为本刀**（G37 §3.6、G38 §3.6 均列为未解决） |
| 转场窗口内非恒等 mask.transform + 同片段非恒等静态效果 | G38 × 转场，留给 G40 | 不做 |
| 透明静帧 + 非恒等 mask.transform | G36 在非转场即拒绝（G36 SDK S5） | 不做 |

---

## 1. 现状与精确缺口

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 状态 |
| --- | --- | --- |
| G26 | 片段 mask：静态、transform 恒等、同片段效果缺失 / 禁用 / 恒等且静态、非转场 | 已合入 |
| G30 / G32 | 叠化 / 非叠化转场窗口内的 G26 mask | 已合入 |
| G34 / G35 | mask + 非恒等静态效果（视频 / 不透明静帧；透明静帧），非转场 | 已合入 |
| G36 | 非恒等可逆静态 mask.transform，同片段效果恒等 / 缺省，非转场 | 已合入 |
| G37 | 转场窗口内 mask（transform 恒等）+ 非恒等静态效果 | 已合入 3bb10d50 |
| G38 | 非恒等 mask.transform + 同片段非恒等静态效果，非转场 | 已合入 1e8f1e3f |

### 1.2 精确缺口

| 组合 | ef7191bd | G39 |
| --- | --- | --- |
| 转场窗口内 G26 mask（transform 恒等） | 成功（G30 / G32） | 不改（回归，逐字节） |
| 转场窗口内 mask + 非恒等静态效果（transform 恒等） | 成功（G37） | 不改（回归） |
| 非恒等 mask.transform，非转场 | 成功（G36） | 不改（回归） |
| **dissolve 窗口内视频腿 / 不透明静帧腿 + 非恒等可逆静态 mask.transform，同片段效果恒等 / 缺省（左 / 右 / 双腿）** | **窗内两侧 UNSUPPORTED_EDIT_TECHNIQUE；窗外预览 NO_ERROR、导出 UNSUPPORTED_EDIT_TECHNIQUE** | **本刀** |
| **8 种非叠化转场（wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom）窗口内视频腿同上** | **同上** | **本刀** |
| 同上但透明静帧腿 | 两侧拒绝（窗外亦拒绝，G36 边界） | 不做 |
| 同上叠加同片段非恒等静态效果 | 两侧拒绝 | 不做（G40） |

### 1.3 拒绝点与实测错配（探针）

| 位置 | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask.dart:83–88 clipMaskSpec | :83 transform 非 6 元即 _refuse()；:85–87 逐项不等于 [1, 0, 0, 1, 0, 0] 即 _refuse()（:27 _refuse 抛 UNSUPPORTED_EDIT_TECHNIQUE）。 |
| s5_clip_mask.dart:122 起 isSkippableClipMask | G36 回退分支调用 clipMaskTransformSpec，非恒等 transform + 效果恒等 / 缺省已被准入。**文档层准入已放行**，拒绝不在文档层。 |
| packages/studio_sdk/lib/studio_sdk.dart:1695–1701 _applyClipMaskIfAny 转场分支 | point.secondary != null 时对两腿调用 _transitionLegMaskState（:1840–1865）；非恒等 transform 腿在此 rethrow UNSUPPORTED_EDIT_TECHNIQUE。**这是窗内两侧拒绝的直接位置**（探针 4 栈：s5_clip_mask.dart:27 → :88 → studio_sdk.dart:1846 → :1699）。 |
| studio_sdk.dart:1727 / :1737 _composeMaskedDissolveLegs / _composeMaskedNonDissolveLegs；_sampleIsolatedTransitionLeg | 分类通过后，两腿在隔离单片段工程（projectJsonWithIsolatedTransitionLeg，s5_upper_dissolve_layer.dart:79）上经共享采样路径取样；隔离腿 secondary == null，会到达 :1746–1778 的 G36 分支并由 _applyTransformedClipMaskIfAny（:2022 起）施加变换 mask。mask 效果不在 _bakedClipEffectTypes（s5_upper_dissolve_layer.dart:47–51），隔离工程保留 mask 及其 transform。 |
| studio_sdk.dart:2022 起 _applyTransformedClipMaskIfAny | 图片资产非不透明（含无法判定）→ UNSUPPORTED_EDIT_TECHNIQUE；mask 尺寸 ≠ 帧尺寸 → UNSUPPORTED_EDIT_TECHNIQUE。 |
| studio_sdk.dart:1868–1894 _refuseNonOpaqueStillTransitionLeg | G37 的 g34Effects 腿透明静帧守卫；G39 不依赖它（G36 分支自带同等判定）。 |
| s1_native_cpu_frame_source.dart:401 起 upperTrack*Admitted 分支 | 多轨**上层**轨转场先隔离两腿再经 previewLayerDocumentAt 取样，隔离腿走非转场 G36 路径；**最底可见轨**转场落到 sampleLayer(singleDoc)（约 :1168–1182），保留转场点并进入 _transitionLegMaskState。此为实码推断，上层轨是否已成功需在编码 RED 阶段实测确认。 |
| 非叠化转场静帧腿 | 准入 requireWipeTransitionProfile（wipe_transition.dart:191）对静帧腿抛 HANDLE_UNAVAILABLE，无 mask 亦然（探针 4 栈经 local_admission.dart:75、timeline_graph.dart:64）。 |

**探针（云端 Linux CPU 本机，1e8f1e3f；临时探针文件运行后已删除，工作区干净）**：单轨 red [0..0.5s) → green [0.5s..1s)，转场窗口中点帧 15，窗外帧 2 / 28；mask transform [1, 0, 0, 1, 4, 0] 或 [2, 0, 0, 1, 0, 0]。

| 工程 | 帧 15 预览 | 帧 15 导出 | 帧 2 / 28 预览 | 帧 2 / 28 导出 |
| --- | --- | --- | --- | --- |
| dissolve，左腿视频 + mt | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| dissolve，右腿视频 + mt | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| dissolve，双腿视频 + mt | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| dissolve，左腿不透明静帧 + mt | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| dissolve，左腿视频 + mt + crop（非恒等效果） | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | NO_ERROR | UNSUPPORTED_EDIT_TECHNIQUE（G40） |
| dissolve，左腿透明静帧 + mt | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |
| dissolve，左腿透明静帧 + 恒等 transform mask（对照） | NO_ERROR | NO_ERROR | NO_ERROR | NO_ERROR |
| wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom，左腿或右腿视频 + mt | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| wipe / push / lumaWipe，不透明或透明静帧腿（任意 mask） | HANDLE_UNAVAILABLE | HANDLE_UNAVAILABLE | HANDLE_UNAVAILABLE | HANDLE_UNAVAILABLE |

窗外导出失败的原因（同 G37 §1.3）：导出逐帧渲染整条时间线，经过窗内帧时在 _transitionLegMaskState 抛错；预览只渲染被请求的窗外帧，该帧 secondary == null，走 G36 成功。因此这既是功能缺口，也是一处真实的预览 / 导出分歧。

### 1.4 坐标与合成语义

- mask.transform 沿用 G36 约定：Canvas / SVG [a, b, c, d, e, f]，把 mask 像素坐标映射到源像素坐标；G36 在帧上逐输出像素逆映射双线性取覆盖率。
- 本刀限定同片段 crop / transform2d / colorBasic 恒等 / 缺省 / 禁用且静态，腿帧几何即源几何，G36 在腿帧上施加与在源坐标施加等价。
- 各腿施加一次变换 mask 后，进入 G30 / G32 既有合成函数；转场进度只决定两腿如何合成，腿 opacity 施加位置与 G30 / G32 相同、只施加一次。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A** | 在 _transitionLegMaskState 中，clipMaskSpec 与 clipMaskWithSameClipEffectsSpec 都拒绝后，尝试 G36 clipMaskTransformSpec；返回非 null 则分类为新增状态 g36Transform，继续进入既有 _composeMaskedDissolveLegs / _composeMaskedNonDissolveLegs。隔离腿经共享路径到达 G36 分支，由 _applyTransformedClipMaskIfAny 施加变换 mask，并自带透明 / 无法判定静帧与 mask 尺寸守卫。studio_document 不改产品逻辑，只新增文档层测试断言转场工程腿的准入与隔离工程保留 transform | 复用 G36 数学与 G30 / G32 合成，零新像素算法；两腿都不是 g36Transform 时代码路径不变，G30 / G32 / G37 逐字节不变；同时修复窗外「预览成功、导出失败」；透明静帧由 G36 分支继续拒绝 | 需要给 _TransitionLegMaskState 增加枚举值；需实测多轨上层轨现状 | **推荐** |
| B | 在隔离腿工程上把变换后的 mask 烘焙成新 blob，再按 G26 mask 转场渲染 | 分类少改 | 写 blob、改工程 JSON，破坏只读采样；8 位中间量化带来误差 | 否决 |
| C | 放宽 clipMaskSpec 接受非恒等 transform | 少写判断 | clipMaskSpec 的其他调用方（G26 分支、G27 / G28 静帧谓词）会把变换 mask 当作恒等 mask 逐像素施加，产生错误像素 | 否决 |
| D | 修改 native 转场渲染支持 mask transform | — | 触及 C++ / FFI，违反零 C++ 红线 | 否决 |

---

## 3. 技术规格（方案 A）

### 3.1 准入子集（G39 v1）

对转场窗口内每一条腿，满足以下之一即按现状或本刀处理：
1. 无 mask / mask 禁用 / G26 mask / G37 g34Effects 腿：现状路径；
2. 该腿 mask 满足 clipMaskTransformSpec（G36：mask 合法、静态、transform 为 6 个有限数值、可逆 |det| > 1e-12、非恒等、同片段 crop / transform2d / colorBasic 缺失 / 禁用 / 恒等且静态），且该腿采样资产为视频，或（仅 dissolve）不透明静帧。

两腿可分别属于 1 或 2。范围：dissolve + 8 种非叠化转场，单轨与多轨（最底可见轨；上层轨作一致性核对）。

不满足时维持现状错误码：mask 关键帧、双 mask、不可逆矩阵、效果关键帧、非恒等效果、透明 / 无法判定静帧、mask 尺寸 ≠ 帧尺寸继续 UNSUPPORTED_EDIT_TECHNIQUE；非叠化静帧腿继续 HANDLE_UNAVAILABLE；blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH；非灰度 mask MASK_MEDIA_UNSUPPORTED。

### 3.2 文档层

- 不修改 studio_document 产品代码：准入已由 isSkippableClipMask 的 G36 回退放行。
- 新增文档层测试验证：转场工程中带 G39 mask 的腿 clipMaskTransformSpec 返回 spec、isSkippableClipMask 为 true、admittedClipEffects 不抛错、clipMaskSpec 仍拒绝；隔离腿工程 projectJsonWithIsolatedTransitionLeg 保留该腿 mask 与非恒等 transform。

### 3.3 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- enum _TransitionLegMaskState（:5294）增加 g36Transform。
- _transitionLegMaskState（:1840–1865）：在 g34Effects 判定为 false 后、rethrow 之前，try clipMaskTransformSpec(json, clipId)；返回非 null → g36Transform；抛 UNSUPPORTED_EDIT_TECHNIQUE → rethrow 原错误；其他错误码原样传播。
- 两腿均为 none → 维持直接返回 frame。
- 其余按现状分派 _composeMaskedDissolveLegs / _composeMaskedNonDissolveLegs；隔离腿采样与合成不改。g36Transform 腿无需调用 _refuseNonOpaqueStillTransitionLeg，因为隔离腿的 _applyTransformedClipMaskIfAny 已拒绝透明 / 无法判定静帧。
- 非转场分支（:1746 起）与静帧路径不改。

### 3.4 退化与一致性保证

- 两腿都不是 g36Transform → 分类结果与现状一致，G30 / G32 / G37 与无 mask 转场逐字节不变；
- 非转场点不经过转场分支，G26 / G34 / G35 / G36 / G38 逐字节不变；
- 窗外帧：预览不变；导出不再因窗内帧失败，且与预览逐字节一致；
- 整数平移 mask.transform 且 mask 为 0/255：腿结果等于把 mask 平移相同像素（越界补 0）后的 G30 / G32 输出；
- 节目音频不受影响。

### 3.5 仍未解决的缺口（G40+）

- 转场窗口内非恒等 mask.transform + 同片段非恒等静态 crop / colorBasic / transform2d（G38 × 转场）；
- 透明静帧 + 非恒等 mask.transform（转场内外均拒绝）；
- 非叠化转场中的静帧腿（HANDLE_UNAVAILABLE）；
- 转场窗口内透明静帧 + mask + 非恒等效果；
- 效果关键帧 + mask；mask 关键帧（含 transform 关键帧）；
- mask 尺寸 ≠ 源帧尺寸；
- 单轨实时播放（不经过共享采样路径）。

### 3.6 错误码

不新增错误码。

### 3.7 全局红线与静态门禁

- 纯 Dart；修改的 studio_document 文件（本刀预期为零）静态扫描 dart:io / dart:ffi / package:flutter 的 import/export 0 命中（WEB_SAFE_IMPORT_0_HITS）。
- docs/implementation/ 下本刀相关检索 0 命中（DOCS_IMPL_0_HITS）；零冻结测试改动。
- dart analyze 0 新增 issue。
- 零 C++ / FFI / UI；不改 schemas/project.schema.json、SQLite user_version = 9、LICENSE.core、docs/implementation/、冻结测试、remainingAcceptance。
- 字幕零烧录：不改字幕路径。
- 仅云端 Linux CPU 本地口径；不宣称预览与导出整体一致，不宣称真机或商店发行验收。

### 3.8 既有测试迁移审计（需四方明确确认）

在 ef7191bd 上检索 packages/studio_document/test/ 与 packages/studio_sdk/test/ 中非恒等 mask transform 的 transform / maskTransform 字面量，并核对其所在用例是否位于转场、是否带同片段非恒等效果。含非恒等 transform 的测试文件共 10 个：文档层 g26 / g34 / g36 / g37 / g38，SDK g26 / g32 / g36 / g37 / g38；另查 g35 SDK（maskTransform 参数）。

**需要迁移（3 处）**：

| # | 文件 | 测试 | 行号 | 现状 | G39 迁移方式 |
| --- | --- | --- | --- | --- | --- |
| 1 | packages/studio_sdk/test/preview_export_consistency/g36_clip_mask_transform_preview_export_20261219_test.dart | S7 'fail-closed boundaries and regressions' | 注释 :880；夹具 :881–885（dissolve，左腿 mask transform [1, 0, 0, 1, 4, 0]，无效果）；:886 refused 帧 15；refused() :832–836 断言两侧 UNSUPPORTED_EDIT_TECHNIQUE | 两侧拒绝 | 改为帧 15 两侧成功且预览 == 导出逐字节，并补窗外帧 2 / 28 两侧成功且一致 |
| 2 | packages/studio_sdk/test/preview_export_consistency/g38_mask_transform_effects_preview_export_20261219_test.dart | S7 'fail-closed boundaries and regressions' | 注释 :925「Transition window with non-identity transform (+ effects)」；夹具 :926–930（dissolve，左腿 mask transform [1, 0, 0, 1, 4, 0]）；:931 refused 帧 15。**该夹具未施加任何同片段效果**，因此属于 G39 而非 G38 | 两侧拒绝 | 同 #1 |
| 3 | packages/studio_sdk/test/preview_export_consistency/g32_clip_mask_nondissolve_transitions_preview_export_20261219_test.dart | S8 | 注释 :764；循环 :765–781（wipe / lumaWipe，左腿 transform [2, 0, 0, 1, 0, 0]）；断言 :778–779 | 两侧拒绝 | 两个 kind 均改为帧 15 两侧成功且一致，并补窗外帧 |

**不受影响（继续断言拒绝或与本刀无关）**：

| 文件 | 位置 | 原因 |
| --- | --- | --- |
| packages/studio_sdk/test/preview_export_consistency/g37_transition_clip_mask_effects_preview_export_20261219_test.dart S7 | :945–957，dissolve / wipe / lumaWipe，:950 cropLeft + transform [2, 0, 0, 1, 0, 0] | 叠加非恒等效果，属 G40，保持拒绝 |
| packages/studio_document/test/preview_export_consistency/g37_transition_clip_mask_effects_20261219_test.dart D4 | :301–303 nt（wipe + 非恒等效果）；:304–307 nt2（dissolve，无效果）；均 admissionRefused: false | 只断言 clipMaskWithSameClipEffectsSpec 抛错，G39 不改该查询 |
| g35 SDK S7 :895–902 | 透明静帧 + 非恒等 transform | 透明静帧，不做 |
| g36 SDK S5 :781–783 | 透明静帧 + 非恒等 transform | 同上 |
| g26 / g34 / g36 / g38 文档层与 g26 SDK 的非恒等 transform 用例 | 非转场 | 与本刀无关 |
| 多轨测试 | 未发现多轨转场腿 + 非恒等 transform 的拒绝断言 | 无需迁移 |

**冻结判定**：ef7191bd 上 docs/implementation/ 下检索上述各文件名以及 'mask.transform'、'mask transform'、'maskTransform'、'clipMask'、'clip mask'、'clip_mask' 均 0 命中（DOCS_IMPL_0_HITS）。上述需迁移测试均为本线自有非冻结测试。

**审计结论**：需迁移 **3 处**。若编码回归发现其他锁定用例，先停下并在 R2 列出后再送审。

### 3.9 文件冲突核对

- 本刀只改 studio_sdk.dart 的 _transitionLegMaskState 与 _TransitionLegMaskState；其他并行线（XD10、美术 UI）不涉及该文件的 mask 采样路径。
- 合并时以届时最新主线按符号重新定位行号。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 修改 packages/studio_sdk/lib/studio_sdk.dart：_TransitionLegMaskState 增加 g36Transform；_transitionLegMaskState 增加 G36 回退（§3.3）。
2. 新增文档层测试 packages/studio_document/test/preview_export_consistency/g39_transition_mask_transform_20261219_test.dart（D1–D5）。
3. 新增 SDK 端到端测试 packages/studio_sdk/test/preview_export_consistency/g39_transition_mask_transform_preview_export_20261219_test.dart（S1–S8）。
4. 迁移（§3.8）3 处。
5. 本文档追加 R2 编码与验证记录。

**零改动**：studio_document 产品代码、clipMaskSpec、clipMaskTransformSpec、clipMaskWithSameClipEffectsSpec、clipMaskTransformWithSameClipEffectsSpec、s5_upper_dissolve_layer.dart、s1_native_cpu_frame_source.dart、解码器、packages/studio_editor_ui/、packages/studio_peer_ui/、packages/studio_peer_io/、apps/、native/、音频域、字幕导出域、schemas/project.schema.json 与 SQLite user_version = 9、LICENSE.core、remainingAcceptance、docs/implementation/、冻结测试。

---

## 5. TDD 测试矩阵

### 5.1 文档层 D1–D5

| 编号 | 断言 |
| --- | --- |
| D1 | dissolve 与 8 种非叠化转场工程，左 / 右腿带非恒等可逆静态 mask.transform、效果恒等 / 缺省：clipMaskTransformSpec 返回 spec（blobHash、invert、矩阵）；isSkippableClipMask 为 true；admittedClipEffects 不抛错；clipMaskSpec 仍抛 UNSUPPORTED_EDIT_TECHNIQUE |
| D2 | projectJsonWithIsolatedTransitionLeg 对上述腿保留 mask 效果、blobHash、invert 与非恒等 transform；隔离工程中 clipMaskTransformSpec 仍返回同一 spec |
| D3 | 退化：transform 恒等 → clipMaskTransformSpec 返回 null，clipMaskSpec 返回 G26 spec；无 mask → 均为 null |
| D4 | 继续拒绝：不可逆矩阵、非 6 元、非有限值、mask 关键帧、双 mask、效果关键帧、同片段非恒等静态效果（clipMaskTransformSpec 拒绝）→ UNSUPPORTED_EDIT_TECHNIQUE；blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH |
| D5 | G37 D4 nt / nt2 语义不变：clipMaskWithSameClipEffectsSpec 对非恒等 transform 仍拒绝 |

### 5.2 SDK 端到端 S1–S8（预览 = S1ProgramCompositor 时间线合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | dissolve，左腿视频 + halfMask + [1, 0, 0, 1, 4, 0]：帧 15 两侧成功，预览 == 导出逐字节；等于平移后 mask 的 G30 输出 |
| S2 | dissolve，右腿与双腿 + 缩放 [2, 0, 0, 1, 0, 0] / [2, 0, 0, 2, 0, 0]：帧 15 及窗外帧 2 / 28 两侧成功且一致；invert = true 覆盖 |
| S3 | dissolve，旋转 30° + 平移、错切 mask.transform：两侧成功且一致；斜边双线性过渡；灰度渐变 mask 覆盖软边 |
| S4 | wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom，左腿、右腿、双腿视频 + 非恒等 mask.transform：帧 15 与窗外帧两侧成功且一致 |
| S5 | dissolve，左腿 / 右腿不透明静帧 + 非恒等 mask.transform：两侧成功且一致 |
| S6 | 多轨：最底可见轨转场（dissolve 与一种非叠化）腿带非恒等 mask.transform：两侧成功且一致，opacity 只施加一次；上层轨转场同样两侧成功且一致（若 RED 阶段实测上层轨已成功，则作为逐字节回归） |
| S7 | 边界 fail-closed 与回归：透明静帧 + 非恒等 mask.transform（dissolve 窗内外）两侧维持拒绝；非恒等 mask.transform + 同片段非恒等效果（窗内）维持拒绝；非叠化静帧腿维持 HANDLE_UNAVAILABLE 两侧同码；不可逆矩阵、mask 关键帧、效果关键帧、mask 尺寸不符两侧维持拒绝；损坏 mask 两侧同码；G26 / G30 / G32 / G36 / G37 / G38 回归逐字节等于基线；§3.8 三处迁移后通过 |
| S8 | 节目音频 PCM：同一转场工程带 / 不带腿非恒等 mask.transform 时 captureExportProgramPcm 逐字节不变（沿用 G37 S8 布局） |

回归：packages/studio_document/test/preview_export_consistency/ 全量，以及 studio_sdk 的 G26 / G30 / G32 / G36 / G37 / G38 相关文件（--concurrency=1 --timeout 2x）；dart analyze 对修改与新增文件 0 新增 issue。

---

## 6. 自审清单

- [x] 已在 ef7191bd 实码确认拒绝点（s5_clip_mask.dart:83–88、studio_sdk.dart:1840–1865），并与探针 4 栈一致。
- [x] 已确认文档层准入已放行 G36 mask，窗外预览成功。
- [x] 已确认隔离腿保留 mask transform，并会到达 G36 分支。
- [x] 范围排除透明静帧、叠加非恒等效果、非叠化静帧腿。
- [x] §3.8 审计完成：需迁移 3 处；G37 SDK S7 与 G37 文档 D4 不迁移；docs/implementation/ 0 命中。
- [x] 本提交只有本文件，未推送。
- [x] 多轨上层轨现状已在 RED 阶段实测确认（dissolve 与 wipe 均已通过且预览 == 导出逐字节，纳入 S6 回归）。

## 7. 修改记录

- R1（2026-12-19 Asia/Shanghai）：初稿。基于 ef7191bd 选定「转场窗口内非恒等可逆静态 mask.transform，同片段效果恒等 / 缺省」，推荐方案 A（_transitionLegMaskState 增加 G36 回退，隔离腿复用 _applyTransformedClipMaskIfAny）。实测证据来自 1e8f1e3f 上的临时探针（已删除）。§3.8 列出 3 处迁移；更正 G38 S7 注释「(+ effects)」：该夹具实际无同片段效果。
- R2（2026-12-19 Asia/Shanghai，云端 Linux CPU 本机严格 RED → GREEN TDD 编码实证）：
  - **状态更新**：规划经 @字幕导出 @音频 @跨端 @美术设计 4/4 通过（规划提交 `7e347adc`）后，基于 `ef7191bd` 在独立工作区 `/workspace/studio-pec-g39-code-20261219`（分支 `jiujiu/pec-g39-transition-mask-transform-code-20261219`，`push=DISABLED`）按方案 A 完成编码与验证。
  - **RED 阶段实证**：未改产品代码前先新增文档层 D1–D5（5/5 通过，确认文档层准入与隔离腿已就绪）与 SDK 端到端 S1–S8（1 通过 / 7 失败）：
    - S1–S5 与 S6 最底可见轨均在 `StudioWorkspace._transitionLegMaskState`（`studio_sdk.dart:1846`）抛出 `UNSUPPORTED_EDIT_TECHNIQUE`；
    - **§6 待核项实测闭环**：S6 多轨**上层轨**转场在 RED 阶段即实测通过（`G39 S6 upper dissolve f15 preview=NO_ERROR export=NO_ERROR`、`G39 S6 upper wipe f15 preview=NO_ERROR export=NO_ERROR` 且预览 == 导出逐字节），证实实码推断；
    - S7 `s7-corrupt` 在 RED 阶段复现了预览（f15 `UNSUPPORTED_EDIT_TECHNIQUE`）与导出（f0 `MASK_MEDIA_UNSUPPORTED`）错配。
  - **GREEN 阶段实现**：
    - `packages/studio_sdk/lib/studio_sdk.dart`：`_TransitionLegMaskState` 新增 `g36Transform`；`_transitionLegMaskState` 在 `g34Effects` 判定后增加 `clipMaskTransformSpec` 回退（`UNSUPPORTED_EDIT_TECHNIQUE` 回退原错，其余错误码原样传播）；
    - `packages/studio_document/lib/` 零产品代码改动；
    - 完成 §3.8 全部 3 处已批非冻结迁移：`g36` S7 dissolve、`g38` S7 dissolve、`g32` S8 wipe/lumaWipe（均验证 f15 及窗外帧 f2 / f28 两侧成功且预览 == 导出逐字节）。
  - **验证结果（云端 Linux CPU 本机口径，不宣称六端真机、UI 接线、付费接口或商店发行验收；预览与导出整体仍不一致）**：
    - `DOCS_IMPL_0_HITS`：`docs/implementation/` 检索 0 命中；
    - `packages/studio_document/lib/` 零改动（无新增非 Web 安全导入）；
    - `dart analyze`：5 份新增/迁移测试文件 `No issues found!`；`packages/studio_sdk/lib/studio_sdk.dart` 0 新增 issue（6 处基线既有 warning/info 未触碰）；
    - `dart test packages/studio_document/test/preview_export_consistency/`：**499/499 通过**（含 G39 D1–D5 5/5）；
    - `dart test --concurrency=1 --timeout 2x` 定向 SDK 验证：
      - G39（S1–S8，含 S8 PCM `768000 == 768000` 逐字节不变）：**8/8 通过**；
      - G36（8/8）、G38（8/8）、G32（9/9）、G37（8/8）：**33/33 全部通过**（合计 **41/41**）。
