# PEC G30 纯文档规划：叠化（dissolve）转场窗口内的片段 mask 在时间线预览与真实 encodeS1 导出中一致生效（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4，且 §3.8 既有非冻结测试迁移获四方明确确认后，再进入编码）。
> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**`3930aa65`**（已合入 XD10 Batch 25 `ac3a0541` 与 P0-A UI Batch 26 `3930aa65`）。规划工作区 `/workspace/studio-pec-g30-plan-20261219`，分支 `jiujiu/pec-g30-mask-dissolve-plan-20261219`，`remote.origin.pushurl = DISABLED`。下文行号均以 `3930aa65` 为准。
> **与 PEC G29 的关系**：PEC G29 编码 `22602ef6` 已 4/4 通过、尚未合入主线。G29 只改 `packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart`、G27 / G28 SDK 测试、两个新 G29 测试与 G29 规划文档；G30 对这些文件**零触碰**，两条线文件集合不相交，先后合入顺序不影响本规划。编码分支从届时最新主线开出。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理「片段 `mask` 与叠化转场」的组合，以及同一检查点上暴露出的「仅右腿 mask 被静默忽略」「转场窗口外导出失败」两类不一致。非叠化转场（`lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `clockWipe` / `zoom`）窗口内任一腿带 mask 仍 fail-closed；G26 子集之外的 mask（非恒等 mask transform、mask 关键帧、同片段非恒等 crop / transform2d / colorBasic、mask 尺寸与源帧不同、非 8 位灰度非隔行 PNG）维持现状。单轨实时播放不经过 `_previewTimelineDocument`，不在范围。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 现状与代码证据

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 说明 |
| --- | --- | --- |
| G11–G16 | 单轨 zoom、多轨合成、关键帧、G15 画布背景等 | 已合入 |
| G17 | 非最底可见轨叠化：隔离腿采样 + 纯 Dart 线性光覆盖率叠化 `composeDissolveCoverageLayer` | 已合入 |
| G18–G25 | 非最底可见轨 wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom | 已合入 |
| G26 | 片段 `mask` 效果（静态、恒等 mask transform、同片段 crop / transform2d / colorBasic 恒等或缺省、8 位灰度非隔行 PNG），**非转场片段** | 已合入；G26 §3.5 明确把转场窗口内 mask 列为不做 |
| G27 / G28 | 静帧自身 alpha；静帧自身 alpha × 片段 mask | 已合入 |
| G29 | 调色板 + `tRNS`、16 位 RGBA / GA 静帧自身 alpha | 编码 `22602ef6` 4/4，待合入；与本刀无文件交集 |

### 1.2 G26 记录的剩余缺口中与本刀相关的部分

G26 规划 §3.6 把「转场窗口内的 mask」列为仍拒绝项，理由是「两侧腿的 mask 需在混合前分别施加，本刀不做」。G30 就是补上其中的**叠化**部分。

### 1.3 缺口的代码位置（`3930aa65`）

| 位置 | 现状 |
| --- | --- |
| `packages/studio_sdk/lib/studio_sdk.dart:1551–1596` `_applyClipMaskIfAny(ProjectDocument document, TimelineVideoPoint point, SourcePreviewFrame frame, {required bool layerCoverage})` | `:1563` `final spec = clipMaskSpec(json, point.clipId);` 只看左腿（主片段）。`:1564` `if (spec == null) return frame;` 因此右腿单独带 mask 时直接返回未施加 mask 的混合帧。`:1566–1569` `if (point.secondary != null) throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');` 左腿带 mask 且处于任何转场窗口时拒绝。 |
| `packages/studio_sdk/lib/studio_sdk.dart:1857–1869` | 单轨路径 `previewAssetSource(..., secondary: point.secondary, ...)` 返回 native 已混合的帧，之后 `:1857` 静帧 alpha、`:1864` `_applyClipMaskIfAny`。 |
| `packages/studio_sdk/lib/studio_sdk.dart:1756–1869` `_previewTimelineDocument` | 预览与导出共用的采样点；多轨时 `:1794` 转入 `_composeS1StackedProgramFrame`，逐轨生成单轨副本后经 `previewDocumentAt` / `previewLayerDocumentAt` 回到本函数。 |
| `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:398–473` | 非最底轨叠化：`:406` / `:414` 用 `projectJsonWithIsolatedTransitionLeg` 生成左右腿隔离文档，`:419` / `:420` 经 `coverageSampler = previewLayerDocumentAt` 采样（即 `layerCoverage: true`，G26 mask 在隔离腿上自动施加），`:464` `composeDissolveCoverageLayer` 线性光覆盖率叠化。 |
| `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:1169–1214` | 多轨中最底可见轨不走隔离腿，整轨单轨副本经 `sampleLayer`（覆盖率采样）渲染，native 直接输出已混合的叠化帧，再在 `_applyClipMaskIfAny` 处遇到 mask。 |
| `packages/studio_document/lib/s5_upper_dissolve_layer.dart:79–357` `projectJsonWithIsolatedTransitionLeg(Map<String, dynamic> singleTrackJson, {required TimelineVideoPoint leg, required Q time})` | `:233–236` 删除不属于保留片段的 clip-owned 效果（含另一腿的 mask 效果），但**不清理**因此失去引用的 `role: 'mask'` blob；`:356` `ProjectDocument.fromJson(d)` 触发准入，`local_admission.dart:176–180` 对未被引用的 mask blob 抛 `PROXY_RESOURCE_UNREFERENCED`。对照：`s5_video_track_stack.dart:278–304` 的 `projectJsonWithSingleVideoTrack` 已有「删除失去引用的 mask blob」逻辑，隔离腿函数没有。 |
| `native/studio_media/src/studio_media.cpp:644–670` `render_dissolve_frame` | 见 §1.4 探针 1。 |
| `native/studio_media/src/studio_media.cpp:1945–1964` | 覆盖率出口的转场分支同样调用 `render_dissolve_frame(..., 65536, second_opacity, ...)`，左腿 opacity 固定 65536（`:1964`），输出 alpha = 255。 |

