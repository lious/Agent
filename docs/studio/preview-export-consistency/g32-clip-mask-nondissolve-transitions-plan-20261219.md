# PEC G32 纯文档规划：非叠化转场（wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom）窗口内的片段 mask 在时间线预览与真实 encodeS1 导出中一致生效（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4，且 §3.8 既有非冻结测试迁移获四方明确确认后，再进入编码）。
> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**`8f251558`**（`merge(ui): P1-1 Batch 28 ...`）。规划工作区 `/workspace/studio-pec-g32-plan-20261219`，分支 `jiujiu/pec-g32-mask-nondissolve-transitions-plan-20261219`，`remote.origin.pushurl = DISABLED`。下文行号均以 `8f251558` 为准。
> **与之后主线的关系**：规划期间主线推进到 `0cdbedaf`（合入 XD10 Batch 27 `b0a51ed1`、PEC G31 `2b76e7e8`、UI Batch 29 `0cdbedaf`）。`git diff --stat 8f251558 0cdbedaf` 只涉及 `studio_editor_ui`、`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart`、G31 测试与三份规划文档，**未改动** `studio_sdk.dart`、`s1_native_cpu_frame_source.dart`、`s5_upper_*_layer.dart`、`s5_clip_mask.dart`，因此本文引用的行号在 `0cdbedaf` 上同样成立。编码分支从届时最新主线开出。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只处理「片段 `mask` 与 8 种非叠化转场」的组合，以及由此带来的「左腿或右腿带 mask 时，窗口外帧预览成功、整片导出失败」。G26 子集之外的 mask（非恒等 mask transform、mask 关键帧、同片段非恒等 crop / transform2d / colorBasic、mask 尺寸与源帧不同、非 8 位灰度非隔行 PNG）维持现状。单轨实时播放不经过 `_previewTimelineDocument`，不在范围。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 现状与代码证据

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 说明 |
| --- | --- | --- |
| G17 | 非最底可见轨叠化：隔离腿采样 + `composeDissolveCoverageLayer` | 已合入 |
| G18–G25 | 非最底可见轨 wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom：隔离腿采样 + 各自纯 Dart 覆盖率合成器 | 已合入 |
| G26 | 片段 `mask`（非转场片段） | 已合入 |
| G27 / G28 / G29 / G31 | 静帧自身 alpha 各子集；G28 静帧 alpha × mask | G31 已于 `2b76e7e8` 合入 |
| G30 | 叠化窗口内逐腿 mask：单轨 / 最底轨改走「逐腿隔离采样 → 逐腿施加 mask → 纯 Dart 叠化」；修复 `projectJsonWithIsolatedTransitionLeg` 遗留未引用 mask blob | 已合入（`9007f745` → `a035f73c`）。G30 §3.6 / §3.7 明确把非叠化转场窗口内 mask 留作后续缺口 |

### 1.2 缺口的代码位置（`8f251558`）

| 位置 | 现状 |
| --- | --- |
| `packages/studio_sdk/lib/studio_sdk.dart:1551–1617` `_applyClipMaskIfAny` | `:1567` `if (point.secondary != null)` 进入转场分支；`:1568–1569` 分别取 `leftSpec = clipMaskSpec(json, point.clipId)`、`rightSpec = clipMaskSpec(json, point.secondary!.clipId)`；`:1570` 两腿都无 mask 时返回原帧；`:1571–1574` `if (!isCrossDissolvePoint(point) || time == null) throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');` —— **非叠化转场窗口内任一腿带 mask 即拒绝**；`:1575–1583` 叠化走 `_composeMaskedDissolveLegs`。 |
| `packages/studio_sdk/lib/studio_sdk.dart:1629–1701` `_composeMaskedDissolveLegs` | G30 的逐腿隔离采样：`:1641–1653` 用 `projectJsonWithIsolatedTransitionLeg(json, leg:, time:)` 生成左右腿文档并以相同 `layerCoverage` 递归 `_previewTimelineDocument(..., trackLiveProject: false, ...)`；`:1654–1656` 尺寸不同抛 `DISSOLVE_SOURCE_MISMATCH`；`:1658–1666` 覆盖率口径 `composeDissolveCoverageLayer`；`:1667–1683` 黑底口径先在场景线性光施加右腿 opacity，再 `composeClipMaskDissolveBlackComposite`；`:1684–1691` 保留原帧 `pts` 等元数据。 |
| `packages/studio_sdk/lib/studio_sdk.dart:1948–1963` | 单轨路径：`previewAssetSource(..., secondary: point.secondary, wipe:, push:, ...)` 返回 native 已合成的转场帧 → `:1955` `_applyStillAlphaIfAny` → `:1962` `_applyClipMaskIfAny`。 |
| `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:396–473`（G17）与 `:480–558`（G18 wipe）、`:567–645`（G19 push）、`:653–731`（G20 slide）、`:740–818`（G21 dipToColor）、`:827–905`（G22 irisWipe）、`:915–993`（G23 clockWipe）、`:1001–1080`（G24 lumaWipe）、`:1088–1166`（G25 zoom） | 非最底可见轨的各类转场：用 `projectJsonWithIsolatedTransitionLeg` 隔离两腿，经 `coverageSampler = previewLayerDocumentAt` 采样（隔离腿是单片段、无转场，G26 mask 在腿上自动施加），再调用对应 `compose*CoverageLayer`，最后 `layers.add((rgba: ..., opacityQ16: point.opacityQ16))`。 |
| `packages/studio_sdk/lib/s1_native_cpu_frame_source.dart:1169–1214` | 多轨中最底可见轨不走隔离腿：整轨单轨副本经覆盖率采样进入 `_previewTimelineDocument(layerCoverage: true)`，在 `_applyClipMaskIfAny` 处遇到 mask。 |
| `packages/studio_document/lib/s5_upper_dissolve_layer.dart:55–63` `isCrossDissolvePoint` | `secondary != null` 且 8 个非叠化样本全为 `null`。 |
| `packages/studio_document/lib/s5_upper_dissolve_layer.dart:79–385` `projectJsonWithIsolatedTransitionLeg` | `:356–381` G30 增加的「删除失去引用的 `role: 'mask'` blob」逻辑；`:384` `ProjectDocument.fromJson(d)` 准入。 |
| `packages/studio_document/lib/luma_wipe.dart:6–7, 92–105` | lumaWipe 只准入 `maskMode = incomingLuma`；`assetLuma` / `assetAlpha` 拒绝（`MASK_MEDIA_UNSUPPORTED` / `UNSUPPORTED_EDIT_TECHNIQUE`），`:103` `maskAssetRef != null` 拒绝。**工程里不存在 luma 贴图 blob**，luma 权重由右腿（incoming）像素自身亮度计算。blob 角色只允许 `original / proxy / ptsMap / snapshot / mask`（`local_admission.dart:95`）。 |
| `native/studio_media/src/studio_media.cpp:712`（luma）、`:784`（push）、`:863`（slide）、`:929`（wipe）、`:993`（dip）、`:1075`（iris）、`:1140`（clock）、`:1208`（zoom） | 单轨黑底 native 转场实现。以 wipe 为例（`:929–968`）：`boundary == 0` / `== extent` 时直接 `render_opacity_frame(dst, a/b, opacity_a/b)`；否则两腿分别 `render_opacity_frame(..., &left/&right)` 得到线性光 float，逐像素硬边选择，BT.709 编码 + `lround`，`alpha = 255`。覆盖率出口（`:1956–1963`）对左腿固定 `opacity_a = 65536`。 |

