# PEC G28 纯文档规划：带 alpha 的静帧（8 位非隔行 RGBA / 灰度+alpha PNG）叠加 G26 片段 `mask` 时，在时间线预览与真实 encodeS1 导出中一致保留「静帧自身 alpha × mask 覆盖率」（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4 后再进入编码）。
> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`origin/feat/studio-foundation-20261125` = **`7e46c5b9`**（已合入 PEC G27 静帧 RGBA/GA PNG alpha，`35357cc0`，4/4）。规划工作区 `/workspace/studio-pec-g28-plan-20261219`，分支 `jiujiu/pec-g28-plan-20261219`，`remote.origin.pushurl = DISABLED`。下文行号均以 `7e46c5b9` 为准。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只让「G27 子集内的透明静帧 + G26 准入的片段 mask」这一组合在时间线静帧预览与导出中一致生效：覆盖率 = 静帧自身 alpha × mask 覆盖率。子集之外维持现状（带 mask 的透明静帧仍丢失自身 alpha，与基线逐字节相同，不新增拒绝）。单轨实时播放不在范围。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 现状与代码证据（`7e46c5b9`）

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 说明 |
| --- | --- | --- |
| G11 | 单轨 zoom | 已合入 |
| G12 | 多视频轨线性光 source-over、transform/crop 几何覆盖率 | 已合入 |
| G13 / G14 | crop / colorBasic 关键帧逐帧采样与可逆编辑 | 已合入 |
| G15 / G16 | 不透明非黑画布背景 RGBA 与其编辑 | 已合入 |
| G17–G25 | 非最底可见轨各类转场 | 已合入 |
| G26 | 片段 `mask` 效果（8 位灰度非隔行 PNG 覆盖率，恒等 mask transform，同片段 crop / transform2d / colorBasic 恒等或缺省） | 已合入 |
| G27 | 静帧自身 alpha（8 位非隔行 RGBA / 灰度+alpha PNG，偶尺寸，无 transform2d / crop / colorBasic / 转场 / mask） | 已合入 `7e46c5b9` |

### 1.2 G27 §3.7 / §9.3 记录的剩余缺口

- 子集外静帧 alpha（WebP、16 位、隔行、调色板 + `tRNS`、奇数尺寸）；
- **带 transform2d / crop / colorBasic / 转场 / mask 的透明静帧**（本刀只处理其中「mask」这一项，且限定在 G26 准入的 mask 子集内）；
- 单轨实时播放不经过共享采样路径；
- 视频轨 `blendMode`；倒放 / 定格受 schema v9 `TimeMap` 限制；YUV420P 4:2:0 色度下采样既有差值。

### 1.3 缺口的代码位置：透明静帧 + mask 时静帧 alpha 被丢弃

| 位置 | 现状行为 |
| --- | --- |
| `packages/studio_document/lib/s5_still_image_alpha.dart:33–37` `stillImageAlphaEligible` | `:37` `if (clipMaskSpec(project, clipId) != null) return false;`——片段带 G26 准入 mask 时，G27 直接判定不合格。 |
| `packages/studio_sdk/lib/studio_sdk.dart:1392–1452` `_applyStillAlphaIfAny` | `:1402` 调 `stillImageAlphaEligible`，不合格即 `:1410` 原样返回 native 帧。native 帧的 alpha 已在 `ensure_yuv420p_bt709_limited`（G27 §1.3）丢失为 255。 |
| `packages/studio_sdk/lib/studio_sdk.dart:1757–1763` → `:1764–1770` | `_previewTimelineDocument` 先调 `_applyStillAlphaIfAny`（返回 native 帧），再调 `_applyClipMaskIfAny`。 |
| `packages/studio_sdk/lib/studio_sdk.dart:1456` 起 `_applyClipMaskIfAny` | `:1463` 取 `clipMaskSpec`；对丢失了静帧 alpha 的 native 帧施加 mask：覆盖率帧 `C' = round(255 · m)`，黑底帧线性光乘 `m`。 |

**结果**：透明 PNG 静帧一旦挂上 G26 mask，输出 = 「不透明化的静帧 × mask」，静帧自身透明区被当作不透明颜色显示。预览与导出两侧都走 `_previewTimelineDocument`，所以两侧**彼此一致但都错**（与基线一致地丢失 alpha）。用户把带透明背景的 PNG 贴纸再加一个遮罩时，透明背景会变成实色。