### 1.4 只读代码探针（云端 Linux 本机，规划阶段，不改仓库代码）

探针做法：把 G26 SDK 测试 `:1–412`（辅助函数）复制为临时文件 `zz_g30probe*_test.dart`，追加探针 `main()`，用 `STUDIO_MEDIA_LIBRARY` 指向与 `3930aa65` 同一 native 源码版本（`70b66b03`）的已构建 `libstudio_media.so` 运行；运行后删除临时文件，`git status -sb` 干净。预览 = `S1ProgramCompositor` 合成帧（与 G26 测试 `_preview` 相同），导出 = 真实 `exportVideo` 的 `preEncoderRgbaDiagnostic`。素材为 128×72 纯色片段，mask 为左半 0 / 右半 255 的 8 位灰度 PNG，叠化 `before = after = 1/6 s`，30 fps，切点 0.5 s，窗口内取样帧 13 / 15 / 17，窗口外取样帧 2（左腿）/ 5、28（右腿）。

**探针 1：native 叠化公式（源码核对）**

`render_dissolve_frame`（`:646–670`）：先用 `render_opacity_frame(..., &left)` / `render_opacity_frame(..., &right)` 把两腿渲染为场景线性 float RGB（左腿 opacity 固定 65536，右腿为 `second_opacity`）；`const float x = mix/65536.f;`；逐像素逐通道 `linear = (1-x)*left[at*3+c] + x*right[at*3+c]`；`encoded = linear < .018f ? linear*4.5f : 1.099f*pow(linear, .45f) - .099f`；`rgba = clamp(lround(encoded*255.f), 0, 255)`；`rgba[at*4+3] = 255`。即**场景线性 BT.709 叠化，输出不透明**。`decodeBt709` / `encodeBt709`（`s5_video_track_stack.dart:378–391`）注释即「matching native studio_media.cpp:515-518 exactly」，可直接复用。

**探针 2：仅右腿带 mask 被静默忽略**

| 场景 | 帧 | 预览 | 导出 | 像素（左 x=8 / 右 x=120，y=30） |
| --- | --- | --- | --- | --- |
| 单轨叠化，无 mask | 15 | 成功 | 成功 | `[180, 75, 0, 255]` / `[180, 75, 0, 255]`，两侧一致 |
| 单轨叠化，仅右腿 mask | 15 | 成功 | 成功 | `[180, 75, 0, 255]` / `[180, 75, 0, 255]`，**与无 mask 完全相同 → 右腿 mask 被忽略** |
| 单轨叠化，仅右腿 mask | 28（窗口外，右腿） | 成功 | 成功 | `[0, 0, 0, 255]` / `[0, 107, 0, 255]`，窗口外 mask 生效 |
| 单轨 wipe，仅右腿 mask | 15 | 成功 | 成功 | `[0, 105, 0, 255]` / `[255, 23, 0, 255]`，与 wipe 无 mask 完全相同 → 非叠化转场中右腿 mask 同样被忽略 |
| 多轨最底轨叠化，仅右腿 mask | 15 | 成功 | 成功 | `[0, 73, 180, 255]`，与最底轨叠化无 mask 相同 → 被忽略 |

**探针 3：左腿带 mask 时，转场窗口外的预览 / 导出不一致**

| 场景 | 帧 | 预览 | 导出 |
| --- | --- | --- | --- |
| 单轨叠化，左腿 mask | 15（窗口内） | `UNSUPPORTED_EDIT_TECHNIQUE` | `UNSUPPORTED_EDIT_TECHNIQUE` |
| 单轨叠化，左腿 mask | 2（窗口外） | 成功（`[0, 0, 0, 255]` / `[255, 23, 0, 255]`） | **`UNSUPPORTED_EDIT_TECHNIQUE`** |
| 单轨叠化，左腿 mask | 28（窗口外） | 成功 | **`UNSUPPORTED_EDIT_TECHNIQUE`** |
| 单轨叠化，左腿 mask | 2 / 15，公开 `previewTimelineAt` | 2 成功；15 `UNSUPPORTED_EDIT_TECHNIQUE` | 2 与 15 均 `UNSUPPORTED_EDIT_TECHNIQUE` |
| 单轨 wipe，左腿 mask | 2（窗口外） | 成功 | **`UNSUPPORTED_EDIT_TECHNIQUE`** |
| 多轨最底轨叠化，左腿 mask | 15 / 5（窗口外） | 15 两侧 `UNSUPPORTED_EDIT_TECHNIQUE`；5 预览成功、导出 `UNSUPPORTED_EDIT_TECHNIQUE` | 同左 |
| 单轨 G15 非黑背景 + 叠化，左腿 mask | 15 | `UNSUPPORTED_EDIT_TECHNIQUE` | `UNSUPPORTED_EDIT_TECHNIQUE` |

原因：导出逐帧渲染整条时间线，只要有一帧落在「左腿带 mask 的转场窗口」就整体失败；预览只渲染被请求的那一帧。用户看到的是「预览能看、导出失败」。

**探针 4：上层轨叠化，隔离腿文档遗留未引用 mask blob**