### 1.3 只读代码探针（云端 Linux 本机，规划阶段，不改仓库代码）

探针做法：复制 G30 SDK 测试的辅助函数为临时文件 `packages/studio_sdk/test/preview_export_consistency/zz_g32probe_test.dart`，用与 `8f251558` 同一 native 源码版本（`70b66b03`）的 `libstudio_media.so` 运行。预览 = `S1ProgramCompositor` 合成帧，导出 = 真实 `exportVideo` 的 `preEncoderRgbaDiagnostic`。素材为 128×72 纯色片段（左腿红、右腿绿；多轨底层红→蓝、上层绿），mask 为左半 0 / 右半 255 的 8 位灰度 PNG（`bothDiff` 为左腿左半 0、右腿右半 0，两腿不同 blob），转场 `before = after = 1/6 s`，切点 0.5 s，窗口内帧 15，窗口外帧 2（左腿）/ 28（右腿）。探针结束后已删除临时文件，`git status` 干净。

**说明**：第一轮全量探针（8 种转场 × 单轨黑底 / G15 × 5 种 mask 组合 × 帧 15/2/28，以及多轨最底 / 上层轨）耗时较长，被中途终止于「上层轨 slide」处；错误码结果已全部落盘，但该轮像素打印因探针脚本转义错误输出为字面量，像素值无效。随后补跑一轮最小探针（上层轨 slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom 的 none / left / right / bothDiff，加单轨 wipe / lumaWipe / dipToColor 像素核对），像素值有效。

**探针 1：单轨（黑底与 G15 非黑背景 `[0,0,1,1]`）**

| 转场 | mask 组合 | 帧 15（窗口内）预览 / 导出 | 帧 2（窗口外）预览 / 导出 | 帧 28（窗口外）预览 / 导出 |
| --- | --- | --- | --- | --- |
| dissolve（对照） | none / left / right / both / bothDiff | 成功 / 成功，逐字节一致 | 成功 / 成功 | 成功 / 成功 |
| wipe、push、slide、dipToColor、irisWipe、clockWipe、lumaWipe、zoom | none | 成功 / 成功，逐字节一致 | 成功 / 成功 | 成功 / 成功 |
| 同上 8 种 | left / right / both / bothDiff | **`UNSUPPORTED_EDIT_TECHNIQUE` / `UNSUPPORTED_EDIT_TECHNIQUE`** | 成功 / **`UNSUPPORTED_EDIT_TECHNIQUE`** | 成功 / **`UNSUPPORTED_EDIT_TECHNIQUE`** |

黑底与 G15 背景结果完全相同。结论：G30 之后，非叠化转场窗口内任一腿带 mask 两侧同码拒绝；同时只要工程里存在这样的窗口，窗口外帧也出现「预览成功、导出失败」，因为导出逐帧渲染整条时间线。窗口外帧 2 的左腿 mask 本身生效（补跑探针：左半 `[0,0,0,255]`、右半 `[255,23,0,255]`）。

**探针 2：多轨最底可见轨（上层为缩放 0.5 的绿色 PiP）**

| 转场 | mask 组合 | 帧 15 预览 / 导出 | 帧 2 预览 / 导出 |
| --- | --- | --- | --- |
| dissolve（对照） | none / left / right / bothDiff | 成功 / 成功 | 成功 / 成功 |
| 8 种非叠化 | none | 成功 / 成功 | 成功 / 成功 |
| 8 种非叠化 | left / right / bothDiff | **`UNSUPPORTED_EDIT_TECHNIQUE` / `UNSUPPORTED_EDIT_TECHNIQUE`** | 成功 / **`UNSUPPORTED_EDIT_TECHNIQUE`** |

**探针 3：多轨上层可见轨（底层为红色）**

| 转场 | mask 组合 | 帧 15 预览 / 导出 | 像素（x=8 / x=64 / x=120） |
| --- | --- | --- | --- |
| dissolve、wipe、push | none / left / right / bothDiff | 成功 / 成功，逐字节一致 | 第一轮像素无效，未取得 |
| slide | none / left / right | 成功 / 成功 | `[0,107,0,255]` / `[0,14,255,255]` / `[0,14,255,255]`，三种相同（取样点恰在未被 mask 改变的区域） |
| slide | bothDiff | 成功 / 成功 | 中、右变为 `[255,23,0,255]`（底层红露出）→ mask 生效 |
| dipToColor | none / left / right / bothDiff | 成功 / 成功 | 全部 `[0,0,0,255]`：帧 15 为 p = 0.5，画面即 dip 颜色黑，此帧无法判断 mask |
| irisWipe | left | 成功 / 成功 | 左 `[255,23,0,255]`（无 mask 为 `[0,14,255,255]`）→ 左腿 mask 生效 |
| irisWipe | bothDiff | 成功 / 成功 | 右 `[255,23,0,255]` → 右腿 mask 生效 |
| clockWipe | left | 成功 / 成功 | 左 `[255,23,0,255]`（无 mask 为 `[0,14,255,255]`）→ 左腿 mask 生效 |
| lumaWipe | left | 成功 / 成功 | 左 `[255,23,0,255]` → 左腿 mask 生效 |
| lumaWipe | bothDiff | 成功 / 成功 | 中、右 `[255,23,0,255]` → 生效；**无 `PROXY_RESOURCE_UNREFERENCED`** |
| zoom | left / right / bothDiff | 成功 / 成功 | 左腿 mask 左 `[180,76,0,255]`、右腿 mask 左 `[180,18,180,255]`、bothDiff 右 `[180,76,0,255]`（无 mask 全为 `[0,74,180,255]`）→ 生效 |

