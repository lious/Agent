# Phase 33 · 错切、交付缩放、色度位移与立体声宽度套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `ed9c9ad417f146c2d47669e292d83bfba4b3a8d6`（Phase 32 / ADR 0531）  
English theme: *Shear, delivery scale, chroma shift, and stereo width suite*

## 1. 为什么是现在

Phase 15–32 已补齐跳切、填充词、房间声、配音对齐、花字、色键（含键内 despill）、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配（含 letterbox / pillarbox `pad` 与 `boxblur` 背景）、隐私模糊/马赛克、去闪、去咔嗒、解交织（`bwdif` / `yadif`）、已知黑边裁切、视频降噪（`hqdn3d` / `nlmeans`）、`adeclip`、节目级书签淡化（`fade` / `afade`）、持久交付水印、开尔文白平衡、冻结帧 hold（`tpad` clone）、交付取向校正（90° 级 `transpose`）、画面锐化（`unsharp`）、通用音画延迟（`adelay`）、保持宽高的小角度水平微调、交付镜像、画面去带、单独隆隆高通、包围盒扩张旋转、交付观感闪光抑制、画面去块、单独嘶声低通、梯形透视校正（`perspective`）、交付去标（`delogo`）、声明式 SDR 色域矩阵转换（`colorspace`）、市电哼声窄带陷波（`bandreject`）、2:3 逆电编（`fieldmatch` + `decimate`）、保尺寸边缘填补（`fillborders`）、只动色度的降噪（`chromanr`）与按声明曲线的去加重（`aemphasis`）。Phase 32 把 **独立 FFmpeg `vignette` / `lenscorrection`、初级 `eq`/`curves`/`hue`/`colorbalance`、自动 EXIF/重力/自拍检测、负延迟、交付帧率/`minterpolate` conform、`tmix`、`silenceremove`、TV↔PC range、交付交织、`atadenoise`/`fftdnoiz`/`cas`/`deesser`/`fspp`、未锁定的 `zoompan`、会变成 3.0 的 `dialoguenhance`、裸 `apad`、单独 `dcshift`、用 `detelecine` 冒充 IVTC、`median`/`removegrain`、以及 `crossfeed`/`bs2b`/`speechnorm`/`crystalizer`/`asubcut`** 继续列为残余，并写明显式 `pad_dur` 的 `apad`「仍可能有价值，但不是本套件主线」。工作台上也还没有「按调用方声明的错切因子做保尺寸 shear、按调用方给定的偶数目标尺寸做交付拉伸缩放、按调用方给定的色度位移修横向色差、按调用方给定的差系数做立体声加宽」的可 E2E 验收施加路径。海外创作者在「逆电编、填边、色度降噪、去加重已齐」之后，对扫描件/字幕条的平行四边形歪斜、把成片拉到声明的偶数交付画幅（既不裁也不垫）、镜头横向色差、以及立体声宽度过窄，仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 7.1.5 验收的能力：

1. 按调用方声明的 `shx` / `shy` 做保尺寸错切（`shear`），而不是 Phase 31 的梯形 `perspective`（那是四角透视）、也不是小角度 `deskew` 或包围盒 `expand_rotate`，更不是稳定化里那个「滚动快门 shear」数学字段，也不得发明自动测斜
2. 按调用方给定的偶数宽高做交付拉伸缩放（`scale` + 显式 `flags` + `setsar=1`），而不是已知黑边 `crop` 后再 `setsar=1`（`letterbox_crop` 会缩小画幅），也不是社媒 `pad` 适配（`social_fit` 会垫边），更不是规划器自己猜目标尺寸，也不得改写 AI 渲染编译器里已有的 `scale=W:H` 片段
3. 按调用方给定的 Cb/Cr 位移做只作用于色度的横向（或纵向）色差修正（`chromashift`），而不是已拒绝的 `lenscorrection`（径向几何/暗角类），也不是 `rgbashift`（RGBA 平面，本阶段交付板是 `yuv420p`），更不是 `chromanr`（去色度噪声，不移位）或初级调色 `eq`/`hue`
4. 按调用方给定的差系数做立体声加宽（`extrastereo`），而不是已拒绝的 `dialoguenhance`（本机会把立体声/单声道变成 3.0），也不是已推迟的 `stereowiden` / `crossfeed` / `bs2b`（`stereowiden` 自带 `crossfeed` 键），更不是去加重、市电陷波或对白清理复合图

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。所有施加图均在本机 `/usr/bin/ffmpeg` **7.1.5-0+deb13u1** 上现场锁定，不以文档口口相传的默认值代替键序。

## 2. 范围取舍（拒绝重做与弱替代）