| 场景 | 帧 | 预览 | 导出 |
| --- | --- | --- | --- |
| 上层轨叠化，无 mask | 15 | 成功 | 成功（`[180, 76, 0, 255]`） |
| 上层轨叠化，仅左腿 mask | 15 | `PROXY_RESOURCE_UNREFERENCED` | `PROXY_RESOURCE_UNREFERENCED` |
| 上层轨叠化，仅右腿 mask | 15 | `PROXY_RESOURCE_UNREFERENCED` | `PROXY_RESOURCE_UNREFERENCED` |
| 上层轨叠化，两腿同一 mask blob | 15 | 成功 | 成功，两侧一致（`[0, 14, 255, 255]` / `[180, 76, 0, 255]`，mask 已生效） |
| 上层轨叠化，两腿**不同** mask blob | 15 | `PROXY_RESOURCE_UNREFERENCED` | `PROXY_RESOURCE_UNREFERENCED` |

结论：隔离某一腿时，另一腿的 mask blob 若不再被任何保留效果引用，就会触发 `PROXY_RESOURCE_UNREFERENCED`；两腿共用同一 blob 时另一腿效果被删但 blob 仍被本腿引用，所以碰巧成功。

**探针 5：两腿都带 mask 的单轨叠化，与非叠化转场**

| 场景 | 帧 | 预览 | 导出 |
| --- | --- | --- | --- |
| 单轨叠化，两腿 mask | 15 | `UNSUPPORTED_EDIT_TECHNIQUE` | `UNSUPPORTED_EDIT_TECHNIQUE` |
| 单轨 wipe，左腿 mask / 两腿 mask | 15 | `UNSUPPORTED_EDIT_TECHNIQUE` | `UNSUPPORTED_EDIT_TECHNIQUE` |

### 1.5 相关既有签名（已逐一核对）

- `ClipMaskSpec? clipMaskSpec(Map<String, dynamic> project, String clipId)`（`s5_clip_mask.dart:48`）：无 mask 或 mask 被禁用返回 `null`；子集外抛 `UNSUPPORTED_EDIT_TECHNIQUE`，blob 缺失抛 `REF_NOT_FOUND`，角色不符抛 `RESOURCE_ROLE_MISMATCH`。
- `Uint8List applyClipMaskToCoverageLayer({required Uint8List rgba, required int width, required int height, required Uint8List maskGray, required int maskWidth, required int maskHeight, required bool invert})`（`s5_clip_mask.dart:200`）。
- `Uint8List applyClipMaskToBlackComposite({required Uint8List rgba, required int width, required int height, required Uint8List maskGray, required int maskWidth, required int maskHeight, required bool invert})`（`s5_clip_mask.dart:229`）。
- `double decodeBt709(int encoded)`（`s5_video_track_stack.dart:378`）、`int encodeBt709(double linear)`（`:387`）。
- `bool isCrossDissolvePoint(TimelineVideoPoint point)`（`s5_upper_dissolve_layer.dart:55`）：`secondary != null` 且 8 个非叠化转场样本全为 `null`。
- `Map<String, dynamic> projectJsonWithIsolatedTransitionLeg(Map<String, dynamic> singleTrackJson, {required TimelineVideoPoint leg, required Q time})`（`s5_upper_dissolve_layer.dart:79`）。
- `Uint8List composeDissolveCoverageLayer({required int width, required int height, required Uint8List left, required Uint8List right, required int mixQ16, required int rightOpacityQ16})`（`s5_upper_dissolve_layer.dart:371`）。
- `MaskGrayImage decodeMaskGrayPng(List<int> bytes)`（`packages/studio_sdk/lib/s5_mask_png_decoder.dart:52`）。
- `TimelineVideoPoint`：`clipId`、`secondary`、`mixQ16`、`opacityQ16`（`timeline_graph.dart:33–36`）。

### 1.6 既有测试影响（关键）

| 测试 | 位置 | 现状断言 | G30 影响 |
| --- | --- | --- | --- |
| G26 SDK S6 叠化用例 | `packages/studio_sdk/test/preview_export_consistency/g26_clip_mask_preview_export_20261219_test.dart:657–679`：`:657` 注释「Transition window: two sequential clips with a dissolve, left clip masked.」；`:672–673` 取帧 15 的预览 / 导出错误码；`:675–676` `expect(pt, 'UNSUPPORTED_EDIT_TECHNIQUE')` / `expect(et, 'UNSUPPORTED_EDIT_TECHNIQUE')`；`:678–679` 窗口外帧 2 只预览、只断言长度 | **会失败**：G30 后帧 15 两侧成功且一致 | 必须迁移，见 §3.8 |
| G26 其余用例、G26 文档层测试、G17–G25、G27 / G28 | — | 无「叠化 + mask」成功路径断言；无 mask 叠化输出不变 | 预期不受影响；编码时全量复跑确认 |

