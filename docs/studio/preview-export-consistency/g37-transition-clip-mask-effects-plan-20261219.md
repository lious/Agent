# PEC G37 纯文档规划：转场窗口内 clipMask + 同片段非恒等 crop / colorBasic / transform2d 的预览==导出一致（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待 @字幕导出 @音频 @跨端 @美术设计 四方审阅齐 4/4 后，再基于届时最新主线进入 TDD 编码）。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**27ca134c**（feat/studio-foundation-20261125 当前 HEAD；已合入 UI Batch 34 da0e058e → 5e8375d0、XD10 Batch 32 f4886d8a → 830957f6、PEC G35 6f23b1a4 → 27ca134c）。规划工作区 /workspace/studio-pec-g37-plan-20261219，分支 jiujiu/pec-g37-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **27ca134c** 为准；后续合入可能使行号平移，编码时按符号名定位。
> **与 G35 / G36 的关系**：G35（已合入 27ca134c）处理「透明 PNG 静帧 + clipMask + 非恒等效果，**不在转场窗口**」；G36（规划 5f59c76d，4/4 通过，编码中）处理「mask 自身 transform 非恒等，**不在转场窗口**」。G37 处理的是**转场窗口维度**：视频 / 不透明静帧 + 恒等 transform 的合法 mask + 同片段非恒等静态效果，位于叠化或 8 种非叠化转场窗口内。G37 v1 明确排除透明静帧与非恒等 mask transform（§3.1、§3.6），与 G35 / G36 零重叠。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理上述组合。在 27ca134c 上，窗口内帧预览与导出**两侧都以 UNSUPPORTED_EDIT_TECHNIQUE 拒绝**；而同一工程的**窗口外帧出现「预览成功、导出失败」**（§1.3 探针），即这既是功能缺口，也是一处真实的预览 / 导出分歧。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 0. 缺口选择依据

| 候选 | 27ca134c 实码核对 | 结论 |
| --- | --- | --- |
| 转场窗口内 clipMask + 非恒等 crop / colorBasic / transform2d（G32 转场窗口 mask + G34 同片段非恒等效果的组合） | SDK 转场分支 studio_sdk.dart:1659–1661 对两腿调用 clipMaskSpec；clipMaskSpec 在 s5_clip_mask.dart:109、:115 拒绝非恒等 / 关键帧效果；G34 放行分支 :1687–1696 只在 point.secondary == null 时可达 | **未实现，选为本刀**（G36 规划 §0 候选 2 亦将其列为「留作后续」） |
| 非恒等 mask 自身 transform | G36 范围 | 不做 |
| 透明静帧 + mask + 非恒等效果（非转场） | G35 已合入 | 已完成 |

---

## 1. 现状与精确缺口

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 状态 |
| --- | --- | --- |
| G26 | 片段 mask：静态、mask transform 恒等、同片段效果缺失 / 禁用 / 恒等且静态、非转场 | 已合入 |
| G27 / G28 / G29 / G31 | 透明静帧自身 alpha；透明静帧 + G26 mask | 已合入 |
| G30 / G32 | 叠化 / 非叠化转场窗口内的 G26 mask（同片段效果恒等或缺省） | 已合入 |
| G33 | 透明静帧 + 非恒等效果，无 mask | 已合入 |
| G34 | 视频 / 不透明静帧 + G26 mask + 非恒等静态 crop / colorBasic / transform2d，**非转场** | 已合入 |
| G35 | 透明静帧 + mask + 非恒等静态效果，**非转场** | **已合入 27ca134c**（6f23b1a4） |
| G36 | 非恒等 mask 自身 transform，非转场 | 规划 5f59c76d 4/4，编码中 |

### 1.2 精确缺口

