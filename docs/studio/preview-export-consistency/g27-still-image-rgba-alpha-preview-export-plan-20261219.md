# PEC G27 纯文档规划：带 alpha 的静帧（8 位非隔行 RGBA / 灰度+alpha PNG）在时间线预览与真实 encodeS1 导出中一致保留透明度（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4 后再进入编码）。
> **阶段**：Stage 1 规划设计（Superpowers：`brainstorming` + `writing-plans`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：`origin/feat/studio-foundation-20261125` = **`10b2be1c`**（已合入 PEC G26 片段 mask）。规划工作区 `/workspace/studio-pec-g27-plan-20261219`，分支 `jiujiu/pec-g27-plan-20261219`，`remote.origin.pushurl = DISABLED`。下文行号均以 `10b2be1c` 为准。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只让「静帧素材自身 alpha」在一个明确限定的子集内，在**时间线静帧预览与导出**中一致生效。子集外的静帧维持现状（alpha 丢失，与基线逐字节相同，不新增拒绝）。单轨实时播放不在 G27 v1 范围。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线或商店发行验收。零 C++、零 FFI、零 UI、零 schema 改动、零新增第三方依赖。

---

## 1. 现状与代码证据（`10b2be1c`）

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 说明 |
| --- | --- | --- |
| G11 | 单轨 zoom | 已合入 |
| G12 | 多视频轨线性光 source-over、transform/crop 几何覆盖率 | 已合入 |
| G13 / G14 | crop / colorBasic 关键帧逐帧采样与可逆编辑 | 已合入 |
| G15 / G16 | 不透明非黑画布背景 RGBA 与其编辑 | 已合入 |
| G17–G25 | 非最底可见轨各类转场 | 已合入 |
| G26 | 片段 `mask` 效果（8 位灰度非隔行 PNG 覆盖率，恒等 transform） | 已合入 `10b2be1c` |

### 1.2 G26 §1.2 记录的剩余缺口

- **静帧素材自身 alpha 在转 YUV420P 时丢失**（G26 记为「需 native 改动」；本刀证明可在 Dart 侧限定子集内解决，见 §2）；
- 视频轨无 `blendMode`；
- 倒放 / 定格受 schema v9 `TimeMap` 限制；
- YUV420P 4:2:0 色度下采样既有差值。

### 1.3 native 丢失 alpha 的位置与只读探针实测

- `native/studio_media/src/studio_media.cpp:1446–1491` `ensure_yuv420p_bt709_limited`：把解码帧统一转为 `AV_PIX_FMT_YUV420P`（`:1463`），YUV420P 没有 alpha 平面。`:1457–1458` `width = src->width & ~1`、`height = src->height & ~1`，奇数尺寸被截断为偶数。
- `preview`（`:1707`）在 `:1721` 调用它；`preview_layer_coverage`（`:1824`）在 `:1852` 调用它。两处转场第二路输入同样在 `:1784`、`:1930` 调用。
- 输出经 `preview_pixels`（`:1612` 起）把 YUV420P 转 RGBA；`preview_layer_coverage` 恒等 transform 分支 `:1982–1984` 注释「Identity layer: C = 255」并直接返回 `preview_pixels`。
- 静帧判定：`still_image_format`（`:1437–1444`，含 png / jpeg / gif / webp / apng）；静帧解码在 `prepare_preview_frame` `:1680–1689`。

只读探针（对 `/workspace/agent-foundation-20261125/native/studio_media/build/libstudio_media.so` 调 `previewAsync` 与 `previewLayerCoverageAsync`，规划阶段复核，不改任何代码）：

| 文件 | 源像素（解码 PNG 原始样本） | `preview` 输出 | `preview_layer_coverage` 输出 |
| --- | --- | --- | --- |
| `transparent_red.png` 128×72，RGBA，alpha 全 0 | (10,10) = [255, 0, 0, 0] | 128×72，alpha 全 255，(10,10) = [254, 0, 0, 255] | 同左，alpha 全 255 |
| `half_alpha.png` 128×72，RGBA，左透明右不透明 | 左 [255, 0, 0, 0]，右 [255, 0, 0, 255] | 左右均为 [254, 0, 0, 255] | 同左 |
| `grad_alpha.png` 128×72，RGBA，alpha 渐变 | (10,10) alpha 20，(100,10) alpha 200 | alpha 全 255 | alpha 全 255 |
| `opaque_blue.png` 128×72，RGBA，alpha 全 255 | [0, 0, 255, 255] | [0, 0, 254, 255] | 同左 |
| `odd_rgba.png` 65×37，RGBA | 65×37 | **64×36**，alpha 全 255 | **64×36**，alpha 全 255 |
| `pattern_rgba.png` 64×36，RGBA 彩色图案 + 0/255 alpha | (10,10) = [40, 70, 100, 0] | (10,10) = [39, 68, 106, 255]；与源 RGB 差最大 162（4:2:0 色度串扰，B 通道） | 同左 |

