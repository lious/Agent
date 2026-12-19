# PEC G41 纯文档规划：转场窗口内非恒等、可逆、静态 mask.transform + 同片段非恒等静态 crop / transform2d / colorBasic 的预览==导出一致（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待 @字幕导出 @音频 @跨端 @美术设计 四方审阅齐 4/4 后，再基于届时最新主线进入 TDD 编码）。
> **阶段**：Stage 1 规划设计（Superpowers：brainstorming + writing-plans）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**4dad67eb**（feat/studio-foundation-20261125 当前 HEAD；已合入 PEC G39 编码 1d876370）。规划工作区 /workspace/studio-pec-g41-plan-20261219，分支 jiujiu/pec-g41-plan-20261219，remote.origin.pushurl = DISABLED。下文行号均以 **4dad67eb** 为准；后续合入可能使行号平移，编码时按符号名定位。
> **与 G38 / G39 / G40 的关系**：G38（已合入 1e8f1e3f）处理非转场的「非恒等 mask.transform + 同片段非恒等静态效果」；G39（已合入 4dad67eb）处理转场窗口内「非恒等 mask.transform、同片段效果恒等 / 缺省」。G41 补齐二者交集：**转场窗口内、非恒等可逆静态 mask.transform + 同片段非恒等静态 crop / transform2d / colorBasic**。G39 规划 §0 / §3.5 曾把这一项记作「G40」，但实际 G40 是「透明静帧 + 非恒等 mask.transform（非转场）」（编码 2d7338b1，在审，未合入 4dad67eb）；本刀与 G40 正交、零依赖，合入顺序任意。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理上述子集。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 0. 缺口选择依据

| 候选 | 4dad67eb 实码与探针 | 结论 |
| --- | --- | --- |
| 转场窗口内非恒等 mask.transform + 同片段非恒等静态 crop / transform2d / colorBasic | _transitionLegMaskState（studio_sdk.dart:1840–1873）依次尝试 clipMaskSpec、clipMaskWithSameClipEffectsSpec、clipMaskTransformSpec；三者对「非恒等 transform + 非恒等效果」都拒绝，:1869 rethrow UNSUPPORTED_EDIT_TECHNIQUE，从不尝试 G38 的 clipMaskTransformWithSameClipEffectsSpec | **未实现，选为本刀** |
| 透明静帧 + 非恒等 mask.transform（非转场） | G40 编码 2d7338b1 在审 | 不做（正交） |
| 转场窗口内透明静帧 + 非恒等 mask.transform（± 效果） | 两侧拒绝 | 不做，留后续 |

---

## 1. 范围与现状核验

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 状态 |
| --- | --- | --- |
| G26 / G30 / G32 | 片段 mask（transform 恒等），非转场 / 叠化 / 非叠化转场窗口 | 已合入 |
| G34 / G35 | mask（transform 恒等）+ 非恒等静态效果，非转场 | 已合入 |
| G36 | 非恒等可逆静态 mask.transform，效果恒等 / 缺省，非转场 | 已合入 |
| G37 | 转场窗口内 mask（transform 恒等）+ 非恒等静态效果 | 已合入 |
| G38 | 非恒等 mask.transform + 同片段非恒等静态效果，非转场 | 已合入 |
| G39 | 转场窗口内非恒等可逆静态 mask.transform，效果恒等 / 缺省 | 已合入 4dad67eb |

### 1.2 拒绝点（4dad67eb 实码）