以下能力已在 dest 上存在或已在 Phase 15–32 明确覆盖 / 拒绝，**不得**再作为 Phase 33 增量重做或用弱替代冒充。本轮已独立复评；没有新的现场证据支持重开，故一律维持：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 梯形 `perspective`、小角度 `deskew`、包围盒 `expand_rotate`、稳定化滚动快门 shear 字段 | 错切是平行四边形 skew，输出画幅保持不变并用 `fillcolor` 填边。不得用 `rotate` / `perspective` / `pad` 冒充 `shear` |
| 已知黑边 `letterbox_crop`（crop + 偶边吸附 + `setsar=1`）、社媒 `social_fit`（scale+pad；`boxblur` 垫边已拒绝） | 交付缩放是**拉伸**到调用方声明的偶数 WxH，不裁、不垫。不得把 crop 或 pad 当成 scale 交差。不得改 `ai_pipeline_render_compiler` 里已有的 `scale=W:H` 片段 |
| 独立 FFmpeg `vignette` / `lenscorrection`；光学 CPU 暗角 / `distortionK1` | 已推迟。`chromashift` 不是径向几何校正，不得用 `lenscorrection` 交差 |
| 光学 CPU `FilmGrainSpec`；FFmpeg `noise` | 与 vignette 同类：光学已有 CPU 胶片颗粒。本机裸 `noise` 与 `alls=0` 是位级 identity（源 SHA `03805383…`），`c0s=20` 才会改像素。不把 FFmpeg `noise` 当成「交付颗粒」新路径 |
| 初级 `eq` / `curves` / `hue` / `colorbalance`，以及 `vibrance` / `exposure` / `colorcorrect` / `colorcontrast` / `colorlevels` / `colortemperature` / `selectivecolor` / `grayworld` / `monochrome` | 初级调色 / 白平衡 / 发明检测，不是色差位移 |
| `chromanr`、`hqdn3d` / `nlmeans`、去带去块 | `chromashift` 只移位度、本机板上 luma 位级不变；不得用降噪冒充位移 |
| `rgbashift` | RGBA 平面移位。本阶段 E2E 板是 `yuv420p`，施加路径钉死 `chromashift` |
| 逆电编 / 解交织 / `detelecine`、`fillborders` / `delogo` / `crop`、`aemphasis` / 隆隆 `highpass` / 嘶声 `lowpass` / 市电 `bandreject` | Phase 32 已交付或已排除的冒充路径，不重做 |
| 自动 EXIF / 重力 / 自拍检测、负延迟、交付帧率 / `minterpolate` / `fps` conform、`tmix`、`silenceremove`、未证实的 TV↔PC range 拉伸、交付交织包装 | 维持 Phase 32 结论，无新证据 |
| `zoompan`（本机裸默认会改画幅/帧率/帧数）、`dialoguenhance`（变成 3.0）、裸 `apad`（会一直垫）、单独 `dcshift`、`median` / `removegrain`、`atadenoise` / `fftdnoiz` / `cas` / `deesser` / `fspp` | 维持拒绝。显式 `pad_dur` / `whole_dur` 的 `apad` 仍可能有价值，但 ducking / NLE 已发出 `apad=pad_dur=…`，不是本套件主线 |
| `crossfeed` / `bs2b` / `speechnorm` / `crystalizer` / `asubcut`；`stereowiden` | `stereowiden` 含 `crossfeed` 键；本机裸滤镜与锁定默认 `delay=20:feedback=0.3:crossfeed=0.3:drymix=0.8` 同位级，且会改 PCM（峰值 −30.060426 → −30.230910 dB）。本阶段用 `extrastereo`（无 crossfeed 键） |
| `asoftclip` | 本机默认 / `threshold=1` 在 −12 dB 正弦板上是位级 identity；对白清理与 stem mastering 已有 `alimiter` / `acompressor`。不是本套件主线 |
| 视频 `limiter` | Phase 24 `broadcast_legalize` 已以 `limiter` 为硬限幅主路径 |
| 交付 `tpad` 补时长 | 冻结 hold 已用 `tpad=stop_mode=clone`；不另开一条交付垫帧规划器 |
| `compensationdelay` / `haas` / `virtualbass` / `aexciter` | 延迟/哈斯/低频谐波，易与 `adelay` 或 EQ 混淆，本阶段不做 |
| `mpdecimate`、`gblur` / `avgblur` / `dblur` / `boxblur` | 会改帧数，或与隐私模糊 / 已有降噪重叠 |

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0532–0536**（0527–0531 仍为 Phase 32），实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**，不写 ADR 文件、不实现任何增量、不派发队友、不创建 `/workspace/studio-p33-*` 克隆。

