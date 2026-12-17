# 代码审查判断：字幕对照改用最终 YUV420；导出每帧只合成一次（2026-12-11 Asia/Shanghai）

工作树 `jiujiu/preview-export-consistency-v6-code-20261210`，起点 HEAD `d9519f50`。本地提交，未推送，未合入 feat 或 main。**预览与导出仍然不一致。**

## 1. 审查意见与判断

字幕导出和美术设计审查了 `bb856794` 到 `4683333e` 的代码（代码审查，不是合入）。跨端另行审查了 `bb856794` 到 `d9519f50`。

### 1.1 字幕导出对 `810b6fdc` 的意见：采纳

`packages/studio_sdk/test/support/expect_export_video_draws_captions.dart` 的 `_programRgba` 先确认 `preEncoderSamples` 的 stage 是 `program-yuv420-before-first-encode`，但有字幕/无字幕的比较读的是 `preEncoderRgbaDiagnostic`（stage `program-rgba-before-first-encode`），也就是转 YUV420 之前的 RGBA 中间量。这只能证明字幕进了中间量，不能证明字幕留在最终节目帧里。计划 Q6 要求：仍把旧 RGBA stage 当成节目帧的对照要改成新名，字幕对照以 YUV420 那一份为准。

修正：helper 改为读取 `preEncoderSamples` 中 stage 为 `program-yuv420-before-first-encode` 的最终 YUV420 平面 `y`、`u`、`v`，检查三个平面长度（`w*h`、`(w/2)*(h/2)`、`(w/2)*(h/2)`）后按 Y、U、V 顺序拼接，再比较有字幕和无字幕两次导出的结果。保留对 stage 名的检查。不再读取 `preEncoderRgbaDiagnostic`。注释写明比较的是最终节目帧，诊断 RGBA 不作字幕比较依据。

### 1.2 奇数输出错误码

美术设计和音频此前指出输出宽或高为奇数时抛 `S1_YUV420_SIZE_REMAP_UNAVAILABLE`。已在 `d9519f50` 改为 `PROGRAM_FRAME_ODD_DIMENSION`，与画布奇数用同一个码。本次不再改动。

### 1.3 导出每帧合成两次

字幕导出指出：`s1_offline_program_frame_export_io.dart` 导出循环里每帧先 `composePixels` 存诊断 RGBA，再 `composeProgramYuv420`，而后者内部又调用一次 `composePixels`。诊断 RGBA 和最终 YUV420 不是同一次合成出来的。采纳。

处理方式：调用关系是 `composeProgramYuv420` 也被监视器（`program_compositor_monitor.dart`）调用，所以不改它的公开行为。在 `S1ProgramCompositor` 新增 `programYuv420FromComposedRgba(ProgramFramePixels rgba)`，把已经合成好的 RGBA 转成最终 YUV420，不再合成；`composeProgramYuv420` 改为先检查转换是否接入、再 `composePixels`、再调用这个新方法，顺序和拒绝与原来相同。导出循环改为：`composePixels` 一次，诊断 RGBA 存这份，最终 YUV420 由 `programYuv420FromComposedRgba(rgba)` 从同一份 RGBA 转换得到。

保留的拒绝：
- 转换未接入：导出入口在循环前仍以 `S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE` 拒绝；新方法内也检查同一码。
- 画布奇数宽高：新方法在转换前以 `PROGRAM_FRAME_ODD_DIMENSION` 拒绝。
- 输出奇数宽高：仍为 `PROGRAM_FRAME_ODD_DIMENSION`（`d9519f50`）。

监视器等其他调用方仍走 `composeProgramYuv420`，语义不变。

新增测试 `packages/studio_document/test/preview_export_consistency/s1_export_single_compose_per_frame_test.dart`：native 帧源每次调用换一种颜色，断言 3 帧只调用 3 次，且每个捕获帧的最终 Y 平面等于同一帧诊断 RGBA 的 R 通道。转换是测试替身，只验证管线，不代表一致。

### 1.4 跨端对 `bb856794..d9519f50` 的代码审查（代码审查，不是合入）