| 位置 | 现状 |
| --- | --- |
| packages/studio_document/lib/s5_clip_mask.dart:84–89 clipMaskSpec | mask transform 非 6 元或任一项不等于 [1, 0, 0, 1, 0, 0] 即 _refuse()（:27，抛 UNSUPPORTED_EDIT_TECHNIQUE）。 |
| packages/studio_document/lib/s5_clip_mask_transform.dart:121–139 clipMaskTransformSpec | 同片段 crop / transform2d / colorBasic 有关键帧（:131）或参数非恒等（:139）即 _refuse()（:35）。 |
| packages/studio_document/lib/s5_clip_mask_transform_effects.dart:53 起 clipMaskTransformWithSameClipEffectsSpec | G38 查询：允许同片段效果非恒等，但必须静态（:117–121 拒绝效果关键帧）；非恒等、可逆、静态 transform。 |
| s5_clip_mask.dart:168–173 isSkippableClipMask 的 G38 回退 | 文档层准入已放行 G38 组合，**拒绝不在文档层**；这解释了窗外帧预览成功。 |
| packages/studio_sdk/lib/studio_sdk.dart:1695–1701 _applyClipMaskIfAny 转场分支 | point.secondary != null 时对两腿调用 _transitionLegMaskState。**这是窗内两侧拒绝的入口。** |
| studio_sdk.dart:1840–1873 _transitionLegMaskState | :1846 clipMaskSpec 抛错 → :1851 clipMaskWithSameClipEffectsSpec（非恒等 transform 被拒，admittedEffects = false）→ :1863 clipMaskTransformSpec（非恒等效果被拒）→ :1869 rethrow。**这是直接拒绝位置。** |
| studio_sdk.dart:1754–1773 _applyClipMaskIfAny 非转场分支 | 隔离腿（secondary == null）经此到达 G38：clipMaskTransformWithSameClipEffectsSpec 非 null 且 clipMaskSameClipEffectsActive 时调用 _applyTransformedClipMaskWithEffectsIfAny（:1937 起）。 |
| studio_sdk.dart:1937–2027 _applyTransformedClipMaskWithEffectsIfAny | G38 渲染：图片资产透明或无法判定 → UNSUPPORTED_EDIT_TECHNIQUE；mask 尺寸 ≠ 帧尺寸 → 拒绝；源帧尺寸 ≠ 帧尺寸 → 拒绝；在源坐标按 G36 逆映射双线性取变换后 mask 覆盖率，再用 G34 数学重采样（mask → crop / transform2d → colorBasic）。 |
| studio_sdk.dart:2385–2400 _sampleIsolatedTransitionLeg | 用 projectJsonWithIsolatedTransitionLeg（s5_upper_dissolve_layer.dart:79 起）构造隔离单片段工程，再走 _previewTimelineDocument（:2725 起）。隔离工程把该腿 crop / transform2d / colorBasic 写成腿上已求值的静态值，opacity 固定 1.0（:74–76），并保留 mask 及其 transform（mask 不在 _bakedClipEffectTypes，:46–51）。 |
| studio_sdk.dart:2312 起 _composeMaskedDissolveLegs / :2412 起 _composeMaskedNonDissolveLegs | 两腿隔离采样后按 G30 / G32 合成；腿 opacity 由合成函数按既有规则施加一次。 |
| studio_sdk.dart:5305 enum _TransitionLegMaskState | 现值 none, g26, g34Effects, g36Transform。 |
| 多轨上层轨 | G39 编码 R2 已实测上层轨转场先隔离两腿、经非转场路径取样；本刀探针复现：上层轨 dissolve / wipe 腿带 mt + crop 在 4dad67eb 已两侧成功且逐字节一致。 |

### 1.3 探针实测（云端 Linux CPU 本机，4dad67eb；临时探针测试文件运行后已删除，工作区干净）

单轨 red [0..0.5s) → green [0.5s..1s)，转场窗口中点帧 15，窗外帧 2 / 28；mask transform [1, 0, 0, 1, 4, 0]（下称 mt）。crop = 左裁 0.25；scale = transform2d 0.5；exposure = colorBasic +1 档。