**另一处可观察的不一致**：G27 §3.5 已说明，G27 子集内被替换的帧 RGB 取 PNG 原始样本，而 native 帧 RGB 是 YUV420P BT.709 limited 往返值（纯色差 1，彩色图案最大 162）。因此同一张透明 PNG，**不带 mask 时**显示 Dart 解码 RGB，**带 mask 时**显示 native 往返 RGB——只加一个全白（全通过）mask 也会改变 RGB。本刀让两者走同一份 Dart 解码结果，消除这一差异。

### 1.4 候选缺口比较（为何选本项）

| 候选 | `7e46c5b9` 现状 | 纯 Dart 路径是否清晰 | 结论 |
| --- | --- | --- | --- |
| **透明静帧 + G26 mask** | 见 §1.3，静帧 alpha 丢失 | 清晰：两份输入都已是 Dart 精确解码（G27 `decodeStillAlphaPng`、G26 `decodeMaskGrayPng`），且都在原图坐标、同一尺寸；只需把两个覆盖率相乘 | **选用** |
| G26 mask + 同片段非恒等 crop / colorBasic | `s5_clip_mask.dart:99–115` 拒绝（`:108` 关键帧非空拒绝，`:114` 非恒等参数拒绝）→ `UNSUPPORTED_EDIT_TECHNIQUE` | 较清晰但需论证：transform 恒等时 crop / colorBasic 在 native `render_opacity_frame`（`studio_media.cpp:537–569`）内完成，输出仍是源尺寸、源坐标；crop 是逐像素覆盖率，colorBasic 在直线线性色上、乘覆盖率之前施加，因此事后在输出帧上乘 mask 覆盖率与「mask/crop → color」规格顺序一致。但会改变 G26 D3（`g26_clip_mask_20261219_test.dart:170`）已锁定的拒绝断言 | 留作 G29 候选 |
| G26 mask + 非恒等 transform2d | 同上拒绝 | 不清晰：transform 把源坐标重采样到输出坐标，mask 绑定原图坐标，需在源坐标先乘 mask 再重采样，或逆映射 mask；纯 Dart 需复刻 native 双线性预乘线性插值，规格也未写明 mask `transform[6]` 约定 | 不选 |
| G27 调色板 + `tRNS` PNG | 回退，alpha 丢失 | 需扩展解码器（颜色类型 3、位深 1/2/4/8、PLTE + tRNS） | 留作后续候选 |

### 1.5 共享采样路径（与 G27 相同）

- `_previewTimelineDocument` 是公开静帧预览 `previewTimelineAt`、`previewTimelineDocumentAt`、`previewTimelineLayerDocumentAt`（`layerCoverage: true`）以及多轨堆叠 `_composeS1StackedProgramFrame` 的共同采样点；导出 `encodeS1` 经同一 `S1NativeCpuFrameSource` 采样。
- 口径：单轨黑底 `layerCoverage = false`（native 已把 opacity 线性光合成到黑底，alpha 255）；单轨 G15 非黑背景与多轨堆叠 `layerCoverage = true`（alpha 为几何覆盖率，opacity 在叠放时乘一次）。
- 画布适配 `fitProgramRgbaIntoOutput` 在采样之后，逐像素最近邻并复制 alpha，所以在源尺寸帧上合成即可。
- 单轨实时播放直接调 `previewAssetSource`，不经过 `_previewTimelineDocument`，不在本刀范围（与 G27 §3.6 相同）。

### 1.6 既有测试影响