结论：**上层轨的 8 种非叠化转场 + mask 在 `8f251558` 上已经成功且预览 == 导出**，因为 G18–G25 的上层轨路径本来就逐腿隔离采样，隔离腿经 G26 施加 mask，而 G30 §3.5 的 mask blob 清理对所有转场类型的隔离腿都生效（包括两腿不同 mask 的 lumaWipe，未出现 blob 冲突或未引用错误）。G30 §3.6 当时「上层轨非叠化转场隔离腿的仅右腿 mask 行为本刀不改」的保留，实测已被 G30 的 blob 清理顺带解决。因此 G32 对上层轨**只需补测试锁定现状，不需要改代码**。上层轨 wipe / push 的像素级 mask 生效未在本规划取得有效像素，由编码阶段 S6 补测。

### 1.4 相关既有签名（已逐一核对）

- `ClipMaskSpec? clipMaskSpec(Map<String, dynamic> project, String clipId)`（`s5_clip_mask.dart:48`）。
- `applyClipMaskToCoverageLayer(...)`（`s5_clip_mask.dart:200`）、`applyClipMaskToBlackComposite(...)`（`:229`）。
- `composeClipMaskDissolveBlackComposite(...)`（`s5_clip_mask.dart:259`，G30）。
- `projectJsonWithIsolatedTransitionLeg(...)`（`s5_upper_dissolve_layer.dart:79`）、`isCrossDissolvePoint`（`:55`）。
- 覆盖率合成器：`composeWipeCoverageLayer`（`s5_upper_wipe_layer.dart:44`）、`composePushCoverageLayer`（`s5_upper_push_layer.dart:52`）、`composeSlideCoverageLayer`（`s5_upper_slide_layer.dart:66`，参数名 `outgoing` / `incoming` / `incomingOpacityQ16`）、`composeDipToColorCoverageLayer`（`s5_upper_dip_to_color_layer.dart:29`）、`composeIrisWipeCoverageLayer`（`s5_upper_iris_wipe_layer.dart:32`）、`composeClockWipeCoverageLayer`（`s5_upper_clock_wipe_layer.dart:32`）、`composeLumaWipeCoverageLayer`（`s5_upper_luma_wipe_layer.dart:31`）、`composeZoomCoverageLayer`（`s5_upper_zoom_layer.dart:78`）。
- 进度换算：`wipeSampleProgressAsDouble`、`irisWipeSampleProgressAsDouble`、`clockWipeSampleProgressAsDouble`、`lumaWipeSampleProgressAsDouble`、`zoomSampleProgressAsDouble` 及 push / slide / dipToColor 对应函数（各 `s5_upper_*_layer.dart`，上层轨路径已在用）。
- `stillImageAlphaEligible` / `stillImageAlphaMaskEligible`（`s5_still_image_alpha.dart:24` / `:118`）：`inTransitionWindow` 为真即返回 `false`。

### 1.5 既有测试影响（关键）

| 测试 | 位置 | 现状断言 | G32 影响 |
| --- | --- | --- | --- |
| G30 SDK S7 | `packages/studio_sdk/test/preview_export_consistency/g30_clip_mask_dissolve_preview_export_20261219_test.dart:802` 用例名 `'S7: non-dissolve (wipe) + any leg mask fails closed identically; record outside-window export; no-mask baselines unchanged'`；`:806` `wipe: true`；`:812–815` 取帧 15 与帧 2 的预览 / 导出错误码；`:816–817` `expect(pc, 'UNSUPPORTED_EDIT_TECHNIQUE', reason: 'wipe+$mode preview')` / `expect(ec, 'UNSUPPORTED_EDIT_TECHNIQUE', reason: 'wipe+$mode export')`，循环 `mode ∈ {left, right, both}` | **会失败**：G32 后帧 15 两侧成功且一致 | 必须迁移，见 §3.8 |
| G26 SDK S6 转场用例 | `g26_clip_mask_preview_export_20261219_test.dart:657–725` | 已在 G30 迁移为「叠化 + 左腿 mask 两侧成功且一致」，不含非叠化转场 | 不受影响 |
| 其他引用 mask 的测试 | `rg` 检索所有含 mask 辅助函数且断言 `UNSUPPORTED_EDIT_TECHNIQUE` 的测试（G26 / G27 / G28 文档层与 SDK、G30） | 无其他「非叠化转场 + clip mask」断言 | 预期不受影响 |

**冻结判定**：`8f251558` 的 `docs/implementation/` 下检索 `g30_clip_mask` / `g26_clip_mask` 无命中；G30 SDK 测试是本线自有的**非冻结测试**，允许按 G30 §3.8 先例做有记录的迁移，并随本规划一并送四方确认。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A | 纯 Dart：在 `_applyClipMaskIfAny` 的转场分支中，把「非叠化且任一腿带 mask」从拒绝改为逐腿路径。逐腿隔离采样直接复用 G30 `_composeMaskedDissolveLegs` 的采样部分（提取为共用私有辅助）；**两腿一律以覆盖率口径（`layerCoverage: true`）采样**并施加 G26 覆盖率 mask；按 `point` 上的样本分派到 G18–G25 的 8 个 `compose*CoverageLayer`；若调用方本身是黑底口径（`layerCoverage == false`），再把得到的覆盖率层在场景线性光下合成到黑底并置 `alpha = 255`。上层轨不改 | 零 C++、零 FFI、零 schema、零 UI、零新依赖；预览与导出共用 `_previewTimelineDocument`，天然逐字节一致；8 种转场共用同一逐腿采样与同一黑底收尾，只有分派表不同，一刀即可统一；上层轨已正确，零改动；覆盖率口径与上层轨 G18–G25 完全同源 | 需要迁移 1 个非冻结既有用例（G30 S7）；黑底口径下隔离腿先重编码为 8 位再合成，与 native 浮点缓冲相比可能有 ≤ 2 的逐通道误差（同 G30 实证），需在编码 R2 实测记录；转场窗口内带 mask 时多两次腿采样 | **选用** |
| B | 修改 native：让 8 个 `render_*_frame` 在混合前读取两腿 mask | 可覆盖 native 路径 | 触及 C++ 与 FFI、需重建各平台 native 库，违反零 native 红线；上层轨已是纯 Dart，会出现两套实现 | 否决 |
| C | 只做其中一部分（例如先做 wipe / irisWipe / clockWipe 这类硬边选择型），其余推迟 | 单刀较小 | 8 种转场的逐腿采样与收尾完全相同，拆分只会重复送审与迁移；push / slide / zoom 的位移与重采样同样由既有覆盖率合成器处理，没有额外风险点需要单独验证设计 | 否决 |
| D | 在 native 已合成的转场帧上事后施加某一个 mask | 改动小 | 合成后无法区分两腿像素归属，位移 / 重采样类转场中 mask 应随所属腿移动，事后施加在数学上不等价 | 否决 |

