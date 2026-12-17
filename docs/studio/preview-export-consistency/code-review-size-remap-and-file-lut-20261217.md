# 等比放大/补黑边 + 文件 LUT 产品写入 · 编码送审与 Linux 实测（2026-12-17 Asia/Shanghai）

> 阶段：编码 + Linux 验证完成；d05025c7 已按字幕导出、跨端代码审查意见修订（见第 7 节），待复核后由啾啾核验入库。
> **不是合入授权，未推送。** 未改 `user_version=9` / 冻结测试 / `remainingAcceptance` / `LICENSE.core`。
> **预览与导出仍然不一致。** 结果仅限 Linux。

基线分支：`jiujiu/preview-export-consistency-v6-code-20261210`（规划 `e2405a44` 之后的编码提交）。

## 1. 改动范围

### 文档
- `docs/studio/preview-export-consistency/size-remap-enlarge-letterbox-consistency-plan-20261217.md`（四家补正落盘）
- `docs/studio/preview-export-consistency/file-lut-product-write-plan-20261217.md`（四家补正落盘）
- 本文件

### 产品代码
| 包 | 文件 | 内容 |
| --- | --- | --- |
| studio_document | `s2_file_lut.dart` | 收紧解析对齐 CubeLut3D；`validateS2FileLutCubeTextForWrite` |
| studio_document | `edit_algebra.dart` | `SetFileLut` / `RemoveFileLut`（视频轨锁拒 `FIELD_LOCKED`，音频锁不拦） |
| studio_document | `s1_offline_program_frame_export_io.dart` | 只读 `postRemapPreEncoderSamples` |
| studio_sdk | `studio_sdk.dart` | `setFileLut` / `removeFileLut` |
| studio_editor_ui | `professional_nle_adapter.dart` | `applySequenceFileLut` / `removeSequenceFileLut` |
| studio_editor_ui | `studio_desktop_shell_app.dart` | 最小入口 API（零新增 `dart:io`） |

### 新增测试
- `size_remap_enlarge_letterbox_matrix_20261217_test.dart`（M1–M8）
- `s2_file_lut_parse_tighten_20261217_test.dart`
- `set_file_lut_edit_20261217_test.dart`
- `file_lut_product_write_20261217_test.dart`（SDK）
- `file_lut_desktop_entry_20261217_test.dart`（editor_ui）

## 2. 既有 fixture 影响统计

仓库内 `.cube`：**48 / 48 OK**（无 1D、无非默认 DOMAIN、无超限尺寸、无多余列、无 NaN）。收紧后既有 LUT PEC 回归通过。

## 3. Linux 实测命令与结果

环境：
```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:${LD_LIBRARY_PATH:-}"
export STUDIO_MEDIA_LIBRARY="/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so"
```
（从仓库根目录执行）

| 套件 | 命令 | 结果 |
| --- | --- | --- |
| analyze document | `cd packages/studio_document && dart analyze lib` | 仅既有 warning/info，无 error |
| analyze sdk | `cd packages/studio_sdk && dart analyze lib` | 仅既有 warning/info，无 error |
| analyze editor 改动 | `dart analyze lib/studio_desktop_shell_app.dart lib/professional_nle_adapter.dart` | No issues found |
| document PEC | `dart test packages/studio_document/test/preview_export_consistency` | **155 passed** |
| sdk PEC（有字体） | `STUDIO_CAPTION_FONT=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf dart test packages/studio_sdk/test/preview_export_consistency` | **145 passed, 1 skipped** |
| sdk PEC（无字体） | `unset STUDIO_CAPTION_FONT; dart test ...` | **145 passed, 1 skipped** |
| editor_ui PEC | `flutter test packages/studio_editor_ui/test/preview_export_consistency` | **98 passed** |

新增切片单独结果：
- M1–M8 矩阵：**9/9 passed**
- LUT 解析收紧：**9/9 passed**
- SetFileLut 编辑代数：**5/5 passed**
- SDK 产品写入：**3/3 passed**
- 桌面最小入口：**2/2 passed**（含 `setLutPreset` 不写 effects）

## 4. CRF 23 / 无损 / ProRes 记录

| 场景 | 记录 |
| --- | --- |
| M2 无损 qp0 解码 vs 参考 | **0 差** |
| M7 放大默认 libx264（CRF23 默认）解码 vs postRemap | maxAbsDelta **Y/U/V = 1/0/0**（只记录，不结为允许量化） |
| 文件 LUT 产品导出默认 libx264 vs preEncoder | 按任务给定命令（未设 STUDIO_TEST_VIDEO，测试自生成纯红色 128x72 片段）：maxAbsDelta **Y/U/V = 0/0/0**；设 STUDIO_TEST_VIDEO 为细节丰富的 testsrc2 320x180 片段时复现跨端实测 **Y/U/V = 24/28/24**。原 d05025c7 只写 0/0/0，已按跨端意见补记 24/28/24（两者都只记录，不结为允许量化） |
| M8 ProRes | `codec_name=prores` `pix_fmt=yuv422p10le` — **继续记未一致** |

## 5. 平台与产品边界

