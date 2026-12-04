# Phase 32 · 逆电编、边缘填补、色度降噪与去加重套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `a54fb1c14fd8407f005aba4458cc19d5bea31a97`（Phase 31 / ADR 0526）  
English theme: *Inverse telecine, border fill, chroma NR, and de-emphasis suite*

## 1. 为什么是现在

Phase 15–31 已补齐跳切、填充词、房间声、配音对齐、花字、色键（含键内 despill）、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配（含 letterbox / pillarbox `pad` 与 `boxblur` 背景）、隐私模糊/马赛克、去闪、去咔嗒、解交织（`bwdif` / `yadif`）、已知黑边裁切、视频降噪（`hqdn3d` / `nlmeans`）、`adeclip`、节目级书签淡化（`fade` / `afade`）、持久交付水印、开尔文白平衡、冻结帧 hold（`tpad` clone）、交付取向校正（90° 级 `transpose`）、画面锐化（`unsharp`）、通用音画延迟（`adelay`）、保持宽高的小角度水平微调、交付镜像、画面去带、单独隆隆高通、包围盒扩张旋转、交付观感闪光抑制、画面去块、单独嘶声低通、梯形透视校正（`perspective`）、交付去标（`delogo`）、声明式 SDR 色域矩阵转换（`colorspace`）与市电哼声窄带陷波（`bandreject`）。Phase 31 把 **独立 FFmpeg `vignette` / `lenscorrection`、初级 `eq`/`curves`/`hue`/`colorbalance`、自动 EXIF/重力/自拍检测、负延迟、交付帧率/`minterpolate` conform、`tmix`、`silenceremove`、`cas`、单独 `deesser`、未证实的 TV↔PC range 拉伸、交付交织包装、以及当时尚未做现场锁定的 `fillborders`** 列为残余候选。工作台上也还没有「按调用方声明的场序做 2:3 逆电编、按调用方给定边宽做保尺寸边缘填补、按阈值做只动色度的降噪、按调用方声明的加重曲线做去加重」的可 E2E 验收施加路径。海外创作者在「梯形、去标、601→709、市电哼声已齐」之后，对胶转磁成片、传感器/过扫描脏边、高 ISO 色度斑点、以及 CD/黑胶/调频已加重素材，仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 7.1.5 验收的能力：

1. 对调用方声明为 2:3 电编的成片做逆电编（`fieldmatch` + `decimate`），恢复 24 fps 逐行，而不是 Phase 25 的 `bwdif`/`yadif` 解交织（解交织会保持或抬高帧率，不会按 5 取 4 恢复胶片节奏），更不是发明场序或电编检测
2. 按调用方给定的左/右/上/下边宽做保尺寸边缘填补（`fillborders`），而不是已知黑边 `crop`（会缩小画幅），也不是交付去标（改的是矩形内部像素），更不是规划器自己找脏边
3. 按调用方给定的阈值做只作用于色度的降噪（`chromanr`），而不是已有的 `hqdn3d` / `nlmeans` 通用降噪（本机板上后者会动 luma、几乎不动这次的色度噪声），更不是 `atadenoise` / `fftdnoiz` / `cas` 再开一条通用降噪
4. 按调用方声明的加重曲线做去加重（`aemphasis` reproduction），而不是隆隆 `highpass`、嘶声 `lowpass`、市电 `bandreject` 或对白清理复合图，更不是发明「自动识别 CD/RIAA/FM」

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 范围取舍（拒绝重做与弱替代）