**冻结判定**：在 `3930aa65` 的 `docs/implementation/` 下检索 `g26_clip_mask`，无命中；该测试只在 G26 / G27 / G28 规划文档中出现。因此 G26 SDK 测试是本线自有的**非冻结测试**，允许按 G17 / G29 §3.8 先例做有记录的迁移，并随本规划一并送四方确认。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A | 纯 Dart、Web 安全：在 `studio_sdk.dart` 的 `_previewTimelineDocument` 单轨路径中，遇到叠化窗口且任一腿（`point.clipId` 或 `point.secondary!.clipId`）带准入 mask 时，改走「逐腿隔离采样 → 逐腿施加 mask（复用 G26）→ 纯 Dart 场景线性叠化」；新增黑底口径叠化函数放在 `s5_clip_mask.dart`，覆盖率口径复用既有 `composeDissolveCoverageLayer`；修复 `projectJsonWithIsolatedTransitionLeg` 清理失去引用的 mask blob；非叠化转场任一腿带 mask 两侧同码拒绝 | 零 C++、零 FFI、零 schema、零新依赖、零 UI；预览与导出共用 `_previewTimelineDocument`，天然逐字节一致；逐腿隔离与覆盖率叠化直接复用 G17 已验证的路径；上层轨隔离腿修复后自动受益；与 G29 无文件交集 | 需要迁移 1 个非冻结既有测试用例；叠化窗口内带 mask 时多两次隔离腿采样（仅影响该情形的性能） | **选用** |
| B | 修改 native C++：让 `render_dissolve_frame` 读取两腿 mask，在混合前乘 coverage | 可一次覆盖 native 路径 | 触及 C++ 与 FFI 契约，需重建各平台 native 库，违反零 native 红线；上层轨本来就走纯 Dart 叠化，会出现两条 mask 实现 | 否决 |
| C | 在已混合的叠化帧上事后施加某一个 mask | 改动小 | 混合后无法区分两腿像素归属，数学上不等于「先逐腿 mask 再混合」；不能处理两腿不同 mask | 否决 |

---

## 3. 技术规格

### 3.1 准入子集（G30 v1）

- mask 本身沿用 G26 子集：`clipMaskSpec` 原样调用，不放宽、不新增 mask 规则。
- 转场：仅 `isCrossDissolvePoint(point) == true` 的叠化窗口支持逐腿 mask。
- 两腿分别判定：`leftSpec = clipMaskSpec(json, point.clipId)`，`rightSpec = point.secondary == null ? null : clipMaskSpec(json, point.secondary!.clipId)`。任一腿的 `clipMaskSpec` 抛错时原样向上抛（两侧同码）。
- 两腿都无 mask：完全走现有路径，输出与基线逐字节相同。

### 3.2 分支判定（`_previewTimelineDocument` 单轨路径）

在 `previewAssetSource` 之后、返回之前，以 `_applyClipMaskIfAny` 为入口扩展：

1. `point.secondary == null`：维持 G26 现状（只看 `point.clipId`）。
2. `point.secondary != null` 且 `leftSpec == null && rightSpec == null`：返回原帧（现状）。
3. `point.secondary != null` 且任一腿有 mask，且 `!isCrossDissolvePoint(point)`：抛 `UNSUPPORTED_EDIT_TECHNIQUE`。这同时修复探针 2 中「wipe 窗口内仅右腿 mask 被静默忽略」：改为两侧同码拒绝。
4. `point.secondary != null` 且任一腿有 mask，且为叠化：走 §3.3 逐腿路径，**不再**对 native 混合帧调用 G26 的转场拒绝。

G28 的 `_g28HandledFrame` 跳过逻辑只针对非转场静帧（G28 准入排除转场），保持不变。

### 3.3 逐腿隔离采样与叠化

对叠化窗口内带 mask 的情形：

1. 以当前单轨文档 JSON `json` 为输入，分别生成
   - `leftDoc = ProjectDocument.fromJson(projectJsonWithIsolatedTransitionLeg(json, leg: point, time: time))`
   - `rightDoc = ProjectDocument.fromJson(projectJsonWithIsolatedTransitionLeg(json, leg: point.secondary!, time: time))`
   该函数深拷贝输入（`jsonDecode(jsonEncode(...))`），不修改用户真实文档。
2. 用与当前调用相同的 `layerCoverage` 递归调用 `_previewTimelineDocument(legDoc, time, trackLiveProject: false, assetDocument: assetDocument ?? document, allowSourceCanvasMismatch: allowSourceCanvasMismatch, layerCoverage: layerCoverage)`。隔离腿文档只有一个片段、无转场，因此递归进入步骤 1（`secondary == null`），G26 mask 在腿上按对应口径施加一次；`trackLiveProject: false` 避免隔离文档与 live 文档哈希比较误报 `PREVIEW_PROJECT_CHANGED`。
3. 两腿尺寸必须相同，否则抛 `DISSOLVE_SOURCE_MISMATCH`。
4. 叠化：
   - `layerCoverage == false`（单轨黑底）：调用新增 `composeClipMaskDissolveBlackComposite`（§3.4）。
   - `layerCoverage == true`（单轨 G15 非黑背景的覆盖率采样、多轨各轨的覆盖率采样，含最底轨）：调用既有 `composeDissolveCoverageLayer(width:, height:, left:, right:, mixQ16: point.mixQ16, rightOpacityQ16: point.secondary!.opacityQ16)`，与上层轨 G17 路径同一函数。
5. 返回的帧保留原 native 帧的 `pts` / `startPts` / `timeBase` / `packetsRead`，只替换 `rgba`。

**opacity 口径**：native 叠化对左腿固定 opacity 65536（`studio_media.cpp:1964`）；`projectJsonWithIsolatedTransitionLeg` 把腿的 opacity 固定为 1.0；右腿 opacity 由 `composeDissolveCoverageLayer` 的 `rightOpacityQ16` 施加。黑底口径下，单轨路径的腿 opacity 由 native 预览按配方施加；G30 黑底函数按 §3.4 直接混合两腿黑底帧，与 native 无 mask 叠化在同一 opacity 语义下对齐。编码 RED 阶段须用「右腿 opacity ≠ 1 的叠化 + mask」用例实测；若发现黑底口径下右腿 opacity 被重复或遗漏施加，按「与同工程无 mask 叠化的腿 opacity 语义一致」修正，并在 R2 如实记录。