实现克隆的**唯一父提交**是 dest 上的本规划提交（写入本文件时 SHA 尚未产生，派发时以 dest 该提交为准），不要快进到后续增量，也不要以 Phase 32 的 `ed9c9ad4` 为父提交。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 33.01 | 保尺寸错切规划器 | `packages/studio_motion_fx/lib/src/shear/` | 0532 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p33-shear` · `feat/studio-p33-shear` |
| 33.02 | 交付偶数缩放规划器 | `packages/studio_interchange/lib/src/delivery_scale/` | 0533 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p33-delivery-scale` · `feat/studio-p33-delivery-scale` |
| 33.03 | 色度位移规划器 | `packages/studio_color_hdr/lib/src/chromashift/` | 0534 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p33-chromashift` · `feat/studio-p33-chromashift` |
| 33.04 | 立体声加宽规划器 | `packages/studio_audio_dsp/lib/src/extrastereo/` | 0535 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p33-extrastereo` · `feat/studio-p33-extrastereo` |
| 33.05 | Phase 33 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0536 | 导向套件 291→295+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机在 `ed9c9ad4` 上复跑，**不要抄 Phase 31 的 `a54fb1c` 旧数**；`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-04 Asia/Shanghai。四包 `dart test` 均为全绿。导向套件必须在 `packages/studio_editor_ui` 下跑，且包含 `test/phase10_workflow_workbench_test.dart`，不是 `phase10_workflow_test.dart`）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **524** |
| `studio_interchange` | **346** |
| `studio_color_hdr` | **408** |
| `studio_audio_dsp` | **445** |
| 导向工作台套件（`packages/studio_editor_ui`，ADR 0531） | **291** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。导向工作台套件在 32.05 的 **291** 基础上至少 +4（期望 **295+**）。

barrel 只在各包当前末项之后恰好 +1（不得重排、不得用克隆 barrel 整文件覆盖 dest）：

- `studio_motion_fx`：在 `inverse_telecine` 之后追加 `export 'src/shear/shear.dart';`
- `studio_interchange`：在 `delivery_fillborders` 之后追加 `export 'src/delivery_scale/delivery_scale.dart';`
- `studio_color_hdr`：在 `chromanr` 之后追加 `export 'src/chromashift/chromashift.dart';`
- `studio_audio_dsp`：在 `aemphasis` 之后追加 `export 'src/extrastereo/extrastereo.dart';`

### 33.01 保尺寸错切（ADR 0532）· 美术设计

- 克隆：`/workspace/studio-p33-shear`，分支 `feat/studio-p33-shear`（无 upstream；push URL `DISABLED`）。
- 输入：画幅、帧率、时长，以及调用方声明的 `shx` / `shy`（范围 [−2, 2]）。**不得伪造自动测斜或去读稳定化滚动快门字段当输入。** 缺完整声明、或 `shx=0` 且 `shy=0` → 明确错误（建议 `insufficientShearSpec`）+ 空图，不得发出裸 `shear` 或零因子图却声称「已错切」。越界因子或非法 `interp` / `fillcolor` → `invalidShearSpec` + 空图，不夹紧。非有限值在构造/JSON 层以 `ArgumentError` 拒绝。
- 行为：输出确定性 FFmpeg `shear` 滤镜图。必须锁定本机已探测的图（键序按本二进制 AVOptions：`shx`、`shy`、`fillcolor`、`interp`；写 `fillcolor` 不写别名 `c`）：
  - `shear_horizontal`：`[0:v]shear=shx=0.15:shy=0:fillcolor=black:interp=bilinear,format=yuv420p[vout]`
  - `shear_vertical`：`[0:v]shear=shx=0:shy=0.10:fillcolor=black:interp=bilinear,format=yuv420p[vout]`
  - `report_only`：空图，回显声明的 shx/shy/fillcolor/interp 与画幅，不改帧
  **永远写出全部四键，禁止裸 `shear`，禁止 `enable=`。** 不得改用 `nearest` 却不写进图里。不得用 `rotate` / `perspective` / `pad` / `crop` / `setsar` 冒充施加路径。
- 预设至少：`shear_horizontal`、`shear_vertical`、`report_only`。
- **现场事实（务必写入验收，禁止写成 identity）：** 本机在 320×180 / 24 fps / 48 帧 / 2.000 s、`testsrc2` raw yuv420p 源 SHA `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f` 上，`null` / `format=yuv420p` / 无滤镜解码都是位级 identity；但 **`shear=shx=0:shy=0:fillcolor=black:interp=bilinear` 与裸 `shear` 同位级，却不是 identity**（SHA `5e17834cd3a62b4b483cc688b615c969a94d09828a685f9c817448949f574faf`；Y MAD=1.073095，max=194，约 0.87% 像素变化）。零因子图绝不能当 `report_only`，也不能当「已施加且画面不变」。施加 `shear_horizontal` 保持 **320×180 / 24 fps / 48 帧 / 2.000 s**（raw 4147200 字节，帧尺寸整除无余数；`nb_read_frames=48`），SHA `6b762ec65928ce11d35a8644403eeba5e1a729f860569f5a0497cad6df43ca48`，Y MAD=14.720523，左 4 列近黑（Y≤20）占比 0.4528（源为 0），左列出现 Y=16，证明 `fillcolor=black` 在保尺寸下填边。`shear_vertical` SHA `19ba973f30f491b799bda630d6326d14b6c785ee3655c8c90b9b4499f87a9d1a`。`interp=nearest` 与 bilinear 不同 SHA，必须写明插值。同图再接 `format=yuv420p` 不改变该板 SHA。
- E2E：`tools/local_render_ai/shear_e2e.sh`（模式 100755，`/tmp` + `trap` 清理）。板同上。`report_only` / 空规格 / 零因子 / 越界按 copy_source，SHA 与源相同，空图，未渲染成「已错切」成片。对照：不得用 `perspective` 或 `rotate` 交差。
- 禁改：`inverse_telecine/`、`keystone_perspective/`、`deskew_rotate/`、`expand_rotate/`、`social_fit/`、`deinterlace/`、`freeze_hold/`、`bookend_fade/`、`stabilization/`。新 lib + 测试零 `import 'dart:io'`，零 `0x7fffffffffffffff` / `1 << 63`，上限 `(1 << 53) - 1`。规划器本身不拉起 FFmpeg。包测基线 **524**，本片新增后以现场复跑为准。
- 状态键建议：`frameShear*` / `p33-shear-*`，与 `inverseTelecine*` / `p32-ivtc-*` / `keystonePerspective*` / `deskewRotate*` / `expandRotate*` 彻底隔离。

### 33.02 交付偶数缩放（ADR 0533）· 跨端

- 克隆：`/workspace/studio-p33-delivery-scale`，分支 `feat/studio-p33-delivery-scale`（无 upstream；push URL `DISABLED`）。
- 输入：源画幅、帧率、时长，以及调用方声明的目标偶数宽、高。**不得发明目标尺寸、不得自动「适配平台」、不得改 SAR 却声称改了像素。** 缺宽或高 → `insufficientScaleSpec` + 空图。目标非正、非整数、或宽/高任一为奇数 → `invalidScaleSpec` + 空图，**不夹紧、不指望本机 FFmpeg 拒掉奇数**（见下）。可选 `flags` 仅允许 `lanczos` / `bilinear` / `bicubic`；预设锁定 `lanczos`。
- 行为：输出确定性 `scale` + `setsar=1` 图。必须锁定：
  - `scale_640x360`：`[0:v]scale=640:360:flags=lanczos,setsar=1,format=yuv420p[vout]`
  - `scale_1920x1080`：`[0:v]scale=1920:1080:flags=lanczos,setsar=1,format=yuv420p[vout]`
  - `report_only`：空图，回显声明的 W/H/`flags` 与源画幅，不改帧
  **永远写出 `flags=`，禁止裸 `scale` 或只写 `scale=W:H` 却声称用了 lanczos。** 本机 2× 板上 `flags=lanczos|bilinear|bicubic|neighbor|spline` 五个 SHA 全部不同（lanczos `7bf11c94ba22dd09cbb687665e829bd08438c888e81aaeb169e692f2d6a5ddb4`，bilinear `45f2280eb46af0a06025203de564ff8b04f019af6891eb197fcb70db5b26c097`，bicubic `c27c8a69d0b829418946ef11f524c617b208b7009185d2caf6857d27263f16b9`）。不得发 `force_original_aspect_ratio`、`enable=`、`fps=` / `setpts` / `zoompan`。不要用 `crop` 或 `pad` 冒充拉伸。
- 预设至少：`scale_640x360`、`scale_1920x1080`、`report_only`。工作台默认建议 `scale_1920x1080`；E2E 施加夹具用 `scale_640x360`（源 320×180）。
- **现场事实：** 源同上 `testsrc2` SHA `03805383…`。`scale=320:180`（bare / `flags=lanczos|bilinear|bicubic`）以及**无参数的裸 `scale`** 都是位级 identity，**绝不能当「已缩放」的证明**，也不能当 `report_only` 的施加图。施加 `scale_640x360` 后为 **640×360 / 24 fps / 48 帧 / 2.000 s**（raw 16588800 字节），像素 SHA `7bf11c94ba22dd09cbb687665e829bd08438c888e81aaeb169e692f2d6a5ddb4`；`scale_1920x1080` 为 1920×1080 / 48 帧 / 2.000 s，SHA `90dbac557ba3b848aec459afe392df3bad1e13b7b8d5d01469f5630e74087fe4`。追加 `setsar=1` **不改像素 SHA**（源 SAR 1:1 或先把源标成 SAR 10:11 再缩放，像素仍与无 `setsar` 的 2× lanczos 相同），但输出元数据为 `sample_aspect_ratio=1:1`、`display_aspect_ratio=16:9`。验收必须同时核像素 SHA、画幅、帧数、时长 **和** SAR，不能只用像素 SHA 证明 `setsar` 跑过。
- **奇数陷阱：** 本机 `scale=1921:1080:flags=lanczos,format=yuv420p` **会成功写出** 1921×1080 yuv420p、48 帧 / 2.000 s。规划器必须自己拒绝奇数目标，不要把「FFmpeg 接受」当成合法交付。
- E2E：`tools/local_render_ai/delivery_scale_e2e.sh`（模式 100755，`/tmp` + `trap`）。`report_only` / 空规格 / 奇数规格按 copy_source，保持 320×180 / 48 帧，空图。对照：同目标的 `crop` 或 `pad` 不得当交差。
- 禁改：`letterbox_crop/`、`delivery_fillborders/`、`delivery_delogo/`、`delivery_flip/`、`delivery_orientation/`、`delivery_watermark/`、`delivery_photosensitivity/`、`privacy_blur/`、`render/ai_pipeline_render_compiler.dart`。新 lib + 测试零 `dart:io`，零禁忌整型字面量。包测基线 **346**。
- 状态键建议：`deliveryScale*` / `p33-scale-*`，与 `letterboxCrop*` / `deliveryFillborders*` / `p32-fillborders-*` / `socialFit*` / `deliveryOrientation*` / `deliveryFlip*` 彻底隔离。

### 33.03 色度位移（ADR 0534）· 字幕导出

- 克隆：`/workspace/studio-p33-chromashift`，分支 `feat/studio-p33-chromashift`（无 upstream；push URL `DISABLED`）。
- 输入：画幅、帧率、时长，以及调用方声明的 `cbh` / `cbv` / `crh` / `crv`（[-255, 255] 整数）。**不得伪造自动色差检测。** 缺四项位移且无预设、或四项全 0 → `insufficientChromashiftSpec`（或与 `invalidChromashiftSpec` 成对设计，但全 0 必须空图，不得当「已移位」）。越界或非法 `edge` → `invalidChromashiftSpec` + 空图，不夹紧。`edge` 仅 `smear` | `wrap`；预设锁定 `smear`。
- 行为：输出确定性 `chromashift` 图，**锁定字符串不追加 `format=yuv420p`**（与同包 `chromanr` 一致），键序按本二进制：`cbh`、`cbv`、`crh`、`crv`、`edge`，全部写出：
  - `chroma_shift_mild`：`[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]`
  - `chroma_shift_strong`：`[0:v]chromashift=cbh=8:cbv=0:crh=-8:crv=0:edge=smear[vout]`
  - `report_only`：空图，回显四项位移、`edge` 与画幅
  禁止裸 `chromashift`，禁止 `enable=`，禁止用 `rgbashift` / `lenscorrection` / `eq` / `hue` / `chromanr` / `hqdn3d` 冒充。
- 预设至少：`chroma_shift_mild`、`chroma_shift_strong`、`report_only`。更高的水平位移表示更强的横向色差修正（本机 UV MAD 近似按位移比例放大）。
- **现场事实：** `smptebars` 320×180 / 24 fps / 2.000 s / 48 帧 raw yuv420p 源 SHA `8266b2ee18599cac8ada2fb97da3bd7e2815c774a533e9e7557303c4e6a45e80`；luma SHA `500ac0ad342dd6ad60d14a4d2725d4f9405611aad32d2bb60742f22b415372d4`。裸 `chromashift` 与全 0 + `edge=smear` 是位级 identity（不能当「已移位」）。施加预设 **Y 位级不变**（Y MAD=0，luma SHA 仍为 `500ac0ad…`），画幅与时长保持 320×180 / 2.000 s / 48 帧：
  - mild：全图 SHA `6815f3858adf6b45139769db7b7f985efd0870b7708e6cff2efea9031c89b049`；U MAD=5.5283，V MAD=3.7186，UV MAD=4.6235
  - strong：全图 SHA `1bde48bfb4785f9e09ca9ab75d144ebc2e01db5d87c471de16fbaedf3f4b8b23`；U MAD=22.1133，V MAD=14.8744，UV MAD=18.4939（本机约为 mild 的 4 倍，对应 8/2）
  同位移改 `edge=wrap` 则 SHA / UV MAD 都不同（UV MAD=5.1764），故预设必须写死 `smear`，不得省略 `edge`。验收必须分平面核 Y / U / V，不能只比解码后 RGB 或整帧 SHA。
- E2E：`tools/local_render_ai/chromashift_e2e.sh`（模式 100755，`/tmp` + `trap`），测 raw yuv420p 平面。`report_only` / 空规格 / 全 0 / 越界按 copy_source，全图 SHA 与源相同，红/蓝位移未发生，luma 仍是源。对照：`rgbashift` 或 `hqdn3d` 不得交差（后者还会动 luma）。
- 禁改：`chromanr/`、`denoise/`、`deflicker/`、`broadcast_legalize/`、`colorspace_matrix/`、`deband/`、`deblock/`、`sharpen/`、`white_balance/`、`optical/`、`look_match/`、`color_match/`、`tonemap.dart`、`color_lut.dart`。新 lib + 测试零 `dart:io`。包测基线 **408**。
- 状态键建议：`chromaShift*` / `p33-chromashift-*`，与 `chromaNr*` / `p32-chromanr-*` / `denoise*` / `colorspaceMatrix*` 彻底隔离。

### 33.04 立体声加宽（ADR 0535）· 音频

- 克隆：`/workspace/studio-p33-extrastereo`，分支 `feat/studio-p33-extrastereo`（无 upstream；push URL `DISABLED`）。
- 输入：采样率、声道数、时长、调用方声明的差系数 `m`。**只接受立体声（2 ch）。** 单声道、2.1、5.1 或其它布局 → `invalidExtrastereoSpec`（或 `unsupportedChannelLayout`）+ 空图。本机把单声道送进 `extrastereo=m=1.5:c=1` **会静默变成 2 ch**（144000 帧、3.000 s 仍在，但布局已改），这与 `dialoguenhance` 变成 3.0 是同一类陷阱，必须在规划器拒绝，不要等 FFmpeg 报错。缺 `m` 且无预设、或 `m=1`（本机位级 identity）→ `insufficientExtrastereoSpec` + 空图，不得当「已加宽」。合法施加窗口建议 `1 < m ≤ 10`（负值会反相差信号，本阶段预设不采用；若调用方给负值或 0 / 非有限，走 invalid / `ArgumentError`，不夹紧）。
- 行为：输出确定性 `extrastereo` 图，键序按本二进制：`m`、`c`，全部写出；预设锁定 `c=1`：
  - `stereo_widen_mild`：`[0:a]extrastereo=m=1.5:c=1[es_out]`
  - `stereo_widen_strong`：`[0:a]extrastereo=m=2.5:c=1[es_out]`
  - `report_only`：空图，回显 `m` / `c` / 布局，不改 PCM
  **禁止裸 `extrastereo`。** 本机裸滤镜与 `m=2.5:c=1` 同位级，默认就会改 PCM（峰值 −30.060426 → −23.342636 dB），**绝不能当 `report_only`。** 不得发 `enable=`。不得用 `stereowiden` / `crossfeed` / `bs2b` / `stereotools` / `dialoguenhance` / `aemphasis` / `highpass` 冒充。
- 预设至少：`stereo_widen_mild`、`stereo_widen_strong`、`report_only`。`m=2.5` 是本二进制默认，图里仍必须写出 `m=2.5:c=1`。
- **现场事实：** 48 kHz / 2 ch / 144000 samples / 3.000000 s，左 440 Hz / 右 880 Hz、各 −12 dB 的 s16le 立体声源 SHA（含本机 wav 头）`e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`，峰值 −30.060426 dB。`m=1:c=1` 与 `m=1:c=0` 都是位级 identity。施加后布局、采样率、时长、样本数不变（仍为 2 ch / 48000 / 144000 / 3.000000 s）；**mid RMS 保持 514.322381 不变，side RMS 按 `m` 放大**（源 514.322391 → mild 771.515952 ≈ ×1.5 → strong 1285.773708 ≈ ×2.5）。峰值：mild −27.548999 dB（升 2.511427 dB），strong −23.342636 dB（升 6.717790 dB）。mild / strong 的 wav SHA 分别为 `2b5e917e8d139185ba5cd77c09a999139da634f76c4880dd255090406ecdc5aa`、`174966a9eae8bd4a3b62f380577e9cd6808df2fbb3c5ef658d7f6e7343732ea3`。本机在 −12 dB 板与 +3 dB「热」板上，`c=1` 与 `c=0` 均同位级（热板 strong 峰值仍为 −8.345554 dB / 0.406 FS，尚未顶到满刻度），**不要用 c 开/关的 SHA 差当过关条件**；预设仍必须写出 `c=1`。E2E 应比 raw PCM（或注明编码器的 wav SHA），并核 mid/side 与峰值，不要用有损编解码往返 SHA。
- E2E：`tools/local_render_ai/extrastereo_e2e.sh`（模式 100755，`/tmp` + `trap`）。`report_only` / 空规格 / `m=1` / 单声道输入按 copy_source（单声道保持 1 ch，不得发出加宽图）。对照：`dialoguenhance` 或 `stereowiden` 不得交差。
- 禁改：`aemphasis/`、`mains_hum_notch/`、`hiss_lowpass/`、`rumble_highpass/`、`adeclip/`、`declick/`、`bookend_afade/`、`av_delay/`、`ducking/`、`dialogue` 清理 / `fx_chain`。新 lib + 测试零 `dart:io`。包测基线 **445**。
- 状态键建议：`extraStereo*` / `p33-extrastereo-*`，与 `aemphasis*` / `p32-emphasis-*` / `mainsHumNotch*` / `hissLowpass*` / `rumbleHighpass*` / `cleanup*` / `dialogueCleanup*` 彻底隔离。

### 33.05 默认工作台总装（ADR 0536）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 动效 → 33.01 错切，放在 Phase 32 逆电编之后（隔离于 `inverseTelecine*` / `p32-ivtc-*` / `socialFit*` / `deinterlace*` / `editTransition*` / `deliveryBumper*` / `chromaKey*` / `bookendFade*` / `freezeHold*` / `deskewRotate*` / `expandRotate*` / `keystonePerspective*` / `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`）。建议前缀：`frameShear*` / `p33-shear-*`。默认预设 `shear_horizontal`
- 渲染队列 / 导出交付 → 33.02 交付缩放，放在 Phase 32 边缘填补之后（隔离于 `deliveryFillborders*` / `p32-fillborders-*` / `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` / `deliveryOrientation*` / `deliveryFlip*` / `deliveryPhotosensitivity*` / `deliveryDelogo*` / `broadcastLegalize*` / `chapterSuggest*` / `socialFit*`；合法交付施加，不挤占预制区）。建议前缀：`deliveryScale*` / `p33-scale-*`。默认预设 `scale_1920x1080`
- 调色 → 33.03 色度位移，放在 Phase 32 色度降噪之后（隔离于 `chromaNr*` / `p32-chromanr-*` / `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` / `deband*` / `deblock*` / `colorspaceMatrix*` / look-match / legalize / tonemap 前缀）。建议前缀：`chromaShift*` / `p33-chromashift-*`。默认预设 `chroma_shift_mild`
- 混音 → 33.04 立体声加宽，放在 Phase 32 去加重之后（隔离于 `aemphasis*` / `p32-emphasis-*` / `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` / `dubConform*` / `bookendAfade*` / `avDelay*` / `rumbleHighpass*` / `hissLowpass*` / `mainsHumNotch*` / **`cleanup*` / `dialogueCleanup*`**，尤其不得复用 Phase 20 清理页或 `p29-rumble-*` / `p30-hiss-*` / `p31-hum-*` / `p32-emphasis-*`）。建议前缀：`extraStereo*` / `p33-extrastereo-*`。默认预设 `stereo_widen_mild`

状态字段必须与 Phase 9–32 已有键隔离（含上表及 `captionBurnin*` / `phase27*` / `phase28*` / `phase29*` / `phase30*` / `phase31*` / `phase32*` / `expandRotate*` / `deliveryPhotosensitivity*` / `deblock*` / `hissLowpass*` / `deskewRotate*` / `deliveryFlip*` / `deband*` / `rumbleHighpass*` / `keystonePerspective*` / `p31-keystone-*` / `deliveryDelogo*` / `p31-delogo-*` / `colorspaceMatrix*` / `p31-colorspace-*` / `mainsHumNotch*` / `p31-hum-*` / `inverseTelecine*` / `p32-ivtc-*` / `deliveryFillborders*` / `p32-fillborders-*` / `chromaNr*` / `p32-chromanr-*` / `aemphasis*` / `p32-emphasis-*` / `cleanup*` / `dialogueCleanup*` 等）。导向工作台套件在 32.05 的 **291** 基础上至少 +4（期望 **295+**），且必须在 `packages/studio_editor_ui` 目录下跑（含 `test/phase10_workflow_workbench_test.dart`）；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44（使用 `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`，不要用 `/usr/bin/python3 -m pytest`）；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 25.05–32.05）。空规格 / 非法规格须露出稳定错误码，不得假装已经施加。混音页仍应继续显示既有的 `p20-cleanup-title`、`p29-rumble-title`、`p30-hiss-title`、`p31-hum-title` 以及 Phase 32 去加重标题，不得覆盖。

## 4. 共同红线

- 公共计数保持 0/62/12/13（XD 0/8/1/1）；不得改冻结 `remainingAcceptance` 字符串、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`、或 `pubspec` 版本策略外的无关字段。
- `packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`；Web 安全 Dart 包零 `dart:io`、零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。
- 实现克隆：完整目录克隆（非 worktree），无 upstream，`remote.origin.pushurl=DISABLED`，fetch 源为 dest。Author/Committer 仅通过环境变量 `Grok Bot <grok-bot@example.invalid>`，**不得运行 `git config`**。单提交，不推送、不开 PR、不占用 ADR 编号。
- barrel 只追加、不重排既有 export。E2E 脚本模式 `100755`，工作目录可用环境变量，临时文件须 `trap` 清理。
- 规划器本身不得拉起 FFmpeg；E2E 脚本才调用 `/usr/bin/ffmpeg` 7.1.5。
- 验收仅 Linux/Web；跳过真机、付费 API、商店发行验收。不得把真机、付费 API 或商店发行标成通过。
- 不得提交 `build/`、视频素材、模型权重；T-4 不做 `add_links`。
- 父助手在隔离重放时才写入保留的 ADR 0532–0536；本规划文档不得预先创建这些 ADR 文件。