以下能力已在 dest 上存在或已在 Phase 15–31 明确覆盖，**不得**再作为 Phase 32 增量重做或用弱替代冒充：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 解交织 `bwdif` / `yadif`（需调用方声明交织与场序，不发明检测） | 逆电编是 2:3 场匹配后再 `decimate=cycle=5`，输出 24 fps；解交织保留 30 fps（本机对电编板 `bwdif=send_frame` 仍为 60 帧 / 30 fps）。不得用 `bwdif`/`yadif`/`w3fdif`/`estdif`/`nnedi` 冒充 IVTC |
| `detelecine`（本机 7.1.5 已探测，见下） | 能回到 24 fps / 48 帧，但像素与源不对齐；裸 `detelecine` 与显式 `first_field=top:pattern=23` 不一致，补上文档默认 `start_frame=0` 又会再变一版。本阶段主路径锁定 `fieldmatch`+`decimate`，不用 `detelecine` 交差 |
| 社媒画幅适配 `social_fit`（已含 letterbox / pillarbox `scale`+`pad` 与 `boxblur` 背景）、已知黑边 `letterbox_crop`（crop 后可跟 `setsar=1`）、隐私模糊/马赛克、交付去标 `delogo`、持久水印、交付取向 / 镜像、观感 `photosensitivity` | 不去重做「交付加框」、模糊背景或正方形像素 conform；`fillborders` 保持画幅，只改边带像素，不是裁切、不是矩形内去标、不是隐私遮挡 |
| `deflicker`、降噪 `hqdn3d`/`nlmeans`、播出合法化（`limiter` 等）、Look / LUT / tonemap / optical 胶片外观（含 CPU 暗角、色散与 `distortionK1`）、白平衡、锐化、去带、去块、色域矩阵 `colorspace`、Phase 11 `ColorSpaceTransformSpec` | `chromanr` 不是通用降噪、不是去带/去块、不是 Look；不得用 `hqdn3d`/`nlmeans`/`atadenoise`/`fftdnoiz`/`cas`/`fspp`/`gradfun`/`eq`/`curves`/`hue`/`colorbalance`/`vignette`/`colormatrix` 冒充本路径 |
| 切点 `acrossfade` / 切点 `afade`、节目级 `bookend_afade`、脉冲 `adeclick`、限幅 `adeclip`、对白清理（含 `outdoor_wind_rumble` 与内嵌 `highpass`/`lowpass`/`deesser`/`afftdn`）、房间声、侧链闪避、响度合规、配音对齐、通用 `adelay`、stems / voice_enhance / fx_chain、单独隆隆 `highpass`、单独嘶声 `lowpass`、市电 `bandreject` | 单独 `aemphasis` ≠ 高通/低通/陷波 ≠ 对白清理复合图 ≠ `voice_enhance` 本地引擎合约。本机 `dialoguenhance` 会把立体声或单声道变成 **3.0** 声道布局，不作为本阶段主路径 |
| 跳切、填充词、J/L 句柄、章节建议、多机位、速度坡道/`retime`（含 identity `fps=`） | 不做交付帧率 conform / `minterpolate`；不把 `fps=` 接到逆电编图后面（见现场探测） |
| 用 `bwdif`/`yadif`/`detelecine` 冒充 IVTC；把 `fieldmatch` 的 `order=auto` 留给规划器「自动认场」；在 `decimate` 后再接 `fps=24`；用 `crop`/`delogo`/`boxblur`/`pad` 冒充 `fillborders`；用裸 `fillborders`（全 0，本机与源 SHA 相同）冒充已填边；用 `hqdn3d`/`nlmeans` 冒充 `chromanr`；用裸 `aemphasis`（默认就是 CD reproduction，会改 PCM）冒充 `report_only`；用 `highpass`/`treble`/`equalizer` 冒充去加重 | 拒绝 |
| 在规划器内拉起场序/电编检测、脏边检测、色度噪声检测、加重曲线识别，或伪造 EXIF/重力取向 | 与去标/黑边/隐私同一红线：只接受调用方已提供的场序与 2:3 声明、边宽、色度阈值、加重类型 |

**本机 FFmpeg 7.1.5-0+deb13u1（`/usr/bin/ffmpeg`）现场探测摘要（规划以二进制为准）：**

