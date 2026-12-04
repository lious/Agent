# Phase 30 · 扩张旋转、观感安全、去块与嘶声套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `889996722bcbf1ea7a7b72393e7524c6b6d002db`（Phase 29 / ADR 0516）

## 1. 为什么是现在

Phase 15–29 已补齐跳切、填充词、房间声、配音对齐、花字、色键、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配（含 letterbox / pillarbox `pad`）、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪、`adeclip`、节目级书签淡化（`fade` / `afade`）、持久交付水印、开尔文白平衡、冻结帧 hold（`tpad` clone）、交付取向校正（90° 级 `transpose`）、画面锐化（`unsharp`）、通用音画延迟（`adelay`）、保持宽高的小角度水平微调（`rotate` + `ow=iw:oh=ih`）、交付镜像（`hflip` / `vflip`）、画面去带（`deband`）与单独隆隆高通（`highpass`）。Phase 29 明确把 **输出画幅扩张的 `rotate`、独立 FFmpeg `vignette`、初级 `eq`/`curves`/`hue`/`colorbalance`、`deblock`、自动 EXIF/重力取向或自拍镜像检测、负延迟** 列为残余候选；工作台上也还没有「按调用方给定角度做包围盒扩张旋转、按声明做观感闪光抑制、对压缩块效应做去块、按调用方给定截止频率做单独嘶声低通」的可 E2E 验收施加路径。海外创作者在「采集残留的歪斜/镜像/色带/隆隆已齐，还差扩张拟合、观感安全与另一类压缩/高频残留」这一步仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 验收的能力：

1. 对单路成片做调用方驱动的包围盒扩张旋转（`rotate` + 规划器算出的偶数 `ow`/`oh`），而不是 Phase 29 保持宽高、切角填充的小角度 `deskew_rotate`，也不是 90° 级 `transpose`，更不是发明地平线/EXIF 检测
2. 按调用方声明的窗口/阈值做交付观感闪光抑制（`photosensitivity`），而不是 `deflicker` 去闪，也不是规划器自己做闪光检测或出具「已判定安全」的伪结论
3. 按调用方给定的类型/块大小/阈值做画面去块（`deblock`），而不是 `deband` 去带、`hqdn3d`/`nlmeans` 降噪或 `unsharp` 锐化
4. 按调用方给定的高频截止做单独嘶声低通（`lowpass`），而不是隆隆 `highpass`，也不是 stems / voice_enhance / fx_chain 内嵌低通，更不是对白清理复合图

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 范围取舍（拒绝重做与弱替代）

以下能力已在 dest 上存在或已在 Phase 15–29 明确覆盖，**不得**再作为 Phase 30 增量重做或用弱替代冒充：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 社媒画幅适配 `social_fit`（已含 letterbox / pillarbox `scale`+`pad`）、已知黑边 `letterbox_crop`、隐私模糊/马赛克、Master QC、Brand Kit 审计、交付矩阵/预检、持久水印、交付取向 `transpose`、交付镜像 `hflip`/`vflip` | 不新做「交付加框」规划器（会塌缩进 `social_fit`）；扩张旋转改变的是包围盒，不是画幅适配或 90° 取向 |
| `deflicker`、降噪 `hqdn3d`/`nlmeans`、播出合法化、Look / LUT / tonemap / optical 胶片外观（含 `LensVignetteChromaticSpec` CPU 暗角与色散配方）、白平衡 `colortemperature`、锐化 `unsharp`、去带 `deband` | 去块不是去带、不是降噪、不是锐化；观感抑制不是去闪；不得用 `eq`/`curves`/`hue`/`colorbalance`/`vignette`/`cas` 冒充本阶段路径 |
| 解交织、稳定器、`auto_reframe`、安全区几何、片首/片尾 `fade` 书签、编辑向 `xfade`、片头/姓名条/片尾卡、冻结帧 `tpad` hold、保持宽高的小角度 `deskew_rotate` | 扩张 `rotate` ≠ deskew 保尺寸 ≠ 90° `transpose` ≠ 稳定器跟踪 |
| 切点 `acrossfade` / 切点 `afade`、节目级 `bookend_afade`、脉冲 `adeclick`、限幅 `adeclip`、对白清理（含预设 `outdoor_wind_rumble` 与内嵌 `highpass`/`lowpass`/`deesser`/`afftdn` 等复合图）、房间声、侧链闪避、响度合规、配音对齐、通用 `adelay`、stems / voice_enhance / fx_chain 内嵌 `lowpass`、单独隆隆 `highpass` | 单独嘶声 `lowpass` ≠ 隆隆高通 ≠ 对白清理复合图 ≠ 内嵌低通 ≠ 延迟垫 |
| 跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/`retime`（含 identity 路径 `setpts=1.0*PTS,fps=…` 与 `minterpolate`） | 不做「交付帧率conform」规划器（会塌缩进 `retime` identity）；不改时间线编辑语义 |
| 用 `transpose` 或 `hflip`/`vflip` 冒充扩张旋转；用保尺寸 `deskew_rotate` 改 `ow`/`oh` 冒充本路径；用 `rotw()`/`roth()` 表达式（本机 7.1.5 **无效**）；用 `hypot(iw,ih)` 大方画布冒充 AABB；用 `deband`/`hqdn3d`/`unsharp` 冒充 `deblock`；用 `deflicker` 或 `photosensitivity=bypass=1` 冒充观感抑制；用隆隆高通或对白清理/`fx_chain` 冒充嘶声低通；用 `atrim`+pad 冒充负延迟 | 拒绝 |
| 在规划器内拉起地平线检测、自动闪光/块效应/嘶声检测，或伪造 EXIF/重力取向、或出具「本片已判定安全」的伪结论 | 与隐私模糊/黑边/水印同一红线：只接受调用方已提供的角度/观感参数/去块参数/截止频率 |