## 5. 残余范围风险与非本阶段目标

本阶段不覆盖：独立 FFmpeg `vignette` / `lenscorrection`、FFmpeg `noise` 交付颗粒（光学已有 CPU `FilmGrainSpec`；裸 `noise` 为本机 identity）、初级 `eq`/`curves`/`hue`/`colorbalance` 及其它一级调色滤镜、自动 EXIF/重力/自拍检测、负延迟、交付帧率/`minterpolate` conform、`tmix`、`silenceremove`、TV↔PC range、交付交织、`atadenoise`/`fftdnoiz`/`cas`/`deesser`/`fspp`、未锁定的 `zoompan`、`dialoguenhance`、裸 `apad`（以及虽可能有价值但不是本套件主线的显式 `pad_dur`）、单独 `dcshift`、用 `detelecine` 冒充 IVTC、`median`/`removegrain`、`crossfeed`/`bs2b`/`speechnorm`/`crystalizer`/`asubcut`/`stereowiden`、`asoftclip`、视频 `limiter`（已有合法化）、交付 `tpad` 补时长（已有冻结 hold）、`compensationdelay`/`haas`/`virtualbass`、`rgbashift`、`mpdecimate`。也不要把光学暗角当成 `vignette`、把 `colormatrix` 当成 `colorspace`、把 `bwdif`/`yadif`/`detelecine` 当成 IVTC、把 `hqdn3d` 当成 `chromanr` 或 `chromashift`、把 `crop`/`delogo` 当成 `fillborders`、把 `crop`/`pad` 当成交付 `scale`、把 `highpass`/`hum_notch` 当成去加重、把 `dialoguenhance`/`stereowiden` 当成 `extrastereo`、或把稳定化滚动快门字段当成 FFmpeg `shear`。

