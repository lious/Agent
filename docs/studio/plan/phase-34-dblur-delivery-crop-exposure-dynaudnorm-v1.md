# Phase 34 · 方向模糊、交付裁切、曝光补偿与动态响度套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `1a425ad77a6c8d1b6c9bb6c01b0b9cc7af332a46`（Phase 33 / ADR 0536）  
English theme: *Directional blur, delivery crop, exposure compensation, and dynamic audio normalization suite*

## 1. 为什么是现在

Phase 15–33 已补齐跳切、填充词、房间声、配音对齐、花字、色键（含键内 despill）、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配（含 letterbox / pillarbox `pad` 与 `boxblur` 背景）、隐私模糊/马赛克、去闪、去咔嗒、解交织（`bwdif` / `yadif`）、已知黑边裁切、视频降噪（`hqdn3d` / `nlmeans`）、`adeclip`、节目级书签淡化（`fade` / `afade`）、持久交付水印、开尔文白平衡、冻结帧 hold（`tpad` clone）、交付取向校正（90° 级 `transpose`）、画面锐化（`unsharp`）、通用音画延迟（`adelay`）、保持宽高的小角度水平微调、交付镜像、画面去带、单独隆隆高通、包围盒扩张旋转、交付观感闪光抑制、画面去块、单独嘶声低通、梯形透视校正（`perspective`）、交付去标（`delogo`）、声明式 SDR 色域矩阵转换（`colorspace`）、市电哼声窄带陷波（`bandreject`）、2:3 逆电编（`fieldmatch` + `decimate`）、保尺寸边缘填补（`fillborders`）、只动色度的降噪（`chromanr`）、按声明曲线的去加重（`aemphasis`）、保尺寸错切（`shear`）、交付偶数拉伸缩放（`scale` + 显式 `flags` + `setsar=1`）、色度位移（`chromashift`）与立体声加宽（`extrastereo`）。Phase 33 继续把独立 FFmpeg `vignette` / `lenscorrection`、初级 `eq`/`curves`/`hue`/`colorbalance`、自动 EXIF/重力/自拍检测、负延迟、交付帧率/`minterpolate` conform、`tmix`、`silenceremove`、TV↔PC range、交付交织、`atadenoise`/`fftdnoiz`/`cas`/`deesser`/`fspp`、未锁定的 `zoompan`、`dialoguenhance`、裸 `apad`、单独 `dcshift`、用 `detelecine` 冒充 IVTC、`median`/`removegrain`、`crossfeed`/`bs2b`/`speechnorm`/`crystalizer`/`asubcut`/`stereowiden`、FFmpeg `noise`、`asoftclip`、视频 `limiter`、交付 `tpad`、`compensationdelay`/`haas`/`virtualbass`、`rgbashift`、`mpdecimate` 列为残余；并把 `gblur` / `avgblur` / `dblur` / `boxblur` 与 `mpdecimate` 写在同一拒绝行（「会改帧数，或与隐私模糊 / 已有降噪重叠」）。工作台上也还没有「按调用方声明的方向与半径做保尺寸方向模糊、按调用方给定的偶数窗口做交付裁切、按调用方给定的 EV 做曝光补偿、按调用方给定的窗口与峰值做动态响度归一」的可 E2E 验收施加路径。海外创作者在「错切、拉伸缩放、色度位移、立体声加宽已齐」之后，对运动拖影/方向性雾化、在不拉伸的前提下切到声明的偶数窗口、镜头曝光偏差、以及说话音量起伏，仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 7.1.5 验收的能力：

1. 按调用方声明的 `angle` / `radius` 做保尺寸方向模糊（`dblur`），而不是已有的隐私 `boxblur`、社媒垫边 `boxblur`、或降噪 `hqdn3d`/`nlmeans`，也不是已推迟的时间混合 `tmix`（`MotionBlurShutterSpec` 已在 camera 包中），更不是会掉帧的 `mpdecimate`。本机已复测：`dblur` **不改画幅、不改 48 帧**；Phase 33 把 `dblur` 与 `mpdecimate` 捆在「会改帧数」下的理由，在本二进制上对 `dblur` 不再成立。本阶段只重开 `dblur`，`gblur` / `avgblur` / `boxblur` / `mpdecimate` 仍拒绝
2. 按调用方给定的偶数宽高与可选原点做交付裁切（`crop` + 整数字面量 + `format=yuv420p`），而不是已知黑边检测后的 `letterbox_crop`，也不是社媒 `social_fit` 的 scale+pad，更不是 Phase 33 的交付拉伸 `scale`。不得用 `scale` 或 `pad` 交差
3. 按调用方给定的曝光补偿（`exposure` 的 `exposure` / `black`）做声明式 EV 调整，而不是重开整个初级调色家族（`eq` / `curves` / `hue` / `colorbalance` 仍拒绝），也不是白平衡或 Look 迁移，更不是用 `vibrance` / `colorcorrect` / `colorlevels` 冒充。Phase 33 把 `exposure` 列为「不是色差位移的初级调色」而推迟；本阶段的色彩槽位就是这块单独的 EV 规划器
4. 按调用方给定的帧长 / 高斯窗 / 峰值 / 最大增益做动态响度归一（`dynaudnorm`），而不是已有的节目级 `loudnorm`（本机单次 `loudnorm` 会把 48 kHz 升到 **192 kHz**），也不是 `alimiter` / `asoftclip` / 对白清理，更不是已拒绝的 `speechnorm` / `silenceremove`

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。所有施加图均在本机 `/usr/bin/ffmpeg` **7.1.5-0+deb13u1** 上现场锁定，不以文档口口相传的默认值代替键序。