- `packages/studio_document/test/preview_export_consistency/g27_still_image_alpha_20261219_test.dart:111` D2「… G26 mask -> not eligible」在 `:154–157` 断言带 mask 的图片片段 `stillImageAlphaEligible` 为 `false`；`:262–266` D8 同样断言为 `false`。
- 本刀**不修改** `stillImageAlphaEligible` 的语义（带 mask 仍返回 `false`），新增独立判定函数，因此 G27 D2 / D8 保持原样通过，零改既有测试。
- G26 测试不涉及透明静帧的自身 alpha（G26 夹具为视频或颜色类型 2 的 PNG），不受影响。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A | `studio_document` 新增纯 Dart 判定 `stillImageAlphaMaskEligible` 与两个合成函数（静帧 alpha × mask）；`studio_sdk` 在 `_applyStillAlphaIfAny` 中，对「G27 头部子集内、带 G26 准入 mask」的透明静帧用 Dart 解码结果替换 native 帧，并在同一步乘入 mask；`_applyClipMaskIfAny` 对已被本步处理的帧不再重复施加 | 零 C++、零 FFI、零 schema、零新依赖；复用 G26 / G27 已有解码器与缓存；预览与导出共用 `_previewTimelineDocument`，天然逐字节一致；不改 `stillImageAlphaEligible` 与 `clipMaskSpec`，G26 / G27 行为逐字节不变 | 子集有限：仍要求 G26 mask 准入条件与 G27 头部子集 | **选用** |
| B | 修改 native C++：预览与覆盖率出口保留静帧 alpha，并在 native 内读取 mask | 可一次覆盖更多格式与 transform | 触及 C++ 与 FFI 输出契约，回归面大，需重建各平台 native 库；违反零 C++ 红线 | 否决 |

---

## 3. 技术规格

### 3.1 准入子集（v1）

同时满足以下条件才走 G28 路径：

1. 采样点 `point.assetId` 对应资产 `kind == 'image'`；
2. 资产 `originalBlobHash` 指向的字节属于 G27 头部子集：PNG，IHDR 位深 8、非隔行、颜色类型 6（RGBA）或 4（灰度+alpha）、压缩 0、滤波 0、无 `acTL`，宽高均在 1–8192；
3. 宽、高均为偶数，且解码尺寸与 native 返回帧宽高完全相同；
4. 解码后至少一个像素 alpha < 255（全不透明的 RGBA / GA PNG 不替换，保持 G26 现状）；
5. `point.transform2d == null && point.rasterEffects == null`（采样时刻 transform2d / crop / colorBasic 为恒等或缺省），`point.secondary == null`（不在任何转场窗口）；
6. `clipMaskSpec(json, point.clipId) != null`（片段带 G26 准入的 mask：恒等 mask transform、静态、同片段 crop / transform2d / colorBasic 恒等或缺省）；mask 解码尺寸等于帧尺寸（G26 `_checkBuffers` 已校验，不符 `UNSUPPORTED_EDIT_TECHNIQUE`）。

opacity（含关键帧，体现在 `point.opacityQ16`）允许；`invert` 允许。

### 3.2 子集外：维持现状（不新增拒绝）

| 情形 | 处理 |
| --- | --- |
| 透明静帧，无 mask | G27 路径，逐字节不变 |
| 带 mask 的视频片段、或不透明静帧 | G26 路径，逐字节不变 |
| 带 mask 的子集外静帧（WebP、16 位、隔行、调色板 + `tRNS`、奇数尺寸、颜色类型 0 / 2） | 保留 native 帧后走 G26 mask，逐字节等于基线（静帧 alpha 仍丢失，已知未解决） |
| 带 mask 且采样时刻有 transform2d / crop / colorBasic 的静帧 | 由 G26 `clipMaskSpec`（`s5_clip_mask.dart:99–115`）拒绝，两侧同抛 `UNSUPPORTED_EDIT_TECHNIQUE`，不变 |
| 转场窗口内的 mask | G26 `_applyClipMaskIfAny` 拒绝，不变 |

**fail-closed**：头部属于 G27 子集但 CRC 错误、IDAT 解压失败、解压长度不符、行滤波字节非法时，两侧同抛 `UNSUPPORTED_EDIT_TECHNIQUE`。G27 R2 已实测：CRC 损坏两侧同抛 `UNSUPPORTED_EDIT_TECHNIQUE`；IDAT 损坏时 native 采样先报错，两侧一致返回 `FFMPEG_ERROR:Generic error in an external library`。带 mask 时 native 采样同样先于本钩子执行，预期沿用同一口径；编码 RED / GREEN 阶段实测记录。mask PNG 损坏沿用 G26 的 `MASK_MEDIA_UNSUPPORTED`。

### 3.3 合成数学