### 3.4 新增纯 Dart 函数（`packages/studio_document/lib/s5_clip_mask.dart`）

```dart
/// PEC G30: scene-linear BT.709 cross dissolve of two black-composited,
/// opaque legs, matching native render_dissolve_frame
/// (studio_media.cpp:644-670): x = mixQ16 / 65536,
/// out = encodeBt709((1 - x) * decodeBt709(L) + x * decodeBt709(R)), alpha 255.
Uint8List composeClipMaskDissolveBlackComposite({
  required int width,
  required int height,
  required Uint8List left,
  required Uint8List right,
  required int mixQ16,
})
```

- 校验：`width < 1 || height < 1` → `FRAME_SIZE_LIMIT`；`left.length != width*height*4 || right.length != width*height*4` → `S5_TRACK_STACK_SIZE_MISMATCH`；`mixQ16 < 0 || mixQ16 > 65536` → `DISSOLVE_POINT_INVALID`（与 `composeDissolveCoverageLayer` 同码）。
- 逐像素逐通道：`x = mixQ16 / 65536.0`，`out = encodeBt709((1 - x) * decodeBt709(left) + x * decodeBt709(right))`，`alpha = 255`。
- `mixQ16 == 0` 时输出等于左腿，`mixQ16 == 65536` 时输出等于右腿（在 8 位量化误差内；D1 实测记录是否逐字节相等）。
- 文件保持纯 Dart、Web 安全：只依赖已导入的 `s5_video_track_stack.dart`，不引入 `dart:io` / `dart:ffi` / `package:flutter/`。

### 3.5 隔离腿 mask blob 清理（`packages/studio_document/lib/s5_upper_dissolve_layer.dart`）

在 `projectJsonWithIsolatedTransitionLeg` 中，`d['effects'] = nextEffects;` 之后、`ProjectDocument.fromJson(d)` 之前，移植 `s5_video_track_stack.dart:278–304` 的逻辑：

- `keptMaskHashes` = `nextEffects` 中 `type == 'mask'` 且 `parameters.blobHash` 为字符串的哈希；
- `removedMaskHashes` = 原 `rawEffects` 中同类哈希减去 `keptMaskHashes`；
- 从 `d['blobs']` 删除 `role == 'mask'` 且哈希在 `removedMaskHashes` 中的 blob。

只改采样副本；两腿共用同一 blob 时该 blob 仍被保留腿引用，不删除。修复后上层轨「仅一腿 mask」与「两腿不同 mask」不再抛 `PROXY_RESOURCE_UNREFERENCED`，隔离腿采样经 G26 自动施加 mask。

### 3.6 多轨、最底轨与背景

- 上层轨叠化：不改 `s1_native_cpu_frame_source.dart`；隔离腿修复（§3.5）后，逐腿采样经 `previewLayerDocumentAt` → `_previewTimelineDocument(layerCoverage: true)` 施加 G26 mask，再由 `composeDissolveCoverageLayer` 叠化。
- 多轨最底可见轨叠化：整轨覆盖率采样进入 `_previewTimelineDocument(layerCoverage: true)`，由 §3.2 步骤 4 接管，输出覆盖率叠化层；之后按既有多轨堆叠与 `SetSequenceBackgroundRgba` 画布背景（G15）合成，不改堆叠代码。
- 单轨 G15 非黑背景：G15 分支以覆盖率采样渲染，同样由 §3.2 步骤 4 以 `layerCoverage: true` 接管，mask 降低的覆盖率露出背景色。
- 非叠化转场：`lumaWipe` / `push` / `slide` / `wipe` / `dipToColor` / `irisWipe` / `clockWipe` / `zoom` 窗口内任一腿带 mask，预览与导出两侧同码 `UNSUPPORTED_EDIT_TECHNIQUE`（含今天被静默忽略的仅右腿情形）。上层轨非叠化转场的隔离腿是单片段，不经过转场判定；其仅右腿 mask 行为本刀不改，列入 §3.7 如实记录，编码时用探针确认现状并写入 R2。

### 3.7 仍未解决的缺口（如实记录）

非叠化转场窗口内的 mask；上层轨非叠化转场隔离腿的 mask 组合；非恒等 mask transform；mask 关键帧；同片段非恒等 crop / transform2d / colorBasic；mask 尺寸与源帧不同；非 8 位灰度非隔行 PNG mask；叠化窗口内的静帧自身 alpha（G27 / G28 准入排除转场）；带节目 LUT 的 mask 片段；单轨实时播放。

### 3.8 既有非冻结测试的迁移（需四方明确确认）

原则：不删除用例，不放宽「两侧一致」要求；只把 G30 已支持的「叠化 + 左腿 mask」从「两侧拒绝」改为「两侧成功且逐字节一致」，非叠化转场 + mask 继续两侧同码拒绝。

1. **G26 SDK S6 叠化用例**（`g26_clip_mask_preview_export_20261219_test.dart:657–679`，非冻结）：
   - `:675–676` 的 `expect(pt, 'UNSUPPORTED_EDIT_TECHNIQUE')` 与 `expect(et, 'UNSUPPORTED_EDIT_TECHNIQUE')` 改为：`pt == 'NO_ERROR'`、`et == 'NO_ERROR'`，并断言帧 15 预览与导出逐字节一致；
   - 增加像素断言：帧 15 左半（左腿 mask = 0 区域）应明显暗于同帧无 mask 叠化，右半等于无 mask 叠化；
   - `:678–679` 窗口外帧 2 由「只预览、只断言长度」扩展为「预览与导出都成功且逐字节一致」，覆盖探针 3 的导出失败；
   - 注释与用例说明同步改为「G30 起叠化窗口内左腿 mask 生效」。
