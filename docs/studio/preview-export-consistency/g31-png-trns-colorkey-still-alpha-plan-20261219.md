# PEC G31 纯文档规划：灰度 PNG（颜色类型 0）与 RGB 真彩 PNG（颜色类型 2）带 \`tRNS\` 色键透明的静帧自身 alpha，在时间线预览与真实 encodeS1 导出中一致保留（2026-12-19 Asia/Shanghai）

> **状态**：纯文档规划（R1，待四方审阅齐 4/4，且 §3.8 既有非冻结测试迁移获四方明确确认后，再进入编码）。
> **阶段**：Stage 1 规划设计（Superpowers：\`brainstorming\` + \`writing-plans\`）。本提交仅 1 份纯文档，零产品代码、零测试代码、未推送、未合入。
> **基线**：**\`5ab6b882\`**（已合入 PEC G29 \`22602ef6\`、P0-C UI Batch 27 \`785279fd\`、XD10 Batch 26 \`5ab6b882\`）。规划工作区 \`/workspace/studio-pec-g31-plan-20261219\`，分支 \`jiujiu/pec-g31-png-trns-colorkey-plan-20261219\`，\`remote.origin.pushurl = DISABLED\`。下文行号均以 \`5ab6b882\` 为准。
> **与其他在审线的关系**：PEC G30 编码 \`9007f745\`（基于 \`785279fd\`，已送审）改 \`studio_sdk.dart\`、\`studio_document\` 的 \`s5_clip_mask.dart\` / \`s5_upper_dissolve_layer.dart\`、G26 SDK 测试与新 G30 测试及 G30 规划文档，**不改** \`s5_still_rgba_png_decoder.dart\` 与 G27 / G28 / G29 测试；美术 UI Batch 28 规划 \`78b4a506\` 只含 \`docs/studio/plan/ui-batch28-p1-characters-look-preview-plan-20261219.md\`（其编码工作区 \`/workspace/studio-art-ui-batch28-p1-characters-look-code-20261219\` 起草时尚无提交）。G31 编码只改解码器、两个 G29 测试、新增两个 G31 测试与本文档，与上述两条线**文件集合不相交**，先后合入顺序不影响本规划。编码分支从届时最新主线开出。
> **命名核对**：任务描述中的 \`decodeStillRgbaPng\` 在 \`5ab6b882\` 中不存在；实际函数名为 \`decodeStillAlphaPng\`（\`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart:107\`），头部探针为 \`isStillAlphaPngSubsetHeader\`（\`:72\`）。本规划一律使用实际名称。
> **诚实口径**：**预览与导出整体仍然不一致。** 本刀只把 G29 仍列为子集外的「颜色类型 0 / 2 + \`tRNS\` 色键」静帧纳入「静帧自身 alpha」的预览与导出一致路径。颜色类型 0 / 2 **不带** \`tRNS\` 的静帧保持既有 native 路径（不替换、输出与基线逐字节相同）。Adam7 隔行、WebP / APNG、奇数尺寸、transform2d / crop / colorBasic / 转场等仍维持现状。单轨实时播放不经过 \`_previewTimelineDocument\`，不在范围。仅云端 Linux CPU 本地验证，不宣称六端真机、UI 已接线、付费接口或商店发行验收。零 C++、零 FFI、零 UI、零 schema v9 改动、零新增第三方依赖。

---

## 1. 现状与代码证据（\`5ab6b882\` 实测读取）

### 1.1 已完成、不再列为缺口

| 编号 | 已实现 | 说明 |
| --- | --- | --- |
| G11–G26 | 单轨 zoom、多轨合成、关键帧、画布背景、非最底轨转场、片段 \`mask\` | 已合入 |
| G27 | 静帧自身 alpha：8 位非隔行 RGBA（颜色类型 6）/ 灰度+alpha（颜色类型 4）PNG | 已合入 |
| G28 | G27 子集透明静帧 + G26 准入 mask | 已合入 |
| G29 | 调色板（颜色类型 3，位深 1 / 2 / 4 / 8，PLTE + \`tRNS\`）与 16 位颜色类型 6 / 4 | 已合入 \`22602ef6\` |

### 1.2 解码器现状（\`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart\`，共 309 行）

| 位置 | 现状行为 |
| --- | --- |
| \`:6–22\` 文件注释 | 写明 G27 子集（8 位颜色类型 6 / 4）与 G29 扩展（颜色类型 3、16 位 6 / 4）；\`:19–20\` 子集外返回 \`null\`，调用方保留 native 帧、不新增拒绝。 |
| \`:23–35\` \`StillRgbaImage\` | \`width\`、\`height\`、\`rgba\`（\`:31\` 注释「Row-major straight (non-premultiplied) RGBA」）、\`hasTransparency\`（\`:35\` 「at least one pixel has alpha < 255」）。 |
| \`:58\` \`_corrupt()\` | \`throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE')\`。 |
| \`:72–102\` \`isStillAlphaPngSubsetHeader\` | \`:93\` \`g27 = bitDepth == 8 && (colorType == 6 \|\| colorType == 4)\`；\`:95–97\` \`g29Palette\`；\`:98\` \`g29Sixteen\`；\`:99\` 三者都不满足即 \`false\`——**颜色类型 0（任意位深）与颜色类型 2（8 / 16 位）无论有无 \`tRNS\` 都返回 false**。\`:92\` 奇数宽高、\`:100\` \`compression != 0 \|\| filter != 0 \|\| interlace != 0\`（**Adam7 隔行拒绝**）返回 false。 |
| \`:107–108\` \`decodeStillAlphaPng\` | 头部探针为 false 时直接返回 \`null\`，**不遍历块**。因此当前颜色类型 0 / 2 的 \`tRNS\` 长度是否合法、是否位于 IDAT 之后，都不会被检查，一律 \`null\`。 |
| \`:148–152\` | 遇到 \`acTL\` / \`fcTL\` / \`fdAT\` 返回 \`null\`（APNG 视为子集外）。 |
| \`:153–162\` \`'tRNS'\` 分支 | \`:154\` 仅颜色类型 3 走 G29 规则（\`:156\` 须在 PLTE 之后、IDAT 之前、唯一）；\`:159–161\` 其余颜色类型出现 \`tRNS\` 即 \`_corrupt()\`。当前只有颜色类型 4 / 6 会到达这里；G31 纳入颜色类型 0 / 2 后必须新增分支，否则会被误判为损坏。 |
| \`:163–169\` \`'PLTE'\` 分支 | IDAT 之后出现即损坏；只为颜色类型 3 记录。 |
| \`:170–171\` | 未知关键块（首字母大写）视为损坏。 |
| \`:177\` | 缺 IEND 或 IEND 后有多余字节视为损坏。 |
| \`:190\` \`channels\` | \`colorType == 6 ? 4 : (colorType == 4 ? 2 : 1)\`——颜色类型 2 会落到 1，**G31 必须为颜色类型 2 取 3**。 |
| \`:193–202\` 行布局 | 调色板 \`rowBytes = ceil(width * bitDepth / 8)\`、bpp 1；16 位 \`bpp = channels * 2\`；其余 \`rowBytes = width * channels\`。颜色类型 0 的 1 / 2 / 4 位打包目前没有解析。 |
| \`:213–234\` | 五种行滤波按字节还原。 |
| \`:239–259\` 调色板展开 | \`:243–249\` 低位深**高位在前**解包，可复用于颜色类型 0 的 1 / 2 / 4 位样本。 |
| \`:260–265\` \`d(o)\` | 16 位大端样本降 8 位：\`min(255, (v16 + 128) >> 8)\`（\`:263–264\`）。 |
| \`:308\` | 返回 \`StillRgbaImage(width, height, rgba, transparent)\`。 |

**结论**：当前颜色类型 0 / 2（无论有无 \`tRNS\`）在 \`:99\` 被判为子集外，\`decodeStillAlphaPng\` 返回 \`null\`，SDK 保留 native 帧；带 \`tRNS\` 时色键透明在预览与导出中都丢失（native 转 YUV420P 丢弃 alpha，见 G27 §1.3），两侧彼此一致但都错。

### 1.3 SDK 调用点（\`packages/studio_sdk/lib/studio_sdk.dart\`）

| 位置 | 现状 |
| --- | --- |
| \`:18\` | \`import 's5_still_rgba_png_decoder.dart';\` |
| \`:1384\` \`_stillAlphaCache\` | 按 blob 内容 hash 缓存 \`decodeStillAlphaPng\` 结果，\`null\` 表示子集外。 |
| \`:1396–1463\` \`_applyStillAlphaIfAny\` | \`:1406\` 文档级准入 \`stillImageAlphaEligible\`（\`packages/studio_document/lib/s5_still_image_alpha.dart:24–39\`，只看 \`kind == 'image'\`、transform2d / rasterEffects、转场、mask，不看 PNG 格式）；不满足时 \`:1414–1421\` 转交 \`_applyStillAlphaMaskIfAny\`。\`:1437\` 调 \`decodeStillAlphaPng\`；\`:1440\` \`if (img == null \|\| !img.hasTransparency) return frame;\`——**解码结果全不透明时保留 native 帧**；\`:1441\` 尺寸须等于 native 帧；\`:1443–1446\` 覆盖率口径 \`composeStillAlphaCoverageLayer\`，\`:1448–1452\` 黑底口径 \`composeStillAlphaBlackComposite\`。 |
| \`:1471–1540+\` \`_applyStillAlphaMaskIfAny\` | \`:1479\` \`stillImageAlphaMaskEligible\`（\`s5_still_image_alpha.dart:118–132\`）；\`:1503\` 同样调 \`decodeStillAlphaPng\` 并共用 \`_stillAlphaCache\`；\`:1506\` 同样 \`img == null \|\| !img.hasTransparency\` 时保留 native 帧。 |
| \`:1857–1869\` | \`_previewTimelineDocument\` 采样后依次调 \`_applyStillAlphaIfAny\`、\`_applyClipMaskIfAny\`；导出 \`encodeS1\` 经同一采样路径。 |

**结论**：\`studio_sdk.dart\` **零改动**即可——G27 路径与 G28 路径共用 \`decodeStillAlphaPng\` 与缓存，只要解码器对「颜色类型 0 / 2 + \`tRNS\`」输出 8 位直线 RGBA 并正确设置 \`hasTransparency\`，两条路径自动获得支持。\`studio_document/lib/s5_still_image_alpha.dart\` 同样零改动。

### 1.4 下游合成对「色键像素 RGB」的处理

- \`composeStillAlphaCoverageLayer\`（\`s5_still_image_alpha.dart:65–81\`）：\`:74–78\` alpha == 0 时把 RGB 清零；
- \`composeStillAlphaBlackComposite\`（\`:85–111\`）：\`:107\` \`aEff == 0\` 时输出 0；
- G28 mask 版本（\`:152–213\`）同样在覆盖率为 0 时清零。

因此解码器对命中色键的像素**保留原始 RGB、只把 alpha 置 0**（直线 RGBA 约定，与 \`:31\` 一致），合成结果不受该像素 RGB 是否清零影响。

### 1.5 PNG 规范（W3C PNG 第三版 §11.3.1.1 \`tRNS\`；任务中写的 ISO/IEC 15948 §11.3.2.1 为旧版编号，内容一致）

- 颜色类型 0：\`tRNS\` 为 2 字节大端「Grey sample value」；颜色类型 2：6 字节，R / G / B 各 2 字节大端。
- 「Pixels of the specified grey sample value or RGB sample values are treated as transparent (equivalent to alpha value 0); all other pixels are to be treated as fully opaque」。**色键只有全透明或不透明两档，没有半透明。**
- 「For color types 0 or 2, two bytes per sample are used regardless of the image bit depth」；「If the image bit depth is less than 16, the least significant bits are used … decoders must mask the other bits to 0 before the value is used.」
- 「For 16-bit greyscale or truecolor data … only pixels matching the entire 16-bit values in tRNS chunks are transparent. Decoders have to postpone any sample depth rescaling until after the pixels have been tested for transparency.」——**必须在降位之前用原始样本比较。**
- 「A tRNS chunk shall not appear for color types 4 and 6」。
- §11.2.2 PLTE：「may appear for color types 2 and 6; it shall not appear for color types 0 and 4」。
- §5.6 块顺序表：\`tRNS\` 不可重复，须在 \`PLTE\` 之后（无 PLTE 时只要求在 IDAT 之前）、第一个 IDAT 之前。
- 合法位深：颜色类型 0 为 1 / 2 / 4 / 8 / 16；颜色类型 2 为 8 / 16。

### 1.6 只读格式探针（规划阶段，云端 Linux，ffmpeg 7.1.6 与 Pillow，不改代码；脚本位于 \`/workspace/pec-g31-probe/\`，不入库）

16×8 夹具，灰度按 \`(x + y) % (2^bd)\` 取值：

| 夹具 | 规范要求 | Pillow 实测 | ffmpeg 7.1.6 实测 |
| --- | --- | --- | --- |
| 灰度 1 位 + \`tRNS\` 键 0 / 1 | 原始样本等于键 → alpha 0 | 符合 | **alpha 全 255**（丢弃色键） |
| 灰度 2 位 + \`tRNS\` 键 0 | 同上 | 符合 | 符合 |
| 灰度 2 位 + \`tRNS\` 键 1 | 原始样本 1 → alpha 0 | **不符**：键 1 无像素透明；键写 85（= 1 缩放后的 8 位值）才透明 | **不符**：键 1 与键 85 都无像素透明 |
| 灰度 4 位 + \`tRNS\` 键 0 | 同上 | 符合 | 符合 |
| 灰度 4 位 + \`tRNS\` 键 1 / 7 | 原始样本等于键 → alpha 0 | **不符**：键 17 / 119（缩放后值）才透明 | **不符**：均无像素透明 |
| 灰度 8 位 + \`tRNS\` | 同上 | 符合（高位字节非 0 时被忽略，与「mask 高位」一致） | 符合 |
| 灰度 16 位 + \`tRNS\` 键 0x1234 | 原始 16 位样本 0x1234 → alpha 0 | 16 位模式无法直接读 alpha | 符合：0x1234 → alpha 0，0x1235 / 0x1233 → 255；键 0x0100 → 该样本 alpha 0 |
| RGB 8 位 + \`tRNS\` | 三通道都相等 → alpha 0 | 符合 | 符合 |
| RGB 16 位 + \`tRNS\` 键 (0x1234, 0x5678, 0x9abc) | 原始 16 位三元组相等 → alpha 0 | 无法直接读 alpha | 符合：(0x1235, …) 不透明 |
| 灰度 \`tRNS\` 长度 1 / RGB \`tRNS\` 长度 2、5 | 非法 | 报错「Truncated tRNS chunk」 | 不报错，alpha 全 255 |
| 灰度 \`tRNS\` 长度 3 / RGB \`tRNS\` 长度 7 | 非法 | 忽略，全不透明 | 不报错，全不透明 |
| \`tRNS\` 位于 IDAT 之后 | 非法顺序 | 仍应用色键 | 忽略 |

**结论**：
1. 外部工具对 2 / 4 位灰度色键与非法 \`tRNS\` 的处理彼此不一致，**不能作为验收基准**；G31 以规范为准（原始样本比较、降位之前比较、非法长度与顺序 fail-closed），预览与导出共用同一解码结果，两侧逐字节一致不依赖外部工具。
2. native（ffmpeg）路径对灰度 1 位与 2 / 4 位非零键的 \`tRNS\` 丢弃色键，这也解释了基线为何丢失色键透明。
3. 低位深灰度缩放为 8 位：Pillow / ffmpeg 输出 2 位 0/1/2/3 → 0/85/170/255，4 位 v → v×17，即 \`sample * 255 / ((1 << bitDepth) - 1)\`（整除，结果恰为整数）。

### 1.7 既有测试影响（关键）

| 测试 | 位置 | 现状断言 | G31 影响 |
| --- | --- | --- | --- |
| G29 解码器单元测试 U6 | \`packages/studio_sdk/test/preview_export_consistency/g29_palette_16bit_png_decoder_20261219_test.dart:316\` 「U6: out-of-subset inputs return null」 | \`:320\` \`'colour type 0 + tRNS'\`（8 位灰度，样本全 7，\`tRNS = [0, 0]\`）；\`:321\` \`'colour type 2 + tRNS'\`（8 位 RGB，样本全 7，\`tRNS\` 6 字节全 0）；\`:334\` 断言 \`isStillAlphaPngSubsetHeader\` 为 false；\`:336\` 断言 \`decodeStillAlphaPng\` 为 \`null\` | **会失败**：G31 后这两类头部探针为 true，解码返回 \`StillRgbaImage\`（夹具中无像素命中键 0，结果全不透明，\`hasTransparency == false\`）。必须迁移，见 §3.8 |
| G29 SDK 端到端 S6 | \`packages/studio_sdk/test/preview_export_consistency/g29_palette_16bit_still_alpha_preview_export_20261219_test.dart:935\` | \`:945\` \`'gray-trns'\`：8 位灰度，样本全 90，\`tRNS = [0, 0]\`（键 0，**无像素命中**）；\`:946\` \`'rgb-trns'\`：8 位 RGB，像素全 \`[230, 40, 60]\`，\`tRNS = [0, 230, 0, 40, 0, 60]\`（**全部命中**）；\`:963\` \`expectBaseline('s6-' + e.key, pre)\`；基线常量 \`:739\` \`'s6-gray-trns'\` = \`sha256:99a06a16…\`，\`:740\` \`'s6-rgb-trns'\` = \`sha256:79af23ed…\` | \`'rgb-trns'\` **会失败**（全部透明，单轨黑底输出变黑）；\`'gray-trns'\` 预计**仍通过**（无像素命中 → \`hasTransparency == false\` → \`:1440\` 保留 native 帧，输出等于基线），但注释语义需更新。见 §3.8 |
| G27 SDK S6 | \`g27_still_image_alpha_preview_export_20261219_test.dart:763–859\` | 子集外用例为 webp / png16 / interlaced / palette / odd / transform，无颜色类型 0 / 2 + \`tRNS\` | 不受影响 |
| G28 SDK S6 | \`g28_still_alpha_clip_mask_preview_export_20261219_test.dart:838–926\` | webp / png16 / palette / odd，无颜色类型 0 / 2 + \`tRNS\` | 不受影响 |
| G29 SDK S5 | \`g29_palette_16bit_still_alpha_preview_export_20261219_test.dart:899–933\` | \`:902\`、\`:906\` ffmpeg 生成的 RGB PNG（颜色类型 2，无 \`tRNS\`）断言基线 \`'s5-rgb'\` | 不受影响：无 \`tRNS\` 的颜色类型 2 按 §3.3 返回 \`null\`，保持 native 路径 |
| 其他 | 全仓 \`*_test.dart\` 检索 \`decodeStillAlphaPng\` / \`isStillAlphaPngSubsetHeader\` | 只有 G29 解码器单元测试直接调用 | 无其他直接断言 |

**冻结判定**：在 \`5ab6b882\` 的 \`docs/\` 下检索 \`g29_palette_16bit\`，只在 \`docs/studio/preview-export-consistency/g29-palette-trns-16bit-png-still-alpha-plan-20261219.md\` 出现；\`docs/implementation/\` 无命中。因此两个 G29 测试是本线自有的**非冻结测试**，允许按 G29 / G30 §3.8 先例做有记录的迁移，并随本规划一并送四方确认。

**结论：需要 §3.8 迁移**（G29 解码器 U6 两条用例，G29 SDK S6 的 \`'rgb-trns'\`，以及 \`'gray-trns'\` 的注释）。

---

## 2. 方案比较

| 方案 | 做法 | 优点 | 缺点 | 结论 |
| --- | --- | --- | --- | --- |
| A | 在 \`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart\` 内原地扩展 \`isStillAlphaPngSubsetHeader\` 与 \`decodeStillAlphaPng\`：新增颜色类型 0（位深 1 / 2 / 4 / 8 / 16）与颜色类型 2（位深 8 / 16）分支，**仅当文件含 \`tRNS\` 时**输出 8 位直线 RGBA（命中色键 alpha 0，否则 255）；无 \`tRNS\` 时返回 \`null\` 保持 native 路径；\`studio_sdk.dart\`、\`studio_document\`、\`native/\` 不改；按 §3.8 迁移 G29 两个非冻结测试 | 零 C++、零 FFI、零 schema、零新依赖、零 UI；G27 与 G28 两条路径共用同一解码器与缓存；预览与导出共用 \`_previewTimelineDocument\`，天然逐字节一致；无 \`tRNS\` 的灰度 / RGB 静帧（最常见的普通图片）完全不进入新路径，零行为变化、零额外开销；可复用 G29 的低位深高位在前解包与 16→8 公式 | 需要迁移 2 个非冻结 G29 测试；解码器需先判断是否含 \`tRNS\` | **选用** |
| B | 新增独立文件 \`s5_still_colorkey_png_decoder.dart\`，在 SDK 两处调用点先试既有解码器、再试新解码器 | 不改既有解码器 | 需改 \`studio_sdk.dart\` 两处调用点与缓存写入；签名、CRC、块遍历、zlib、行滤波逻辑重复；与 G30 改动的 \`studio_sdk.dart\` 产生文件冲突；回归面更大 | 否决 |
| C | 修改 native C++，让预览 / 覆盖率出口保留 alpha 平面并正确处理灰度色键 | 可一次覆盖隔行、WebP 等 | 触及 C++ 与 FFI 输出契约，需重建各平台 native 库，违反零 C++ 红线；§1.6 显示 ffmpeg 本身对部分灰度色键处理不符合规范 | 否决（保留为后续扩大子集候选） |

---

## 3. 技术规格

### 3.1 准入子集（G31 v1）

文档级条件与 G27 §3.1（无 mask）/ G28 §3.1（带 G26 准入 mask）完全相同：\`kind == 'image'\`；采样时刻无 transform2d / crop / colorBasic；不在转场窗口；解码后至少一个像素 alpha < 255；解码尺寸等于 native 帧尺寸；宽高均为偶数且在 1–8192；opacity 允许。

PNG 头部条件在 G27 + G29 子集基础上**新增**（均要求压缩方法 0、滤波方法 0、非隔行 interlace = 0、偶数尺寸）：

| 类别 | IHDR 条件 | \`tRNS\` 要求 |
| --- | --- | --- |
| K0：灰度 + 色键 | 颜色类型 0，位深 ∈ {1, 2, 4, 8, 16} | 必须存在合法 \`tRNS\`（2 字节）；不存在 \`tRNS\` → 返回 \`null\`（子集外，保持 native 路径） |
| K2：RGB 真彩 + 色键 | 颜色类型 2，位深 ∈ {8, 16} | 必须存在合法 \`tRNS\`（6 字节）；不存在 → 返回 \`null\` |

颜色类型 0 位深 16 以外的非法组合、颜色类型 2 位深 1 / 2 / 4（规范非法）不纳入，保持 \`null\`。

\`isStillAlphaPngSubsetHeader\` 只看 IHDR，无法知道是否含 \`tRNS\`。因此对 K0 / K2 头部，探针返回 true 只表示「可能属于 G31 子集」；是否含 \`tRNS\` 由 \`decodeStillAlphaPng\` 在块遍历后决定。文档注释须写明这一点。

### 3.2 无 \`tRNS\` 时保持不透明快速路径（关键约束）

- K0 / K2 头部但文件**不含** \`tRNS\` 块：\`decodeStillAlphaPng\` 返回 \`null\`，**即使文件其他部分损坏也不抛错**。实现上对 K0 / K2 先做一次只读块类型扫描（只按长度跳块，检查边界），未发现 \`tRNS\` 即返回 \`null\`，不进入 CRC / 解压校验。这样普通灰度 / RGB 静帧（含损坏文件）的行为与 \`5ab6b882\` 逐字节相同，native 原有的成功或报错结果不变。
- 扫描发现 \`tRNS\` 后，才进入完整校验；此后任何损坏都 fail-closed。
- 含 \`acTL\` / \`fcTL\` / \`fdAT\` 的 APNG 返回 \`null\`（沿用 \`:148–152\`）。

### 3.3 解码规则

通用块校验沿用 G27 / G29：逐块 CRC32；块类型字节合法、保留位为 0；IHDR 唯一且居首；IDAT 连续；IEND 长度 0 且在 IDAT 之后；IEND 之后不得有多余字节；未知关键块视为损坏；zlib 解压失败或解压长度不符视为损坏；行滤波字节 > 4 视为损坏。

**\`tRNS\` 校验（K0 / K2）**
1. 至多一个；重复 → 损坏。
2. 必须在第一个 IDAT 之前；IDAT 之后 → 损坏。
3. 若存在 \`PLTE\`，\`tRNS\` 必须在 \`PLTE\` 之后；否则损坏。
4. 长度：颜色类型 0 必须恰为 2；颜色类型 2 必须恰为 6。其他长度 → 损坏。
5. \`tRNS\` CRC 错误 → 损坏。

**\`PLTE\` 校验**
- 颜色类型 2：允许建议调色板，须在 IDAT 之前、至多一个（沿用 \`:163–164\`）。
- 颜色类型 0：规范禁止 \`PLTE\`；在含 \`tRNS\` 的 K0 文件中出现 \`PLTE\` → 损坏。

**键值读取**
- K0：\`key = (tRNS[0] << 8) | tRNS[1]\`；位深 < 16 时 \`key &= (1 << bitDepth) - 1\`（规范要求 mask 高位）。
- K2：\`keyR\`、\`keyG\`、\`keyB\` 各 2 字节大端；位深 8 时各自 \`&= 0xff\`。

**样本读取与比较（均在降位 / 缩放之前）**
- K0 位深 1 / 2 / 4：行字节数 \`ceil(width * bitDepth / 8)\`，滤波 bpp = 1；每字节高位在前解包（同 \`:243–249\`），行末填充位忽略。原始样本 \`s ∈ [0, 2^bitDepth - 1]\`；\`s == key\` → alpha 0，否则 255。8 位灰度值 \`g8 = s * 255 ~/ ((1 << bitDepth) - 1)\`（1 位 0/255，2 位 ×85，4 位 ×17）。
- K0 位深 8：\`rowBytes = width\`，bpp = 1；\`g8 = s\`。
- K0 位深 16：\`rowBytes = width * 2\`，bpp = 2；原始 \`s16 = (hi << 8) | lo\`；\`s16 == key\` → alpha 0；\`g8 = min(255, (s16 + 128) >> 8)\`（同 \`:263–264\`）。输出 R = G = B = \`g8\`。
- K2 位深 8：\`rowBytes = width * 3\`，bpp = 3；\`(r, g, b) == (keyR, keyG, keyB)\` → alpha 0；RGB 原样输出。
- K2 位深 16：\`rowBytes = width * 6\`，bpp = 6；原始 16 位三元组全等 → alpha 0；各通道按 \`min(255, (v16 + 128) >> 8)\` 降位。
- \`channels\`（\`:190\`）须为颜色类型 2 取 3。
- 输出为 8 位**直线** RGBA；命中色键的像素 RGB 保留解码值，alpha = 0（§1.4：下游在 alpha 0 处清零 RGB）。
- \`hasTransparency\` = 至少一个像素命中色键。无像素命中时 \`hasTransparency == false\`，SDK \`:1440\` / \`:1506\` 保留 native 帧，输出与基线逐字节相同。

### 3.4 子集外：维持现状（不新增拒绝）

| 情形 | 处理 |
| --- | --- |
| 颜色类型 0 / 2，无 \`tRNS\` | \`null\`，保留 native 帧，逐字节等于基线 |
| 颜色类型 0 / 2 + \`tRNS\`，无像素命中色键 | 解码成功但 \`hasTransparency == false\`，保留 native 帧，逐字节等于基线 |
| Adam7 隔行（\`interlaceMethod != 0\`）的任何颜色类型，含 0 / 2 + \`tRNS\` | 头部探针 false → \`null\`，保留 native 帧 |
| 奇数宽或高的 0 / 2 + \`tRNS\` | \`null\`，保留 native 帧 |
| APNG | \`null\`，保留 native 帧 |
| WebP / AVIF / GIF / JPEG 静帧 | \`null\`，保留 native 帧 |
| 带 transform2d / crop / colorBasic / 转场的 0 / 2 + \`tRNS\` 静帧 | 文档级准入不通过，保留 native 帧后走既有逻辑，逐字节等于基线 |

「保留 native 帧」表示这些静帧的 alpha 仍然丢失（或不需要 alpha），是已知未解决缺口或既有正确行为，不粉饰为通过。

**fail-closed**：K0 / K2 头部、含 \`tRNS\`，但出现 §3.3 任一损坏条件时，预览与导出两侧同抛 \`UNSUPPORTED_EDIT_TECHNIQUE\`（沿用既有码）。沿用 G27 R2 口径：若 native 在采样阶段已对同一文件报错，以 native 错误先返回为准，两侧错误码必须相同且不为 \`NO_ERROR\`；编码阶段逐项实测并在 R2 记录。

### 3.5 合成与施加位置

- 输出仍为 \`StillRgbaImage\`，G27 \`composeStillAlphaCoverageLayer\` / \`composeStillAlphaBlackComposite\` 与 G28 \`composeStillAlphaMaskCoverageLayer\` / \`composeStillAlphaMaskBlackComposite\` 直接消费，数学不变。
- 单轨黑底 \`layerCoverage = false\`；单轨 G15 \`SetSequenceBackgroundRgba\` 非黑背景与多轨堆叠（含 PiP）\`layerCoverage = true\`。
- \`studio_sdk.dart\` 调用点（\`:1437\`、\`:1503\`）与 \`_stillAlphaCache\` 不变。
- 既有 G27 / G29 分支（颜色类型 6 / 4 / 3）逐字节不变：新增分支只在颜色类型 0 / 2 时进入。

### 3.6 与 G28 的兼容

K0 / K2 透明静帧若带 G26 准入 mask，经 \`_applyStillAlphaMaskIfAny\`（\`:1503\`）调用同一 \`decodeStillAlphaPng\`，自动得到「色键 alpha × mask 覆盖率」。

### 3.7 仍未解决的缺口

Adam7 隔行 PNG；WebP / APNG / AVIF；奇数尺寸；带 transform2d / crop / colorBasic / 转场的透明静帧；G26 mask + 非恒等 crop / colorBasic / transform2d；非叠化转场窗口内的 mask；单轨实时播放；视频轨 \`blendMode\`；倒放 / 定格；4:2:0 色度差值。

### 3.8 既有非冻结测试的迁移（需四方明确确认）

原则：不删除用例，不放宽「两侧一致」要求；只把进入 G31 子集的用例从「子集外」改为「G31 行为正确」，仍属子集外的用例保持原断言。

1. **G29 解码器单元测试 U6**（\`g29_palette_16bit_png_decoder_20261219_test.dart:316–338\`，非冻结）：
   - \`:320\` \`'colour type 0 + tRNS'\` 与 \`:321\` \`'colour type 2 + tRNS'\` 从 \`out\` 子集外集合移出，改为独立断言：\`isStillAlphaPngSubsetHeader\` 为 true；\`decodeStillAlphaPng\` 非 \`null\`；因夹具样本全 7、键全 0，无像素命中，全部像素 alpha 255、\`hasTransparency == false\`；灰度输出 RGB = 7，RGB 输出 = \`[7, 7, 7]\`；
   - U6 其余用例（颜色类型 3 位深 16、隔行调色板 / 16 位、奇数尺寸、APNG、非 PNG）保持原断言；
   - 测试名与注释同步注明「颜色类型 0 / 2 + tRNS 自 G31 起属于子集」。
2. **G29 SDK 端到端 S6**（\`g29_palette_16bit_still_alpha_preview_export_20261219_test.dart:935–964\`，非冻结）：
   - \`:946\` \`'rgb-trns'\`（全部像素命中色键）：仍断言预览与导出逐字节一致；不再调用 \`expectBaseline('s6-rgb-trns', …)\`，改为断言单轨黑底输出全部为 \`[0, 0, 0, 255]\`；
   - \`:945\` \`'gray-trns'\`（无像素命中色键）：保留 \`expectBaseline('s6-gray-trns', pre)\`，注释改为「G31 起进入子集，但无像素命中色键，\`hasTransparency == false\`，保留 native 帧，输出与基线相同」；编码 RED / GREEN 阶段实测确认，若实测不符则停止并报告，不擅自改断言；
   - \`:739–740\` 的 \`'s6-gray-trns'\` / \`'s6-rgb-trns'\` 基线常量保留不删，\`'s6-rgb-trns'\` 加注释「G31 起该格式色键生效，常量仅作历史记录」；
   - 其余子集外用例（webp、隔行、奇数、transform）保持原断言。
3. **请四方审阅者（字幕导出、音频、跨端、美术设计）明确确认**：同意按上述方式迁移两个非冻结 G29 测试中关于「颜色类型 0 / 2 + \`tRNS\`」的断言。未获明确确认前不进入编码。
4. 迁移前后的断言差异在 G31 编码 R2 中逐条列出，供四方复核。不新增运行时开关维持旧断言。

### 3.9 错误码

沿用既有码，不新增：\`UNSUPPORTED_EDIT_TECHNIQUE\`、\`MASK_MEDIA_UNSUPPORTED\`、\`FFMPEG_ERROR\`、\`REF_NOT_FOUND\`、\`BLOB_HASH_MISMATCH\`、\`PREVIEW_FRAME_INVALID\`、\`FRAME_SIZE_LIMIT\`。

---

## 4. 编码阶段文件清单（TDD 先红后绿）

1. **修改** \`packages/studio_sdk/lib/s5_still_rgba_png_decoder.dart\`：
   - \`isStillAlphaPngSubsetHeader\`（\`:72–102\`）：\`:99\` 放宽，新增 K0 / K2 头部（§3.1）；
   - \`decodeStillAlphaPng\`（\`:107–309\`）：K0 / K2 先扫描是否含 \`tRNS\`（§3.2）；\`:153–162\` 新增颜色类型 0 / 2 的 \`tRNS\` 分支；\`PLTE\` 对颜色类型 0 的禁止；\`:190\` 颜色类型 2 取 3 通道；新增 K0 / K2 行布局与展开（§3.3）；
   - 更新文件注释，写明 G31 扩展与「头部探针 true 不等于含 tRNS」。
2. **新增** 解码器单元测试 \`packages/studio_sdk/test/preview_export_consistency/g31_png_trns_colorkey_decoder_20261219_test.dart\`（U1–U8）。
3. **新增** SDK 端到端测试 \`packages/studio_sdk/test/preview_export_consistency/g31_png_trns_colorkey_still_alpha_preview_export_20261219_test.dart\`（S1–S7）。
4. **迁移**（§3.8）G29 解码器 U6 与 G29 SDK S6。
5. **修改记录**：在本文档追加 R2 编码与验证记录。

**零改动**：\`packages/studio_sdk/lib/studio_sdk.dart\`、\`packages/studio_document/\`（含 \`s5_still_image_alpha.dart\`、\`s5_clip_mask.dart\`、\`s5_upper_dissolve_layer.dart\`）、\`native/\`（含 \`native/studio_media/\`）、\`packages/studio_editor_ui/\`、\`packages/studio_prefab_assets/\`、\`studio_peer_*\`、\`schemas/project.schema.json\`、SQLite \`user_version = 9\`、\`LICENSE.core\`、\`docs/implementation/\`、\`remainingAcceptance\`、冻结测试、G27 / G28 测试、G29 其余用例、音频、字幕、跨端。

**文件冲突核对**：G30 编码 \`9007f745\` 改动文件为 G30 规划文档、\`s5_clip_mask.dart\`、\`s5_upper_dissolve_layer.dart\`、G30 文档层测试、\`studio_sdk.dart\`、G26 SDK 测试、G30 SDK 测试；美术 UI Batch 28 规划 \`78b4a506\` 只含其规划文档（后续编码预计涉及 \`studio_prefab_assets\` / \`studio_editor_ui\`）。与上面 G31 清单**零交集**。

编码时用 \`rg\` 复核其他既有测试是否断言颜色类型 0 / 2 静帧输出；若有受影响断言，单独列出并送四方确认，不擅自改写。

---

## 5. TDD 测试矩阵

### 5.1 解码器单元测试 U1–U8（\`g31_png_trns_colorkey_decoder_20261219_test.dart\`，直接调用 \`decodeStillAlphaPng\` / \`isStillAlphaPngSubsetHeader\`，测试内自带 PNG 编码器，覆盖五种行滤波）

| 编号 | 断言 |
| --- | --- |
| U1 | 灰度位深 1 / 2 / 4 / 8 + \`tRNS\`：原始样本等于键 → alpha 0，否则 255；2 / 4 位使用**非零且非最大值**的键（如 2 位键 1、4 位键 7），证明按原始样本而非缩放后 8 位值比较；灰度 8 位值等于 \`s * 255 ~/ ((1 << bd) - 1)\`；命中像素 RGB 保留；五种行滤波结果一致 |
| U2 | 灰度 16 位 + \`tRNS\`：键 0x1234 只命中原始样本 0x1234，0x1235 / 0x1233 不命中（即使降位后同为 18）；键 0x0100 命中 0x0100 而不命中 0x0080；灰度按 \`min(255, (v16 + 128) >> 8)\`；大端正确 |
| U3 | RGB 位深 8 与 16 + \`tRNS\`：三通道全部相等才透明，任一通道相差 1 不透明；16 位按原始 16 位三元组比较（降位后相同但原始不同的像素不透明），各通道按 G29 公式降位；键高位字节在 8 位时按规范 mask |
| U4 | 无 \`tRNS\` 的颜色类型 0（各合法位深）与颜色类型 2（8 / 16 位）→ \`decodeStillAlphaPng\` 返回 \`null\`；此类文件即使 CRC / IDAT 损坏也返回 \`null\`（§3.2 不透明快速路径，行为与基线相同） |
| U5 | 含 \`tRNS\` 但无像素命中 → 非 \`null\`，\`hasTransparency == false\`，全部 alpha 255 |
| U6 | 损坏（K0 / K2 头部且含 \`tRNS\`）：灰度 \`tRNS\` 长度 1 / 3、RGB \`tRNS\` 长度 2 / 5 / 7、\`tRNS\` 在 IDAT 之后、重复 \`tRNS\`、\`tRNS\` 在 \`PLTE\` 之前（颜色类型 2）、颜色类型 0 出现 \`PLTE\`、\`tRNS\` CRC 错误、IDAT CRC 错误、IDAT 解压失败、解压长度不符、滤波字节 > 4 → 抛 \`UNSUPPORTED_EDIT_TECHNIQUE\` |
| U7 | 子集外返回 \`null\`：Adam7 隔行的 0 / 2 + \`tRNS\`、奇数尺寸的 0 / 2 + \`tRNS\`、APNG \`acTL\` + 0 / 2 + \`tRNS\`、颜色类型 2 位深 4（规范非法） |
| U8 | 回归与确定性：8 位颜色类型 6 / 4、调色板 + \`tRNS\`、16 位 6 / 4 解码结果与 G29 语义一致；8 位 6 / 4 带 \`tRNS\` 仍按损坏处理；输出长度恒为 \`w * h * 4\`；同一字节重复解码逐字节相同 |

### 5.2 SDK 端到端 S1–S7（\`g31_png_trns_colorkey_still_alpha_preview_export_20261219_test.dart\`；预览 = 时间线静帧合成帧，导出 = 真实 \`exportVideo\` 的 \`preEncoderRgbaDiagnostic\`，\`--concurrency=1 --timeout 2x\`）

| 编号 | 断言 |
| --- | --- |
| S1 | 单轨黑底，8 位 RGB + \`tRNS\`（左半命中色键、右半不命中）：预览与导出逐字节一致；左半 \`[0, 0, 0, 255]\`，右半等于原 RGB |
| S2 | 单轨 + G15 \`SetSequenceBackgroundRgba\` 非黑背景：8 位灰度 + \`tRNS\` 与 4 位灰度 + 非零键 \`tRNS\`；预览与导出一致；命中处等于背景色，不命中处等于灰度值 |
| S3 | 多轨 PiP：上层 1 / 2 位灰度 + \`tRNS\`、16 位灰度 + \`tRNS\`、16 位 RGB + \`tRNS\` 静帧分别叠在下层视频上；预览与导出一致；色键透明区露出下层；16 位用例包含「降位后相同但原始不同」的像素，须不透明 |
| S4 | G26 组合：8 位 RGB + \`tRNS\` 静帧 + 上半 0 / 下半 255 的 G26 mask：预览与导出一致；色键透明处与 mask 0 处均为黑；全白 mask 时与同一静帧不带 mask 的输出逐字节相同 |
| S5 | 不透明基线回归：颜色类型 0 / 2 **无** \`tRNS\`（各合法位深，含 ffmpeg 生成的 RGB PNG）、含 \`tRNS\` 但无像素命中的 0 / 2、G27 透明 RGBA、G29 调色板 + \`tRNS\`，输出与基线（或 G27 / G29 输出）逐字节相同，两侧一致 |
| S6 | 子集外与损坏：Adam7 隔行 0 / 2 + \`tRNS\`、奇数尺寸 0 / 2 + \`tRNS\`、带 transform2d 的 RGB + \`tRNS\` 静帧，输出与 RED 阶段记录的基线逐字节相同，两侧一致；子集内损坏（\`tRNS\` 长度非法、\`tRNS\` 在 IDAT 之后、重复 \`tRNS\`、CRC 错误、IDAT 损坏）两侧同码且不为 \`NO_ERROR\`，按 §3.4 实测记录 |
| S7 | 节目音频 PCM 在有 / 无「0 / 2 + \`tRNS\` 透明静帧」时逐字节不变（\`captureExportProgramPcm\`，沿用 G29 S8 的相同双轨布局，G29 实测 768000 字节） |

RED 预期：实现前 S1–S4 的色键透明区输出为不透明颜色（alpha 丢失），断言失败；迁移后的 G29 U6 与 G29 S6 \`'rgb-trns'\` 在实现前也会失败；S5、S7 预期通过。具体输出在编码 RED 阶段实测记录。

回归：\`packages/studio_document/test/preview_export_consistency/\` 与 \`packages/studio_sdk/test/preview_export_consistency/\` 全量复跑（含 G26 / G27 / G28 / G29，及届时已合入的 G30）；\`s1_image_clip_*\`、\`s5_letterbox_*\`、\`resource_admission_test.dart\`、\`resource_preservation_test.dart\`；\`dart analyze\` 无新增问题。

---

## 6. 全局红线与静态门禁

- 零 C++、零 FFI、零 UI、不改 \`schemas/project.schema.json\`、不改 SQLite \`user_version\` 9、不改冻结测试、不改 \`remainingAcceptance\`、不改 \`LICENSE.core\`、不改 \`docs/implementation/\`、不改 \`native/studio_media/\`。
- 零新增第三方依赖；解码器继续使用 \`dart:io\` \`ZLibCodec\`（位于 \`studio_sdk\`）。
- \`studio_sdk.dart\` 与 \`studio_document\` 零改动；仍执行 \`rg -n "dart:io|dart:ffi|package:flutter/" packages/studio_document/lib/s5_still_image_alpha.dart\`，须 0 命中。
- \`git diff --stat <编码基线>..HEAD\` 只允许出现 §4 列出的文件。
- 字幕零烧录。
- 仅云端 Linux 本地 CPU 验证；不宣称预览与导出整体已一致，不宣称六端真机、付费接口、UI 或商店发行验收。
- 不推送、不合入 \`main\`、不 force-push；规划提交留在本地分支待四方互审。G31 编码须等本规划（含 §3.8 迁移）4/4 通过后，从届时最新主线另开编码分支；编码完成后再经四方审查，由啾啾核验合入 \`feat/studio-foundation-20261125\`。

---

## 7. 自审清单

- [x] 已区分已完成的 G11–G29 与剩余缺口，未把已合入项重新列为缺口；G29 §3.7 明确把「颜色类型 0 / 2 + \`tRNS\`」留作未做。
- [x] 已在 \`5ab6b882\` 逐行读取解码器（309 行），定位 \`:99\` 将颜色类型 0 / 2 排除、\`:108\` 子集外返回 \`null\`、\`:153–162\` \`tRNS\` 分支、\`:190\` \`channels\` 对颜色类型 2 会取 1。
- [x] 已核对实际函数名为 \`decodeStillAlphaPng\`，任务描述中的 \`decodeStillRgbaPng\` 不存在，并在头部如实说明。
- [x] 已读 \`studio_sdk.dart\` \`:1384\`、\`:1396–1463\`、\`:1471+\`、\`:1857–1869\`，确认 G27 与 G28 路径共用解码器，\`studio_sdk.dart\` 零改动。
- [x] 已读 G27 / G28 / G29 SDK 测试与 G29 解码器测试，确认 G29 解码器 U6 \`:320–321\` 与 G29 SDK S6 \`:945–946\` 涉及颜色类型 0 / 2 + \`tRNS\`；已检索确认这两个测试不在 \`docs/implementation/\` 冻结证据中，并写出 §3.8 迁移条款请求四方明确确认。
- [x] 已分析 \`'gray-trns'\` 夹具无像素命中色键、\`'rgb-trns'\` 全部命中，分别给出保留基线与改为全黑的迁移方式。
- [x] 已核对 PNG 规范 \`tRNS\` 规则：原始样本比较、降位前比较、低位深 mask 高位、长度 2 / 6、须在 IDAT 之前；并用只读探针记录 Pillow / ffmpeg 对 2 / 4 位灰度色键与非法 \`tRNS\` 的不一致，确定以规范为验收基准。
- [x] 已明确无 \`tRNS\` 的颜色类型 0 / 2 保持 \`null\` 与 native 路径，含损坏文件也不新增拒绝。
- [x] 已比较方案 A / B / C，选用原地扩展方案 A，否决独立文件方案 B 与 native 方案 C。
- [x] 已列出文件清单、与 G30 \`9007f745\` 及美术 UI Batch 28 \`78b4a506\` 的零文件冲突核对、U1–U8 / S1–S7 矩阵（含 PiP、G15 背景、G26 mask、无 \`tRNS\` 基线、损坏 / Adam7、音频 PCM 不变）与静态门禁。
- [x] 未宣称整体一致、真机、付费接口或商店验收；本提交零产品代码、零测试代码、未推送、未合入。

---

## 8. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-19 | \`g31-png-trns-colorkey-still-alpha-plan-20261219.md\` | 全文新增（R1） | G29 之后，灰度（颜色类型 0）与 RGB 真彩（颜色类型 2）带 \`tRNS\` 色键的静帧仍在 \`s5_still_rgba_png_decoder.dart:99\` 被判为子集外并返回 \`null\`，色键透明在预览与导出中都丢失 | 基于 \`5ab6b882\` 起草 G31：选用方案 A，在同一 \`decodeStillAlphaPng\` 中新增颜色类型 0（位深 1 / 2 / 4 / 8 / 16）与颜色类型 2（位深 8 / 16）带 \`tRNS\` 的色键解码，按规范在降位前用原始样本比较，命中 alpha 0、否则 255，统一输出 8 位直线 RGBA；无 \`tRNS\` 时返回 \`null\` 保持 native 不透明路径；非法 \`tRNS\` 长度 / 顺序 fail-closed；Adam7 仍拒绝；列出 §3.8 对 G29 解码器 U6 与 G29 SDK S6 的非冻结测试迁移确认条款、文件清单与零冲突核对、U1–U8 / S1–S7 矩阵与红线；送四方互审 | 继续清零预览与导出一致性的剩余缺口 |

---

## 9. R2 编码与验证记录（2026-12-19 Asia/Shanghai，云端 Linux 本地）

- 编码基线 `8f251558`（含 G30、美术 UI Batch 28）；分支 `jiujiu/pec-g31-png-trns-colorkey-code-20261219`；规划 `9e5d87c9` 4/4（含 §3.8 迁移四方明确确认）。方案 A 原地扩展。
- RED（实现前）：G31 解码器 U1–U8 为 +2 −6（U4、U7 为回归/子集外用例，预期通过）；G31 SDK S1–S7 为 +3 −5（S1–S4 失败，S6 因子集内损坏当前不拒绝而失败；画布探针、S5、S7 预期通过）；迁移后的 G29 解码器 +8 −1（U6 G31 迁移用例失败）、G29 SDK +8 −1（S6 `rgb-trns` 失败，实测像素 [229, 38, 59, 255]）。
- GREEN：G31 解码器 + G29 解码器 17/17；G31 SDK 8/8；G29 SDK 9/9。
- §3.8 迁移：G29 解码器 U6 的 `colour type 0 + tRNS`、`colour type 2 + tRNS` 移出子集外集合，新增「U6 (G31 migration)」断言头部探针 true、解码非 null、全 alpha 255、RGB = 7、`hasTransparency == false`，GREEN 通过。G29 SDK S6 `rgb-trns` 由 `expectBaseline('s6-rgb-trns')` 改为断言单轨黑底全为 [0, 0, 0, 255]，GREEN 实测 [0, 0, 0, 255]，哈希 `sha256:00b78d40…`；`gray-trns` 保留基线，GREEN 实测 `sha256:99a06a16…` 与基线相同；`s6-rgb-trns` 常量保留并注明仅作历史记录。
- G31 SDK 实测：S1 左 [0,0,0,255]、右 [20,180,90,255]；S2 命中处 [0,0,255,255]（背景），未命中 gray8 200、gray4 204；S3 四种上层静帧色键区均等于下层 [0,215,0,255]，16 位右侧不透明（gray16 [18,18,18]、rgb16 [18,86,155]）；S6 损坏两侧同码：长度非法 / 顺序 / 重复 / tRNS CRC / IDAT CRC 为 `UNSUPPORTED_EDIT_TECHNIQUE`，灰度 IDAT 损坏为 `FFMPEG_ERROR:Generic error in an external library`（native 先报错，两侧相同）；S7 PCM 768000 字节不变。
- 回归：`studio_document` 与 `studio_sdk` 的 preview_export_consistency 中 G26–G31 相关集合（含 G30）共 522 通过、0 失败。
- `dart analyze` 改动文件：No issues found。`s5_still_image_alpha.dart` Web 安全扫描 0 命中。
- 既有测试影响排查：除 §3.8 两个 G29 测试外，未发现其他断言颜色类型 0 / 2 静帧输出且需改写的测试。
- 仅云端 Linux 本地验证；不宣称预览与导出整体一致，不宣称真机、付费接口或商店发行验收。未推送、未合入。
