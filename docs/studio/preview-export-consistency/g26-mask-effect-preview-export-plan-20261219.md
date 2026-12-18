# PEC G26 纯文档规划：片段 `mask` 效果（灰度 PNG 覆盖率，恒等 transform）在预览与真实 encodeS1 导出中一致生效（2026-12-19 Asia/Shanghai）

> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`origin/feat/studio-foundation-20261125` = **`a0bcb7cb`**（已合入 PEC G25 上层 zoom）。规划工作区 `/workspace/studio-pec-g26-plan-20261219`，分支 `jiujiu/pec-g26-mask-plan-20261219`，`remote.origin.pushurl = DISABLED`。下文行号均以 `a0bcb7cb` 为准。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只让片段自有的 `type: 'mask'` 效果在一个明确限定的子集内生效：静态、恒等 mask transform、同一片段的 crop / transform2d / colorBasic 为恒等或缺省、该片段不处于转场窗口内、mask 媒体为 8 位灰度非隔行 PNG。子集之外继续 fail-closed 拒绝。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收。零 C++、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 现状与代码证据（`a0bcb7cb`）

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 说明 |
| --- | --- | --- |
| G11 | 单轨 zoom | 已合入 |
| G12 | 多视频轨线性光 source-over、transform/crop 几何覆盖率 | 已合入 |
| G13 / G14 | crop / colorBasic 关键帧逐帧采样与可逆编辑 | 已合入 |
| G15 / G16 | 不透明非黑画布背景 RGBA 与其编辑 | 已合入 |
| G17–G25 | 非最底可见轨 dissolve / wipe / push / slide / dipToColor / irisWipe / clockWipe / lumaWipe / zoom | 已合入；上层转场类型不再有已知缺口 |

### 1.2 G25 §1.5 记录的剩余缺口

- `mask` 效果仍为 `UNSUPPORTED_EDIT_TECHNIQUE`（本刀）；
- 静帧素材自身 alpha 在转 YUV420P 时丢失（需 native 改动，不在本刀）；
- 视频轨无 `blendMode`（`s5_video_track_stack.dart:9`：「video tracks have no blendMode」）；
- 倒放 / 定格受 schema v9 `TimeMap` 限制（`local_admission.dart:257–265`：`reverse / freeze stay FEATURE_NOT_IMPLEMENTED as timeMap kinds`）；
- YUV420P 4:2:0 色度下采样既有差值。

### 1.3 `mask` 当前被拒的位置

| 位置 | 行为 |
| --- | --- |
| `packages/studio_document/lib/effect_registry.dart:192–215` `admittedClipEffects` | 片段 `effectIds` 中类型不在 `visualEffectOrder`（`:511` = `['crop', 'transform2d', 'colorBasic', 'opacity']`）即抛 `UNSUPPORTED_EDIT_TECHNIQUE`（`:205–214`）。`mask` 因此被拒。 |
| `effect_registry.dart:8–9, 165–170, 278, 463, 676, 695` | `clipOpacityQ16`、关键帧计划、`clipTransform2d`、`clipRasterEffects` 都经 `admittedClipEffects`，所以预览与导出两侧都会在这里拒绝带 mask 的片段。 |
| `packages/studio_document/lib/timeline_graph.dart:64` | `TimelineVideoGraph` 构造先调 `requireLocalEditingWritable`。 |
| `packages/studio_document/lib/local_admission.dart:50–71` | 未被任何片段 `effectIds` 引用、且不是已准入序列转场 / 文件 LUT 的效果 → `UNSUPPORTED_EDIT_TECHNIQUE`。挂在片段上的 mask 属于「已引用」，不在此处被拒；未被引用的 mask 效果在此处被拒（保持不变）。 |
| `local_admission.dart:94–104` | blob `role` 只允许 `original / proxy / ptsMap / snapshot`；`role: 'mask'` 抛 `BLOB_METADATA_INVALID`。 |
| `local_admission.dart:176–179` | 非 `original` 且不在 `usedDerived`（仅代理与 ptsMap，`:163–175`）的 blob 抛 `PROXY_RESOURCE_UNREFERENCED`。即使放行 `role: 'mask'`，也必须同时把被 mask 效果引用的 blob 计入。 |
| `packages/studio_sdk/lib/studio_sdk.dart:3445, 3451` | 导出调 `requireLocalEditingWritable` 与 `admitS2ProgramEffectsFromProjectJson`。`s2_program_effects.dart:103–122` 只收集已知视觉类型，`mask` 不在其中，所以 S2 不会额外拒绝，但也不会消费它。 |
| `studio_sdk.dart:1527` 起 `_previewTimelineDocument` | 预览（`previewTimelineAt` `:1178`、`previewTimelineDocumentAt` `:1484`、`previewTimelineLayerDocumentAt` `:1508`）与导出的 `S1NativeCpuFrameSource` 都经 `TimelineVideoGraph` 采样，**两侧共用同一采样路径**。 |

