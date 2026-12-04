# Phase 29 · 水平微调、镜像、去带与隆隆清理套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `42205a9d357a45cda76fb33345f577fc66abd090`（Phase 28 / ADR 0511）

## 1. 为什么是现在

Phase 15–28 已补齐跳切、填充词、房间声、配音对齐、花字、色键、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪、`adeclip`、节目级书签淡化（`fade` / `afade`）、持久交付水印、开尔文白平衡、冻结帧 hold（`tpad` clone）、交付取向校正（90° 级 `transpose`）、画面锐化（`unsharp`）与通用音画延迟（`adelay`）。Phase 28 明确把 **任意角度 `rotate`、自动 EXIF/重力取向检测、独立 FFmpeg `vignette`、初级 `eq`/`curves`/`hue`/`colorbalance`、单独低频 `highpass` 隆隆声、负延迟** 列为残余候选；工作台上也还没有「按调用方给定的小角度做水平微调、按声明做交付镜像翻转、对 8bit 色带做去带、按调用方给定截止频率做单独隆隆高通」的可 E2E 验收施加路径。海外创作者在「取向、锐化、书签、延迟已齐，还差采集残留：轻微歪斜、自拍镜像、量化色带、低频隆隆」这一步仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 验收的能力：

1. 对单路成片做调用方驱动的小角度水平微调（`rotate`），而不是 90° 级 `transpose` 取向校正，也不是发明地平线/EXIF 检测
2. 按调用方声明做交付镜像翻转（`hflip` / `vflip`），而不是 `transpose` 180° 旋转，也不是社媒画幅适配或黑边裁切
3. 按调用方给定的阈值/范围做画面去带（`deband`），而不是 `hqdn3d`/`nlmeans` 降噪、`unsharp` 锐化、去闪或播出合法化
4. 按调用方给定的低频截止做单独隆隆高通（`highpass`），而不是对白清理预设 `outdoor_wind_rumble` 的复合清理图，也不是 stems / voice_enhance 内嵌高通，更不是 `adelay`

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 范围取舍（拒绝重做与弱替代）

以下能力已在 dest 上存在或已在 Phase 15–28 明确覆盖，**不得**再作为 Phase 29 增量重做或用弱替代冒充：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 社媒画幅适配 `social_fit`、已知黑边 `letterbox_crop`、隐私模糊/马赛克、Master QC、Brand Kit 审计、交付矩阵/预检、持久水印、交付取向 `transpose` | 取向校正是 90° 级宽高互换；本阶段镜像翻转不换画幅语义，也不做裁切/检测/水印 |
| `deflicker`、降噪 `hqdn3d`/`nlmeans`、播出合法化、Look / LUT / tonemap / optical 胶片外观（含 `LensVignetteChromaticSpec` CPU 暗角与色散配方）、白平衡 `colortemperature`、锐化 `unsharp` | 去带不是降噪、不是锐化、不是胶片暗角；不得用 `eq`/`curves`/`hue`/`colorbalance`/`vignette` 冒充 `deband` |
| 解交织、稳定器、`auto_reframe`、安全区几何、片首/片尾 `fade` 书签、编辑向 `xfade`、片头/姓名条/片尾卡、冻结帧 `tpad` hold | 小角度 `rotate` ≠ 冻结 hold ≠ 90° `transpose` ≠ 稳定器跟踪 |
| 切点 `acrossfade` / 切点 `afade`、节目级 `bookend_afade`、脉冲 `adeclick`、限幅 `adeclip`、对白清理（含预设 `outdoor_wind_rumble` 与内嵌 `highpass`/`afftdn` 等复合图）、房间声、侧链闪避、响度合规、配音对齐、通用 `adelay`、stems / voice_enhance / fx_chain 内嵌 `highpass` | 单独隆隆 `highpass` 规划器 ≠ 对白清理复合图 ≠ 内嵌高通 ≠ 延迟垫 |
| 跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/`retime` 内 `tpad` 变速补帧 | 不改时间线编辑语义 |
| 用 `transpose` 冒充小角度 `rotate` 或镜像；用 `rotate` 冒充 90° 取向；用 optical CPU 暗角或 `vignette` 冒充去带；用 `eq`/`unsharp`/`hqdn3d` 冒充 `deband`；用对白清理 `outdoor_wind_rumble` 或既有 cleanup 页冒充新的单独隆隆工具；用 `atrim`+pad 冒充负延迟 | 拒绝 |
| 在规划器内拉起地平线检测、自动自拍镜像检测、色带检测、隆隆检测，或伪造 EXIF/重力取向 | 与隐私模糊/黑边/水印同一红线：只接受调用方已提供的角度/翻转枚举/去带参数/截止频率 |