| 组合 | 27ca134c | G37 |
| --- | --- | --- |
| 转场窗口内 mask，同片段效果恒等 / 缺省 | 成功（G30 / G32） | 不改（回归，逐字节） |
| 视频 / 不透明静帧 + mask + 非恒等静态效果，非转场 | 成功（G34） | 不改（回归） |
| **视频 / 不透明静帧 + mask + 同片段非恒等静态效果，位于叠化或 8 种非叠化转场窗口内（任一腿或两腿）** | **窗口内两侧拒绝；窗口外预览成功、导出 UNSUPPORTED_EDIT_TECHNIQUE** | **本刀** |
| 透明静帧 + mask + 非恒等效果，转场窗口内 | 两侧拒绝 | 不做（§3.6） |
| 非恒等 mask transform，转场窗口内 | 两侧拒绝 | 不做（G36 亦排除） |

### 1.3 拒绝点与探针（27ca134c 实码）

| 位置 | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask.dart:100–117 clipMaskSpec | :109 同片段 crop / transform2d / colorBasic 有关键帧即 _refuse()；:115 参数非恒等即 _refuse()（UNSUPPORTED_EDIT_TECHNIQUE）。 |
| packages/studio_document/lib/s5_clip_mask_effects.dart:55–120 clipMaskWithSameClipEffectsSpec | G34 查询：与 clipMaskSpec 同样校验 mask（:91–96 要求 mask transform 恒等），但允许同片段非恒等**静态**效果；关键帧仍拒绝（:115–116）。 |
| packages/studio_document/lib/s5_clip_mask.dart:145–161 isSkippableClipMask → effect_registry.dart:209 admittedClipEffects | clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE 后回退到 clipMaskWithSameClipEffectsSpec，G34 组合返回 true，准入通过。**因此 studio_document 准入层已放行该组合**，拒绝不发生在文档层。 |
| packages/studio_sdk/lib/studio_sdk.dart:1659–1661 _applyClipMaskIfAny 转场分支 | point.secondary != null 时对两腿调用 clipMaskSpec；任一腿带「mask + 非恒等效果」即抛 UNSUPPORTED_EDIT_TECHNIQUE。**这是窗口内两侧拒绝的直接位置。** |
| packages/studio_sdk/lib/studio_sdk.dart:1687–1696 | G34 分支位于转场分支之后，只对非转场点生效。 |
| packages/studio_sdk/lib/studio_sdk.dart:1941 _composeMaskedDissolveLegs、:2042 _composeMaskedNonDissolveLegs、:2015–2034 _sampleIsolatedTransitionLeg | 转场分支通过后，两腿分别在隔离的单片段工程（projectJsonWithIsolatedTransitionLeg，s5_upper_dissolve_layer.dart:79）上经共享采样路径取样，隔离腿的点 secondary == null，因此隔离腿会走到 :1687 的 G34 分支。多轨上层转场（s1_native_cpu_frame_source.dart:396 起各 upperTrack*Admitted 分支）经 previewLayerDocumentAt 进入同一 _previewTimelineDocument → _applyClipMaskIfAny。 |
| packages/studio_sdk/lib/studio_sdk.dart:1770–1783 _applyClipMaskWithEffectsIfAny 静帧判定 | 图片资产非不透明时：G35 对可解码且有透明像素的静帧走 G35；其余（无法判定）在 :1782 拒绝。 |
| packages/studio_sdk/lib/studio_sdk.dart:2456–2471（共享采样路径） | previewAssetSource → _applyStillAlphaIfAny → _applyClipMaskIfAny，预览与导出共用。 |

**探针（云端 Linux CPU 本机，在 9015f784 上执行；G35 对 studio_sdk.dart 的改动仅在 :1768 与 :1845 之后，见 git diff 9015f784..27ca134c 的 hunk 头，转场分支 :1659–1686 逐行不变，故结论适用于 27ca134c）**：单轨 red → green，叠化 / wipe / push / slide / irisWipe / zoom 各一种，左腿或右腿分别施加 mask + crop(left 0.25) / transform2d(scale 0.5) / colorBasic(exposure +1)，共 36 组：

| 帧 | 预览 | 导出 |
| --- | --- | --- |
| 帧 15（窗口内） | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE |
| 帧 2、帧 28（窗口外） | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| 文档层 admittedClipEffects（各视频片段） | ADMITTED | — |