---

## 3. 技术规格

### 3.1 准入子集（G32 v1）

- mask 沿用 G26 子集：`clipMaskSpec` 原样调用，不放宽、不新增规则；任一腿的 `clipMaskSpec` 抛错时原样向上抛（两侧同码）。
- 转场：`point.secondary != null` 的全部 9 种转场。叠化维持 G30；8 种非叠化按 §3.3 处理。
- 两腿都无 mask：完全走现有路径，输出与基线逐字节相同。

### 3.2 分支判定（`_applyClipMaskIfAny`）

1. `point.secondary == null`：维持 G26 现状。
2. 两腿都无 mask：返回原帧（现状）。
3. `isCrossDissolvePoint(point)`：走 G30 `_composeMaskedDissolveLegs`（现状，输出不变）。
4. 非叠化且任一腿有 mask：走 §3.3。`time == null` 时维持抛 `UNSUPPORTED_EDIT_TECHNIQUE`（现有调用点都传入 `time`，仅作防御）。

### 3.3 逐腿隔离采样与 8 种合成

1. 提取 G30 的腿采样为私有辅助 `_sampleIsolatedTransitionLeg(..., required bool layerCoverage)`，G30 叠化路径改为调用它，行为不变。
2. 非叠化路径：两腿都以 **`layerCoverage: true`** 递归 `_previewTimelineDocument(legDoc, time, trackLiveProject: false, assetDocument: assetDocument ?? document, allowSourceCanvasMismatch: ..., layerCoverage: true)`。这样无论调用方是黑底还是覆盖率口径，腿都输出「直通 RGB + 几何覆盖率」，G26 在腿上按 `applyClipMaskToCoverageLayer` 施加一次 mask。
3. 两腿尺寸必须相同，否则抛 `DISSOLVE_SOURCE_MISMATCH`（与 G18–G25 上层轨同码）。
4. 按样本分派（参数与上层轨 `s1_native_cpu_frame_source.dart:480–1166` 完全一致）：
   - `wipe` → `composeWipeCoverageLayer(progress: wipeSampleProgressAsDouble(wipe), direction: wipe.direction, rightOpacityQ16: right.opacityQ16)`
   - `push` → `composePushCoverageLayer(... direction: push.direction, rightOpacityQ16: ...)`
   - `slide` → `composeSlideCoverageLayer(outgoing: left, incoming: right, direction: slide.direction, incomingOpacityQ16: right.opacityQ16)`
   - `dipToColor` → `composeDipToColorCoverageLayer(... colorRgb: dip.colorRgb, rightOpacityQ16: ...)`
   - `irisWipe` → `composeIrisWipeCoverageLayer(... mode: iris.mode, rightOpacityQ16: ...)`
   - `clockWipe` → `composeClockWipeCoverageLayer(... direction: clock.direction, rightOpacityQ16: ...)`
   - `lumaWipe` → `composeLumaWipeCoverageLayer(... softness: luma.softness, invert: luma.invert, rightOpacityQ16: ...)`
   - `zoom` → `composeZoomCoverageLayer(... mode: zoom.mode, rightOpacityQ16: ...)`
   分派顺序与 `isCrossDissolvePoint` 的判定一致；理论上不会出现多个样本同时非空（准入互斥），若出现按上述固定顺序取第一个并在 R2 记录。
5. 收尾：
   - 调用方 `layerCoverage == true`（单轨 G15 非黑背景的覆盖率采样、多轨各轨覆盖率采样，含最底轨）：直接返回覆盖率层，后续由既有 G15 背景合成 / 多轨堆叠处理，不改堆叠代码。
   - 调用方 `layerCoverage == false`（单轨黑底）：新增纯 Dart `composeCoverageLayerOverBlack`（§3.4）把覆盖率层合成到黑底，输出 `alpha = 255`。
6. 返回帧保留原 native 帧的 `pts` / `startPts` / `timeBase` / `packetsRead`，只替换 `rgba`。

**opacity 口径**：覆盖率出口对左腿固定 65536，左腿 opacity 由上层 `layers.add(..., opacityQ16: point.opacityQ16)` 或 G15 背景合成施加；单轨黑底 native 路径（`:1794`）把左腿 opacity 传入转场函数。隔离腿固定 opacity 1.0。因此黑底口径下若左腿 opacity ≠ 1，需要确认是否在腿上或收尾时补施加一次。编码 RED 阶段必须用「左腿 opacity ≠ 1」「右腿 opacity ≠ 1」的 wipe + mask 用例，与同工程无 mask 输出对比实测；若有重复或遗漏，按「与同工程无 mask 转场的腿 opacity 语义一致」修正，并在 R2 如实记录。

**mask 与位移 / 重采样的关系**：mask 在腿的画布坐标帧上施加，之后 push / slide 的位移与 zoom 的重采样作用于已施加 mask 的腿，因此 mask 随所属腿一起移动 / 缩放，与「mask 属于片段画面」的语义一致，也与上层轨 G19 / G20 / G25 现状一致。lumaWipe 的权重由已施加 mask 的右腿像素计算：右腿被 mask 遮住的区域亮度变为 0，会改变该处权重；这是「先逐腿 mask、再转场」的自然结果，且与上层轨 lumaWipe + mask 现状一致，编码时用用例锁定并在 R2 记录。

### 3.4 新增纯 Dart 函数（`packages/studio_document/lib/s5_clip_mask.dart`）

