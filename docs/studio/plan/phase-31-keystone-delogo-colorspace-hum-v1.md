# Phase 31 · 梯形校正、交付去标、色域矩阵与市电哼声套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `94a7bcefcb0bd0f4f809c6b85094a5b8908d39b5`（Phase 30 / ADR 0521）  
English theme: *Keystone, delivery delogo, colorspace-matrix, and mains-hum suite*

## 1. 为什么是现在

Phase 15–30 已补齐跳切、填充词、房间声、配音对齐、花字、色键（含键内 despill）、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配（含 letterbox / pillarbox `pad`）、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪（`hqdn3d` / `nlmeans`）、`adeclip`、节目级书签淡化（`fade` / `afade`）、持久交付水印、开尔文白平衡、冻结帧 hold（`tpad` clone）、交付取向校正（90° 级 `transpose`）、画面锐化（`unsharp`）、通用音画延迟（`adelay`）、保持宽高的小角度水平微调（`rotate` + `ow=iw:oh=ih`）、交付镜像（`hflip` / `vflip`）、画面去带（`deband`）、单独隆隆高通（`highpass`）、包围盒扩张旋转（规划器算出偶数 `ow`/`oh` 的 `rotate`）、交付观感闪光抑制（`photosensitivity`）、画面去块（`deblock`）与单独嘶声低通（`lowpass`）。Phase 30 明确把 **独立 FFmpeg `vignette`、初级 `eq`/`curves`/`hue`/`colorbalance`、自动 EXIF/重力/自拍检测、负延迟、交付帧率/`minterpolate` conform、`tmix`、`silenceremove`、`cas`、单独 `deesser`** 列为残余候选，并拒绝 `rotw`/`roth`、hypot 大方画布、`photosensitivity=bypass=1` 冒充 `report_only`、以及交付加框 `pad`。工作台上也还没有「按调用方给定四角做梯形校正、按声明矩形做交付去标、按声明矩阵做 601→709 转换、按调用方给定市电频率做窄带哼声陷波」的可 E2E 验收施加路径。海外创作者在「旋转拟合、观感安全、去块、嘶声已齐，还差镜头梯形、成片虫子/台标、标清矩阵、以及既不是隆隆也不是嘶声的 50/60 Hz 市电哼声」这一步仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 验收的能力：

1. 对单路成片做调用方驱动的梯形 / 关键石校正（`perspective`），而不是 Phase 29 保尺寸小角度 `deskew_rotate`，也不是 Phase 30 包围盒扩张 `rotate`，更不是发明角点检测或读 EXIF
2. 按调用方给定的矩形做交付去标修复（`delogo` 邻域填补），而不是隐私模糊/马赛克，也不是规划器自己找台标
3. 按调用方声明的输入/输出矩阵做 SDR 色域矩阵转换（`colorspace`，本阶段主路径为 601/170M/470BG → 709，保持 TV range），而不是 Look / 白平衡 / tonemap，也不是播出合法化的 `limiter` 限幅，更不是 Phase 11 CPU `ColorSpaceTransformSpec`
4. 按调用方给定的市电频率做单独窄带哼声陷波（`bandreject`），而不是隆隆 `highpass`、嘶声 `lowpass`，也不是对白清理 / fx_chain 复合图

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 范围取舍（拒绝重做与弱替代）

