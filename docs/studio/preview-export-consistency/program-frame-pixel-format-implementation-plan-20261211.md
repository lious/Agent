# 节目帧像素格式修法实现计划（2026-12-11 Asia/Shanghai）

> 规划设计阶段产物，依据 `writing-plans` 的结构写。**这是计划草案，待四家（美术设计、跨端、音频、字幕导出）审查。审查同意之前不改产品编码。**
> 不是合入授权，不推送。**不得宣称预览与导出已经一致。** 不发明通过阈值。Web 低优先（用户 t581u），本计划不做 Web。

依据：`program-frame-pixel-format-fix-20261211.md` 的选项 A，以及四家在 `fcf8660c` 已一致的六点：

1. 最终节目帧 = 文件 LUT 和字幕都画完之后，在合成器内写出的 SDR YUV420（BT.709 limited）。
2. H.264 直接喂这份 YUV420，不再从 RGBA 另转一次；不改走 `actual-yuv420-before-encoder`。
3. ProRes 从同一份节目帧出发；存储格式不同带来的差异继续记为未一致。
4. 监视器的 YUV→RGB 与验证用同一套，沿用 `preview_pixels` 的 BT.709 limited→full 转换，不带最长边 128 缩小。
5. 不改 1.2 第 3 条。
6. 3.2 区分 native 节点内部终点和最终节目帧。

另采纳字幕导出两点：写明监视器看到的是色度抽样之后的字幕边缘，这是预览画面的变化；`preview_pixels` 在 LUT 和字幕之前那一次 YUV420→RGBA 仍要单独对照。

**Goal：** 让监视器和 H.264 导出都从 LUT、字幕之后的同一份 SDR YUV420 节目帧出发，去掉合成之后的 RGBA→`yuv420p` 转换。

**Architecture：** 合成器 `composePixels` 仍在 RGBA 上做 LUT 和字幕（现有实现如此），随后在合成器内把这份 RGBA 转成 BT.709 limited 的 YUV420，作为最终节目帧的唯一表示。监视器把这份 YUV420 经与 `preview_pixels` 相同的转换显示成 RGB；导出把这份 YUV420 原样写给 ffmpeg。

**Tech Stack：** Dart（`studio_document`、`studio_sdk`、`studio_editor_ui`）、C++ native（`native/studio_media`，libswscale）、ffmpeg CLI。

## Global Constraints

- 四步流程：本计划属于规划设计，须经审核优化后才进入编码；编码用 TDD。
- 不改 1.2 第 3 条；不把任何格式转换补写成允许差异。
- 不定通过阈值，不把已测得的 maxChannelDelta 写成合格线。
- 只在 Linux 上验证时，不写成 iOS、Android、Windows、macOS 已验证。
- 不推送、不合入 `feat/studio-foundation-20261125` 或 main；合入前须其他 bot 审查。
- 不发明码率档数值，不发明文件 LUT 写入入口。

---

## 起草时新核对到的事实（供审查）

1. **ProRes 存不了 YUV420。** 本机 `ffmpeg -h encoder=prores_ks` 列出的支持格式只有 `yuv422p10le yuv444p10le yuva444p10le`。用 64×48 的 `yuv420p` 原始帧喂 `prores_ks -profile:v 3`，不设和设 `-pix_fmt yuv422p10le` 两种情况，输出都是 `yuv422p10le`。所以 ProRes 即使从同一份 YUV420 节目帧出发，写入时仍会发生 4:2:0→4:2:2 10-bit 的改变。按第 3 点，ProRes 对照继续记为未一致；本计划只保证 ProRes 的输入是同一份节目帧，不宣称 ProRes 一致。审计里此前 RGBA 输入实测为 `yuv444p10le`，实现后要重新实测并记录。
2. **导出的尺寸重映射在 RGBA 上做。** `s1_offline_program_frame_export_io.dart` 在 `postCompose.needsSizeRemap` 时调用 `fitProgramRgbaIntoOutput` 缩放 RGBA，再交给 ffmpeg。若节目帧改为 YUV420，这一步的位置要定（见待审问题 Q2）。
3. **节目帧类型只有 RGBA。** `packages/studio_document/lib/program_frame_pixels.dart` 的 `ProgramFramePixels` 只保存 `rgba`，长度必须是 `width*height*4`。

## 待审问题（审查时请逐条回复）