```dart
/// PEC G32: composite a straight-encoded BT.709 RGB + 8-bit coverage layer
/// over opaque black in linear light: out = encodeBt709(decodeBt709(rgb) * C/255),
/// alpha 255. C == 255 keeps the byte unchanged; C == 0 yields black.
Uint8List composeCoverageLayerOverBlack({
  required Uint8List rgba,
  required int width,
  required int height,
})
```

- 校验：`width < 1 || height < 1` → `FRAME_SIZE_LIMIT`；`rgba.length != width*height*4` → `S5_TRACK_STACK_SIZE_MISMATCH`。
- 文件保持纯 Dart、Web 安全，只依赖已导入的 `s5_video_track_stack.dart`（`decodeBt709` / `encodeBt709`）。

### 3.5 多轨、上层轨与背景

- 上层轨：不改 `s1_native_cpu_frame_source.dart`。探针 3 表明 8 种非叠化转场 + 任一腿 / 两腿不同 mask 已成功且预览 == 导出；G32 新增测试锁定该现状。
- 多轨最底可见轨：整轨覆盖率采样进入 `_previewTimelineDocument(layerCoverage: true)`，由 §3.2 步骤 4 接管并返回覆盖率层，再按既有堆叠与 `SetSequenceBackgroundRgba` 背景合成。
- 单轨 G15 非黑背景：G15 分支以覆盖率采样渲染，同样以 `layerCoverage: true` 接管，mask 降低的覆盖率露出背景色。

### 3.6 lumaWipe 专项

- 准入的 lumaWipe 只有 `incomingLuma`，`maskAssetRef` 必须为 `null`，工程中没有 luma 贴图 blob；因此 `projectJsonWithIsolatedTransitionLeg` 的 blob 清理只需处理 `role: 'mask'`，不存在「luma 贴图 blob 与 clip mask blob」相互误删的问题。
- 隔离腿时 lumaWipe 转场效果随 `studio.fx/lumaWipe` 序列转场效果一起删除（`_sequenceTransitionEffectTypes`），luma 参数由 `point.lumaWipe` 携带，在合成阶段使用。
- 探针 3：上层轨 lumaWipe + 左腿 mask、两腿不同 mask 均成功，无 `PROXY_RESOURCE_UNREFERENCED`。

### 3.7 stillAlpha（G27 / G28 / G29 / G31）+ mask + 非叠化转场

- 非隔离路径上，`stillImageAlphaEligible` / `stillImageAlphaMaskEligible` 在 `inTransitionWindow` 时返回 `false`，所以无 mask 的静帧转场不施加静帧自身 alpha（现状，不变）。
- 隔离腿文档删除了转场，腿上采样时 `point.secondary == null`，因此**隔离腿上的静帧会按 G27 / G28 施加自身 alpha**。上层轨 G17–G25 路径与 G30 叠化逐腿路径都已经如此。
- 后果：G32 之后，单轨 / 最底轨「静帧 + mask + 非叠化转场」会自动带上静帧自身 alpha，而「静帧无 mask + 非叠化转场」仍不带，这是与 G30 叠化相同的既有不对称，不是 G32 新引入的错误，但需要如实记录。编码时用「透明 PNG 静帧 + mask + wipe」用例实测两侧是否一致，并在 R2 记录像素；静帧无 mask 的转场维持现状，列为剩余缺口。以上为代码分析结论，规划阶段未用静帧探针实测。

### 3.8 既有非冻结测试的迁移（需四方明确确认）

原则：不删除用例，不放宽「两侧一致」要求；只把 G32 已支持的「wipe + 任一腿 mask」从「两侧拒绝」改为「两侧成功且逐字节一致」。

1. **G30 SDK S7**（`g30_clip_mask_dissolve_preview_export_20261219_test.dart:802–818`，非冻结）：
   - `:816–817` 的 `expect(pc, 'UNSUPPORTED_EDIT_TECHNIQUE', ...)` 与 `expect(ec, 'UNSUPPORTED_EDIT_TECHNIQUE', ...)` 改为 `expect(pc, 'NO_ERROR')`、`expect(ec, 'NO_ERROR')`，并断言帧 15 预览与导出逐字节一致；
   - 增加像素断言：left 模式下，帧 15 中由左腿贡献且左腿 mask = 0 的像素应明显不同于同工程无 mask wipe；
   - 窗口外帧 2 目前只打印错误码（`:814–815`），迁移为断言预览与导出都成功且逐字节一致，覆盖探针 1 的「窗口外导出失败」；
   - 用例名与注释同步改为「G32 起 wipe 窗口内任一腿 mask 生效」。
   - S7 其余部分（无 mask 叠化 / wipe 基线、G26 非转场 mask）保持不变。
2. G32 SDK 测试新增 8 种转场 × 左 / 右 / 两腿不同 mask 的两侧一致断言，以及 G26 子集外 mask（如非恒等 mask transform）在转场窗口内仍两侧同码拒绝的断言，保证 fail-closed 仍有覆盖。
3. **请四方审阅者（字幕导出、音频、跨端、美术设计）明确确认**：同意把上述非冻结 G30 S7 用例迁移为断言 G32 预览 == 导出。未获明确确认前不进入编码。
4. 迁移前后断言差异在 G32 编码 R2 中逐条列出。不新增运行时开关维持旧断言。

### 3.9 仍未解决的缺口（如实记录）

静帧无 mask 时转场窗口内的静帧自身 alpha；非恒等 mask transform；mask 关键帧；同片段非恒等 crop / transform2d / colorBasic；mask 尺寸与源帧不同；非 8 位灰度非隔行 PNG mask；带节目 LUT 的 mask 片段；单轨实时播放。

### 3.10 错误码