以下能力已在 dest 上存在或已在 Phase 15–30 明确覆盖，**不得**再作为 Phase 31 增量重做或用弱替代冒充：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 社媒画幅适配 `social_fit`（已含 letterbox / pillarbox `scale`+`pad`）、已知黑边 `letterbox_crop`（crop 后可跟 `setsar=1`）、隐私模糊/马赛克、Master QC、Brand Kit 审计、交付矩阵/预检、持久水印、交付取向 `transpose`、交付镜像 `hflip`/`vflip`、观感 `photosensitivity` | 不去重做「交付加框」或正方形像素 conform；去标改变的是矩形内像素，不是裁切或加框，也不是隐私遮挡 |
| `deflicker`、降噪 `hqdn3d`/`nlmeans`、播出合法化（`limiter` 等）、Look / LUT / tonemap / optical 胶片外观（含 CPU `LensVignetteChromaticSpec` 暗角、色散与 `distortionK1`）、白平衡 `colortemperature`、锐化 `unsharp`、去带 `deband`、去块 `deblock`、Phase 11 `ColorSpaceTransformSpec`（CPU 编码转换，不是 FFmpeg `colorspace` 施加） | 色域矩阵不是 Look、不是合法化限幅、不是 HDR tonemap、不是 CPU 规格对象；不得用 `eq`/`curves`/`hue`/`colorbalance`/`vignette`/`cas`/`colormatrix`/`zscale` 冒充本路径 |
| 解交织、稳定器、`auto_reframe`、安全区几何、片首/片尾 `fade` 书签、编辑向 `xfade`、片头/姓名条/片尾卡、冻结帧 `tpad` hold、保尺寸 `deskew_rotate`、包围盒扩张 `rotate`、色键（已含 despill）、花字烧录、titles 的 `perspectiveDepth`（三维花字投影，不是镜头梯形） | 镜头 `perspective` ≠ 旋转 ≠ 扩张旋转 ≠ 自动 reframe ≠ 花字 3D |
| 切点 `acrossfade` / 切点 `afade`、节目级 `bookend_afade`、脉冲 `adeclick`、限幅 `adeclip`、对白清理（含预设 `outdoor_wind_rumble` 与内嵌 `highpass`/`lowpass`/`deesser`/`afftdn` 等复合图）、房间声、侧链闪避、响度合规、配音对齐、通用 `adelay`、stems / voice_enhance / fx_chain 内嵌 EQ、单独隆隆 `highpass`、单独嘶声 `lowpass` | 单独市电 `bandreject` ≠ 隆隆高通 ≠ 嘶声低通 ≠ 对白清理复合图 ≠ fx_chain 通用峰值 EQ |
| 跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/`retime`（含 identity 路径 `setpts=1.0*PTS,fps=…` 与 `minterpolate`） | 不做「交付帧率 conform」；不改时间线编辑语义；`silenceremove` 会改时长并与跳切/填充词重叠 |
| 用 `rotate` / `deskew_rotate` / `transpose` / `pad` 冒充梯形校正；用 `W-1`/`H-1` 当作 identity 右下角；用身份 `perspective` 图冒充已校正；用隐私 `boxblur`/`cover_rect` 或 `geq` 冒充 `delogo`；用 `colormatrix` / `limiter` / `eq` / tonemap 冒充 `colorspace`；用隆隆高通、嘶声低通、对白清理或 **默认 `bandreject`（f=3000）** 冒充市电陷波；用 `lenscorrection` 冒充梯形（那是径向畸变，且 optical 已有 CPU `distortionK1`） | 拒绝 |
| 在规划器内拉起角点检测、台标检测、容器色彩标签自动推断、哼声检测，或伪造 EXIF/重力取向 | 与隐私模糊/黑边/水印同一红线：只接受调用方已提供的四角、矩形、矩阵声明、市电频率 |

**本阶段明确不取（对 Phase 30 残余做了诚实复核，多数仍不宜进 Phase 31）：** 自动 EXIF/重力取向或自拍镜像检测（仍属发明检测）；独立 FFmpeg `vignette` 交付暗角（optical 已有 CPU 暗角配方）；独立 FFmpeg `lenscorrection`（optical 已有 CPU `distortionK1`，与 `vignette` 同一弱替代风险）；`eq` / `curves` / `hue` / `colorbalance` 作为独立初级调色（易与 Look / 白平衡混淆）；负延迟（本机 `adelay` 仍拒绝负数，不编造 `atrim`+pad）；交付加框 `pad`（`social_fit` 已覆盖）；交付帧率 conform（`retime` identity 已发 `fps`）；`cas` 对比度自适应锐化（会塌缩进 `unsharp`）；单独 `deesser`（已在 `fx_chain` 与对白清理中）；时间混合运动模糊 `tmix`（`MotionBlurShutterSpec` 已在 camera 包中）；`silenceremove` 交付消音（本机滤镜默认 `start_periods=0` / `start_threshold=0` 极易误切；会改节目时长，并与跳切 / 填充词 / `silence_detect` 重叠，滤镜内部仍做静音检测）；`atadenoise` / `fftdnoiz` / `fspp` 作为「又一条降噪/去振铃」（会塌缩进已有 `denoise` / `deblock`）；交付 `interlace` / `tinterlace` 交织包装（易与已有解交织路径对打，本阶段不做）；仅靠 `colorspace` 的 TV↔PC range 拉伸（本机 7.1.5 在 lavfi `smptebars` 板上，`range=pc:irange=tv` 并未把 16–235 展开到 0–255，只把低于 16 的 Y 抬到 16，不能当合法的 range conform 预设，除非后续用构造好的 16–235 板另证）。