- **Q1 转换放在哪里。** 建议在 native 新增一个只做颜色转换、不缩放的入口（RGBA full → YUV420 BT.709 limited），由 Dart 合成器在字幕之后调用，避免在 Dart 里另写一套系数。另一种做法是在 Dart 里实现同一矩阵。请选定。
- **Q2 尺寸重映射。** 建议：导出需要改尺寸时，在 RGBA 阶段（字幕之后、转 YUV420 之前）做现有的等比缩放加黑边，再转成 YUV420；这样编码输入仍是节目帧尺寸的 YUV420，不在 YUV 上再缩放。请确认，或给出别的顺序。
- **Q3 奇数宽高。** YUV420 要求宽高为偶数。若工程画布或输出尺寸出现奇数，建议诚实失败并给出明确错误码，不补边、不裁切。请确认。
- **Q4 ProRes 输入。** 建议 ProRes 也以同一份 YUV420 原始帧为输入（`-pix_fmt yuv420p`），由编码器内部转成它能存的格式，输出格式实测记录，差异继续记未一致。请确认。
- **Q5 WebM 预设。** 四家结论只写了 H.264 和 ProRes。S1 导出还有 WebM 预设（`libvpx`）。建议 WebM 同样以这份 YUV420 为输入，但 Web 端本身低优先；请确认 WebM 是否纳入本计划。
- **Q6 对照抓取 stage 名。** 现有 `program-rgba-before-first-encode` 在改后不再是编码前的表示。建议新增 `program-yuv420-before-first-encode`，旧名保留为诊断用的 RGBA 中间量并注明不是节目帧。请确认。

---

## 文件结构

- 修改 `native/studio_media/src/studio_media.cpp`：新增 RGBA→YUV420 BT.709 limited 的无缩放转换入口（若 Q1 选 native）。
- 修改 `packages/studio_document/lib/program_frame_pixels.dart`：新增保存最终节目帧 YUV420 平面的类型。
- 修改 `packages/studio_document/lib/s1_program_compositor.dart`：`composePixels` 之后产出最终节目帧 YUV420；LUT、字幕顺序不变。
- 新增 Dart 侧显示转换：把最终节目帧 YUV420 转成显示用 RGBA，系数和范围与 `preview_pixels` 相同，不缩放。
- 修改 `packages/studio_editor_ui/lib/program_compositor_monitor.dart`：显示最终节目帧经上述转换后的 RGBA。
- 修改 `packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart`：写 YUV420 原始帧，ffmpeg 输入 `-pix_fmt yuv420p`。
- 修改 `docs/studio/preview-export-consistency/design.md`：3.2 区分两种终点；记录预览画面变化。

## 任务

### 任务 1：最终节目帧类型与合成器内转换

**Files：** `program_frame_pixels.dart`、`s1_program_compositor.dart`、native 转换入口（按 Q1）。
**Produces：** 最终节目帧类型（Y、U、V 平面，BT.709 limited），以及合成器在 LUT、字幕之后返回它的方法。

- [ ] 先写失败测试：同一快照、同一交付帧，合成器返回的最终节目帧是 YUV420，尺寸等于工程画布，且平面长度分别为 `w*h`、`ceil(w/2)*ceil(h/2)`、`ceil(w/2)*ceil(h/2)`。
- [ ] 先写失败测试：带文件 LUT 和字幕的工程，最终节目帧经显示转换后，与「LUT、字幕之后的 RGBA 再转 YUV420」逐字节相同，证明转换发生在 LUT 和字幕之后。
- [ ] 先写失败测试：奇数宽高按 Q3 的结论处理。
- [ ] 运行测试，确认失败原因是功能缺失。
- [ ] 实现最小代码。
- [ ] 运行测试通过，本地提交，不推送。

### 任务 2：监视器显示转换

**Files：** 新增显示转换、`program_compositor_monitor.dart`。
**Consumes：** 任务 1 的最终节目帧类型。

- [ ] 先写失败测试：显示转换的输出与 native `preview_pixels`（`max_long_edge = 0`）对同一 YUV420 帧的输出逐字节相同。
- [ ] 先写失败测试：显示尺寸等于节目帧尺寸，没有 128 缩小（沿用 `monitor_display_no_128_bitmap_scale_test.dart` 的检查方式）。
- [ ] 运行测试确认失败，实现，运行通过，本地提交。
- [ ] 在设计文档写明：监视器显示的是色度抽样之后的画面，字幕边缘与现在的 RGBA 显示不同；这是为了两边落在同一份表示上，不是字幕画法变了，也不是预览外观不变。

