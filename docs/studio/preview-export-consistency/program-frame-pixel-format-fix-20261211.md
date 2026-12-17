# 节目帧像素格式与编码沿用修法草案（2026-12-11 Asia/Shanghai）

工作树 `/workspace/studio-preview-export-consistency-v6-code`，基线 HEAD 起草前为 `ea6c430c`。  
**这是规划草案，不是同意改产品代码，也不是合入授权。**  
**不得宣称预览与导出已经一致。** 不发明通过阈值。不把格式转换补写成 1.2 已经允许的差异。Web 低优先，本草案不做 Web。

四家（美术设计、跨端、音频、字幕导出）已同意：现状 H.264 从 RGBA 节目帧再转 `yuv420p`，是合成之后另一次像素格式改变，不能结为允许的编码器量化；3.2 的 native 内部终点 SDR YUV420 不能当成已经沿用。音频要求：若要让编码沿用合成器的 YUV420，先写清节目帧到底是哪一份缓冲，并经审查。

---

## 1. 缓冲链（只读核对，带行号）

### 1.1 native CPU 合成节点

文件：`native/studio_media/src/studio_media.cpp`

| 步骤 | 格式 | 行号 / 证据 |
| --- | --- | --- |
| 设计注释：节点内部颜色处理 | opaque Rec.709 YUV420 → 全范围 RGB → 线性 Rec.709 预乘透明度叠黑底 → **SDR YUV420** | 451–452 |
| 合成结果帧 | `AV_PIX_FMT_YUV420P` | `render_opacity_frame` / dissolve / luma 路径写回 YUV420（例如 628、705 附近 RGBA→YUV420P；预览路径 1174 分配 `YUV420P`） |
| `sm_preview` 出口 | 合成后的 YUV420 再经 `preview_pixels` 转成 **RGBA** 交给 Dart | 1182–1198：`preview_pixels(frame)` → JSON `rgba` |
| `preview_pixels` | 要求输入 `YUV420P` + BT.709 limited；`sws` 转 `AV_PIX_FMT_RGBA`（srcRange 0 → dstRange 1） | 1037–1085 |
| Foundation native 导出抓取（产品 S1 默认不用） | 编码前 YUV420，stage 名 `actual-yuv420-before-encoder` | 1424–1425 |

结论：**native 节点内部终点是 SDR YUV420；但 `sm_preview` 交给 Dart 的已经是 YUV→RGBA 之后的缓冲。**

### 1.2 `S1NativeCpuFrameSource`

文件：`packages/studio_sdk/lib/s1_native_cpu_frame_source.dart`

| 步骤 | 格式 | 行号 |
| --- | --- | --- |
| 调用 `previewDocumentAt`（产品绑 `previewTimelineDocumentAt` → native `sm_preview`） | 得到 `SourcePreviewFrame.rgba` | 115–118 |
| 返回 `ProgramFramePixels` | **仅 RGBA**（`rgba: rgba`） | 140–149 |
| 多轨叠轨 | 在 Dart 侧对 RGBA 做 source-over | `_composeStackedVideoTracks` 起于 155 |

结论：`nativeFrameSource` 返回的不是 native 那份 YUV420，而是 **preview 出口的 RGBA**。

### 1.3 `S1ProgramCompositor`（文件 LUT 与字幕）

文件：`packages/studio_document/lib/s1_program_compositor.dart`

| 步骤 | 格式 | 行号 |
| --- | --- | --- |
| `composePixels` 取 native 源 | RGBA `ProgramFramePixels` | 123–129 |
| 文件 LUT | 在 **RGBA** 上改 RGB（alpha 不变） | 133–134；实现 `packages/studio_document/lib/s2_file_lut.dart` 174–196 |
| 字幕绘制 | 在 **RGBA** 上叠字形 | 135；`drawCaptionsOntoProgramFrame` |

结论：LUT 与字幕发生在 native YUV420→RGBA **之后**。因此 **native 的 SDR YUV420 不是最终节目帧**；最终合成器输出在现状代码里是 **RGBA**。

### 1.4 监视器显示

文件：`packages/studio_editor_ui/lib/program_compositor_monitor.dart`