### 1.4 schema 与规格中的 mask 定义

- `schemas/project.schema.json:1640–1670`：`type: 'mask'`，参数封闭为 `blobHash`（Hash）、`transform`（6 个数值，范围 ±1e12）、`invert`（bool，默认 false）。blob `role` 枚举含 `'mask'`（`:789–801`）；`packagePath` 前缀允许 `assets|originals|fonts|proxies|renders|thumbnails|snapshots|extensions`（`:787`），没有 `masks/` 前缀。
- `project_semantics.dart:478–480`：mask 效果的 `blobHash` 必须存在于 `blobs`。`resource_closure.dart:90–93`：mask 边要求 blob role 为 `'mask'`，否则 `RESOURCE_ROLE_MISMATCH`。`definition_fingerprint.dart:287` 把 mask blob 计入指纹。
- `docs/studio/spec/s4.md:18` / `FULL-SPEC.md:311`：「mask 为灰度线性 coverage，尺寸/变换固定绑定原图坐标……先 crop/mask 再 transform，alpha 和 RGB 同乘 coverage，避免黑边。」
- `docs/studio/spec/s5a.md:28`：阶段顺序 mask/crop → transform → color → opacity；同 owner 同 type 最多一个。
- 规格**没有**写明 `transform[6]` 的排列顺序与坐标单位，也没有写明 mask 尺寸与原图不同时如何映射。因此本刀只准入恒等 `[1, 0, 0, 1, 0, 0]` 且 mask 尺寸等于解码后源帧尺寸，非恒等 transform 继续拒绝（不臆造约定）。

### 1.5 blob 读取与解码能力

- `packages/studio_sdk/lib/studio_sdk.dart:143–147` `resolveBlob(hash)` → `BlobStore.resolve`（`packages/studio_store/lib/blob_store.dart:392`，校验 sha256，缺失 `MISSING_MEDIA`，不匹配 `BLOB_HASH_MISMATCH`）。字幕字体已用同一入口按内容 hash 读 CAS（`caption_shaper_coverage.dart:246–261`），可作为先例。
- `studio_document`、`studio_sdk`、`studio_image_editor` 的 pubspec 均无图像解码依赖；仓库 `packages/*/lib` 中没有 PNG 解码器。`studio_sdk` 本身使用 `dart:io`，可用 `dart:io` 的 `ZLibCodec` 解 PNG IDAT。
- `studio_document` 保持纯 Dart Web-safe（G17–G25 新增文件零 `dart:io` / `dart:ffi` / `package:flutter/`）。

### 1.6 native 解码灰度 PNG 的实测（规划阶段探针，只读，不改代码）

用 `/workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so` 调 `previewAsync` 解码 ffmpeg 生成的 8 位灰度 PNG，与 `ffmpeg -pix_fmt gray` 原始字节比较：

| 文件 | 结果 |
| --- | --- |
| `half.png`（0/255 硬边） | 最大差 0 |
| `mid.png`（全 128） | 最大差 0 |
| `grad.png`（128×72 水平渐变） | 最大差 **1**，4536 个像素不同 |
| `small.png`（64×36 垂直渐变） | 最大差 **1**，2112 个像素不同 |

原因：native 预览路径把解码帧先规范为 YUV420P 再转回 RGBA（`studio_media.cpp:490` 要求 `AV_PIX_FMT_YUV420P`）。所以 native 解码**不是**逐字节精确的灰度 coverage，只能作为不选方案的依据。

### 1.7 单轨与多轨的采样出口