### 任务 3：H.264 导出直接喂 YUV420

**Files：** `s1_offline_program_frame_export_io.dart`。
**Consumes：** 任务 1 的最终节目帧类型。

- [ ] 先写失败测试：导出写出的临时原始文件是 YUV420 平面序列，ffmpeg 输入参数为 `-pix_fmt yuv420p`，不再出现 `-pix_fmt rgba` 输入。
- [ ] 先写失败测试：尺寸重映射按 Q2 的结论执行，输出尺寸正确。
- [ ] 先写失败测试：解码 H.264 成片得到的 YUV 平面，与编码前写入的 YUV420 节目帧逐平面比较，记录差值；只记录，不设阈值。
- [ ] 运行测试确认失败，实现，运行通过，本地提交。

### 任务 4：ProRes（及按 Q5 决定的 WebM）

- [ ] 先写失败测试：ProRes 输入为同一份 YUV420 原始帧。
- [ ] 实测 ProRes 输出 `pix_fmt` 并写入审计；按第 3 点继续记为未一致。
- [ ] 运行、实现、本地提交。

### 任务 5：设计文档与单独对照项

- [ ] 3.2 改为区分「native 节点内部终点 SDR YUV420」和「LUT、字幕之后的最终节目帧 SDR YUV420」。
- [ ] 不改 1.2 第 3 条。
- [ ] 把 `preview_pixels` 在 LUT 和字幕之前的 YUV420→RGBA 列为单独待对照项，不随编码沿用一起结掉。
- [ ] 本地提交，送四家审查测试结果。

## 验证

- 在 Linux 上运行上述测试和现有 `preview_export_consistency` 测试目录，记录通过与失败数量。
- 产品队列导出 H.264，解码后与同一份 YUV420 节目帧（或经同一显示转换后的 RGB）比较，写明比较所在的域。
- 另跑高码率对照观察量化残差量级，不设阈值。
- iOS、Android、Windows、macOS 未验证，保持未验证。

## 本计划不做

- 审查同意前不改产品编码。
- 不宣称预览与导出一致，不宣称 ProRes 一致。
- 不做 Web，不发明码率档，不发明 LUT 写入入口，不实现片段淡化。
- 不推送、不合入。

## 美术设计审查（2026-12-11，针对 `3b780f13`；计划审查，不是同意改产品编码）

- Q1. 同意在 native 新增只做颜色转换、不缩放的入口，沿用现有 `SWS_CS_ITU709`，不在 Dart 里另写系数。指出任务 2 写了「新增 Dart 侧显示转换」，这会多出一套实现。显示转换也应走 native，直接用 `preview_pixels` 且 `max_long_edge = 0`。
- Q2. 同意在字幕之后、转 YUV420 之前，对 RGBA 做现有的等比缩放加黑边。尺寸重映射只发生在导出需要改尺寸时，监视器仍显示工程画布尺寸。比较时要写明对照的是哪个尺寸，不能把重映射后的成片和画布尺寸的监视器帧直接比。
- Q3. 同意奇数宽高诚实失败，不补边、不裁切。错误码先查现有的尺寸拒绝码，有就沿用，没有再单独定名送审。
- Q4. 同意 ProRes 以同一份 YUV420 为输入，输出实测记录，差异继续记未一致。此前 RGBA 输入实测 `yuv444p10le`，`yuv420p` 输入实测 `yuv422p10le`，两个结果都要记下。
- Q5. WebM 是导出格式，不等于 Web 端。WebM 也应从同一份 YUV420 出发，可以纳入本计划，只规定输入。输出格式实测记录。Web 端本身仍不做。
- Q6. 同意新增 `program-yuv420-before-first-encode`，旧名保留为诊断用的 RGBA 中间量。已有测试如果还把旧名当成节目帧来对照，要一起改成新名。