本机 FFmpeg **7.1.5-0+deb13u1**（`/usr/bin/ffmpeg`）已在规划撰写时逐项核对；实现不得编造滤镜名或越界参数。已核实：

- `perspective`：四角默认表达式为 `x0=0:y0=0:x1=W:y1=0:x2=0:y2=H:x3=W:y3=H`，`interpolation` 默认 `linear`，`sense` 默认 `source`，`eval` 默认 `init`。默认图在 640×360 测试板上与源 **像素 SHA 相同**。若把右下角写成 `W-1`/`H-1`（640×360 上即 639/359），本机出现 mean RGB Δ≈2.72、max Δ=254 的可见变形——**identity / 目标画幅角点必须用 `W`/`H`（宽度与高度字面量），不是 `W-1`/`H-1`**。`sense=source` 与 `sense=destination` 对同一组数结果不同，本阶段锁定 `sense=source`（调用方给出应变到输出四角的源坐标）。`eval` 只准 `init`，不准 `frame`。输出画幅保持源尺寸。
- `delogo`：选项 `x`/`y`/`w`/`h`（默认字符串 `"-1"`）与 `show`（默认 false）。本机不提供 `x` 时直接失败：`Option x was not set` / `Error initializing filters`。对 320×180 灰底（RGB 64）上 (20,20)–(60,44) 的纯红块，`delogo=x=20:y=20:w=40:h=24` 把矩形内均值恢复为 64,64,64，矩形外 max Δ=0。`show=1` 会画出定位框，**施加预设不得发 `show=1`**；`report_only` 必须是空图，不得用 `show=1` 冒充回显。
- `colorspace`：必须显式给出输出色彩空间。本机空参数 `colorspace` 失败：`Please specify output colorspace`。`all`/`iall` 接受 `smpte170m`、`bt601-6-525`、`bt601-6-625`、`bt470bg`、`bt709` 等。已锁定可工作图：`colorspace=all=bt709:iall=smpte170m:range=tv:irange=tv:format=yuv420p`。在 SMPTE bars 板上，灰条 Y/U/V 保持 180/128/128，绿色条中心 Y 从 112 变为 136，RGB 有可测差异（max Δ=35）。同板 `colormatrix=bt601:bt709` 变化明显更小（RGB max Δ=2），**不得用 `colormatrix` 替代或混用**。`ispace`/`space` 的默认值 2 不在已列出的命名别名中（即未指定），不可依赖默认。
- `bandreject`：`frequency`/`f` 默认 **3000**，`width_type` 默认 `q`，`width` 默认 0.5，`mix` 默认 1。本机对 50 Hz + 1 kHz + 3 kHz 床发裸 `bandreject`：3 kHz RMS 从约 −24.19 dB 落到 −86.45 dB，1 kHz 也被带下一截（−24.19 → −26.09），**50 Hz 几乎不动**。`bandreject=f=50:width_type=q:width=5:mix=1` 把 50 Hz 从约 −24.15 dB 降到 −49.46 dB，1 kHz 保持约 −24.16 dB。市电预设 **绝不能用默认 3000 Hz**。

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0522–0526**，实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**，不写 ADR 文件、不实现任何增量、不派发队友。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 31.01 | 梯形 / 关键石校正规划器 | `packages/studio_motion_fx/lib/src/keystone_perspective/` | 0522 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p31-keystone-perspective` · `feat/studio-p31-keystone-perspective` |
| 31.02 | 交付去标规划器 | `packages/studio_interchange/lib/src/delivery_delogo/` | 0523 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p31-delivery-delogo` · `feat/studio-p31-delivery-delogo` |
| 31.03 | SDR 色域矩阵转换规划器 | `packages/studio_color_hdr/lib/src/colorspace_matrix/` | 0524 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p31-colorspace-matrix` · `feat/studio-p31-colorspace-matrix` |
| 31.04 | 单独市电哼声陷波规划器 | `packages/studio_audio_dsp/lib/src/mains_hum_notch/` | 0525 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p31-mains-hum-notch` · `feat/studio-p31-mains-hum-notch` |
| 31.05 | Phase 31 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0526 | 导向套件 283→287+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机 `dart test`，`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-04 Asia/Shanghai，HEAD `94a7bcefcb0bd0f4f809c6b85094a5b8908d39b5`，四包均已复跑，不是沿用 Phase 30 规划稿或口头数字；导向套件沿用 ADR 0521 的 **283**，因 dest 自 30.05 后未再改代码）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **464** |
| `studio_interchange` | **301** |
| `studio_color_hdr` | **356** |
| `studio_audio_dsp` | **407** |
| 导向工作台套件（`packages/studio_editor_ui`，ADR 0521） | **283** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。导向工作台套件在 30.05 的 **283** 基础上至少 +4（期望 **287+**）。

### 31.01 梯形 / 关键石校正（ADR 0522）· 美术设计

- 克隆：`/workspace/studio-p31-keystone-perspective`，分支 `feat/studio-p31-keystone-perspective`（无 upstream；push URL `DISABLED`）。
- 输入：画幅、帧率、时长、调用方给定的四个源角点 `(x0,y0)–(x3,y3)`（或预设在给定画幅上的文档化内缩），可选 `interpolation`（仅 `linear` 或 `cubic`）。**不得伪造角点检测，不得读取 EXIF/重力/陀螺仪。** 缺完整合法四角 → 明确错误（建议 `insufficientKeystoneSpec`）+ 空图，不得静默发默认 identity `perspective` 冒充已校正。角点须夹紧到可文档化的有限范围（建议非有限值拒绝；坐标用十进制数字字面量，上限走 dart2js 安全有限值）。
- 行为：输出确定性单路 FFmpeg `perspective` 滤镜图。必须锁定：
  - `sense=source`（调用方给出的是「应当落到输出四角」的源坐标），`eval=init`，默认 `interpolation=linear`
  - 参数序 `x0:y0:x1:y1:x2:y2:x3:y3:interpolation:sense:eval`，导出可追加 `format=yuv420p`
  - 角点为规划器写出的十进制数字字面量，**不要**把 `W`/`H` 表达式留给壳层去拼。输出画幅四角对应 `(0,0)`、`(width,0)`、`(0,height)`、`(width,height)`——这里的 `width`/`height` 是源宽高字面量，**不是** `width-1`/`height-1`
  - 输出宽高与源相同，时长与帧率保持。不得改用 `rotate`、`deskew_rotate`、`transpose`、`pad`、`crop`、`lenscorrection` 或 titles 的 `perspectiveDepth`
- 预设至少：`keystone_mild` / `keystone_medium` / `keystone_strong`（在 640×360 夹具上文档化一组底部或上下内缩的源角点，例如 mild 仅下边左右各内缩 16 px，数值须写入 ADR 并与 E2E 一致）、`report_only`（空图，不改像素，只回显夹紧后的四角与画幅）。导出名若与其它 `report_only` 冲突，使用 `keystonePerspectiveReportOnlyId`（wire 仍为 `report_only`）
- 非目标：**不要修改** `social_fit/`、`deinterlace/`、`edit_transitions/`、`stabilization/`、`auto_reframe.dart`、`platform_safe_zone.dart`、`delivery/`、`caption_burnin/`、`delivery_bumpers/`、`chroma_key/`、`titles/`、`thumbnail/`、`masking/`、`matting/`、`bookend_fade/`、`freeze_hold/`、`deskew_rotate/`、`expand_rotate/`、`camera/`、`studio_prefab_assets`。barrel 保留既有顺序，在末项 `expand_rotate` 之后仅追加 `export 'src/keystone_perspective/keystone_perspective.dart';`
- E2E：640×360 源上放非对称色标或可测矩形边；也可用已知反变换预扭曲再校正（校正后应逼近未扭曲源，容差写入 ADR）。`keystone_*` 施加后画幅仍为 640×360、时长误差 0，像素相对源已改变且符合 `sense=source`；`report_only` 与空规格像素 SHA 与源相同，且不渲染「已校正」成片。不要把 `W-1`/`H-1` identity 当成通过
- 红线：新增 lib/测试零 `dart:io`，零 `0x7fffffffffffffff` / `1 << 63`，上限 `(1 << 53) - 1`。Dest 基线 `studio_motion_fx` **464**

### 31.02 交付去标（ADR 0523）· 跨端

- 克隆：`/workspace/studio-p31-delivery-delogo`，分支 `feat/studio-p31-delivery-delogo`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、调用方给定的 `x`/`y`/`w`/`h`（或预设在夹具上的文档化矩形）。**不得在规划器内分析帧、伪造台标检测或读取封面位图。** 缺完整合法矩形（缺字段、负值、零宽高、或越出画幅）→ `insufficientDelogoSpec`（或等价码）+ 空图，不输出原片冒充已去标。本机默认 `x=-1` 会直接初始化失败，规划器必须在发图前拦住，而不是把 `-1` 交给 FFmpeg。
- 行为：输出确定性 FFmpeg `delogo` 滤镜图。锁定长名关键序 `x:y:w:h`，**永不发 `show=1`**，不发 `enable=`。可选导出追加 `format=yuv420p`。`report_only` 必须是空图。不得用 `cover_rect`（要封面文件，且 help 写着 Find）、隐私 `boxblur`/`geq`、`drawbox` 实心遮挡、或 `fillborders` 冒充本路径。这是合法交付施加路径，不挤占预制区。
- 预设至少：`delogo_exact`（按调用方矩形原样发出）、`delogo_padded_2` / `delogo_padded_4`（规划器把矩形向四周各扩展 2 / 4 px 再夹紧到画幅内，扩展规则写入 ADR）、`report_only`（空图；若提供了合法矩形则回显夹紧后的矩形与画幅）。空规格动作与 `report_only` 都不得发 `delogo`
- 非目标：**不要修改** `archive/`、`deliverable_matrix/`、`export_budget/`、`formats/`、`keymap/`、`letterbox_crop/`、`master_qc/`、`model/`、`privacy_blur/`、`render/`、`review/`、`roundtrip/`、`delivery_watermark/`、`delivery_orientation/`、`delivery_flip/`、`delivery_photosensitivity/`。barrel 保留既有顺序，在末项 `delivery_photosensitivity` 之后仅追加 `export 'src/delivery_delogo/delivery_delogo.dart';`
- E2E：320×180（或 640×360）、24 fps、约 1–2 s 的均匀底上叠加已知不透明色块「台标」（例如 (20,20) 处 40×24 纯红）；施加后矩形内不再是台标色并被邻域填成底色，矩形外像素与源相同（本机探测 max Δ=0），时长与画幅保持；`report_only` 与空规格像素 SHA 与源相同，且不渲染「已去标」成片。不要用模糊遮挡代替填补
- 红线：同上。Dest 基线 `studio_interchange` **301**

### 31.03 SDR 色域矩阵转换（ADR 0524）· 字幕导出

- 克隆：`/workspace/studio-p31-colorspace-matrix`，分支 `feat/studio-p31-colorspace-matrix`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、调用方声明的输入矩阵 / 输出矩阵，以及输入/输出 range（本阶段施加预设保持 `irange=tv:range=tv`）。**不得读取容器 `colorspace`/`color_primaries` 标签、不得发明「自动识别 601」或镜头配置文件。** 缺完整声明 → 明确错误（建议 `insufficientColorspaceSpec`）+ 空图，不得发裸 `colorspace`（本机会失败）。
- 行为：输出确定性 FFmpeg `colorspace` 滤镜图。锁定关键序与本机已通图，例如：
  - `matrix_601_525_to_709`：`colorspace=all=bt709:iall=smpte170m:range=tv:irange=tv:format=yuv420p`
  - `matrix_601_625_to_709`：`iall=bt601-6-625`（或文档化等价的 `bt470bg`，须在 ADR 钉死一种），其余同上
  - `matrix_709_to_601_525`：`all=smpte170m:iall=bt709:range=tv:irange=tv:format=yuv420p`
  - `report_only`：空图，回显声明的矩阵与 range
  不得发 `enable=`。不得用 `colormatrix`、`zscale`、`tonemap`、`limiter`、`eq`/`curves`/`hue`/`colorbalance`、LUT、optical CPU 外观或白平衡冒充本路径。也不要把本规划器扩张成播出合法化或 HDR 色调映射。本阶段**不提供** TV↔PC range 拉伸预设（见 §2 本机探测）。
- 非目标：**不要修改** `denoise/`、`deflicker/`、`broadcast_legalize/`、`scopes/`、`look_match/`、`batch_match/`、`color_match/`（含 `ColorSpaceTransformSpec`）、`color_lut.dart`、`tonemap.dart`、`optical/`、`qualifier/`、`white_balance/`、`sharpen/`、`deband/`、`deblock/`。barrel 保留既有顺序，在末项 `deblock` 之后仅追加 `export 'src/colorspace_matrix/colorspace_matrix.dart';`
- E2E：合成或 `smptebars` 的 320×180 / 24 fps / 约 1–2 s 板，按 170M/TV 声明后走 `matrix_601_525_to_709`；灰条 Y/U/V 保持（本机 180/128/128），基色条 Y 或 UV 有可测变化（本机绿条中心 Y 112→136）；画幅与时长保持；`report_only` 像素 SHA 与源相同。用 raw YUV 或无损编码测码值，不要只比较被解码器自动扩 range 后的 RGB。不要用 `colormatrix` 的较小差分交差
- 红线：同上。Dest 基线 `studio_color_hdr` **356**

### 31.04 单独市电哼声陷波（ADR 0525）· 音频

- 克隆：`/workspace/studio-p31-mains-hum-notch`，分支 `feat/studio-p31-mains-hum-notch`（push URL `DISABLED`）。
- 输入：采样率、声道、节目时长、调用方给定的市电基频 Hz（或预设），可选是否叠加奇次谐波。**不得伪造哼声检测或读取对白清理诊断剖面。** 频率夹紧到文档化的市电范围（建议只接受 50 或 60，或极窄窗口例如 `[49, 61]`，并再确认低于 Nyquist）；**禁止把滤镜默认 3000 Hz 或任意中频陷波当作市电预设**。无效频率走空图 + 明确错误或警告策略，并在文档锁定。
- 行为：输出确定性 FFmpeg `bandreject` 滤镜图。建议锁定：
  - 50 Hz：`[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]`
  - 60 Hz：`f=60.0`，其余相同
  - 50 Hz + 奇次谐波：在 50 / 150 / 250 Hz 上各发一段相同 Q=5、`mix=1.0` 的 `bandreject`，再标 `[mhn_out]`（60 Hz 对应 60 / 180 / 300）
  关键序与 pad 名在 ADR 钉死。输出标签不得复用 `rhp_out` / `hlp_out`。**从不**输出默认裸 `bandreject`、`highpass`、`lowpass`、`afftdn`、`deesser`、`equalizer`（除非将来 ADR 明确改谐波实现，本阶段不用它）、`adeclick`、`adeclip`、`loudnorm`、`adelay`、房间声床，也不得调用 `DialogueCleanupPlanner` / stems / voice_enhance / fx_chain / `RumbleHighpassPlanner` / `HissLowpassPlanner` API 冒充本路径。`report_only` 为空图（建议警告 `report_only_no_filter`），不改 PCM。预设 **不得** 复用 `outdoor_wind_rumble`、`rumble_cut_*`、`hiss_cut_*`。
- 预设至少：`hum_notch_50`、`hum_notch_60`、`hum_notch_50_harmonics`、`report_only`
- 非目标：**不要修改** `adeclip/`、`declick/`、`edit_join_smooth/`、`dialogue_cleanup/`、`room_tone/`、`ducking/`、`loudness_conform/`、`dub_conform/`、`silence_detect.dart`、`stems/`、`voice_enhance/`、`multicam_sync/`、`bookend_afade/`、`av_delay/`、`rumble_highpass/`、`hiss_lowpass/`、`fx_chain/`。barrel 保留既有顺序（含 `hiss_lowpass` 在末），仅追加 `export 'src/mains_hum_notch/mains_hum_notch.dart';`
- E2E：合成 50 Hz（或 60 Hz）正弦叠加 1000 Hz 中频的 3.000 s / 48 kHz 立体声床；施加 `hum_notch_50` 后 50 Hz 附近能量显著下降（本机 Q=5 约降 25 dB）、1 kHz 峰值保持；谐波预设须再证明 150/250 Hz 可测衰减且 1 kHz 仍保持；采样率与声道、时长保持；`report_only` PCM 位级相同。不要用默认 3000 Hz 图交差，也不要把 1 kHz 打下去
- 红线：同上。Dest 基线 `studio_audio_dsp` **407**

### 31.05 默认工作台总装（ADR 0526）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 动效 → 31.01 梯形校正（隔离于 `socialFit*` / `deinterlace*` / `editTransition*` / `deliveryBumper*` / `chromaKey*` / `bookendFade*` / `freezeHold*` / `deskewRotate*` / `expandRotate*` / `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`）。建议前缀：`keystonePerspective*` / `p31-keystone-*`
- 渲染队列 / 导出交付 → 31.02 交付去标（隔离于 `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` / `deliveryOrientation*` / `deliveryFlip*` / `deliveryPhotosensitivity*` / `broadcastLegalize*` / `chapterSuggest*`；合法交付施加，不挤占预制区）。建议前缀：`deliveryDelogo*` / `p31-delogo-*`
- 调色 → 31.03 色域矩阵（隔离于 `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` / `deband*` / `deblock*` / look-match / legalize / tonemap 前缀）。建议前缀：`colorspaceMatrix*` / `p31-colorspace-*`
- 混音 → 31.04 市电哼声陷波（隔离于 `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` / `dubConform*` / `bookendAfade*` / `avDelay*` / `rumbleHighpass*` / `hissLowpass*` / **`cleanup*` / `dialogueCleanup*`**，尤其不得复用 Phase 20 的 `outdoor_wind_rumble` 键或清理页，也不得复用 `p29-rumble-*` / `p30-hiss-*`）。建议前缀：`mainsHumNotch*` / `p31-hum-*`

状态字段必须与 Phase 9–30 已有键隔离（含上表及 `captionBurnin*` / `phase27*` / `phase28*` / `phase29*` / `phase30*` / `expandRotate*` / `deliveryPhotosensitivity*` / `deblock*` / `hissLowpass*` / `deskewRotate*` / `deliveryFlip*` / `deband*` / `rumbleHighpass*` / `cleanup*` / `dialogueCleanup*` 等）。导向工作台套件在 30.05 的 **283** 基础上至少 +4（期望 **287+**），且必须在 `packages/studio_editor_ui` 目录下跑；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 25.05–30.05）。空规格 / 非法规格须露出稳定错误码，不得假装已经施加。

## 4. 共同红线

- 公共计数保持 0/62/12/13（XD 0/8/1/1）；不得改冻结 `remainingAcceptance` 字符串、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`、或 `pubspec` 版本策略外的无关字段。
- `packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`；Web 安全 Dart 包零 `dart:io`、零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。
- 实现克隆：完整目录克隆（非 worktree），无 upstream，`remote.origin.pushurl=DISABLED`，fetch 源为 dest。Author/Committer 仅通过环境变量 `Grok Bot <grok-bot@example.invalid>`，**不得运行 `git config`**。单提交，不推送、不开 PR、不占用 ADR 编号。
- barrel 只追加、不重排既有 export。E2E 脚本模式 `100755`，工作目录可用环境变量，临时文件须 `trap` 清理。
- 规划器本身不得拉起 FFmpeg；E2E 脚本才调用 `/usr/bin/ffmpeg` 7.1.5。
- 验收仅 Linux/Web；跳过真机、付费 API、商店发行验收。
- 不得提交 `build/`、视频素材、模型权重；T-4 不做 `add_links`。
- 父助手在隔离重放时才写入保留的 ADR 0522–0526；本规划文档不得预先创建这些 ADR 文件。