2. 在 G30 SDK 测试 S7 中新增「wipe + 左腿 mask」「wipe + 仅右腿 mask」两侧同码 `UNSUPPORTED_EDIT_TECHNIQUE` 断言，保证非叠化转场 fail-closed 有测试覆盖。
3. **请四方审阅者（字幕导出、音频、跨端、美术设计）明确确认**：同意把上述非冻结 G26 S6 叠化用例迁移为断言 G30 预览 == 导出，同时保持非叠化转场 + mask 两侧 fail-closed。未获明确确认前不进入编码。
4. 迁移前后的断言差异在 G30 编码 R2 中逐条列出，供四方复核。不新增运行时开关维持旧断言。

### 3.9 错误码

沿用既有码，不新增：`UNSUPPORTED_EDIT_TECHNIQUE`、`REF_NOT_FOUND`、`RESOURCE_ROLE_MISMATCH`、`MASK_MEDIA_UNSUPPORTED`、`DISSOLVE_SOURCE_MISMATCH`、`DISSOLVE_POINT_INVALID`、`FRAME_SIZE_LIMIT`、`S5_TRACK_STACK_SIZE_MISMATCH`、`HANDLE_UNAVAILABLE`、`PREVIEW_PROJECT_CHANGED`。修复后 `PROXY_RESOURCE_UNREFERENCED` 不再由上层轨单腿 mask 叠化触发；真正未引用的 mask blob 仍按原规则拒绝。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. **修改** `packages/studio_document/lib/s5_clip_mask.dart`：末尾新增 `composeClipMaskDissolveBlackComposite`（§3.4）。
2. **修改** `packages/studio_document/lib/s5_upper_dissolve_layer.dart`：`projectJsonWithIsolatedTransitionLeg` 增加失去引用的 `role: 'mask'` blob 清理（§3.5）。
3. **修改** `packages/studio_sdk/lib/studio_sdk.dart`：扩展 `_applyClipMaskIfAny`（或在其调用点前新增私有辅助）实现 §3.2 / §3.3 分支与逐腿隔离采样、叠化。
4. **新增** 文档层单元测试 `packages/studio_document/test/preview_export_consistency/g30_clip_mask_dissolve_20261219_test.dart`（D1–D6）。
5. **新增** SDK 端到端测试 `packages/studio_sdk/test/preview_export_consistency/g30_clip_mask_dissolve_preview_export_20261219_test.dart`（S1–S8）。
6. **迁移**（§3.8）G26 SDK S6 叠化用例。
7. **修改记录**：在本文档追加 R2 编码与验证记录。

