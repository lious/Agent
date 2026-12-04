# Phase 27 · 母带交付书签与成片抛光套件规划 v1

日期：2026-12-04（Asia/Shanghai）  
基线：`feat/studio-foundation-20261125` @ `5e343a700fa06fa70fcff82c57d30c16d96b7b95`（Phase 26 / ADR 0501）

## 1. 为什么是现在

Phase 15–26 已补齐跳切、填充词、房间声、配音对齐、花字、色键、片头/姓名条/片尾卡、章节建议、多机位自动切换、J/L 句柄、编辑向转场、播出合法化、切点交叉淡化、社媒画幅适配、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪与 `adeclip` 限幅修复。Phase 26 明确把 **时间线书签淡入淡出、冻结帧 `tpad`、logo/水印 `drawtext`、白平衡 `colortemperature`** 排除在外；工作台上也还没有「把节目片首/片尾做母带级淡化、把调用方给定的持久水印烧进成片、按开尔文色温施加白平衡、把节目级音频淡入淡出与视频书签对齐」的可 E2E 验收施加路径。海外创作者在「素材已修好、准备交母带 / 平台成片」这一步仍缺四块互不重叠、可在云端用单测加真实 FFmpeg 验收的能力：

1. 对单路成片做确定性片首/片尾视频淡化（`fade` in/out），而不是做两路之间的 `xfade` 转场，也不是片头/片尾卡包装
2. 按调用方提供的文案/logo 几何做持久交付水印烧录（`drawtext` 与/或 `overlay`），而不是再做一套片头/姓名条/片尾卡，也不是发明 logo 检测框
3. 按调用方给定的开尔文色温做白平衡施加（`colortemperature`），而不是 Look 迁移配方文档、批匹配统计或 optical CPU 胶片外观
4. 对节目级音频做片首/片尾 `afade` 书签淡化，而不是切点 `acrossfade`/`afade`、房间声床淡化、跳切微淡化或响度合规

本阶段不改冻结验收、不合入 `main`、不把真机/付费/商店发行标成通过。

## 2. 范围取舍（拒绝重做与弱替代）

以下能力已在 dest 上存在或已在 Phase 17–26 明确覆盖，**不得**再作为 Phase 27 增量重做或用弱替代冒充：

| 已有 / 已排除 | 为何不是本阶段 |
| --- | --- |
| 社媒画幅适配 `social_fit`、已知黑边 `letterbox_crop`、隐私模糊/马赛克、Master QC、Brand Kit 审计、交付矩阵/预检 | 不做画幅适配、裁切、检测、合规报告替代施加 |
| `deflicker`、降噪 `hqdn3d`/`nlmeans`、播出合法化、Look / LUT / tonemap / optical 胶片外观、批匹配温度统计 | Look/`batch_match` 可记 Kelvin 配方，但**不**发 `colortemperature=` 施加图；optical 是 CPU 外观管线 |
| 解交织、稳定器、`auto_reframe`、安全区几何 | 不场序、不跟踪、不 reframing |
| 编辑向 `xfade`（含 `transition=fade` / `fadeblack`）、片头/姓名条/片尾卡 `delivery_bumpers`（其内 `drawtext`/`drawbox` 是**定时卡片**）、花字烧录、色键、矢量蒙版、matting | 本阶段视频淡化是**单路** `fade` 书签；水印是**全程持久**角标/版权字，不是 bumper 段落卡 |
| 切点 `acrossfade` / 切点 `afade`、脉冲 `adeclick`、限幅 `adeclip`、对白清理、房间声（含床 `afade`）、侧链闪避、响度合规、配音对齐、`multicam_sync`/`dub_conform`/`retime` 内嵌的 `adelay` | 节目级 `afade` 书签 ≠ 切点平滑 ≠ 床淡化 ≠ 多机位/配音延迟垫 |
| 跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/`tpad` 变速补帧 | `retime` 内 `tpad` 是变速后补时长，不是独立「冻结帧 hold」规划器；本阶段**不**做冻结帧（仍列为残余候选） |
| 用 `xfade`/`fadeblack` 冒充单路书签 `fade`；用 bumper/`caption_burnin` 冒充持久水印；用 look-match 配方文档或 `colorbalance` 冒充 `colortemperature`；用切点/房间声 `afade` 冒充节目书签 | 拒绝 |
| 在规划器内拉起 logo 检测、自动找角标、或伪造色温/淡化检测时间戳 | 与隐私模糊/黑边同一红线：只接受调用方已提供的文案/几何/Kelvin/时长 |