## 5. 残余范围风险与非本阶段目标

**残余候选（明确不进 Phase 31，供后续阶段评估）：**

- 独立 FFmpeg `vignette` 交付暗角——optical 已有 CPU `LensVignetteChromaticSpec`；弱替代风险仍在
- 独立 FFmpeg `lenscorrection` 径向畸变——optical 已有 CPU `distortionK1`；与暗角同一类风险
- `eq` / `curves` / `hue` / `colorbalance` 作为独立初级调色施加（易与 Look / 白平衡混淆）
- 自动 EXIF/重力取向或自拍镜像检测（仍属发明检测）
- 负延迟（音频超前）——本机 `adelay` 仍拒绝负数，不在本阶段编造 `atrim`+pad
- 交付帧率 conform / `minterpolate` 补帧（`retime` identity 已覆盖 `fps`）
- 时间混合运动模糊 `tmix`（`MotionBlurShutterSpec` 已在 camera 包中）
- `silenceremove` 交付消音（会改时长，并与跳切 / 填充词 / `silence_detect` 重叠）
- `fillborders` 边缘填补（与去标、黑边裁切都不同，仍可能有价值，但不是本套件主线）
- 可靠的 TV↔PC range 拉伸（本机 `colorspace` 在 lavfi 板上未证明 16–235→0–255）
- 交付交织包装 `interlace` / `tinterlace`（易与已有解交织对打）
- `atadenoise` / `fftdnoiz` / `cas` / 单独 `deesser`