沿用既有码，不新增：`UNSUPPORTED_EDIT_TECHNIQUE`、`REF_NOT_FOUND`、`RESOURCE_ROLE_MISMATCH`、`MASK_MEDIA_UNSUPPORTED`、`DISSOLVE_SOURCE_MISMATCH`、`FRAME_SIZE_LIMIT`、`S5_TRACK_STACK_SIZE_MISMATCH`、`HANDLE_UNAVAILABLE`、`PREVIEW_PROJECT_CHANGED`。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. **修改** `packages/studio_document/lib/s5_clip_mask.dart`：末尾新增 `composeCoverageLayerOverBlack`（§3.4）。
2. **修改** `packages/studio_sdk/lib/studio_sdk.dart`：`_applyClipMaskIfAny` 步骤 4 改为逐腿路径；提取 `_sampleIsolatedTransitionLeg`；新增非叠化逐腿合成私有方法与 8 路分派（§3.3）。
3. **新增** 文档层单元测试 `packages/studio_document/test/preview_export_consistency/g32_clip_mask_nondissolve_transitions_20261219_test.dart`（D1–D5）。
4. **新增** SDK 端到端测试 `packages/studio_sdk/test/preview_export_consistency/g32_clip_mask_nondissolve_transitions_preview_export_20261219_test.dart`（S1–S9）。
5. **迁移**（§3.8）G30 SDK S7。
6. **修改记录**：在本文档追加 R2 编码与验证记录。

**零改动红线**：`native/`、`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`、`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart`（G31）、`packages/studio_sdk/lib/s5_mask_png_decoder.dart`、`packages/studio_document/lib/s5_upper_*_layer.dart`（含 `projectJsonWithIsolatedTransitionLeg`）、`s5_video_track_stack.dart`、`local_admission.dart`、`packages/studio_editor_ui/`（与 XD10 Batch 27 / 28、UI Batch 29 / 30 零文件交集）、`studio_peer_*`、`schemas/project.schema.json`、SQLite `user_version = 9`、`LICENSE.core`、`docs/implementation/`、`remainingAcceptance`、全部冻结测试。

编码时用 `rg` 复核其他既有测试是否断言「非叠化转场 + mask」错误码；若有受影响断言，单独列出并送四方确认，不擅自改写。

---

## 5. TDD 测试矩阵

### 5.1 文档层单元测试 D1–D5（纯 Dart，不需要 native 库）

| 编号 | 断言 |
| --- | --- |
| D1 | `composeCoverageLayerOverBlack`：C = 255 逐字节不变；C = 0 输出黑且 alpha 255；中间 C 等于线性光手算值（误差 ≤ 1） |
| D2 | 参数校验：尺寸 < 1 → `FRAME_SIZE_LIMIT`；长度不符 → `S5_TRACK_STACK_SIZE_MISMATCH` |
| D3 | 逐腿覆盖率 mask + `composeWipeCoverageLayer` + 黑底收尾：左腿左半 mask = 0 时，该区域若选中左腿则为黑；选中右腿的区域等于右腿 |
| D4 | 逐腿覆盖率 mask + `composePushCoverageLayer`：mask 随所属腿位移（mask = 0 区域出现在位移后的坐标） |
| D5 | 逐腿覆盖率 mask + `composeLumaWipeCoverageLayer` / `composeZoomCoverageLayer` / `composeDipToColorCoverageLayer`：输出与「先 mask 再合成」手算一致；`isCrossDissolvePoint` 对 8 种非叠化样本均为 `false` |

RED 预期：D1–D2 因 `composeCoverageLayerOverBlack` 不存在而编译失败。

### 5.2 SDK 端到端 S1–S9（预览 = `S1ProgramCompositor` 合成帧，导出 = 真实 `exportVideo` 的 `preEncoderRgbaDiagnostic`，`--concurrency=1`）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底：8 种转场 × 左腿 mask，窗口内帧 13 / 15 / 17 预览与导出逐字节一致；未遮挡区域与同工程无 mask 转场的逐通道误差按 G30 口径记录（预期 ≤ 2） |
| S2 | 单轨黑底：8 种转场 × 仅右腿 mask，预览与导出一致，且输出不等于无 mask 转场；invert 互补 |
| S3 | 单轨黑底：8 种转场 × 两腿不同 mask；push / slide / zoom 验证 mask 随所属腿移动 / 缩放 |
| S4 | 窗口外一致性：8 种转场 + 左腿 mask 的工程，帧 2 / 28 预览与导出都成功且逐字节一致；公开 `previewTimelineAt` 同为成功 |
| S5 | 单轨 G15 非黑背景与多轨最底轨（上层 PiP）：8 种转场 × 左 / 右腿 mask 预览与导出一致，mask = 0 区域露出背景或下层 |
| S6 | 上层轨：8 种转场 × 左 / 右 / 两腿不同 mask 预览与导出一致（锁定探针 3 现状），输出与基线（G32 前）逐字节相同 |
| S7 | 腿 opacity ≠ 1：左腿 / 右腿 opacity 0.5 的 wipe、push + mask，与同工程无 mask 的未遮挡区域对比，记录 opacity 施加次数 |
| S8 | fail-closed 与不变性：转场窗口内 G26 子集外 mask 仍两侧同码拒绝；无 mask 的 9 种转场、G26 非转场 mask、G30 叠化 + mask 输出与基线逐字节相同；透明静帧 + mask + wipe 的 stillAlpha 行为如实记录（§3.7） |
| S9 | 节目音频 PCM 在「wipe + mask」与「wipe 无 mask」工程间逐字节不变（`captureExportProgramPcm`） |

RED 预期：实现前 S1–S3 两侧 `UNSUPPORTED_EDIT_TECHNIQUE`；S4 导出 `UNSUPPORTED_EDIT_TECHNIQUE`；S5 两侧 `UNSUPPORTED_EDIT_TECHNIQUE`；迁移后的 G30 S7 失败。S6 预期实现前即通过（现状锁定）。

回归：`packages/studio_document/test/preview_export_consistency/` 与 `packages/studio_sdk/test/preview_export_consistency/` 全量（含 G17–G31）；`s1_image_clip_*`、`s5_letterbox_*`、`resource_admission_test.dart`、`resource_preservation_test.dart`；`dart analyze` 对 §4 修改与新增文件 0 issue。既有失败须在干净基线独立检出复现后才可记为既有问题。

---

## 6. 全局红线与静态门禁