设 Dart 解码得到直线样本 `R, G, B, A`（GA 时 `R = G = B = 灰度`）；mask 样本 `g`，`m = g / 255`，`invert == true` 时 `m = 1 − m`；`o = opacityQ16 / 65536`。

- **覆盖率帧**（`layerCoverage == true`）：
  - `C' = round(A · m)`；
  - RGB = 直线 `R, G, B`；`C' == 0` 时 RGB 清零；
  - opacity 不在此处乘入，叠放时按 `(C' / 255) · opacity` 乘一次。
- **黑底合成帧**（`layerCoverage == false`）：
  - `a_eff = (A / 255) · m · o`；
  - 每通道 `v' = encodeBt709(decodeBt709(v) · a_eff)`；alpha 输出 255；`a_eff == 0` 时 RGB = 0。
- 边界：`m == 1` 且不 invert 时，结果与 G27 对同一静帧的输出**逐字节相同**（全通过 mask 不改变画面）；`A == 255` 时，结果与 G26 对该帧施加同一 mask 的输出一致（黑底帧的 RGB 基准不同：G28 用 PNG 原始样本，G26 用 native 往返样本，仅在全不透明静帧不替换时才走 G26，故不产生冲突）。
- 顺序：静帧自身 alpha 与 mask 都是原图坐标上的覆盖率，相乘可交换；opacity 在两者之后，符合 s5a「mask/crop → transform → color → opacity」。

### 3.4 施加位置

- `studio_sdk.dart` `_applyStillAlphaIfAny`（`:1392`）：在现有 G27 判定之前或之后增加 G28 分支——当 `stillImageAlphaEligible` 仅因 `:37` 的 mask 条件不合格、其余 G27 文档条件满足，且 `clipMaskSpec != null` 时，按 §3.1 解码静帧；属于子集且有透明像素时，取 `clipMaskSpec` 的 mask（复用 `_clipMaskCache`），按 `layerCoverage` 选择 §3.3 口径合成并返回替换帧，同时记录该帧已被 G28 处理。
- `_applyClipMaskIfAny`（`:1456`）：若输入帧已被 G28 处理，直接返回，避免二次乘 mask。实现上可用 SDK 实例内的标记（例如记录最近一次 G28 输出的帧对象标识），或把两步合并为一个内部函数；不得改变未命中 G28 时的 G26 行为。
- 转场：§3.1 第 5 条排除转场窗口；若仍遇到 `point.secondary != null`，保持 G26 的 `UNSUPPORTED_EDIT_TECHNIQUE`。
- 多轨：各单轨副本经 `_previewTimelineDocument(layerCoverage: true)`，自动覆盖。
- 解码缓存：静帧复用 `_stillAlphaCache`，mask 复用 `_clipMaskCache`，均经 `resolveBlob` 按内容 hash 读取校验。
- `previewTimelineAt` 的 LUT 在采样之后施加，LUT + 透明静帧 + mask 不作为验收项，如实记录。

### 3.5 零回归要求

- 无 mask 的 G27 子集静帧：输出逐字节不变。
- 带 mask 的视频 / 不透明静帧：输出逐字节不变。
- G25 及更早代表用例：不变。
- `stillImageAlphaEligible`、`clipMaskSpec`、`isSkippableClipMask`、`admittedClipEffects`、`local_admission.dart` 语义不变。

### 3.6 仍未解决的缺口

子集外静帧 alpha；带 transform2d / crop / colorBasic / 转场的透明静帧；G26 mask + 同片段非恒等 crop / colorBasic（G29 候选）；G26 mask + 非恒等 transform2d；转场窗口内 mask；单轨实时播放；视频轨 `blendMode`；倒放 / 定格；4:2:0 色度差值。

### 3.7 错误码