本机 FFmpeg **7.1.5-0+deb13u1**（`/usr/bin/ffmpeg`）已在规划撰写时逐项核对；实现不得编造滤镜名或越界参数。

## 3. 四个增量与工作台总装

父助手保留 ADR 编号 **0502–0506**，实现克隆不得占用 ADR、不得推送、不得开 PR。

| Increment | 主题 | 建议包与目录 | 拟定 ADR | 主要验收 | 独立工作流 |
| --- | --- | --- | --- | --- | --- |
| 27.01 | 片首/片尾视频书签淡化规划器 | `packages/studio_motion_fx/lib/src/bookend_fade/` | 0502 | 包测 + FFmpeg E2E | 美术设计 · `/workspace/studio-p27-bookend-fade` · `feat/studio-p27-bookend-fade` |
| 27.02 | 持久交付水印烧录规划器 | `packages/studio_interchange/lib/src/delivery_watermark/` | 0503 | 包测 + FFmpeg E2E | 跨端 · `/workspace/studio-p27-delivery-watermark` · `feat/studio-p27-delivery-watermark` |
| 27.03 | 开尔文白平衡施加规划器 | `packages/studio_color_hdr/lib/src/white_balance/` | 0504 | 包测 + FFmpeg E2E | 字幕导出 · `/workspace/studio-p27-white-balance` · `feat/studio-p27-white-balance` |
| 27.04 | 节目级音频书签淡化规划器 | `packages/studio_audio_dsp/lib/src/bookend_afade/` | 0505 | 包测 + FFmpeg E2E | 音频 · `/workspace/studio-p27-bookend-afade` · `feat/studio-p27-bookend-afade` |
| 27.05 | Phase 27 默认工作台总装 | `studio_editor_ui` 既有检查器区，不新增页签 | 0506 | 导向套件 271+、Web 16/16、护栏 44/44、双端 debug 构建 | 父助手在 dest 总装（无队友克隆） |

Dest 现场包测基线（本机 `dart test`，`PATH=/workspace/toolchains/flutter/bin:$PATH`，2026-12-04 Asia/Shanghai，HEAD `5e343a7`）：

| 包 | 现场通过数 |
| --- | --- |
| `studio_motion_fx` | **351** |
| `studio_interchange` | **233** |
| `studio_color_hdr` | **253** |
| `studio_audio_dsp` | **355** |
| `studio_nle_ops`（本阶段未用，供残余对照） | **255** |

实现克隆以现场复跑计数为准；父助手隔离重放时对照上表增量。导向工作台套件在 26.05 的 **267** 基础上至少 +4（期望 **271+**）。

### 27.01 片首/片尾视频书签淡化（ADR 0502）· 美术设计

- 克隆：`/workspace/studio-p27-bookend-fade`，分支 `feat/studio-p27-bookend-fade`（无 upstream；push URL `DISABLED`）。
- 输入：画幅、帧率、节目时长、片首淡入时长、片尾淡出时长、淡化颜色（默认黑）；**不得伪造淡化检测时间戳**。时长越界时夹紧并警告；两端淡化之和不得超过节目时长（否则空图 + 明确错误码，例如 `insufficientBookendRoom`）。
- 行为：输出确定性单路 FFmpeg `fade` 滤镜图（可链式 `fade=t=in` + `fade=t=out`）。本机已核实：
  - `fade`：`type`/`t` `in`\|`out`（默认 `in`）；`start_time`/`st`、`duration`/`d`（duration 秒）；`start_frame`/`s`、`nb_frames`/`n`；`color`/`c`（默认 `black`）；`alpha` boolean
  - 默认用时间基（`st`/`d`），便于与帧率无关验收；不得改用两路 `xfade` / `fadeblack` 冒充单路书签
