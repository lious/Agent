# studio_sdk preview_export_consistency：两项失败定性（2026-12-11 Asia/Shanghai）

工作树 `jiujiu/preview-export-consistency-v6-code-20261210` @ 调查起点 `4b02be5a`。不宣称预览与导出一致。未推送。

## 1. `S1_CAPTIONS_UNSUPPORTED`（`s4_product_shell_wires_shaper_coverage_test`）

### 现象
`StudioWorkspace.exportVideo draws project captions into program frames` 在未设置 `STUDIO_CAPTION_FONT`、工程无 `fontRefs` 时抛出 `S1_CAPTIONS_UNSUPPORTED`（`S1ProgramCompositor.admitS1` → `composePixels` → `encodeS1ProgramFrameSequence`）。

### 原因（代码事实）
- `_exportVideo` 用 `coverageForCaptionFromProjectFontRefs`；无可用 fontRefs 时，仅在存在 `STUDIO_CAPTION_FONT` 且工程没有 fontRefs 时回退 demo 字体。
- 本用例：`openDemo` + `SetCaptions`，不写入 `fontRefs`，也不设置 `STUDIO_CAPTION_FONT` → `encodeCoverage == null` → `admitS1` 诚实拒绝。
- 设置 `STUDIO_CAPTION_FONT=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf` 后，同一用例在 HEAD 通过（字幕画进 program-rgba diagnostic）。

### 是否本次 YUV420 节目帧改动引入
**否。** 在 YUV420 产品编码起点之前的提交上复现相同失败：
- `e956c291`（`bb856794` 父提交，YUV420 Task 1 之前）：无字体环境 → 同码 `S1_CAPTIONS_UNSUPPORTED`。
- `307a9533`（本分支中途）：同上。
- HEAD `4b02be5a`：无字体失败；有字体通过。

因此不是最终 YUV420 / 色彩标注 / letterbox 回归。属于字幕导出字体准入与测试环境约定缺口（工程无 fontRefs 时依赖 demo 环境变量）。按已审分工与「改法需字幕方案 / 不改产品码」约束：**不改产品代码**；不放宽断言；不把该失败记成 YUV420 引入。

### 复跑注意
从仓库根目录跑该用例时，若要走「无 fontRefs 的 demo 回退」路径，需设置 `STUDIO_CAPTION_FONT`。未设置时的失败是预期诚实拒绝，不是静默丢字幕。

## 2. `gain_keyframes` PCM 不一致（整套失败、单跑通过）

### 现象
- 单独：`task13_program_audio_pcm_matrix_test.dart --name gain_keyframes` → `EQUAL`。
- 整目录默认并发：`DIFF`，`previewBytes=exportBytes=384000`，`firstFloat=2`，`differing≈95998`（与父代理独立复跑一致）。
- `--concurrency=1` 跑含音频导出的多文件子集 → 全部通过。

### 原因（代码事实）
测试用 `_captureExportProgramPcm` / `captureExportProgramPcm` 轮询**共享** `Directory.systemTemp` 下新建的 `studio-offline-audio-*/mix.f32`，并按 `expectedSamples*8` 选 `sizedMatch`。`dart test` 默认多文件并发时，其他用例的导出也会创建同前缀、同长度（常见 48000×8）的 `mix.f32`，后写入的 peer 会覆盖 `sizedMatch`，误把别的导出 PCM 当成本用例的 export 侧。

这是**测试捕获互相干扰**，不是产品 `gain_keyframes` 音频路径不稳定：单跑与 concurrency=1 下 preview↔export 字节相等。

### 修正（测试侧，TDD）
- 新增隔离用例 `capture_export_program_pcm_isolation_test.dart`（先红：peer decoy 抢到 sizedMatch；再绿）。
- `capture_export_program_pcm.dart`：在捕获窗口用 `IOOverrides.runZoned` + 私有 `systemTemp`，使 action 内的 `studio-offline-audio-*` 与 poller 都看不到 peer 目录。
- `task13_program_audio_pcm_matrix_test.dart` 改用该 helper。
- **未改产品音频路径，未放宽 PCM 相等断言。**

## 3. 仍未完成（与本两项无关的既有缺口）
- 预览与导出仍不一致；产品 H.264 相对最终 YUV420 节目帧仍有残余差（见 `yuv420-product-gap-retest-20261211.md` / color-tag 后证据）。
- 宽高比不同补黑边、等比放大单独记账。
- 不宣称一致；不合入；不推送。

## 4. 修正后重跑（仓库根目录，Asia/Shanghai）

环境：
- `STUDIO_MEDIA_LIBRARY=.../native/studio_media/build/libstudio_media.so`
- `STUDIO_TEST_VIDEO=.../artifacts/local-video/input.mp4`
- `STUDIO_CAPTION_FONT=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf`（字幕用例无 fontRefs 时的 demo 回退；**不设则字幕项仍会 `S1_CAPTIONS_UNSUPPORTED`，见 §1**）
- `LD_LIBRARY_PATH` 含 sqlite toolchain

| 包 | 命令 | 结果 |
| --- | --- | --- |
| studio_document | `dart test packages/studio_document/test/preview_export_consistency` | **130 通过** |
| studio_sdk | `dart test packages/studio_sdk/test/preview_export_consistency` | **143 通过**（含新增 isolation 1 项；`gain_keyframes` EQUAL；字幕项在设字体后通过） |
| studio_editor_ui | `flutter test packages/studio_editor_ui/test/preview_export_consistency` | **96 通过** |

未推送。合入前须其他 bot 审代码。不宣称预览与导出一致。