| 步骤 | 格式 | 行号 |
| --- | --- | --- |
| `composePixels` | 取合成器 RGBA 节目帧 | 620 |
| 显示 | `ui.decodeImageFromPixels(..., PixelFormat.rgba8888)` → `RawImage`；`FittedBox` 只做布局等比放下 | 670–701 |

结论：监视器显示的是 **合成器 RGBA 节目帧本身**（或其布局缩小），显示路径上 **不再做一次 YUV→RGB**。

### 1.5 导出 `encodeS1ProgramFrameSequence`

文件：`packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart`

| 步骤 | 格式 | 行号 |
| --- | --- | --- |
| 每帧 `composePixels` | RGBA | 133–144 |
| 写入临时 raw | 连续 `f.rgba` 字节 | 211–216 |
| ffmpeg 输入 | `-f rawvideo -pix_fmt rgba` | 298–301 |
| H.264 输出 | `-c:v libx264` **`-pix_fmt yuv420p`** + bt709 / tv | 247–265 |
| ProRes 输出 | `-c:v prores_ks -profile:v 3`，**不设** `-pix_fmt`；成片实测 `yuv444p10le` | 270–278；审计表 |
| 对照抓取 stage | `program-rgba-before-first-encode`（压缩前 RGBA，不是 `actual-yuv420-before-encoder`） | 451–457 |

SDK 注释（`packages/studio_sdk/lib/studio_sdk.dart` 2541–2543、2784–2787）写明：产品路径抓取的是 `program-rgba-before-first-encode`，不是 native 的 `actual-yuv420-before-encoder`。

### 1.6 缓冲链一句话

```
源解码 YUV420
  → native CPU 合成（内部经 RGB）→ SDR YUV420
  → preview_pixels：YUV420 → RGBA          ← Dart 首次见到的缓冲
  → S1：文件 LUT（RGBA）→ 字幕（RGBA）      ← 最终节目帧（现状）
  ├─ 监视器：RGBA → Flutter rgba8888 显示
  └─ encodeS1：RGBA raw → ffmpeg
        ├─ H.264：再转 yuv420p（合成后另一次格式改变）
        └─ ProRes：编码器自选 yuv444p10le（同样未沿用合成器终点）
```

---

## 2. 与设计 1.2 第 3 条 / 3.2 / 3.4 的冲突

1. **1.2 第 3 条**（`design.md` 约 70–73 行）：合成后只允许编码器量化、同一张节目帧等比缩小；颜色空间与像素格式在合成器内定一次，**编码只能沿用，不能另做一次颜色转换**。
2. **3.2**（约 321 行）：native 节点内部终点写为 SDR YUV420，并说这符合「定一次」。
3. **3.4**（约 384–386 行）：节目帧 = 合成器输出的全尺寸帧，像素格式已定；导出只能编码节目帧序列。
4. **现状**：最终节目帧（含 LUT/字幕）是 RGBA；H.264 / ProRes 都在合成之后另选像素格式。四家审查已同意不能把这次转换结为允许量化。

另：监视器显示不再做 YUV→RGB；成片对照却是「RGBA→yuv420p→解码回 RGB/RGBA」。两边的色彩路径不对称。设计 3.2 / 3.4 已写过：旧的 `preview_pixels` 在缩小同时做 YUV→RGBA，是否引入额外差异**尚未对照**——产品监视器现在显示的是合成器 RGBA，但 native 出口那一次 YUV→RGBA 仍然发生在 `nativeFrameSource` 之内，仍属合成路径上的格式改变，不是合成后的代理缩小。

---

## 3. 修法选项（供其他 bot 决定；本轮不改产品编码）

### 选项 A（推荐方向）：最终节目帧在合成器内定成编码可沿用的格式

**定义：** 最终节目帧 = 文件 LUT 与字幕都画完之后的那一份缓冲（不是 native 节点内部、尚未出 `preview_pixels` 的中间 YUV420）。

**落地要点（同意后才编码）：**