## 2. 范围取舍（拒绝重做与弱替代）

以下能力已在 dest 上存在或已在 Phase 15–33 明确覆盖 / 拒绝，**不得**再作为 Phase 34 增量重做或用弱替代冒充。本轮已独立复评；除下面单独写明的 `dblur` 与单独 EV `exposure` 外，没有新的现场证据支持重开，故一律维持：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| `gblur` / `avgblur` / `boxblur`、隐私模糊、社媒 `boxblur` 垫边、`hqdn3d` / `nlmeans` | 各向同性模糊或已有降噪 / 隐私路径。本阶段只做方向性 `dblur`。不得用 `gblur` 交差（本机 `gblur=sigma=5` SHA `ebd4d9c4…` ≠ 任何锁定 `dblur` 图） |
| `tmix`、camera `MotionBlurShutterSpec`、`mpdecimate` | `tmix` 是时间混合，本机 `tmix=frames=5` SHA `f297ce64…` ≠ `dblur`。`mpdecimate` 仍会改帧数，维持拒绝 |
| 保尺寸 `shear`、梯形 `perspective`、小角度 `deskew`、包围盒 `expand_rotate` | 几何变换，不是方向模糊 |
| 已知黑边 `letterbox_crop`、社媒 `social_fit`（scale+pad）、交付拉伸 `delivery_scale`、`fillborders`、`delogo` | 交付裁切是调用方声明的偶数窗口，不检测黑边、不拉伸、不垫边、不去标。不得把 `scale` / `pad` 当成 crop 交差 |
| 独立 FFmpeg `vignette` / `lenscorrection`；光学 CPU 暗角 / `distortionK1` / `FilmGrainSpec`；FFmpeg `noise` | 维持推迟 |
| 初级 `eq` / `curves` / `hue` / `colorbalance`，以及 `vibrance` / `colorcorrect` / `colorcontrast` / `colorlevels` / `colortemperature` / `selectivecolor` / `grayworld` / `monochrome` | 仍拒绝整族初级调色与白平衡 / 发明检测。本阶段只开单独的 `exposure` EV 规划器，不得用 `eq=brightness` 交差（本机 `eq=brightness=0.5` SHA `c7f316dc…` ≠ `exposure=0.5` SHA `254cb3a2…`） |
| `chromashift`、`chromanr`、去带去块、锐化、开尔文白平衡、Look / legalize / tonemap | 不是 EV 补偿 |
| `rgbashift` | 维持拒绝 |
| 自动 EXIF / 重力 / 自拍检测、负延迟、交付帧率 / `minterpolate` / `fps` conform、`silenceremove`、未证实的 TV↔PC range、交付交织包装 | 维持 Phase 33 结论，无新证据 |
| `zoompan`、`dialoguenhance`、裸 `apad`、单独 `dcshift`、`median` / `removegrain`、`atadenoise` / `fftdnoiz` / `cas` / `deesser` / `fspp` | 维持拒绝。本机再次确认裸 `apad` 会一直垫（`-t 5` 才停在 5.000 s）。显式 `pad_dur` / `whole_dur` 仍可能有价值（3 s + `pad_dur=1` → 4.000 s / 192000 samples，尾段全零），但不是本套件主线 |
| `crossfeed` / `bs2b` / `speechnorm` / `crystalizer` / `asubcut` / `stereowiden` / `extrastereo` | 立体声宽度已由 33.04 覆盖；本阶段是动态响度，不是加宽 |
| `asoftclip`、视频 `limiter`、交付 `tpad`、`compensationdelay` / `haas` / `virtualbass` | 维持拒绝 |
| `loudnorm` / `loudness_conform` / `platform_loudness`、`alimiter` / `acompressor` | 节目级响度与限幅已有。本机单次 `loudnorm=I=-16` 会把 48 kHz 变成 **192 kHz**，不得当 `dynaudnorm` 交差 |

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0537–0541**（0532–0536 仍为 Phase 33），实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**，不写 ADR 文件、不实现任何增量、不派发队友、不创建 `/workspace/studio-p34-*` 克隆。

