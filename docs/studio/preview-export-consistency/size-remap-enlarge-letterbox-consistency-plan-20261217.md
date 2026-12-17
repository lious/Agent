# 等比放大与不同宽高比补黑边的一致性口径 · 规划（2026-12-17 Asia/Shanghai）

> 阶段：审核优化已通过 → 进入编码与 Linux 验证。
> 不是合入授权，不推送。不改码率，不改设计 1.2 第 3 条正文。Web 低优先（用户 t581u），本规划不做 Web。
> **预览与导出仍然不一致。**

基线：本地分支 `jiujiu/preview-export-consistency-v6-code-20261210` 已快进到 `feat/studio-foundation-20261125` 的 `6949292b`（含已审的 `1af313b7`）。规划文档初稿提交 `e2405a44`。

## 0. 四家审核结论（2026-12-17 Asia/Shanghai）

四家（美术设计、音频、字幕导出、跨端）对 `e2405a44` 文档 A **一致同意**：

| 条款 | 结论 |
| --- | --- |
| **Q1** | 选 **A**：不改设计 1.2 第 3 条原文；等比放大与不同宽高比居中补黑边保留为独立核验口径；对照尺寸写明为输出尺寸 `encodeWidth × encodeHeight`；不把输出尺寸成片写成与画布尺寸监视器帧一致。 |
| **Q2** | **1–6 全部同意**；同意后续编码补改尺寸后、编码前 YUV420 的只读测试捕获，与画布尺寸 `preEncoderSamples` **区分命名**（本实现用 `postRemapPreEncoderSamples` / stage `program-yuv420-post-remap-before-first-encode`）；无损 0 差；默认 CRF 23 只记录不结为允许量化；ProRes 继续记未一致；补边区编码前逐样本断言 `Y=16/U=128/V=128`；改尺寸不影响 48 kHz 节目音频求值与封装。 |
| **Q3** | **同意**：节目监视器维持工程画布尺寸的最终节目帧；不画输出黑边、不按输出尺寸重排字幕、不发明安全框/黑边预览 UI。 |
| **Q4** | **同意 M1–M8** 与仅限 Linux 的平台边界；通过也不等于预览与导出一致；不发明通过阈值。 |

### 字幕导出对 M6 的补正（四家口径一并采纳）

1. M6 测试须显式写明字体前提（`fontRefs` 或显式 `STUDIO_CAPTION_FONT`），不和无字体时的 `S1_CAPTIONS_UNSUPPORTED` 诚实拒绝混为一谈；无字体边界保持不变。
2. 同时断言：字幕留在内容区内（有/无字幕在内容区 YUV420 有差异）；补边区仍严格 `16/128/128`，不被字幕污染。

## 1. 现状与已定边界（不再当新规则送审）

### 1.1 已经做进代码的

依据 `yuv420-size-remap-status-20261211.md` 与 `packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart`：

1. **改尺寸从最终 YUV420 出发**（修订计划 Q2，四家已同意并已实现）：导出每帧只合成一次 `composePixels`，经 `programYuv420FromComposedRgba` 得到最终节目帧 YUV420（LUT 与字幕之后，BT.709 limited）；需要改尺寸时，把这份 YUV420 原样写成 rawvideo，标注 BT.709 limited，交给 ffmpeg `scale` + `pad`。不先缩放 RGBA 再转 YUV420。
2. **缩放与补边**：ffmpeg/libswscale `flags=bilinear`，`in_color_matrix=bt709:out_color_matrix=bt709`；缩放宽高 `trunc(min(ow/iw, oh/ih) * i / 2) * 2`（等比装入并取偶数），居中 `trunc((ow-iw)/4)*2`、`trunc((oh-ih)/4)*2`，`pad ... color=black`，即 BT.709 limited 黑 **Y=16、U=128、V=128**。与 native `fit_yuv420p_into_canvas` 同族。
3. **三类结果标记**：`same-aspect-proportional-shrink`、`same-aspect-proportional-enlarge`、`different-aspect-fit-black-pad`，记在编码结果 `yuv420SizeRemap`。
4. **奇数输出宽或高**：在改尺寸前拒绝 `PROGRAM_FRAME_ODD_DIMENSION`，不补边、不裁切。ffmpeg 改尺寸失败时为 `S1_YUV420_SIZE_REMAP_FAILED`。
5. 改尺寸发生在输出帧率的复制/丢弃映射之后、第一次编码之前；不把已编码的 MP4 再转码改尺寸。

### 1.2 已经定过的