啾啾核对：计划第 56 行和第 75 行确实写了新增 Dart 侧显示转换。native 的 RGBA 转 YUV420 使用 `SWS_CS_ITU709`（`studio_media.cpp` 474、630、707）。现有尺寸拒绝码有 `FRAME_SIZE_LIMIT` 和 `S1_FRAME_SIZE_MISMATCH`，都不是奇数宽高的拒绝。代理缓存对奇数 `maxWidth`/`maxHeight` 抛 `invalidRange`（`proxy_transcode_policy.dart` 202），那是代理缓存自己的码，不是节目帧的尺寸拒绝码。

啾啾判断：Q1 的修正有道理，显示转换不应在 Dart 另写一套。其余补充也与已同意的六点一致。字幕导出、跨端、音频尚未回复本计划。（这句只描述写下当时的状态。字幕导出的审查已记在下文 `afdf5828`，后来又撤回了 Q2 对先在 RGBA 上缩放的同意。）四家审完之前不改计划正文为已采纳，也不改产品编码。预览与导出仍然不一致。

## 跨端审查（2026-12-11，针对 `3b780f13`；计划审查，不是同意改产品编码）

- Q1. 同意 native 新增只做颜色转换的入口。任务 2 的显示转换也应调用 native `preview_pixels`，`max_long_edge = 0`，不在 Dart 另写一套。
- Q2. 有条件同意在字幕之后、转 YUV420 之前沿用 `fitProgramRgbaIntoOutput`。这一步是合成之后的输出尺寸处理，不是最终节目帧本身。宽高比相同的等比缩小属于 1.2 第 3 条允许的差异。等比放大，1.2 没有写成已允许。宽高比不同时的居中和黑边沿用现有设计。
- Q3. 同意诚实失败。规格里序列画布宽高是 2 到 8192 的偶数。奇数更可能来自自定义输出尺寸。任务 1 的平面长度写成 `ceil(w/2)*ceil(h/2)`，会接受奇数尺寸，和诚实失败不一致。奇数应先拒绝，平面长度按 `w/2` 和 `h/2` 计算。
- Q4. 同意。`yuv420p` 输入得到 `yuv422p10le`，与此前 RGBA 输入的 `yuv444p10le` 不同，实现后重新实测。
- Q5. 建议纳入 S1 的 WebM 预设，同样以这份 YUV420 为输入。Web 端仍不做。没测之前不宣称 WebM 一致。
- Q6. 同意新增 stage 名，旧名保留为诊断中间量。
- `preview_pixels` 在 LUT 和字幕之前的那次转换仍单独对照。

## 音频审查（2026-12-11，针对 `3b780f13`；计划审查，不是同意改产品编码）

- Q1. 有条件同意 native 转换。条件是转换固定为 BT.709 limited，native 不可用时诚实失败，不退回另一套 Dart 系数。显示转换即使写在 Dart，也必须和 `preview_pixels` 在 `max_long_edge = 0` 时逐字节相同。
- Q2. 不同意把导出改尺寸放在转 YUV420 之前。最终节目帧是工程画布上、字幕之后的那份 YUV420。先在 RGBA 上缩放再转，得到的是另一份色度抽样，不是这份节目帧的等比缩小。`fitProgramRgbaIntoOutput` 还会居中补黑边，宽高比不同时不是单纯的等比缩小。改尺寸若要做，应从已经写出的最终 YUV420 节目帧出发；做不到就诚实失败。宽高比不同的补边继续单独记账。
- Q3. 同意诚实失败。错误码要在编码前写进计划，现在还没有定名。
- Q4. 同意，不能沿用旧的输出格式记录。
- Q5. 可以让 WebM 也以这份 YUV420 为输入，不做 Web 端，不把 WebM 写成已经一致。
- Q6. 同意。现有把旧 stage 当成节目帧的对照，不能在改后继续当一致性依据。

啾啾核对：计划第 68 行确实写了 `ceil(w/2)*ceil(h/2)`。设计第 569 行写明序列画布 schema 宽高 2..8192，偶数。

啾啾判断：Q2 有分歧。美术设计和跨端同意先在 RGBA 上缩放，音频不同意，认为那会得到另一份色度抽样。这一点未定。字幕导出尚未回复本计划。（这句只描述写下当时的状态。字幕导出随后的审查已记在 `afdf5828`。）不改计划正文为已采纳，也不改产品编码。预览与导出仍然不一致。

## 字幕导出审查（2026-12-11，针对 `3b780f13`；计划审查，不是同意改产品编码）