**派发前风险提示（供父助手）：**

- **`shear` 在 `shx=0,shy=0` 时仍不是 identity**（本机会改约 0.87% 像素，Y MAD≈1.07）。零因子图和裸 `shear` 绝不能当 `report_only`，也不能当「已施加且画面不变」。只有非零因子的锁定图才是施加路径；必须证明画幅/帧数/时长不变，并用填边（Y=16）证明 `fillcolor` 生效，而不是只看 SHA 变了。不要用 `perspective` / `rotate` 交差。
- **裸 `scale` 与同尺寸 `scale=W:H`（任意常见 flags）在本机是 identity**，不能当「已缩放」。**必须写出 `flags=`**（2× 板上 lanczos/bilinear/bicubic SHA 全不同）。`setsar=1` 不改像素，必须另核 SAR 元数据。本机 **奇数宽高的 yuv420p 缩放会成功写出**，规划器必须自己拒绝奇数目标。不要用 `crop` 或 `pad` 交差，不要改 AI 渲染编译器。
- **`chromashift` 全 0 / 裸滤镜是 identity**，不能当「已移位」。验收必须分 Y / U / V：本机施加预设 luma 位级不变，只动 UV；UV MAD 随位移放大。必须写全键含 `edge=smear`（`wrap` 会得到不同 SHA）。不要用 `rgbashift`、`lenscorrection` 或 `chromanr`/`hqdn3d` 交差。
- **裸 `extrastereo` 默认就是 `m=2.5:c=1`，会改 PCM**（本机峰值升约 6.72 dB）；`report_only` 必须空图。`m=1` 是 identity，不能当已加宽。**单声道输入会被本机升成 2 ch**，规划器必须拒绝非立体声。用 mid 不变、side × `m`、样本数/时长/2 ch 来验收，不要用 `c=1`/`c=0` 的 SHA 差（本机热板仍未削波）。不要选用 `dialoguenhance`（变成 3.0）或带 `crossfeed` 的 `stereowiden`。工作台必须与 `aemphasis*`、`rumbleHighpass*`、`hissLowpass*`、`mainsHumNotch*`、Phase 20 `cleanup*` / `dialogueCleanup*` 彻底隔离。