**不在 Phase 31 重做已有能力：** 社媒画幅适配（含加框 `pad`）、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪、`adeclip`、自动 reframe、安全区、交付矩阵/预检、Master QC、Brand Kit 审计、播出合法化、Look 迁移、LUT、色调映射、胶片光学外观、白平衡、锐化、稳定器、编辑向 `xfade` 转场、片头/姓名条/片尾卡、花字烧录、色键（含 despill）、矢量蒙版、人像 matting、切点交叉淡化、对白清理（含 `outdoor_wind_rumble` 复合图）、房间声、侧链闪避、响度合规、配音对齐、跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/变速 `tpad` 补帧、节目级书签 `fade`/`afade`、持久水印、冻结帧 hold、90° 交付取向、交付镜像、通用 `adelay`、保持宽高的小角度水平微调、去带、单独隆隆 `highpass`、包围盒扩张旋转、观感闪光抑制、去块、单独嘶声 `lowpass`。也不把 optical 暗角 / `vignette` / `lenscorrection`、对白清理复用、`social_fit` 改名加框、`retime` identity 改名 conform、`colormatrix` 冒充 `colorspace`、或把 `deskew_rotate` / `expand_rotate` 改成梯形算进本阶段。

**派发前风险提示（供父助手）：**

- `perspective` 的 identity 右下角是 `W`/`H` 不是 `W-1`/`H-1`；队友若按「最后一像素下标」发 639/359，会得到可见变形却仍以为是 identity。`report_only` 必须空图，不能发默认 `perspective`（尽管默认图在本机与源 SHA 相同）。锁定 `sense=source`、`eval=init`。空四角必须报 `insufficientKeystoneSpec`，不得假装已校正
- `delogo` 缺 `x` 会直接初始化失败。`show=1` 绝不能进施加或 `report_only`。不要用隐私模糊或 `cover_rect` 交差。与 `privacyBlur*` 键彻底隔离
- `colorspace` 空参数会失败（`Please specify output colorspace`）。必须显式 `iall`/`all` 与 `irange`/`range`。不要用 `colormatrix`（本机变化幅度与 `colorspace` 不一致）。不要读取容器标签当输入。不要做未证实的 TV↔PC 预设。不要跟 Look / legalize / tonemap / `ColorSpaceTransformSpec` 共用状态键
- `bandreject` 默认 3000 Hz 会打掉中高频、不动 50 Hz；市电图必须显式 `f=50.0` 或 `f=60.0` 与 `width_type=q:width=5.0`。工作台必须与 `rumbleHighpass*`、`hissLowpass*`、Phase 20 `cleanup*` / `dialogueCleanup*` 彻底隔离，防止用户以为是同一条 EQ、隆隆或嘶声路径
