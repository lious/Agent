# Phase 35 · 保边柔化、交付黑帧垫长、选色保留与节目静音垫长套件规划 v1

日期：2026-12-07（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `72f2526ffdb17e1a127889220f8064dd4f1880ba`（Phase 34 / ADR 0541）  
English theme: *Edge-preserving soft blur, delivery black duration pad, selective color hold, and program audio silence pad suite*

## 1. 为什么是现在

Phase 15–34 已补齐跳切、填充词、房间声、配音对齐、花字、色键（含键内 despill）、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配（含 letterbox / pillarbox `pad` 与 `boxblur` 背景）、隐私模糊/马赛克、去闪、去咔嗒、解交织（`bwdif` / `yadif`）、已知黑边裁切、视频降噪（`hqdn3d` / `nlmeans`）、`adeclip`、节目级书签淡化（`fade` / `afade`）、持久交付水印、开尔文白平衡、冻结帧 hold（`tpad` **clone**）、交付取向校正（90° 级 `transpose`）、画面锐化（`unsharp`）、通用音画延迟（`adelay`）、保持宽高的小角度水平微调、交付镜像、画面去带、单独隆隆高通、包围盒扩张旋转、交付观感闪光抑制、画面去块、单独嘶声低通、梯形透视校正（`perspective`）、交付去标（`delogo`）、声明式 SDR 色域矩阵转换（`colorspace`）、市电哼声窄带陷波（`bandreject`）、2:3 逆电编（`fieldmatch` + `decimate`）、保尺寸边缘填补（`fillborders`）、只动色度的降噪（`chromanr`）、按声明曲线的去加重（`aemphasis`）、保尺寸错切（`shear`）、交付偶数拉伸缩放（`scale` + 显式 `flags` + `setsar=1`）、色度位移（`chromashift`）、立体声加宽（`extrastereo`）、保尺寸方向模糊（`dblur`）、交付偶数裁切（`crop`）、曝光补偿（`exposure`）与动态响度归一（`dynaudnorm`）。Phase 34 继续把独立 FFmpeg `vignette` / `lenscorrection`、初级 `eq`/`curves`/`hue`/`colorbalance`/`vibrance` 等一级调色、自动 EXIF/重力/自拍检测、负延迟、交付帧率/`minterpolate` conform、`tmix`、`silenceremove`、TV↔PC range、交付交织、`atadenoise`/`fftdnoiz`/`cas`/`deesser`/`fspp`、未锁定的 `zoompan`、`dialoguenhance`、裸 `apad`、单独 `dcshift`、用 `detelecine` 冒充 IVTC、`median`/`removegrain`、`crossfeed`/`bs2b`/`speechnorm`/`crystalizer`/`asubcut`/`stereowiden`、FFmpeg `noise`、`asoftclip`、视频 `limiter`、交付 `tpad`、`compensationdelay`/`haas`/`virtualbass`/`aexciter`、`rgbashift`、`mpdecimate`、`gblur` / `avgblur` / `boxblur` 列为残余；并把显式 `apad=pad_dur` / `whole_dur` 写成「仍可能有价值，但不是本套件主线」。工作台上也还没有「按调用方声明的半径与强度做保边柔化、按调用方给定的时长用黑帧垫交付片长、按调用方给定的键色做选色保留灰化、按调用方给定的静音时长垫节目音频」的可 E2E 验收施加路径。海外创作者在「方向模糊、交付裁切、曝光补偿、动态响度已齐」之后，对保轮廓的软化磨皮/柔焦、把成片垫到声明的节目时长（黑场而不是冻结尾帧）、产品/品牌色保留而其余变灰、以及让音轨静音垫到与成片对齐，仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 7.1.5 验收的能力：