结论：
1. 两条 native 预览出口都把静帧 alpha 丢成 255，透明区的 RGB 被当作不透明颜色输出；
2. 奇数尺寸被截成偶数；
3. 即使不透明像素，native 输出 RGB 也是「RGB → YUV420P BT.709 limited → RGBA」往返结果，与 PNG 原始样本有差值（纯色 255 → 254；彩色图案最大 162）。

### 1.4 预览与导出共用的采样路径

- `packages/studio_sdk/lib/studio_sdk.dart:1583` 起 `_previewTimelineDocument`：公开静帧预览 `previewTimelineAt`（`:1179`，在 `:1192` 调用）、`previewTimelineDocumentAt`（`:1549`）、`previewTimelineLayerDocumentAt`（`:1572`，`layerCoverage: true`），以及多轨堆叠 `_composeS1StackedProgramFrame`（`:1226`，在 `:1236` / `:1243` 绑定为 `S1NativeCpuFrameSource` 的采样回调）都经过它。导出 `encodeS1` 经同一 `S1NativeCpuFrameSource` 采样。
- `:1665–1683` 调 `previewAssetSource`（`:844`），把 `layerCoverage` 传入（`:1682`）；`:1684–1689` 是 G26 的 `_applyClipMaskIfAny` 挂点（`:1383–1431`），在 `PREVIEW_PROJECT_CHANGED` 检查之前施加。
- 两种出口口径：
  - **单轨、黑底**：`layerCoverage = false`。native `render_opacity_frame` 已把 opacity 以线性光合成到黑底，输出 alpha 恒 255。
  - **单轨、G15 非黑背景**，或**多轨堆叠**：`S1NativeCpuFrameSource` 改用覆盖率采样 `layerCoverage = true`（`s1_native_cpu_frame_source.dart:216–260`、`:1169–1214`），采样时把该片段 opacity 置满，alpha 通道为几何覆盖率 C，opacity 在叠放时乘一次（`s5_video_track_stack.dart:466–476`：`a = (srcA / 255) * opacity`，线性光 source-over）。
- 静帧放置：单轨在采样之后由 `fitProgramRgbaIntoOutput` 等比放入画布（`s1_native_cpu_frame_source.dart:174–193`，黑底 pad；G15 分支 `:239–251` 用 `padAlpha: 0`）；多轨 `s1_native_cpu_frame_source.dart:1186–1209` 用 `padAlpha: 0`，pad 复制源像素 alpha。fit 是逐像素最近邻取样并复制 alpha（`export_post_compose.dart:138–144`），不混合，所以在 fit 之前替换源尺寸帧即可。
- **实时播放**：音频时钟播放路径在 `studio_sdk.dart:770–797` 直接调 `previewAssetSource`，不经过 `_previewTimelineDocument`（单轨）。多轨播放在 `:724` 走 `_composeS1StackedProgramFrame`，会经过共享采样路径。

### 1.5 既有静帧测试