36 组结果一致。窗口外导出失败的原因：导出逐帧渲染整条时间线，经过窗口内帧时在 :1660–1661 抛错；预览只渲染被请求的窗口外帧，该帧 secondary == null，走 G34 成功。既有断言 G34 SDK S8（g34_clip_mask_effects_preview_export_20261219_test.dart:924–933）锁定窗口内帧 15 两侧拒绝。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A** | SDK 转场分支 :1660–1661：对每条腿，先按现状调用 clipMaskSpec；若抛 UNSUPPORTED_EDIT_TECHNIQUE，则尝试 clipMaskWithSameClipEffectsSpec；后者返回非 null 即视为「该腿带 G34 组合」，继续进入既有 _composeMaskedDissolveLegs / _composeMaskedNonDissolveLegs。隔离腿采样经共享路径自动到达 :1687 G34 分支，由 _applyClipMaskWithEffectsIfAny 在源坐标施加 mask 并按 native 数学重采样，再按 G30 / G32 合成 | 复用 G34 数学与 G30 / G32 合成，零新像素算法；不改 clipMaskSpec / clipMaskWithSameClipEffectsSpec，文档层断言不变；两腿都没有该组合时代码路径与现状完全相同，逐字节不变；同时修复窗口外「预览成功、导出失败」 | 需要确认隔离腿的 G34 输出（覆盖率口径）可直接进入 G30 / G32 合成（§3.4）；透明静帧需在隔离腿上继续拒绝（G35 在隔离腿上也会生效，需显式排除） | **推荐** |
| B | 在隔离腿工程上预先把 mask 与效果烘焙成新 blob，再按无 mask 转场渲染 | 转场分支少改 | 需要写 blob、改工程 JSON，破坏只读采样；难以保证与 G34 逐字节一致 | 否决 |
| C | 放宽 clipMaskSpec 本身接受非恒等效果 | 少写判断 | clipMaskSpec 的其他调用方（G27 / G28 / G33 谓词、G26 分支）会把带效果的 mask 当作 G26 mask 在输出坐标逐像素施加，产生错误结果；破坏 G26 D3 / G28 D7 断言 | 否决 |
| D | 修改 native 转场渲染支持 mask + 效果 | — | 触及 C++ / FFI，违反零 C++ 红线 | 否决 |

---

## 3. 技术规格（方案 A）

### 3.1 准入子集（G37 v1）

对转场窗口内的每一条腿，满足以下之一即按现状或本刀处理：
1. 该腿无 mask 或 mask 禁用，或 mask 满足 G26（clipMaskSpec 返回非 null）：现状 G30 / G32 路径；
2. 该腿 mask 满足 clipMaskWithSameClipEffectsSpec（mask transform 恒等、mask 合法、同片段 crop / transform2d / colorBasic 可非恒等但静态），且同片段至少一个启用效果非恒等（clipMaskSameClipEffectsActive 为 true），且该腿采样资产为视频或不透明静帧（G34 :1760–1769 同一判定）。

两腿可以分别属于 1 或 2。不满足时维持现状错误码：mask 关键帧、双 mask、非恒等 mask transform、效果关键帧、透明静帧、无法判定的静帧、mask 尺寸 ≠ 帧尺寸继续 UNSUPPORTED_EDIT_TECHNIQUE；blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH；非灰度 mask MASK_MEDIA_UNSUPPORTED。

范围：叠化 + 8 种非叠化转场（wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom），单轨与多轨（上层 / 最底可见轨）转场。

### 3.2 文档层

不修改 studio_document。准入已由 G34 的 isSkippableClipMask 回退放行（§1.3）。新增文档层测试只验证：转场工程中带 G34 组合的腿 admittedClipEffects 不抛错；clipMaskSpec 仍拒绝；clipMaskWithSameClipEffectsSpec 返回 spec；以及隔离腿工程 projectJsonWithIsolatedTransitionLeg 保留该腿的 mask 与效果。