实现克隆的**唯一父提交**是 dest 上的本规划提交（写入本文件时 SHA 尚未产生，派发时以 dest 该提交为准），不要快进到后续增量，也不要以 Phase 33 的 `1a425ad7` 为父提交。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 34.01 | 保尺寸方向模糊规划器 | `packages/studio_motion_fx/lib/src/dblur/` | 0537 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p34-dblur` · `feat/studio-p34-dblur` |
| 34.02 | 交付偶数裁切规划器 | `packages/studio_interchange/lib/src/delivery_crop/` | 0538 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p34-delivery-crop` · `feat/studio-p34-delivery-crop` |
| 34.03 | 曝光补偿规划器 | `packages/studio_color_hdr/lib/src/exposure/` | 0539 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p34-exposure` · `feat/studio-p34-exposure` |
| 34.04 | 动态响度归一规划器 | `packages/studio_audio_dsp/lib/src/dynaudnorm/` | 0540 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p34-dynaudnorm` · `feat/studio-p34-dynaudnorm` |
| 34.05 | Phase 34 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0541 | 导向套件 295→299+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机在 `1a425ad7` 上复跑，**不要抄 Phase 33 规划稿里对 `ed9c9ad4` 的旧数**；`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-04 Asia/Shanghai。四包 `dart test` 均为全绿。导向套件必须在 `packages/studio_editor_ui` 下跑，且包含 `test/phase10_workflow_workbench_test.dart`，不是 `phase10_workflow_test.dart`）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **558** |
| `studio_interchange` | **372** |
| `studio_color_hdr` | **435** |
| `studio_audio_dsp` | **463** |
| 导向工作台套件（`packages/studio_editor_ui`，ADR 0536） | **295** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。导向工作台套件在 33.05 的 **295** 基础上至少 +4（期望 **299+**）。

barrel 只在各包当前末项之后恰好 +1（不得重排、不得用克隆 barrel 整文件覆盖 dest）：

- `studio_motion_fx`：在 `shear` 之后追加 `export 'src/dblur/dblur.dart';`
- `studio_interchange`：在 `delivery_scale` 之后追加 `export 'src/delivery_crop/delivery_crop.dart';`
- `studio_color_hdr`：在 `chromashift` 之后追加 `export 'src/exposure/exposure.dart';`
- `studio_audio_dsp`：在 `extrastereo` 之后追加 `export 'src/dynaudnorm/dynaudnorm.dart';`

现场视频板与 Phase 33 交付缩放相同：`testsrc2` 320×180 / 24 fps / 48 帧，raw yuv420p SHA `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`（4147200 bytes）。现场立体声板与 Phase 33 extrastereo 相同：48 kHz / 2 ch / 144000 samples / 3.000000 s，WAV SHA `e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`，峰值 −30.060426 dB，RMS ≈ −33.0737 dB。E2E 应用与既有交付脚本相同的 2.000 s / 3.000 s 探针法（不要用 nut/ffv1 容器上的 1.958333 s 当时长准绳）。

### 34.01 保尺寸方向模糊（ADR 0537）· 美术设计

- 克隆：`/workspace/studio-p34-dblur`，分支 `feat/studio-p34-dblur`（无 upstream；push URL `DISABLED`）。
- 输入：宽、高、帧率、时长、调用方声明的 `angle`（度，`[0, 360]`）与 `radius`（`[0, 8192]`）。缺半径或 `radius=0` → `insufficientDblurSpec` + 空图（本机 `radius=0` 与源位级相同，不能当已模糊）。角度或半径越界、非有限 → `invalidDblurSpec` + 空图，不夹紧。
- 行为：输出确定性 `dblur` 图，键序按本二进制：`angle`、`radius`、`planes`，全部写出；`planes=15`（全部平面）。施加预设永远写出三键，并按 `studio_motion_fx` 兄弟模块（`shear`）在末尾追加 `format=yuv420p`。输出 pad 为 `vout`。不得发 `enable=`，不得发裸 `dblur`。
- 锁定图（本机 7.1.5；画幅保持 320×180、48 帧）：
  - `dblur_horizontal`：`[0:v]dblur=angle=0:radius=5:planes=15,format=yuv420p[vout]`，raw SHA `ebc999fa762f659bbcf363bf2564d299623e84745aebe506797150dfc1c30987`
  - `dblur_diagonal`：`[0:v]dblur=angle=45:radius=5:planes=15,format=yuv420p[vout]`，raw SHA `43d11f6911ff1f5ed277e1ab04f96f2d94dcd6cea0267d6d57373ef481d996e0`
  - `dblur_vertical`：`[0:v]dblur=angle=90:radius=5:planes=15,format=yuv420p[vout]`，raw SHA `6ca9f1ffd2e2d86adacc99221e5588f557c7a233473bab7871804200313e3d30`
  - `dblur_strong`：`[0:v]dblur=angle=45:radius=12:planes=15,format=yuv420p[vout]`，raw SHA `6451d8b2263e05e31fcfa74ef407b90221af8709e40a76594739ad7a110aab2c`
  - `report_only`：空图，回显已声明的 angle/radius/planes 与源画幅，不改帧
- **禁止裸 `dblur`。** 本机裸滤镜与 `angle=45:radius=5:planes=15` 同位级（省略 `planes` 也相同），默认就会改像素（对角 SHA `43d11f69…`，Y MAD ≈ 7.81），**绝不能当 `report_only`。** `format=yuv420p` 在本机 yuv420p 板上不改 raw SHA，但仍须写出。
- 工作台默认建议：`dblur_horizontal`。
- E2E：`tools/local_render_ai/dblur_e2e.sh`（模式 100755，`/tmp` + `trap`，建议环境变量 `STUDIO_P34_DBLUR_E2E_DIR`）。`report_only` / 空规格 / `radius=0` 按 copy_source。对照：`gblur=sigma=5` SHA `ebd4d9c4d7d07a3e0bf38cfb5b6c5db8c85d3f42227eff99c71f4eb75d87d7ca`、`tmix=frames=5` SHA `f297ce64b96b018e9dddfffcba2ae341a41045c0c277046a0914aa2f04192954`，均不得交差。
- 状态键建议：`directionalBlur*` / `p34-dblur-*`，与 `frameShear*` / `p33-shear-*` / `inverseTelecine*` / `p32-ivtc-*` / `socialFit*` / `deskewRotate*` / `expandRotate*` / `keystonePerspective*` / `freezeHold*` / `deinterlace*` 彻底隔离。规划器本身不拉起 FFmpeg。

### 34.02 交付偶数裁切（ADR 0538）· 跨端

- 克隆：`/workspace/studio-p34-delivery-crop`，分支 `feat/studio-p34-delivery-crop`（无 upstream；push URL `DISABLED`）。
- 输入：源宽高、帧率、时长（ms，与 `delivery_scale` 一致）、调用方声明的偶数目标宽高，以及可选原点 `x` / `y`。缺宽或高、或只给一侧 → `insufficientCropSpec` + 空图（不与预设默认混用，也不发明居中目标）。同尺寸居中裁切、裸 `crop`、或 `crop=320:180` 在本机是位级 identity，不得当「已裁切」。非正、非整数、奇数、越界（`w>srcW` / `h>srcH` / `x+w>srcW` 等）→ `invalidCropSpec` + 空图，**不夹紧**。
- 行为：规划器先把居中原点算成整数字面量（本机 320×180 上 160×90 的中心是 `x=80,y=45`），永远写出 `crop=W:H:X:Y`，再按交付兄弟模块追加 `format=yuv420p`。不得发表达式（`iw`/`ih`/`(in_w-out_w)/2`），不得发 `keep_aspect=1`，不得发裸 `crop` 或只写 `crop=W:H` 却声称已锁定原点。输出 pad 为 `vout`。不得发 `enable=`。
- 锁定图（源 320×180 / 48 帧）：
  - `crop_160x90`：`[0:v]crop=160:90:80:45,format=yuv420p[vout]`，输出 160×90 / 48 帧，raw SHA `a4f33bfe03eff75131df9ea5f05b11784db55c48b120111f6f275bead4d3a4e1`（1036800 bytes）；省略原点的 `crop=160:90` 与本图同位级，但施加图仍必须写出 `80:45`
  - `crop_160x90_topleft`：`[0:v]crop=160:90:0:0,format=yuv420p[vout]`，SHA `8bf42a57fee1d394fe0f78fd27a1a638360a3214a85bf517eb42cb9e149dd3d9`（与中心图互异）
  - `report_only`：空图，回显已声明的偶数 W/H/X/Y 与源画幅，不改帧
- **本机 `crop=161:91` 会静默收成 160×90**，像素 SHA 甚至等于中心 `160:90:80:45`。规划器必须自己拒绝奇数，绝不能靠 FFmpeg「自动改偶数」交差。`crop=640:360` 初始化失败（exit −22）。`format=yuv420p` 不改 raw SHA，但仍须写出。
- 工作台默认建议：`crop_160x90`。
- E2E：`tools/local_render_ai/delivery_crop_e2e.sh`（模式 100755，`STUDIO_P34_DELIVERY_CROP_E2E_DIR`）。`report_only` / 空规格 / 同尺寸 identity / 奇规格按 copy_source 或空图，不得按已裁切写出。对照：`scale=160:90:flags=lanczos,setsar=1,format=yuv420p` SHA `89e529b458abb23672628a8363904715fdb95044b65133257936c4fa8c026f80` ≠ 中心 crop，不得交差。超大裁切按预期失败，不得当通过。
- 状态键建议：`deliveryCrop*` / `p34-crop-*`，与 `deliveryScale*` / `p33-scale-*` / `deliveryFillborders*` / `p32-fillborders-*` / `letterboxCrop*` / `socialFit*` / `deliveryOrientation*` / `deliveryFlip*` / `deliveryDelogo*` / `privacyBlur*` 彻底隔离。规划器本身不拉起 FFmpeg。

### 34.03 曝光补偿（ADR 0539）· 字幕导出

- 克隆：`/workspace/studio-p34-exposure`，分支 `feat/studio-p34-exposure`（无 upstream；push URL `DISABLED`）。
- 输入：宽、高、帧率、时长、调用方声明的 `exposure`（`[-3, 3]`）与可选 `black`（`[-1, 1]`，默认 0）。缺声明，或 `exposure=0` 且 `black=0` → `insufficientExposureSpec` + 空图。越界或非有限 → `invalidExposureSpec` + 空图，不夹紧。
- 行为：输出确定性 `exposure` 图，键序按本二进制：`exposure`、`black`，全部写出。按 `studio_color_hdr` 兄弟模块（`chromashift` / `chromanr`）**不要**追加 `format=yuv420p`。输出 pad 为 `vout`。不得发 `enable=`，不得发裸 `exposure`。
- 锁定图（画幅保持 320×180、48 帧）：
  - `exposure_plus_half`：`[0:v]exposure=exposure=0.5:black=0[vout]`，raw SHA `254cb3a2565fad9f34f4e81668d2f164c600e5069c30bba975b69471a641590f`
  - `exposure_plus_1`：`[0:v]exposure=exposure=1:black=0[vout]`，SHA `51c89b23179cde67317e8155d74a05dce18d2db76e17f83dbed40dcc672ab351`（Y mean 121.598 → 130.604，Y MAD ≈ 9.01）
  - `exposure_minus_1`：`[0:v]exposure=exposure=-1:black=0[vout]`，SHA `7106a8df4a1634a93ba730b4d6c897fe57e6ff04b2c355ccce745c82c6c20aa7`（Y mean → 69.044，Y MAD ≈ 52.55）
  - 可选对照（不是必须预设，但 ADR 须记录）：`exposure=1:black=0.05` SHA `15b5e3a75d7bf384ae8833b1e53727d1bc4420841edbc61ada9e9eda8f1c980a` ≠ `black=0`
  - `report_only`：空图，回显已声明的 exposure/black 与源画幅，不改帧
- **禁止裸 `exposure`，也禁止把 `exposure=0:black=0` 当 identity。** 本机裸滤镜与显式零键同位级（SHA `a1c1f81182288973a8764130a3a4d86abe6d75c8a258d4e852ee71d71820c376`），**仍会改像素**（Y MAD ≈ 0.275，约 11.3% 的 Y 样本变化）。这条路径必须空图，不得当 `report_only`，也不得当「已补偿且画面不变」。
- 工作台默认建议：`exposure_plus_half`。
- E2E：`tools/local_render_ai/exposure_e2e.sh`（模式 100755，`STUDIO_P34_EXPOSURE_E2E_DIR`）。必须分 Y / U / V 报告 MAD 与均值，不能只看整帧 SHA。`report_only` / 空规格 / 双零按 copy_source。对照：`eq=brightness=0.5` SHA `c7f316dc78c2e2a6dbbfe4c4cd19188508846b0171b4818c76a1069b5dd6447e` ≠ `exposure=0.5`；`vibrance` 默认 / `intensity=0` 也不是 identity（SHA `9978cf3e…`），不得交差，也不得把 `vibrance` 当本增量的第二条路径。
- 状态键建议：`exposureComp*` / `p34-exposure-*`，与 `chromaShift*` / `p33-chromashift-*` / `chromaNr*` / `p32-chromanr-*` / `denoise*` / `whiteBalance*` / `sharpen*` / `deband*` / `deblock*` / `colorspaceMatrix*` / look-match / legalize / tonemap 前缀彻底隔离。规划器本身不拉起 FFmpeg。

### 34.04 动态响度归一（ADR 0540）· 音频

- 克隆：`/workspace/studio-p34-dynaudnorm`，分支 `feat/studio-p34-dynaudnorm`（无 upstream；push URL `DISABLED`）。
- 输入：采样率、声道数、时长、调用方声明或预设的 `framelen` / `gausssize` / `peak` / `maxgain`（及可选 `targetrms`）。缺窗口或峰值规格且无预设 → `insufficientDynaudnormSpec` + 空图。`gausssize` 须为奇数（本机允许 3–301）；`framelen` 须在 10–8000 ms；越界、偶数窗、非有限 → `invalidDynaudnormSpec` + 空图，不夹紧。本规划器接受单声道与立体声（与 `extrastereo` 不同，不必拒绝 1 ch）；不得改采样率或声道数。
- 行为：输出确定性 `dynaudnorm` 图，键序按本二进制长名：`framelen`、`gausssize`、`peak`、`maxgain`、`targetrms`、`coupling`、`correctdc`、`altboundary`、`compress`、`threshold`，全部写出（布尔用 `1`/`0`）。输出 pad 为 `dn_out`（不得复用 `es_out` / `aem_out` / `mhn_out` / `rhp_out` / `hlp_out`）。不得发 `enable=`，不得发裸 `dynaudnorm`，不得发默认 `framelen=500:gausssize=31` 却在 3 s 板上声称已归一。
- 锁定图（源 48 kHz / 2 ch / 144000 / 3.000000 s，峰值 −30.060426 dB）：
  - `dynaudnorm_mild`：`[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]`。本机峰值 −30.060426 → **−10.062115 dB**（升约 19.998 dB，即 `maxgain=10`），RMS −33.0737 → −13.4549 dB；WAV SHA `98dc328526db78991a1292f0f1ac7a3b538e03afb12340e252c882d6e35bc06c`；布局 / 采样率 / 时长 / 样本数不变
  - `dynaudnorm_strong`：同上但 `maxgain=100`。本机峰值 → **−0.651262 dB**，RMS → −4.0578 dB；WAV SHA `310049598ccbf85ce5616072b008589df229529c7591cb90bbadf167df8df041`
  - `report_only`：空图，回显已声明的窗口 / 峰值 / 增益，不改 PCM
- **禁止裸 `dynaudnorm`，也禁止把默认 `framelen=500:gausssize=31` 当 3 s 板的施加证明。** 本机在官方 3 s 板上，裸滤镜与默认键都是位级 identity（SHA 仍为 `e463e111…`，峰值仍为 −30.060426 dB），因为默认高斯窗约 31×500 ms ≈ 15.5 s，短于节目就基本不动。同一默认图在 20 s 板上才会改 PCM（峰值 −30.060426 → −13.154848 dB）。3 s E2E 必须用上面锁定的短窗。`aformat=fltp` 再写回 s16 与直接 s16 的 mild SHA 相同，不必为交差而加一层。
- 工作台默认建议：`dynaudnorm_mild`。
- E2E：`tools/local_render_ai/dynaudnorm_e2e.sh`（模式 100755，`STUDIO_P34_DYNAUDNORM_E2E_DIR`）。源板复用 extrastereo 的 3 s 立体声正弦。`report_only` / 空规格为 copy_source。对照：单次 `loudnorm=I=-16:LRA=11:TP=-1.5` 会把采样率变成 **192000**，不得交差；`alimiter` 也不得交差。不要用 s16 往返去证明与 `loudnorm` 等价。
- 状态键建议：`dynaudNorm*` / `p34-dynaudnorm-*`，与 `extraStereo*` / `p33-extrastereo-*` / `aemphasis*` / `p32-emphasis-*` / `mainsHumNotch*` / `hissLowpass*` / `rumbleHighpass*` / `cleanup*` / `dialogueCleanup*` / `loudness*` / `loudnessConform*` / `p20-cleanup-*` / `p29-rumble-*` / `p30-hiss-*` / `p31-hum-*` 彻底隔离。规划器本身不拉起 FFmpeg。

### 34.05 默认工作台总装（ADR 0541）

父助手在 dest 上实现，无队友克隆。不新增页签，不改 `desktop_workbench_shell.dart` 与预制 overflow（同 25.05–33.05）。规划器不得在工作台里直接拉起 FFmpeg。空规格 / 非法规格须露出稳定错误码，不得假装已经施加。

接线（放在 Phase 33 对应块之后）：

- 动效 → 34.01 方向模糊，放在 Phase 33 错切之后（隔离于 `directionalBlur*` 以外的 `frameShear*` / `p33-shear-*` / `inverseTelecine*` / `p32-ivtc-*` / `socialFit*` / `deinterlace*` / `editTransition*` / `deliveryBumper*` / `chromaKey*` / `bookendFade*` / `freezeHold*` / `deskewRotate*` / `expandRotate*` / `keystonePerspective*` / `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`）。建议前缀：`directionalBlur*` / `p34-dblur-*`。默认预设 `dblur_horizontal`
- 渲染队列 / 导出交付 → 34.02 交付裁切，放在 Phase 33 交付缩放之后（隔离于 `deliveryCrop*` 以外的 `deliveryScale*` / `p33-scale-*` / `deliveryFillborders*` / `p32-fillborders-*` / `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` / `deliveryOrientation*` / `deliveryFlip*` / `deliveryPhotosensitivity*` / `deliveryDelogo*` / `broadcastLegalize*` / `chapterSuggest*` / `socialFit*`；合法交付施加，不挤占预制区）。建议前缀：`deliveryCrop*` / `p34-crop-*`。默认预设 `crop_160x90`
- 调色 → 34.03 曝光补偿，放在 Phase 33 色度位移之后（隔离于 `exposureComp*` 以外的 `chromaShift*` / `p33-chromashift-*` / `chromaNr*` / `p32-chromanr-*` / `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` / `deband*` / `deblock*` / `colorspaceMatrix*` / look-match / legalize / tonemap 前缀）。建议前缀：`exposureComp*` / `p34-exposure-*`。默认预设 `exposure_plus_half`
- 混音 → 34.04 动态响度归一，放在 Phase 33 立体声加宽之后（隔离于 `dynaudNorm*` 以外的 `extraStereo*` / `p33-extrastereo-*` / `aemphasis*` / `p32-emphasis-*` / `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` / `dubConform*` / `bookendAfade*` / `avDelay*` / `rumbleHighpass*` / `hissLowpass*` / `mainsHumNotch*` / `loudness*` / `loudnessConform*` / **`cleanup*` / `dialogueCleanup*`**，尤其不得复用 Phase 20 清理页或 `p29-rumble-*` / `p30-hiss-*` / `p31-hum-*` / `p32-emphasis-*` / `p33-extrastereo-*`）。建议前缀：`dynaudNorm*` / `p34-dynaudnorm-*`。默认预设 `dynaudnorm_mild`

状态字段必须与 Phase 9–33 已有键隔离（含上表及 `captionBurnin*` / `phase27*`–`phase33*` / `expandRotate*` / `deliveryPhotosensitivity*` / `deblock*` / `hissLowpass*` / `deskewRotate*` / `deliveryFlip*` / `deband*` / `rumbleHighpass*` / `keystonePerspective*` / `p31-keystone-*` / `deliveryDelogo*` / `p31-delogo-*` / `colorspaceMatrix*` / `p31-colorspace-*` / `mainsHumNotch*` / `p31-hum-*` / `inverseTelecine*` / `p32-ivtc-*` / `deliveryFillborders*` / `p32-fillborders-*` / `chromaNr*` / `p32-chromanr-*` / `aemphasis*` / `p32-emphasis-*` / `frameShear*` / `p33-shear-*` / `deliveryScale*` / `p33-scale-*` / `chromaShift*` / `p33-chromashift-*` / `extraStereo*` / `p33-extrastereo-*` / `cleanup*` / `dialogueCleanup*` 等）。导向工作台套件在 33.05 的 **295** 基础上至少 +4（期望 **299+**），且必须在 `packages/studio_editor_ui` 目录下跑（含 `test/phase10_workflow_workbench_test.dart`）；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44（使用 `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`，不要用 `/usr/bin/python3 -m pytest`）；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 25.05–33.05）。空规格 / 非法规格须露出稳定错误码，不得假装已经施加。混音页仍应继续显示既有的 `p20-cleanup-title`、`p29-rumble-title`、`p30-hiss-title`、`p31-hum-title`、Phase 32 去加重标题以及 Phase 33 立体声加宽标题，不得覆盖。

## 4. 共同红线

- 公共计数保持 0/62/12/13（XD 0/8/1/1）；不得改冻结 `remainingAcceptance` 字符串、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`、或 `pubspec` 版本策略外的无关字段。
- `packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`；Web 安全 Dart 包零 `dart:io`、零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。
- 实现克隆：完整目录克隆（非 worktree），无 upstream，`remote.origin.pushurl=DISABLED`，fetch 源为 dest。Author/Committer 仅通过环境变量 `Grok Bot <grok-bot@example.invalid>`，**不得运行 `git config`**。单提交，不推送、不开 PR、不占用 ADR 编号。
- barrel 只追加、不重排既有 export。E2E 脚本模式 `100755`，工作目录可用环境变量，临时文件须 `trap` 清理。
- 规划器本身不得拉起 FFmpeg；E2E 脚本才调用 `/usr/bin/ffmpeg` 7.1.5。
- 验收仅 Linux/Web；跳过真机、付费 API、商店发行验收。不得把真机、付费 API 或商店发行标成通过。
- 不得提交 `build/`、视频素材、模型权重；T-4 不做 `add_links`。
- 父助手在隔离重放时才写入保留的 ADR 0537–0541；本规划文档不得预先创建这些 ADR 文件。