沿用既有码，不新增：`UNSUPPORTED_EDIT_TECHNIQUE`、`MASK_MEDIA_UNSUPPORTED`、`FFMPEG_ERROR`、`REF_NOT_FOUND`、`RESOURCE_ROLE_MISMATCH`、`MISSING_MEDIA`、`BLOB_HASH_MISMATCH`、`PREVIEW_FRAME_INVALID`。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. `packages/studio_document/lib/s5_still_image_alpha.dart`：新增 `stillImageAlphaMaskEligible(...)`（§3.1 第 1、5、6 条的文档层判定）、`composeStillAlphaMaskCoverageLayer`、`composeStillAlphaMaskBlackComposite`；不改 `stillImageAlphaEligible`。仍零 `dart:io` / `dart:ffi` / `package:flutter/`。
2. `packages/studio_sdk/lib/studio_sdk.dart`：`_applyStillAlphaIfAny` 增加 G28 分支；`_applyClipMaskIfAny` 跳过已由 G28 处理的帧。
3. 新增文档层测试 `packages/studio_document/test/preview_export_consistency/g28_still_alpha_clip_mask_20261219_test.dart`。
4. 新增 SDK 测试 `packages/studio_sdk/test/preview_export_consistency/g28_still_alpha_clip_mask_preview_export_20261219_test.dart`。

可选：若编码时发现 `s5_still_rgba_png_decoder.dart` 需暴露已有头部判定，仅允许只读复用，不改其行为。

**零改动**：`schemas/project.schema.json`、`LICENSE.core`、`docs/implementation/`、冻结测试、`remainingAcceptance`、SQLite `user_version=9`、`native/studio_media/`、`packages/studio_editor_ui/`、`studio_peer_*`、`clip_gain.dart`、`s5_clip_mask.dart`、G26 / G27 既有测试、音频、字幕、跨端。

---

## 5. TDD 测试矩阵

### 5.1 文档层 `g28_still_alpha_clip_mask_20261219_test.dart`（纯 Dart Web-safe）