- 零 C++、零 FFI、零 UI、不改 schema v9、不改冻结测试、不改 `remainingAcceptance`、不改 `LICENSE.core`、不改 `docs/implementation/`、不改 `native/studio_media/`。
- 零触碰 `s5_still_rgba_png_decoder.dart`、`s1_native_cpu_frame_source.dart`、`studio_editor_ui/`，与 PEC G31、XD10 Batch 27 / 28、UI Batch 29 / 30 零文件冲突。
- 零新增第三方依赖；隔离腿只作用于采样副本，不修改用户真实文档。
- `rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/s5_clip_mask.dart` 须 0 命中。
- `git diff --stat <编码基线>..HEAD` 只允许出现 §4 列出的文件。
- 字幕零烧录；不打开 `syncLock`、官方 Limiter 门禁或声线克隆。
- 仅云端 Linux 本地 CPU 验证；不宣称预览与导出整体已一致，不宣称六端真机、付费接口、UI 或商店发行验收。
- 不推送、不合入 `main`、不 force-push；规划提交留在本地分支待四方互审。G32 编码须等本规划（含 §3.8 迁移）4/4 通过后，从届时最新主线另开编码分支；编码完成后再经四方审查，由啾啾核验合入 `feat/studio-foundation-20261125`。

---

## 7. 自审清单

- [x] 已区分已完成的 G17–G31 与剩余缺口；G30 §3.7 明确把非叠化转场窗口内 mask 留作未做。
- [x] 已核对引用签名与行号（`8f251558`，并确认 `0cdbedaf` 未改这些文件）。
- [x] 探针 1 / 2：已实测单轨黑底、G15、多轨最底轨上 8 种非叠化转场 × 各 mask 组合窗口内两侧拒绝，窗口外预览成功而导出失败。
- [x] 探针 3：已实测上层轨非叠化转场 + mask 已成功且预览 == 导出，含两腿不同 mask 的 lumaWipe，无 blob 冲突。
- [x] 已确认 lumaWipe 只准入 `incomingLuma`、无 luma 贴图 blob。
- [x] 已分析 stillAlpha 在隔离腿上的行为，并列为 R2 实测项。
- [x] 已定位唯一需迁移的非冻结用例 G30 S7 `:802–818`，写出 §3.8 请四方明确确认。
- [x] 已比较方案 A–D，选用 A。
- [x] 第一轮探针像素打印无效、且上层轨后半段被中止，已如实说明并以最小补跑探针补齐；未把无效像素当作证据。
- [x] 未宣称整体一致、真机、付费接口或商店验收；本提交零产品代码、零测试代码、未推送、未合入。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `g32-clip-mask-nondissolve-transitions-plan-20261219.md` | 全文新增（R1） | G30 起非叠化转场窗口内任一腿带 mask，在单轨与多轨最底轨两侧拒绝 `UNSUPPORTED_EDIT_TECHNIQUE`，且窗口外帧预览成功、导出失败；上层轨已由 G18–G25 隔离腿 + G30 blob 清理支持 | 基于 `8f251558` 起草 G32：选用方案 A，非叠化窗口内逐腿隔离采样（覆盖率口径）、逐腿施加 G26 mask、按样本分派到 G18–G25 覆盖率合成器，黑底口径新增 `composeCoverageLayerOverBlack` 收尾；上层轨零改动、补测试锁定；列出 §3.8 G30 S7 迁移确认条款、lumaWipe 与 stillAlpha 专项、文件清单、D1–D5 / S1–S9 矩阵；送四方互审 | 继续清零预览与导出一致性的剩余缺口 |
| 2026-12-19 | `g32-clip-mask-nondissolve-transitions-plan-20261219.md` | §9 新增（R2） | R1 纯文档规划（4/4 审阅通过并确认 §3.8） | 完成先红后绿 TDD 编码与验证：新增 `composeCoverageLayerOverBlack` 与 `_composeMaskedNonDissolveLegs`（8 路分派），迁移 G30 S7，实测 D1–D5 / S1–S9 / G18–G26 / G29–G31 全绿，补充 `opacity != 1` 与 `stillAlpha` 实测结论 | PEC G32 编码交付送四方复测 |

---

## 9. R2 编码实证记录（2026-12-19 Asia/Shanghai）

> **编码基线**：`8f7732ff`（`feat/studio-foundation-20261125`）；隔离工作区 `/workspace/studio-pec-g32-code-20261219`，分支 `jiujiu/pec-g32-mask-nondissolve-transitions-code-20261219`，`remote.origin.pushurl = DISABLED`，未推送、未合入。
> **诚实口径**：仅限云端 Linux 本机 CPU 验证（`libstudio_media.so`）；预览与导出整体仍然不一致；不宣称六端真机、UI 接线、付费接口或商店发行验收；零 C++ / FFI / UI / schema v9 / 冻结测试改动。

### 9.1 严格先红后绿 TDD 实证

1. **RED（未改动任何产品代码前先写测试并实跑）**：
   - `cd packages/studio_document && dart test test/preview_export_consistency/g32_clip_mask_nondissolve_transitions_20261219_test.dart`
     - 失败原因：`Error: Method not found: 'composeCoverageLayerOverBlack'`（符合 §5.1 RED 预期）。
   - `cd packages/studio_sdk && dart test --concurrency=1 --name "S7:" test/preview_export_consistency/g30_clip_mask_dissolve_preview_export_20261219_test.dart`
     - 失败原因：`G30 S7 wipe+left f15 preview=UNSUPPORTED_EDIT_TECHNIQUE export=UNSUPPORTED_EDIT_TECHNIQUE; outside f2 preview=NO_ERROR export=UNSUPPORTED_EDIT_TECHNIQUE`，断言 `Expected: 'NO_ERROR', Actual: 'UNSUPPORTED_EDIT_TECHNIQUE'`（符合 §3.8 迁移 RED 预期）。
   - `cd packages/studio_sdk && dart test --concurrency=1 test/preview_export_consistency/g32_clip_mask_nondissolve_transitions_preview_export_20261219_test.dart`
     - S1–S5、S7–S9 均因 `UNSUPPORTED_EDIT_TECHNIQUE` 失败；S6 上层轨单独复跑 `--name "S6:"` **1/1 通过**（锁定探针 3 现状，且实证上层轨 `wipe` / `push` mask 生效：`f15 x8=[255, 23, 0, 255] x120=[255, 23, 0, 255]` 露出底层红）。