- `telecine=first_field=top:pattern=23`：320×180 / 24 fps / 48 帧的 `testsrc2` 变成 30 fps / 60 帧；裸 `telecine` 与该显式图像素相同。`first_field=bottom` 像素不同。
- `fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p`：从上述 TFF 电编板**位级恢复**源逐行 SHA `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`，48 帧、24 fps、画幅不变。`mode=pc_n` 在该板上同 SHA。BFF 电编板必须用 `order=bff` 才能位级恢复；错用 `order=tff` 失败。`order=auto` 或省略 `order` 在这块 TFF 板上碰巧与 `tff` 相同，**仍禁止发出**，以免在 BFF 素材上发明场序。
- 在 `decimate` 之后再接 `fps=24` 会掉到 47 帧且不再位级一致。**不要**把 `fps=` / `-vsync` 写进规划器滤镜图。E2E 用 raw YUV 或无损编码数帧，时长按 `frames / 24` 计为 2.000 s。
- 对未经电编的逐行源直接施加 `fieldmatch`+`decimate` 会改帧数（本机 48→39）。缺声明必须空图，不得假装已逆电编。
- `detelecine` 回到 24 fps / 48 帧但与源 SHA 不同；裸滤镜、显式 `first_field=top:pattern=23`、再写 `start_frame=0` 三者互不一致。不作为本阶段主路径。
- `bwdif=mode=send_frame:parity=tff:deint=all` 施加在电编板上仍是 30 fps / 60 帧。
- 裸 `fillborders` 与全 0 + `mode=smear` 对任意源都是位级 identity。`report_only` 与空规格必须发空图，不能靠这张「看起来无害」的默认图交差。`left+right > width` 或 `top+bottom > height` 会初始化失败（本机 320 宽上 `161+161` 失败，`160+160` 能初始化但没有剩余内部，规划器应拒绝 `>= width/height`）。`enable=` 会被接受，不得发出。`crop` 会缩小画幅（本机 8 px 四边裁后单帧 304×164）。在灰底加 8 px 红边的夹具上，`left=right=top=bottom=8:mode=smear`（或 `mirror`）后内部 Y 仍为 71、红边被填成内部灰，画幅仍为 320×180 / 48 帧；填宽小于脏边宽度时 smear 只会从脏边再取样，看起来像 no-op——E2E 填宽必须覆盖脏边。
- 裸 `chromanr` 与显式默认参数图相同；对干净 `smptebars` 位级 identity。对只在 UV 加噪的板：luma SHA 保持 `500ac0ad342dd6ad60d14a4d2725d4f9405611aad32d2bb60742f22b415372d4`（Y MAD=0），UV MAD≈4.49（max 17），U/V 标准差下降。同一板上 `hqdn3d=4:3:6:4.5` 几乎不动 UV（MAD≈0.08）却改了 luma SHA。更高 `thres` 色度抑制更强（20/30/50 的 U 标准差下降约 0.64 / 1.39 / 2.41），且 thres 15–80 均保持 luma 位级不变。不得发 `enable=`。
- 裸 `aemphasis` **不是** identity，它等于显式 `aemphasis=mode=reproduction:type=cd`（本机加 `level_in=1:level_out=1` 也相同），会改 PCM。`report_only` 必须空图。48 kHz 立体声 3.000 s 保持。CD reproduction 下 8 kHz 正弦峰值约从 −22.33 dB 降到 −27.94 dB（约 5.62 dB），1 kHz 几乎不动（约 0.006 dB），200 Hz 略升约 0.36 dB；`highpass=f=20` 与此不同。`type=cd/riaa/75fm/50fm/...` 各不相同。production 后再 reproduction 的 s16 往返不是位级可逆，E2E 不要用往返 SHA 当通过条件。不得发 `enable=`。
- 明确不当作本阶段主路径的其它本机陷阱：裸 `zoompan` 把 640×360 / 24 fps / 24 帧变成 **1280×720 / 25 fps / 2160 帧**（默认 `s=hd720`、`fps=25`、`d=90`）；`dialoguenhance` 把立体声或单声道变成 **3.0**；裸 `apad` 会无限垫静音（本机超时前已写出数 GB）；裸 `dcshift` 是 identity（`shift=0`），单独不够一个增量。