### 3.3 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- 在 _applyClipMaskIfAny 转场分支，将 :1660–1661 的两次 clipMaskSpec 替换为私有辅助 _transitionLegMaskState(json, clipId)，返回 {none, g26, g34Effects}：
  - clipMaskSpec 正常返回 null → none；返回 spec → g26；
  - clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE → 尝试 clipMaskWithSameClipEffectsSpec：返回非 null 且 clipMaskSameClipEffectsActive 为 true → g34Effects；否则重新抛出原错误；
  - clipMaskSpec 抛其他错误码（REF_NOT_FOUND / RESOURCE_ROLE_MISMATCH / MASK_MEDIA_UNSUPPORTED）→ 原样传播。
- 两腿均为 none → 维持 :1662 直接返回 frame（保持「无 mask 转场」原路径）。
- 任一腿为 g34Effects 时，若该腿是透明静帧则拒绝：在进入合成前，对该腿按 G34 :1760–1769 判定透明度；透明或无法判定 → UNSUPPORTED_EDIT_TECHNIQUE。原因：隔离腿会到达 _applyClipMaskWithEffectsIfAny，而 G35 在 :1773–1781 会让透明静帧成功，这超出 G37 v1 范围。
- 其余按现状分派 _composeMaskedDissolveLegs / _composeMaskedNonDissolveLegs；隔离腿采样不改。
- 非转场分支 :1687–1734 不改。

### 3.4 合成语义与口径

- 隔离腿：G34 在源坐标施加 mask，再按 native render_opacity_frame 数学重采样（resampleMaskedSourceWithEffects）。叠化腿按调用方 layerCoverage 取样；非叠化腿按 G32 固定 layerCoverage: true 取样，最后在 !layerCoverage 时经 composeCoverageLayerOverBlack 合成到黑底。
- 腿输出随后进入与 G30 / G32 完全相同的合成函数（composeClipMaskDissolveBlackComposite / composeDissolveCoverageLayer / 各非叠化覆盖率合成），腿 opacity 的施加位置与 G30 / G32 相同，只施加一次。
- 效果作用在各腿自己的源坐标；转场进度只决定两腿如何合成，不改变腿内 mask / 效果。

### 3.5 退化与一致性保证

- 两腿都不是 g34Effects（无 mask 或 G26 mask）→ 辅助函数结果与现状 clipMaskSpec 完全一致，G30 / G32 / 无 mask 转场逐字节不变；
- 非转场点不经过转场分支，G26 / G34 / G35 逐字节不变；
- 窗口外帧：预览不变（已走 G34）；导出不再因窗口内帧失败，且与预览逐字节一致；
- 节目音频不受影响。

### 3.6 仍未解决的缺口（本刀不做）

- 透明静帧 + mask + 非恒等效果，转场窗口内（G35 × 转场）；
- 非恒等 mask transform，转场窗口内，以及非恒等 mask transform + 非恒等效果（G36 后续）；
- 效果关键帧 + mask；mask 关键帧；mask 尺寸 ≠ 源帧尺寸；
- 单轨实时播放（不经过共享采样路径）。

### 3.7 错误码

不新增错误码。

### 3.8 既有测试迁移审计（需四方明确确认）

在 27ca134c 上检索 packages/studio_document/test/ 与 packages/studio_sdk/test/ 中同时涉及 mask 与转场的测试文件：g26 / g27 / g28 / g30 / g32 / g33 SDK 与文档层测试、g34 SDK 测试、g35 SDK 与文档层测试；并检索这些文件中的 SetClipCrop / SetClipTransform / SetClipColorBasic / cropLeft / exposure / scaleX。

**需要迁移（1 处）**：