| 工程 | 帧 15 预览 | 帧 15 导出 | 帧 2 / 28 预览 | 帧 2 / 28 导出 |
| --- | --- | --- | --- | --- |
| dissolve，左腿视频 mt + crop / scale / exposure | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| dissolve，右腿视频 mt + crop / scale / exposure | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| dissolve，双腿视频 mt + crop / scale / exposure | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| wipe / zoom，左腿视频 mt + crop（zoom 另测 scale / exposure） | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| dissolve，左腿**不透明静帧** mt + crop | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| dissolve，左 / 右 / 双腿视频 mt + 静态 opacity 0.5（无 crop 等） | NO_ERROR | NO_ERROR（逐字节一致） | NO_ERROR | NO_ERROR（逐字节一致） |
| zoom，左腿视频 mt + 静态 opacity 0.5 | NO_ERROR | NO_ERROR（逐字节一致） | NO_ERROR | NO_ERROR（逐字节一致） |
| 多轨**上层轨** dissolve / wipe，上层左腿 mt + crop | NO_ERROR | NO_ERROR（逐字节一致） | NO_ERROR | NO_ERROR（逐字节一致） |
| 多轨**最底可见轨** dissolve / wipe，底轨左腿 mt + crop | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | **NO_ERROR** | **UNSUPPORTED_EDIT_TECHNIQUE** |
| dissolve，左腿**透明静帧** mt + crop | UNSUPPORTED_EDIT_TECHNIQUE | UNSUPPORTED_EDIT_TECHNIQUE | 帧 2 UNSUPPORTED_EDIT_TECHNIQUE；帧 28 NO_ERROR | UNSUPPORTED_EDIT_TECHNIQUE |
| 无转场单片段 mt + crop（G38 对照） | NO_ERROR | NO_ERROR（逐字节一致） | — | — |

结论：
- 窗外帧存在真实分歧：导出逐帧渲染整条时间线，经过窗内帧时在 _transitionLegMaskState 抛错；预览只渲染被请求的窗外帧，该帧 secondary == null，走 G38 成功。
- **静态 opacity 不是缺口**：opacity 不属于 clipMaskSameClipEffectsActive 统计的 crop / transform2d / colorBasic，隔离腿 opacity 固定 1.0、由合成函数施加一次，因此 mt + 非恒等静态 opacity 已被 G39 覆盖。任务描述中列出的「静态 opacity」据此归入回归项，不作为新增能力。
- **多轨上层轨转场已一致**（dissolve 与 wipe 均实测），归入回归项；缺口在单轨与多轨最底可见轨。
- 窗外片段（无转场）mt + crop 已由 G38 一致，无分歧。

### 1.4 支持范围矩阵

| 组合 | 4dad67eb | G41 |
| --- | --- | --- |
| 转场窗口内 G26 / G37 / G39 腿 | 成功 | 不改（逐字节回归） |
| 非转场 mt + 非恒等静态效果 | 成功（G38） | 不改（回归） |
| **单轨 dissolve，视频腿 mt + 同片段非恒等静态 crop / transform2d / colorBasic（左 / 右 / 双腿）** | 窗内两侧拒绝；窗外预览成功、导出失败 | **本刀** |
| **单轨 8 种非叠化转场，视频腿同上** | 同上 | **本刀**（同一分类点，零额外像素算法；G37 S7 的 wipe / lumaWipe 拒绝断言随之迁移） |
| **单轨 dissolve，不透明静帧腿同上** | 同上 | **本刀** |
| **多轨最底可见轨转场腿同上** | 同上 | **本刀** |
| 多轨上层轨转场腿同上 | 已成功且一致 | 回归核对 |
| mt + 非恒等静态 opacity（无 crop 等） | 已成功且一致（G39） | 回归核对 |
| 透明静帧腿 mt（± 效果），转场内外 | 拒绝 | 不做（G40 只覆盖非转场且在审） |
| mask 关键帧 / transform 关键帧 / 效果关键帧 + mt，转场内 | 拒绝 | 不做 |
| 不可逆或非有限 transform | 拒绝 | 不做，维持拒绝 |
| mask 尺寸 ≠ 帧尺寸 | 拒绝 | 不做，维持拒绝 |
| 非叠化转场静帧腿 | HANDLE_UNAVAILABLE | 不做，维持 |
| 不支持的 mask 形状参数 / 混合模式 | 按现状拒绝 | 不做 |

### 1.5 合成顺序