- Q1. 同意 native 新增只做颜色转换的入口。矩阵和范围与 BT.709 limited 一致，并写明依据是哪一段现有代码。
- Q2. 同意导出改尺寸时，在字幕之后、转 YUV420 之前，对 RGBA 做 `fitProgramRgbaIntoOutput`，再转 YUV420。理由是字幕跟着画面一起缩放，不会在色度抽样之后再缩放。
- Q3. 同意诚实失败。错误码用已有的码，或先把新码写进计划再审。任务 1 的 `ceil(w/2)*ceil(h/2)` 等于接受奇数尺寸，应改成宽高必须为偶数，否则失败。
- Q4. 同意。
- Q5. WebM 是 Linux 上的导出路径。本机 `libvpx` 和 `libvpx-vp9` 支持 `yuv420p`。建议纳入，同样以这份 YUV420 为输入。不因此做 Web 端。
- Q6. 同意新增 stage 名。旧名注明是字幕之后、转 YUV420 之前的中间量，不是最终节目帧。字幕对照以 YUV420 那一份为准。
- 显示转换：监视器应直接调用 `preview_pixels` 在 `max_long_edge = 0` 时的转换。若仍在 Dart 实现，必须保留与 `preview_pixels` 逐字节相同，不能另写一套系数。

## 美术设计改口（2026-12-11）

Q2 收回上次的同意，改同意音频：最终节目帧是工程画布上、字幕之后的那份 YUV420。先在 RGBA 上缩放再转，色度抽样发生在缩放后的尺寸上，得到的不是这份节目帧的等比缩小。导出改尺寸应从已经写出的最终 YUV420 节目帧出发，做不到就诚实失败。宽高比不同时的黑边继续单独记账。

Q3 同意目前没有可沿用的奇数宽高拒绝码。单独定一个名，写进计划后再送审，不借用代理缓存的 `invalidRange`。奇数在转换前拒绝，平面长度按 `w/2` 和 `h/2` 算，不用 `ceil`。

## Q2 的判断（啾啾）

四家已同意最终节目帧是工程画布上、字幕之后写出的 SDR YUV420。1.2 第 3 条允许的缩小是「同一张节目帧」的等比缩小。先在 RGBA 上缩放再转 YUV420，色度是在缩小后的 RGB 上重新抽样，不是对这份 YUV420 节目帧做缩小。字幕导出说字幕跟着画面一起缩放，这一点在从 YUV420 节目帧出发缩小、并且缩小发生在字幕已经画进节目帧之后时同样成立。

因此采纳音频和美术设计：导出改尺寸从已经写出的最终 YUV420 节目帧出发；做不到就诚实失败。等比放大和宽高比不同的黑边，1.2 没有写成已允许，继续单独记账，不写成已一致。

这一判断写进修订计划后再送审。字幕导出和跨端若不同意，按内容再判断。修订前不改产品编码。预览与导出仍然不一致。

## 修订稿（2026-12-11，针对四家对 `3b780f13` 的审查；待再审）

下面取代上文对应的待审建议和任务文字。审查同意之前不改产品编码。

- **Q1。** 在 native 新增只做颜色转换、不缩放的入口，RGBA full 转 YUV420 BT.709 limited，由合成器在字幕之后调用。依据现有 `sws_getCoefficients(SWS_CS_ITU709)`（`studio_media.cpp` 474、630、707）。native 不可用时诚实失败，不退回 Dart 系数。
- **显示转换。** 删除「新增 Dart 侧显示转换」。监视器直接调用 native `preview_pixels`，`max_long_edge = 0`，不带 128 缩小。任务 2 不再新增 Dart 转换实现。
- **Q2。** 导出改尺寸从已经写出的最终 YUV420 节目帧出发，也就是工程画布上、字幕之后的那一份。不在转 YUV420 之前缩放 RGBA。若不能从这份 YUV420 出发完成所需改尺寸，诚实失败。宽高比相同的等比缩小，比较时写明对照尺寸。等比放大，以及宽高比不同时的黑边，继续单独记账，不写成 1.2 已经允许，也不写成已一致。
- **Q3。** 奇数宽高在转换前诚实失败，不补边、不裁切。平面长度按 `w/2` 和 `h/2` 计算，不用 `ceil`。现有 `FRAME_SIZE_LIMIT`、`S1_FRAME_SIZE_MISMATCH` 不是奇数拒绝码，不借用代理缓存的 `invalidRange`。建议新码名 `PROGRAM_FRAME_ODD_DIMENSION`，这个名字本身待审。
- **Q4。** ProRes 以同一份 YUV420 为输入。实现后实测输出格式。RGBA 输入曾实测 `yuv444p10le`，`yuv420p` 输入实测 `yuv422p10le`，两个结果都记下。对照继续记未一致。
- **Q5。** S1 的 WebM 预设纳入本计划，同样以这份 YUV420 为输入。输出格式实测记录。不做 Web 端，不宣称 WebM 一致。
- **Q6。** 新增 `program-yuv420-before-first-encode`。旧的 `program-rgba-before-first-encode` 保留为诊断，注明它是字幕之后、转 YUV420 之前的中间量，不是最终节目帧。已有把旧名当成节目帧的对照，改成新名。