- 单轨、黑底：`s1_native_cpu_frame_source.dart` 单轨分支使用 `previewDocumentAt`（已把 opacity 合成到黑底，alpha 恒 255）。
- 单轨、非黑不透明背景（G15）：改用 `previewLayerDocumentAt` 取直线 RGB + 几何覆盖率，再 `_stackOverBackground` 叠到背景上（`s1_native_cpu_frame_source.dart:196–256`）。
- 多轨：`_composeStackedVideoTracks` 对每条轨做单轨副本（`projectJsonWithSingleVideoTrack`，片段自有效果随片段保留，`s5_video_track_stack.dart:295–321`），用覆盖率采样后叠放。
- 因此 mask 必须同时作用于「黑底合成帧」和「覆盖率帧」，且两种出口都由 `_previewTimelineDocument` 产生（`studio_sdk.dart:1626` 把 `layerCoverage` 传给 `previewAssetSource`），在这一处统一施加即可让预览与导出一致。

### 1.8 既有测试影响

- `packages/studio_document/test` 与 `packages/studio_sdk/test` 中没有断言片段 `mask` 被拒的用例；`'mask'` 只出现在 `packages/studio_sdk/test/resource_fixture.dart:26, 80`（imageDocuments 图层 mask，`resource_admission_test.dart:164` 与 `resource_preservation_test.dart` 使用）。该夹具含非空 `imageDocuments`，在 `local_admission.dart:10–24` 先抛 `FEATURE_NOT_IMPLEMENTED`，不受本刀影响。
- `BLOB_METADATA_INVALID` 在测试中只出现于 `packages/studio_contracts/test/commercial_distinct_exc_refuse_linux_test.dart:126`（仅构造异常对象）。
- `effect_availability_display_test.dart:38–44` 与 `raster_effect_test.dart:73–74` 断言 `visualEffectOrder` 恰为 4 项，所以**不得**把 `mask` 加进 `visualEffectOrder`。
- `i008_unsupported_edit_technique_test.dart:130` 用未知类型 `lumaWipe` 断言 `admittedClipEffects` 拒绝，保持不变。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A | 改 native：在 `render_opacity_frame` 中读取 mask 并在 crop/transform 之前乘 coverage | 可一次覆盖 transform / crop / 转场 | 触及 C++，违反零 native 红线；回归面大 | 否决 |
| B | `studio_sdk` 用现有 native `previewAsync` 解码 mask PNG，取亮度作 coverage | 不写解码器 | §1.6 实测渐变有最大 1 的偏差，coverage 不精确；仍需把 mask 文件交给 native | 否决 |
| C | `studio_sdk` 经 `resolveBlob` 读 mask 字节，用 `dart:io` `ZLibCodec` 写最小 PNG 解码器（8 位灰度、非隔行、颜色类型 0），得到逐字节精确灰度；`studio_document` 新增纯 Dart 准入与 coverage 乘法；在 `_previewTimelineDocument` 采样结果上施加 | 零 native、零 schema、零新依赖；coverage 精确；预览与导出共用 `_previewTimelineDocument`，天然一致 | 首刀只覆盖恒等 transform、恒等 crop/transform2d/colorBasic、非转场片段；PNG 子集有限 | **选用** |

---

## 3. 技术规格

### 3.1 准入（`studio_document`，纯 Dart）

新增 `packages/studio_document/lib/s5_clip_mask.dart`：

- `ClipMaskSpec? clipMaskSpec(Map<String, dynamic> project, String clipId)`：
  1. 在片段 `effectIds` 中找 `type == 'mask'` 的效果；没有则返回 null。多于一个 → `UNSUPPORTED_EDIT_TECHNIQUE`（同 owner 同 type 最多一个，s5a）。
  2. `enabled == false` → 返回 null（与 opacity / transform2d 禁用即旁路一致）。
  3. 校验：`pluginVersion == '1.0.0'`、`owner.kind == 'clip'` 且 `owner.id == clipId`、`extensions` 为空、`keyframes` 为空（关键帧 mask 不在本刀）、参数键恰为 `{blobHash, transform, invert}`、`invert` 为 bool。任一不符 → `UNSUPPORTED_EDIT_TECHNIQUE`。
  4. `transform` 必须逐项等于 `[1, 0, 0, 1, 0, 0]`，否则 `UNSUPPORTED_EDIT_TECHNIQUE`（§1.4：约定未写明）。
  5. `blobHash` 必须在 `blobs` 中且 `role == 'mask'`，否则 `REF_NOT_FOUND` / `RESOURCE_ROLE_MISMATCH`。
  6. 同一片段若有启用的 crop 且非恒等、transform2d 且非恒等（含关键帧）、colorBasic 且非恒等（含关键帧）→ `UNSUPPORTED_EDIT_TECHNIQUE`（mask 必须在 transform 与 color 之前生效，而这两步在 native 内完成，输出帧已不在原图坐标）。opacity（含关键帧）允许，因为它在 mask 之后且是逐像素线性乘。
