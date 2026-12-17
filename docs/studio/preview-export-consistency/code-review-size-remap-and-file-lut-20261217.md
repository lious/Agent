# 等比放大/补黑边 + 文件 LUT 产品写入 · 编码送审与 Linux 实测（2026-12-17 Asia/Shanghai）

> 阶段：编码 + Linux 验证完成，待四家代码审查后由啾啾核验入库。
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
| 文件 LUT 产品导出默认 libx264 vs preEncoder | maxAbsDelta **Y/U/V = 0/0/0**（该样本；只记录） |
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