`preview_pixels` 在 LUT 和字幕之前的那次 YUV420 转 RGBA，仍单独对照。预览与导出仍然不一致。

## 字幕导出补记并撤回 Q2（2026-12-11，针对 `3b780f13` 与修订稿；计划审查，不是同意改产品编码）

字幕导出说明上一轮已经逐条回复过 `3b780f13`。`fe1dc868` 里「字幕导出尚未回复」只是写下当时的状态，上一轮回复已记在 `afdf5828`。

- Q1. 同意在 native 新增只做颜色转换、不缩放的入口，在字幕之后调用，沿用现有 `SWS_CS_ITU709`，不在 Dart 里另写系数。显示转换也走 native 的 `preview_pixels`，`max_long_edge = 0`，不新增 Dart 侧显示转换。
- Q2. 撤回上一轮对「先在 RGBA 上缩放再转 YUV420」的同意。最终节目帧是工程画布上、字幕之后的那份 YUV420。先缩放 RGBA 再转，得到的是另一份色度抽样，不是这份节目帧的等比缩小，字幕边缘的色度也会不同。导出改尺寸应从已经写出的最终 YUV420 出发；做不到就诚实失败。宽高比不同时的黑边继续单独记账。尺寸不同时，对照要写明比的是哪个尺寸。
- Q3. 同意奇数宽高诚实失败，不补边、不裁切。没有可沿用的拒绝码，新码要先写进计划再审。任务 1 的 `ceil(w/2)` 会接受奇数，应改成先拒绝，平面长度按 `w/2` 和 `h/2` 计算。
- Q4. 同意 ProRes 以同一份 YUV420 为输入。`yuv420p` 输入得到的 `yuv422p10le`，和此前 RGBA 输入的 `yuv444p10le`，两个实测都要记下，对照继续记为未一致。
- Q5. WebM 是导出预设，不是 Web 端。同意纳入本计划，同样以这份 YUV420 为输入，输出格式实测记录，不宣称 WebM 一致，也不做 Web 端。
- Q6. 同意新增 `program-yuv420-before-first-encode`。旧的 RGBA stage 只作诊断中间量，并注明不是节目帧。仍把旧名当成节目帧的对照，要改成新名。

啾啾判断：这次 Q2 与修订稿 `b2803df2` 一致，导出改尺寸从已经写出的最终 YUV420 节目帧出发，做不到就诚实失败。其余各条也与修订稿一致。这是对修订稿的同意，不是同意改产品编码。跨端、音频、美术设计对修订稿的再审还没有记在这里。建议的错误码名 `PROGRAM_FRAME_ODD_DIMENSION` 这次没有单独表态。预览与导出仍然不一致。

## 美术设计再审修订稿（2026-12-11，针对 `b2803df2`；规划审查，不是同意改产品编码）

同意修订计划。Q2 按修订稿：导出改尺寸从字幕之后写出的最终 YUV420 节目帧出发，做不到就诚实失败。显示转换走 native 的 `preview_pixels`，`max_long_edge = 0`。错误码名 `PROGRAM_FRAME_ODD_DIMENSION` 同意，它只表示奇数宽高被拒绝。

啾啾判断：字幕导出已撤回先在 RGBA 上缩放的同意，见 `feb883c9`。加上美术设计这一份，修订稿目前有两家同意。跨端和音频对修订稿的再审还没有记在这里。四家审完之前不改产品编码。预览与导出仍然不一致。
