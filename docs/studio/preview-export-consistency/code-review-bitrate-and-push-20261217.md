# H.264 视频码率档 CRF（G1）+ ProRes 口径（G4）+ push 转场合成（G2）· 编码送审与 Linux 实测（2026-12-17 Asia/Shanghai）

> 阶段：编码 + Linux 验证完成；规划 `aa294642` 四家全票通过后的实现切片，待四家代码互审后由啾啾核验入库。
> **不是合入授权，未推送。** 未改 `user_version=9` / 冻结测试 / `remainingAcceptance` / `LICENSE.core`。
> **预览与导出仍然不一致。** 结果仅限 Linux；Web wasm 的 `libstudio_media` **未**重建。

基线：`aa294642`（规划）/ 工程基线 `74c9a490`。分支：`jiujiu/pec-bitrate-and-push-transition-20261217`。工作区：`/workspace/studio-preview-export-consistency-v6-code`。

## 1. 改动范围

### 文档
- `docs/studio/preview-export-consistency/video-bitrate-tier-and-prores-policy-plan-20261217.md`（编码阶段落实审查：custom CRF **1–51**，因 main+crf0 失败）
- `docs/studio/preview-export-consistency/push-transition-compositor-plan-20261217.md`（规划，本切片未再改）
- 本文件

### 产品代码

| 包 | 文件 | 内容 |
| --- | --- | --- |
| studio_interchange | `export_parameter_options.dart` + `pubspec.yaml` | `customVideoCrf`；`resolveH264CrfFromVideoBitrateTier` / `requireH264VideoBitrateTierForPreset`；依赖 `studio_contracts` |
| studio_document | `s1_offline_program_frame_export_io.dart` | H.264 按档写 `-crf`；receipt `h264Crf` / `videoBitrateTierApplied`；null 档省略 `-crf` |
| studio_document | `push_transition.dart`（新） | 效果类型、`roundHalfEven`、`pushEvenDisplacement`（与 C++ 对 `.5` 半值一致） |
| studio_document | `edit_algebra.dart` / `local_admission.dart` / `definition_fingerprint.dart` / `s2_program_effects.dart` / `luma_wipe.dart` | Set/RemovePush、准入、指纹 allowlist、requiredFeature |
| studio_document | `timeline_graph.dart` | `TimelineVideoPoint.push` / sample / 导出配方 |
| studio_document | `s5_video_track_stack.dart` | 逐轨副本过滤非本轨 push（dissolve 多轨行为不动） |
| studio_media | `studio_media_io.dart` | 预览配方传递 push 参数 |
| studio_sdk | `studio_sdk.dart` | `setPushTransition` / `removePushTransition`；预览与导出配方传递 push |
| studio_editor_ui | `studio_editor_ui.dart` / `professional_workbench_panels.dart` | Custom CRF 输入框；档位文案；**零新增** `dart:io`（既有 import 未新增） |
| native | `studio_media.cpp` | `render_push_frame` + 配方解析 + `pushTransitionCpuV1`；`2*round_half_even(p*W/2)` |

`s1_offline_program_frame_export_stub.dart` 签名未变（`ExportOutputSelection` 已含档位字段；push 走时间线/原生合成，不经 stub 签名）；Web 路径仍诚实拒绝 / override，无新增 `dart:io`。

### 新增 / 更新测试
- `packages/studio_interchange/test/video_bitrate_tier_crf_20261217_test.dart`（12）
- `packages/studio_document/test/preview_export_consistency/video_bitrate_tier_h264_crf_20261217_test.dart`（G1 SEI + qp0 + 拒绝）
- `packages/studio_document/test/preview_export_consistency/prores_encoder_format_record_20261217_test.dart`（G4）
- `packages/studio_document/test/preview_export_consistency/push_transition_math_20261217_test.dart`（5）
- `packages/studio_sdk/test/preview_export_consistency/push_transition_compositor_20261217_test.dart`（4：四向 / 字幕 / 拒绝 / 无音频淡化）
- `packages/studio_editor_ui/test/preview_export_consistency/task13_s1_h264_bitrate_status_test.dart`（更新：档位已接线，非 label-only）

## 2. Linux 实测命令与结果

环境（Asia/Shanghai）：
```bash
export PATH="/workspace/toolchains/flutter/bin:$PATH"
export LD_LIBRARY_PATH="/workspace/toolchains/sqlite-3.54.1:${LD_LIBRARY_PATH:-}"
export STUDIO_MEDIA_LIBRARY="/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so"
# 有字幕路径另加：
# export STUDIO_CAPTION_FONT=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf
```

`libstudio_media.so`：本工作区 `native/studio_media` 经 NDK 脚本本地重建（mtime 2026-12-17 20:24 Asia/Shanghai，553456 bytes）。**仅 Linux**；Web wasm **未**重建。

| 套件 | 命令 | 结果 |
| --- | --- | --- |
| analyze | `dart analyze packages/studio_interchange/lib packages/studio_document/lib packages/studio_sdk/lib packages/studio_editor_ui/lib` | **0 error**（既有 warning/info；exit 2 仅因 warning） |
| interchange 全量 | `dart test packages/studio_interchange/test` | **581 passed** |
| document PEC | `dart test packages/studio_document/test/preview_export_consistency` | **165 passed** |
| sdk PEC（有字体） | `STUDIO_CAPTION_FONT=... dart test packages/studio_sdk/test/preview_export_consistency` | **150 passed, 1 skipped** |
| sdk 无字体专项 | `unset STUDIO_CAPTION_FONT`；push compositor + `file_lut_product_write_20261217_test.dart` | **8 passed**（含 push 无字体 `S1_CAPTIONS_UNSUPPORTED`；file-LUT CRF23 记录 Y/U/V=0/0/0） |
| editor_ui PEC | `flutter test packages/studio_editor_ui/test/preview_export_consistency` | **98 passed** |