`fillborders` 在 Phase 31 只是「不是那一套件主线」而推迟，并非技术否定。本次用 7.1.5 锁定了 identity 陷阱、越界初始化失败、保尺寸与内部不变的夹具，因此作为 32.02 重新纳入，而不是用它去冒充去标。

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0527–0531**（0522–0526 仍为 Phase 31），实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**，不写 ADR 文件、不实现任何增量、不派发队友。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 32.01 | 2:3 逆电编规划器 | `packages/studio_motion_fx/lib/src/inverse_telecine/` | 0527 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p32-inverse-telecine` · `feat/studio-p32-inverse-telecine` |
| 32.02 | 交付边缘填补规划器 | `packages/studio_interchange/lib/src/delivery_fillborders/` | 0528 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p32-delivery-fillborders` · `feat/studio-p32-delivery-fillborders` |
| 32.03 | 色度降噪规划器 | `packages/studio_color_hdr/lib/src/chromanr/` | 0529 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p32-chromanr` · `feat/studio-p32-chromanr` |
| 32.04 | 去加重规划器 | `packages/studio_audio_dsp/lib/src/aemphasis/` | 0530 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p32-aemphasis` · `feat/studio-p32-aemphasis` |
| 32.05 | Phase 32 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0531 | 导向套件 287→291+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机复跑，`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-04 Asia/Shanghai，HEAD `a54fb1c14fd8407f005aba4458cc19d5bea31a97`；四包 `dart test` 均为全绿。导向套件必须在 `packages/studio_editor_ui` 下跑，且包含 `test/phase10_workflow_workbench_test.dart`，不是 `phase10_workflow_test.dart`）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **494** |
| `studio_interchange` | **321** |
| `studio_color_hdr` | **382** |
| `studio_audio_dsp` | **426** |
| 导向工作台套件（`packages/studio_editor_ui`，ADR 0526） | **287** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。导向工作台套件在 31.05 的 **287** 基础上至少 +4（期望 **291+**）。

### 32.01 2:3 逆电编（ADR 0527）· 美术设计

- 克隆：`/workspace/studio-p32-inverse-telecine`，分支 `feat/studio-p32-inverse-telecine`（无 upstream；push URL `DISABLED`）。
- 输入：画幅、帧率、时长、调用方声明的场序（`tff` 或 `bff`）以及「这是 2:3 电编素材」的预设或等效标志。**不得伪造场序检测、电编检测或读容器 `field_order` 当输入。** 缺完整声明 → 明确错误（建议 `insufficientIvtcSpec`）+ 空图，不得静默发出 `fieldmatch`（默认 `order=auto`）或 `detelecine`。错误场序不是「再自动猜一遍」，应仍按调用方声明发图，或在非法枚举时走 `invalidIvtcSpec` + 空图。
- 行为：输出确定性 FFmpeg `fieldmatch` + `decimate` 滤镜图。必须锁定本机已位级恢复的图：
  - `ivtc_23_tff`：`[0:v]fieldmatch=order=tff:mode=pc,decimate=cycle=5,format=yuv420p[vout]`
  - `ivtc_23_bff`：`order=bff`，其余相同
  - `report_only`：空图，回显声明的场序与 cycle，不改帧
  `fieldmatch` 关键序锁定 `order`、`mode`；`decimate` 锁定 `cycle=5`。本机 `mode=pc_n` 在 TFF 板上与 `pc` 同 SHA，本阶段仍钉死 `mode=pc`，不要改用默认 `pc_n` 却不写进图里。 **永远显式 `order=tff` 或 `order=bff`，禁止 `order=auto` 或省略 `order`。** 不得在图后再接 `fps=` / `setpts` / `minterpolate` / `bwdif` / `yadif` / `detelecine`。输出标签不要复用解交织既有 pad 名。不得发 `enable=`。
- 预设至少：`ivtc_23_tff`、`ivtc_23_bff`、`report_only`。若需要第四项，可加一个与 `ivtc_23_tff` 相同锁定图的显式 alias（例如 `ivtc_23_tff_pc`），不要再引入未探测的 cycle/pattern。
- 非目标：**不要修改** `social_fit/`、`deinterlace/`、`edit_transitions/`、`stabilization/`、`auto_reframe.dart`、`platform_safe_zone.dart`、`delivery/`、`caption_burnin/`、`delivery_bumpers/`、`chroma_key/`、`titles/`、`thumbnail/`、`masking/`、`matting/`、`bookend_fade/`、`freeze_hold/`、`deskew_rotate/`、`expand_rotate/`、`keystone_perspective/`、`camera/`、`studio_prefab_assets`。barrel 保留既有顺序，在末项 `keystone_perspective` 之后仅追加 `export 'src/inverse_telecine/inverse_telecine.dart';`
- E2E：先用 `telecine=first_field=top:pattern=23`（BFF 预设则 `first_field=bottom`）从 320×180 / 24 fps / 2.000 s / 48 帧的 `testsrc2`（或等价可复现源）做成 30 fps / 60 帧电编板，再施加对应预设；输出须 24 fps / 48 帧 / 320×180，时长按帧数计 2.000 s，且 raw `yuv420p` 与电编前源位级相同（本机源 SHA `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`）。`report_only` 与空规格须保持电编板的帧数与像素 SHA，不得渲染「已逆电编」成片。对照：`bwdif` 仍为 60 帧；不要用 `detelecine` 的非位级结果交差；不要在图里加 `fps=24`。
- 红线：新增 lib/测试零 `dart:io`，零 `0x7fffffffffffffff` / `1 << 63`，上限 `(1 << 53) - 1`。Dest 基线 `studio_motion_fx` **494**

### 32.02 交付边缘填补（ADR 0528）· 跨端

- 克隆：`/workspace/studio-p32-delivery-fillborders`，分支 `feat/studio-p32-delivery-fillborders`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、调用方给定的 `left`/`right`/`top`/`bottom`（像素）以及模式（或预设在夹具上的文档化边宽）。**不得在规划器内分析帧、伪造脏边/过扫描检测。** 四边皆 0 或缺完整规格 → `insufficientFillbordersSpec`（或等价码）+ 空图，不得发出裸 `fillborders`（本机与源 SHA 相同）。任一边为负、非有限，或 `left+right >= width` / `top+bottom >= height` → `invalidFillbordersSpec` + 空图（本机 `left+right > width` 会初始化失败；`== width` 虽能初始化但没有剩余内部，规划器同样拒绝）。这是合法交付施加路径，不挤占预制区。
- 行为：输出确定性 FFmpeg `fillborders` 滤镜图。锁定长名关键序 `left:right:top:bottom:mode`，fixed 预设再追加 `color`。建议锁定本机已通图（夹具边宽 8，与 E2E 一致）：
  - `fill_smear`：`fillborders=left=8:right=8:top=8:bottom=8:mode=smear`，导出可追加 `format=yuv420p`
  - `fill_mirror`：`mode=mirror`，边宽相同
  - `fill_fixed_black`：`mode=fixed:color=black`（本机省略 `color` 与 `color=black` 相同，仍应显式写出）
  - `report_only`：空图；若提供了合法边宽则回显夹紧后的四边与画幅
  不得发 `enable=`。不得用 `crop`/`letterbox_crop`、`delogo`、`pad`、隐私 `boxblur`/`geq`、实心 `drawbox` 或 `cover_rect` 冒充本路径。施加预设若省略四边，使用与 E2E 相同的夺具默认 8,8,8,8；`report_only` 不得虚构边宽。
- 预设至少：`fill_smear`、`fill_mirror`、`fill_fixed_black`、`report_only`。本阶段不必纳入 `wrap` / `fade` / `reflect` / `margins`（可在 ADR 记为未选模式）。
- 非目标：**不要修改** `archive/`、`deliverable_matrix/`、`export_budget/`、`formats/`、`keymap/`、`letterbox_crop/`、`master_qc/`、`model/`、`privacy_blur/`、`render/`、`review/`、`roundtrip/`、`delivery_watermark/`、`delivery_orientation/`、`delivery_flip/`、`delivery_photosensitivity/`、`delivery_delogo/`。barrel 保留既有顺序，在末项 `delivery_delogo` 之后仅追加 `export 'src/delivery_fillborders/delivery_fillborders.dart';`
- E2E：320×180 / 24 fps / 2.000 s / 48 帧，均匀灰底（RGB 64,64,64，本机 Y=71）加 8 px 不透明红边。施加 `fill_smear` / `fill_mirror` 后画幅与时长保持，内部（8,8）–（312,172）Y 仍为 71，红边被填成内部灰（本机顶边 Y 81→71）；`fill_fixed_black` 内部仍为 71、边为黑（本机顶边 Y=16）。`report_only`、空规格与非法越界规格像素 SHA 与源相同，且不渲染「已填边」成片。不要用 `crop` 缩小画幅交差。夹具脏边必须被填宽完全覆盖，否则 smear 会从脏边再取样，看起来像没做。
- 红线：同上。Dest 基线 `studio_interchange` **321**

### 32.03 色度降噪（ADR 0529）· 字幕导出

- 克隆：`/workspace/studio-p32-chromanr`，分支 `feat/studio-p32-chromanr`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、调用方给定的 `thres` 或预设。**不得伪造噪声检测或读取降噪诊断剖面。** 非法阈值或未知预设 → 明确错误（建议 `invalidChromanrSpec` / `COLORSPACE` 风格的独立码，不要复用 `denoise*` 错误码）+ 空图。`report_only` 为空图。
- 行为：输出确定性 FFmpeg `chromanr` 滤镜图。锁定关键序与本机已通的显式默认参数（裸 `chromanr` 与此图位级相同，但规划器仍须写出全部键，以免默认值日后被改）：
  - `chromanr_medium`：`chromanr=thres=30:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan`
  - `chromanr_mild`：`thres=20`，其余相同
  - `chromanr_strong`：`thres=50`，其余相同
  - `report_only`：空图，回显阈值与尺寸
  导出可追加 `format=yuv420p`。不得发 `enable=`。不得用 `hqdn3d`、`nlmeans`、`atadenoise`、`fftdnoiz`、`dctdnoiz`、`vaguedenoiser`、`removegrain`、`median`、`cas`、`fspp`、`gradfun`、`deband`、`deblock`、`unsharp` 或 `eq` 冒充本路径，也不得修改既有 `denoise/` 规划器。更高 `thres` 是更强的色度抑制（本机已测），不要把较小 `thres` 标成 strong。
- 预设至少：`chromanr_mild`、`chromanr_medium`、`chromanr_strong`、`report_only`。
- 非目标：**不要修改** `denoise/`、`deflicker/`、`broadcast_legalize/`、`scopes/`、`look_match/`、`batch_match/`、`color_match/`（含 `ColorSpaceTransformSpec`）、`color_lut.dart`、`tonemap.dart`、`optical/`、`qualifier/`、`white_balance/`、`sharpen/`、`deband/`、`deblock/`、`colorspace_matrix/`。barrel 保留既有顺序，在末项 `colorspace_matrix` 之后仅追加 `export 'src/chromanr/chromanr.dart';`
- E2E：320×180 / 24 fps / 2.000 s / 48 帧的 `smptebars` 经 `format=yuv420p` 后只在 UV 加噪（本机 `noise=c0s=0:c1s=30:c2s=30` 及独立 seed）。施加 `chromanr_medium` 后：画幅与时长保持；**luma SHA 与加噪前/加噪后的 Y 平面相同**（本机 `500ac0ad342dd6ad60d14a4d2725d4f9405611aad32d2bb60742f22b415372d4`，Y MAD=0）；UV 相对加噪源有可测下降（本机 UV MAD≈4.49，U 标准差 50.72→49.33）。干净 `smptebars` 上施加后可与源位级相同。`report_only` 像素 SHA 与源（加噪板）相同。对照：同一加噪板上 `hqdn3d` 会改 luma SHA、UV 几乎不动，不得用来交差。用 raw YUV 测平面，不要只比解码后的 RGB。
- 红线：同上。Dest 基线 `studio_color_hdr` **382**

### 32.04 去加重（ADR 0530）· 音频

- 克隆：`/workspace/studio-p32-aemphasis`，分支 `feat/studio-p32-aemphasis`（push URL `DISABLED`）。
- 输入：采样率、声道、节目时长、调用方声明的曲线类型与模式（本阶段施加预设为 `mode=reproduction` 去加重）。**不得伪造加重检测，不得读取对白清理或响度剖面来「猜」曲线。** 未知类型 → 明确错误（建议 `invalidEmphasisType` 或 `insufficientEmphasisSpec`）+ 空图。禁止把裸 `aemphasis` 当作 `report_only` 或「无操作」（本机默认就是 CD reproduction，会改 PCM）。
- 行为：输出确定性 FFmpeg `aemphasis` 滤镜图。锁定关键序 `mode`、`type`（本机再写 `level_in=1:level_out=1` 与省略 levels 位级相同，施加图可只写 mode/type）：
  - `deemph_cd`：`[0:a]aemphasis=mode=reproduction:type=cd[aem_out]`
  - `deemph_riaa`：`type=riaa`
  - `deemph_75fm`：`type=75fm`
  - `deemph_50fm`：`type=50fm`（建议一并提供；至少前三项加 `report_only`）
  - `report_only`：空图，回显 type/mode，建议警告 `report_only_no_filter`
  输出标签不得复用 `rhp_out` / `hlp_out` / `mhn_out`。不得发 `enable=`。不得用 `highpass`、`lowpass`、`treble`、`bass`、`equalizer`、`firequalizer`、`bandreject`、`asubcut`、`loudnorm`、`dialoguenhance`、对白清理、fx_chain 或 `RumbleHighpassPlanner` / `HissLowpassPlanner` / `MainsHumNotchPlanner` API 冒充本路径。本阶段**不提供** `mode=production` 预加重作为默认施加预设（可在说明里记下它是 reproduction 的反向，以免队友用往返 SHA 当验收）。预设名不得复用 `outdoor_wind_rumble`、`rumble_cut_*`、`hiss_cut_*`、`hum_notch_*`。
- 预设至少：`deemph_cd`、`deemph_riaa`、`deemph_75fm`、`report_only`。
- 非目标：**不要修改** `adeclip/`、`declick/`、`edit_join_smooth/`、`dialogue_cleanup/`、`room_tone/`、`ducking/`、`loudness_conform/`、`dub_conform/`、`silence_detect.dart`、`stems/`、`voice_enhance/`、`multicam_sync/`、`bookend_afade/`、`av_delay/`、`rumble_highpass/`、`hiss_lowpass/`、`mains_hum_notch/`、`fx_chain/`。barrel 保留既有顺序，在末项 `mains_hum_notch` 之后仅追加 `export 'src/aemphasis/aemphasis.dart';`
- E2E：3.000 s / 48 kHz / 2 ch 正弦。施加 `deemph_cd` 后：采样率、声道、时长保持（0 sample 误差）；8 kHz 峰值明显下降（本机约 5.62 dB，−22.33→−27.94 dB），1 kHz 基本保持（本机约 0.006 dB）。`report_only` 与源 PCM 位级相同。不要用 production+reproduction 的 s16 往返 SHA 当通过条件（本机不可逆），也不要用 `highpass` 交差，更不能发出裸 `aemphasis` 却把它写成空操作。
- 红线：同上。Dest 基线 `studio_audio_dsp` **426**

### 32.05 默认工作台总装（ADR 0531）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 动效 → 32.01 逆电编（隔离于 `socialFit*` / `deinterlace*` / `editTransition*` / `deliveryBumper*` / `chromaKey*` / `bookendFade*` / `freezeHold*` / `deskewRotate*` / `expandRotate*` / `keystonePerspective*` / `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`）。建议前缀：`inverseTelecine*` / `p32-ivtc-*`
- 渲染队列 / 导出交付 → 32.02 交付边缘填补（隔离于 `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` / `deliveryOrientation*` / `deliveryFlip*` / `deliveryPhotosensitivity*` / `deliveryDelogo*` / `broadcastLegalize*` / `chapterSuggest*`；合法交付施加，不挤占预制区）。建议前缀：`deliveryFillborders*` / `p32-fillborders-*`
- 调色 → 32.03 色度降噪（隔离于 `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` / `deband*` / `deblock*` / `colorspaceMatrix*` / look-match / legalize / tonemap 前缀）。建议前缀：`chromaNr*` / `p32-chromanr-*`
- 混音 → 32.04 去加重（隔离于 `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` / `dubConform*` / `bookendAfade*` / `avDelay*` / `rumbleHighpass*` / `hissLowpass*` / `mainsHumNotch*` / **`cleanup*` / `dialogueCleanup*`**，尤其不得复用 Phase 20 的 `outdoor_wind_rumble` 键或清理页，也不得复用 `p29-rumble-*` / `p30-hiss-*` / `p31-hum-*`）。建议前缀：`aemphasis*` / `p32-emphasis-*`

状态字段必须与 Phase 9–31 已有键隔离（含上表及 `captionBurnin*` / `phase27*` / `phase28*` / `phase29*` / `phase30*` / `phase31*` / `expandRotate*` / `deliveryPhotosensitivity*` / `deblock*` / `hissLowpass*` / `deskewRotate*` / `deliveryFlip*` / `deband*` / `rumbleHighpass*` / `keystonePerspective*` / `p31-keystone-*` / `deliveryDelogo*` / `p31-delogo-*` / `colorspaceMatrix*` / `p31-colorspace-*` / `mainsHumNotch*` / `p31-hum-*` / `cleanup*` / `dialogueCleanup*` 等）。导向工作台套件在 31.05 的 **287** 基础上至少 +4（期望 **291+**），且必须在 `packages/studio_editor_ui` 目录下跑（含 `test/phase10_workflow_workbench_test.dart`）；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44（使用 `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`，不要用 `/usr/bin/python3 -m pytest`）；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 25.05–31.05）。空规格 / 非法规格须露出稳定错误码，不得假装已经施加。

## 4. 共同红线

- 公共计数保持 0/62/12/13（XD 0/8/1/1）；不得改冻结 `remainingAcceptance` 字符串、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`、或 `pubspec` 版本策略外的无关字段。
- `packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`；Web 安全 Dart 包零 `dart:io`、零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。
- 实现克隆：完整目录克隆（非 worktree），无 upstream，`remote.origin.pushurl=DISABLED`，fetch 源为 dest。Author/Committer 仅通过环境变量 `Grok Bot <grok-bot@example.invalid>`，**不得运行 `git config`**。单提交，不推送、不开 PR、不占用 ADR 编号。
- barrel 只追加、不重排既有 export。E2E 脚本模式 `100755`，工作目录可用环境变量，临时文件须 `trap` 清理。
- 规划器本身不得拉起 FFmpeg；E2E 脚本才调用 `/usr/bin/ffmpeg` 7.1.5。
- 验收仅 Linux/Web；跳过真机、付费 API、商店发行验收。
- 不得提交 `build/`、视频素材、模型权重；T-4 不做 `add_links`。
- 父助手在隔离重放时才写入保留的 ADR 0527–0531；本规划文档不得预先创建这些 ADR 文件。