| # | 文件 | 测试 | 行号 | 现状 | G37 迁移方式 |
| --- | --- | --- | --- | --- | --- |
| 1 | packages/studio_sdk/test/preview_export_consistency/g34_clip_mask_effects_preview_export_20261219_test.dart | S8: 'boundaries kept: transparent still + mask + crop, transition-window mask + effect, …'（:899） | 注释 :924；夹具 :925–930（叠化，左腿 mask + crop left 0.25）；帧 15 断言 :931–933 | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 改为帧 15 两侧成功且预览 == 导出逐字节；并补窗口外帧 2 / 28 两侧成功且一致；S8 其余部分（关键帧 :935 起、mask 尺寸不符、恒等 crop）不变 |

**不受影响（继续断言拒绝或与本刀无关）**：

| 文件 | 测试 | 行号 | 原因 |
| --- | --- | --- | --- |
| packages/studio_sdk/test/preview_export_consistency/g35_still_alpha_mask_effects_preview_export_20261219_test.dart | S7（:851）转场段 | 注释 :929；夹具 :930–946（叠化，左腿**透明静帧** + mask + scale）；:947–951 只断言两侧同码，成功时再比字节 | 透明静帧，G37 v1 排除，继续两侧拒绝；断言本身也兼容成功 |
| packages/studio_sdk/test/preview_export_consistency/g32_clip_mask_nondissolve_transitions_preview_export_20261219_test.dart | S8 | :764–780，非恒等 mask transform [2, 0, 0, 1, 0, 0] 在 wipe / lumaWipe 内 | 非恒等 mask transform 被 clipMaskWithSameClipEffectsSpec :91–96 拒绝，保持拒绝 |
| 同文件 :405；g30_clip_mask_dissolve_preview_export_20261219_test.dart:460；g26_clip_mask_preview_export_20261219_test.dart:598、:742 | 多轨 PiP | 上层片段 scale 0.5 | 上层 PiP 片段不带 mask，不是转场腿的 mask + 效果组合 |
| packages/studio_document/test/preview_export_consistency/g26_clip_mask_20261219_test.dart:170–181（D3）、g28_still_alpha_clip_mask_20261219_test.dart:395–407（D7） | 文档层 | clipMaskSpec 对 mask + 非恒等效果拒绝 | G37 不改 clipMaskSpec |
| g30 / g32 文档层测试 | — | 不含同片段 crop / colorBasic / transform2d | 不涉及 |

**冻结判定**：在 27ca134c 上 rg 在 docs/implementation/ 下检索 g26_ … g35_、clip_mask、clipMask 均 0 命中（DOCS_IMPL_0_HITS），上述均为本线自有非冻结测试。

**审计结论**：需迁移 **1 处**（G34 SDK S8 :931–933）。若编码回归发现其他锁定用例，先停下并在 R2 列出后再送审。

### 3.9 文件冲突核对

- G36 编码（若进行）会改 s5_clip_mask.dart 的 isSkippableClipMask、studio_sdk.dart 的 _applyClipMaskIfAny 非转场分支与 _applyStillAlphaIfAny；G37 只改 _applyClipMaskIfAny 转场分支 :1660–1661 并新增辅助函数。studio_sdk.dart 同文件有交集，合并时按符号核对。
- G35 已合入，改动位于 :1768 之后，与转场分支不重叠；但 G37 需显式排除 G35 在隔离腿上放行透明静帧的路径（§3.3）。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 修改 packages/studio_sdk/lib/studio_sdk.dart：_applyClipMaskIfAny 转场分支接入 _transitionLegMaskState，新增该辅助函数与透明静帧排除（§3.3）。
2. 新增文档层测试 packages/studio_document/test/preview_export_consistency/g37_transition_clip_mask_effects_20261219_test.dart（D1–D6）。
3. 新增 SDK 端到端测试 packages/studio_sdk/test/preview_export_consistency/g37_transition_clip_mask_effects_preview_export_20261219_test.dart（S1–S8）。
4. 迁移（§3.8）G34 SDK S8 :931–933。
5. 本文档追加 R2 编码与验证记录。