## 5. 残余范围风险与非本阶段目标

本阶段不覆盖：独立 FFmpeg `vignette` / `lenscorrection`、FFmpeg `noise` 交付颗粒、初级 `eq`/`curves`/`hue`/`colorbalance` 及其它一级调色滤镜（含 `vibrance` / `colorcorrect` / `colorcontrast` / `colorlevels` / `colortemperature` / `selectivecolor` / `grayworld` / `monochrome`，本阶段只开单独的 `exposure`）、自动 EXIF/重力/自拍检测、负延迟、交付帧率/`minterpolate` conform、`tmix`、`silenceremove`、TV↔PC range、交付交织、`atadenoise`/`fftdnoiz`/`cas`/`deesser`/`fspp`、未锁定的 `zoompan`、`dialoguenhance`、裸 `apad`（显式 `pad_dur` / `whole_dur` 仍可能有价值，但不是本套件主线）、单独 `dcshift`、用 `detelecine` 冒充 IVTC、`median`/`removegrain`、`crossfeed`/`bs2b`/`speechnorm`/`crystalizer`/`asubcut`/`stereowiden`、`asoftclip`、视频 `limiter`、交付 `tpad` 补时长、`compensationdelay`/`haas`/`virtualbass`、`rgbashift`、`mpdecimate`、`gblur` / `avgblur` / `boxblur`。也不要把 `gblur`/`tmix` 当成 `dblur`、把 `scale`/`pad`/`letterbox_crop`/`social_fit` 当成交付 `crop`、把 `eq=brightness` 或 `vibrance` 当成 `exposure`、把 `loudnorm`（本机会升到 192 kHz）或 `alimiter` 当成 `dynaudnorm`、把光学暗角当成 `vignette`、或把 `dialoguenhance`/`stereowiden` 当成动态响度。