## 5. 残余范围风险与非本阶段目标

**残余候选（明确不进 Phase 32，供后续阶段评估）：**

- 独立 FFmpeg `vignette` 交付暗角——optical 已有 CPU `LensVignetteChromaticSpec`；弱替代风险仍在
- 独立 FFmpeg `lenscorrection` 径向畸变——optical 已有 CPU `distortionK1`；与暗角同一类风险
- `eq` / `curves` / `hue` / `colorbalance` 作为独立初级调色施加（易与 Look / 白平衡混淆）
- 自动 EXIF/重力取向或自拍镜像检测（仍属发明检测）
- 负延迟（音频超前）——本机 `adelay` 仍拒绝负数，不在本阶段编造 `atrim`+pad
- 交付帧率 conform / `minterpolate` 补帧（`retime` identity 已覆盖 `fps`；且 IVTC 图后加 `fps=24` 会掉帧）
- 时间混合运动模糊 `tmix`（`MotionBlurShutterSpec` 已在 camera 包中）
- `silenceremove` 交付消音（会改时长，并与跳切 / 填充词 / `silence_detect` 重叠）
- 可靠的 TV↔PC range 拉伸（Phase 31 在 lavfi 板上未证明 16–235→0–255，本次未重开）
- 交付交织包装 `interlace` / `tinterlace`（易与已有解交织对打）
- `atadenoise` / `fftdnoiz` / `cas` / 单独 `deesser` / `fspp`（仍是另一条通用降噪/去齿音，不是 `chromanr`）
- `zoompan` Ken Burns——本机裸滤镜默认 `s=hd720`、`fps=25`、`d=90`，会把 640×360 / 24 fps / 24 帧扩成 1280×720 / 25 fps / 2160 帧；若后续做，必须显式锁定输出尺寸、帧率与时长表达式
- `dialoguenhance`——本机会把立体声或单声道变成 3.0 声道布局，不能当交付立体声增强
- 裸 `apad` 会无限垫静音；带显式 `pad_dur` / `whole_dur` 的交付音频补齐仍可能有价值，但不是本套件主线
- `dcshift` 默认 `shift=0` 为 identity，单独不够一个增量
- `detelecine` 作为「更简单的 IVTC」——本机非位级，且默认图与显式键、`start_frame=0` 互不一致
- `median` / `tmedian` / `removegrain` 作为脉冲噪声修复（与 `chromanr` 及已有 denoise 仍可能重叠）
- `crossfeed` / `bs2b` 耳机交叉馈送、`speechnorm`、`crystalizer`、`asubcut`（分别易与交付监听、响度、清晰度增强、隆隆高通混淆）

