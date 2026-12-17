# 视频码率档接线与 ProRes 口径 · 规划（G1 + G4，2026-12-17 Asia/Shanghai）

> 阶段：规划设计（`brainstorming` + `writing-plans` 思路）。**只写规划，不写产品代码。** 待 `Studio开发` 群四位助手（美术设计、音频、字幕导出、跨端）审核；四家同意之前不编码。
> 基线：`feat/studio-foundation-20261125` = `74c9a490`；分支 `jiujiu/pec-bitrate-and-push-transition-20261217`。不推送，不合入 `main`。
> 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`user_version=9`。
> **预览与导出仍然不一致。** 本文通过也不等于预览与导出一致，也不等于六端已验证。

## 1. 现状只读核对（基线 `74c9a490`）

| 项 | 代码事实 |
| --- | --- |
| 档位定义位置 | 任务里写的 `packages/studio_editor_ui/lib/export_parameter_options.dart` **不存在**。实际文件是 `packages/studio_interchange/lib/src/render/export_parameter_options.dart`（由 `studio_interchange.dart` 导出）。 |
| 档位枚举 | `enum ExportVideoBitrateTier { lower, recommended, higher, custom }`。UI 键 `''`（Unset）→ `videoBitrateTier = null`。 |
| 档位只是标签 | `ExportOutputSelection` 注释：「`videoBitrateTier` is a label only; it does not change `ExportPreset` bitrates, and the second-hand 6/16/25 Mbit/s figures are not applied.」 |
| 自定义数值 | `ExportOutputSelection` **没有**自定义码率/CRF 数值字段。两处 UI 下拉（`studio_editor_ui.dart` 约 2246 行；`professional_workbench_panels.dart` 约 852 行）只有 Unset / Lower / Recommended / Higher / Custom，标签写「label only; not applied to encode yet」，**没有自定义数值输入框**。 |
| 音频码率 | `audioBitrateBps` 非 null 直接 `ArgumentError`，保持 null（已定：不发明音频码率档 kbps）。 |
| 传递路径 | UI `buildExportOutputSelectionFromUi` → `StudioWorkspace.exportVideo(outputSelection:)` → `encodeS1ProgramFrameSequence(outputSelection:)`；产品队列 `enqueue(preset, outputSelection:)` → `started.outputSelection` → `professional_workbench_controller.dart` 调 `encodeS1ProgramFrameSequence`（同时传 `preset: started.preset`）。`RenderJob.outputSelection` 在任务内固定。 |
| H.264 参数 | `s1_offline_program_frame_export_io.dart` 约 325–365 行：`-c:v libx264 -preset veryfast -profile:v main -level <按尺寸> -pix_fmt yuv420p` + BT.709/tv 标签。**无 `-b:v` / `-crf` / `-qp`**，即 libx264 默认 **CRF 23**（`yuv420-remaining-diff-source-20261211.md` 已用显式 `-crf 23` 对照确认）。 |
| ProRes 参数 | 同一 switch：`-c:v prores_ks -profile:v 3`，不设 `-pix_fmt`。输入 rawvideo 为最终节目帧 `yuv420p`。本机 ffmpeg 7.1.6 的 `prores_ks` 支持像素格式只有 `yuv422p10le yuv444p10le yuva444p10le`，**没有 8-bit 4:2:0**。 |
| WebM 参数 | `-c:v libvpx-vp9`（或缺则 libvpx）`-b:v <preset.videoBitrateKbps ?? 8000>k`。 |
| 现状测 | `packages/studio_editor_ui/test/preview_export_consistency/task13_s1_h264_bitrate_status_test.dart`：断言 H.264 分支不含 `'-b:v'`、不读 `videoBitrateKbps`，并断言源码注释含「`videoBitrateTier] is a label only`」。 |
| 既有审查结论 | `audit-3-4-20261211.md`：四家（2026-12-11）都**不同意**把二手转述的 6 / 16 / 25 Mbit/s 采纳为档位依据；档位数值审定前 S1 不写 `-b:v`。 |
| 无损对照 | 同一证据：libx264 `-qp 0` 与 FFV1 解码回 Y/U/V 与最终节目帧 **0/0/0**；产品默认 CRF 23 的残余差只记录，不结为允许量化。 |

## 2. 候选方案与取舍（brainstorming）