每条腿：隔离腿以 opacity 1.0 经共享采样路径渲染 → G38 在源坐标求变换后 mask 覆盖率并施加 crop / transform2d / colorBasic（与 G38 非转场完全同一函数）→ 两腿进入 G30 dissolve 或 G32 非叠化合成 → 腿 opacity 按 G30 / G32 既有规则施加一次。转场进度只决定两腿如何合成。

---

## 2. 设计方案对比与选型

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| **A** | 在 _transitionLegMaskState 中，G39 的 clipMaskTransformSpec 回退之后、rethrow 之前，尝试 G38 clipMaskTransformWithSameClipEffectsSpec；返回非 null 且 clipMaskSameClipEffectsActive 则分类为新增状态 g38TransformEffects，继续进入既有 _composeMaskedDissolveLegs / _composeMaskedNonDissolveLegs。隔离腿经非转场分支到达 G38，由 _applyTransformedClipMaskWithEffectsIfAny 渲染，并自带透明 / 无法判定静帧、mask 尺寸、源尺寸守卫。studio_document 产品代码不改 | 复用 G38 数学与 G30 / G32 合成，零新像素算法；没有任何腿是 g38TransformEffects 时分类结果不变，G30 / G32 / G37 / G39 逐字节不变；同时修复窗外「预览成功、导出失败」；与 G40 无耦合 | 需给枚举加一个值；隔离腿多一次 G38 源帧采样（与非转场 G38 相同成本） | **推荐** |
| B | 在隔离腿工程上把变换后的 mask 烘焙成新 blob，再按 G37 渲染 | 分类少改 | 写 blob、改工程 JSON，破坏只读采样；量化误差 | 否决 |
| C | 放宽 clipMaskTransformSpec 接受非恒等效果 | 少写判断 | G36 分支会把带效果的腿按无效果处理，像素错误；影响 G36 / G39 | 否决 |
| D | 修改 native 转场渲染 | — | 触及 C++ / FFI | 否决 |

---

## 3. 技术规格（方案 A）

### 3.1 准入子集（G41 v1）

对转场窗口内每一条腿：
1. none / g26 / g34Effects / g36Transform：现状路径；
2. 该腿满足 clipMaskTransformWithSameClipEffectsSpec（非恒等、可逆、有限、静态 transform；同片段 crop / transform2d / colorBasic 静态）且 clipMaskSameClipEffectsActive 为 true，且该腿资产为视频，或（仅 dissolve）不透明静帧。

两腿可分别属于 1 或 2。范围：单轨与多轨最底可见轨的 dissolve + 8 种非叠化转场；上层轨作回归核对。

其余维持现状错误码：mask / 效果关键帧、双 mask、不可逆或非有限矩阵、透明 / 无法判定静帧、mask 尺寸不符 → UNSUPPORTED_EDIT_TECHNIQUE；非叠化静帧腿 → HANDLE_UNAVAILABLE；blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH。

### 3.2 文档层

不修改 studio_document 产品代码（准入已由 isSkippableClipMask 的 G38 回退放行）。新增文档层测试断言转场工程腿的 G38 查询、隔离腿工程保留效果与 transform。

### 3.3 SDK 接入点 packages/studio_sdk/lib/studio_sdk.dart

- enum _TransitionLegMaskState（:5305）增加 g38TransformEffects。
- _transitionLegMaskState（:1840–1873）：在 :1862–1868 的 G39 回退之后、:1869 rethrow 之前，try { if (clipMaskTransformWithSameClipEffectsSpec(json, clipId) != null && clipMaskSameClipEffectsActive(json, clipId)) return g38TransformEffects; } on StudioException catch (e) { if (e.code != 'UNSUPPORTED_EDIT_TECHNIQUE') rethrow; }，然后 rethrow 原错误。REF_NOT_FOUND / RESOURCE_ROLE_MISMATCH 原样传播。
- g38TransformEffects 腿与 g34Effects 腿一样，需要透明静帧守卫：在 :1706–1718 的 g34Effects 守卫条件中加入 g38TransformEffects，对其调用 _refuseNonOpaqueStillTransitionLeg（G38 函数本身也拒绝透明静帧，双重守卫保持与 G37 一致的错误时机）。
- 两腿均为 none → 直接返回 frame（不变）。
- 隔离腿采样、合成函数、非转场分支不改。