1. 按调用方声明的 `luma_radius` / `luma_strength`（及可选 chroma）做保边柔化（`smartblur`），而不是已有的方向性 `dblur`、隐私 / 社媒 `boxblur`、各向同性 `gblur`/`avgblur`、或降噪 `hqdn3d`/`nlmeans`。本机已复测：`smartblur` **不改画幅、不改 48 帧**；裸 / 默认图会改像素；`ls=0` 是 identity。
2. 按调用方声明的 `stop_duration` 用 **`tpad` `stop_mode=add` + `color=black`** 做交付黑帧垫长，而不是 Phase 28 冻结 hold 的 **`tpad` `clone`**（`FreezeHoldPadMode` 明确只接受 `clone`，注释写明 `add` 永不当冻结替代）。本机 2.000 s → `stop_duration=1` 得 3.000 s / 72 帧，头 48 帧与源位级相同，尾段 Y≡16（limited-range 黑）。裸 `tpad` 与 `stop_duration=0` 是 identity。
3. 按调用方声明的键色 / `similarity` / `blend` 做选色保留（`colorhold`），把非键色范围灰化，而不是已推迟的 `selectivecolor`（CMYK 分区调节）、也不是一级 `eq`/`hue`/`vibrance`/`colorbalance`。本机必须写出 `format=gbrp,…,format=yuv420p` 夹心；同参直接作用在 yuv420p 上会得到**不同** raw SHA。
4. 按调用方声明的 `pad_dur` 或 `whole_dur` 做节目静音垫长（`apad`），而不是 ducking 内部写死的 `apad=pad_dur=1.0` 辅助、也不是 `loudnorm`/`dynaudnorm`/`alimiter`。本机再次确认：裸 `apad` 会一直垫（`-t 5` 才停在 5.000 s）；显式 `pad_dur=1` 与 `whole_dur=4` 在 3 s 板上均得到 4.000 s / 192000 samples、尾段 48000 样点全零、同一 WAV SHA；`pad_dur=0` 是 identity。

## 2. 明确不做（避免与已落地能力重叠）

以下能力已在 dest 上存在或已在 Phase 15–34 明确覆盖 / 拒绝，**不得**再作为 Phase 35 增量重做或用弱替代冒充。本轮已独立复评；除下面单独写明的 `smartblur`、交付 `tpad` `add`、`colorhold` 与显式 `apad` 外，没有新的现场证据支持重开，故一律维持：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| `dblur`、`gblur` / `avgblur` / `boxblur`、隐私模糊、社媒 `boxblur` 垫边、`hqdn3d` / `nlmeans`、`tmix`、`sab`、`bilateral`、`vaguedenoiser` | 方向模糊 / 各向同性模糊 / 降噪已有路径。本阶段只做保边 `smartblur`。不得用 `gblur`/`dblur`/`boxblur` 交差（本机 `gblur=sigma=5` SHA `ebd4d9c4…`、`dblur=angle=0:radius=5:planes=15` SHA `ebc999fa…` 均 ≠ 任何锁定 `smartblur` 图） |
| 冻结 hold（`tpad` **clone**）、交付 `loop`、书签 `fade` | 冻结 hold 只发 `clone`。本阶段交付黑帧垫长只发 `add` + 声明 `color`，不得用 clone 交差，也不得改 `freeze_hold` |
| 已知黑边 `letterbox_crop`、社媒 `social_fit`、交付拉伸 `delivery_scale`、交付裁切 `delivery_crop`、`fillborders`、`delogo` | 不是节目时长垫黑 |
| 独立 FFmpeg `vignette` / `lenscorrection`；光学 CPU 暗角 / `FilmGrainSpec`；FFmpeg `noise` | 维持推迟 |
| 初级 `eq` / `curves` / `hue` / `colorbalance` / `vibrance` / `colorcorrect` / `colorcontrast` / `colorlevels` / `colortemperature` / `selectivecolor` / `grayworld` / `monochrome` / `normalize` / `colorchannelmixer` | 仍拒绝整族初级调色与白平衡 / 发明检测。本阶段只开单独的 `colorhold` 选色保留，不得用 `selectivecolor` 或 `eq` 交差；`colortemperature` 已由白平衡占用 |
| `exposure`、`chromashift`、`chromanr`、去带去块、锐化、Look / legalize / tonemap | 不是选色保留 |
| `rgbashift` | 维持拒绝 |
| 自动 EXIF / 重力 / 自拍检测、负延迟、交付帧率 / `minterpolate` / `fps` conform、`silenceremove`、未证实的 TV↔PC range、交付交织包装 | 维持 Phase 34 结论，无新证据 |
| `zoompan`、`dialoguenhance`、裸 `apad`（无 `pad_dur`/`whole_dur`）、单独 `dcshift`、`median` / `removegrain`、`atadenoise` / `fftdnoiz` / `cas` / `deesser` / `fspp` | 维持拒绝裸 `apad`。本阶段只开**显式** `pad_dur` / `whole_dur` |
| `crossfeed` / `bs2b` / `speechnorm` / `crystalizer` / `asubcut` / `asubboost` / `stereowiden` / `extrastereo` / `aexciter` / `compensationdelay` / `haas` / `virtualbass` | 加宽 / 激励 / 哈斯等维持推迟；本阶段是静音垫长 |
| `asoftclip`、视频 `limiter`、`mpdecimate` | 维持拒绝 |
| `loudnorm` / `loudness_conform` / `dynaudnorm` / `alimiter` / `acompressor`、ducking 内部 `apad=pad_dur=1.0` | 响度与侧链辅助已有。不得把 ducking 的固定 1 s 垫当成本阶段工作台工具；也不得用 `loudnorm`（本机会升到 192 kHz）交差 |

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0542–0546**（0537–0541 仍为 Phase 34），实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**，不写 ADR 文件、不实现任何增量、不派发队友、不创建 `/workspace/studio-p35-*` 克隆。