2. **GREEN（按方案 A 实现 `composeCoverageLayerOverBlack` 与 `_composeMaskedNonDissolveLegs` 后实跑）**：
   - `packages/studio_document` 剪辑 mask 单元回归（`g26_clip_mask_20261219_test.dart` + `g30_clip_mask_dissolve_20261219_test.dart` + `g32_clip_mask_nondissolve_transitions_20261219_test.dart`）：**19/19 全绿**（其中 G32 D1–D5 **5/5**）。
   - `packages/studio_sdk` 端到端回归（`g26_clip_mask_preview_export_20261219_test.dart` + `g29_palette_16bit_png_decoder_20261219_test.dart` + `g30_clip_mask_dissolve_preview_export_20261219_test.dart` + `g31_png_trns_colorkey_decoder_20261219_test.dart` + `g32_clip_mask_nondissolve_transitions_preview_export_20261219_test.dart`，`--concurrency=1`）：**43/43 全绿**（其中 G32 S1–S9 **9/9**，迁移后 G30 S1–S8 **全绿**）。
   - `packages/studio_sdk` 上层轨转场回归（G18–G25，`--concurrency=1`）：G18–G22 **42/42**、G23 **8/8**、G24 **8/8**、G25 **8/8**，共 **66/66 全绿**。
   - **S1 未遮挡区域与无 mask 转场逐通道最大误差**（帧 13，内部采样点 `(112, 20)`）：`wipe=0`、`push=2`、`slide=0`、`dipToColor=1`、`irisWipe=0`、`clockWipe=2`、`lumaWipe=0`、`zoom=2`（全部 `<= 2`）。
   - **S9 节目音频 PCM**：`wipe + mask` 与 `wipe 无 mask` 均为 `768000` 字节且逐字节一致。

### 9.2 两项专项实测结论

1. **腿 `opacity != 1` 口径（§3.3 / S7 实测）**：
   - 核对 `studio_media.cpp:1794` 与 `:1956`：单轨黑底 native 路径（`layerCoverage == false`）对左腿施加 `point.opacityQ16`、对右腿施加 `rightPoint.opacityQ16`；覆盖率路径（`layerCoverage == true`）左腿固定 `65536`（由外层堆叠 / G15 施加 `point.opacityQ16`）。
   - 隔离腿强制 opacity 1.0，因此在 `_composeMaskedNonDissolveLegs` 中：仅当 `!layerCoverage && point.opacityQ16 != 65536` 时，在分派给 `compose*CoverageLayer` 前对 `left.rgba` 的覆盖率通道乘一次 `oL`；右腿仍由各 `compose*CoverageLayer` 的 `rightOpacityQ16` 施加一次。
   - **S7 实测**（左/右腿 `opacity = 0.5`，与同工程无 mask native 转场未遮挡像素对比）：
     - `wipe left-opacity=0.5 (x=96)`：masked `[180, 12, 0, 255]` vs nativeNoMask `[178, 10, 0, 255]`，`delta = 2`；
     - `wipe right-opacity=0.5 (x=16)`：masked `[0, 72, 0, 255]` vs nativeNoMask `[0, 71, 0, 255]`，`delta = 1`；
     - `push left-opacity=0.5 (x=16)`：masked `[180, 12, 0, 255]` vs nativeNoMask `[178, 10, 0, 255]`，`delta = 2`；
     - `push right-opacity=0.5 (x=96)`：masked `[0, 72, 0, 255]` vs nativeNoMask `[0, 71, 0, 255]`，`delta = 1`。
   - 结论：**左右腿 `opacity` 均只施加一次，无重复衰减、无遗漏**，与 native 语义一致（误差 `<= 2`）。

2. **`stillAlpha` 在非叠化转场隔离腿上的实测结论（§3.7 / S8 实测）**：
   - 实测发现：当前工程中 `kind: 'image'` 静帧素材强制要求 `streams: []` 且 `source.streamId == null`（`timeline_graph.dart:119–124`），而 8 种非叠化转场共用的 `lumaHandlesAvailable`（`luma_wipe.dart:145–148`）要求在 `asset['streams']` 中匹配唯一 `streamId` 句柄，否则拒绝 `HANDLE_UNAVAILABLE`。
   - **S8 实测**：透明 RGBA PNG 静帧作为 `wipe` 左腿时，无 mask 与带 mask 两侧均同码 fail-closed：`noMask(preview=HANDLE_UNAVAILABLE, export=HANDLE_UNAVAILABLE)`、`withMask(preview=HANDLE_UNAVAILABLE, export=HANDLE_UNAVAILABLE)`。
   - 结论：**§3.7 预期的 `stillAlpha` 不对称在当前 8 种非叠化转场中不可达**（静帧进入非叠化转场本身尚未准入，保持 fail-closed，仍列为后续缺口）。

### 9.3 §3.8 非冻结测试迁移差异（已获四方确认）

| 文件与位置 | 改前（G30） | 改后（G32） |
| --- | --- | --- |
| `packages/studio_sdk/test/preview_export_consistency/g30_clip_mask_dissolve_preview_export_20261219_test.dart:802–818`（S7） | 断言 `wipe` + `left/right/both` mask 在帧 15 两侧返回 `UNSUPPORTED_EDIT_TECHNIQUE`；窗口外帧 2 仅打印错误码 | 断言 `wipe` + `left/right/both` mask 在帧 15 与窗口外帧 2 两侧均返回 `NO_ERROR` 且预览 == 导出逐字节一致；新增 `mode == 'left'` 帧 13 `x=48` 像素断言确认 mask 生效且不同于无 mask `wipe`；其余无 mask 基线与 G26 非转场 mask 不变 |

### 9.4 静态分析与红线门禁

- `dart analyze`：
  - `packages/studio_document`（`lib/s5_clip_mask.dart`、`g32_clip_mask_nondissolve_transitions_20261219_test.dart`）：**`No issues found!`**；
  - `packages/studio_sdk`（`g32_clip_mask_nondissolve_transitions_preview_export_20261219_test.dart`、`g30_clip_mask_dissolve_preview_export_20261219_test.dart`）：**`No issues found!`**；`lib/studio_sdk.dart` 新增/改动行 **0 issues**（仅余未改动行 731/1258/3733/4193/4241/4420 的 6 条既有 warning/info）。
- Web 安全静态门禁：`rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/s5_clip_mask.dart` 仅命中第 10 行注释（`/// Pure Dart, Web-safe: no dart:io / dart:ffi / package:flutter.`），**0 条 import/代码命中**。
- 变更文件严格限定在 §4 所列 6 个文件，零触碰 `native/`、`packages/studio_editor_ui/`、`schemas/project.schema.json`、SQLite `user_version=9`、`docs/implementation/`、冻结测试、`remainingAcceptance` 与 `LICENSE.core`。