**本阶段明确不取：** 自动 EXIF/重力取向或自拍镜像检测（仍属发明检测）；独立 FFmpeg `vignette` 交付暗角（optical 已有 CPU 暗角配方，弱替代风险仍在）；`eq` / `curves` / `hue` / `colorbalance` 作为独立初级调色（易与 Look / 白平衡混淆）；负延迟（本机 `adelay` 仍拒绝负数，本阶段不编造 `atrim`+pad 替代图）；交付加框 `pad`（`social_fit` 已覆盖）；交付帧率 conform（`retime` identity 已发 `fps`）；`cas` 对比度自适应锐化（会塌缩进 `unsharp`）；单独 `deesser`（已在 `fx_chain` 与对白清理中）。

本机 FFmpeg **7.1.5-0+deb13u1**（`/usr/bin/ffmpeg`）已在规划撰写时逐项核对；实现不得编造滤镜名或越界参数。已核实：

- `rotate`：`angle`/`a` 为**弧度**字符串表达式（默认 `0`）；`out_w`/`ow`、`out_h`/`oh`（默认 `iw`/`ih`）；`fillcolor`/`c`（默认 `black`）；`bilinear` boolean（默认 true）。**本机 7.1.5 实测正 `a` 为画面顺时针**（与部分文档/Phase 29 规划草稿的「正值逆时针」相反；ADR 0512 已锁定 `ffmpeg_deg = -api_deg`，本阶段必须沿用：调用方 API 正角度 = 画面逆时针）。`rotw(a)` / `roth(a)` 在本机求值失败（`invalid expression 'roth(a)'`），**禁止**写入滤镜图。包围盒必须在规划器内用有限浮点算出整数偶数宽高后再写入字面量。640×360 示例：API ±45° → `ow=708,oh=708`；±30° → `736×632`（API +30° 与 −30° 尺寸相同）；±15° 扩张为 `712×514`（对比 deskew 保 640×360）。公式：`ow = evenCeil(iw*|cos θ| + ih*|sin θ|)`，`oh = evenCeil(iw*|sin θ| + ih*|cos θ|)`，其中 `θ` 为角度绝对值（弧度），`evenCeil(x)` 先 `ceil` 再若为奇数则 +1。`|API 角度| ≥ 90°`（含 ±90 / ±180 / ±270）必须空图拒绝，不得扩张、不得用 `evenCeil` 把 90° 的 360×640 变成 362×640（`360.00000000000006` 上提偶会多 2 像素），也不得冒充 `transpose` / `hflip,vflip`
- `photosensitivity`：`frames`/`f` 2–240（默认 30）；`threshold`/`t` 从 0.1 到滤镜上限（默认 1，**更小更严**）；`skip` 1–1024（默认 1）；`bypass` boolean（默认 false）。本机对 24 fps、2.000 s、48 帧的全画幅黑白交错（约 12 Hz）实测：源帧间平均 luma 阶跃 219；`frames=30:threshold=1.0` 后平均阶跃约 6.0、峰值 64；`threshold=0.5` 平均约 2.7、峰值 24；更严预设可继续下降；时长与帧数保持 2.000 s / 48。`bypass=1` 与源位级相同，**不得**当作 `report_only` 已施加图
- `deblock`：`filter` `weak=0` / `strong=1`（默认 `strong`）；`block` 4–512（默认 8）；`alpha`/`beta`/`gamma`/`delta` 各 0–1（默认 0.098 / 0.05 / 0.05 / 0.05）；`planes` 0–15（默认 15）。本机对 mpeg4 `-qscale:v 20` 压缩的 320×180 `testsrc2`（加 x=203 非 8 网格硬边）实测：源 8 像素网格边界/块内差分比约 1.41，硬边约 211；`filter=weak:block=8` 降到约 1.22 且硬边约 209；`strong:block=8` 约 1.21 / 207；提高阈值后约 1.13 / 208。E2E **必须**用压缩块效应板，不得只用手绘 8 px 阶跃（看起来像「有意边缘」，可能被当成结构边吃掉）
- `lowpass`：`frequency`/`f` 0–999999（**默认 500 Hz**，会毁掉对白，绝不能当嘶声预设）；`poles`/`p` 1–2（默认 2）；`mix`/`m` 0–1（默认 1）；另有 `width_type`/`width`/`channels`/`normalize`/`transform`/`precision`，本规划器默认不发，除非 ADR 明确锁定。建议编译图与 29.04 对称：`[0:a]lowpass=f=<Hz>:poles=2:mix=1.0[hlp_out]`（长名关键序 `f` 然后 `poles` 然后 `mix`）

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0517–0521**，实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**，不写 ADR 文件、不实现任何增量、不派发队友。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 30.01 | 包围盒扩张旋转规划器 | `packages/studio_motion_fx/lib/src/expand_rotate/` | 0517 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p30-expand-rotate` · `feat/studio-p30-expand-rotate` |
| 30.02 | 交付观感闪光抑制规划器 | `packages/studio_interchange/lib/src/delivery_photosensitivity/` | 0518 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p30-photosensitivity` · `feat/studio-p30-photosensitivity` |
| 30.03 | 画面去块规划器 | `packages/studio_color_hdr/lib/src/deblock/` | 0519 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p30-deblock` · `feat/studio-p30-deblock` |
| 30.04 | 单独嘶声低通规划器 | `packages/studio_audio_dsp/lib/src/hiss_lowpass/` | 0520 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p30-hiss-lowpass` · `feat/studio-p30-hiss-lowpass` |
| 30.05 | Phase 30 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0521 | 导向套件 279→283+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机 `dart test`，`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-04 Asia/Shanghai，HEAD `889996722bcbf1ea7a7b72393e7524c6b6d002db`，四包均已复跑，不是沿用 Phase 29 规划稿数字；导向套件沿用 ADR 0516 的 **279**，因 dest 自 29.05 后未再改代码）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **430** |
| `studio_interchange` | **284** |
| `studio_color_hdr` | **329** |
| `studio_audio_dsp` | **391** |
| 导向工作台套件（`packages/studio_editor_ui`，ADR 0516） | **279** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。导向工作台套件在 29.05 的 **279** 基础上至少 +4（期望 **283+**）。

### 30.01 包围盒扩张旋转（ADR 0517）· 美术设计

- 克隆：`/workspace/studio-p30-expand-rotate`，分支 `feat/studio-p30-expand-rotate`（无 upstream；push URL `DISABLED`）。
- 输入：画幅、帧率、时长、调用方给定的旋转角度（以**度**入参）、可选填充色（默认黑）、可选 `bilinear`；**不得伪造地平线检测或读取 EXIF/重力**。接受开区间 `(-90, 90)` 度内的有限非零角；`0°` 走空图 + `zero_angle_empty`（`ok=true`），不得静默发 `rotate=a=0`。`|角度| ≥ 90°` 或非有限值走空图 + 明确错误（建议 `right_angle_use_orientation_or_flip`），**不夹紧到 89°**，不输出 90° 级互换画幅。
- 行为：输出确定性单路 FFmpeg `rotate` 滤镜图。必须锁定：
  - 符号与 29.01 / ADR 0512 相同：API 正角度 = 画面逆时针，`ffmpeg_deg = -api_deg`，`a=PI*<ffmpeg_deg>/180`（只准这一种弧度写法）
  - 参数序 `a:ow:oh:c:bilinear`，导出追加 `format=yuv420p`。`ow`/`oh` 为规划器算出的**十进制整数偶数字面量**，禁止 `rotw`/`roth`/`hypot`/`iw`/`ih` 表达式
  - 包围盒公式与 `evenCeil` 见 §2；输出画幅通常大于源，时长与帧率保持。四角填充调用方颜色（默认黑），源画面角点须落在输出内（E2E 用非对称色标证明未被裁掉）
- 预设至少：`expand_ccw_30deg`（API +30°）、`expand_cw_30deg`（API −30°）、`expand_ccw_45deg`、`report_only`（空图，不改像素，只回显夹紧/拒绝后的角度与计划输出宽高）。导出名若与 deskew 的 `report_only` 冲突，使用 `expandRotateReportOnlyId`（wire 仍为 `report_only`）
- 非目标：**不要修改** `social_fit/`、`deinterlace/`、`edit_transitions/`、`stabilization/`、`auto_reframe.dart`、`platform_safe_zone.dart`、`delivery/`、`caption_burnin/`、`delivery_bumpers/`、`chroma_key/`、`titles/`、`thumbnail/`、`masking/`、`matting/`、`bookend_fade/`、`freeze_hold/`、`deskew_rotate/`、`studio_prefab_assets`，也不修改 `studio_interchange` 的 `delivery_orientation/`、`delivery_flip/`。barrel 保留既有顺序，在末项 `deskew_rotate` 之后仅追加 `export 'src/expand_rotate/expand_rotate.dart';`
- E2E：动画或带非对称角标的 640×360 源（勿用首末/四角相同的纯色，否则旋转检查失去意义）；`expand_ccw_30deg` 输出 736×632，色标仍在画幅内且方位符合逆时针 30°，四角为填充色；`expand_ccw_45deg` 输出 708×708；`expand_cw_30deg` 尺寸同 30°、方位相反；时长误差 0；`report_only` 像素 SHA 与源相同；`0°` 与 `90°` 请求都不渲染「已旋转」成片
- 红线：新增 lib/测试零 `dart:io`，零 `0x7fffffffffffffff` / `1 << 63`，上限 `(1 << 53) - 1`。Dest 基线 `studio_motion_fx` **430**

### 30.02 交付观感闪光抑制（ADR 0518）· 跨端

- 克隆：`/workspace/studio-p30-photosensitivity`，分支 `feat/studio-p30-photosensitivity`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、调用方给定的 `frames` / `threshold` / `skip`（或预设）；**不得在规划器内分析帧、伪造闪光检测或出具安全鉴定**。缺合法规格 → `insufficientPhotosensitivitySpec`（或等价码），空 `filterGraph`，不输出原片冒充已抑制。参数夹紧到 §2 已核实范围；`threshold` 上限使用 dart2js 安全有限值，不得写 `FLT_MAX` 对应的 int64 字面量。
- 行为：输出确定性 FFmpeg `photosensitivity` 滤镜图。建议长名关键序 `frames`、`threshold`、`skip`，导出追加 `format=yuv420p`（例如 `[0:v]photosensitivity=frames=30:threshold=1.0:skip=1,format=yuv420p[vout]`）。不发 `enable=`。**`report_only` 必须是空图**，不得发 `bypass=1`（本机证实 `bypass=1` 像素与源相同，看起来会像「已走过该滤镜」）。不得用 `deflicker`、`tblend`、`tmix`、`eq`、`hqdn3d` 或降曝光冒充本路径。
- 预设至少：`photosens_standard`（约 `frames=30`、`threshold=1.0`、`skip=1`）、`photosens_strict`（更低 threshold，须文档化且 ≥ 0.1）、`photosens_mild`（略松于 standard，仍在合法范围）、`report_only`
- 非目标：**不要修改** `archive/`、`deliverable_matrix/`、`export_budget/`、`formats/`、`keymap/`、`letterbox_crop/`、`master_qc/`、`model/`、`privacy_blur/`、`render/`、`review/`、`roundtrip/`、`delivery_watermark/`、`delivery_orientation/`、`delivery_flip/`，也不修改 `studio_color_hdr` 的 `deflicker/`。barrel 保留既有顺序，在末项 `delivery_flip` 之后仅追加 `export 'src/delivery_photosensitivity/delivery_photosensitivity.dart';`
- E2E：合成可量化的全画幅或大面积交错闪光板（例如 320×180、24 fps、2.000 s / 48 帧的近黑/近白交错）；施加后帧间 luma 阶跃显著下降，时长与帧数保持；强度顺序 mild < standard < strict（阶跃峰值或平均下降幅度可测）；`report_only` 与空规格都不渲染「已抑制」成片，且 `report_only` 像素 SHA 与源相同。建议中间文件用无损或文档化的固定编码，避免 x264 心理视觉干扰指标
- 红线：同上。Dest 基线 `studio_interchange` **284**

### 30.03 画面去块（ADR 0519）· 字幕导出

- 克隆：`/workspace/studio-p30-deblock`，分支 `feat/studio-p30-deblock`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、`filter`（weak/strong）、`block`、`alpha`/`beta`/`gamma`/`delta`、可选 `planes`（或预设）；**不得伪造块效应检测强度**。参数夹紧到 §2 范围。
- 行为：输出确定性 FFmpeg `deblock` 滤镜图。关键序须在 ADR 锁定（建议长名：`deblock=filter=…:block=…:alpha=…:beta=…:gamma=…:delta=…`，`planes` 仅在非默认时发出）。不得用 `deband`、`hqdn3d`/`nlmeans`、`unsharp`、`eq`/`curves`/`hue`/`colorbalance`、`deflicker`、LUT/tonemap、optical CPU 外观或白平衡冒充本去块路径。也不得把本规划器扩张成去带。
- 预设至少：`subtle_deblock`（建议 `filter=weak:block=8` 与默认阈值）、`medium_deblock`（`filter=strong:block=8` 与默认阈值）、`strong_deblock`（`strong` 且略增阈值，须文档化且仍在 0–1）、`report_only`（空图，不改像素）
- 非目标：**不要修改** `denoise/`、`deflicker/`、`broadcast_legalize/`、`scopes/`、`look_match/`、`batch_match/`、`color_match/`、`color_lut.dart`、`tonemap.dart`、`optical/`、`qualifier/`、`white_balance/`、`sharpen/`、`deband/`。barrel 仅追加 `export 'src/deblock/deblock.dart';`（紧接当前末项 `deband`）
- E2E：用真实压缩引入块效应（建议 320×180 / 24 fps 的 `testsrc2` 或等价结构板，经本机 `mpeg4 -qscale:v 20` 或文档化的等价有损编码），并叠加一条**不在 8 像素网格上**的硬边（例如 x=203）。施加后 8 像素网格边界差分相对块内下降，硬边保持在文档化容差内（不得被抹成软边）；`report_only` 像素 SHA 与**已压缩源**相同。强度顺序 subtle < medium < strong 须可测（可用网格边界/块内比）。不要用手绘 8 px 阶跃板代替压缩块效应
- 红线：同上。Dest 基线 `studio_color_hdr` **329**

### 30.04 单独嘶声低通（ADR 0520）· 音频

- 克隆：`/workspace/studio-p30-hiss-lowpass`，分支 `feat/studio-p30-hiss-lowpass`（push URL `DISABLED`）。
- 输入：采样率、声道、节目时长、调用方给定的截止频率 Hz（或预设）、可选 `poles`（1 或 2）与 `mix`；**不得伪造嘶声检测或读取对白清理诊断剖面**。频率夹紧到文档化的嘶声范围（建议 `[6000, 20000]` Hz，并再夹到低于 Nyquist 的安全上限，例如 `0.9 * sr/2`；本机滤镜上限虽到 999999，但本规划器不是通用 EQ，**禁止把默认 500 Hz 或电话带宽低通当作嘶声预设**）。全零/无效截止走空图 + 明确错误或警告策略，并在文档锁定。
- 行为：输出确定性 FFmpeg `lowpass` 滤镜图（建议 `[0:a]lowpass=f=<Hz>:poles=<n>:mix=1.0[hlp_out]`，关键序与 pad 名在 ADR 钉死）。**从不**输出 `highpass`、`afftdn`、`deesser`、`adeclick`、`adeclip`、`acrossfade`、`afade`、`loudnorm`、`adelay`、房间声床，也不得调用 `DialogueCleanupPlanner` / stems / voice_enhance / fx_chain / `RumbleHighpassPlanner` API 冒充本路径。可提供 `report_only`（空图，不改 PCM）。预设 **不得** 复用对白清理已占用的 `outdoor_wind_rumble` 标识，也不得复用隆隆预设 id。
- 预设至少：`hiss_cut_8k`（约 8000 Hz，2-pole）、`hiss_cut_10k`、`hiss_cut_12k`、`report_only`
- 非目标：**不要修改** `adeclip/`、`declick/`、`edit_join_smooth/`、`dialogue_cleanup/`、`room_tone/`、`ducking/`、`loudness_conform/`、`dub_conform/`、`silence_detect.dart`、`stems/`、`voice_enhance/`、`multicam_sync/`、`bookend_afade/`、`av_delay/`、`rumble_highpass/`、`fx_chain/`。barrel 保留既有顺序（含 `rumble_highpass` 在末），仅追加 `export 'src/hiss_lowpass/hiss_lowpass.dart';`
- E2E：合成高频嘶声正弦（例如 11–12 kHz）叠加中频（例如 1000 Hz）的立体声床；施加 8k/10k/12k 低通后，高频段能量显著下降、中频峰值保持（容差文档化）；采样率与声道保持；`report_only` PCM 位级相同。12 kHz 预设应对约 11–12 kHz 嘶声仍有可测衰减，且不得把 1 kHz 峰值打下去
- 红线：同上。Dest 基线 `studio_audio_dsp` **391**

### 30.05 默认工作台总装（ADR 0521）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 动效 → 30.01 扩张旋转（隔离于 `socialFit*` / `deinterlace*` / `editTransition*` / `deliveryBumper*` / `chromaKey*` / `bookendFade*` / `freezeHold*` / `deskewRotate*` / `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`）
- 渲染队列 / 导出交付 → 30.02 观感闪光抑制（隔离于 `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` / `deliveryOrientation*` / `deliveryFlip*` / `broadcastLegalize*` / `chapterSuggest*`；合法交付施加，不挤占预制区）
- 调色 → 30.03 去块（隔离于 `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` / `deband*` / look-match / 合法化前缀）
- 混音 → 30.04 嘶声低通（隔离于 `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` / `dubConform*` / `bookendAfade*` / `avDelay*` / `rumbleHighpass*` / **`cleanup*` / `dialogueCleanup*`**，尤其不得复用 Phase 20 的 `outdoor_wind_rumble` 键或清理页，也不得复用 `p29-rumble-*`）

状态字段必须与 Phase 9–29 已有键隔离（含上表及 `captionBurnin*` / `phase27*` / `phase28*` / `phase29*` / `deskewRotate*` / `deliveryFlip*` / `deband*` / `rumbleHighpass*` / `cleanup*` / `dialogueCleanup*` 等）。建议本阶段前缀：`expandRotate*` / `p30-expand-*`、`deliveryPhotosensitivity*` / `p30-photosens-*`、`deblock*` / `p30-deblock-*`、`hissLowpass*` / `p30-hiss-*`。导向工作台套件在 29.05 的 **279** 基础上至少 +4（期望 **283+**），且必须在 `packages/studio_editor_ui` 目录下跑；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 25.05–29.05）。

## 4. 共同红线

- 公共计数保持 0/62/12/13（XD 0/8/1/1）；不得改冻结 `remainingAcceptance` 字符串、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`、或 `pubspec` 版本策略外的无关字段。
- `packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`；Web 安全 Dart 包零 `dart:io`、零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。
- 实现在独立克隆中完成；父助手隔离重放后写入 ADR、独立核验再推送。队友不得占用 ADR 编号。
- 每个增量提供 `tools/local_render_ai/<name>_e2e.sh`，模式 `100755`。Author/Committer 仅用环境变量 `Grok Bot <grok-bot@example.invalid>`，不得修改 git config。克隆不得设置可推送的 upstream（push URL `DISABLED`）。
- barrel 只追加、不重排、不覆盖 dest 既有 export。
- 规划器本身不得拉起 FFmpeg；E2E 脚本才调用 `/usr/bin/ffmpeg` 7.1.5。
- 验收仅 Linux/Web；跳过真机、付费 API、商店发行验收。
- 不得提交 `build/`、视频素材、模型权重；T-4 不做 `add_links`。