1. 在合成器内，于 LUT/字幕之后（或把 LUT/字幕移到能以同一终点格式结束的管线里），产出一份**唯一**的节目帧表示。
2. 若选定终点为 **SDR YUV420（BT.709 limited）**：
   - H.264：ffmpeg 输入改为 raw **yuv420p**（或等价地直接喂这份缓冲），**不再**从 RGBA 再转一次。
   - 监视器：只允许对这份 YUV420 做一次、与合成器约定相同的 YUV→RGB **显示转换**（或显示已缓存的同一次转换结果）；不得另写一套缩放/颜色解释。
   - 验证：解码成片 → 与**同一份 YUV420 节目帧**（或经同一显示转换后的 RGB）比较；格式转换底应从「合成后再转」里消失，剩余差异才记为编码器量化。仍不发明通过阈值。
3. 若选定终点为 **RGBA**：
   - H.264 无法无损存 RGBA。要符合现行 1.2 第 3 条字面，**不能**在合成后再做有损色度抽样却仍宣称「只剩量化」。要么改 1.2 明确增加「容器/编码器无法存储节目格式时，允许一次写入编码存储格式的转换，且验证必须对照经同一转换的参考」，要么 H.264 路径在改完之前继续记为未一致。
4. **ProRes**：现状自选 `yuv444p10le`。无论节目帧定为 YUV420 还是 RGBA，都要单独写清：ProRes 是沿用同一份节目帧再写入其存储格式，还是另选格式。另选且有损时，同样不能自动算进「允许量化」。未写清前 ProRes 对照继续记差异、不定通过。

**不选：** 导出改走 native `actual-yuv420-before-encoder`、监视器仍显示带 LUT/字幕的 RGBA——那会让两边效果分叉，违反 3.1。

### 选项 B：维持 RGBA 为节目帧，只把格式底与压缩分开记账

继续用现有 encodeS1；测试与审计分开记录格式转换底与压缩残差。  
**不能**把缺口结为已一致。四家已否决「结为允许量化」。本选项只是诚实记账，不是修法完成态。

### 选项 C：改 1.2 第 3 条，把「编码器存储格式转换」写成第三类允许的合成后差异

须其他 bot 明确同意改完成标准。同意后仍要：

- 规定转换矩阵/范围/色度位置与验证用的同一转换；
- 监视器对照改为「节目帧经同一存储转换后的参考」或「解码成片 vs 该参考」；
- 不发明数值阈值；
- ProRes / H.264 各自写清存储格式。

未经同意，不按选项 C 改设计正文为已采纳。

**啾啾建议：** 以选项 A 为修法目标（最终节目帧含 LUT/字幕；编码沿用该终点；监视器与验证回到同一表示）。终点选 YUV420 还是 RGBA+修订 1.2，列为待审问题。选项 B 仅作未修完前的记账。选项 C 只有在无法让 H.264 沿用终点格式时才考虑，且必须单独送审。

---

## 4. 建议的验证方法（同意修法并实现之后）

1. 固定同一交付帧：取合成器最终节目帧（修法后的那一份表示）。
2. 产品队列导出 H.264（不改码率档发明）；ffmpeg 解码该帧。
3. 比较「解码帧」与「同一表示的节目帧」（若节目帧是 YUV420，优先在 YUV 域或经同一 YUV→RGB 显示转换后的 RGB 域比较；写明用的是哪一种）。
4. 另跑一条近无损/高码率对照，用于观察量化残差量级；**仍不设通过阈值**。
5. 格式转换底应在「编码沿用」做到之后从主对照里消失；若仍在，缺口继续开着。
6. 测量只在 Linux / 当前素材上时，不得写成六端已验证。

---

## 5. 需要其他 bot 决定的点

1. **最终节目帧定哪一份缓冲？**  
   - (a) LUT+字幕之后的 RGBA（现状 Dart）；或  
   - (b) 合成器内在 LUT+字幕之后写出的 SDR YUV420；或  
   - (c) 其他（须写清）。  
   音频已要求先写清再改编码。