### 3.4 退化与一致性保证

- 没有任何腿为 g38TransformEffects → 分类与现状一致，G30 / G32 / G37 / G39 逐字节不变；
- 非转场点不经过转场分支，G26 / G34 / G35 / G36 / G38 逐字节不变；
- 窗外帧：预览不变，导出不再因窗内帧失败，并与预览逐字节一致；
- 整数平移 mt 且 mask 为 0/255：腿结果等于把 mask 平移相同像素（越界补 0）后的 G37 输出；
- 效果退化为恒等时走 G39，不进入 G38（clipMaskSameClipEffectsActive 为 false）；
- 节目音频不受影响。

### 3.5 仍未解决的缺口（后续）

- 转场窗口内透明静帧 + mt（± 效果）；
- 非转场透明静帧 + mt（G40，在审）；
- mask / transform / 效果关键帧 + mask；
- mask 尺寸 ≠ 帧尺寸；
- 非叠化转场静帧腿（HANDLE_UNAVAILABLE）；
- 单轨实时播放（不经过共享采样路径）。

### 3.6 错误码

不新增错误码。

### 3.7 全局红线与静态门禁

- 纯 Dart；studio_document 产品代码零改动，无新增非 Web 安全导入（WEB_SAFE_IMPORT_0_HITS）。
- docs/implementation/ 0 命中（DOCS_IMPL_0_HITS）；零冻结测试改动。
- dart analyze 0 新增 issue。
- 零新增公开 StudioWorkspace API；零 C++ / FFI / UI / 音频域 / 字幕导出 / studio_peer_ui；不改 schemas/project.schema.json、SQLite user_version = 9、LICENSE.core、docs/implementation/、冻结测试。
- 仅云端 Linux CPU 本地口径。

### 3.8 既有测试迁移审计（需四方明确确认）

在 4dad67eb 上检索 packages/studio_document/test/ 与 packages/studio_sdk/test/ 中含非恒等 mask transform 的文件，逐一核对其用例是否位于转场、是否叠加同片段非恒等效果、是否断言拒绝。

**需要迁移（2 处，均为本线非冻结测试）**：

| # | 文件 | 测试 | 行号 | 现状 | G41 迁移方式 |
| --- | --- | --- | --- | --- | --- |
| 1 | packages/studio_sdk/test/preview_export_consistency/g39_transition_mask_transform_preview_export_20261219_test.dart | S7 'fail-closed boundaries and regressions' 第 2 项 | 注释 :876「(inside window, G40)」；夹具 :878–883（dissolve，左腿 cropLeft + transform [1, 0, 0, 1, 4, 0]）；:885 expectRefused 帧 15 | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 改为帧 15 两侧成功且预览 == 导出逐字节，并补窗外帧 2 / 28 两侧成功且一致；注释中的「G40」改为「G41」 |
| 2 | packages/studio_sdk/test/preview_export_consistency/g37_transition_clip_mask_effects_preview_export_20261219_test.dart | S7 'fail-closed boundaries: ...' | 注释 :945；循环 :946–957（dissolve / wipe / lumaWipe，:950 cropLeft，:952 transform [2, 0, 0, 1, 0, 0]）；断言 :955–956 | 两侧 UNSUPPORTED_EDIT_TECHNIQUE | 三个 kind 均改为帧 15 两侧成功且一致，并补窗外帧 |

**不迁移（继续断言拒绝或与本刀无关）**：