- `admittedClipEffects`（`effect_registry.dart:192`）：在类型检查前，把通过上述校验的 `mask` 从遍历中跳过（类似 `:204` 对 `studio.fx/speedCurve` 的跳过），不加入返回列表，不改 `visualEffectOrder`。未通过校验的 mask 仍按原逻辑抛 `UNSUPPORTED_EDIT_TECHNIQUE`。
- `local_admission.dart:94–104`：`role == 'mask'` 的 blob 仅当被至少一个通过 §3.1 校验的片段 mask 效果引用时放行；其余 role 规则不变。
- `local_admission.dart:163–179`：`usedDerived` 加入被上述 mask 效果引用的 blob hash。
- 未被任何片段引用的 mask 效果仍由 `:57–71` 拒绝，保持不变。

### 3.2 blob 角色与格式

- 角色：`role: 'mask'`（schema 与 `resource_closure.dart:90–93` 要求）。`role: 'original'` 的 blob 被 mask 引用 → `RESOURCE_ROLE_MISMATCH`。
- 格式：PNG 签名正确；IHDR 位深 8、颜色类型 0（灰度）、压缩 0、滤波 0、隔行 0；允许 `gAMA` 等辅助块但忽略（coverage 直接取样本值 / 255，不做 gamma 变换，「灰度线性 coverage」）；出现 `tRNS` → `MASK_MEDIA_UNSUPPORTED`（引入透明语义，规格未定义）；其他颜色类型、16 位、隔行、非 PNG → `MASK_MEDIA_UNSUPPORTED`。CRC 错误、IDAT 解压失败、行滤波字节非法 → `MASK_MEDIA_UNSUPPORTED`。
- 尺寸：解码后 mask 宽高必须等于采样帧宽高（恒等 transform 下即原图坐标一一对应），否则 `UNSUPPORTED_EDIT_TECHNIQUE`。

### 3.3 坐标与 transform

- 恒等 transform：mask 像素 `(x, y)` 对应源帧像素 `(x, y)`。
- 采样帧是源尺寸；画布适配（`fitProgramRgbaIntoOutput`）发生在 `S1NativeCpuFrameSource` 之后，所以在 `_previewTimelineDocument` 返回前施加 mask 即在原图坐标施加。

### 3.4 coverage 数学

设 mask 样本 `g ∈ [0, 255]`，`m = g / 255`；`invert == true` 时 `m = 1 - m`。

- **覆盖率帧**（`layerCoverage == true`，直线 RGB + 几何覆盖率 C）：
  - `C' = round(C · m)`；
  - RGB 不变（直线色），`C' == 0` 时 RGB 清零，避免残留色在后续叠放中泄漏。
- **黑底合成帧**（`layerCoverage == false`，已合成到黑底、alpha 255）：
  - 对每个颜色通道 `v' = encodeBt709(decodeBt709(v) · m)`（线性光乘 coverage，复用 `s5_video_track_stack.dart:350–359` 的 `decodeBt709` / `encodeBt709`）；
  - alpha 保持 255。在黑底上「线性光乘 m」与「以覆盖率 m 叠到黑底」等价。
- opacity：黑底帧中 opacity 已由 native 乘入，覆盖率帧中 opacity 在叠放时乘入；两者都在 mask 之后，顺序符合 s5a。
- `m == 1` 的像素逐字节不变；`m == 0` 时覆盖率帧 `C' = 0`，黑底帧 RGB = 0。

### 3.5 施加位置与转场