新增切片单独结果：
- interchange CRF 解析 / 拒绝：**12/12 passed**
- G1 H.264 CRF 编码 SEI + qp0 + 拒绝：与 document PEC 一并绿
- G4 ProRes 记录：**1/1 passed**
- push 数学（含 `.5` 半值）：**5/5 passed**
- push 合成器四向 + 字幕 + 拒绝 + 无音频：**4/4 passed**（有字体与无字体字幕分支均覆盖）
- task13 码率状态文案更新：**2/2 passed**

## 3. G1 实测摘要（H.264 CRF）

| 档位 | 显式 `-crf` | SEI `crf=`（ffprobe/字节读回） | receipt `h264Crf` |
| --- | --- | --- | --- |
| `null`（Unset） | 省略 | 缺省或 `23`/`23.0`（接受） | `default-23`；`videoBitrateTierApplied=false` |
| `recommended` | 23 | `23.0` | `23` |
| `lower` | 28 | `28.0` | `28` |
| `higher` | 18 | `18.0` | `18` |
| `custom` 12 / 1 / 51 | 12 / 1 / 51 | `12.0` / `1.0` / `51.0` | `12` / `1` / `51` |

**CRF 1–51 原因（本机实测）**：`ffmpeg -c:v libx264 -preset veryfast -profile:v main -crf 0` → `main profile doesn't support lossless`。不绕过 `-profile:v main`，故 custom 合法范围为 **1–51**；`0` / `-1` / `52` / 缺值 / 非 custom 带 `customVideoCrf` → `S1_VIDEO_BITRATE_CUSTOM_INVALID`；ProRes/WebM 非 null 档 → `S1_VIDEO_BITRATE_TIER_PRESET_UNSUPPORTED`；拒绝时目标路径无新文件。

档位 vs 预编码 YUV420 **maxAbs Y/U/V**（只记录，不结为允许量化）：

```
G1 CRF delta table (maxAbs Y/U/V):
  null:        Y/U/V = 21/0/0
  recommended: Y/U/V = 21/0/0
  lower:       Y/U/V = 28/0/0
  higher:      Y/U/V = 17/0/0
  qp0 无损列:  Y/U/V = 0/0/0
```

## 4. G4 实测摘要（ProRes P-A）

- `ffprobe`：`codec_name=prores`，`pix_fmt=yuv422p10le`
- 预编码 YUV420 样本已记录；**不宣称**与 8-bit 4:2:0 监视器一致
- 成片解码→yuv420p vs 预编码 maxAbs **Y/U/V = 0/1/1**（只记录）
- **继续记：ProRes 未一致**

## 5. G2 实测摘要（push 转场）

- 效果：`studio.fx/pushTransition@1.0.0` / `studio.craft.push-transition.v1`（**不是** `Transition.kind`）
- 偶数像素位移：`2 * round_half_even(p * extent / 2)`；Dart 与 C++ 对 `.5` 半值一致（数学测 5/5）
- 四方向（默认 `left`）：`left`/`right`/`up`/`down` 中点位移 **64**（W=128）；监视器 `preview_pixels` vs `encodeS1` 预编码 YUV420 **0 差**；`qp 0` **0/0/0**
- 有 `STUDIO_CAPTION_FONT`：push 在 LUT 与 S4 字幕之前，字幕不随推镜移动，监视器 0 差
- 无 `STUDIO_CAPTION_FONT`：诚实拒绝 `S1_CAPTIONS_UNSUPPORTED`
- 非法 direction → `UNSUPPORTED_EDIT_TECHNIQUE`；`transitions` 内 `kind: "push"` → `S2_TRANSITION_KIND_UNSUPPORTED`
- 多轨：逐轨副本过滤非本轨 push；dissolve 现有多轨行为未改
- push **不**附带音频淡化（与无 push 同工程音频对照通过）

## 6. 平台与产品边界

- 仅 Linux 验证；不写成 macOS / Windows / iOS / Android / Web 已验证。
- `studio_interchange` / Web stub / editor_ui 产品库路径：**零新增** `dart:io`（editor_ui 既有 `dart:io` import 未新增）。
- 本工作区已重建 `libstudio_media.so`；**Web wasm 未重建**。
- 不升 `user_version=9`；不改冻结测试 / `remainingAcceptance` / `LICENSE.core`。
- 通过本切片 **不等于** 预览与导出已经一致。
- **未推送**；未碰共享检出 `/workspace/agent-foundation-20261125`。

## 7. 请四家审查重点

1. G1：null 省略 `-crf` 的字节兼容；SEI `crf=` 读回；custom 1–51 与拒绝码；UI 仅 Custom 显示 CRF 框。
2. G4：只记录 `yuv422p10le` + 预编码 0 差口径，不把 ProRes 标成一致。
3. G2：偶数位移与 C++ 半值一致；四向 0 差 / qp0；字幕前后顺序；`transitions.kind=push` 仍拒；多轨过滤不动 dissolve；无音频淡化。
4. 指纹 / 准入 / `requiredFeatures` 是否过宽或过窄。
5. 边界声明是否诚实（Linux-only、wasm 未重建、预览≠导出）。