**本阶段明确不取：** 自动 EXIF/重力取向检测（仍属发明检测）；独立 FFmpeg `vignette` 交付暗角（optical 已有 CPU 暗角配方，弱替代风险仍在）；`eq` / `curves` / `hue` / `colorbalance` 作为独立初级调色（易与 Look / 白平衡混淆）；负延迟（本机 `adelay` 拒绝负数，不编造 `atrim`+pad 替代图）；`deblock`（本阶段色彩槽位留给 `deband`，块效应清理仍列残余）。

本机 FFmpeg **7.1.5-0+deb13u1**（`/usr/bin/ffmpeg`）已在规划撰写时逐项核对；实现不得编造滤镜名或越界参数。已核实：

- `rotate`：`angle`/`a` 为**弧度**字符串表达式（默认 `0`）；`out_w`/`ow`、`out_h`/`oh`（默认 `iw`/`ih`）；`fillcolor`/`c`（默认 `black`）；`bilinear` boolean（默认 true）。正角度为逆时针（数学约定）。本阶段锁定：**保持源宽高**（`ow=iw:oh=ih`），切角用调用方填充色（默认黑），不借输出尺寸变化冒充取向校正或画幅适配
- `hflip`：无几何参数（仅 timeline `enable`，本规划器不发检测表达式）
- `vflip`：同上
- `deband`：`1thr`–`4thr` 3e-05–0.5（默认 0.02）；`range`/`r`（默认 16）；`direction`/`d`（默认 6.28319）；`blur`/`b` boolean（默认 true）；`coupling`/`c` boolean（默认 false）
- `highpass`：`frequency`/`f` 0–999999（默认 **3000**，隆隆路径**不得**沿用该默认）；`width_type`/`t`、`width`/`w`；`poles`/`p` 1–2（默认 2）；`mix`/`m` 0–1（默认 1）

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0512–0516**，实现克隆不得占用 ADR、不得推送、不得开 PR。本轮**只写本规划文档**，不写 ADR 文件、不实现任何增量、不派发队友。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 29.01 | 小角度水平微调规划器 | `packages/studio_motion_fx/lib/src/deskew_rotate/` | 0512 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p29-deskew-rotate` · `feat/studio-p29-deskew-rotate` |
| 29.02 | 交付镜像翻转规划器 | `packages/studio_interchange/lib/src/delivery_flip/` | 0513 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p29-delivery-flip` · `feat/studio-p29-delivery-flip` |
| 29.03 | 画面去带规划器 | `packages/studio_color_hdr/lib/src/deband/` | 0514 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p29-deband` · `feat/studio-p29-deband` |
| 29.04 | 单独隆隆高通规划器 | `packages/studio_audio_dsp/lib/src/rumble_highpass/` | 0515 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p29-rumble-highpass` · `feat/studio-p29-rumble-highpass` |
| 29.05 | Phase 29 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0516 | 导向套件 275→279+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机 `dart test`，`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-04 Asia/Shanghai，HEAD `42205a9`）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **399** |
| `studio_interchange` | **267** |
| `studio_color_hdr` | **303** |
| `studio_audio_dsp` | **377** |
| `studio_nle_ops`（本阶段未用，供残余对照） | **255** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。导向工作台套件在 28.05 的 **275** 基础上至少 +4（期望 **279+**）。

### 29.01 小角度水平微调（ADR 0512）· 美术设计

- 克隆：`/workspace/studio-p29-deskew-rotate`，分支 `feat/studio-p29-deskew-rotate`（无 upstream；push URL `DISABLED`）。
- 输入：画幅、帧率、时长、调用方给定的旋转角度（建议以**度**入参，编译为弧度）、可选填充色（默认黑）、可选 `bilinear`；**不得伪造地平线检测或读取 EXIF/重力**。角度夹紧到文档化的微调范围（建议 inclusive `[-15, 15]` 度，超出则夹紧并警告；0° 走 `report_only` / 空图策略，不得静默发 `rotate=a=0` 冒充已微调，除非测试明确允许）。
- 行为：输出确定性单路 FFmpeg `rotate` 滤镜图。本机已核实参数见 §2。必须锁定：
  - 角度符号：正角度为**逆时针**；预设命名与 E2E 标记方位要写死，避免与「顺时针微调」口语相反
  - `a=` 使用锁定的弧度写法（推荐规范十进制弧度，或全程统一的 `PI*<deg>/180` 表达式，二者只准选一种并在 ADR/E2E 钉死）
  - 输出尺寸保持源宽高：`ow=iw:oh=ih`，切角填 `c=`（默认 `black`）。不得改用 `transpose`、不得扩张画幅冒充取向校正或 `social_fit`
- 预设至少：`deskew_ccw_1deg`（逆时针约 1°）、`deskew_cw_1deg`（顺时针约 1°，即负角度）、`deskew_ccw_2deg`、`report_only`（空图，不改像素，只回显夹紧后的角度摘要）
- 非目标：**不要修改** `social_fit/`、`deinterlace/`、`edit_transitions/`、`stabilization/`、`auto_reframe.dart`、`platform_safe_zone.dart`、`delivery/`、`caption_burnin/`、`delivery_bumpers/`、`chroma_key/`、`titles/`、`thumbnail/`、`masking/`、`matting/`、`bookend_fade/`、`freeze_hold/`、`studio_prefab_assets`，也不修改 `studio_interchange` 的 `delivery_orientation/`。barrel 保留既有顺序（含 `freeze_hold` 在末），仅追加 `export 'src/deskew_rotate/deskew_rotate.dart';`。
- E2E：合成非对称 L 形/色条标记片，微调后确认宽高不变、标记方位按锁定方向旋转约 1°/2°（容差文档化）、四角填充色接近请求色、非切角区结构保持；`report_only` 像素 SHA 与源相同。不得出现宽高互换（那是 `transpose`）。
- 红线：`lib/` 与新增测试零 `dart:io`，零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。Dest 基线 `studio_motion_fx` **399**。

### 29.02 交付镜像翻转（ADR 0513）· 跨端

- 克隆：`/workspace/studio-p29-delivery-flip`，分支 `feat/studio-p29-delivery-flip`（push URL `DISABLED`）。
- 输入：源宽高、帧率、时长，以及调用方声明的翻转枚举（水平 / 垂直 / 水平+垂直）；**不得发明自拍镜像检测或 EXIF 镜像标志读取**。缺少合法翻转枚举时返回明确错误（例如 `insufficientFlipSpec`），`filterGraph` 为空，绝不把原片冒充「已翻转」。
- 行为：输出确定性 FFmpeg `hflip` 与/或 `vflip` 滤镜图。本机已核实：两滤镜均无几何参数。锁定链式顺序（建议水平+垂直为 `hflip,vflip`，并追加 `format=yuv420p` 若与取向规划器导出惯例一致，须在 ADR 写死）。宽高**不**交换。不得改用 `transpose`（含 `clock,clock` 180°）、`rotate`、`social_fit` 或 `letterbox_crop` 冒充镜像。不发 `enable=` 检测表达式，不发 `passthrough`。
- 预设至少：`mirror_horizontal`（仅 `hflip`）、`mirror_vertical`（仅 `vflip`）、`mirror_both`（锁定的 `hflip,vflip` 链）、`report_only`（空图，只回显夹紧后的翻转摘要；输出宽高仍为源尺寸）
- 非目标：**不要修改** `letterbox_crop/`、`privacy_blur/`、`delivery_watermark/`、`delivery_orientation/`、`master_qc/`、`deliverable_matrix/`、`export_budget/`、`render/`、`review/`、`roundtrip/`、`archive/`、`formats/`。也不修改 `studio_motion_fx` 的 `social_fit/` / `delivery_bumpers/`。barrel 仅追加 `export 'src/delivery_flip/delivery_flip.dart';`（紧接当前末项 `delivery_orientation`）。
- E2E：合成非对称 L 形标记片（建议 640×360），`hflip` 后左右标记对调、宽高不变；`vflip` 上下对调；`mirror_both` 到对角且宽高不变；`report_only` 与空规格错误路径不得渲染「已翻转」成片。
- 红线：同上。Dest 基线 `studio_interchange` **267**。

### 29.03 画面去带（ADR 0514）· 字幕导出

- 克隆：`/workspace/studio-p29-deband`，分支 `feat/studio-p29-deband`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、平面阈值 / `range` / `blur` / `coupling`（或预设）；**不得伪造色带检测强度**。参数夹紧到 FFmpeg 合法范围（`1thr`–`4thr` ∈ [3e-05, 0.5]，等）。
- 行为：输出确定性 FFmpeg `deband` 滤镜图。本机已核实参数见 §2。关键序须在 ADR 锁定（建议短名或长名二选一，例如 `deband=1thr=…:2thr=…:range=…:blur=…`）。不得用 `hqdn3d`/`nlmeans`、`unsharp`、`eq`/`curves`/`hue`/`colorbalance`、`deflicker`、LUT/tonemap、optical CPU 外观或白平衡冒充本去带路径。也不得把本规划器扩张成 `deblock`。
- 预设至少：`subtle_deband`（约默认 `1thr=0.02` 与 `range=16`、`blur=1`）、`medium_deband`（略增阈值或 range，须文档化且仍在合法范围）、`strong_deband`、`report_only`（空图，不改像素）
- 非目标：**不要修改** `denoise/`、`deflicker/`、`broadcast_legalize/`、`scopes/`、`look_match/`、`batch_match/`、`color_match/`、`color_lut.dart`、`tonemap.dart`、`optical/`、`qualifier/`、`white_balance/`、`sharpen/`。barrel 仅追加 `export 'src/deband/deband.dart';`（紧接当前末项 `sharpen`）。
- E2E：合成可量化的色带板（例如平滑渐变再量化/posterize，或已知阶梯梯度），施加后色带指标下降（可用相邻调阶区梯度方差或文档化的 banding 分数），平坦阶跃不过度被抹成模糊到预设阈值；结构边缘/色标位置保持；`report_only` 像素 SHA 与源相同。强度顺序 subtle < medium < strong 须可测。
- 红线：同上。Dest 基线 `studio_color_hdr` **303**。

### 29.04 单独隆隆高通（ADR 0515）· 音频

- 克隆：`/workspace/studio-p29-rumble-highpass`，分支 `feat/studio-p29-rumble-highpass`（push URL `DISABLED`）。
- 输入：采样率、声道、节目时长、调用方给定的截止频率 Hz（或预设）、可选 `poles`（1 或 2）与 `mix`；**不得伪造隆隆检测或读取对白清理诊断剖面**。频率夹紧到文档化的隆隆范围（建议 `[20, 200]` Hz；本机滤镜上限虽到 999999，但本规划器不是通用 EQ，禁止把默认 3000 Hz 或语音隔离高频当作隆隆预设）。全零/无效截止走空图 + 明确错误或警告策略，并在文档锁定。
- 行为：输出确定性 FFmpeg `highpass` 滤镜图（建议 `[0:a]highpass=f=<Hz>:poles=<n>:mix=1[rhp_out]`，关键序与 pad 名在 ADR 钉死）。**从不**输出 `afftdn`、`adeclick`、`adeclip`、`acrossfade`、`afade`、`loudnorm`、`adelay`、房间声床，也不得调用 `DialogueCleanupPlanner` / stems / voice_enhance / fx_chain API 冒充本路径。可提供 `report_only`（空图，不改 PCM）。预设 **不得** 复用对白清理已占用的 `outdoor_wind_rumble` 标识。
- 预设至少：`rumble_cut_40`（约 40 Hz，2-pole）、`rumble_cut_80`、`rumble_cut_120`、`report_only`
- 非目标：**不要修改** `adeclip/`、`declick/`、`edit_join_smooth/`、`dialogue_cleanup/`、`room_tone/`、`ducking/`、`loudness_conform/`、`dub_conform/`、`silence_detect.dart`、`stems/`、`voice_enhance/`、`multicam_sync/`、`bookend_afade/`、`av_delay/`、`fx_chain/`。barrel 保留既有顺序（含 `av_delay` 在末），仅追加 `export 'src/rumble_highpass/rumble_highpass.dart';`。
- E2E：合成低频隆隆正弦（例如 25–30 Hz）叠加中频（例如 1000 Hz）的立体声床；施加 80/120 Hz 高通后，低频段能量显著下降、中频峰值保持（容差文档化）；采样率与声道保持；`report_only` PCM 位级相同。40 Hz 预设应对 25 Hz 隆隆仍有可测衰减。
- 红线：同上。Dest 基线 `studio_audio_dsp` **377**。

### 29.05 默认工作台总装（ADR 0516）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 动效 → 29.01 水平微调（隔离于 `socialFit*` / `deinterlace*` / `editTransition*` / `deliveryBumper*` / `chromaKey*` / `bookendFade*` / `freezeHold*` / `splitEditHandle*` / `fillerCut*` / `speakerEnergy*`）
- 渲染队列 / 导出交付 → 29.02 交付镜像（隔离于 `letterboxCrop*` / `privacyBlur*` / `deliveryWatermark*` / `deliveryOrientation*` / `broadcastLegalize*` / `chapterSuggest*`；合法交付施加，不挤占预制区）
- 调色 → 29.03 去带（隔离于 `denoise*` / `deflicker*` / `whiteBalance*` / `sharpen*` / look-match / 合法化前缀）
- 混音 → 29.04 隆隆高通（隔离于 `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` / `dubConform*` / `bookendAfade*` / `avDelay*` / **`cleanup*` / `dialogueCleanup*`**，尤其不得复用 Phase 20 的 `outdoor_wind_rumble` 键或清理页）

状态字段必须与 Phase 9–28 已有键隔离（含上表及 `captionBurnin*` / `phase27*` / `phase28*` 等）。导向工作台套件在 28.05 的 **275** 基础上至少 +4（期望 **279+**），且必须在 `packages/studio_editor_ui` 目录下跑；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 25.05–28.05）。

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

**残余候选（明确不进 Phase 29，供后续阶段评估）：**

- 独立 FFmpeg `vignette` 交付暗角——optical 已有 CPU `LensVignetteChromaticSpec`；弱替代风险仍在
- `eq` / `curves` / `hue` / `colorbalance` 作为独立初级调色施加（易与 Look / 白平衡混淆）
- `deblock` 块效应清理（本阶段色彩槽位留给 `deband`）
- 自动 EXIF/重力取向或自拍镜像检测（仍属发明检测）
- 负延迟（音频超前）——本机 `adelay` 拒绝负数，不在本阶段编造 `atrim`+pad
- 任意大角度旋转或输出画幅扩张的 `rotate`（本阶段只做保持宽高的小角度微调）

**不在 Phase 29 重做已有能力：** 社媒画幅适配、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪、`adeclip`、自动 reframe、安全区、交付矩阵/预检、Master QC、Brand Kit 审计、播出合法化、Look 迁移、LUT、色调映射、胶片光学外观、白平衡、锐化、稳定器、编辑向 `xfade` 转场、片头/姓名条/片尾卡、花字烧录、色键、矢量蒙版、人像 matting、切点交叉淡化、对白清理（含 `outdoor_wind_rumble` 复合图）、房间声、侧链闪避、响度合规、配音对齐、跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/变速 `tpad` 补帧、节目级书签 `fade`/`afade`、持久水印、冻结帧 hold、90° 交付取向、通用 `adelay`。也不把 optical 暗角、`vignette`、对白清理复用、或把 `transpose` 改名算进本阶段。

**派发前风险提示（供父助手）：**

- `rotate` 的 `angle` 是弧度且正值为逆时针；必须在 brief / ADR / E2E 同时锁定符号、度→弧度写法，以及 `ow=iw:oh=ih` 保尺寸，避免队友按顺时针口语或 `transpose` 宽高互换验收
- `hflip`/`vflip` 与 `transpose=dir=clock,transpose=dir=clock`（180° 旋转）几何语义不同；镜像 E2E 必须用非对称标记证明是翻转不是旋转
- `deband` 需要可复现的合成色带板；不要用降噪/模糊指标冒充去带，也不要把阈值调到把边缘抹平
- `highpass` 默认 3000 Hz 绝不能进隆隆预设；预设 id 不得使用已占用的 `outdoor_wind_rumble`；工作台必须与 Phase 20 对白清理 cleanup 键彻底隔离，防止用户以为是同一条路径