- `studio_sdk.dart` `_previewTimelineDocument`：在 `previewAssetSource` 返回后、`PREVIEW_PROJECT_CHANGED` 检查前，若 `point.clipId` 有 §3.1 的 mask：
  - `point.secondary != null`（任何转场窗口，含两侧片段）→ `UNSUPPORTED_EDIT_TECHNIQUE`（两侧腿的 mask 需在混合前分别施加，本刀不做）；
  - 否则按 `layerCoverage` 选择 §3.4 的两种口径施加。
- 多轨：每条轨的单轨副本保留片段 mask 效果；覆盖率采样经 `previewTimelineLayerDocumentAt` → `_previewTimelineDocument(layerCoverage: true)`，自动施加。上层转场的隔离腿采样同样经过此函数，遇到 mask 按上条拒绝。
- 单轨非黑背景：G15 分支用覆盖率采样，自动施加；黑底分支用黑底帧，按黑底口径施加。
- 公开 `previewTimelineAt` 的单轨路径也经 `_previewTimelineDocument`，因此同样施加；其 LUT 在之后施加，顺序不在本刀改变（带 LUT 的 mask 片段不作为本刀验收项，如实记录）。
- 间隙帧（gap）无片段，不施加。

### 3.6 仍拒绝的项（fail-closed）

非恒等 mask transform；mask 关键帧；同片段非恒等 crop / transform2d / colorBasic（含其关键帧）；转场窗口内的 mask；mask 尺寸与源帧不同；非 8 位灰度非隔行 PNG、带 `tRNS` 的 PNG；imageDocuments 图层 `maskRef`；未被引用的 mask 效果；视频轨 `blendMode`；静帧自身 alpha；倒放 / 定格。

### 3.7 错误码

沿用既有码，不新增：`UNSUPPORTED_EDIT_TECHNIQUE`、`MASK_MEDIA_UNSUPPORTED`（既有，见 `luma_wipe_test.dart:261–277`）、`REF_NOT_FOUND`、`RESOURCE_ROLE_MISMATCH`、`MISSING_MEDIA`、`BLOB_HASH_MISMATCH`、`BLOB_METADATA_INVALID`。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 新增 `packages/studio_document/lib/s5_clip_mask.dart`：`ClipMaskSpec`、`clipMaskSpec`、`applyClipMaskToCoverageLayer`、`applyClipMaskToBlackComposite`。零 `dart:io` / `dart:ffi` / `package:flutter/`。
2. `packages/studio_document/lib/studio_document.dart`：新增 `export 's5_clip_mask.dart';`。
3. `packages/studio_document/lib/effect_registry.dart`：`admittedClipEffects` 跳过通过校验的 mask。
4. `packages/studio_document/lib/local_admission.dart`：放行被准入 mask 引用的 `role: 'mask'` blob，并计入 `usedDerived`。
5. 新增 `packages/studio_sdk/lib/s5_mask_png_decoder.dart`：最小 PNG 解码（签名、IHDR、IDAT 合并、`ZLibCodec` 解压、五种行滤波还原），输出宽、高与灰度字节。
6. `packages/studio_sdk/lib/studio_sdk.dart`：`_previewTimelineDocument` 施加 mask；通过 `resolveBlob` 读取并缓存按 hash 解码的 mask。
7. 新增文档层测试 `packages/studio_document/test/preview_export_consistency/g26_clip_mask_20261219_test.dart`。
8. 新增 SDK 测试 `packages/studio_sdk/test/preview_export_consistency/g26_clip_mask_preview_export_20261219_test.dart`。

既有测试：§1.8 未发现需要改写的断言；编码时用 `rg -n "UNSUPPORTED_EDIT_TECHNIQUE|'mask'|BLOB_METADATA_INVALID|PROXY_RESOURCE_UNREFERENCED" packages/studio_document/test packages/studio_sdk/test` 复核，若有受影响断言，单独列出后再改。

不改 `native/`、`packages/studio_editor_ui/`、`schemas/project.schema.json`、音频、字幕、跨端。

---

## 5. TDD 测试矩阵

### 5.1 文档层 `g26_clip_mask_20261219_test.dart`