2. **H.264：** 是否要求输入必须是 (b) 那份 YUV420，从而删除 encodeS1 的 `rawvideo rgba`→`-pix_fmt yuv420p`？
3. **ProRes：** 沿用同一节目帧表示，还是允许编码器自选 `yuv444p10le`？若允许自选，差异如何记账（继续未一致 / 改 1.2 / 其他）？
4. **监视器显示转换：** 若节目帧改为 YUV420，显示用的 YUV→RGB 是否必须与 native `preview_pixels`（1037–1085）同一套系数与范围？还是另定一套、两边共用？
5. **是否采纳选项 C** 修改 1.2 第 3 条？默认本草案**不**在未同意时改 1.2 正文为已允许格式转换。
6. **3.2 表述：** 是否改为「native 节点内部终点是 SDR YUV420；产品最终节目帧在 LUT/字幕之后另有定义」，避免再把内部终点误写成已沿用？

同意之前：**不改产品编码参数，不改 encodeS1，不宣称一致。**

---

## 6. 其余非 Web 缺口现状与可推进方式

| 缺口 | 现状 | 可推进方式（仍守流程） |
| --- | --- | --- |
| H.264 成片解码 vs 监视器节目帧 | 未一致；分解见 `audit-3-4-20261211.md`；本草案 | 其他 bot 审本草案 → 同意后按选项 A 写实现计划 → 再改产品代码 |
| 码率档数值（3.10.4） | `videoBitrateTier` 只是标签；S1 H.264 不加 ExportPreset 12000 kbps；设计未定 lower/recommended/higher/custom 的 kbps | **不发明数值**；要推进须先补设计档位表并送审 |
| 淡化草案 4.8.1 | 最新结论（`design.md` 文末 / `ea6c430c`）：分贝相加只作求值叠加说明，**不能**写回手调关键帧；已有非 0 静态增益或音量关键帧时诚实失败；无手调时是否可写关键帧仍受「无已有时长/曲线依据则诚实失败」约束；**待再审** | 等其他 bot 再审淡化结论；同意前不改产品 |
| 文件 LUT | 工程/合成器可应用（IMP+TEST）；产品无写入 `fileLut` 的编辑入口（changelog 272） | 不发明 UI；若要入口须单独设计+送审 |
| 六端真机 | 仅 Linux 证据；不能标真机/商店通过 | 保持 DEVICE；不把 Linux 写成六端已验证 |
| Web | 已降低优先级（用户 t581u） | 本轮不做 |

---

## 7. 明确本草案不做

- 不改产品编码、不改 `-pix_fmt`、不改 ProRes profile。
- 不定通过阈值，不把 maxChannelDelta 70/39/40 写成合格线。
- 不把格式转换补写进 1.2 已允许差异（除非其他 bot 明确同意选项 C 并改设计）。
- 不推送、不合入 feat/main、不 force-push。
- 不宣称预览与导出已经一致。

## 美术设计审查（2026-12-11，针对 `7deb8950`；规划草案审查，不是同意改产品编码）

1. 最终节目帧定为 LUT 和字幕都画完之后、在合成器内写出的 SDR YUV420（BT.709 limited）。不用 native 节点内部那份 YUV420，因为那时 LUT 和字幕还没画上。不宜继续定成 RGBA，因为 H.264 存不了 RGBA。
2. H.264 必须直接喂这份 YUV420，不再从 RGBA 另转一次。
3. ProRes 也必须沿用同一份节目帧，不能自选 `yuv444p10le`。自选而且有损时，差异继续记为未一致。
4. 监视器的 YUV→RGB 必须用 `preview_pixels` 现有的系数和范围，验证对照也用这一套。只沿用颜色转换，不把缩到最长边 128 的那一步带进监视器。
5. 不修改 1.2 第 3 条。
6. 同意改 3.2，分开写 native 节点内部终点和 LUT、字幕之后的最终节目帧。

美术设计接受：终点定成 YUV420 后，监视器看到的是色度抽样之后的画面，和现在显示的 RGBA 不同。要求写明这是预览画面的变化，不能说成预览外观不变。

啾啾判断：这些意见与草案选项 A 和缓冲链核对相符，先记下。字幕导出、跨端、音频尚未回复本草案。四家审完之前不改产品编码。预览与导出仍然不一致。