**不在 Phase 32 重做已有能力：** 社媒画幅适配（含加框 `pad` 与 `boxblur` 背景）、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪（`hqdn3d`/`nlmeans`）、`adeclip`、自动 reframe、安全区、交付矩阵/预检、Master QC、Brand Kit 审计、播出合法化、Look 迁移、LUT、色调映射、胶片光学外观、白平衡、锐化、稳定器、编辑向 `xfade` 转场、片头/姓名条/片尾卡、花字烧录、色键（含 despill）、矢量蒙版、人像 matting、切点交叉淡化、对白清理（含 `outdoor_wind_rumble` 复合图）、房间声、侧链闪避、响度合规、配音对齐、跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/变速 `tpad` 补帧、节目级书签 `fade`/`afade`、持久水印、冻结帧 hold、90° 交付取向、交付镜像、通用 `adelay`、保持宽高的小角度水平微调、去带、单独隆隆 `highpass`、包围盒扩张旋转、观感闪光抑制、去块、单独嘶声 `lowpass`、梯形透视校正、交付去标、SDR 色域矩阵、市电哼声陷波。也不把 optical 暗角 / `vignette` / `lenscorrection`、对白清理复用、`social_fit` 改名加框、`retime` identity 改名 conform、`colormatrix` 冒充 `colorspace`、`bwdif`/`yadif`/`detelecine` 冒充 IVTC、`hqdn3d` 冒充 `chromanr`、`crop`/`delogo` 冒充 `fillborders`、或把 `highpass`/`hum_notch` 改成去加重算进本阶段。