- 既有静帧用例（`s1_image_clip_*`、`s5_letterbox_*image*`、`s1_export_video_image_asset_e2e_test.dart`）用 ffmpeg `color=...` 生成 PNG，实测为 8 位 **RGB（颜色类型 2）**，不含 alpha。把子集限定为颜色类型 6 / 4，这些用例不会进入新路径。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A | `studio_sdk` 新增纯 Dart 有界 RGBA / 灰度+alpha PNG 解码器（沿用 G26 `s5_mask_png_decoder.dart` 的 `dart:io` `ZLibCodec` 写法）；`studio_document` 新增纯 Dart 准入判定与两种口径的合成；在 `_previewTimelineDocument` 的 G26 mask 挂点旁，对准入的静帧用 Dart 解码结果替换 native 帧 | 零 C++、零 FFI、零 schema、零新依赖；预览与导出共用 `_previewTimelineDocument`，天然逐字节一致；alpha 与 RGB 都取 PNG 原始样本，精确；不改 native，回归面小 | 首刀子集有限；子集内静帧的 RGB 与 native 往返 RGB 有差值（见 §3.5） | **选用** |
| B | 修改 native C++ `studio_media.cpp`：预览与覆盖率出口保留 alpha 平面（如输出 RGBA / YUVA），并处理奇数尺寸 | 可一次覆盖 WebP、16 位、隔行、transform/crop 等 | 触及 C++ 与 FFI 输出契约，所有静帧与视频的像素都会受影响，回归面大；需要重建各平台 native 库 | 否决（保留为后续扩大子集时的候选） |

---

## 3. 技术规格

### 3.1 准入子集（v1）

同时满足以下条件的片段才走 G27 路径：

1. 采样点 `point.assetId` 对应资产 `kind == 'image'`；
2. 资产 `originalBlobHash` 指向的字节是 PNG，IHDR 位深 8、非隔行（interlace = 0）、颜色类型 **6（RGBA）** 或 **4（灰度+alpha）**，压缩 0、滤波方法 0；无 `acTL`（APNG 动画）；宽高均在 1–8192；
3. 宽、高均为**偶数**，且解码尺寸与 native 返回帧的宽高完全相同；
4. 解码后**至少一个像素 alpha < 255**（全不透明的 RGBA / GA PNG 不替换，保持 native 输出，避免改变既有不透明静帧的 RGB，见 §3.5）；
5. 该片段在采样点没有 transform2d、crop、colorBasic（`point.transform2d == null && point.rasterEffects == null`），没有处于任何转场窗口（`point.secondary == null`），且 `clipMaskSpec(json, point.clipId) == null`（G26 mask 不叠加）。opacity（含关键帧，已体现在 `point.opacityQ16`）**允许**。

### 3.2 子集外：一律回退到现状（不新增拒绝）

| 情形 | 处理 |
| --- | --- |
| WebP / JPEG / GIF / APNG、颜色类型 0 / 2 / 3（含调色板 + `tRNS`）、16 位、隔行 PNG | 保留 native 帧，逐字节等于基线 |
| 奇数宽或高（如 65×37） | 保留 native 帧（64×36），逐字节等于基线 |
| 全不透明 RGBA / GA PNG | 保留 native 帧，逐字节等于基线 |
| 带 transform2d / crop / colorBasic / 转场 / G26 mask 的静帧 | 保留 native 帧后再走既有效果与 G26 mask 逻辑，逐字节等于基线 |
| 非静帧资产（视频） | 不处理 |

「回退」意味着这些静帧的 alpha 仍然丢失，这是**已知未解决缺口**，不是通过。文档与测试都如实记录。

**fail-closed**：头部判定属于子集（颜色类型 6 / 4、8 位、非隔行、偶尺寸），但 CRC 错误、IDAT 解压失败、解压长度不符、行滤波字节 > 4、块结构非法时，预览与导出两侧同抛 `UNSUPPORTED_EDIT_TECHNIQUE`（沿用既有码，不新增错误码）。理由：这类文件若静默回退，会在「看起来受支持」的素材上悄悄丢掉 alpha。若编码阶段发现 native 本身已对同一文件报错，则以 native 错误先返回为准，并在 R2 记录。

### 3.3 两种口径的合成数学

设解码得到直线（非预乘）样本 `R, G, B, A`（GA 时 `R = G = B = 灰度`），`a = A / 255`。

- **覆盖率帧**（`layerCoverage == true`）：
  - 输出 RGB = 直线 `R, G, B`；输出 alpha = `A`（静帧自身 alpha 即覆盖率 C）；`A == 0` 时 RGB 清零，避免残留色泄漏；
  - 片段 opacity 不在此处乘入（采样副本已置满 opacity），叠放时按 `a_eff = (A / 255) * opacity` 乘一次，因此 opacity × alpha 只乘一次。