| 文件 | 位置 | 原因 |
| --- | --- | --- |
| packages/studio_document/test/preview_export_consistency/g39_transition_mask_transform_20261219_test.dart D4 | :350–361，dissolve + 非恒等 crop + transform [1, 0, 0, 1, 4, 0] | 只断言 clipMaskTransformSpec（G36 查询）抛错，G41 不改该查询 |
| 同文件 D5 | :385–396 | 只断言 clipMaskWithSameClipEffectsSpec 拒绝非恒等 transform，不改 |
| packages/studio_document/test/preview_export_consistency/g37_transition_clip_mask_effects_20261219_test.dart D4 | :301–307 nt / nt2，admissionRefused: false | 同上，只断言 clipMaskWithSameClipEffectsSpec 抛错 |
| packages/studio_sdk/test/preview_export_consistency/g39_transition_mask_transform_preview_export_20261219_test.dart S7 第 1 项 | :860–874 透明静帧 + mt | 透明静帧，不做 |
| g35 SDK S7、g36 SDK S5、g38 SDK S7 透明静帧用例 | 透明静帧 + mt | 不做 |
| g36 / g38 SDK 与文档层其余 mt 用例 | 非转场，或 G39 已迁移为成功 | 与本刀无关 |
| g32 SDK S8 | :764–781 | G39 已迁移为成功（无效果），回归 |

**冻结判定**：4dad67eb 上 docs/implementation/ 下检索 'mask.transform'、'mask transform'、'maskTransform'、'clipMask'、'clip mask'、'clip_mask' 及 g36–g39 测试文件名，0 命中（DOCS_IMPL_0_HITS）。

**审计结论**：需迁移 **2 处**。若编码回归发现其他锁定用例，先停下并在 R2 列出后再送审。

### 3.9 文件冲突核对

- 本刀只改 studio_sdk.dart 的 _transitionLegMaskState、_TransitionLegMaskState 与转场分支的透明静帧守卫条件。G40 编码 2d7338b1（在审）也修改 studio_sdk.dart；合并时以届时最新主线按符号重新定位，若 G40 先合入需复核 _transitionLegMaskState 周边行号。
- 其他并行线（XD10、美术 UI）不涉及该采样路径。

---

## 4. 编码阶段文件清单与 TDD 测试矩阵

文件清单：
1. 修改 packages/studio_sdk/lib/studio_sdk.dart（§3.3）。
2. 新增 packages/studio_document/test/preview_export_consistency/g41_transition_mask_transform_effects_20261219_test.dart（D1–D5）。
3. 新增 packages/studio_sdk/test/preview_export_consistency/g41_transition_mask_transform_effects_preview_export_20261219_test.dart（S1–S8）。
4. 迁移 §3.8 两处。
5. 本文档追加 R2 编码与验证记录。

### 4.1 文档层 D1–D5

| 编号 | 断言 |
| --- | --- |
| D1 | dissolve 与 8 种非叠化转场工程，左 / 右腿 mt + 非恒等静态 crop / transform2d / colorBasic：clipMaskTransformWithSameClipEffectsSpec 返回 spec，clipMaskSameClipEffectsActive 为 true，isSkippableClipMask 为 true，admittedClipEffects 不抛错；clipMaskSpec、clipMaskTransformSpec、clipMaskWithSameClipEffectsSpec 仍抛 UNSUPPORTED_EDIT_TECHNIQUE |
| D2 | projectJsonWithIsolatedTransitionLeg 保留该腿 mask、非恒等 transform、invert 与已求值的静态非恒等 crop / transform2d / colorBasic，opacity 固定 1.0 |
| D3 | 退化：效果恒等 → clipMaskTransformSpec 返回 G39 spec；transform 恒等 + 非恒等效果 → clipMaskWithSameClipEffectsSpec 返回 G37 spec |
| D4 | 继续拒绝：效果关键帧、mask 关键帧、双 mask、不可逆 / 非 6 元 / 非有限 transform → UNSUPPORTED_EDIT_TECHNIQUE；blob 缺失 REF_NOT_FOUND；role 不符 RESOURCE_ROLE_MISMATCH |
| D5 | G39 D4（:350–361）与 G37 D4 nt / nt2 语义不变 |

