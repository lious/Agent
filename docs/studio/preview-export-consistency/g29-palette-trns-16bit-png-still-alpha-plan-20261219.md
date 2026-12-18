# PEC G29 纯文档规划：调色板 PNG（颜色类型 3 + \`tRNS\`）与 16 位 RGBA / 灰度+alpha PNG 静帧的自身 alpha，在时间线预览与真实 encodeS1 导出中一致保留（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4 后再进入编码）。
> **阶段**：Stage 1 规划设计（Superpowers：\`brainstorming\` + \`writing-plans\`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：按任务指定 **\`106ec318\`**（已合入 PEC G27 \`7e46c5b9\` 与 UI Batch 25）。规划工作区 \`/workspace/studio-pec-g29-plan-20261219\`，分支 \`jiujiu/pec-g29-plan-20261219\`，\`remote.origin.pushurl = DISABLED\`。下文行号均以 \`106ec318\` 为准。
> **基线之后的变化（如实记录）**：起草时本地 \`feat/studio-foundation-20261125\` 已前进到 **\`f6207a1d\`**（合入 PEC G28 \`dde51da0\`，4/4）。\`git diff 106ec318 f6207a1d\` 只改 5 个文件：G28 规划文档、\`s5_still_image_alpha.dart\`（末尾追加）、2 个 G28 测试、\`studio_sdk.dart\`；**\`s5_still_rgba_png_decoder.dart\` 与两个 G27 测试文件零改动**。因此本规划对 \`106ec318\` 的解码器与 G27 测试的全部引用，在 \`f6207a1d\` 上同样成立；G28 相关引用按 \`f6207a1d\` 标注。编码分支应从届时最新主线（至少含 G28）开出。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只把 G27 / G28 明确留在子集外的两类真实 PNG 贴纸格式——调色板 + \`tRNS\`、16 位 RGBA / GA——纳入「静帧自身 alpha」的预览与导出一致路径。其余子集外静帧维持现状（alpha 丢失，与基线逐字节相同，不新增拒绝）。单轨实时播放不在范围。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 现状与代码证据

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 说明 |
| --- | --- | --- |
| G11–G25 | 单轨 zoom、多轨合成、关键帧、画布背景、非最底轨转场 | 已合入 |
| G26 | 片段 \`mask\` 效果（8 位灰度非隔行 PNG 覆盖率） | 已合入 |
| G27 | 静帧自身 alpha：8 位非隔行 RGBA（颜色类型 6）/ 灰度+alpha（颜色类型 4）PNG，偶尺寸，无 transform2d / crop / colorBasic / 转场 / mask | 已合入 \`7e46c5b9\` |
| G28 | G27 子集透明静帧 + G26 准入 mask：覆盖率 = 静帧自身 alpha × mask 覆盖率 | 已合入 \`f6207a1d\`（在规划基线 \`106ec318\` 之后） |

### 1.2 G27 §3.7、G28 §3.6 记录的剩余缺口中与本刀相关的部分

- 子集外静帧 alpha：WebP、**16 位 PNG**、隔行 PNG、**调色板 + \`tRNS\`**、奇数尺寸；
- 带 transform2d / crop / colorBasic / 转场的透明静帧；G26 mask + 同片段非恒等 crop / colorBasic；G26 mask + 非恒等 transform2d；
- 单轨实时播放；视频轨 \`blendMode\`；倒放 / 定格；4:2:0 色度差值。

G28 §1.4 曾把「调色板 + \`tRNS\` PNG」列为后续候选。本刀处理上述两项格式缺口，不处理 transform / crop / colorBasic / 转场类缺口。

### 1.3 缺口的代码位置（\`106ec318\`）

| 位置 | 现状行为 |
| --- | --- |
| \`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart:6–8\` 文件注释 | 「bounded decoder for 8-bit non-interlaced RGBA (colour type 6) and grayscale+alpha (colour type 4)」。 |
| 同文件 \`:62–64\`、\`:65–89\` \`isStillAlphaPngSubsetHeader\` | \`:86\` \`if (bitDepth != 8 \|\| (colorType != 6 && colorType != 4)) return false;\`——颜色类型 3（任意位深）与位深 16 的颜色类型 4 / 6 都返回 false，即**子集外**。 |
| 同文件 \`:87\` | \`if (compression != 0 \|\| filter != 0 \|\| interlace != 0) return false;\`；\`:85\` 奇数宽高返回 false。 |
| 同文件 \`:94–95\` \`decodeStillAlphaPng\` | 头部不在子集时返回 \`null\`，调用方保留 native 帧。 |
| 同文件 \`:136–138\` | 颜色类型 4 / 6 出现 \`tRNS\` 块时按损坏处理（\`_corrupt()\`，\`:52\` 抛 \`UNSUPPORTED_EDIT_TECHNIQUE\`）；这只影响 8 位 4 / 6，规范本就不允许这两种类型带 \`tRNS\`。 |
| 同文件 \`:139–140\` | \`PLTE\` 在颜色类型 4 / 6 中允许（建议调色板），只检查不在 IDAT 之后。 |
| 同文件 \`:150–152\`、\`:163\` | 行字节数 \`width * channels\`、滤波 bpp = channels，均为 8 位样本；16 位样本（每样本 2 字节，大端）与 1 / 2 / 4 位打包索引目前没有解析。 |
| \`packages/studio_sdk/lib/studio_sdk.dart:18\` | \`import 's5_still_rgba_png_decoder.dart';\`（唯一引用处）。 |
| \`studio_sdk.dart:1382–1384\` \`_stillAlphaCache\` | 按 blob 内容 hash 缓存 \`decodeStillAlphaPng\` 结果，\`null\` 表示子集外。 |
| \`studio_sdk.dart:1392–1452\` \`_applyStillAlphaIfAny\` | \`:1402\` 文档级准入 \`stillImageAlphaEligible\`（\`packages/studio_document/lib/s5_still_image_alpha.dart:24–39\`，只看资产类型、transform2d / rasterEffects、转场、mask，不看 PNG 格式）；\`:1426\` 调 \`decodeStillAlphaPng\`；\`:1429\` \`img == null \|\| !img.hasTransparency\` 时保留 native 帧；\`:1430\` 解码尺寸须与 native 帧相同。 |
| \`studio_sdk.dart:1757–1769\` | \`_previewTimelineDocument\` 在 \`previewAssetSource\` 之后依次调 \`_applyStillAlphaIfAny\`、\`_applyClipMaskIfAny\`。 |

**G28 合入后（\`f6207a1d\`）**：\`_applyStillAlphaIfAny\`（\`:1396\`）在 \`stillImageAlphaEligible\` 为 false 时转交 \`_applyStillAlphaMaskIfAny\`（\`:1471\`），后者 \`:1503\` 同样调用 \`decodeStillAlphaPng\` 并共用 \`_stillAlphaCache\`。因此**只要扩展同一个 \`decodeStillAlphaPng\`，普通透明静帧（G27 路径）与带 G26 mask 的透明静帧（G28 路径）会同时获得新格式支持**，\`studio_sdk.dart\` 与 \`studio_document\` 无需改动。

**结果**：用 Photoshop / 设计工具导出的「PNG-8 索引色 + 透明」贴纸，或 16 位 RGBA 贴纸，目前在预览与导出中都丢失自身 alpha（native 在 \`ensure_yuv420p_bt709_limited\` 转 YUV420P 时丢弃 alpha，见 G27 §1.3）。两侧共用采样路径，所以两侧彼此一致但都错。

### 1.4 只读格式探针（云端 Linux，ffmpeg 7.1.6 与 Pillow，规划阶段，不改代码）

| 文件 | 源像素 | ffmpeg 解码为 RGBA8 |
| --- | --- | --- |
| 调色板 8 位 + \`tRNS = [0, 128, 255]\` | 索引 0/1/2/3 | alpha 精确为 0 / 128 / 255 / 255（\`tRNS\` 只列 3 项，索引 3 默认 255）；RGB 等于 PLTE 原值 |
| 调色板 1 / 2 位 + \`tRNS\` | 同上 | 同上，逐像素一致 |
| 16 位 RGBA，样本 0x0000、0x0080、0x00FF、0x0100、0x0180、0x7F80、0xFF7F、0xFFFF | — | 0、0、1、1、1、127、255、255；ffprobe 报告 \`rgba64be\` |

16 位 → 8 位全量比对（256×256 灰阶图覆盖全部 65536 个 16 位值）：ffmpeg 输出与 \`min(255, (v16 + 128) >> 8)\` 相比，差值只出现在 ±1 以内（832 / 65536 个值差 1，且集中在个别值上，呈 swscale 舍入 / 抖动特征）；与 \`v16 >> 8\` 相比有 31808 个值差 1。详见 §3.4。

### 1.5 共享采样路径与既有口径（与 G27 / G28 相同）

- \`_previewTimelineDocument\` 是公开静帧预览与多轨堆叠的共同采样点；导出 \`encodeS1\` 经同一 \`S1NativeCpuFrameSource\` 采样。
- 单轨黑底 \`layerCoverage = false\`；单轨 G15 非黑背景与多轨堆叠 \`layerCoverage = true\`。合成数学完全复用 G27 \`composeStillAlphaCoverageLayer\` / \`composeStillAlphaBlackComposite\`（及 G28 的 mask 版本），本刀只改变**解码得到的直线 RGBA 来源格式**。
- 单轨实时播放直接调 \`previewAssetSource\`，不经过 \`_previewTimelineDocument\`，不在范围。

### 1.6 既有测试影响（关键）

| 测试 | 位置 | 现状断言 | G29 影响 |
| --- | --- | --- | --- |
| G27 SDK S6 | \`packages/studio_sdk/test/preview_export_consistency/g27_still_image_alpha_preview_export_20261219_test.dart:761\` 「S6: out-of-subset stills fall back byte-identical to baseline」 | \`:767–769\` 构造 16 位 RGBA（\`bitDepth: 16, colorType: 6\`）用例 \`'png16'\`；\`:771–774\` 构造 8 位调色板 + \`tRNS = [0, 255]\` 用例 \`'palette'\`；\`:794\` \`expectBaseline('s6-' + e.key, pre)\` 断言与 RED 阶段记录的基线 hash 相同（\`:597–598\` \`'s6-png16'\` = \`sha256:315e18e1…\`，\`:601–602\` \`'s6-palette'\` = \`sha256:71240e4e…\`） | **会失败**：G29 之后这两类静帧进入新路径，透明区不再是基线的不透明结果。必须迁移，见 §3.8 |
| G28 SDK S6（\`f6207a1d\`） | \`packages/studio_sdk/test/preview_export_consistency/g28_still_alpha_clip_mask_preview_export_20261219_test.dart:836\` | \`:842–848\` 同样构造带 mask 的 \`'png16'\` 与 \`'palette'\`，基线 hash 在 \`:643–646\` | **会失败**，同样迁移，见 §3.8 |
| G27 / G28 其余用例、G26 | — | 夹具为 8 位颜色类型 6 / 4、颜色类型 2 或视频 | 不受影响 |

**冻结判定**：在 \`106ec318\` 的 \`docs/implementation/\` 下检索 \`g27_still_image_alpha\` / \`g28_still_alpha\`，只在 G27 / G28 自身规划文档中出现；\`docs/implementation/evidence/\` 下各 \`*frozen*\` 证据文件与 \`i022-preview-export-consistency/sourceSha256.txt\` 均不包含这两个测试文件。因此 G27 / G28 测试是本线自有的**非冻结测试**，允许按 G17 规划 §「需四家确认的既有非冻结测试调整」的先例做有记录的迁移，并随本规划一并送四方确认。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A | 在 \`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart\` 内扩展 \`isStillAlphaPngSubsetHeader\` 与 \`decodeStillAlphaPng\`：新增颜色类型 3（位深 1 / 2 / 4 / 8，PLTE + \`tRNS\`）与位深 16 的颜色类型 6 / 4 两条解码分支，统一输出既有 \`StillRgbaImage\`（8 位直线 RGBA + \`hasTransparency\`）；\`studio_sdk.dart\`、\`studio_document\` 不改；迁移 G27 / G28 S6 中这两类用例的断言 | 零 C++、零 FFI、零 schema、零新依赖、零 UI；G27 与 G28 两条路径共用同一解码器与缓存，一次扩展同时覆盖「普通静帧」与「静帧 + mask」；预览与导出共用 \`_previewTimelineDocument\`，天然逐字节一致；8 位 6 / 4 分支逻辑不变 | 需要迁移 2 个非冻结既有测试的 S6 断言；子集仍排除隔行、奇数尺寸等 | **选用** |
| B | 新增独立文件 \`s5_still_palette_16bit_png_decoder.dart\`，在 SDK 调用点先试 G27 解码器、再试新解码器 | 不改 G27 解码器文件 | 需要改 \`studio_sdk.dart\` 两处调用点与缓存写入；签名、CRC、块遍历、zlib、行滤波逻辑重复两份；G28 路径也要同步改；回归面更大 | 否决 |
| C | 修改 native C++，让预览 / 覆盖率出口保留 alpha 平面 | 可一次覆盖 WebP、隔行、transform 等 | 触及 C++ 与 FFI 输出契约，需重建各平台 native 库，违反零 C++ 红线 | 否决（保留为后续扩大子集候选） |

---

## 3. 技术规格

### 3.1 准入子集（G29 v1）

文档级条件与 G27 §3.1（无 mask）/ G28 §3.1（带 G26 准入 mask）完全相同：\`kind == 'image'\`；采样时刻无 transform2d / crop / colorBasic（\`point.transform2d == null && point.rasterEffects == null\`）；不在转场窗口（\`point.secondary == null\`）；解码后至少一个像素 alpha < 255；解码尺寸等于 native 帧尺寸；宽高均为偶数且在 1–8192。opacity 允许。

PNG 头部条件在 G27 子集基础上**新增**两类（均要求压缩方法 0、滤波方法 0、非隔行 interlace = 0）：

| 类别 | IHDR 条件 | 必需块 |
| --- | --- | --- |
| P：调色板 | 颜色类型 3，位深 ∈ {1, 2, 4, 8} | \`PLTE\` 必须存在；\`tRNS\` 可选（无 \`tRNS\` 时全部索引 alpha = 255，解码后 \`hasTransparency == false\`，调用方保留 native 帧，输出与基线相同） |
| Q：16 位真彩 / 灰 + alpha | 位深 16，颜色类型 6 或 4 | 不允许 \`tRNS\`（规范禁止；出现即损坏） |

\`isStillAlphaPngSubsetHeader\` 的修改只放宽 \`:86\` 的位深 / 颜色类型判断，其余检查（签名、IHDR 长度与类型、尺寸范围、偶数、压缩 / 滤波 / 隔行）保持不变。

### 3.2 PNG 规范规则（RFC 2083 / PNG 规范）与解码实现

通用（沿用 G27 已有实现）：逐块校验 CRC32（覆盖块类型 + 块数据）；块类型字节合法、保留位为 0；IHDR 唯一且居首；IDAT 连续；IEND 长度 0 且在 IDAT 之后；IEND 之后不得有多余字节；遇到 \`acTL\` / \`fcTL\` / \`fdAT\` 返回 \`null\`（APNG 视为子集外）；未知关键块（类型首字母大写）视为损坏；zlib 解压失败视为损坏。

**P：调色板**

1. \`PLTE\`：必须在第一个 IDAT 之前，至多一个；长度是 3 的倍数，条目数 \`paletteCount = len / 3\` 在 1–256 之间，且 \`paletteCount <= 2^bitDepth\`；否则损坏。缺少 \`PLTE\` 视为损坏。
2. \`tRNS\`：至多一个，必须在 \`PLTE\` 之后、第一个 IDAT 之前；长度 \`tRNSLen\` 满足 \`0 <= tRNSLen <= paletteCount\`（允许 0 长度，等价于全部不透明）；\`tRNSLen > paletteCount\` 视为损坏。索引 \`i < tRNSLen\` 的 alpha = \`tRNS[i]\`，\`i >= tRNSLen\` 的 alpha = 255。
3. 行布局：每行字节数 \`rowBytes = ceil(width * bitDepth / 8)\`；滤波 bpp = 1（位深 < 8 时按 1 字节）。解压长度必须等于 \`(rowBytes + 1) * height\`。
4. 行滤波还原沿用 G27 的五种滤波，按字节进行。
5. 索引提取：每字节内**高位在前**；位深 8 每字节 1 个索引，位深 4 每字节 2 个，位深 2 每字节 4 个，位深 1 每字节 8 个；行末填充位忽略。
6. 索引边界：\`index < paletteCount\`，否则损坏（fail-closed）。
7. 输出：\`R, G, B = PLTE[index]\`，\`A = alpha[index]\`。
8. 建议辅助块（\`bKGD\`、\`hIST\`、\`sBIT\` 等）按 G27 规则忽略未知辅助块。

**Q：16 位**

1. 颜色类型 6：每像素 4 个样本 × 2 字节 = 8 字节，滤波 bpp = 8；颜色类型 4：每像素 2 个样本 × 2 字节 = 4 字节，滤波 bpp = 4。\`rowBytes = width * 每像素字节数\`。
2. 样本为大端 16 位无符号整数：\`v16 = (hi << 8) | lo\`。行滤波在**字节**层面进行，与位深无关，因此还原后按大端重组样本。
3. 每个样本按 §3.4 公式降为 8 位；GA 展开为 \`R = G = B = gray8\`。
4. 出现 \`tRNS\` 视为损坏（与 G27 \`:136–138\` 对 8 位 4 / 6 的处理一致）。\`PLTE\` 作为建议调色板允许，规则同 \`:139–140\`。

### 3.3 子集外：维持现状（不新增拒绝）

| 情形 | 处理 |
| --- | --- |
| 颜色类型 0（灰度）+ \`tRNS\`、颜色类型 2（RGB）+ \`tRNS\`，任意位深 | 子集外，保留 native 帧，逐字节等于基线（后续候选） |
| 颜色类型 0 / 2 无 \`tRNS\`、颜色类型 3 位深 16（规范非法） | 子集外，保留 native 帧 |
| Adam7 隔行 PNG（任何颜色类型） | 子集外，保留 native 帧 |
| WebP / APNG / AVIF / GIF / JPEG 静帧 | 子集外，保留 native 帧 |
| 奇数宽或高 | 子集外，保留 native 帧 |
| 带 transform2d / crop / colorBasic / 转场的透明静帧；无 G28 时带 mask 的透明静帧 | 保留 native 帧后走既有逻辑，逐字节等于基线 |
| 新格式但全不透明（调色板无 \`tRNS\` 或 \`tRNS\` 全 255；16 位 alpha 全部降为 255） | \`hasTransparency == false\`，保留 native 帧，逐字节等于基线 |

「回退」表示这些静帧的 alpha 仍然丢失，是已知未解决缺口，不是通过。

**fail-closed**：头部属于 P 或 Q，但出现 CRC 错误、块结构非法、缺 \`PLTE\`、\`tRNS\` 长度超过 \`paletteCount\`、索引越界、IDAT 解压失败、解压长度不符、行滤波字节 > 4 时，预览与导出两侧同抛 \`UNSUPPORTED_EDIT_TECHNIQUE\`（沿用既有码）。沿用 G27 R2 实测口径：若 native 在采样阶段已对同一文件报错，则以 native 错误先返回为准，两侧错误码必须相同且不为 \`NO_ERROR\`；编码阶段对 P / Q 的 CRC 与 IDAT 损坏分别实测并在 R2 记录。

### 3.4 16 位 → 8 位的确定性规则

**选定公式**：\`v8 = min(255, (v16 + 128) >> 8)\`，四个通道（含 alpha）使用同一公式。

理由：

1. 确定性、纯整数、与平台无关；\`v16 = 0 → 0\`，\`v16 = 65535 → min(255, 256) = 255\`，\`v16 = 0xFFFF\` 不会溢出为 256。
2. 它是「四舍五入的 v16 / 256」，最大量化误差 128/65535 ≈ 0.002；\`v16 >> 8\` 是截断，最大误差接近 1/255，且整体偏暗。
3. §1.4 全量比对：ffmpeg 7.1.6 把 \`rgba64be\` 转 RGBA8 的结果与本公式相比最多差 1，且只在少数值上不同；与 \`v16 >> 8\` 相比近半数值差 1。因此本公式在容差 1 内与 ffmpeg 的 16→8 转换一致。
4. 对一致性本身，公式选择不影响「预览 == 导出」：预览与导出共用 \`_previewTimelineDocument\`，两侧读取同一份 \`decodeStillAlphaPng\` 输出，所以无论选哪种确定性公式，两侧都逐字节相同。公式选择只影响与外部工具显示结果的接近程度。
5. alpha 通道：16 位 alpha 0 → 0，65535 → 255，保证全透明与全不透明语义不变；\`hasTransparency\` 按降位后的 8 位 alpha 是否存在 < 255 判定。若某 16 位 alpha 降位后恰为 255（例如 65408 以上），该像素视为不透明；全图如此则不替换，如实记录这一 8 位量化边界。

### 3.5 合成与施加位置

- 解码输出仍是 \`StillRgbaImage(width, height, rgba, hasTransparency)\`，8 位直线 RGBA。G27 的 \`composeStillAlphaCoverageLayer\` / \`composeStillAlphaBlackComposite\` 与 G28 的 \`composeStillAlphaMaskCoverageLayer\` / \`composeStillAlphaMaskBlackComposite\` 直接消费，数学不变（G27 §3.3、G28 §3.3）。
- \`studio_sdk.dart\` 调用点（\`106ec318\` \`:1426\`；\`f6207a1d\` \`:1437\` 与 \`:1503\`）与 \`_stillAlphaCache\` 不变：缓存按 blob 内容 hash 存储，新格式自然进入同一缓存。
- 8 位颜色类型 6 / 4 的解码路径逐字节不变（新增分支只在位深或颜色类型不同时进入）。

### 3.6 与 G28 的兼容

- 编码基线须包含 G28（\`f6207a1d\` 或之后）。届时 P / Q 格式的透明静帧若带 G26 准入 mask，经 \`_applyStillAlphaMaskIfAny\` 调用同一 \`decodeStillAlphaPng\`，自动得到「静帧自身 alpha × mask 覆盖率」。
- 若编码时主线意外不含 G28，则只交付 G27 路径（无 mask），带 mask 的 P / Q 静帧仍按 G26 现状，并在 R2 如实记录。

### 3.7 仍未解决的缺口

颜色类型 0 / 2 + \`tRNS\`；Adam7 隔行 PNG；WebP / APNG / AVIF；奇数尺寸；带 transform2d / crop / colorBasic / 转场的透明静帧；G26 mask + 非恒等 crop / colorBasic / transform2d；单轨实时播放；视频轨 \`blendMode\`；倒放 / 定格；4:2:0 色度差值。

### 3.8 既有非冻结测试的迁移（需四方确认）

原则：不删除 S6，不放宽 S6 的「两侧一致」要求；只把已经进入 G29 子集的两类用例从「回退等于基线」改为「新行为正确且两侧一致」，其余子集外用例保持原基线断言。

1. **G27 SDK S6**（\`g27_still_image_alpha_preview_export_20261219_test.dart:761–794\`）：
   - \`'png16'\` 与 \`'palette'\` 两个用例：仍断言预览与导出逐字节一致；不再调用 \`expectBaseline('s6-png16' / 's6-palette', …)\`，改为断言透明半边像素为黑（单轨黑底口径，静帧 alpha 生效）、不透明半边等于解码颜色（容差按 G27 S1 口径）；
   - \`'webp'\`、\`'interlaced'\`、\`'odd'\` 与 transform 用例：保持原基线 hash 断言不变；
   - \`:597–602\` 的 \`s6-png16\` / \`s6-palette\` 基线常量保留不删，并加注释说明「G29 起该格式进入子集，常量仅作历史记录」，避免误以为被悄悄改写；
   - 测试名与注释同步改为「16 位与调色板 + tRNS 自 G29 起属于子集」。
2. **G28 SDK S6**（\`f6207a1d\` 上的 \`g28_still_alpha_clip_mask_preview_export_20261219_test.dart:836–848\`）：带 mask 的 \`'png16'\` 与 \`'palette'\` 同样改为「两侧一致 + 静帧透明区与 mask 为 0 处均为黑」；\`'webp'\`、\`'odd'\` 保持基线；\`:643–646\` 常量同样保留并注释。
3. 迁移前后的断言差异在 G29 编码 R2 中逐条列出，供四方复核。
4. 不新增运行时开关来维持旧断言：那会让 G29 实际不生效。

### 3.9 错误码

沿用既有码，不新增：\`UNSUPPORTED_EDIT_TECHNIQUE\`、\`MASK_MEDIA_UNSUPPORTED\`、\`FFMPEG_ERROR\`、\`REF_NOT_FOUND\`、\`BLOB_HASH_MISMATCH\`、\`PREVIEW_FRAME_INVALID\`。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. **修改** \`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart\`：
   - \`isStillAlphaPngSubsetHeader\`（\`:65–89\`）：\`:86\` 放宽为「8 位且颜色类型 6 / 4」或「颜色类型 3 且位深 ∈ {1, 2, 4, 8}」或「位深 16 且颜色类型 6 / 4」；
   - \`decodeStillAlphaPng\`（\`:94–209\`）：块遍历中记录 \`PLTE\` / \`tRNS\`（含顺序、唯一性、长度校验）；解压后按类别选择还原与展开：既有 8 位分支、P 分支（§3.2 P）、Q 分支（§3.2 Q + §3.4）；输出仍为 \`StillRgbaImage\`；
   - 更新文件注释，写明 G29 扩展的子集。
2. **新增** 解码器单元测试 \`packages/studio_sdk/test/preview_export_consistency/g29_palette_16bit_png_decoder_20261219_test.dart\`（U1–U8）。
3. **新增** SDK 端到端测试 \`packages/studio_sdk/test/preview_export_consistency/g29_palette_16bit_still_alpha_preview_export_20261219_test.dart\`（S1–S8）。
4. **迁移**（§3.8）G27 SDK S6，以及基线含 G28 时的 G28 SDK S6。
5. **修改记录**：在本文档追加 R2 编码与验证记录。

**零改动**：\`packages/studio_sdk/lib/studio_sdk.dart\`、\`packages/studio_document/\`（含 \`s5_still_image_alpha.dart\`、\`s5_clip_mask.dart\`、\`studio_document.dart\`）、\`native/\`（含 \`native/studio_media/\`）、\`packages/studio_editor_ui/\`、\`studio_peer_*\`、\`schemas/project.schema.json\`、SQLite \`user_version = 9\`、\`LICENSE.core\`、\`docs/implementation/\`、\`remainingAcceptance\`、冻结测试、G27 / G28 文档层测试、音频、字幕、跨端。

编码时用 \`rg\` 复核其他既有测试是否断言调色板 / 16 位静帧输出；若有受影响断言，单独列出并送四方确认，不擅自改写。

---

## 5. TDD 测试矩阵

### 5.1 解码器单元测试 U1–U8（\`g29_palette_16bit_png_decoder_20261219_test.dart\`，直接调用 \`decodeStillAlphaPng\` / \`isStillAlphaPngSubsetHeader\`，测试内自带 PNG 编码器，覆盖五种行滤波）

| 编号 | 断言 |
| --- | --- |
| U1 | 调色板位深 1 / 2 / 4 / 8 + \`tRNS\`：解码 RGBA 等于「PLTE 颜色 + tRNS alpha」，\`tRNS\` 未覆盖的索引 alpha = 255；\`hasTransparency\` 正确；五种行滤波结果一致 |
| U2 | 调色板边界：\`tRNS\` 长度 0 → 全不透明；无 \`tRNS\` → 全不透明；\`tRNS\` 长度等于 \`paletteCount\` → 正常 |
| U3 | 调色板损坏（头部在子集内）：缺 \`PLTE\`、\`PLTE\` 长度非 3 的倍数、\`paletteCount > 2^bitDepth\`、\`tRNS\` 长度 > \`paletteCount\`、\`tRNS\` 在 \`PLTE\` 之前、重复 \`PLTE\` / \`tRNS\`、像素索引 ≥ \`paletteCount\`、\`PLTE\` / \`tRNS\` / IDAT CRC 错误、IDAT 解压失败 → 抛 \`UNSUPPORTED_EDIT_TECHNIQUE\` |
| U4 | 16 位颜色类型 6 与 4：每个样本等于 \`min(255, (v16 + 128) >> 8)\`，含 0x0000、0x007F、0x0080、0x00FF、0x7F80、0xFF7F、0xFFFF；GA 展开 R = G = B；大端字节序正确；五种行滤波（bpp 8 / 4）一致 |
| U5 | 16 位损坏：CRC 错误、解压长度不符、滤波字节 > 4、带 \`tRNS\` → 抛 \`UNSUPPORTED_EDIT_TECHNIQUE\` |
| U6 | 子集外返回 \`null\`：颜色类型 0 + \`tRNS\`、颜色类型 2 + \`tRNS\`、隔行的调色板 / 16 位、奇数尺寸的调色板 / 16 位、APNG \`acTL\` |
| U7 | 回归：8 位颜色类型 6 / 4 解码结果与 G27 语义一致（既有 G27 解码器测试 / G27 D、S 用例全绿）；8 位 6 / 4 带 \`tRNS\` 仍按损坏处理 |
| U8 | \`StillRgbaImage\` 输出长度恒为 \`width * height * 4\`；同一字节重复解码结果逐字节相同（确定性） |

### 5.2 SDK 端到端 S1–S8（\`g29_palette_16bit_still_alpha_preview_export_20261219_test.dart\`；预览 = 时间线静帧合成帧，导出 = 真实 \`exportVideo\` 的 \`preEncoderRgbaDiagnostic\`，\`--concurrency=1 --timeout 2x\`）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底，8 位调色板 + \`tRNS\`（左索引透明、右索引不透明）：预览与导出逐字节一致；左半为黑，右半为 PLTE 颜色 |
| S2 | 单轨 + G15 非黑背景，调色板位深 4 + \`tRNS\`（含 alpha 128 的半透明索引）：预览与导出一致；alpha 0 处等于背景色；半透明处与 G27 §3.3 手算一致（误差 ≤ 1） |
| S3 | 多轨：上层 1 / 2 位调色板 + \`tRNS\` 静帧叠在下层视频上，预览与导出一致；透明区露出下层 |
| S4 | 16 位 RGBA（颜色类型 6）alpha 渐变，单轨黑底与 G15 背景：预览与导出一致；输出等于把降位后的 8 位 RGBA 交给 G27 合成公式的结果；opacity 0.5 只乘一次 |
| S5 | 回归：8 位 G27 透明 RGBA / GA 静帧、ffmpeg 生成的颜色类型 2 PNG、全不透明 RGBA PNG、调色板无 \`tRNS\` 的静帧，输出与基线（或 G27 输出）逐字节相同；基线含 G28 时，G28 透明静帧 + mask 输出逐字节相同 |
| S6 | 子集外：WebP、隔行调色板 / 16 位、65×37 调色板 / 16 位、颜色类型 0 / 2 + \`tRNS\`、带 transform2d 的调色板静帧，输出与基线逐字节相同，两侧一致；子集内损坏（调色板索引越界、\`tRNS\` 过长、CRC 错误、IDAT 损坏；16 位 CRC / IDAT 损坏）两侧同码且不为 \`NO_ERROR\`，按 §3.3 实测记录 |
| S7 | 16 位 GA（颜色类型 4）+ 基线含 G28 时「调色板 + \`tRNS\` 静帧 + G26 mask」「16 位 RGBA 静帧 + G26 mask」：预览与导出一致；全白 mask 时与同一静帧不带 mask 的输出逐字节相同 |
| S8 | 节目音频 PCM 在有 / 无「调色板 / 16 位透明静帧」时逐字节不变（\`captureExportProgramPcm\`），沿用 G27 R2 修正后的相同双轨布局 |

RED 预期：实现前 S1–S4、S7 的透明区输出为不透明化颜色（alpha 丢失），断言失败；迁移后的 G27 / G28 S6 在实现前也会失败。具体输出在编码 RED 阶段实测记录。

回归：\`packages/studio_document/test/preview_export_consistency/\` 与 \`packages/studio_sdk/test/preview_export_consistency/\` 全量复跑（含 G25 / G26 / G27 / G28）；\`s1_image_clip_*\`、\`s5_letterbox_*\`、\`resource_admission_test.dart\`、\`resource_preservation_test.dart\`；\`dart analyze\` 无新增问题。

---

## 6. 全局红线与静态门禁

- 零 C++、零 FFI、零 UI、不改 \`schemas/project.schema.json\`、不改 SQLite \`user_version\` 9、不改冻结测试、不改 \`remainingAcceptance\`、不改 \`LICENSE.core\`、不改 \`docs/implementation/\`、不改 \`native/studio_media/\`。
- 零新增第三方依赖；解码器继续使用 \`dart:io\` \`ZLibCodec\`（与 G27 相同，位于 \`studio_sdk\`，不进入 \`studio_document\`）。
- \`studio_document\` 不改；仍执行 \`rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/s5_still_image_alpha.dart\`，须 0 命中。
- \`git diff --stat <编码基线>..HEAD\` 只允许出现 §4 列出的文件。
- 字幕零烧录。
- 仅云端 Linux 本地 CPU 验证；不宣称预览与导出整体已一致，不宣称六端真机、付费接口、UI 或商店发行验收。
- 不推送、不合入 \`main\`、不 force-push；规划提交留在本地分支待四方互审。G29 编码须等本规划（含 §3.8 迁移）4/4 通过后，从届时最新主线另开编码分支。

---

## 7. 自审清单

- [x] 已区分已完成的 G11–G28 与剩余缺口，未把已合入项重新列为缺口；已如实记录规划基线 \`106ec318\` 之后 G28 已合入 \`f6207a1d\`，并确认解码器与 G27 测试在两者之间零差异。
- [x] 已在 \`106ec318\` 代码中定位拒绝点：\`s5_still_rgba_png_decoder.dart:86\` 只接受 8 位颜色类型 6 / 4；\`:95\` 子集外返回 \`null\`。
- [x] 已确认 G28 路径（\`f6207a1d\` \`studio_sdk.dart:1503\`）共用 \`decodeStillAlphaPng\`，扩展解码器即可同时覆盖带 mask 的情形。
- [x] 已读 G27 S6（\`:761–794\`）与 G28 S6（\`:836–848\`），确认两者把 16 位与调色板 + \`tRNS\` 作为子集外并断言基线 hash；已检索 \`docs/implementation/\` 确认这两个测试不在冻结证据中，并给出 §3.8 迁移方案。
- [x] 已用只读探针核对调色板 \`tRNS\` 语义与 16→8 转换，选定 \`min(255, (v16 + 128) >> 8)\` 并说明与 ffmpeg 的容差及「预览 == 导出」不依赖该公式。
- [x] 已明确列出子集外项：颜色类型 0 / 2 + \`tRNS\`、Adam7 隔行、WebP / APNG / AVIF、奇数尺寸、非恒等 transform2d / crop / colorBasic、转场。
- [x] 已列出文件清单、U1–U8 / S1–S8 矩阵（含 S6 子集外与损坏 fail-closed、S8 音频 PCM 不变）与静态门禁。
- [x] 未宣称整体一致、真机、付费接口或商店验收；本提交零产品代码、零测试代码、未推送、未合入。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | \`g29-palette-trns-16bit-png-still-alpha-plan-20261219.md\` | 全文新增（R1） | G27 / G28 已把调色板 + \`tRNS\` 与 16 位 RGBA / GA PNG 列为子集外，\`s5_still_rgba_png_decoder.dart:86\` 只接受 8 位颜色类型 6 / 4，这些静帧的自身 alpha 在预览与导出中都丢失 | 基于 \`106ec318\` 起草 G29：选用方案 A，在同一 \`decodeStillAlphaPng\` 中扩展调色板（颜色类型 3，位深 1 / 2 / 4 / 8，PLTE + \`tRNS\`）与 16 位（颜色类型 6 / 4）解码，统一输出 8 位直线 RGBA；16→8 采用 \`min(255, (v16 + 128) >> 8)\`；写明 RFC 2083 校验与 fail-closed 规则、G28 兼容、G27 / G28 S6 非冻结测试迁移方案、U1–U8 / S1–S8 矩阵与红线；送四方互审 | 继续清零预览与导出一致性的剩余缺口 |

| 2026-12-19 | \`g29-palette-trns-16bit-png-still-alpha-plan-20261219.md\` | R2（编码落地与自验记录） | 规划 R1（\`55165660\`，4/4 通过，含 §3.8 迁移 4/4 确认）；编码前调色板 + \`tRNS\` 与 16 位 RGBA / GA PNG 静帧的自身 alpha 在预览与导出中均丢失 | 基于实际编码基线 **\`ac3a0541\`**（含 G28 \`f6207a1d\` 与 XD10 Batch 25）在独立工作区 \`/workspace/studio-pec-g29-code-20261219\`、分支 \`jiujiu/pec-g29-palette-trns-16bit-code-20261219\` 按方案 A 先红后绿落地：原地扩展 \`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart\` 的 \`isStillAlphaPngSubsetHeader\` 与 \`decodeStillAlphaPng\`，新增颜色类型 3（位深 1/2/4/8，PLTE + 可选 tRNS，未覆盖索引 alpha=255，高位在前解包，索引越界 / 缺 PLTE / PLTE 长度非法 / paletteCount > 2^bitDepth / tRNS 过长 / tRNS 在 PLTE 之前 / 重复 PLTE 或 tRNS 均 fail-closed）与位深 16 颜色类型 6/4（大端 uint16，字节级滤波 bpp=8/4，\`min(255, (v16 + 128) >> 8)\`，带 tRNS 视为损坏）两条分支，统一输出 8 位直线 \`StillRgbaImage\`；\`studio_sdk.dart\`、\`studio_document\`、\`native/\`、UI、schema v9 零改动，G27 与 G28 两条路径经同一 \`_stillAlphaCache\` 自动获得新格式。**RED（实现前实测）**：解码器单元测试 +2 −6（U1/U3/U4 头部探针返回 false，U2 \`Null check operator used on a null value\`，U5/U8 \`Expected: not null, Actual: <null>\`；U6/U7 为子集外与回归用例，预期通过）；SDK 端到端 +3 −6（S1 透明左半实测 \`[245, 58, 57, 255]\` 而非黑；S2/S3/S4/S7 alpha 丢失；S6 损坏调色板 preview=export=\`NO_ERROR\`；S5/S8 预期通过）；迁移后的 G27 S6 与 G28 S6 均 \`Expected: [0, 0, 0, 255]\`，\`Actual: [229, 38, 57, 255]\`。**GREEN（云端 Linux 本机 CPU）**：G29 解码器单元测试 U1–U8 **8/8 通过**；G29 SDK 端到端（画布检查 + S1–S8）**9/9 通过**；S6 子集内损坏两侧同码且不为 \`NO_ERROR\`：调色板索引越界、\`tRNS\` 过长、调色板 CRC、16 位 CRC、16 位 GA CRC 均为 \`UNSUPPORTED_EDIT_TECHNIQUE\`，调色板 IDAT 与 16 位 IDAT 为 \`FFMPEG_ERROR:Generic error in an external library\`（native 先报错，符合 §3.3 口径）；S6 子集外（WebP 两侧 \`FRAME_SIZE_LIMIT\`、隔行 / 奇数尺寸调色板与 16 位、颜色类型 0/2 + tRNS、带 transform2d 的调色板静帧）与 RED 阶段记录的基线哈希逐字节相同；S8 节目音频 PCM 768000 字节，有 / 无调色板或 16 位透明静帧逐字节不变。**测试夹具的 3 处小调整（如实记录）**：(1) U1 位深 1 的调色板原为 4 项，超过规范允许的 \`2^1 = 2\` 项，改为 2 项；(2) U6 中 APNG 由 \`acTL\` 块在解码阶段判定为子集外，IHDR 头部探针无法识别，故 APNG 只断言 \`decodeStillAlphaPng\` 返回 \`null\`，不断言头部探针为 false；(3) U4 中 \`0x7F80\` 按 \`min(255, (v16 + 128) >> 8)\` 计算为 **128**，规划 §1.4 表中的 127 是 ffmpeg 输出（容差 ±1 范围内），测试期望改为 128。另：RED 基线中全不透明 16 位、隔行 / 奇数 16 位夹具按 \`(v << 8) \| v\` 编码，保持该编码不变；新的子集内 16 位用例按 \`v << 8\` 编码（降位后恰为 v）。**§3.8 迁移**：G27 SDK S6 与 G28 SDK S6 的 \`'png16'\` / \`'palette'\` 仍断言预览与导出逐字节一致，不再断言历史基线哈希，改为断言透明区为黑（G27：左半黑、右半 \`[230, 40, 60, 255]\`；G28 带 top mask：左半与右上 mask=0 处为黑、右下 \`[230, 40, 60, 255]\`）；\`'webp'\`、\`'interlaced'\`、\`'odd'\`、transform / crop 用例保持原基线断言；历史基线常量（G27 \`s6-png16\` \`315e18e1…\`、\`s6-palette\` \`71240e4e…\`；G28 \`s6-png16\` \`03f68f21…\`、\`s6-palette\` \`569e6ac7…\`）注释保留不删；未引入运行时开关。**静态检查与回归（均从仓库根目录运行）**：\`dart analyze\` 对解码器与两个新 G29 测试文件 \`No issues found!\`（删除了从 G27 复制来的未使用 \`_setBackground\` / \`_previewDoc\` 及其仅有的调用方 \`_timeOfFrame\`）；G26 + G27 + G28 SDK 回归 **26/26 通过**；\`studio_document\` 的 \`preview_export_consistency/\` **447/447 通过**；\`s1_image_clip_encode_export\`、\`s1_image_clip_program_frame\`、\`s5_letterbox_native_image_stack\`、\`s5_letterbox_stack_does_not_cover_lower\`（均位于 \`packages/studio_sdk/test/preview_export_consistency/\`）通过；\`resource_preservation_test.dart\` **+3 −2**，两处失败均为子进程 \`dart run\` 等待超时（\`TimeoutException\`），在 \`ac3a0541\` 干净基线的独立检出上同样复现 +3 −2，属既有问题，与本刀无关；\`resource_admission_test.dart\` +1 −1，失败为既有的 \`EMBEDDED_AUDIO_EXPORT_PREVIEW_MISMATCH\`；\`rg\` 检查 \`studio_document/lib/s5_still_image_alpha.dart\` 的 \`dart:io\` / \`dart:ffi\` / \`package:flutter/\` 为 0 命中；\`git diff --name-only ac3a0541\` 只含 §4 列出的 6 个文件。**诚实口径**：仅云端 Linux 本机 CPU 验证；**预览与导出整体仍然不一致**（颜色类型 0/2 + tRNS、隔行、WebP / APNG、奇数尺寸、transform / crop / colorBasic / 转场、单轨实时播放等仍未解决）；不宣称六端真机、付费接口、UI 已接线或商店发行验收；未推送、未合入。 |