| 编号 | 断言 |
| --- | --- |
| D1 | 无 mask → `clipMaskSpec` 返回 null；`enabled == false` 的 mask → null |
| D2 | 合法恒等 mask → 返回 `blobHash` 与 `invert`；非恒等 transform、非空 keyframes、非空 extensions、错误 pluginVersion、参数多键 → `UNSUPPORTED_EDIT_TECHNIQUE` |
| D3 | 同片段非恒等 crop / transform2d / colorBasic → `UNSUPPORTED_EDIT_TECHNIQUE`；opacity 0.5 允许 |
| D4 | blob 不存在 → `REF_NOT_FOUND`；blob role 非 mask → `RESOURCE_ROLE_MISMATCH` |
| D5 | `requireLocalEditingWritable` 与 `admittedClipEffects` 对带合法 mask 的工程不再抛；`visualEffectOrder` 仍为 4 项 |
| D6 | 覆盖率帧：`m = 1` 逐字节不变；`m = 0` → C = 0 且 RGB 清零；`m = 0.5` 时 C 按四舍五入；`invert` 取补 |
| D7 | 黑底帧：`m = 1` 不变；`m = 0` → RGB 0；中间值等于线性光乘 m 后编码的手算值（误差 ≤ 1）；alpha 恒 255 |
| D8 | 尺寸不符、缓冲长度不符 fail-closed；未被引用的 mask 效果仍 `UNSUPPORTED_EDIT_TECHNIQUE` |

### 5.2 SDK 端到端 `g26_clip_mask_preview_export_20261219_test.dart`（预览 = 监视器合成帧，导出 = 真实 `exportVideo` 的 `preEncoderRgbaDiagnostic`，`--concurrency=1`）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底，左半 0 / 右半 255 的灰度 mask：预览与导出逐字节一致；左半为黑，右半等于无 mask 帧 |
| S2 | 单轨 + G15 非黑背景，渐变 mask：预览与导出逐字节一致；mask 为 0 处等于背景色，mask 为 255 处等于无 mask 帧；渐变中间值与 §3.4 手算一致 |
| S3 | `invert: true` 与 S1 互补；opacity 0.5 + mask：预览与导出一致 |
| S4 | PNG 解码精确：SDK 解码渐变 PNG 与原始灰度字节逐字节相同（对照 §1.6 native 偏差） |
| S5 | 多轨：上层 PiP 片段带 mask，预览与导出一致，mask 为 0 处露出下层；底层片段带 mask 同样一致 |
| S6 | 拒绝项两侧同码：非恒等 transform、转场窗口内 mask、非灰度 PNG、尺寸不符、mask 为 `role: 'original'` |
| S7 | 无 mask 工程零回退：G15 / G17–G25 代表用例结果不变 |
| S8 | 节目音频 PCM 在有 / 无 mask 时不变（`captureExportProgramPcm`） |

RED 预期：实现前文档层因缺少新符号编译失败；SDK 层带 mask 的工程两侧抛 `UNSUPPORTED_EDIT_TECHNIQUE` 或 `BLOB_METADATA_INVALID`（编码 RED 阶段实测记录具体码）。

回归：文档层与 SDK 层 `preview_export_consistency` 全量复跑；`raster_effect_test.dart`、`i008_unsupported_edit_technique_test.dart`、`effects/effect_availability_display_test.dart`、`resource_admission_test.dart`、`resource_preservation_test.dart`、`s5_video_track_stack_test.dart`。`rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/s5_clip_mask.dart` 0 命中；`dart analyze` 无问题。

---

## 6. 全局红线

- 零 C++、零 UI、不改 schema v9 与 `schemas/project.schema.json`、不改 SQLite `user_version` 9、不改冻结测试、不改 `remainingAcceptance`、不改 `LICENSE.core`、不改 `docs/implementation/`。
- 零新增第三方依赖；`studio_document` 新增文件保持 Web-safe。
- 字幕零烧录。
- 不宣称预览与导出整体已一致，不宣称六端真机、UI 或商店验收。
- 不推送、不合入 `main`、不 force-push；规划提交留在本地分支待四家互审。G26 编码须等本规划 4/4 通过后另开编码分支。

---

## 7. 自审清单