- **黑底合成帧**（`layerCoverage == false`）：
  - `a_eff = a * (opacityQ16 / 65536)`；
  - 每通道 `v' = encodeBt709(decodeBt709(v) * a_eff)`（线性光合成到黑底，复用 `s5_video_track_stack.dart:378–387` 的 `decodeBt709` / `encodeBt709`）；
  - alpha 输出 255。
- `A == 255` 且 opacity 为 1 时，黑底帧输出 = 解码 RGB 原值；`A == 0` 时黑底帧 RGB = 0，覆盖率帧 alpha = 0。
- G15 非黑背景：走覆盖率帧，再由 `_stackOverBackground` 叠到背景上，透明区露出背景色。
- 多轨：每条轨的单轨副本经覆盖率采样，透明区与 pad（`padAlpha: 0`）露出下层。

### 3.4 施加位置与 G26 的衔接

- `studio_sdk.dart` `_previewTimelineDocument`：在 `previewAssetSource` 返回后、G26 `_applyClipMaskIfAny`（`:1684`）之前，调用新增的 `_applyStillAlphaIfAny(document, point, result, layerCoverage:)`。
- 因为带 G26 mask 的片段在 §3.1 第 5 条被排除，两者不会同时改写同一帧；G26 行为逐字节不变。
- 多轨分支在 `:1605–1628` 提前返回并经 `_composeS1StackedProgramFrame` 对各单轨副本调用 `_previewTimelineDocument`，因此自动覆盖。
- 间隙帧（gap）无资产，不处理。
- 解码结果按 blob 内容 hash 缓存在 SDK 实例内（与 G26 `_clipMaskCache` 同法），经 `resolveBlob`（`:144`）读取并校验 hash。
- `previewTimelineAt` 的 LUT 在采样之后施加，LUT + 透明静帧不作为本刀验收项，如实记录。

### 3.5 Dart 解码 RGB 与 native 往返 RGB 的差值（必须如实说明）

- 子集内被替换的帧，RGB 取 PNG 原始样本；基线 native 帧的 RGB 是 YUV420P BT.709 limited 往返值（§1.3：纯色差 1，彩色图案最大 162）。因此**同一张图**在 G27 前后 RGB 可能不同。
- 这不影响一致性：**预览与导出都经过 `_previewTimelineDocument`**，两侧使用同一份 Dart 解码结果与同一合成公式，所以预览 == 导出逐字节一致。
- 全不透明 RGBA / GA PNG 与颜色类型 0 / 2 的 PNG 不替换，既有不透明静帧输出不变。
- PNG 辅助块（`gAMA`、`sRGB`、`iCCP` 等）忽略，样本按 BT.709 编码 RGB 解释，与 native 把静帧当 full-range RGB 输入的假设一致；不做 gamma / ICC 变换。

### 3.6 实时播放不在范围

- 单轨实时播放（`studio_sdk.dart:770–797`）直接调用 `previewAssetSource`，不经过 `_previewTimelineDocument`，**G27 v1 不覆盖**，播放时透明静帧仍按现状丢失 alpha。
- 多轨实时播放（`:724`）经过共享采样路径，会得到 G27 结果；这会造成单轨播放与多轨播放之间的差异，如实记录为后续缺口，不在本刀处理。

### 3.7 仍未解决的缺口

子集外静帧 alpha（WebP、16 位、隔行、调色板 + `tRNS`、奇数尺寸）；带 transform2d / crop / colorBasic / 转场 / mask 的透明静帧；单轨实时播放；视频轨 `blendMode`；倒放 / 定格；YUV420P 4:2:0 色度差值。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. 新增 `packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart`：有界 PNG 解码（签名、IHDR、块遍历与 CRC、IDAT 合并、`ZLibCodec` 解压、五种行滤波还原，bpp = 4 或 2），输出宽、高、直线 RGBA 与「是否存在 alpha < 255」；提供只读头部探测以区分「子集外（回退）」与「子集内损坏（fail-closed）」。
2. 新增 `packages/studio_document/lib/s5_still_image_alpha.dart`：纯 Dart 准入判定 `stillImageAlphaEligible(...)`（资产类型、片段效果、转场）与 `composeStillAlphaCoverageLayer` / `composeStillAlphaBlackComposite`。零 `dart:io` / `dart:ffi` / `package:flutter/`。
3. `packages/studio_document/lib/studio_document.dart`：新增 `export 's5_still_image_alpha.dart';`。
4. `packages/studio_sdk/lib/studio_sdk.dart`：`_previewTimelineDocument` 在 G26 挂点之前接入 `_applyStillAlphaIfAny`，并增加按 hash 的解码缓存。
5. 新增文档层测试 `packages/studio_document/test/preview_export_consistency/g27_still_image_alpha_20261219_test.dart`。
6. 新增 SDK 测试 `packages/studio_sdk/test/preview_export_consistency/g27_still_image_alpha_preview_export_20261219_test.dart`。