跨端同意 `d9519f50`：奇数输出宽高拒绝为 `PROGRAM_FRAME_ODD_DIMENSION`，与画布奇数用同一个码。

跨端提出与字幕导出相同的两点（均已按上节采纳）：
1. 不同意 `810b6fdc`：字幕断言先确认最终 YUV420 stage，实际比较却读 `preEncoderRgbaDiagnostic`（转 YUV 之前的诊断 RGBA），证明不了字幕留在最终节目帧里。
2. 导出每帧双次合成：诊断 RGBA 与最终 YUV420 不是同一次 `composePixels` 出来的。

跨端在 `d9519f50` 上从仓库根目录复跑并报告了结果（Linux：`studio_document` 131 通过、`studio_editor_ui` 96 通过、`studio_sdk` 带字体 143 通过、无字体 142 通过 1 失败 `S1_CAPTIONS_UNSUPPORTED`）；这不是合入，也不表示预览与导出已经一致。

## 2. 没有改变的事

- 没有改码率。剩余 H.264 差异来自产品默认 CRF 23，只记为当前有损编码的剩余差，**不记为允许范围内的量化**。
- 没有改设计 1.2 第 3 条。
- 无 `STUDIO_CAPTION_FONT`、工程也没有 `fontRefs` 时的 `S1_CAPTIONS_UNSUPPORTED` 仍是字体准入的诚实拒绝；设了字体后通过，不代表无字体工程已经能导出字幕。
- Web 的 wasm 合成器仍未接入这两个转换，不能写成六端已验证。

## 3. 测试（仓库根目录，Asia/Shanghai）

环境：`PATH=/workspace/toolchains/flutter/bin:$PATH`，`STUDIO_MEDIA_LIBRARY=<repo>/native/studio_media/build/libstudio_media.so`，`STUDIO_TEST_VIDEO=<repo>/artifacts/local-video/input.mp4`，`LD_LIBRARY_PATH=/workspace/toolchains/sqlite-3.54.1`。

新鲜实测（仅限 Linux；2026-12-17 Asia/Shanghai）：

| 包 | 命令 | 执行时间（Asia/Shanghai） | 结果 |
| --- | --- | --- | --- |
| studio_document | `dart test packages/studio_document/test/preview_export_consistency`（含新增 `s1_export_single_compose_per_frame_test.dart`） | 2026-12-17 17:58:34–17:58:48 CST | **132 通过** |
| studio_sdk（有字体） | `STUDIO_CAPTION_FONT=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf dart test packages/studio_sdk/test/preview_export_consistency` | 2026-12-17 约 17:58:50–18:00:28 CST | **143 通过** |
| studio_sdk（无字体） | `env -u STUDIO_CAPTION_FONT dart test packages/studio_sdk/test/preview_export_consistency` | 2026-12-17 约 18:00:30–18:02:06 CST | **142 通过，1 失败**：`s4_product_shell_wires_shaper_coverage_test.dart`「StudioWorkspace.exportVideo draws project captions into program frames」→ `S1_CAPTIONS_UNSUPPORTED`（无字体、工程无 `fontRefs` 的诚实拒绝；不是本次回归） |
| studio_editor_ui | `STUDIO_CAPTION_FONT=... flutter test packages/studio_editor_ui/test/preview_export_consistency packages/studio_editor_ui/test/caption_move_clip_ui_test.dart packages/studio_editor_ui/test/track_lock_ui_test.dart` | 2026-12-17 18:02:15–18:03:56 CST | **一致性套件 96 通过**；另外 2 项失败：`caption_move_clip_ui_test`、`track_lock_ui_test`（`Asset 'packages/material_ui/shaders/ink_sparkle.frag' not found` + tearDown `setSurfaceSize` 与未结束的 `tap` 冲突）。日志里没有 YUV420 字幕断言失败；这两项未跑到 `expectExportVideoDrawsProjectCaptions` 的平面比较。带字体的 `studio_sdk` 已覆盖同一 helper 的最终 YUV420 比较并通过。 |

预览与导出仍然不一致。合入前须其他 bot 复审。