**零改动**：packages/studio_document/lib/（含 clipMaskSpec、clipMaskWithSameClipEffectsSpec、isSkippableClipMask）、packages/studio_editor_ui/、packages/studio_peer_ui/、packages/studio_peer_io/、apps/、native/、音频域（I-023 / V-024 / I-060 / I-009 / SetAudioTrackState / syncLock）、字幕导出域（零烧录 / CaptionStore）、schemas/project.schema.json 与 SQLite user_version = 9、LICENSE.core、remainingAcceptance、docs/implementation/、冻结测试。studio_document 保持纯 Dart Web-safe。

---

## 5. TDD 测试矩阵

### 5.1 文档层 D1–D6

| 编号 | 断言 |
| --- | --- |
| D1 | 叠化工程，左腿 mask + crop left 0.25：admittedClipEffects 不抛错；isSkippableClipMask 为 true；clipMaskSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE；clipMaskWithSameClipEffectsSpec 返回 spec；clipMaskSameClipEffectsActive 为 true |
| D2 | 同上，效果换为 transform2d scale 0.5 与 colorBasic exposure +1，wipe 工程，右腿：结论同 D1 |
| D3 | 隔离腿工程 projectJsonWithIsolatedTransitionLeg 保留该腿 mask 与非恒等效果，clipMaskWithSameClipEffectsSpec 在隔离工程上返回同一 blobHash / invert |
| D4 | 继续拒绝：效果关键帧、mask 关键帧、双 mask、非恒等 mask transform → clipMaskWithSameClipEffectsSpec 抛 UNSUPPORTED_EDIT_TECHNIQUE |
| D5 | 错误码保持：blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH |
| D6 | 回归：G26 / G30 / G32 / G34 文档层查询对既有子集结果不变；visualEffectOrder 仍为 4 项 |

### 5.2 SDK 端到端 S1–S8（预览 = 时间线合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨叠化，左腿 mask + crop left 0.25：窗口内帧 15 两侧成功，预览 == 导出逐字节；与「同工程去掉 mask」相比遮挡区域不同，确认 mask 生效 |
| S2 | 单轨叠化，右腿 mask + colorBasic exposure +1；两腿都带 mask + 效果：窗口内两侧成功且一致 |
| S3 | 8 种非叠化转场，左腿或右腿 mask + transform2d scale 0.5 / crop / colorBasic：窗口内两侧成功且一致 |
| S4 | **窗口外帧**：S1–S3 各工程的帧 2 / 28，两侧成功且预览 == 导出逐字节；预览输出与 27ca134c 基线逐字节相同（修复此前「预览成功、导出失败」） |
| S5 | 多轨：上层轨转场与最底可见轨转场，腿带 mask + 非恒等效果，腿 opacity 0.5：两侧成功且一致，opacity 只施加一次 |
| S6 | 不透明静帧腿 + mask + 非恒等效果在叠化窗口内：两侧成功且一致 |
| S7 | 边界 fail-closed 与回归：透明静帧 + mask + 非恒等效果在转场窗口内两侧维持拒绝（G35 S7 不变）；非恒等 mask transform 在转场窗口内维持拒绝（G32 S8 不变）；效果关键帧、mask 尺寸不符两侧维持拒绝；损坏 mask 两侧同码；G30 / G32 / G34 / G35 回归逐字节等于基线；§3.8 迁移后通过 |
| S8 | 节目音频 PCM：同一转场工程带 / 不带「腿 mask + 非恒等效果」时 captureExportProgramPcm 逐字节不变（沿用 G34 S9 布局） |

回归：packages/studio_document/test/preview_export_consistency/ 全量，以及 studio_sdk 的 G26–G35 相关文件（--concurrency=1 --timeout 2x）；dart analyze 对修改与新增文件 0 新增 issue。

---

## 6. 全局红线与静态门禁

- 零 C++ / FFI / UI；不改 schemas/project.schema.json、SQLite user_version = 9、docs/implementation/、冻结测试、remainingAcceptance、LICENSE.core。
- 字幕零烧录：不改字幕路径。
- 仅云端 Linux CPU 本地口径；不宣称预览与导出整体一致，不宣称真机或商店发行验收。