- 预设至少：`soft_black_inout`（约 0.50 s in + 0.50 s out，黑）、`open_from_black`（仅淡入）、`close_to_black`（仅淡出）、`report_only`（空图，不改像素）
- 非目标：**不要修改** `social_fit/`、`deinterlace/`、`edit_transitions/`、`stabilization/`、`auto_reframe.dart`、`platform_safe_zone.dart`、`delivery/`、`caption_burnin/`、`delivery_bumpers/`、`chroma_key/`、`titles/`、`thumbnail/`、`masking/`、`matting/`、`studio_prefab_assets`。barrel 保留既有顺序（含 `deinterlace` 在末），仅追加 `export 'src/bookend_fade/bookend_fade.dart';`。
- E2E：合成纯色片，书签后抽首/末帧确认近黑、中间段 MAD≈0；时长与画幅保持；`report_only` 像素 SHA 与源相同。
- 红线：`lib/` 与新增测试零 `dart:io`，零 `0x7fffffffffffffff` / `1 << 63`（上限 `(1 << 53) - 1`）。Dest 基线 `studio_motion_fx` **351**。

### 27.02 持久交付水印烧录（ADR 0503）· 跨端

- 克隆：`/workspace/studio-p27-delivery-watermark`，分支 `feat/studio-p27-delivery-watermark`（push URL `DISABLED`）。
- 输入：源宽高、帧率、时长，以及调用方提供的水印载荷——**文本**（copyright / bug 字样 + 锚点/字号/颜色/alpha）与/或 **logo 几何**（归一化矩形或像素 inset，第二输入 pad 名约定，例如 `wm_logo`）。**不得发明 logo 检测框或自动找角标**；没有可用文案且没有可用 logo 几何时返回明确错误（例如 `insufficientWatermarkPayload`），`filterGraph` 为空，绝不输出原片冒充已加水印。
- 行为：输出确定性 FFmpeg 滤镜图。本机已核实：
  - `drawtext`：`text`、`font`/`fontfile`、`fontsize`、`fontcolor`、`x`/`y`（表达式）、`box`/`boxcolor`/`borderw`、`shadowx`/`shadowy`、`alpha`、`timecode`/`rate`（可选时间码 bug）等
  - `overlay`：`x`/`y` 表达式，`format`（默认可 `yuv420`），`eof_action`/`shortest`/`repeatlast`/`alpha`
  - 文本路径只发 `drawtext`；logo 路径发 `[0:v][wm_logo]overlay=...`（或计划文档约定的 pad）；两者可链式。不得改用 `delivery_bumpers` 段落卡或 `caption_burnin` ASS 冒充全程水印
- 预设至少：`corner_bug_text`（右下角半透明版权字）、`center_watermark`（居中半透明字）、`lower_right_logo`（右下角 overlay 几何默认 inset）、`report_only`（空图，只回显夹紧后的几何/文案摘要）
- 非目标：**不要修改** `letterbox_crop/`、`privacy_blur/`、`master_qc/`、`deliverable_matrix/`、`export_budget/`、`render/`、`review/`、`roundtrip/`、`archive/`、`formats/`。也不修改 `studio_motion_fx` 的 `delivery_bumpers/` / `caption_burnin/`。barrel 仅追加 `export 'src/delivery_watermark/delivery_watermark.dart';`。
- E2E：合成纯色底，文本水印后抽帧确认目标区域像素已改、非水印区 MAD≈0；logo 路径用已知 PNG 第二输入核对 overlay 区；`report_only` 与空载荷错误路径不得渲染「已加水印」成片。
- 红线：同上。Dest 基线 `studio_interchange` **233**。