**派发前风险提示（供父助手）：**

- `fieldmatch` 默认 `order=auto`。必须按调用方声明写出 `order=tff` 或 `order=bff`；本机在 TFF 板上省略/`auto` 碰巧能过，但 BFF 板用 `order=tff` 不能位级恢复。不要用 `detelecine` 交差（非位级，且裸滤镜 ≠ 显式 `pattern=23` ≠ 再写 `start_frame=0`）。不要在 `decimate` 后再接 `fps=24`（本机 48 帧会掉成 47）。不要对未声明的逐行源发这张图（本机 48→39 帧）。`report_only` / 空声明必须空图。
- 裸 `fillborders` 与全 0 图是位级 identity，不能当「已填边」。越界边宽会初始化失败。E2E 填宽必须覆盖脏边，否则 smear/mirror 只是从脏边再取样。不要用 `crop` 或 `delogo` 交差。与 `deliveryDelogo*` / `letterboxCrop*` / `privacyBlur*` 键彻底隔离。
- `chromanr` 在干净板上也是 identity，验收必须用 UV 加噪板并分别核 luma / chroma，不能只看整帧 SHA。本机 `hqdn3d` 在该板上行为相反（动 luma、几乎不动这次的色度噪声）。锁定全部键，不要发裸 `chromanr` 却声称写了 mild/strong。不要改 `denoise/`，不要跟 `denoise*` 共用状态键。
- 裸 `aemphasis` 默认就是 CD 去加重，会改 PCM；`report_only` 必须空图。不要用 s16 往返 SHA，不要用 `highpass` 交差。工作台必须与 `rumbleHighpass*`、`hissLowpass*`、`mainsHumNotch*`、Phase 20 `cleanup*` / `dialogueCleanup*` 彻底隔离。不要选用 `dialoguenhance` 当「对白更清晰」（会变成 3.0）。