## 7. 自审清单

- [x] 已在 27ca134c 实码确认拒绝点（studio_sdk.dart:1659–1661、s5_clip_mask.dart:100–117），并确认文档层 admittedClipEffects 已经准入。
- [x] 已记录窗口外帧「预览成功、导出失败」的探针结果（9015f784 实测；G35 未改转场分支）。
- [x] 与 G35 / G36 零重叠：排除透明静帧与非恒等 mask transform。
- [x] 不改 clipMaskSpec / clipMaskWithSameClipEffectsSpec 与 studio_document。
- [x] §3.8 审计完成：需迁移 1 处；docs/implementation/ 0 命中。
- [x] 本提交只有本文件，未推送。

## 8. 修改记录

- R1（2026-12-19 Asia/Shanghai）：初稿。基于 27ca134c 选定「转场窗口内 clipMask + 同片段非恒等 crop / colorBasic / transform2d」，推荐方案 A（转场分支对腿回退到 G34 查询，隔离腿经共享路径走 G34），列出 §3.8 一处迁移。本轮未重新运行探针；探针数据来自 9015f784，已核对 G35 未改动转场分支。
- R2（2026-12-19 Asia/Shanghai）：基于 `0f315f27` 完成严格先红后绿 TDD 编码与验证（`packages/studio_document/lib/` 零改动）：
  - **RED 证据**：未改动 `studio_sdk.dart`（`0f315f27`）时，文档层 D1–D6 6/6 作为既定准入锁定用例通过；SDK 侧 S1–S6 全红，均在 `studio_sdk.dart:1691–1692` 触发 `UNSUPPORTED_EDIT_TECHNIQUE`（S4 额外复现窗口外帧预览成功、导出拒绝的对称性缺口）。
  - **实现与 §3.8 迁移**：在 `packages/studio_sdk/lib/studio_sdk.dart` 转场分支引入 `_transitionLegMaskState`（`none` / `g26` / `g34Effects`）与 `_refuseNonOpaqueStillTransitionLeg`（显式拒绝透明静帧与不透明性无法判定的静帧，保留 G35/G36 边界 fail-closed）；同步完成 1 处获批 §3.8 迁移（`g34_clip_mask_effects_preview_export_20261219_test.dart` S8，由拒绝断言改为 f15/f2/f28 两侧成功且预览=导出逐字节一致）。
  - **测试诚实说明**：S4 覆盖 18 工程×2 帧（预览+导出+对照），单用例增加 `Timeout(Duration(minutes: 8))` 以在 `--timeout 2x` 下稳定通过；S7 中透明静帧在 dissolve 下两侧均返回 `UNSUPPORTED_EDIT_TECHNIQUE`，在 wipe 下两侧均返回 `HANDLE_UNAVAILABLE`（两侧同码拒绝）；S8 沿用 G34 S9 布局将上轨受编辑腿转为不同颜色的不透明静帧（置于 `crop` 之后以避免 `STORE_INTEGRITY`/`DUPLICATE_BLOB`），确认带/不带 mask 时节目音频 PCM 均为 768000 字节且逐字节相等；S4/S7 提及的「回归等于基线」由既定 G26/G30/G32/G34/G35/G36 回归套件完整校验（而非在 S4/S7 内硬编码基线摘要）。
  - **GREEN 与静态门禁（云端 Linux 本机）**：`studio_document` `test/preview_export_consistency/` **488/488** 通过（含 D1–D6）；`studio_sdk`（`--concurrency=1 --timeout 2x`）G37 **8/8**、G34 **9/9**、G36 **8/8**、G35 **8/8**、G32 **9/9**、G30 **9/9**、G26 **8/8**（合计 **59/59** 全绿）；`dart analyze` 对 3 个新增/修改测试文件 **0 issues**、`lib/studio_sdk.dart` 维持 `0f315f27` 基线 6 issues（0 新增）；`WEB_SAFE_IMPORT_0_HITS`、`DOCS_IMPL_0_HITS`。