实现克隆的**唯一父提交**是 dest 上的本规划提交（写入本文件时 SHA 尚未产生，派发时以 dest 该提交为准），不要快进到后续增量，也不要以 Phase 34 的 `72f2526f` 为父提交去实现（`72f2526f` 是本规划的父提交）。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 35.01 | 保边柔化规划器 | `packages/studio_motion_fx/lib/src/smartblur/` | 0542 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p35-smartblur` · `feat/studio-p35-smartblur` |
| 35.02 | 交付黑帧垫长规划器 | `packages/studio_interchange/lib/src/delivery_black_pad/` | 0543 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p35-delivery-black-pad` · `feat/studio-p35-delivery-black-pad` |
| 35.03 | 选色保留规划器 | `packages/studio_color_hdr/lib/src/colorhold/` | 0544 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p35-colorhold` · `feat/studio-p35-colorhold` |
| 35.04 | 节目静音垫长规划器 | `packages/studio_audio_dsp/lib/src/apad/` | 0545 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p35-apad` · `feat/studio-p35-apad` |
| 35.05 | Phase 35 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0546 | 导向套件 299→303+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机在 `72f2526f` 上复跑，**不要抄 Phase 34 规划稿里对 `1a425ad7` 的旧数**；`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-07 Asia/Shanghai。四包 `dart test` 均为全绿。导向套件必须在 `packages/studio_editor_ui` 下跑，且包含 `test/phase10_workflow_workbench_test.dart`，不是 `phase10_workflow_test.dart`）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **596** |
| `studio_interchange` | **403** |
| `studio_color_hdr` | **461** |
| `studio_audio_dsp` | **481** |
| 导向工作台套件（`packages/studio_editor_ui`，ADR 0541） | **299** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。导向工作台套件在 34.05 的 **299** 基础上至少 +4（期望 **303+**）。

barrel 只在各包当前末项之后恰好 +1（不得重排、不得用克隆 barrel 整文件覆盖 dest）：

- `studio_motion_fx`：在 `dblur` 之后追加 `export 'src/smartblur/smartblur.dart';`
- `studio_interchange`：在 `delivery_crop` 之后追加 `export 'src/delivery_black_pad/delivery_black_pad.dart';`
- `studio_color_hdr`：在 `exposure` 之后追加 `export 'src/colorhold/colorhold.dart';`
- `studio_audio_dsp`：在 `dynaudnorm` 之后追加 `export 'src/apad/apad.dart';`

现场视频板与 Phase 33/34 相同：`testsrc2` 320×180 / 24 fps / 48 帧，raw yuv420p SHA `0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f`（4147200 bytes）。现场立体声板与 Phase 33/34 相同：48 kHz / 2 ch / 144000 samples / 3.000000 s，WAV SHA `e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`，峰值 −30.060426 dB，RMS ≈ −33.0737 dB。E2E 应用与既有交付脚本相同的 2.000 s / 3.000 s 探针法（不要用 nut/ffv1 容器上的 1.958333 s 当时长准绳）。

### 35.01 保边柔化（ADR 0542）· 美术设计

- 克隆：`/workspace/studio-p35-smartblur`，分支 `feat/studio-p35-smartblur`（无 upstream；push URL `DISABLED`）。
- 输入：宽、高、帧率、时长、调用方声明的 `luma_radius`/`lr`（`[0.1, 5]`）与 `luma_strength`/`ls`（`[-1, 1]`），以及可选 chroma / threshold。缺强度声明或 `ls=0` → `insufficientSmartblurSpec` + 空图（本机 `lr=0.1:ls=0` 与源位级相同，不能当已柔化）。半径或强度越界、非有限 → `invalidSmartblurSpec` + 空图，不夹紧。
- 行为：输出确定性 `smartblur` 图，键序按本二进制短名：`lr`、`ls`、`lt`、`cr`、`cs`、`ct`，施加预设全部写出；按 `studio_motion_fx` 兄弟模块在末尾追加 `format=yuv420p`。输出 pad 为 `vout`。不得发 `enable=`，不得发裸 `smartblur`。
- 锁定图（本机 7.1.5；画幅保持 320×180、48 帧）：
  - `smartblur_mild`（工作台默认）：`[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]`，raw SHA `a2ff394254bb56c4c9fa45f05848c194aae55bf8850e1a71cfcfa6a44ee41b42`（Y0 MAD ≈ 4.04）
  - `smartblur_strong`：`[0:v]smartblur=lr=2.5:ls=1:lt=0:cr=1:cs=0.8:ct=0,format=yuv420p[vout]`，raw SHA `b23613ecfcc4c46532cb8519d95b68163351597555e7558cf9056fe2764a3395`
  - `report_only`：空图，回显已声明的 lr/ls/lt/cr/cs/ct 与源画幅，不改帧
- **禁止裸 `smartblur`。** 本机裸滤镜与写出全部默认键 `lr=1:ls=1:lt=0:cr=-0.9:cs=-2:ct=-31` 同位级（SHA `14604adc360d21fd3b54945fab175f9db8afbcdcaaefcd85e7fcfcb378daf64a`，Y0 MAD ≈ 2.07），默认就会改像素，**绝不能当 `report_only`。** `ls=0` 是 identity。`format=yuv420p` 在本机 yuv420p 板上不改 raw SHA，但仍须写出。
- 工作台默认建议：`smartblur_mild`。
- E2E：`tools/local_render_ai/smartblur_e2e.sh`（模式 100755，`/tmp` + `trap`，建议环境变量 `STUDIO_P35_SMARTBLUR_E2E_DIR`）。`report_only` / 空规格 / `ls=0` 按 copy_source。对照：`gblur=sigma=5` SHA `ebd4d9c4…`、`dblur=angle=0:radius=5:planes=15` SHA `ebc999fa…`、`avgblur=sizeX=3` SHA `9b0d3fe5…`，均不得交差。
- 状态键建议：`smartBlur*` / `p35-smartblur-*`，与 `directionalBlur*` / `p34-dblur-*` / `frameShear*` / `p33-shear-*` / `inverseTelecine*` / `p32-ivtc-*` / `socialFit*` / `deskewRotate*` / `expandRotate*` / `keystonePerspective*` / `freezeHold*` / `deinterlace*` 彻底隔离。规划器本身不拉起 FFmpeg。

### 35.02 交付黑帧垫长（ADR 0543）· 跨端

- 克隆：`/workspace/studio-p35-delivery-black-pad`，分支 `feat/studio-p35-delivery-black-pad`（无 upstream；push URL `DISABLED`）。
- 输入：宽、高、帧率、源时长、调用方声明的尾部垫长 `stop_duration`（秒，>0）与垫色（默认 `black`）。缺垫长或 `stop_duration=0` → `insufficientBlackPadSpec` + 空图（本机裸 `tpad` 与 `stop_duration=0` 保持 48 帧 / 源 SHA，不能当已垫长）。负时长、非有限、或试图发 `stop_mode=clone` → `invalidBlackPadSpec` + 空图，不夹紧。本规划器**只**发 `stop_mode=add`。
- 行为：输出确定性 `tpad` 图，键序：`stop_mode`、`stop_duration`、`color`，全部写出；末尾追加 `format=yuv420p`。输出 pad 为 `vout`。不得发 `enable=`，不得发裸 `tpad`，不得发 `start_mode`/`start_duration`（除非未来 ADR 明确开片头垫；本阶段只做尾部），不得发 `clone`。
- 锁定图（本机 7.1.5；源 320×180 / 24 fps / 2.000 s / 48 帧）：
  - `pad_black_1s`（工作台默认）：`[0:v]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]` → **72 帧 / 3.000 s**，raw SHA `b5d59daf968efdaf03ee2842be9e3e942372ece15d7b3366fc988e63e07d1649`；头 48 帧与源位级相同；尾 24 帧 Y≡16、U/V 为 limited-range 黑
  - `pad_black_2s`：`[0:v]tpad=stop_mode=add:stop_duration=2:color=black,format=yuv420p[vout]` → **96 帧 / 4.000 s**，raw SHA `ed160e37e14527e4f3f634ab0d47690d06774e05df3b67e93b5208a9df9e2829`
  - `report_only`：空图，回显已声明的 stop_duration/color 与源时长，不改帧
- **禁止裸 `tpad`。** 裸滤镜与 `stop_duration=0` 是 identity。对照 `tpad=stop_mode=clone:stop_duration=1` 尾帧 Y 均值 ≈ 121.94（克隆末帧），与 `add` 的 Y≡16 **不同**；E2E 必须断言尾段为黑而非克隆。不要用 `freeze_hold`、`loop`、或 `fade` 交差。
- 工作台默认建议：`pad_black_1s`。
- E2E：`tools/local_render_ai/delivery_black_pad_e2e.sh`（模式 100755，建议 `STUDIO_P35_DELIVERY_BLACK_PAD_E2E_DIR`）。必须报帧数 / 时长 / 头 SHA / 尾段 Y 统计；`report_only` / 空规格按 copy_source。
- 状态键建议：`deliveryBlackPad*` / `p35-tpad-*`，与 `freezeHold*` / `deliveryCrop*` / `p34-crop-*` / `deliveryScale*` / `p33-scale-*` / `deliveryFillborders*` / `p32-fillborders-*` / `letterboxCrop*` / `socialFit*` / `deliveryWatermark*` / `deliveryOrientation*` / `deliveryFlip*` / `deliveryPhotosensitivity*` / `deliveryDelogo*` 彻底隔离。这是合法交付施加路径，不挤占预制区。规划器本身不拉起 FFmpeg。

### 35.03 选色保留（ADR 0544）· 字幕导出

- 克隆：`/workspace/studio-p35-colorhold`，分支 `feat/studio-p35-colorhold`（无 upstream；push URL `DISABLED`）。
- 输入：宽、高、帧率、时长、调用方声明的键色 `color`、`similarity`（`(0, 1]`）、`blend`（`[0, 1]`）。缺键色+预设 → `insufficientColorholdSpec` + 空图。越界 / 非有限 → `invalidColorholdSpec` + 空图，不夹紧。注意：本机 `color=black:similarity=1:blend=1` **仍不是** identity（Y0 MAD ≈ 0.42），不能当 `report_only` 或「已施加且画面不变」。
- 行为：输出确定性夹心图 `format=gbrp,colorhold=color=…:similarity=…:blend=…,format=yuv420p`。键序：`color`、`similarity`、`blend`，全部写出。输出 pad 为 `vout`。不得发 `enable=`，不得发裸 `colorhold`，不得省略 `format=gbrp` 入口（本机同参直接作用在 yuv420p 上 SHA `036b9737…` ≠ 夹心 SHA `747ab8af…`）。
- 锁定图（本机 7.1.5；画幅保持 320×180、48 帧；源 SHA `03805383…`）：
  - `colorhold_red`（工作台默认）：`[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]`，raw SHA `747ab8af9849da3fda4972d1692e3b4d0f84b4528aad0273a2d668e89ac70fc1`（与 `color=0xFF0000` 同位级）
  - `colorhold_blue`：`[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]`，raw SHA `8ac844d6e3555545f92c4b5927cc1f9b6fc51f6d761be3d461388252c62ac5c3`
  - `report_only`：空图，回显已声明的 color/similarity/blend 与源画幅，不改帧
- **禁止裸 `colorhold`。** 本机裸默认（`color=black:similarity=0.01:blend=0`）会改像素（SHA `11330779…`，Y0 MAD ≈ 34.82），绝不能当 `report_only`。不要用 `selectivecolor`、`eq`、`hue`、`vibrance`、`colorbalance`、`chromashift` 交差。
- 工作台默认建议：`colorhold_red`。
- E2E：`tools/local_render_ai/colorhold_e2e.sh`（模式 100755，建议 `STUDIO_P35_COLORHOLD_E2E_DIR`）。必须证明夹心图 ≠ yuv 直通图；`report_only` / 空规格按 copy_source。
- 状态键建议：`colorHold*` / `p35-colorhold-*`，与 `exposureComp*` / `p34-exposure-*` / `chromaShift*` / `p33-chromashift-*` / `chromaNr*` / `p32-chromanr-*` / `denoise*` / `whiteBalance*` / `sharpen*` / `deband*` / `deblock*` / `colorspaceMatrix*` / look-match / legalize / tonemap 前缀彻底隔离。规划器本身不拉起 FFmpeg。

### 35.04 节目静音垫长（ADR 0545）· 音频

- 克隆：`/workspace/studio-p35-apad`，分支 `feat/studio-p35-apad`（无 upstream；push URL `DISABLED`）。
- 输入：采样率、声道数、节目时长、调用方声明的 `pad_dur`（追加静音秒数，>0）或 `whole_dur`（目标总时长，>源时长）。缺垫长声明 → `insufficientApadSpec` + 空图。`pad_dur=0` 是 identity（本机与源 WAV 位级相同），同样走 `insufficientApadSpec`，不能当已垫长。负值 / 非有限 / `whole_dur` ≤ 源时长 → `invalidApadSpec` + 空图，不夹紧。非法声道路由按既有音频兄弟模块处理。
- 行为：输出确定性 `apad` 图。施加预设写出 `pad_dur=` **或** `whole_dur=`（二者择一，不混写）。输出 pad 为 `ap_out`。不得发 `enable=`，不得发裸 `apad`（本机会一直垫，直到外层 `-t`），不得改采样率或声道数，不得发 `loudnorm` / `dynaudnorm` / `alimiter`。
- 锁定图（本机 7.1.5；源 3.000 s / 48 kHz / 2 ch / 144000 samples，WAV SHA `e463e111…`）：
  - `apad_1s`（工作台默认）：`[0:a]apad=pad_dur=1[ap_out]` → **4.000000 s / 192000 samples**，WAV SHA `90e5e68e92e18cb1a144386ca727d91fee0e73ef73c942acdfce7df37fa1e1dd`；头 144000 样点与源位级相同；尾 48000 样点全零。`apad=pad_len=48000` 在本板上同位级，但规划器优先发时间基 `pad_dur`
  - `apad_whole_4s`：`[0:a]apad=whole_dur=4[ap_out]` → 同上 SHA / 时长 / 尾零（在 3 s 源上与 `pad_dur=1` 等价）
  - `report_only`：空图，回显已声明的 pad_dur/whole_dur 与源时长，不改 PCM
- **禁止裸 `apad`。** 本机裸滤镜无 `pad_dur`/`whole_dur` 时会一直垫；E2E 若误发裸图，即使用 `-t 5` 截到 5.000 s（SHA `f83f2147…`），也不得当合法施加。不要用 `loudnorm`（升到 192 kHz）、`dynaudnorm`、`alimiter`、`atrim`、或 ducking 内部固定 `pad_dur=1.0` 交差。
- 工作台默认建议：`apad_1s`。
- E2E：`tools/local_render_ai/apad_e2e.sh`（模式 100755，建议 `STUDIO_P35_APAD_E2E_DIR`）。必须报时长 / 样点数 / 头 SHA / 尾零计数；`report_only` / 空规格 / `pad_dur=0` 按 copy_source。
- 状态键建议：`audioPad*` / `p35-apad-*`，与 `dynaudNorm*` / `p34-dynaudnorm-*` / `extraStereo*` / `p33-extrastereo-*` / `aemphasis*` / `p32-emphasis-*` / `mainsHumNotch*` / `hissLowpass*` / `rumbleHighpass*` / `cleanup*` / `dialogueCleanup*` / `loudness*` / `loudnessConform*` / `p20-cleanup-*` / `p29-rumble-*` / `p30-hiss-*` / `p31-hum-*` 彻底隔离。规划器本身不拉起 FFmpeg。

### 35.05 默认工作台总装（ADR 0546）

父助手在 35.01–35.04 全部落地后，于 dest 按 Phase 34.05 / ADR 0541 模式总装（无队友克隆）。不新增页签；不改 `desktop_workbench_shell.dart`；不改预制 overflow。

- 动效 → 35.01 保边柔化，放在 Phase 34 方向模糊之后（隔离于 `smartBlur*` 以外的 `directionalBlur*` / `p34-dblur-*` / `frameShear*` / `p33-shear-*` / `inverseTelecine*` / `p32-ivtc-*` / `socialFit*` / `deinterlace*` / `editTransition*` / `deliveryBumper*` / `chromaKey*` / `bookendFade*` / `freezeHold*` / `deskewRotate*` / `expandRotate*` / `keystonePerspective*` / `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`）。建议前缀：`smartBlur*` / `p35-smartblur-*`。默认预设 `smartblur_mild`
- 渲染队列 / 导出交付 → 35.02 交付黑帧垫长，放在 Phase 34 交付裁切之后（隔离于 `deliveryBlackPad*` 以外的 `deliveryCrop*` / `p34-crop-*` / `deliveryScale*` / `p33-scale-*` / `deliveryFillborders*` / `p32-fillborders-*` / `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` / `deliveryOrientation*` / `deliveryFlip*` / `deliveryPhotosensitivity*` / `deliveryDelogo*` / `broadcastLegalize*` / `chapterSuggest*` / `socialFit*` / `freezeHold*`；合法交付施加，不挤占预制区）。建议前缀：`deliveryBlackPad*` / `p35-tpad-*`。默认预设 `pad_black_1s`
- 调色 → 35.03 选色保留，放在 Phase 34 曝光补偿之后（隔离于 `colorHold*` 以外的 `exposureComp*` / `p34-exposure-*` / `chromaShift*` / `p33-chromashift-*` / `chromaNr*` / `p32-chromanr-*` / `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` / `deband*` / `deblock*` / `colorspaceMatrix*` / look-match / legalize / tonemap 前缀）。建议前缀：`colorHold*` / `p35-colorhold-*`。默认预设 `colorhold_red`
- 混音 → 35.04 节目静音垫长，放在 Phase 34 动态响度归一之后（隔离于 `audioPad*` 以外的 `dynaudNorm*` / `p34-dynaudnorm-*` / `extraStereo*` / `p33-extrastereo-*` / `aemphasis*` / `p32-emphasis-*` / `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` / `dubConform*` / `bookendAfade*` / `avDelay*` / `rumbleHighpass*` / `hissLowpass*` / `mainsHumNotch*` / `loudness*` / `loudnessConform*` / **`cleanup*` / `dialogueCleanup*`**，尤其不得复用 Phase 20 清理页或 `p29-rumble-*` / `p30-hiss-*` / `p31-hum-*` / `p32-emphasis-*` / `p33-extrastereo-*` / `p34-dynaudnorm-*`）。建议前缀：`audioPad*` / `p35-apad-*`。默认预设 `apad_1s`

状态字段必须与 Phase 9–34 已有键隔离（含上表及 `captionBurnin*` / `phase27*`–`phase34*` / `expandRotate*` / `deliveryPhotosensitivity*` / `deblock*` / `hissLowpass*` / `deskewRotate*` / `deliveryFlip*` / `deband*` / `rumbleHighpass*` / `keystonePerspective*` / `p31-keystone-*` / `deliveryDelogo*` / `p31-delogo-*` / `colorspaceMatrix*` / `p31-colorspace-*` / `mainsHumNotch*` / `p31-hum-*` / `inverseTelecine*` / `p32-ivtc-*` / `deliveryFillborders*` / `p32-fillborders-*` / `chromaNr*` / `p32-chromanr-*` / `aemphasis*` / `p32-emphasis-*` / `frameShear*` / `p33-shear-*` / `deliveryScale*` / `p33-scale-*` / `chromaShift*` / `p33-chromashift-*` / `extraStereo*` / `p33-extrastereo-*` / `directionalBlur*` / `p34-dblur-*` / `deliveryCrop*` / `p34-crop-*` / `exposureComp*` / `p34-exposure-*` / `dynaudNorm*` / `p34-dynaudnorm-*` / `cleanup*` / `dialogueCleanup*` 等）。导向工作台套件在 34.05 的 **299** 基础上至少 +4（期望 **303+**），且必须在 `packages/studio_editor_ui` 目录下跑（含 `test/phase10_workflow_workbench_test.dart`）；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44（使用 `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`，不要用 `/usr/bin/python3 -m pytest`）；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 25.05–34.05）。空规格 / 非法规格须露出稳定错误码，不得假装已经施加。混音页仍应继续显示既有的 `p20-cleanup-title`、`p29-rumble-title`、`p30-hiss-title`、`p31-hum-title`、Phase 32 去加重标题、Phase 33 立体声加宽标题以及 Phase 34 动态响度归一标题，不得覆盖。

## 4. 红线与验收总则

- 不修改 frozen `remainingAcceptance`、frozen tests、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`、公开 87-task 计数 `0/62/12/13`（XD `0/8/1/1`）、`pubspec.yaml` 版本策略。
- Web-safe Dart：`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 零新增 `dart:io`；规划器包零 `dart:io`；零 JS 不安全 int64 字面量（`0x7fffffffffffffff`、`1 << 63`）；需要上限时用 `(1 << 53) - 1`。
- 规划器不拉起 FFmpeg；E2E 脚本模式 `100755`；唯一工作目录环境变量避免 `/tmp` 碰撞；`trap` 清理。
- 不把真机、付费 API、商店上架验收标成已通过。
- 本阶段不覆盖：独立 FFmpeg `vignette` / `lenscorrection`、FFmpeg `noise` 交付颗粒、初级 `eq`/`curves`/`hue`/`colorbalance` 及其它一级调色滤镜（含 `vibrance` / `colorcorrect` / `colorcontrast` / `colorlevels` / `colortemperature` / `selectivecolor` / `grayworld` / `monochrome` / `normalize` / `colorchannelmixer`，本阶段只开单独的 `colorhold`）、自动 EXIF/重力/自拍检测、负延迟、交付帧率/`minterpolate` conform、`tmix`、`silenceremove`、TV↔PC range、交付交织、`atadenoise`/`fftdnoiz`/`cas`/`deesser`/`fspp`、未锁定的 `zoompan`、`dialoguenhance`、裸 `apad`、单独 `dcshift`、用 `detelecine` 冒充 IVTC、`median`/`removegrain`、`crossfeed`/`bs2b`/`speechnorm`/`crystalizer`/`asubcut`/`asubboost`/`stereowiden`/`aexciter`、`asoftclip`、视频 `limiter`、`compensationdelay`/`haas`/`virtualbass`、`rgbashift`、`mpdecimate`、`gblur` / `avgblur` / `boxblur` / `sab` / `bilateral`。也不要把 `gblur`/`dblur`/`boxblur` 当成 `smartblur`、把 `tpad` `clone` / `freeze_hold` 当成交付黑帧 `add`、把 `selectivecolor`/`eq`/`vibrance` 当成 `colorhold`、把裸 `apad` 或 `loudnorm`/`dynaudnorm` 当成显式 `pad_dur`、或省略 `format=gbrp` 夹心。

**派发前风险提示（供父助手）：**

- **裸 `smartblur` 默认就会改像素**（SHA `14604adc…`，Y0 MAD ≈ 2.07）；`report_only` 必须空图。`ls=0` 是 identity，不能当已柔化。画幅 / 48 帧必须保持。不要用 `gblur` / `dblur` / `boxblur` / `hqdn3d` 交差。
- **裸 `tpad` 与 `stop_duration=0` 是位级 identity**，不能当「已垫长」。必须写出 `stop_mode=add` + 正 `stop_duration` + `color`。尾段必须是黑（Y≡16），不能是 clone 末帧。不要改 `freeze_hold`，不要发 `clone`。
- **裸 `colorhold` 会改像素**；`similarity=1:blend=1` 仍不是 identity。必须写 `format=gbrp,…,format=yuv420p` 夹心——yuv 直通 SHA 不同。不要用 `selectivecolor` 或一级调色交差。
- **裸 `apad` 会一直垫**；E2E 必须用显式 `pad_dur`/`whole_dur`。`pad_dur=0` 是 identity。不要用 `loudnorm`（升到 192 kHz）或 `dynaudnorm` 交差。不要改采样率或声道数。工作台必须与 `dynaudNorm*`、`extraStereo*`、`aemphasis*`、`rumbleHighpass*`、`hissLowpass*`、`mainsHumNotch*`、Phase 20 `cleanup*` / `dialogueCleanup*` 彻底隔离；混音页仍须显示 Phase 34 dynaudnorm 标题。