### 27.03 开尔文白平衡施加（ADR 0504）· 字幕导出

- 克隆：`/workspace/studio-p27-white-balance`，分支 `feat/studio-p27-white-balance`（push URL `DISABLED`）。
- 输入：画幅、帧率、时长、目标色温 Kelvin（或预设）、可选 `mix` / `pl`；**不得伪造自动白平衡检测时间戳**。Kelvin 夹紧到 FFmpeg 合法范围。
- 行为：输出确定性 FFmpeg `colortemperature` 滤镜图。本机已核实：
  - `colortemperature`：`temperature` 1000–40000（默认 6500），`mix` 0–1（默认 1），`pl` 0–1（默认 0）
  - 不得用 `colorbalance`、LUT、`eq`、optical CPU 外观或 look-match 配方 Markdown 冒充本施加路径。look-match / batch_match 可继续作为**上游配方来源**，但本规划器只消费调用方已给出的 Kelvin/`mix`/`pl` 并产出滤镜图
- 预设至少：`daylight_5600`（`temperature=5600:mix=1:pl=0`）、`tungsten_3200`、`cloudy_6500`、`report_only`（空图，不改像素）
- 非目标：**不要修改** `denoise/`、`deflicker/`、`broadcast_legalize/`、`scopes/`、`look_match/`、`batch_match/`、`color_match/`、`color_lut.dart`、`tonemap.dart`、`optical/`、`qualifier/`。barrel 仅追加 `export 'src/white_balance/white_balance.dart';`。
- E2E：合成已知色偏灰底 + 固定色标，施加后灰底色度向目标 Kelvin 方向收敛、色标位置不变；`report_only` 像素 SHA 与源相同。
- 红线：同上。Dest 基线 `studio_color_hdr` **253**。

### 27.04 节目级音频书签淡化（ADR 0505）· 音频

- 克隆：`/workspace/studio-p27-bookend-afade`，分支 `feat/studio-p27-bookend-afade`（push URL `DISABLED`）。
- 输入：采样率、声道、节目时长、片首淡入时长、片尾淡出时长、曲线类型；**不得伪造淡化检测时间戳**。两端之和不得超过节目时长（否则空图 + 明确错误码）。
- 行为：输出确定性 FFmpeg `afade` 滤镜图（可链式 in + out）。本机已核实：
  - `afade`：`type`/`t` `in`\|`out`；`start_time`/`st`、`duration`/`d`；`start_sample`/`ss`、`nb_samples`/`ns`；`curve` 含 `tri`/`hsin`/`exp`/`qsin`/`log` 等（默认 `tri`）
  - **从不**输出 `acrossfade`、`adeclick`、`adeclip`、`loudnorm`、`limiter`、`adelay`、房间声床滤镜冒充本路径。可提供 `report_only`（空图，不改 PCM）
- 预设至少：`soft_hsin_inout`（约 0.50 s in + 0.50 s out，`curve=hsin`）、`linear_tri_inout`（`curve=tri`）、`music_exp_out`（仅较长淡出，`curve=exp`）、`report_only`
- 非目标：**不要修改** `adeclip/`、`declick/`、`edit_join_smooth/`、`dialogue_cleanup/`、`room_tone/`、`ducking/`、`loudness_conform/`、`dub_conform/`、`silence_detect.dart`、`stems/`、`voice_enhance/`、`multicam_sync/`。barrel 保留既有顺序（含 `adeclip` 在末），仅追加 `export 'src/bookend_afade/bookend_afade.dart';`。
- E2E：合成恒定振幅正弦，书签后抽片首/片尾窗口确认包络下降、中段峰值保持；基频保持；`report_only` PCM 位级相同。
- 红线：同上。Dest 基线 `studio_audio_dsp` **355**。

### 27.05 默认工作台总装（ADR 0506）

接入既有检查器，不新增页签。建议映射（总装时若现有面板更合适可微调并写入 ADR）：