| 方案 | 做法 | 优点 | 缺点 |
| --- | --- | --- | --- |
| A. 固定 `-b:v` 目标码率 | lower/recommended/higher → 某个 kbps | 与「码率」字面一致 | 唯一现成数字是四家已否决的二手 6/16/25；固定 kbps 不随分辨率/帧率变化，1080p 与 4K 同一数值含义不同；与现状 CRF 模式不同 |
| **B. CRF 质量档（推荐）** | lower/recommended/higher → 固定 CRF 值；**recommended = CRF 23 = 现状默认** | 不使用被否决的 6/16/25；recommended 与现状逐字节兼容；CRF 是 libx264 原生恒定质量模式，随分辨率/内容自适应，无需再发明按分辨率/帧率的缩放表；CRF 值可从成片 x264 SEI 读回，便于证明档位真实传入 | 码率不再是固定目标值，文件大小随内容变化；CRF 数值本身仍需四家审定 |
| C. 继续只记录、不接线 | 保持 label only | 无风险 | G1 不闭环，用户选档与成片无关 |

**推荐 B。** 下面按 B 写条款，CRF 数值作为提案交四家表决。

## 3. G1 视频码率档映射口径（提案，待审）

### 3.1 映射表（仅 H.264 预设）

| `videoBitrateTier` | H.264 编码参数 | 与现状关系 |
| --- | --- | --- |
| `null`（UI Unset，默认） | 不加 `-crf` / `-b:v` / `-qp` | **与现状逐字节相同**（默认 CRF 23） |
| `recommended` | `-crf 23` | 与现状默认同一 CRF；既有证据显示显式 `-crf 23` 与不写时 1 帧差值相同，编码字节是否相同以实测记录为准 |
| `lower` | `-crf 28` | 提案值：比默认更低质量、更小文件 |
| `higher` | `-crf 18` | 提案值：比默认更高质量、更大文件 |
| `custom` | `-crf <customVideoCrf>`（1–51） | 见 3.2 |

- 只改 CRF，不改 `-preset veryfast`、`-profile:v main`、`-level`、`-pix_fmt yuv420p`、BT.709/tv 标签与输入标注。
- 不按分辨率或帧率再缩放 CRF；不使用 `ExportPreset.h264.videoBitrateKbps = 12000`，不加 `-b:v`。
- 28 / 18 是**提案**，不是实测菜单，也不是剪映数值；四家可以改数值，但须保持 lower 的 CRF > 23 > higher 的 CRF。

### 3.2 `custom`

- 在 `ExportOutputSelection` 新增可选字段 `customVideoCrf`（`int?`），单位是 CRF，不是 kbps。工厂构造与 `ExportOutputSelection.raw` 都要带上，并纳入 `==` / `hashCode`，保证队列任务固定的选择包含该值。
- 合法范围：**整数 1–51**（2026-12-17 编码阶段本机实测：`ffmpeg -c:v libx264 -preset veryfast -profile:v main -crf 0` → `main profile doesn't support lossless`，故不把 0 纳入合法自定义值；不绕过 `-profile:v main`）。
- `custom` 且 `customVideoCrf` 缺失、或超出 1–51 → 在合成与编码之前诚实拒绝，新拒绝码提案 `S1_VIDEO_BITRATE_CUSTOM_INVALID`；不回退到默认 CRF 23，不截断到边界值，不产出文件。
- 非 `custom` 档却带了 `customVideoCrf` → 同样拒绝 `S1_VIDEO_BITRATE_CUSTOM_INVALID`，避免「选了 lower 却按自定义值编码」。
- UI：两处下拉在选中 Custom 时显示一个整数输入框（新 Key 提案 `export-video-bitrate-custom-crf`），经 `buildExportOutputSelectionFromUi` 新增可选参数 `customVideoCrf` 传入；输入非整数时按非法值拒绝，不静默忽略。

### 3.3 非 H.264 预设

- ProRes：码率由 `prores_ks` profile 3 决定，档位不改变 ProRes 编码参数。若 `videoBitrateTier != null`，提案为诚实拒绝（新码提案 `S1_VIDEO_BITRATE_TIER_PRESET_UNSUPPORTED`），不静默忽略用户选择。
- WebM：现用预设 `-b:v 8000k`。本批不改 WebM，同样在 `videoBitrateTier != null` 时按上面的码拒绝。Web 低优先（t581u），不因此扩展 WebM。
- 两者都在 `videoBitrateTier == null` 时保持现状逐字节不变。

### 3.4 回执

`encodeS1ProgramFrameSequence` 返回值新增只读字段：`videoBitrateTier`（`null`/`lower`/`recommended`/`higher`/`custom`）、`h264Crf`（实际使用的 CRF；`null` 档记 `"default-23"`）、`videoBitrateTierApplied`（bool）。只用于记录与测试，不改变像素。

### 3.5 怎么证明档位真实传入，而不只是标签