## 5. 残余范围风险与非本阶段目标

**残余候选（明确不进 Phase 30，供后续阶段评估）：**

- 独立 FFmpeg `vignette` 交付暗角——optical 已有 CPU `LensVignetteChromaticSpec`；弱替代风险仍在
- `eq` / `curves` / `hue` / `colorbalance` 作为独立初级调色施加（易与 Look / 白平衡混淆）
- 自动 EXIF/重力取向或自拍镜像检测（仍属发明检测）
- 负延迟（音频超前）——本机 `adelay` 仍拒绝负数，不在本阶段编造 `atrim`+pad
- 交付帧率 conform / `minterpolate` 补帧（`retime` identity 已覆盖 `fps`）
- 时间混合运动模糊 `tmix`（`MotionBlurShutterSpec` 已在 camera 包中，单独规划器仍可能与其重叠，留待评估）
- `silenceremove` 交付消音（`silence_detect` 只检测，切除仍是真实残余）

**不在 Phase 30 重做已有能力：** 社媒画幅适配（含加框 `pad`）、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪、`adeclip`、自动 reframe、安全区、交付矩阵/预检、Master QC、Brand Kit 审计、播出合法化、Look 迁移、LUT、色调映射、胶片光学外观、白平衡、锐化、稳定器、编辑向 `xfade` 转场、片头/姓名条/片尾卡、花字烧录、色键、矢量蒙版、人像 matting、切点交叉淡化、对白清理（含 `outdoor_wind_rumble` 复合图）、房间声、侧链闪避、响度合规、配音对齐、跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/变速 `tpad` 补帧、节目级书签 `fade`/`afade`、持久水印、冻结帧 hold、90° 交付取向、交付镜像、通用 `adelay`、保持宽高的小角度水平微调、去带、单独隆隆 `highpass`。也不把 optical 暗角、`vignette`、对白清理复用、`social_fit` 改名加框、`retime` identity 改名conform、或把 `deskew_rotate` 改 `ow`/`oh` 算进本阶段。

**派发前风险提示（供父助手）：**

- 本机 `rotate` 正 `a` 为画面**顺时针**；必须沿用 ADR 0512 的 `ffmpeg_deg = -api_deg`，不要回到 Phase 29 规划稿里「正值逆时针」的过时表述。E2E 色标方位要按 API 正 = 画面逆时针验收
- 本机 7.1.5 不接受 `rotw`/`roth`；队友若照抄通用文档会直接编译失败。`ow`/`oh` 必须是规划器算出的偶数整数字面量。`|角度|≥90°` 要拒绝，避免与 `transpose` / 镜像重叠，也避免 `evenCeil` 把精确互换画幅抬成 362×640
- `photosensitivity` 的 `threshold` 是「更小更严」；`report_only` 绝不能发 `bypass=1`。规划器只出图，不判断「这片子是否诱发光敏」
- `deblock` E2E 必须用有损压缩板 + 非网格硬边保护，不要用手绘 8 px 阶跃代替块效应
- `lowpass` 默认 500 Hz 绝不能进嘶声预设；工作台必须与 `rumbleHighpass*`、Phase 20 `cleanup*` / `dialogueCleanup*` 彻底隔离，防止用户以为是同一条 EQ 或隆隆路径