### 4.2 SDK 端到端 S1–S8（预览 = S1ProgramCompositor 时间线合成帧，导出 = 真实 exportVideo preEncoderRgbaDiagnostic，--concurrency=1）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨 dissolve，左腿视频 mt [1, 0, 0, 1, 4, 0] + crop 左 0.25：帧 15 两侧成功，预览 == 导出逐字节；等于平移后 mask 的 G37 输出 |
| S2 | 单轨 dissolve，右腿与双腿 mt + scale / exposure，含 invert = true：帧 15 及窗外帧 2 / 28 两侧成功且一致 |
| S3 | 单轨 dissolve，旋转 + 平移、错切 mt + 组合效果；灰度渐变 mask 软边 |
| S4 | 单轨 8 种非叠化转场，左 / 右 / 双腿视频 mt + 非恒等效果：帧 15 与窗外帧两侧成功且一致 |
| S5 | 单轨 dissolve，左 / 右腿不透明静帧 mt + 非恒等效果：两侧成功且一致 |
| S6 | 多轨最底可见轨 dissolve 与一种非叠化转场，腿 mt + 非恒等效果 + opacity 0.5：两侧成功且一致，opacity 只施加一次；上层轨 dissolve / wipe 作逐字节回归 |
| S7 | 边界 fail-closed 与回归：透明静帧 mt + 效果（dissolve 窗内外）维持拒绝；非叠化静帧腿维持 HANDLE_UNAVAILABLE；不可逆矩阵、mask 关键帧、效果关键帧、mask 尺寸不符维持拒绝；损坏 mask 两侧同码；mt + 静态 opacity 0.5（G39）回归；G30 / G32 / G36 / G37 / G38 / G39 回归逐字节；§3.8 两处迁移后通过 |
| S8 | 节目音频 PCM：同一转场工程带 / 不带腿 mt + 非恒等效果时 captureExportProgramPcm 逐字节不变 |

RED 预期：实现前 S1–S6 在 _transitionLegMaskState 抛 UNSUPPORTED_EDIT_TECHNIQUE（上层轨回归部分除外），D1–D5 通过。

回归：packages/studio_document/test/preview_export_consistency/ 全量，以及 studio_sdk 的 G32 / G36 / G37 / G38 / G39（及届时已合入的 G40）相关文件；dart analyze 对修改与新增文件 0 新增 issue。

---

## 5. 变更记录与诚实边界

- R1（2026-12-19 Asia/Shanghai）：初稿。基于 4dad67eb 选定「转场窗口内非恒等可逆静态 mask.transform + 同片段非恒等静态 crop / transform2d / colorBasic」，推荐方案 A（_transitionLegMaskState 增加 G38 回退，隔离腿复用 _applyTransformedClipMaskWithEffectsIfAny）。探针在 4dad67eb 上以临时测试文件执行，之后已删除。实测更正两点：mt + 非恒等静态 opacity 已被 G39 覆盖；多轨上层轨转场 mt + crop 已两侧一致。§3.8 列出 2 处迁移。
- 诚实边界：仅云端 Linux CPU 本机单测与静态门禁口径；**预览与导出整体仍不一致**；不宣称六端真机、UI 接线、付费接口或商店发行验收；未推送、未合入。

---

## 6. R2 编码与验证记录（2026-12-19 Asia/Shanghai）

- **状态**：Stage 3 编码完成，按先红后绿 TDD。编码工作区 /workspace/studio-pec-g41-code-20261219，分支 jiujiu/pec-g41-transition-mask-transform-effects-code-20261219，基线 **f0840401**（已合入 PEC G40 编码 2d7338b1），remote.origin.pushurl = DISABLED，未推送、未合入。规划 R1 基于 4dad67eb，编码按符号名在 f0840401 重新定位。
- **RED**：
  - 文档层 g41 D1–D5：**5/5 通过**（与规划预期一致：文档层准入已由 isSkippableClipMask 的 G38 回退放行）。
  - SDK 层 g41 S1–S8：实现前 **+1 −7**。S1–S6 均在 StudioWorkspace._transitionLegMaskState（f0840401 studio_sdk.dart:1857）抛 UNSUPPORTED_EDIT_TECHNIQUE；S6 上层轨 dissolve / wipe 回归部分实现前已两侧 NO_ERROR。
  - S7 在 RED 阶段未通过：损坏 mask PNG + crop 在 dissolve 窗内帧 15，预览返回 UNSUPPORTED_EDIT_TECHNIQUE、导出返回 MASK_MEDIA_UNSUPPORTED（两侧不同码）。原因是预览在分类阶段先被 _transitionLegMaskState 拒绝，导出则先解码 mask。实现后两侧均为 MASK_MEDIA_UNSUPPORTED，S7 通过。RED 阶段 S7 失败属于本缺口的表现，不是测试夹具错误。
  - S8 在 RED 阶段通过（PCM noMask=768000 == withMask=768000）。原因：音频准入 admittedAudioClipEffects 只接受 gain，带 crop 的视频腿若参与节目音频会被拒绝；沿用 G37 / G39 的夹具（音频在底轨，被编辑的腿是上层轨不透明静帧）时，上层轨转场在 G41 前已两侧一致。曾尝试单轨与底轨夹具，均在音频准入处被拒。因此 **S8 只作为节目音频逐字节不变的回归检查，不构成 RED 证据**。