- 1.2 第 3 条目前只允许两类合成后差异：编码器量化；把**同一张节目帧**等比**缩小**后显示。**不改原文**（Q1=A）。
- 等比放大和宽高比不同的黑边继续单独记账，不写成 1.2 已允许，也不写成已一致。
- 设计 3.10「宽高比不同」：等比缩放后居中放进输出画幅，空出来的地方按合成器背景规则为不透明黑；不裁字幕，不拉伸。监视器面板等比放下并居中是布局，不把补边画进节目帧。
- 设计 3.10「帧率不同」先例：复制或丢弃不写成 1.2 已允许的差异。
- 不改码率；产品 H.264 默认 CRF 23 的残余差不结为允许的量化。
- 改尺寸不影响 48 kHz 节目音频求值与封装。

### 1.3 现有测试覆盖到哪一步

- `s1_encode_feeds_yuv420_program_frame_test.dart`、`s1_encode_post_compose_before_first_encode_test.dart`：等比缩小断言标记与输出尺寸；不同宽高比断言标记，并在解码后的 RGBA 上断言左上角接近黑、中心接近白（容差写法，未在 Y/U/V 平面上断言 16/128/128）；等比放大只断言标记与输出尺寸 64×36，没有像素对照。
- 编码前捕获 `preEncoderSamples`（`program-yuv420-before-first-encode`）取自**改尺寸之前**的画布尺寸节目帧 `frames[n]`，不是改尺寸后的编码输入。

### 1.4 编码阶段要实现的

1. 只读捕获 `postRemapPreEncoderSamples`（与 `preEncoderSamples` 区分命名）：改尺寸后、编码前、输出尺寸 YUV420；仅测试/诊断；不改变正常编码与节目监视器路径。
2. 按 §2 Q4 的 M1–M8 矩阵写并跑 Linux 真实验收（含 M6 字体前提与补边区不被字幕污染）。

## 2. 已定条款（原「待四家审核」，现已定）

### Q1 一致性口径的位置 — 已定 A

不纳入 1.2 第 3 条，保留独立核验口径。等比放大和不同宽高比居中补黑边记为「最终 YUV420 节目帧之后的显式输出构图/重采样」。对 1.2 第 3 条：**不改原文**。

### Q2 对照基准与断言口径 — 已定 1–6 + 捕获

1. **参考输出**：以改尺寸之前的最终节目帧 YUV420（画布尺寸）为输入，用与产品同一条 ffmpeg 滤镜离线生成 `encodeWidth × encodeHeight` 的参考 YUV420。
2. **编码前对照**：产品 `postRemapPreEncoderSamples` 与参考输出逐平面比较。
3. **解码后对照**：无损（`-qp 0` / FFV1）要求差为 0；默认 CRF 23 只记录；ProRes 继续记未一致。
4. **黑边断言**：补边区域编码前 Y=16、U=128、V=128 逐样本断言。
5. **不裁切、不拉伸**。
6. 帧率不同时按 3.10 复制/丢弃映射后再比较。

### Q3 预览端 — 已定

维持节目监视器显示工程画布尺寸的最终节目帧；不发明安全框/黑边预览 UI。

### Q4 验收矩阵 — 已定（含 M6 补正）

| 编号 | 画布 | 输出 | 类别 | 断言 |
| --- | --- | --- | --- | --- |
| M1 | 64×36 | 32×18 | 等比缩小（回归） | 输出尺寸、标记、编码前与参考 0 差 |
| M2 | 32×18 | 64×36 | 等比放大 | 编码前与参考 0 差；无损解码 0 差 |
| M3 | 32×18 | 10×18 | 上下补边 | 补边 Y=16/U=128/V=128；编码前与参考 0 差 |
| M4 | 18×32 | 32×18 | 左右补边 | 同 M3 |
| M5 | 32×18 | 15×18 或 32×17 | 奇数输出 | 拒绝 `PROGRAM_FRAME_ODD_DIMENSION` |
| M6 | M2–M4 加工程字幕 | 同上 | 字幕随画面缩放 | **字体前提**：`fontRefs` 或显式 `STUDIO_CAPTION_FONT`；内容区有/无字幕 YUV420 有差异；补边区仍严格 16/128/128；无字体仍诚实拒 `S1_CAPTIONS_UNSUPPORTED` |
| M7 | M2–M4 | 同上 | 默认 CRF 23 | 只记录解码后差值 |
| M8 | M3/M4 | 同上 | ProRes | 记录输出格式与差值，继续记未一致 |

边界：仅 Linux；通过 ≠ 预览与导出一致；不发明通过阈值。

## 3. 修改记录

| 日期（Asia/Shanghai） | 内容 |
| --- | --- |
| 2026-12-17 | 初稿。对照 `6949292b` 的代码与文档，区分已做、已定与未定；提出 Q1–Q4 待四家审核。未改产品代码。 |
| 2026-12-17 | 四家一致同意 Q1=A、Q2–Q4；采纳字幕导出 M6 字体前提与补边区不被字幕污染补正；改尺寸后捕获命名为 `postRemapPreEncoderSamples`；进入编码。 |