- [x] 已区分已完成的 G11–G25 与剩余缺口，未把上层转场重新列为缺口。
- [x] 已定位 mask 拒绝点（`effect_registry.dart:205–214`）与 blob 角色阻断点（`local_admission.dart:94–104`、`:176–179`）。
- [x] 已确认 schema 允许 `mask` 效果与 `role: 'mask'`，无需改 schema。
- [x] 已实测 native 解码灰度 PNG 有最大 1 的偏差，故选纯 Dart 精确解码。
- [x] 已确认预览与导出共用 `_previewTimelineDocument` 采样路径。
- [x] 未把 transform[6] 非恒等情形臆造为某种约定，明确继续拒绝。
- [x] 现状拒绝码尚未在 SDK 运行时实测，留到编码 RED 阶段记录。
- [x] 本提交零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `g26-mask-effect-preview-export-plan-20261219.md` | 全文新增（R1） | G25 已合入 `a0bcb7cb`；片段 `mask` 两侧拒 `UNSUPPORTED_EDIT_TECHNIQUE`，`role: 'mask'` blob 拒 `BLOB_METADATA_INVALID` | 基于 `a0bcb7cb` 起草 G26：选用方案 C，`studio_sdk` 用 `dart:io` zlib 精确解码 8 位灰度非隔行 PNG，`studio_document` 纯 Dart 准入与 coverage 乘法，在 `_previewTimelineDocument` 对黑底帧与覆盖率帧分别施加；范围限恒等 transform、恒等 crop/transform2d/colorBasic、非转场片段；列出仍拒绝项、文件清单、D1–D8 / S1–S8 矩阵；送四家互审 | 继续清零预览与导出一致性的剩余缺口 |

- **R2（2026-12-19，编码与 TDD 复测落地，基线 `7d396c34`）**：
  - **RED 基线实测**：含 `role: 'mask'` blob 的工程在编码前于 `local_admission.dart:103` 被拒为 `BLOB_METADATA_INVALID`（预览 S1/S3/S5 与导出 S8 一致）；文档测试 D1–D8 与 SDK 测试 S1–S8 先红后绿。
  - **实现与两处超规划清单的最小改动（请四方重点审阅）**：
    1. `packages/studio_document/lib/clip_gain.dart`（+3 行）：`admittedAudioClipEffects` 参照 G3 `studio.fx/speedCurve` 跳过片段 `mask` 视觉效果节点，避免 S8 含音频片段导出被拒为 `UNSUPPORTED_EDIT_TECHNIQUE`；S8 已验证有/无 `mask` 时节目音频 PCM 完全一致。
    2. `packages/studio_document/lib/s5_video_track_stack.dart`（+28 行）：`projectJsonWithSingleVideoTrack` 单轨采样副本参照 G3 移除仅属于已删除视频轨的 `role: 'mask'` blob，避免多轨 S5 采样时误报 `PROXY_RESOURCE_UNREFERENCED`。
  - **云端 Linux CPU 本地实测结果**（仅云端 Linux CPU 本地验证，预览与导出整体仍不一致，不宣称六端真机验收）：
    - 纯 Dart 红线扫描：`packages/studio_document/lib/s5_clip_mask.dart` 零 `dart:io` / `dart:ffi` / `package:flutter/` 导入；
    - `dart analyze`：所有新增与改动文件无新增问题（`studio_sdk.dart` 与 `local_admission.dart` 仅有与基线 `7d396c34` 相同的既有提示，新增 0 项）；
    - `flutter test --no-pub`（仓库根）：`g26_clip_mask_20261219_test.dart` + `effect_availability_display_test.dart` + `raster_effect_test.dart` + `luma_wipe_test.dart` **22/22 通过**；`packages/studio_document/test/preview_export_consistency/` **431/431 通过**；`i008_unsupported_edit_technique_test.dart` + `s5_video_track_stack_test.dart` **15/15 通过**；`packages/studio_document/test/audio/` **20/20 通过**；
    - `dart test`（`packages/studio_sdk`）：`g26_clip_mask_preview_export_20261219_test.dart` **8/8 通过**（S2 渐变实测与手算最大差 0，S6 预览与导出拒绝码逐项一致）；`g25_upper_track_zoom_preview_export_20261219_test.dart` **8/8 通过**；`resource_preservation_test.dart` **5/5 通过**；`resource_admission_test.dart` 6/7 通过（含 `opaque/font/mask/image stays readonly` 通过；唯一失败的 `REAL AAC source qualification` 经在主线 `7d396c34` 复测确认为既有 `EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH`）。