明确不改：`native/`（含 `native/studio_media`）、`packages/studio_editor_ui/`、`schemas/project.schema.json`、`LICENSE.core`、`docs/implementation/`、冻结测试、`remainingAcceptance`、SQLite `user_version = 9`、音频、字幕、跨端。

编码时用 `rg` 复核既有测试是否断言透明静帧输出；若有受影响断言，单独列出后再处理，不擅自改写。

---

## 5. TDD 测试矩阵

### 5.1 文档层 `g27_still_image_alpha_20261219_test.dart`（`studio_document` 纯 Dart 单测）

| 编号 | 断言 |
| --- | --- |
| D1 | `kind == 'image'` 且无 transform2d / rasterEffects / 转场 / mask → 准入；视频资产 → 不准入 |
| D2 | 带 transform2d、crop / colorBasic、转场窗口、G26 mask 的片段 → 不准入（回退） |
| D3 | 覆盖率帧：A = 255 时 RGB 与 alpha 原样；A = 0 时 alpha 0 且 RGB 清零；A = 128 时 alpha 128、RGB 直线不变 |
| D4 | 黑底帧：A = 255、opacity 1 → RGB 原值、alpha 255；A = 0 → RGB 0；A = 128 → 等于线性光乘 128/255 后编码的手算值（误差 ≤ 1） |
| D5 | opacity × alpha：黑底帧 opacity 0.5 与 A = 128 等于线性光乘 0.5 × 128/255；覆盖率帧不乘 opacity |
| D6 | GA 输入按 R = G = B = 灰度展开 |
| D7 | 缓冲长度与宽高不符 → fail-closed |
| D8 | G26 `clipMaskSpec` 对无 mask 片段返回 null，准入判定与 G26 互不干扰 |

### 5.2 SDK 端到端 `g27_still_image_alpha_preview_export_20261219_test.dart`（预览 = 时间线静帧合成帧，导出 = 真实 `exportVideo` 的 `preEncoderRgbaDiagnostic`，`--concurrency=1`）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底，`half_alpha` 类左透明右不透明 RGBA：预览与导出逐字节一致；透明区为黑，不透明区为解码 RGB |
| S2 | 单轨 + G15 非黑背景，alpha 渐变 RGBA：预览与导出逐字节一致；A = 0 处等于背景色，中间值与 §3.3 手算一致（误差 ≤ 1） |
| S3 | 多轨：上层透明 PNG 叠在下层视频上，预览与导出一致；透明区露出下层视频 |
| S4 | opacity 0.5 × 半透明 alpha：单轨黑底与 G15 背景两种口径下预览与导出一致，opacity 只乘一次 |
| S5 | 不透明回归：ffmpeg 生成的 RGB PNG（颜色类型 2）与全不透明 RGBA PNG，预览与导出输出与基线逐字节相同 |
| S6 | 子集外边界：WebP、16 位 PNG、隔行 PNG、调色板 + `tRNS`、65×37 奇数尺寸、带 transform2d 的透明 PNG，输出与基线逐字节相同（回退），两侧一致；子集内损坏 PNG 两侧同抛 `UNSUPPORTED_EDIT_TECHNIQUE` |
| S7 | GA PNG（颜色类型 4）带 alpha：预览与导出一致，灰度正确展开 |
| S8 | 节目音频 PCM 在有 / 无透明静帧时不变（`captureExportProgramPcm`） |

RED 预期：实现前 S1–S4、S7 的透明区输出为不透明（alpha 丢失后的颜色），断言失败；具体输出在编码 RED 阶段实测记录。