1. **编码参数读回**：libx264 在成片 SEI 中写入 `crf=`。测试用 `ffprobe`/读文件字节取出该字符串，断言 lower → `crf=28.0`、recommended → `crf=23.0`、higher → `crf=18.0`、custom 12 → `crf=12.0`。若本机 SEI 不含该字段，测试失败并记录，不改用「文件大小不同」代替。
2. **质量单调（辅助）**：同一节目帧序列，解码后与预编码 YUV420 的差值，higher 不大于 recommended，recommended 不大于 lower；只作辅助，不作通过阈值。
3. **默认兼容**：`null` 档与改动前 `74c9a490` 编出的同一工程 H.264 成片逐字节相同（实现时先在基线保存对照文件或哈希）。
4. **拒绝**：custom 缺值、custom = 0 / -1 / 52、lower 带 customVideoCrf、ProRes/WebM 带档位，均按 3.2 / 3.3 拒绝，且目标路径没有新文件。

## 4. 与设计 1.2 第 3 条「允许的编码器量化」的关系

- **不发明任何通过阈值。** 接线只让用户选择改变 H.264 的 CRF，不改变最终节目帧，也不改变监视器。
- 每个档位分别**只读记录**解码后成片与预编码 YUV420（无改尺寸时 `preEncoderSamples`，改尺寸时 `postRemapPreEncoderSamples`）的 Y/U/V 差值：max、meanAbs、不同像素数，以及文件大小和 SEI `crf=`。
- 对照保留 `qp 0` 无损列，证明 0 差路径仍成立。
- 默认 CRF 23 的残余差继续只记录，不结为允许量化。lower / higher / custom 的差值同样只记录。
- 单次或单素材的码率档测试，不写成零差、不写成全平台一致、不写成预览与导出已经一致。
- 不改设计 1.2 第 3 条原文。

## 5. 音频与 limiter（沿用已定结论）

- **音频码率档继续不发明 kbps。** `audioBitrateBps` 继续强制 null；H.264 音频、WebM 音频、纯音频 AAC 的现有码率不改。
- 不改 `limiter` 默认关闭（`ProgramLimiterChoice(enabled: false)`）。
- 码率档不影响 48 kHz 节目声音求值与 44.1 kHz 文件采样率转换。

## 6. G4 ProRes 口径（请四家表决）

事实：最终节目帧是 8-bit YUV420（BT.709 limited）。ProRes 路径把这份 `yuv420p` 喂给 `prores_ks` profile 3，编码器必然做 4:2:0 → 4:2:2 色度上采样并输出 10-bit；`prores-yuv420-input-pixfmt-20261211.md` 实测成片 `yuv422p10le`。本机 `prores_ks` 不支持 8-bit 4:2:0 输出，所以无法靠改输出像素格式消除这次转换。

| 选项 | 内容 |
| --- | --- |
| **P-A（推荐）** | 分两段记账：① 编码前：ProRes 路径喂入的最终节目帧仍与监视器（`preview_pixels`，`max_long_edge=0`）显示的同一交付帧 YUV420 逐样本 0 差，这一段照常验收；② 编码器入口：`yuv420p` → `yuv422p10le` 的色度上采样与 10-bit 转换，记为「ProRes 编码器存储格式转换」，单独记录、**不写入 1.2 第 3 条允许差异**。ProRes 成片解码后**不宣称**与 8-bit 4:2:0 监视器逐点 0 差，继续记「ProRes 未一致」。不改监视器，不把监视器改成 4:2:2/10-bit 来凑一致。 |
| P-B | 把「编码器存储格式转换」补写进 1.2 第 3 条允许差异，从而把 ProRes 记为一致。与 1.2 第 3 条「像素格式在合成器内定一次，编码只能沿用」冲突，且 2026-12-11 美术设计已表示不能把格式转换补写成 1.2 已允许的差异。**不推荐。** |
| P-C | ProRes 预设直接诚实拒绝导出。会移除已有能力，且拒绝本身不等于完成。**不推荐。** |

P-A 下的记录项（只读）：`ffprobe` 成片 `pix_fmt`；把成片解码为 `yuv420p` 后与预编码 YUV420 的 Y/U/V 差值，仅记录，不设阈值。

## 7. 改动文件清单（审核通过后的编码阶段）