- 仅 Linux 验证；不写成 macOS/Windows/iOS/Android/Web 已验证。
- Web 可用 `studio_editor_ui` 库**零新增** `dart:io`。
- 不升 `user_version=9`；`parameters.path` 不作存储。
- 通过本切片 **不等于** 预览与导出已经一致。

## 6. 请四家审查重点

1. `postRemapPreEncoderSamples` 命名与只读边界是否清楚。
2. `SetFileLut`/`RemoveFileLut` 锁定规则、替换语义、逆操作是否只走既有 effects 路径。
3. 解析收紧是否与跨端更正的事实一致。
4. 桌面入口是否足够「最小可达」、不抢美术控件方案。

## 7. d05025c7 代码审查意见修订（2026-12-17）

审查结论：美术设计、音频同意；字幕导出对产品代码同意，但对 SDK 测试提出 2 处补齐和 1 处建议；跨端对产品代码同意，要求更正第 4 节 CRF 23 数字，并赞同字幕导出的测试补齐点。本次全部采纳，只改测试与本文档，**未改产品代码**。

1. **监视器 vs encodeS1 真实像素对照**（`packages/studio_sdk/test/preview_export_consistency/file_lut_product_write_20261217_test.dart`）：原 `expect(preview, isNotNull)` 删除。现在取 `preview = await w.previewTimelineAt(Q.of(0))`，经 native RGBA->YUV420 与 `preview_pixels`（`max_long_edge=0`）显示转换，与 `yuvCap`（`preEncoderSamples`）经同一 `preview_pixels`（`max_long_edge=0`）转换后的像素逐像素 `orderedEquals` 断言 0 差；另加产品监视器等价路径（`S1ProgramCompositor.composeProgramYuv420` -> `preview_pixels`）与 `yuvCap` 显示像素 0 差断言。说明：`previewTimelineAt` 返回的是 LUT 之后、RGBA->YUV420 之前的节目 RGBA；直接拿它与显示转换后的 `yuvCap` 比，实测 maxDiff=3（色度子采样的显示转换差，监视器注释亦说明此差异是预期的），所以对照放在同一套显示转换之后。无损 `-qp 0` 往返 0 差与默认 CRF 23 实测记录保留。
2. **新增 `setFileLut` + 工程字幕端到端用例**：经 `w.setFileLut` 写入全绿 3D LUT（`_greenCube`），经 `SetCaptions` 叠加工程字幕 `WWWWWW`，用 `STUDIO_CAPTION_FONT` 字体构建字幕覆盖。分别导出 LUT+字幕、LUT 无字幕、无 LUT+字幕、无 LUT 无字幕四组，在 `preEncoderRgbaDiagnostic` 上区分字幕像素与背景像素：字幕像素 2484 个，全部与无 LUT 时字幕颜色一致（白色填充 2484），即字幕颜色不被 LUT 改写；背景像素 6732 个，全部被 LUT 改为纯绿 `(0,255,0)` 且与无 LUT 背景不同。监视器等价显示帧与 encodeS1 最终帧经 `preview_pixels` 对照 0 差。未设 `STUDIO_CAPTION_FONT` 时，同一用例断言 `setFileLut` + 字幕导出诚实拒绝 `S1_CAPTIONS_UNSUPPORTED`，无字体运行不破坏。设 STUDIO_TEST_VIDEO=testsrc2 时同样通过（字幕像素 6210，背景 51390 全部被 LUT 改写）。
3. **去掉锁轨静默吞异常**：删除 `SetTrackState` 外的 `try { ... } catch (_) { return; }`，并断言视频轨 `locked == true` 后才检查 `FIELD_LOCKED`。演示工程原本没有音频轨，原 `if (audio != null)` 会跳过音频锁断言；现在先用 `AddTrack` 加一条空音频轨，锁定后断言 `setFileLut` 仍成功写入。
4. **更正第 4 节 CRF 23 记录**：见第 4 节。本轮带指定 native 库 `native/studio_media/build/libstudio_media.so` 重跑：任务给定命令输出 `file-LUT product CRF23(default) maxAbsDelta Y/U/V=0/0/0 (recorded only)`；同一命令加 `STUDIO_TEST_VIDEO`（testsrc2 320x180）输出 `Y/U/V=24/28/24`，与跨端实测一致。差异来自源片段内容，不是 native 库。

### 本轮 Linux 实测（仅限 Linux；预览与导出仍然不一致）

环境同第 3 节（`STUDIO_MEDIA_LIBRARY=/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so`），从仓库根目录执行。

| 项目 | 结果 |
| --- | --- |
| `dart analyze packages/studio_sdk/test/preview_export_consistency/file_lut_product_write_20261217_test.dart` | 0 error（6 条 info：2 条既有 unnecessary_import，4 条 unnecessary_brace_in_string_interps） |
| `file_lut_product_write_20261217_test.dart`（有 `STUDIO_CAPTION_FONT`） | **4/4 passed** |
| `file_lut_product_write_20261217_test.dart`（无 `STUDIO_CAPTION_FONT`） | **4/4 passed** |
| `studio_sdk` PEC 全量（有 `STUDIO_CAPTION_FONT`） | **146 passed, 1 skipped** |
| `studio_sdk` PEC 全量（无 `STUDIO_CAPTION_FONT`） | **146 passed, 1 skipped** |