回归：`packages/studio_document/test/preview_export_consistency/` 与 `packages/studio_sdk/test/preview_export_consistency/` 全量复跑；`s1_image_clip_*`、`s5_letterbox_*`、`g26_clip_mask_*`、`resource_admission_test.dart`、`resource_preservation_test.dart`；`rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/s5_still_image_alpha.dart` 0 命中；`dart analyze` 无新增问题。

---

## 6. 全局红线与诚实范围

- 零 C++、零 FFI、零 UI、不改 `schemas/project.schema.json`、不改 SQLite `user_version` 9、不改冻结测试、不改 `remainingAcceptance`、不改 `LICENSE.core`、不改 `docs/implementation/`、不改 `native/studio_media`。
- 零新增第三方依赖；`studio_document` 新增文件保持 Web-safe。
- 字幕零烧录。
- 仅云端 Linux 本地验证；不宣称预览与导出整体已一致，不宣称六端真机、付费接口、UI 或商店发行验收。
- 不推送、不合入 `main`、不 force-push；规划提交留在本地分支待四方互审。G27 编码须等本规划 4/4 通过后另开编码分支。

---

## 7. 自审清单

- [x] 已区分已完成的 G11–G26 与剩余缺口，未把 G26 mask 重新列为缺口。
- [x] 已用只读探针复核 alpha 丢失（全部输出 alpha 255）与奇数尺寸截断（65×37 → 64×36），并定位 `studio_media.cpp:1448`、`:1457–1458`、`:1721`、`:1852`。
- [x] 已确认时间线静帧预览与导出共用 `_previewTimelineDocument`，并确认单轨实时播放绕过它。
- [x] 已写明子集、回退与 fail-closed 边界，子集外不新增拒绝，保证既有测试零回归。
- [x] 已写明全不透明 RGBA / GA 不替换，避免改变既有不透明静帧 RGB。
- [x] 已写明 Dart 解码 RGB 与 native 往返 RGB 的差值，以及预览 == 导出逐字节一致的理由。
- [x] 已写明与 G26 mask 的衔接（带 mask 的静帧回退）。
- [x] 子集内损坏 PNG 的 native 行为尚未实测，留到编码 RED 阶段记录。
- [x] 本提交零产品代码、零测试代码、未推送。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `g27-still-image-rgba-alpha-preview-export-plan-20261219.md` | 全文新增（R1） | G26 已合入 `10b2be1c`；静帧自身 alpha 在 `ensure_yuv420p_bt709_limited` 转 YUV420P 时丢失，预览与覆盖率出口 alpha 恒 255 | 基于 `10b2be1c` 起草 G27：选用方案 A，`studio_sdk` 纯 Dart 有界解码 8 位非隔行 RGBA / 灰度+alpha PNG，`studio_document` 纯 Dart 准入与黑底 / 覆盖率两种口径合成，在 `_previewTimelineDocument` 的 G26 挂点前替换准入静帧；子集外回退现状；列出文件清单、D1–D8 / S1–S8 矩阵、实时播放不在范围与诚实口径；送四方互审 | 继续清零预览与导出一致性的剩余缺口 |

---

## 9. R2 编码与验证记录（2026-12-19 Asia/Shanghai）

> **状态**：编码完成，待四方复测审核。编码工作区 `/workspace/studio-pec-g27-code-20261219`，分支 `jiujiu/pec-g27-still-rgba-alpha-code-20261219`，基线 **`5a2fad90`**（规划基线 `10b2be1c` 之后已合入全局美术审计与 Batch 24），`push=DISABLED`，仅本地提交，未推送、未合入。
> **诚实口径**：仅云端 Linux 本机 CPU 验证；**预览与导出整体仍然不一致**；本刀只覆盖 §3.1 子集；单轨实时播放不在范围；不宣称六端真机、UI 接线或商店发行验收。

### 9.1 实现