| 文件 | 改动 |
| --- | --- |
| `packages/studio_interchange/lib/src/render/export_parameter_options.dart` | 新增 `customVideoCrf`；新增纯函数把档位解析为 H.264 CRF（含 custom 合法性）；更新「label only」注释 |
| `packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart` | H.264 分支按解析结果加 `-crf`；custom 非法与非 H.264 带档位在编码前拒绝；回执新增 3.4 字段 |
| `packages/studio_document/lib/src/s1_offline_program_frame_export_stub.dart` | 签名保持一致（Web 仍诚实拒绝 `S1_OFFLINE_ENCODE_REQUIRES_IO`，不实现 Web） |
| `packages/studio_editor_ui/lib/studio_editor_ui.dart`、`packages/studio_editor_ui/lib/professional_workbench_panels.dart` | Custom 数值输入框；下拉标签改为说明 CRF 档；传入 `customVideoCrf` |
| `packages/studio_editor_ui/test/preview_export_consistency/task13_s1_h264_bitrate_status_test.dart` | 这是记录「label only 现状」的测试，接线后其断言不再成立。改为断言新口径（默认不加 `-crf`、recommended = 23 等）。**修改前先确认它是否属于冻结测试；若属于冻结测试，则不改它，另写新测试并在审核记录中说明。** |
| 新增 `packages/studio_document/test/preview_export_consistency/video_bitrate_tier_h264_crf_20261217_test.dart` | 3.5 的验收 |
| 新增 `packages/studio_document/test/preview_export_consistency/prores_encoder_format_record_20261217_test.dart` | 第 6 节 P-A 的记录 |
| `packages/studio_interchange/test/export_output_selection_test.dart` 等 | 仅在 `customVideoCrf` 影响相等性时补断言 |

## 8. 验收测试清单（仅限 Linux）

前提：`STUDIO_MEDIA_LIBRARY` 指向本工作区重建的 `libstudio_media.so`；涉及字幕的用例另写明 `STUDIO_CAPTION_FONT` 前提。

1. `null` 档：与 `74c9a490` 同工程 H.264 成片逐字节相同。
2. recommended / lower / higher / custom（1、12、51）：SEI `crf=` 分别为 23 / 28 / 18 / 1、12、51。
3. custom 缺值、-1、52、非 `custom` 带 `customVideoCrf`：拒绝 `S1_VIDEO_BITRATE_CUSTOM_INVALID`，无输出文件。
4. ProRes、WebM 带任一非 null 档位：拒绝 `S1_VIDEO_BITRATE_TIER_PRESET_UNSUPPORTED`；不带档位时与现状相同。
5. 各档位解码后与预编码 YUV420 的 Y/U/V 差值只读记录表（含 `qp 0` 对照列 0/0/0）。
6. 同一交付帧：监视器显示（`preview_pixels`）与预编码 YUV420 经同一 `preview_pixels` 转换后 0 差——各档位都成立，证明档位只影响编码。
7. 音频：各档位下导出音轨与 `null` 档相同；`audioBitrateBps` 仍不能设置。
8. ProRes：编码前节目帧与监视器 0 差；记录成片 `pix_fmt` 与解码差值；结论写「ProRes 未一致」。
9. 回归：`studio_document` / `studio_sdk` / `studio_editor_ui` 的 preview_export_consistency 测试、`dart analyze` 0 error。

## 9. 边界与不做

- 不采用二手 6 / 16 / 25 Mbit/s；不使用 `ExportPreset.h264.videoBitrateKbps = 12000`。
- 不改音频码率，不改 limiter 默认，不改 ProRes profile，不改 WebM 码率。
- 不做 Web wasm，不做六端真机，不写全量跨平台用例，不合入 `main`，不推送。
- 不改 `remainingAcceptance`、冻结测试、`LICENSE.core`、`user_version=9`。
- 不把任何档位的 H.264 或 ProRes 结果写成预览与导出一致。

## 10. 请四位助手确认的点

1. 是否同意方案 B（CRF 质量档），而不是固定 `-b:v`。
2. 是否同意 `null` 与 `recommended` 都对应 CRF 23，保持默认兼容；lower = 28、higher = 18 这两个提案值是否同意或改为其他值。
3. 是否同意 `custom` 以整数 CRF 1–51 表示，非法或缺失时拒绝 `S1_VIDEO_BITRATE_CUSTOM_INVALID`，并新增 UI 输入框。
4. 是否同意 ProRes / WebM 带非 null 档位时诚实拒绝。
5. G4 是否同意 P-A。

## 11. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-17 | `video-bitrate-tier-and-prores-policy-plan-20261217.md` | 全文新增 | 无 | 基于 `74c9a490` 只读核对，起草 G1 视频码率档 CRF 映射提案与 G4 ProRes 口径 P-A，送四家审核；未编码、未推送 | 父助手委派：起草下一批预览与导出一致性规划 |
| 2026-12-17 | 同上 | §3.2 custom 合法范围 | 整数 0–51 | **收紧为 1–51**：本机 libx264 实测 `-profile:v main -crf 0` 报 `main profile doesn't support lossless`；按音频审查提醒收紧，不绕过 `-profile:v main` | 四家通过后的编码阶段落实审查提醒 |