| 编号 | 断言 |
| --- | --- |
| D1 | 图片片段 + G26 准入 mask，无 transform / raster / 转场 → `stillImageAlphaMaskEligible` 为 true；无 mask → false；视频资产 + mask → false |
| D2 | 带 mask 的图片片段：`stillImageAlphaEligible` 仍为 false（G27 语义不变）；transform2d / crop / colorBasic 采样非空、转场窗口 → `stillImageAlphaMaskEligible` 为 false |
| D3 | 覆盖率帧：`m = 1` 时与 `composeStillAlphaCoverageLayer` 逐字节相同；`A = 0` 或 `m = 0` → C' = 0 且 RGB 清零；`A = 128, m = 0.5` → `C' = 64`；`invert` 取补 |
| D4 | 黑底帧：`m = 1` 且 opacity 满时与 `composeStillAlphaBlackComposite` 逐字节相同；`A = 0` 或 `m = 0` → RGB 0；中间值等于 `a_eff = A/255·m·o` 线性光合成手算值（误差 ≤ 1）；alpha 恒 255；opacity 0.5 只乘一次 |
| D5 | GA 展开后与 RGBA 同数学：`expandStillGrayAlphaToRgba` 结果再合成，灰度正确 |
| D6 | 缓冲长度不符、opacityQ16 越界、mask 尺寸与帧不符 → fail-closed（既有码） |
| D7 | 带 mask 且同片段非恒等 crop / colorBasic / transform2d → `clipMaskSpec` 仍抛 `UNSUPPORTED_EDIT_TECHNIQUE`（G26 拒绝不变） |
| D8 | `visualEffectOrder` 仍为 4 项；`requireLocalEditingWritable` 对带 mask 的透明静帧工程不抛 |

### 5.2 SDK 端到端 `g28_still_alpha_clip_mask_preview_export_20261219_test.dart`（预览 = 监视器合成帧，导出 = 真实 `exportVideo` 的 `preEncoderRgbaDiagnostic`，`--concurrency=1 --timeout 2x`）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底，左半透明 / 右半不透明的 RGBA PNG + 上半 0 / 下半 255 的灰度 mask：预览与导出逐字节一致；左半为黑（静帧 alpha 生效），右下等于无 mask 帧，右上为黑 |
| S2 | 单轨 + G15 非黑背景，alpha 渐变 PNG + 渐变 mask：预览与导出一致；`A = 0` 或 `m = 0` 处等于背景色；中间值与 §3.3 手算一致 |
| S3 | 多轨：上层透明 PNG + mask 叠在下层视频上，预览与导出一致；静帧透明区与 mask 为 0 处都露出下层 |
| S4 | 全白（全 255）mask + 透明 PNG：预览与导出一致，且与同一静帧不带 mask 的 G27 输出逐字节相同；`invert: true` 与互补 mask 结果一致；opacity 0.5 + 静帧 alpha + mask 只乘一次 |
| S5 | 回归：无 mask 的 G27 透明静帧、带 mask 的视频片段（G26）、G25 代表用例，输出与基线逐字节相同 |
| S6 | 子集外：带 mask 的 WebP / 16 位 / 调色板 + `tRNS` / 65×37 透明静帧，输出与基线逐字节相同；带 mask 且非恒等 crop 的静帧两侧同抛 `UNSUPPORTED_EDIT_TECHNIQUE`；子集内损坏 PNG + mask 两侧同码（按 §3.2 实测记录） |
| S7 | GA PNG（颜色类型 4）+ mask：预览与导出一致，灰度正确展开 |
| S8 | 节目音频 PCM 在有 / 无「透明静帧 + mask」时不变（`captureExportProgramPcm`） |

RED 预期：实现前 S1–S4、S7 中静帧透明区输出为不透明化颜色 × mask，断言失败；具体输出在编码 RED 阶段实测记录。

回归：`packages/studio_document/test/preview_export_consistency/` 与 `packages/studio_sdk/test/preview_export_consistency/` 全量复跑（含 G25 / G26 / G27）；`s1_image_clip_*`、`s5_letterbox_*`、`resource_admission_test.dart`、`resource_preservation_test.dart`；`rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/s5_still_image_alpha.dart` 0 命中；`dart analyze` 无新增问题。

---

## 6. 全局红线与诚实范围

- 零 C++、零 FFI、零 UI、不改 `schemas/project.schema.json`、不改 SQLite `user_version` 9、不改冻结测试、不改 `remainingAcceptance`、不改 `LICENSE.core`、不改 `docs/implementation/`、不改 `native/studio_media/`。
- 零新增第三方依赖；`studio_document` 保持 Web-safe。
- 字幕零烧录。
- 仅云端 Linux 本地 CPU 验证；不宣称预览与导出整体已一致，不宣称六端真机、付费接口、UI 或商店发行验收。
- 不推送、不合入 `main`、不 force-push；规划提交留在本地分支待四方互审。G28 编码须等本规划 4/4 通过后另开编码分支。

---

## 7. 自审清单

- [x] 已区分已完成的 G11–G27 与剩余缺口，未把已合入项重新列为缺口。
- [x] 已在 `7e46c5b9` 代码中定位缺口：`s5_still_image_alpha.dart:37` 排除带 mask 片段，`studio_sdk.dart:1757–1770` 随后在丢失 alpha 的 native 帧上施加 G26 mask。
- [x] 已比较四个候选缺口，选择纯 Dart 路径最清晰、两份输入均已精确解码的「透明静帧 + G26 mask」。
- [x] 已确认方案不改 `stillImageAlphaEligible`，G27 D2 / D8 既有断言保持通过。
- [x] 已写明子集、合成数学、回退与 fail-closed 规则、G25 / G26 / G27 零回归要求。
- [x] 已列出文件清单与 D1–D8、S1–S8（含 S8 音频 PCM 不变）。
- [x] 未宣称整体一致、真机、付费接口或商店验收；未推送、未合入。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `g28-still-alpha-with-clip-mask-preview-export-plan-20261219.md` | 全文（R1） | 无 | 基于 `7e46c5b9` 新增 PEC G28 纯文档规划：透明静帧叠加 G26 片段 mask 时一致保留「静帧自身 alpha × mask 覆盖率」 | 继续清零预览与导出一致性缺口 |

## 9. R2 编码与验证记录（2026-12-19 Asia/Shanghai）

- **编码工作区 / 分支 / 基线**：`/workspace/studio-pec-g28-code-20261219` / `jiujiu/pec-g28-still-alpha-mask-code-20261219` / `106ec318`（规划基线为 `7e46c5b9`，其后仅合入 UI Batch 25，不涉及本刀文件）；`remote.origin.pushurl = DISABLED`，未推送、未合入。
- **TDD RED（实现前）**：
  - 文档层 `g28_still_alpha_clip_mask_20261219_test.dart`：编译失败，`stillImageAlphaMaskEligible` / `composeStillAlphaMaskCoverageLayer` / `composeStillAlphaMaskBlackComposite` 未定义（+0 -1 加载失败）。
  - SDK 端到端：S1 左下透明区实测 `[228, 39, 57, 255]`（静帧 alpha 丢失，应为黑）；S2 中间值偏差 5（> 2）；S3 上层静帧透明区实测 `[228, 39, 57, 255]`（未露出下层 `[0, 215, 0, 255]`）；S4 全白 mask 与 G27 无 mask 输出不一致（RGB 走 native 往返）；S7 GA 左下透明区 `[180, 180, 180, 255]`；S6 子集内 CRC 损坏 PNG + mask 两侧 `NO_ERROR`（未 fail-closed）。S5 / S8 在 RED 阶段即通过，并记录基线 hash。RED 汇总 +3 -6（含画布检查）。
- **实现**：
  - `packages/studio_document/lib/s5_still_image_alpha.dart`：新增 `stillImageAlphaMaskEligible`、`composeStillAlphaMaskCoverageLayer`（`C' = round(A · m)`，`C' == 0` 清零 RGB）、`composeStillAlphaMaskBlackComposite`（`a_eff = (A/255) · m · o`，线性光合成，alpha 255）；`stillImageAlphaEligible` 与 `s5_clip_mask.dart` 未改；已由 `studio_document.dart` 既有 export 导出。
  - `packages/studio_sdk/lib/studio_sdk.dart`：`_applyStillAlphaIfAny` 在 G27 不合格时转入新增 `_applyStillAlphaMaskIfAny`，复用 `decodeStillAlphaPng` / `_stillAlphaCache` 与 `decodeMaskGrayPng` / `_clipMaskCache`；命中时记录输出帧对象，`_applyClipMaskIfAny` 对该帧直接返回，避免二次乘 mask。
- **GREEN / 验证（仅云端 Linux 本机 CPU）**：
  - 文档层 D1–D8：**8/8 通过**（D7/D8 夹具补充：图片资产需将 `source.streamId` 置空，否则 `ProjectDocument.fromJson` 抛 `SOURCE_STREAM_MISMATCH`，属测试夹具修正）。
  - SDK S1–S8：**9/9 通过**（含画布检查）；S4 全白 mask 与 G27 无 mask 预览、导出逐字节相同；S8 节目音频 PCM 768000 字节一致。
  - S6 实测：WebP + mask 两侧 `FRAME_SIZE_LIMIT`、65×37 + mask 两侧 `UNSUPPORTED_EDIT_TECHNIQUE`、16 位 / 调色板 + `tRNS` 输出与基线 hash 相同；非恒等 crop + mask 两侧 `UNSUPPORTED_EDIT_TECHNIQUE`；子集内 CRC 损坏 + mask 两侧 `UNSUPPORTED_EDIT_TECHNIQUE`，IDAT 损坏 + mask 两侧 `FFMPEG_ERROR:Generic error in an external library`（与 G27 R2 口径一致）。
  - 回归：仓库根 `flutter test --no-pub packages/studio_document/test/preview_export_consistency/` **447/447 通过**；`studio_sdk` G28 + G27 + G26 **26/26 通过**。
  - `rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/s5_still_image_alpha.dart`：0 命中。
  - `dart analyze`：`s5_still_image_alpha.dart`、两个新增测试文件均 `No issues found!`（SDK 测试文件以 `ignore_for_file: prefer_interpolation_to_compose_strings` 关闭沿用 G27 测试风格的字符串拼接 info）；`studio_sdk.dart` 6 条既有提示，与基线 `106ec318` 相同，无新增。
- **诚实口径**：预览与导出整体仍不一致；子集外静帧 + mask 仍丢失静帧 alpha；单轨实时播放不在范围；不宣称六端真机、UI 已接线、付费接口或商店发行验收；未合入 `main`。

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `g28-still-alpha-with-clip-mask-preview-export-plan-20261219.md` | §9（R2） | 规划 R1 | 记录 G28 TDD RED / GREEN 实现与云端 Linux 验证结果 | 规划 4/4 通过后进入 TDD 编码 |