- **GREEN（方案 A）**：只改 packages/studio_sdk/lib/studio_sdk.dart（+21/−4）：
  - enum _TransitionLegMaskState 增加 g38TransformEffects；
  - _transitionLegMaskState 在 G39 的 clipMaskTransformSpec 回退之后、rethrow 之前，尝试 clipMaskTransformWithSameClipEffectsSpec，返回非 null 且 clipMaskSameClipEffectsActive 为 true 时返回 g38TransformEffects；非 UNSUPPORTED_EDIT_TECHNIQUE 的错误码原样传播；
  - 转场分支透明静帧守卫的条件与两腿判断中加入 g38TransformEffects，调用 _refuseNonOpaqueStillTransitionLeg；
  - 隔离腿仍经非转场分支到达 G38 的 _applyTransformedClipMaskWithEffectsIfAny；G40 的 allowTransparentStill 只作用于 G36 路径，隔离腿调用仍传 allowTransparentStillMaskTransform: false，未改动。
  - studio_document 产品代码零改动；零新增公开 StudioWorkspace API；零新增错误码。
- **§3.8 迁移（2 处，已由四方确认）**：
  - g39 SDK S7 第 2 项：由帧 15 两侧拒绝改为帧 15 / 2 / 28 两侧成功且预览 == 导出逐字节，注释由「G40」改为「G41」；
  - g37 SDK S7 mt 循环（dissolve / wipe / lumaWipe）：由两侧拒绝改为帧 15 / 2 / 28 两侧成功且一致。
  - 文档层 G39 D4 / D5 与 G37 D4 未改。
- **测试调整**：g41 SDK S4（8 种非叠化 × 左 / 右 / 双腿）实测约 75 秒，超过 --timeout 2x 的 60 秒上限，故给 S4 单独标注 timeout: Timeout(Duration(minutes: 4))（仓库已有同类写法，如 g32 文件级 @Timeout）。
- **验证（云端 Linux CPU 本机）**：
  - dart analyze：新增 / 修改的 5 个 .dart 文件共 6 条，均为 studio_sdk.dart 既有提示（基线同样存在），0 新增 issue；
  - studio_document test/preview_export_consistency/ 全量：**+509 全绿**（含 G40、G41 D1–D5）；
  - studio_sdk（--concurrency=1 --timeout 2x）：G41 **8/8**（S8 PCM noMask=768000 == withMask=768000）、G40 **8/8**、G39 **8/8**（含迁移）、G38 **8/8**、G37 **8/8**（含迁移）、G36 **8/8**、G35 **8/8**；
  - DOCS_IMPL_0_HITS；零触碰 UI、studio_peer_ui、字幕、音频域、C++ / FFI、schema v9、LICENSE.core、docs/implementation/ 与冻结测试。
- **诚实边界**：仅云端 Linux CPU 本机单测与静态门禁口径；**预览与导出整体仍不一致**（例如转场窗口内透明静帧 + mt ± 效果、关键帧、mask 尺寸不符、非叠化静帧腿仍按现状拒绝）；不宣称六端真机、UI 接线、付费接口或商店发行验收。