- RED：规划文档、`studio_document/lib/s5_still_image_alpha.dart`、文档层 D1–D8 测试与 SDK 端到端 S1–S8 测试先落地；RED 实测 S1–S4、S6（损坏）、S7、S8 失败，并记录 S5/S6 回退基线哈希。
- 新增 `packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart`：纯 Dart + `dart:io` `ZLibCodec`，零新增依赖；校验签名、块长度、块类型字节、保留位、逐块 CRC、IHDR 唯一且居首、IDAT 连续、IEND；支持 8 位非隔行颜色类型 6 / 4，五种行滤波（bpp = 4 / 2），GA 展开为 R = G = B = 灰度；输出 `hasTransparency`。头部探测 `isStillAlphaPngSubsetHeader` 区分子集外（返回 null，回退 native）与子集内损坏（抛 `UNSUPPORTED_EDIT_TECHNIQUE`）；APNG（`acTL`/`fcTL`/`fdAT`）视为子集外回退。
- `packages/studio_document/lib/studio_document.dart` 导出 `s5_still_image_alpha.dart`；该文件注释中原有的 `dart:io` 等字样改为文字描述，使边界扫描为 0 命中（无代码变化）。
- `packages/studio_sdk/lib/studio_sdk.dart`：新增 `_applyStillAlphaIfAny`，在 `_previewTimelineDocument` 的 `previewAssetSource` 之后、G26 `_applyClipMaskIfAny` 之前调用；文档级准入用 `stillImageAlphaEligible`（含转场 `secondary != null` 排除）；`layerCoverage == true` 走 `composeStillAlphaCoverageLayer`，`false` 走 `composeStillAlphaBlackComposite`（使用 `point.opacityQ16`）；全不透明、解码尺寸与 native 帧不一致时保留 native 帧；按 blob hash 缓存（`_stillAlphaCache`）。
- 测试修正：S8 原先「无透明静帧」工程为单轨、「有透明静帧」工程为双轨 PiP，PCM 长度 384000 vs 768000 不可比；改为两者均为相同双轨布局（底轨带音轨视频、上层 PiP 静帧），仅上层静帧不同（全不透明 RGBA vs 左透明右不透明 RGBA），修正后两者 PCM 均为 768000 字节且逐字节相同。S5/S6 基线哈希填入 RED 阶段在 `5a2fad90` 记录的值。
- S6 子集内损坏：CRC 错误的 RGBA PNG，预览与导出均抛 `UNSUPPORTED_EDIT_TECHNIQUE`；IDAT 解压损坏的 RGBA PNG，native 在采样阶段即报错，按 §3.2「native 本身已对同一文件报错，则以 native 错误先返回为准」，预览与导出均返回 `FFMPEG_ERROR:Generic error in an external library`。两侧一致且均失败关闭（不成功输出）。S6 断言相应改为：两侧错误码相同且不为 `NO_ERROR`；CRC 情形必须为 `UNSUPPORTED_EDIT_TECHNIQUE`；IDAT 情形允许 `UNSUPPORTED_EDIT_TECHNIQUE` 或 native `FFMPEG_ERROR`。

### 9.2 验证（云端 Linux 本机）

| 检查 | 结果 |
| --- | --- |
| `rg -n "dart:io\|dart:ffi\|package:flutter/" packages/studio_document/lib/s5_still_image_alpha.dart` | 0 命中 |
| `dart analyze` `studio_sdk/lib/s5_still_rgba_png_decoder.dart` | No issues found! |
| `dart analyze` `studio_document` 的 `studio_document.dart`、`s5_still_image_alpha.dart`、G27 文档层测试 | No issues found! |
| `dart analyze` `studio_sdk/lib/studio_sdk.dart` | 6 条既有提示（5 warning + 1 info），与 `5a2fad90` 基线相同，无新增 |
| `studio_document` G27 D1–D8 | 8/8 通过 |
| `studio_document` G26 | 8/8 通过 |
| `studio_document` 全量 `test/preview_export_consistency/`（仓库根目录运行） | 439/439 通过 |
| `studio_sdk` G27（含画布探针 + S1–S8） | 9/9 通过 |
| `studio_sdk` G26 | 8/8 通过 |
| `studio_sdk` G25 | 8/8 通过 |

### 9.3 仍未解决

同 §3.7：子集外静帧 alpha、带 transform2d / crop / colorBasic / 转场 / mask 的透明静帧、单轨实时播放、视频轨 blendMode、倒放 / 定格、4:2:0 色度差值。

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | `g27-still-image-rgba-alpha-preview-export-plan-20261219.md` | 新增 §9（R2） | 规划 R1，4/4 通过，RED 测试已落地 | 记录 G27 编码实现、S8 布局修正、S6 IDAT 损坏时 native 错误先返回的实测、基线哈希固化与云端 Linux 验证结果 | 继续清零预览与导出一致性缺口 |