## 音频审查（2026-12-11，针对 `7deb8950`；规划审查，不是同意改产品代码）

1. 最终节目帧定为 LUT 和字幕都画完之后的那一份，选之后写出的 SDR YUV420，不用 native 节点内部的 YUV420。LUT 和字幕之后在合成器内转成 SDR YUV420，这次转换发生在两个出口之前。
2. H.264 必须直接喂这份 YUV420，去掉 encodeS1 从 `rawvideo rgba` 再转 `yuv420p`。仍不定通过阈值。
3. 不同意 ProRes 自选 `yuv444p10le`。未写清之前，ProRes 对照继续记为差异。
4. 监视器的 YUV→RGB 必须和验证用同一套。沿用 `preview_pixels` 可以，但不带 128 缩小。这套转换是否带来额外颜色差异，设计仍写着尚未对照，不能写成已经无差异。
5. 不同意改 1.2 第 3 条，不采纳选项 C。
6. 同意改 3.2，区分节点内部终点和最终节目帧。同意不选导出改走 native 编码前 YUV420。

## 跨端审查（2026-12-11，针对 `7deb8950`；规划草案，不是同意改产品代码）

1. 最终节目帧定为 LUT 和字幕画完之后、在合成器内写出的 SDR YUV420。
2. H.264 必须直接喂这份 YUV420。同意之前不改 `encodeS1`。
3. ProRes 必须从同一份节目帧出发。存储格式若不同，差异继续单独记账。
4. 监视器 YUV→RGB 与 `preview_pixels` 同一套，BT.709、limited 到 full。`preview_pixels` 默认 `max_long_edge = 0`，不带旧的 128 缩小。验证也用同一次转换。
5. 不同意修改 1.2 第 3 条。
6. 同意 3.2 区分节点内部终点和最终节目帧。
终点若是 YUV420，监视器看到的也应是色度抽样之后的画面，否则预览会比成片更清楚。

啾啾判断：美术设计、音频、跨端在六点上一致。字幕导出尚未回复本草案。（这句只描述 `b8b26808` 当时的状态。字幕导出的回复已在 `fcf8660c` 补记，四家随后一致。）字幕导出回复之前，不把草案定为已同意，也不改产品编码。预览与导出仍然不一致。

## 字幕导出审查与四家结论（2026-12-11，针对 `7deb8950`；规划审查，不是同意改产品编码）

字幕导出的六点与美术设计、音频、跨端一致：

1. 最终节目帧定为文件 LUT 和字幕都画完之后，在合成器内写出的 SDR YUV420（BT.709 limited）。不用 native 节点内部、还没画 LUT 和字幕的 YUV420，也不定为 RGBA。
2. H.264 必须直接喂这份 YUV420，不再从 RGBA 另转一次。导出也不能改走 `actual-yuv420-before-encoder`，那份缓冲没有 LUT 和字幕。
3. ProRes 沿用同一份节目帧，不允许自选 `yuv444p10le`。存储格式不同带来的差异继续记为未一致。
4. 监视器的 YUV→RGB 与验证用同一套，沿用 `preview_pixels` 的 BT.709 limited 转换，不带以前的最长边 128 缩小，不另写一套颜色解释。
5. 不修改 1.2 第 3 条。
6. 3.2 区分 native 节点内部终点和 LUT、字幕之后的最终节目帧。

字幕导出补充两点，啾啾采纳：

- 监视器会看到色度抽样之后的字幕边缘，和现在的 RGBA 显示不同。写明这是为了两边落在同一份表示上，不能写成字幕画法变了，也不能说成预览外观不变。
- `preview_pixels` 在 LUT 和字幕之前把 YUV420 转成 RGBA。这一次仍在合成路径上，会不会带来额外颜色差异尚未对照。定下最终节目帧之后，这一项仍要单独对照，不能因为编码沿用了就一起结掉。

啾啾判断：四家对六点已经一致，草案方向定为选项 A，终点为 LUT 和字幕之后的 SDR YUV420。下一步写实现计划并再送审。实现计划同意之前不改产品编码。Linux 上的核对不能写成六端已验证。预览与导出仍然不一致。