**零改动红线**：`native/`（含 `native/studio_media/`）、`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart`（与 G29 `22602ef6` 零冲突）、`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`、`packages/studio_sdk/lib/s5_mask_png_decoder.dart`、`packages/studio_document/lib/s5_video_track_stack.dart`、`packages/studio_document/lib/local_admission.dart`、`packages/studio_editor_ui/`、`studio_peer_*`、`schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、全部冻结测试。

编码时用 `rg` 复核其他既有测试是否断言「转场 + mask」的错误码或上层轨叠化 mask 行为；若有受影响断言，单独列出并送四方确认，不擅自改写。

---

## 5. TDD 测试矩阵

### 5.1 文档层单元测试 D1–D6（`g30_clip_mask_dissolve_20261219_test.dart`，纯 Dart，不需要 native 库）

| 编号 | 断言 |
| --- | --- |
| D1 | `composeClipMaskDissolveBlackComposite`：`mixQ16 = 32768` 时逐通道等于按 §3.4 公式的手算值；`mixQ16 = 0` / `65536` 时分别等于左腿 / 右腿（记录是否逐字节相等）；输出 alpha 恒为 255；结果与「先在编码域线性混合」明显不同（证明在场景线性域混合） |
| D2 | 参数校验：尺寸 < 1 → `FRAME_SIZE_LIMIT`；缓冲区长度不符 → `S5_TRACK_STACK_SIZE_MISMATCH`；`mixQ16 = -1` / `65537` → `DISSOLVE_POINT_INVALID` |
| D3 | 逐腿 mask + 黑底叠化组合：左腿经 `applyClipMaskToBlackComposite` 施加左半 0 / 右半 255 mask 后再叠化，mask = 0 区域等于「黑与右腿的线性光叠化」，mask = 255 区域等于两腿直接叠化 |
| D4 | 逐腿 mask + 覆盖率叠化组合：左腿经 `applyClipMaskToCoverageLayer` 后交给 `composeDissolveCoverageLayer`，mask = 0 区域覆盖率按 `(1 - x) * 0 + x * C_R` 下降，输出与手算一致（误差 ≤ 1） |
| D5 | `projectJsonWithIsolatedTransitionLeg`：两腿不同 mask blob、隔离左腿后，右腿 mask blob 从副本 `blobs` 中删除，`ProjectDocument.fromJson` 不再抛 `PROXY_RESOURCE_UNREFERENCED`；两腿共用同一 blob 时 blob 保留；输入 `singleTrackJson` 逐字段不变（不修改用户文档） |
| D6 | `isCrossDissolvePoint` 区分：叠化点为 `true`；带 `wipe` / `push` 等任一样本的点为 `false`；无 `secondary` 为 `false`。`clipMaskSpec` 对右腿 clipId 能独立返回该腿 mask |

RED 预期：实现前 D1–D4 因 `composeClipMaskDissolveBlackComposite` 不存在而编译失败；D5 因 `PROXY_RESOURCE_UNREFERENCED` 失败。

### 5.2 SDK 端到端 S1–S8（`g30_clip_mask_dissolve_preview_export_20261219_test.dart`；预览 = `S1ProgramCompositor` 合成帧，导出 = 真实 `exportVideo` 的 `preEncoderRgbaDiagnostic`，`--concurrency=1 --timeout 2x`）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底叠化 + 左腿 mask：窗口内帧 13 / 15 / 17 预览与导出逐字节一致；左半（mask = 0）等于「黑与右腿的线性光叠化」手算值（误差 ≤ 1），右半等于同工程无 mask 叠化 |
| S2 | 单轨黑底叠化 + 仅右腿 mask：窗口内预览与导出一致，且**不等于**无 mask 叠化；右腿 mask = 0 区域等于「左腿与黑的线性光叠化」；invert 右腿 mask 结果互补 |
| S3 | 单轨黑底叠化 + 两腿不同 mask：预览与导出一致；逐像素等于「逐腿 mask 后按 §3.4 叠化」的手算值 |
| S4 | 窗口外一致性：左腿 mask 的单轨叠化工程，窗口外帧 2 与 28 的预览与导出都成功且逐字节一致；公开 `previewTimelineAt` 与导出同为成功 |
| S5 | 上层轨叠化：仅左腿 mask、仅右腿 mask、两腿不同 mask 三种情形都成功，预览与导出一致，mask 区域按覆盖率叠化后露出下层；两腿共用同一 mask 的输出与基线逐字节相同 |
| S6 | 多轨最底轨叠化 + `SetSequenceBackgroundRgba` 非黑背景，以及单轨 G15 非黑背景叠化：左腿 mask / 右腿 mask 预览与导出一致；mask = 0 区域按剩余覆盖率露出背景或下层 |
| S7 | 非叠化转场 fail-closed：wipe + 左腿 mask、wipe + 仅右腿 mask、wipe + 两腿 mask，窗口内预览与导出两侧同码 `UNSUPPORTED_EDIT_TECHNIQUE`；wipe + 左腿 mask 的窗口外帧导出不再因窗口内拒绝而失败的行为按实现如实记录（若仍失败，列为剩余缺口，不粉饰）；无 mask 的叠化与各转场输出与基线逐字节相同；G26 非转场 mask 用例输出不变 |
| S8 | 节目音频 PCM 在「叠化 + mask」与「叠化无 mask」工程间逐字节不变（`captureExportProgramPcm`，沿用 G26 S8 布局） |

RED 预期：实现前 S1 / S3 两侧 `UNSUPPORTED_EDIT_TECHNIQUE`；S2 输出等于无 mask 叠化；S4 导出 `UNSUPPORTED_EDIT_TECHNIQUE`；S5 两侧 `PROXY_RESOURCE_UNREFERENCED`；S6 左腿 mask 两侧 `UNSUPPORTED_EDIT_TECHNIQUE`；S7 wipe 仅右腿当前成功（应改为拒绝）。具体输出在编码 RED 阶段实测记录。

回归：`packages/studio_document/test/preview_export_consistency/` 与 `packages/studio_sdk/test/preview_export_consistency/` 全量复跑（含 G17–G28，以及基线含 G29 时的 G29）；`s1_image_clip_*`、`s5_letterbox_*`、`resource_admission_test.dart`、`resource_preservation_test.dart`；`dart analyze` 对 §4 修改与新增文件 0 issue。既有失败须在干净基线独立检出复现后才可记为既有问题。

---

## 6. 全局红线与静态门禁

- 零 C++、零 FFI、零 UI、不改 `schemas/project.schema.json`、不改 SQLite `user_version` 9、不改冻结测试、不改 `remainingAcceptance`、不改 `LICENSE.core`、不改 `docs/implementation/`、不改 `native/studio_media/`。
- 零触碰 `packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart`，与 PEC G29 `22602ef6` 零冲突。
- 零新增第三方依赖；不修改用户真实文档，隔离腿只作用于采样副本。
- `rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/s5_clip_mask.dart packages/studio_document/lib/s5_upper_dissolve_layer.dart` 须 0 命中。
- `git diff --stat <编码基线>..HEAD` 只允许出现 §4 列出的文件。
- 字幕零烧录；不打开 `syncLock`、官方 Limiter 门禁或声线克隆。
- 仅云端 Linux 本地 CPU 验证；不宣称预览与导出整体已一致，不宣称六端真机、付费接口、UI 或商店发行验收。
- 不推送、不合入 `main`、不 force-push；规划提交留在本地分支待四方互审。G30 编码须等本规划（含 §3.8 迁移）4/4 通过后，从届时最新主线另开编码分支；编码完成后再经四方审查，由啾啾核验合入 `feat/studio-foundation-20261125`。

---

## 7. 自审清单

- [x] 已区分已完成的 G11–G29 与剩余缺口，未把已合入项重新列为缺口；G26 §3.6 明确把「转场窗口内的 mask」留作未做。
- [x] 已核对引用签名：`clipMaskSpec`、`applyClipMaskToCoverageLayer`、`applyClipMaskToBlackComposite`、`decodeBt709` / `encodeBt709`、`isCrossDissolvePoint`、`projectJsonWithIsolatedTransitionLeg`、`composeDissolveCoverageLayer`、`_applyClipMaskIfAny`。
- [x] 探针 1：已读 `studio_media.cpp:644–670`，确认场景线性叠化、`x = mix/65536.f`、BT.709 编码 + `lround`、alpha = 255，左腿 opacity 固定 65536（`:1964`）。
- [x] 探针 2：已实测仅右腿 mask 在单轨叠化、单轨 wipe、最底轨叠化窗口内被静默忽略（输出与无 mask 相同）。
- [x] 探针 3：已实测左腿 mask 时窗口外帧预览成功、导出 `UNSUPPORTED_EDIT_TECHNIQUE`（含 `previewTimelineAt`、wipe、最底轨）。
- [x] 探针 4：已实测上层轨仅一腿 mask、两腿不同 mask 两侧 `PROXY_RESOURCE_UNREFERENCED`，并定位到 `projectJsonWithIsolatedTransitionLeg` 未清理失去引用的 mask blob。
- [x] 探针 5：已实测最底轨与非叠化转场现状，确定非叠化转场任一腿带 mask 两侧同码拒绝。
- [x] 已读 G26 SDK S6 `:657–679`，确认其为非冻结测试，并写出 §3.8 迁移条款请求四方明确确认。
- [x] 已比较方案 A / B / C，选用纯 Dart 方案 A，否决 native 方案 B。
- [x] 已列出文件清单、零改动红线、D1–D6 / S1–S8 矩阵、回归范围与诚实口径。
- [x] 未宣称整体一致、真机、付费接口或商店验收；本提交零产品代码、零测试代码、未推送、未合入。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `g30-clip-mask-dissolve-transition-plan-20261219.md` | 全文新增（R1） | G26 起转场窗口内左腿 mask 两侧拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`；仅右腿 mask 在转场窗口内被静默忽略；左腿 mask 时窗口外帧预览成功而导出失败；上层轨单腿或两腿不同 mask 的叠化两侧 `PROXY_RESOURCE_UNREFERENCED` | 基于 `3930aa65` 起草 G30：选用方案 A，叠化窗口内逐腿隔离采样、逐腿施加 G26 mask、纯 Dart 场景线性叠化（黑底口径新增 `composeClipMaskDissolveBlackComposite`，覆盖率口径复用 `composeDissolveCoverageLayer`）；两腿都检查 mask；修复隔离腿 mask blob 清理；非叠化转场任一腿带 mask 两侧同码拒绝；列出 §3.8 G26 S6 迁移确认条款、文件清单、D1–D6 / S1–S8 矩阵；送四方互审 | 继续清零预览与导出一致性的剩余缺口 |
| 2026-12-19 | `g30-clip-mask-dissolve-transition-plan-20261219.md` | §8（R2 编码交付记录） | R1 纯文档规划 `a8969f7f` 获四方 4/4 通过并全部显式确认 §3.8，尚未落地代码与测试 | 基于 `785279fd` 按严格先红后绿 TDD 落地 G30 方案 A（`s5_clip_mask.dart` 新增 `composeClipMaskDissolveBlackComposite`、`s5_upper_dissolve_layer.dart` `projectJsonWithIsolatedTransitionLeg` 清理隔离副本失去引用的 mask blob、`studio_sdk.dart` `_applyClipMaskIfAny` 支持叠化窗口内逐腿隔离采样+施加 mask+场景线性光/覆盖率叠化，并对非叠化转场任一腿带 mask 两侧同码拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`）。RED 实测：D1–D6 编译失败（缺 `composeClipMaskDissolveBlackComposite`），G30 SDK 9/9 失败（S1/S2b/S3/S8 抛 `UNSUPPORTED_EDIT_TECHNIQUE`，S2 输出等于无 mask `[180,75,0,255]`，S4 导出抛 `UNSUPPORTED_EDIT_TECHNIQUE`，S5 两侧 `PROXY_RESOURCE_UNREFERENCED`，S6 两侧 `UNSUPPORTED_EDIT_TECHNIQUE`，S7 wipe 仅右腿返回 `NO_ERROR`），迁移后的非冻结 G26 S6 失败（`UNSUPPORTED_EDIT_TECHNIQUE`）。GREEN 实测（仅限云端 Linux 本机 CPU）：D1–D6 6/6、`studio_document/test/preview_export_consistency/` 全绿、G30+G26+G27+G28+G29 SDK 44/44 全绿；`dart analyze` 对新增与改动文件 0 新增问题；纯 Dart 模块零 `dart:io`/`dart:ffi`/`package:flutter/` import。两项实证记录：(1) 右腿 `opacity != 1`（S2b，`0.5`）：黑底叠化在场景线性光内施加右腿 opacity 一次，未重复施加或遗漏，无 mask 参考 `[178,51,0,255]`、masked 未遮挡半边 `[180,52,0,255]`（maxDelta ≤ 2）；(2) wipe + 左腿 mask 的窗口外帧 2：预览成功但整片导出因触发窗口内拒绝仍返回 `UNSUPPORTED_EDIT_TECHNIQUE`（列为后续非叠化转场缺口，不粉饰）。另提请审阅确认：单轨黑底叠化中隔离腿先重编码 8-bit 再在 Dart 场景线性光混合，与 native 浮点缓冲叠化相比「未遮挡半边 vs 同工程无 mask 叠化」实测逐通道误差 `maxDelta <= 2`（S1 帧 13/15/17 分别为 2/1/2，S2 为 1，S2b 为 2，迁移后的 G26 S6 为 1），故将未遮挡半边对比口径由逐字节改为 `<= 2`；**预览==导出本身仍为严格逐字节相等**，遮挡半边手算逐通道误差 0。零触碰 `native/`、`s5_still_rgba_png_decoder.dart`、`studio_editor_ui`、`studio_peer_*`、schema v9 与冻结测试；不宣称整体一致、六端真机或商店验收。 | 4/4 通过后按 Superpowers TDD 编码并送四方审阅 |