**派发前风险提示（供父助手）：**

- **裸 `dblur` 默认就是 `angle=45:radius=5:planes=15`，会改像素**（对角 SHA `43d11f69…`）；`report_only` 必须空图。`radius=0` 是 identity，不能当已模糊。画幅 / 48 帧必须保持。不要用 `gblur` / `tmix` / `boxblur` 交差。本阶段只重开 `dblur`，不要顺便把 `gblur` 也做进来。
- **裸 `crop` 与同尺寸 `crop=320:180` 是位级 identity**，不能当「已裁切」。必须写出整数字面量 `W:H:X:Y`。**奇数 `crop=161:91` 会静默变成 160×90 且 SHA 等于中心偶数裁切**，规划器必须自己拒绝奇数，绝不能把这张 SHA 当奇数输出的通过证明。不要用 `scale` 或 `pad` 交差。超大窗口本机会直接失败。
- **裸 `exposure` 与 `exposure=0:black=0` 不是 identity**（SHA `a1c1f811…`，Y MAD ≈ 0.275）。零声明必须空图，不能当 `report_only`，也不能当「已补偿且画面不变」。验收要报 Y/U/V MAD 与均值。不要用 `eq` 或 `vibrance` 交差；也不要再顺手做一条 `vibrance` 规划器。
- **裸 / 默认 `dynaudnorm`（`framelen=500:gausssize=31`）在官方 3 s 板上是位级 identity**；同一默认图在 20 s 板上才会把峰值从 −30.060426 升到 −13.154848 dB。3 s E2E 必须用锁定短窗 `framelen=100:gausssize=3`。不要用单次 `loudnorm` 交差（本机会把 48 kHz 变成 192 kHz）。不要改采样率或声道数。工作台必须与 `extraStereo*`、`aemphasis*`、`rumbleHighpass*`、`hissLowpass*`、`mainsHumNotch*`、Phase 20 `cleanup*` / `dialogueCleanup*` 彻底隔离。