- 动效 → 27.01 视频书签淡化（隔离于 `socialFit*` / `deinterlace*` / `editTransition*` / `deliveryBumper*` / `chromaKey*`）
- 渲染队列 / 导出交付 → 27.02 持久水印（隔离于 `letterboxCrop*` / `privacyBlur*` / `broadcastLegalize*` / `chapterSuggest*`；合法交付施加，不挤占预制区）
- 调色 → 27.03 白平衡（隔离于 `denoise*` / `deflicker*` / look-match / 合法化前缀）
- 混音 → 27.04 音频书签淡化（隔离于 `adeclip*` / `declick*` / `editJoinSmooth*` / `roomTone*` / `dubConform*`）

状态字段必须与 Phase 9–26 已有键隔离（含上表及 `captionBurnin*` 等）。导向工作台套件在 26.05 的 **267** 基础上至少 +4（期望 **271+**），且必须在 `packages/studio_editor_ui` 目录下跑；`apps/studio_web` 16/16；Python `test_s10_*guardrail*` 44/44；Web 与 Linux debug 构建 exit 0。`packages/studio_editor_ui/lib/` 与 `apps/studio_web/lib/` 不得新增 `dart:io`。规划器不得在工作台里直接拉起 FFmpeg。`desktop_workbench_shell.dart` 与预制 overflow 默认不动（同 25.05 / 26.05）。

## 4. 共同红线

- 只在云端对 `/workspace/agent-foundation-20261125` ↔ `lious/Agent` 的 `feat/studio-foundation-20261125` 工作；不碰用户 Mac，不合入 `main`。
- 不修改冻结 `remainingAcceptance`、冻结测试、`LICENSE.core`（sha256 `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`）、SQLite `user_version = 9`。
- 公开 87 任务计数保持 `0/62/12/13`，XD 保持 `0/8/1/1`。
- 不提交 `build/`、视频样张、模型权重。E2E 临时文件必须清理。
- 实现在独立克隆中完成；父助手隔离重放后写入 ADR、独立核验再推送。队友不得占用 ADR 编号。
- 每个增量提供 `tools/local_render_ai/<name>_e2e.sh`，模式 `100755`。Author/Committer 仅用环境变量 `Grok Bot <grok-bot@example.invalid>`，不得修改 git config。克隆不得设置可推送的 upstream（push URL `DISABLED`）。
- barrel 只追加、不重排、不覆盖 dest 既有 export。
- 规划器本身不得拉起 FFmpeg；E2E 脚本才调用 `/usr/bin/ffmpeg` 7.1.5。

## 5. 残余范围风险与非本阶段目标

**残余候选（明确不进 Phase 27，供后续阶段评估）：**

- 独立冻结帧 hold（`tpad` `stop_mode=clone` / `start_mode=clone`）——`retime` 已为变速补时长使用 `tpad`，独立「定格 N 秒」规划器仍是真实缺口，但与本阶段书签/水印/白平衡主题并列会挤占包边界；留给后续
- 画面锐化 `unsharp`、通用 `adelay` 音画偏移（已嵌在 `dub_conform` / `multicam_sync` / `retime` / `broll_insert`）、单独低频 `highpass` 隆隆声路径

**不在 Phase 27 重做已有能力：** 社媒画幅适配、隐私模糊/马赛克、去闪、去咔嗒、解交织、已知黑边裁切、视频降噪、`adeclip`、自动 reframe、安全区、交付矩阵/预检、Master QC、Brand Kit 审计、播出合法化、Look 迁移（含配方内 Kelvin 统计）、LUT、色调映射、胶片光学外观、稳定器、编辑向 `xfade` 转场、片头/姓名条/片尾卡、花字烧录、色键、矢量蒙版、人像 matting、切点交叉淡化、对白清理、房间声、侧链闪避、响度合规、配音对齐、跳切、填充词、J/L 句柄、章节建议、多机位同步/自动切换、速度坡道/变速 `tpad` 补帧。也不把冻结帧独立 hold、`unsharp`、通用 `adelay` 规划器或单独隆隆声 `highpass` 算进本阶段。
